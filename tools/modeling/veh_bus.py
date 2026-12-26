"""Town bus for Knuckle Mile, own design, built from numbers alone (pictures: bus_tex.py, measures: bus_spec.py).
  blender -b --factory-startup -P veh_bus.py -- <lod 0|1|2|all> [render view,view ...]"""
import bpy, os, sys, math, random
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); sys.dont_write_bytecode = True
import numpy as np
from mathutils import Vector as V, geometry
from bus_spec import *
HERE = os.path.dirname(os.path.abspath(__file__)); ROOT = os.path.abspath(os.path.join(HERE, '..', '..')); CACHE = os.path.join(ROOT, 'cache'); OUT = os.path.join(ROOT, 'assets', 'models', 'traffic'); os.makedirs(OUT, exist_ok=True)
LOD = 0
nrm = lambda a: a / np.maximum(np.linalg.norm(a, axis=-1, keepdims=True), 1e-12)

class Part:
    """triangles and quads gathered by material, with their own normals and picture places"""
    def __init__(s): s.v, s.f, s.n, s.uv, s.m, s.k = [], [], [], [], [], 0
    def add(s, v, faces, n, uv, mat):
        v = np.asarray(v, float); n = np.asarray(n, float); uv = np.asarray(uv, float)
        s.v.append(v); s.n.append(n); s.uv.append(uv); s.f += [tuple(int(i) + s.k for i in f) for f in faces]; s.m += [mat] * len(faces); s.k += len(v)
G = {}
def grp(g): return G.setdefault(g, Part())
rr = random.Random(5)
SKIN, SEAT = 'Livery_Town', 'Seat_Town'
def swuv(name, co):
    """place a face or strip (co: local metres, n x 2) somewhere in a plain picture"""
    x0, y0, x1, y1 = swbox(name); co = co - co.min(0); L = co.max(0); k = min(1., .62 / max(L[0], 1e-6)), min(1., .62 / max(L[1], 1e-6)); w = L * k / .62; o = np.array([rr.random() * (1 - w[0]), rr.random() * (1 - w[1])]); q = co * k / .62 + o
    return uv_px(x0 + 12 + q[:, 0] * (x1 - x0 - 24), y0 + 12 + q[:, 1] * (y1 - y0 - 24))
def smat(sw, mat=None):
    if mat: return mat
    return SKIN
def flat(co):
    n = np.cross(co[1] - co[0], co[2] - co[0]); a = int(np.argmax(np.abs(n))); return co[:, [i for i in range(3) if i != a]]
def soup(v, faces, n, sw, mat=None, g='Body'):
    """faces with normals per vertex; each face gets its own bit of a plain picture"""
    v = np.asarray(v, float); n = np.asarray(n, float); V_, N_, U_, F_ = [], [], [], []; k = 0
    for f in faces: c = v[list(f)]; V_.append(c); N_.append(n[list(f)]); U_.append(swuv(sw, flat(c))); F_.append(tuple(range(k, k + len(f)))); k += len(f)
    if F_: grp(g).add(np.concatenate(V_), F_, np.concatenate(N_), np.concatenate(U_), mat or SKIN)

def rot(ax, a):
    c, s = math.cos(a), math.sin(a); return np.array({'x': [[1, 0, 0], [0, c, -s], [0, s, c]], 'y': [[c, 0, s], [0, 1, 0], [-s, 0, c]], 'z': [[c, -s, 0], [s, c, 0], [0, 0, 1]]}[ax])
def box(size, at, sw, mat=None, g='Body', bev=.006, R=None, skip=''):
    """block with rounded edges: flat faces, shaded bevels. skip: faces nobody sees, e.g. '-z'"""
    h = np.array(size, float) / 2; b = 0 if LOD else min(bev, h.min() * .6); v, n, F, tag = [], [], [], []; ix = {}
    for a in range(3):
        for sg in (-1, 1):
            q = []
            for i, j in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
                p = np.zeros(3); p[a] = sg * h[a]; o = [(a + 1) % 3, (a + 2) % 3]; p[o[0]] = i * (h[o[0]] - b); p[o[1]] = j * (h[o[1]] - b); nn = np.zeros(3); nn[a] = sg; key = [0] * 3; key[a] = sg; key[o[0]] = i; key[o[1]] = j; ix[(a, *key)] = len(v); q.append(len(v)); v.append(p); n.append(nn)
            if ('-' if sg < 0 else '+') + 'xyz'[a] not in skip.split(','): F.append(tuple(q if sg > 0 else q[::-1]))
    if b:
        for a in range(3):                      # edges running along axis a
            o, p_ = (a + 1) % 3, (a + 2) % 3
            for i in (-1, 1):
                for j in (-1, 1):
                    def k_(face, e): c = [0] * 3; c[a] = e; c[o] = i; c[p_] = j; return ix[(face, *c)]
                    q = (k_(o, -1), k_(o, 1), k_(p_, 1), k_(p_, -1)); F.append(q if i * j < 0 else q[::-1])
        for i in (-1, 1):
            for j in (-1, 1):
                for k in (-1, 1): q = tuple(ix[(a, i, j, k)] for a in range(3)); F.append(q if i * j * k > 0 else q[::-1])
    v, n = np.array(v), np.array(n)
    if R is not None: v, n = v @ R.T, n @ R.T
    soup(v + np.array(at, float), F, n, sw, mat, g)
def tube(P, r, sw, seg=8, mat=None, g='Body', caps=False):
    P = np.asarray(P, float); T = nrm(np.gradient(P, axis=0)); u = np.array([0, 0, 1.]) if abs(T[0][2]) < .9 else np.array([1., 0, 0]); v, n = [], []; seg = max(3, seg if LOD == 0 else (4 if LOD == 1 else 3))
    for p, t in zip(P, T):
        u = nrm(u - t * u.dot(t)); w = np.cross(t, u)
        for k in range(seg): a = 2 * PI * k / seg; d = u * math.cos(a) + w * math.sin(a); v.append(p + d * r); n.append(d)
    F = [(i * seg + k, i * seg + (k + 1) % seg, (i + 1) * seg + (k + 1) % seg, (i + 1) * seg + k) for i in range(len(P) - 1) for k in range(seg)]
    soup(v, F, n, sw, mat, g)
    if caps:
        for e, s in ((0, -1), (len(P) - 1, 1)): q = list(range(e * seg, e * seg + seg)); soup(np.array(v)[q], [tuple(range(seg)) if s > 0 else tuple(range(seg))[::-1]], np.tile(T[e] * s, (seg, 1)), sw, mat, g)
def bend(P, n=5, r=.08):
    """polyline with rounded corners"""
    P = [np.array(p, float) for p in P]; out = [P[0]]; n = n if LOD == 0 else 1
    for a, b, c in zip(P, P[1:], P[2:]):
        d1, d2 = a - b, c - b; k = min(r, np.linalg.norm(d1) * .45, np.linalg.norm(d2) * .45); A, B = b + nrm(d1) * k, b + nrm(d2) * k
        out += [A * (1 - t) ** 2 + b * 2 * t * (1 - t) + B * t * t for t in np.linspace(0, 1, n + 1)] if n > 1 else [b]
    return np.array(out + [P[-1]])
def lathe(prof, at, axis, seg, sw, mat=None, g='Body', uv=None, crease=35, up=None):
    """prof: (radius, along axis) from the back outwards; normals from the profile, broken where it turns sharply"""
    a = nrm(np.array(axis, float)); u = np.array([0, 0, 1.]) if abs(a[2]) < .9 else np.array([1., 0, 0]); u = nrm(u - a * u.dot(a)); w = np.cross(a, u); at = np.array(at, float); pr = np.array(prof, float); E = nrm(np.diff(pr, axis=0)); EN = np.stack([E[:, 1], -E[:, 0]], -1)
    ang = np.array([2 * PI * k / seg for k in range(seg + 1)]); D = u[None] * np.cos(ang)[:, None] + w[None] * np.sin(ang)[:, None]
    for i in range(len(pr) - 1):
        n0 = n1 = EN[i]
        if i and EN[i - 1].dot(EN[i]) > math.cos(math.radians(crease)): n0 = nrm(EN[i - 1] + EN[i])
        if i < len(EN) - 1 and EN[i + 1].dot(EN[i]) > math.cos(math.radians(crease)): n1 = nrm(EN[i + 1] + EN[i])
        v = np.concatenate([at + a * pr[i][1] + D * pr[i][0], at + a * pr[i + 1][1] + D * pr[i + 1][0]]); n = np.concatenate([D * n0[0] + a * n0[1], D * n1[0] + a * n1[1]]); K = seg + 1; F = []
        for k in range(seg):
            if pr[i][0] < 1e-6: F.append((k, K + k + 1, K + k))
            elif pr[i + 1][0] < 1e-6: F.append((k, k + 1, K + k))
            else: F.append((k, k + 1, K + k + 1, K + k))
        if uv is None: soup(v, F, n, sw, mat, g)
        else:       # one picture tile per segment group
            x0, y0, x1, y1 = REG[uv[0]]; rep, vv = uv[1], uv[2]; VV, NN, UU, FF = [], [], [], []
            for k, f in enumerate(F):
                t0 = (k * rep / seg) % 1; t1 = t0 + rep / seg; t1 = min(t1, 1.0) if t1 < 1.001 else t1
                q = [(t0 if (j % K) == k else t1, vv[i] if j < K else vv[i + 1]) for j in f]; FF.append(tuple(range(len(VV), len(VV) + len(f)))); VV += [v[j] for j in f]; NN += [n[j] for j in f]; UU += [uv_px(x0 + 1.5 + min(p, 1) * (x1 - x0 - 3), y0 + 1.5 + r_ * (y1 - y0 - 3)) for p, r_ in q]
            grp(g).add(VV, FF, NN, UU, mat or SKIN)

# ------------------------------------------------------------ pieces of the unrolled skin
def rr_loop(a, b, z0, z1, r, n=None):
    """rounded rectangle, corners cut into n steps"""
    n = (3 if LOD == 0 else 1) if n is None else n; a, b = min(a, b), max(a, b); r = min(r, (b - a) / 2.01, (z1 - z0) / 2.01); out = []
    if r <= 0: return [(a, z0), (b, z0), (b, z1), (a, z1)]
    for cx, cz, t in ((b - r, z0 + r, -90), (b - r, z1 - r, 0), (a + r, z1 - r, 90), (a + r, z0 + r, 180)):
        for i in range(n + 1): q = math.radians(t + 90 * i / n); out.append((cx + r * math.cos(q), cz + r * math.sin(q)))
    return out
def inside(P, L):
    L = np.array(L); x1, y1 = L[:, 0], L[:, 1]; x2, y2 = np.roll(x1, -1), np.roll(y1, -1); r = np.zeros(len(P), bool)
    for a, b, c, d in zip(x1, y1, x2, y2):
        if b != d: r ^= ((b > P[:, 1]) != (d > P[:, 1])) & (P[:, 0] < (c - a) * (P[:, 1] - b) / (d - b) + a)
    return r
def curve_lines(s0, s1, z0, z1):
    """extra cuts where the skin bends, so that every flat triangle stays close to the true surface"""
    n1, n2, n3 = {0: (4, 6, 5), 1: (3, 4, 3), 2: (2, 4, 3)}[LOD]; ss = [0.] + [S1 * k / n1 for k in range(1, n1 + 1)] + [S1 + (S2 - S1) * k / n2 for k in range(1, n2 + 1)] + [S3 + (S4 - S3) * k / n3 for k in range(n3 + 1)] + [C1, C2, S5]
    zs = {0: [.52, .80, 1.42, 1.62, 1.85, 2.10, 2.30, 2.40, 2.56], 1: [.80, 1.45, 2.36], 2: [.80, 1.45, 2.36]}[LOD]
    if LOD == 2: ss = [q for q in ss if q not in (C1, C2)] + [C1, C2]
    allS = sorted({round(q, 6) for q in ss} | {round(-q, 6) for q in ss} | {round(2 * S5 - q, 6) for q in ss}); return [q for q in allS if s0 + 1e-4 < q < s1 - 1e-4], [q for q in zs if z0 + 1e-4 < q < z1 - 1e-4]
def cut(outline, holes=(), lines=True):
    """2D pieces of outline minus holes"""
    pts, ed = [], []
    for l in [outline, *holes]: b = len(pts); pts += [V(p) for p in l]; ed += [(b + i, b + (i + 1) % len(l)) for i in range(len(l))]
    O = np.array(outline); s0, z0 = O.min(0); s1, z1 = O.max(0)
    if lines:
        ss, zs = curve_lines(s0, s1, z0, z1)
        for q in ss: pts += [V((q, z0 - .01)), V((q, z1 + .01))]; ed.append((len(pts) - 2, len(pts) - 1))
        for q in zs: pts += [V((s0 - .01, q)), V((s1 + .01, q))]; ed.append((len(pts) - 2, len(pts) - 1))
    vo, _, fo, *_ = geometry.delaunay_2d_cdt(pts, ed, [], 0, 1e-6); vo = np.array([tuple(p) for p in vo]); cen = np.array([vo[list(f)].mean(0) for f in fo]); ok = inside(cen, outline)
    for h in holes: ok &= ~inside(cen, h)
    return vo, [tuple(f) for f, k in zip(fo, ok) if k]
def patch(outline, holes=(), off=0., uv='skin', mat=None, rim=(.004, .03), lines=True, g='Body', flip=False, board=None, keep=None):
    """a piece of the body skin. uv 'skin' takes its picture place on the body, else a plain picture. rim: (rounding, depth of the turned-in edge)"""
    vo, fo = cut(outline, holes, lines); p, n = surf(vo[:, 0], vo[:, 1], off)
    if keep: fo = [f for f in fo if keep(vo[list(f)].mean(0))]
    if flip: n = -n
    a = p[[f[0] for f in fo]]; b = p[[f[1] for f in fo]]; c = p[[f[2] for f in fo]]; fn = np.cross(b - a, c - a); up = (fn * np.array([n[list(f)].mean(0) for f in fo])).sum(1) > 0; fo = [f if u else f[::-1] for f, u in zip(fo, up)]
    VV, NN, UU, FF = [], [], [], []
    for f in fo:
        L = list(f); m = vo[L].mean(0); FF.append(tuple(range(len(VV), len(VV) + len(L)))); VV += list(p[L]); NN += list(n[L])
        if board: (sl, sr, z0, z1, (x0, y0, x1, y1)) = board; UU += [((x0 + (vo[i][0] - sl) / (sr - sl) * (x1 - x0)) / 1024, 1 - (y1 - (vo[i][1] - z0) / (z1 - z0) * (y1 - y0)) / 1024) for i in L]
        elif uv == 'skin': UU += list(uv_skin(vo[L, 0], vo[L, 1], m[0]))
        else: UU += list(swuv(uv, vo[L]))
    grp(g).add(VV, FF, NN, UU, mat or SKIN)
    if not rim: return
    cnt = {}
    for f in fo:
        for i in range(len(f)): e = (f[i], f[(i + 1) % len(f)]); cnt[tuple(sorted(e))] = None if tuple(sorted(e)) in cnt else e
    B = [e for e in cnt.values() if e]; lo, hi = np.array(outline).min(0), np.array(outline).max(0)
    if lo[0] < -S5 + .01 and hi[0] > S5 - .01: B = [e for e in B if not (abs(abs(vo[e[0]][0]) - S5) < 1e-4 and abs(abs(vo[e[1]][0]) - S5) < 1e-4)]; B = [e for e in B if not (vo[e[0]][1] > ZT - 1e-4 and vo[e[1]][1] > ZT - 1e-4)]
    dirs = {}
    for i, j in B:
        d = np.cross(p[j] - p[i], n[i]); d = d / max(np.linalg.norm(d), 1e-9)
        for k in (i, j): dirs.setdefault(k, []).append(d)
    D = {k: nrm(sum(q)) / max(.5, np.linalg.norm(sum(q)) / len(q)) for k, q in dirs.items()}; r, dep = rim if LOD == 0 else (0, rim[1]); VV, NN, UU, FF = [], [], [], []
    for i, j in B:
        m = (vo[i] + vo[j]) / 2; rows = []
        for k in (i, j):
            d = D[k]; q = [(p[k], n[k]), (p[k] + d * r - n[k] * r, nrm(d + n[k] * .15)), (p[k] + d * r - n[k] * dep, d)] if r else [(p[k], d), (p[k] - n[k] * dep, d)]; rows.append(q)
        for h in range(len(rows[0]) - 1):
            q = [rows[1][h], rows[0][h], rows[0][h + 1], rows[1][h + 1]]; FF.append(tuple(range(len(VV), len(VV) + 4))); VV += [a[0] for a in q]; NN += [a[1] for a in q]; t = np.array([vo[j], vo[i], vo[i], vo[j]]); UU += list(uv_skin(t[:, 0], t[:, 1], m[0]) if uv == 'skin' else swuv(uv, t + np.array([[0, 0], [0, 0], [.03, .03], [.03, .03]])))
    grp(g).add(VV, FF, NN, UU, mat or SKIN)
def shrink(L, d):
    """loop moved inwards by d (loops here are convex and run the same way round)"""
    L = np.array(L); a = np.roll(L, 1, 0); b = np.roll(L, -1, 0); t1 = nrm(L - a); t2 = nrm(b - L); n1 = np.stack([-t1[:, 1], t1[:, 0]], -1); n2 = np.stack([-t2[:, 1], t2[:, 0]], -1); m = nrm(n1 + n2); k = np.maximum((m * n1).sum(1, keepdims=True), .3); return [tuple(p) for p in L + m * d / k]
def frame(loop, w, off, dep, sw, mat=None):
    """flat ring just inside a hole, then turned inwards"""
    I = shrink(loop, w); rows = [(loop, off), (I, off)] + ([(I, off - dep)] if dep else []); n_ = len(loop)
    P = [surf(np.array(l)[:, 0], np.array(l)[:, 1], o) for l, o in rows]
    for a in range(len(rows) - 1):
        v = np.concatenate([P[a][0], P[a + 1][0]]); n = np.concatenate([P[0][1]] * 2) if a == 0 else np.concatenate([nrm(P[0][0] - P[1][0]) * -1] * 2); soup(v, [(n_ + i, n_ + (i + 1) % n_, (i + 1) % n_, i) for i in range(n_)], n, sw, mat)
    return I
def moulding(s0, s1, z0, z1, h, sw=None, off=0., ends=True):
    """raised strip along the skin, following its bends"""
    ss, _ = curve_lines(min(s0, s1), max(s0, s1), 0, 1); S = np.array(sorted([s0, *ss, s1])); b = min(h, (z1 - z0) * .3); pr = [(z0, 0), (z0 + b * .3, h), (z1 - b * .3, h), (z1, 0)] if LOD == 0 else [(z0, 0), (z0, h), (z1, h), (z1, 0)]
    R_ = [surf(S, np.full(len(S), z), off + o) for z, o in pr]; K = len(S)
    for i in range(len(pr) - 1):
        n = R_[i][1].copy(); n = n if i == 1 else nrm(n * .35 + np.array([0, 0, -1. if i == 0 else 1.])); v = np.concatenate([R_[i][0], R_[i + 1][0]]); F = [(k + 1, k, K + k, K + k + 1) for k in range(K - 1)]; soup(v, F, np.concatenate([n, n]), sw or 'alu')
    if ends and LOD < 2:
        for k, f in ((0, 1), (K - 1, -1)): q = np.array([R_[i][0][k] for i in range(4)]); nn = np.cross(q[1] - q[0], q[2] - q[1]); soup(q, [(0, 1, 2, 3)[::f]], np.tile(nrm(nn) * f, (4, 1)), sw or 'alu')

def arch_loop(y, side, r=ARCH, z0=.2):
    n = {0: 18, 1: 12, 2: 9}[LOD]; a0 = math.asin((z0 + .1 - R_WHEEL) / r) if False else 0; out = []
    pts = [(y + r * math.cos(t), R_WHEEL + r * math.sin(t)) for t in np.linspace(0, PI, n + 1)]; pts = [(y + r, z0)] + pts + [(y - r, z0)]; return [(side * sy(a), b) for a, b in pts]

# ------------------------------------------------------------ the bus
def shell():
    holes = []
    for sd in (1, -1):
        holes += [arch_loop(AX_F, sd), arch_loop(AX_R, sd)]
        if LOD < 2: holes += [rr_loop(sd * sy(a), sd * sy(b), SILL, HEAD, .055) for a, b in (WIN_R if sd > 0 else WIN_L)] + [rr_loop(sd * SCREEN[0], sd * SCREEN[1], SCREEN[2], SCREEN[3], .10, 4 if LOD == 0 else 2), rr_loop(sd * LAMP_F[0], sd * LAMP_F[1], LAMP_F[2], LAMP_F[3], .06)]
        if LOD < 2: holes += [rr_loop(sd * (S5 - REAR_WIN[0]), sd * (S5 - REAR_WIN[1]), REAR_WIN[2], REAR_WIN[3], .065)]
        if LOD == 0: holes += [rr_loop(sd * sy(a), sd * sy(b), c, d, .025, 2) for a, b, c, d in (SKIRT_R if sd > 0 else SKIRT_L)]
    if LOD < 2: holes += [rr_loop(-sy(a), -sy(b), .47, 2.365, .035) for a, b in DOORS]
    if LOD < 2: holes += [rr_loop(-GRILLE[1], GRILLE[1], GRILLE[2], GRILLE[3], .05)]
    if LOD == 0: holes += [rr_loop(-.90, .90, 2.36, 2.65, .035, 2)]
    out = [(-S5, Z0), (S5, Z0), (S5, ZT), (-S5, ZT)]; patch(out, holes, rim=(.005, .045) if LOD == 0 else ((0, .03) if LOD == 1 else None)); return holes
def roof():
    prof = [(0, 2.72), (.016, 2.765), (.05, 2.83), (.105, 2.89), (.19, 2.94), (.32, 2.98), (.52, 3.008), (.76, 3.024), (1., 3.028)]; prof = {0: prof, 1: [prof[i] for i in (0, 2, 4, 6, 8)], 2: [prof[i] for i in (0, 2, 5, 8)]}[LOD]
    ss, _ = curve_lines(0, S5, 0, 1); S = np.array(sorted({0., S5} | set(ss))); S = np.concatenate([-S[::-1], S[1:]]); base, _ = surf(S, np.full(len(S), ZT)); sk = np.stack([np.zeros(len(S)), np.clip(base[:, 1], -4.0, 3.9), base[:, 2]], -1)
    f = lambda t: float(np.interp(t, [q[0] for q in prof], [q[1] for q in prof]))
    pos = []; K = len(S)
    for t, z in prof: p = base + (sk - base) * t; p[:, 2] = z; pos.append(p)
    pos = np.array(pos); du = np.gradient(pos, axis=1); dv = np.gradient(pos, axis=0); N = nrm(np.cross(du, dv) * -1); N[-1] = (0, 0, 1); N *= np.sign(N[..., 2:] + 1e-9); N[0] = nrm(N[0] * .5 + surf(S, np.full(K, ZT))[1] * .5)
    x0, y0, x1, y1 = REG['roof']; VV, NN, UU, FF = [], [], [], []
    for i in range(len(prof) - 1):
        for k in range(K - 1):
            q = [(i, k + 1), (i, k), (i + 1, k), (i + 1, k + 1)]; P4 = np.array([pos[a] for a in q])
            if np.linalg.norm(P4[2] - P4[3]) < 1e-5: q = q[:3]; P4 = P4[:3]
            if abs(np.cross(P4[1] - P4[0], P4[2] - P4[0])).sum() < 1e-9: continue
            if np.cross(P4[1] - P4[0], P4[2] - P4[0])[2] < 0: q = q[::-1]; P4 = P4[::-1]
            FF.append(tuple(range(len(VV), len(VV) + len(q)))); VV += list(P4); NN += [N[a] for a in q]
            if i == 0 and LOD < 2 or i == 0: UU += list(uv_px(*np.array([(swbox('teal')[0] + 20 + (p[1] % .5) * 100, swbox('teal')[1] + 20 + (p[2] - 2.7) * 200) for p in P4]).T))
            else: UU += list(uv_px(x0 + (p[1] + 5.25) / 10.5 * (x1 - x0), y0 + (p[0] + 1.27) / 2.54 * (y1 - y0)) for p in P4)
    grp('Body').add(VV, FF, NN, UU, SKIN)
    zr = lambda x: f(1 - abs(x) / 1.15)
    if LOD < 2:
        for x in (-.72, -.36, 0, .36, .72) if LOD == 0 else (-.6, 0, .6): box((.055, 8.1, .016), (x, -.05, zr(x) + .004), 'cream', bev=.007, skip='-z')
    for y in (2.3, -2.4):       # ventilators
        box((.66, .62, .05), (0, y, 3.040), 'cream', bev=.014, skip='-z')
        if LOD == 0: box((.74, .70, .020), (0, y, 3.082), 'cream', bev=.008); box((.62, .58, .02), (0, y, 3.062), 'hole', bev=0, skip='-z,+z')
def glazing():
    if LOD == 2: return
    def pane(sa, sb, z0, z1, off, r=.03): patch(rr_loop(sa, sb, z0, z1, r, 2 if LOD == 0 else 1), off=off, uv='glassdark', mat='Glass', rim=None)
    for sd, W, OP in ((1, WIN_R, OPEN_R), (-1, WIN_L, OPEN_L)):
        for i, (a, b) in enumerate(W):
            L = rr_loop(sd * sy(a), sd * sy(b), SILL, HEAD, .055)
            if LOD == 1: frame(L, .028, -.012, 0, 'alu'); pane(*[sd * sy(q) for q in (a - .02, b + .02)], SILL + .02, HEAD - .02, -.02); m = (a + b) / 2; moulding(sd * sy(m + .014), sd * sy(m - .014), SILL + .02, HEAD - .02, .006, 'alu', -.016, False) if False else None
            else:
                frame(L, .026, -.012, .028, 'alu'); m = (a + b) / 2; A = a - .022; B = b + .022; opened = i in OP
                for (p, q, o) in ((A, m - .02, -.024), (m + .02 if not opened else A - .03, B if not opened else m - .05, -.036)):
                    lo, hi = SILL + .022, HEAD - .022; pane(sd * sy(p), sd * sy(q), lo, hi, o, .02)
                    for e in (p, q): c = e + (.012 if e == q else -.012); P_, N_ = surf(np.array([sd * sy(c)] * 2), np.array([lo, hi]), o); tube(P_, .011, 'alu', 4)
            # guard bars
            for z in (1.635, 1.765, 1.895) if LOD == 0 else (1.70, 1.86): P_, _ = surf(np.array([sd * sy(a - .004), sd * sy(b + .004)]), np.array([z, z]), -.004); tube(P_, .0085 if LOD == 0 else .012, 'rail', 6)
    for sd in (1, -1):
        L = rr_loop(sd * SCREEN[0], sd * SCREEN[1], SCREEN[2], SCREEN[3], .10, 4 if LOD == 0 else 2); I = frame(L, .022, .004, .050 if LOD == 0 else .035, 'rubber'); patch(shrink(L, .018), off=-.004, uv='glassdark', mat='Glass', rim=None)
        L = rr_loop(sd * (S5 - REAR_WIN[0]), sd * (S5 - REAR_WIN[1]), REAR_WIN[2], REAR_WIN[3], .065); frame(L, .020, .004, .050 if LOD == 0 else .035, 'rubber'); patch(shrink(L, .016), off=-.004, uv='glassdark', mat='Glass', rim=None)
def doors():
    if LOD == 2: return
    for a, b in DOORS:
        m = (a + b) / 2; s = lambda y: -sy(y); patch(rr_loop(s(a), s(b), .47, 2.365, .03), off=-.075, uv='hole', rim=None)
        L = rr_loop(s(a), s(b), .47, 2.365, .035)
        if LOD == 0: frame(L, .016, -.006, .03, 'rubber')
        for p, q in ((a - .016, m + .006), (m - .006, b + .016)):
            H_ = [rr_loop(s(p - .075), s(q + .075), 1.45, 2.24, .04, 2 if LOD == 0 else 1), rr_loop(s(p - .075), s(q + .075), .68, 1.27, .04, 2 if LOD == 0 else 1)]
            patch(rr_loop(s(p), s(q), .485, 2.35, .022, 2 if LOD == 0 else 1), H_, off=-.022, rim=(.004, .03))
            for h in H_:
                patch(shrink(h, -.004), off=-.036, uv='glassdark', mat='Glass', rim=None)
                if LOD == 0: frame(h, .012, -.020, .012, 'rubber')
            if LOD == 0:       # grab handle, hinge knuckles
                y = q + .040 if q > b + .1 else p - .040; P_, _ = surf(np.array([s(y)] * 4), np.array([1.02, 1.05, 1.62, 1.65]), np.array([-.022, .014, .014, -.022])); tube(bend(P_, 3, .02), .009, 'rail', 6)
                for z in (.72, 1.38, 2.18): e = p - .012 if y != p - .040 else q + .012; P_, _ = surf(np.array([s(e)] * 2), np.array([z - .045, z + .045]), -.016); tube(P_, .011, 'steel', 6)
        # step below
        box((.30, a - b - .04, .035), (-1.085, m, .455), 'steel', bev=.006); 
        if LOD == 0: box((.02, a - b - .04, .03), (-1.236, m, .455), 'ochre', bev=.004)
def arches():
    for y in (AX_F, AX_R):
        for sd in (1, -1):
            n = {0: 18, 1: 12, 2: 9}[LOD]; t = np.linspace(-.18, PI + .18, n + 1); Y, Z = y + (ARCH - .002) * np.cos(t), R_WHEEL + (ARCH - .002) * np.sin(t)
            if LOD < 2: P_, _ = surf(sd * sy(Y), Z, .002); tube(P_, .015, 'rubber', 6)
            x0, x1 = sd * 1.21, sd * .60; v = [(x0, a, b) for a, b in zip(Y, Z)] + [(x1, a, b) for a, b in zip(Y, Z)]; nn = [(0, -math.cos(q), -math.sin(q)) for q in t] * 2; K = n + 1; F = [(i, i + 1, K + i + 1, K + i) for i in range(n)]; soup(v, F if sd > 0 else [f[::-1] for f in F], nn, 'hole')
            q = [(x1, a, b) for a, b in zip(Y, Z)]; soup(q, [tuple(range(K)) if sd > 0 else tuple(range(K))[::-1]], [(sd, 0, 0)] * K, 'hole')
def under():
    for a, b in ((5.05, AX_F + .64), (AX_F - .64, AX_R + .64), (AX_R - .64, -5.05)): box((2.36, a - b, .04), (0, (a + b) / 2, .60), 'hole', bev=0, skip='+z')
    box((1.2, 10.0, .04), (0, 0, .66), 'hole', bev=0, skip='+z')
    if LOD == 2: return
    for x in (.43, -.43): box((.075, 9.7, .20), (x, 0, .50), 'frame', bev=.008, skip='+z')
    lathe([(0, -.62), (.06, -.62), (.07, -.2), (.19, -.14), (.21, 0), (.19, .14), (.07, .2), (.06, .62), (0, .62)], (0, AX_R, .47), (1, 0, 0), 14 if LOD == 0 else 7, 'oil'); box((1.5, .10, .10), (0, AX_F, .44), 'oil', bev=.02)
    tube([(0, AX_F - .8, .52), (0, AX_R + .2, .48)], .05, 'oil', 8)
    if LOD == 0:
        for sd in (1, -1):
            for y in (AX_F, AX_R):
                for k in range(3): box((.075, 1.25 - .3 * k, .016), (sd * .56, y, .40 - .018 * k), 'frame', bev=0)
        lathe([(0, -.55), (.20, -.55), (.225, -.52), (.225, .52), (.20, .55), (0, .55)], (.92, .72, .47), (0, 1, 0), 16, 'steel') if False else None
        tube(bend([(.55, 1.6, .42), (.62, -.6, .40), (.70, -3.2, .42), (.70, -5.12, .44)]), .042, 'oil', 8, caps=True)
        for x in (.62, -.62): box((.30, 1.0, .22), (x, .1, .44), 'frame', bev=.02)
    for y in (AX_F - .70, AX_R - .70):
        for sd in (1, -1): box((.36, .014, .42), (sd * 1.0, y, .40), 'flap', bev=.003)
def ends():
    # front bumper follows the bow of the skin
    def bumper(front):
        if front: S = np.array([-(S2 + .42), -(S2 + .02), -(S1 + S2) / 2, -S1, -.55, 0, .55, S1, (S1 + S2) / 2, S2 + .02, S2 + .42]); z0, z1, o = .36, .62, .066
        else: S = np.array([S3 - .32, S3 - .02, (S3 + S4) / 2, S4, S5 - .5, S5, S5 + .5, 2 * S5 - S4, 2 * S5 - (S3 + S4) / 2, 2 * S5 - S3 + .02, 2 * S5 - S3 + .32]); z0, z1, o = .42, .62, .060
        if LOD == 0:
            q = []; [q.extend([a, (a + b) / 2]) for a, b in zip(S, S[1:])]; S = np.array(q + [S[-1]])
        fade = np.ones(len(S)); fade[[0, -1]] = .25; pr = [(z0, -.01), (z0 + .012, .7 * o), (z0 + .035, o), (z1 - .09, o), (z1 - .078, o - .014), (z1 - .062, o - .014), (z1 - .05, o), (z1 - .02, o), (z1, .6 * o), (z1 + .004, -.02)]
        if LOD: pr = [(z0, -.01), (z0, o), (z1 - .092, o), (z1 - .048, o), (z1, o), (z1, -.02)]
        P_ = [surf(S, np.full(len(S), .80), o_ * fade)[0] for _, o_ in pr]
        for a, (z, _) in zip(P_, pr): a[:, 2] = z
        N_ = surf(S, np.full(len(S), .80))[1]; K = len(S)
        for i in range(len(pr) - 1):
            v = np.concatenate([P_[i], P_[i + 1]]); d = (pr[i + 1][0] - pr[i][0], pr[i + 1][1] - pr[i][1]); L = math.hypot(*d); n = nrm(N_ * (d[0] / L) + np.array([0, 0, -d[1] / L])); soup(v, [(k + 1, k, K + k, K + k + 1) for k in range(K - 1)], np.concatenate([n, n]), 'ochre' if i in ((2,) if LOD else (3, 4, 5)) else 'frame')
        for k, f in ((0, -1), (K - 1, 1)): q = np.array([p[k] for p in P_]); soup(q, [tuple(range(len(q)))[::f]], np.tile(np.array([0, -1. if front else 1., 0]), (len(q), 1)), 'frame')
    bumper(True); bumper(False)
    fr = lambda s, z, o=0.: surf(np.array(s, float), np.array(z, float), o)[0]
    if LOD == 2:        # lamps as flat pieces
        for sd in (1, -1):
            for x in (.70, .92): c = fr(sd * x, .89, .012); lathe([(.085, 0), (0, .01)], c, (0, 1, 0), 8, 'white', 'Lens')
            c = fr(sd * (S5 - 1.02), 1.02, .0); box((.14, .05, .46), c, 'red', 'Lamp_Red', bev=0); box((.145, .05, .13), c + np.array([0, -.004, .20]), 'amber'); c = fr(sd * 1.10, .89, .012); box((.10, .04, .14), c, 'amber')
        patch(rr_loop(-.47, .47, .74, 1.05, 0, 1), off=.006, uv='hole', rim=None)
        for z in (.80, .88, .96): moulding(-.45, .45, z, z + .035, .020, 'cream', .0, False)
        return
    sg = 20 if LOD == 0 else 10
    for sd in (1, -1):      # lamp recess: bowl, round lamps, corner indicator
        L = rr_loop(sd * LAMP_F[0], sd * LAMP_F[1], LAMP_F[2], LAMP_F[3], .06); patch(L, off=-.045, uv='frame', rim=None); LOD == 0 and frame(L, .010, .003, .02, 'alu')
        for x, r in ((.672, .098), (.895, .086)):
            c = fr(sd * x, .89, -.042); ax = (0, 1, .0)
            lathe([(r, 0), (r, .040), (r - .006, .046), (r - .012, .040)], c, ax, sg, 'chrome'); lathe([(.018, .004), (r * .6, .010), (r - .012, .036)][::-1] if False else [(r - .012, .036), (r * .62, .012), (.020, .005), (0, .005)], c, ax, sg, 'chrome')
            if LOD == 0: lathe([(.020, .005), (.020, .020), (0, .026)], c, ax, 8, 'white')
            pr = [(r - .010, .037), (r * .8, .048), (r * .45, .056), (0, .059)] if LOD == 0 else [(r - .010, .037), (0, .055)]; lathe(pr, c, ax, sg, 'white', 'Lens')
        p, n = surf(np.array([sd * 1.082] * 1), np.array([.89]), -.045); L = rr_loop(sd * 1.015, sd * 1.15, .795, .985, .03, 2 if LOD == 0 else 1); patch(L, off=-.006, uv='amber', mat='Lamp_Amber', rim=(.006, .035))
        for z in (.35,): pass
        c = fr(sd * .72, .80, .060); c[2] = .49; lathe([(.058, -.03), (.058, .004), (.050, .012), (.044, .004)], c, (0, 1, 0), 14 if LOD == 0 else 8, 'frame'); lathe([(.046, .004), (.025, .012), (0, .014)], c, (0, 1, 0), 14 if LOD == 0 else 8, 'white', 'Lens')
        # tail lamps: a black tray with three round lamps, reflector below
        cx = sd * (S5 - 1.03); L = rr_loop(sd * (S5 - .955), sd * (S5 - 1.105), .76, 1.335, .05); patch(L, off=.014, uv='frame', rim=(.006, .03)); c = lambda z, o=.014: fr(cx, z, o)
        for z, mt, sw in ((1.255, 'Lamp_Amber', 'amber'), (1.115, 'Lamp_Red', 'red'), (.975, 'Lamp_Red', 'red'), (.84, SKIN, 'white')):
            r = .062 if z > .9 else .046; lathe([(r + .007, 0), (r + .007, .014), (r + .001, .020), (r - .003, .014)], c(z), (0, -1, 0), 14 if LOD == 0 else 8, 'chrome')
            pr = [(r - .002, .014), (r * .92, .026), (r * .72, .032), (r * .62, .029), (r * .5, .034), (0, .038)] if LOD == 0 else [(r - .002, .014), (0, .034)]; lathe(pr, c(z), (0, -1, 0), 14 if LOD == 0 else 8, sw, mt)
        c_ = fr(sd * (S5 - .78), .80, .062); c_[2] = .52; box((.16, .012, .05), c_, 'red', 'Lamp_Red', bev=.003)
        # roof-edge markers and side repeaters
        c_ = fr(sd * (C1 - .02), 2.60, .006); box((.10, .05, .035), c_, 'amber', 'Lamp_Amber', bev=.010); c_ = fr(sd * (S5 - .92), 2.62, .006); box((.10, .04, .035), c_, 'red', 'Lamp_Red', bev=.010)
        for y in (4.30, .28, -4.5): c_ = fr(sd * sy(y if (sd > 0 or y != .28) else .34), .955 if y != 4.3 else 1.21, .006); box((.022, .11, .045), c_, 'amber', 'Lamp_Amber', bev=.007)
    # grille: dark hole with body-coloured slats and an upright badge-free spine
    L = rr_loop(-GRILLE[1], GRILLE[1], GRILLE[2], GRILLE[3], .05); patch(L, off=-.07, uv='hole', rim=None); LOD == 0 and frame(L, .014, .004, .03, 'alu')
    for k in range(5 if LOD == 0 else 3): z = GRILLE[2] + .045 + k * (.055 if LOD == 0 else .11); moulding(-.455, .455, z, z + .026, .020, 'cream', -.022, False)
    if LOD == 0:
        for s in (-.235, 0, .235): moulding(s - .012, s + .012, GRILLE[2] + .01, GRILLE[3] - .01, .016, 'frame', -.026, False)
        for s in (-.30, .30): c_ = fr(s, .8, .07); c_[2] = .39; tube(bend([c_ + [0, -.10, 0], c_ + [0, .0, 0], c_ + [0, 0, -.06], c_ + [0, -.10, -.06]], 3, .02), .013, 'ochre', 6)
        # wipers
        for sd in (1, -1):
            a = fr(sd * .16, 1.255, .02); b = fr(sd * .62, 1.60, .030); c0 = fr(sd * .40, 1.37, .022); c1 = fr(sd * .86, 1.86, .022); lathe([(.022, -.02), (.022, .012), (0, .016)], a, (0, 1, 0), 8, 'frame'); tube([a, b], .007, 'frame', 5); tube([a + [.03 * sd, 0, 0], b + [.03 * sd, 0, -.01]], .005, 'frame', 4); tube([c0, (c0 + c1) / 2 + [0, .008, 0], c1], .009, 'rubber', 4)
    # rear plate lamp and handles
    box((.52, .02, .13), fr(S5, 1.00, .006) * [1, 1, 0] + [0, 0, .915], 'frame', bev=.004)
def plates():
    # number plates, own blank picture
    for f in (1, -1):
        p = surf(np.array([0. if f > 0 else S5]), np.array([.80]), .074 if f > 0 else .018)[0][0]; p[2] = .50 if f > 0 else .915; w, h = .25, .055; q = np.array([[-w, 0, -h], [w, 0, -h], [w, 0, h], [-w, 0, h]]) * [-f, 1, 1] + p; P_ = np.array(q)
        if LOD == 0: grp('Body').add(P_, [(0, 1, 2, 3)], np.tile([0, f, 0], (4, 1)), [(0, 0), (1, 0), (1, 1), (0, 1)], 'Plate')
        else: soup(P_, [(0, 1, 2, 3)], np.tile([0, f, 0], (4, 1)), 'ochre')
def boards():
    if LOD == 2:
        for n, b in BOARDS.items():
            if n not in ('Board_Front', 'Board_Rear'): sl, sr = board_s(b); patch(rr_loop(sl, sr, b[2], b[3], 0), off=.008, uv='cream' if n != 'Board_Route_Left' and n != 'Board_Route_Right' else 'glassdark', rim=None, lines=False)
        return
    for n, b in BOARDS.items():
        sl, sr = board_s(b); z0, z1 = b[2], b[3]; bx = b[5]; deep = LOD == 0 and n == 'Board_Front'
        patch(rr_loop(sl, sr, z0, z1, .012, 2 if LOD == 0 else 1), off=-.028 if deep else (.006 if LOD == 0 else .004), mat='Board_Blank', rim=None, board=(sl, sr, z0, z1, bx))
        if LOD == 0 and not deep: L = rr_loop(sl, sr, z0, z1, .012, 2); frame_out(L, .010, .010)
    if LOD == 0:
        L = rr_loop(-.90, .90, 2.36, 2.65, .035, 2); I = frame(L, .020, .006, .034, 'rubber'); patch(rr_loop(-.90, .90, 2.36, 2.65, .035, 2), off=-.034, uv='hole', rim=None); patch(shrink(L, .016), off=.0, uv='glassdark', mat='Glass', rim=None)
def frame_out(L, w, h):
    O = shrink(L, -w); n_ = len(L); A, na = surf(*np.array(O).T, .0); B, nb = surf(*np.array(O).T, h); C, _ = surf(*np.array(L).T, h); d = nrm(A - C); R4 = [(i, (i + 1) % n_, n_ + (i + 1) % n_, n_ + i) for i in range(n_)]; s = np.sign(sum((a[0] * b[1] - b[0] * a[1]) for a, b in zip(L, L[1:] + L[:1])))
    f = 1
    q = np.concatenate([B, C]); t = np.cross(q[1] - q[0], q[n_] - q[0]); f = 1 if t.dot(nb[0]) > 0 else -1; soup(q, [r[::f] for r in R4], np.concatenate([nb, nb]), 'alu'); soup(np.concatenate([A, B]), [r[::f] for r in R4], np.concatenate([d, d]), 'alu')
def trims():
    s = lambda sd, y: sd * sy(y)
    # rain gutter all round the roof edge, rub rails along the skirt, belt rail under the windows
    if LOD == 2: return
    moulding(-S2 + .0, -(S3 - .02), 2.675, 2.700, .018, 'alu') if False else None
    for sd in (1, -1):
        a, b = sorted((s(sd, 4.80), s(sd, -4.95))); moulding(a, b, 2.672, 2.702, .018, 'teal')
        gaps = [(AX_F + ARCH + .03, AX_F - ARCH - .03), (AX_R + ARCH + .03, AX_R - ARCH - .03)] + ([(p + .02, q - .02) for p, q in DOORS] if sd < 0 else [])
        def runs(z, y0, y1, gaps):
            c = y0; out = []
            for p, q in sorted(gaps, key=lambda t: -t[0]):
                if c - p > .06: out.append((c, p))
                c = min(c, q)
            if c - y1 > .06: out.append((c, y1))
            return out
        hg = [(p + .01, q - .01) for p, q, *_ in (SKIRT_R if sd > 0 else SKIRT_L)]
        for z, h, gp in ((.955, .014, gaps), (.425, .012, gaps)) + (((1.452, .010, gaps[2:] if sd < 0 else []),) if LOD == 0 else ()):
            for p, q in runs(z, 4.80, -4.96, gp): a, b = sorted((s(sd, p), s(sd, q))); moulding(a, b, z - .016, z + .016, h, 'alu')
        if LOD == 0:
            for a, b, z0, z1 in (SKIRT_R if sd > 0 else SKIRT_L):       # skirt hatches
                patch(rr_loop(s(sd, a - .007), s(sd, b + .007), z0 + .007, z1 - .007, .02, 2), off=-.003, rim=(.003, .02)); patch(rr_loop(s(sd, a), s(sd, b), z0, z1, .02, 2), off=-.03, uv='hole', rim=None)
                for y in (a - .12, b + .12): c = surf(np.array(s(sd, y)), np.array(z1 - .055), .003)[0]; box((.016, .07, .030), c, 'frame', bev=.004); c = surf(np.array(s(sd, y)), np.array(z0 + .02), .0)[0]; box((.014, .09, .022), c, 'steel', bev=.004)
    if LOD == 0:
        c = surf(np.array(s(1, 3.80)), np.array(1.40), .012)[0]; box((.022, .13, .032), c, 'frame', bev=.006); c = surf(np.array(s(1, -3.10)), np.array(1.33), .012)[0]; box((.026, .15, .034), c, 'red', bev=.006)
        # grab bar beside the cab door, mounting step
        P_, _ = surf(np.array([s(1, 3.63)] * 4), np.array([1.20, 1.23, 1.75, 1.78]), np.array([0, .045, .045, 0])); tube(bend(P_, 3, .03), .011, 'rail', 6)
def extras():
    # mirrors on tube arms
    for sd in (1, -1):
        a = surf(np.array(sd * (S1 + .05)), np.array(2.42), 0.)[0]; b = a + np.array([sd * .24, .30, .03]); c = b + np.array([sd * .10, .02, -.22])
        a2 = surf(np.array(sd * (S1 + .05)), np.array(1.42), 0.)[0]
        if LOD < 2:
            tube(bend([a, b, c + [0, 0, .06], c + [0, 0, -.30]], 4, .08), .013, 'frame', 7)
            if LOD == 0: lathe([(.035, -.01), (.035, .010), (0, .014)], a, (sd * .5, 1, 0), 10, 'frame')
        R = rot('z', sd * .18); box((.23, .075, .40), c + [0, 0, -.10], 'plastic', bev=.030, R=R)
        q = np.array([[-.095, 0, -.175], [.095, 0, -.175], [.095, 0, .175], [-.095, 0, .175]]) @ R.T + c + np.array([0, 0, -.10]) + R @ np.array([0, -.0385, 0]); LOD < 2 and soup(q, [(0, 1, 2, 3)], np.tile(R @ np.array([0, -1., 0]), (4, 1)), 'mirror')
    else_ = LOD == 2
    if else_:
        for sd in (1, -1): a = surf(np.array(sd * (S1 + .05)), np.array(2.42), 0.)[0]; tube([a, a + np.array([sd * .30, .31, .02])], .018, 'frame', 3)
    y = lambda z: surf(np.array(S5), np.array(z), .085)[0][1]
    for x in (.40, .72): P_ = [(x, y(.72) + .09, .72), (x, y(.72), .74), (x, y(1.5), 1.5), (x, y(2.4), 2.4), (x, y(2.72) - .0, 2.80), (x, -4.98, 3.015), (x, -4.72, 3.02)]; tube(bend(P_, 3, .08), .014, 'rail', 7)
    for z in np.arange(.90, 2.75, .29 if LOD == 0 else .58): tube([(.40, y(z), z), (.72, y(z), z)], .012, 'rail', 6)
    if LOD == 0:
        for x in (.40, .72):
            for z in (1.40, 2.33): tube([(x, y(z) + .10, z), (x, y(z), z)], .010, 'rail', 5)
def person(x, y, z, shirt, hair='hair', turn=0., woman=False, lean_=0.):
    """light seated shape: chest, neck, head, hair, thighs"""
    R = rot('z', turn); at = np.array([x, y, z]); sgm = 8 if LOD == 0 else 5
    def ell(c, r, sw, n=sgm, m=5 if LOD == 0 else 3, t0=0., t1=PI, tilt=0.):
        th = np.linspace(t0, t1, m + 1); ph = np.linspace(0, 2 * PI, n + 1); v = np.array([[math.sin(a) * math.cos(b), math.sin(a) * math.sin(b), math.cos(a)] for a in th for b in ph]); Rt = R @ rot('x', tilt); nn = nrm(v / np.array(r)) @ Rt.T; v = (v * r) @ Rt.T + (R @ np.array(c)) + at; K = n + 1; F = [(i * K + k, (i + 1) * K + k, (i + 1) * K + k + 1, i * K + k + 1) for i in range(m) for k in range(n)]; x0, y0, x1, y1 = swbox(sw); ou, ov = rr.random() * .4, rr.random() * .4; uv = uv_px(x0 + 10 + (np.tile(np.abs(ph / PI - 1), m + 1) * .6 + ou) * (x1 - x0 - 20), y0 + 10 + (np.repeat(th / PI, K) * .6 + ov) * (y1 - y0 - 20)); grp('Body').add(v, F, nn, uv, SEAT if LOD == 0 else SKIN)
    ell((0, .0 + lean_, .30), (.195, .125, .34), shirt); ell((0, .0 + lean_, .50), (.215, .095, .10), shirt, m=4 if LOD == 0 else 2)
    ell((0, .03 + lean_, .775), (.076, .096, .118), 'skin'); ell((0, .012 + lean_, .64), (.05, .052, .10) if LOD == 0 else (.055, .056, .13), 'skin', 6 if LOD == 0 else 5, 3 if LOD == 0 else 2)
    ell((0, .008 + lean_, .800), (.086, .104, .112), hair, m=3, t1=PI * .52, tilt=.45)
    if LOD == 0:        # eyes, moustache, nose
        hc, hr = np.array([0, .03 + lean_, .775]), np.array([.076, .096, .118])
        def on(x_, z_, k=1.): return hc + [x_, k * hr[1] * math.sqrt(max(0, 1 - (x_ / hr[0]) ** 2 - ((z_ - hc[2]) / hr[2]) ** 2)), z_ - hc[2]]
        def put(P_, F_, sw): P_ = np.array(P_) @ R.T + at; soup(P_, F_, np.tile(R @ np.array([0, 1., 0]), (len(P_), 1)), sw, SEAT)
        for q in (.030, -.030): put([on(q + .013, .786), on(q - .013, .786), on(q - .011, .797), on(q + .011, .797)], [(0, 1, 2, 3)], 'hair')
        if not woman: put([on(.027, .731), on(-.027, .731), on(-.012, .742), on(.012, .742)], [(0, 1, 2, 3)], 'hair')
        nb = [on(.013, .748), on(-.013, .748), on(0, .788)]; put(nb + [nb[0] * [0, 1, 1] + [0, .018, .004]], [(0, 1, 3), (1, 2, 3), (2, 0, 3)], 'skin')
    if LOD == 0 and woman: ell((0, -.095 + lean_, .74), (.055, .045, .055), hair, 5, 3)
    if LOD == 0:
        for sd in (1, -1): ell((sd * .215, .05 + lean_, .36), (.048, .055, .17), shirt, 5, 3, tilt=.3)
def seat2(x, y, w=.86, back='rexine'):
    mt = SEAT if LOD == 0 else None
    if LOD == 0: box((w, .42, .10), (x, y, 1.42), 'rexine', mt, bev=.03); R = rot('x', .16); [box((w / 2 - .02, .075, .50), (x + q * w / 4, y - .25, 1.70), 'rexine', mt, bev=.03, R=R) for q in (1, -1)]; tube(bend([(x - w / 2 + .02, y - .30, 1.45), (x - w / 2 + .02, y - .33, 2.0), (x + w / 2 - .02, y - .33, 2.0), (x + w / 2 - .02, y - .30, 1.45)], 3, .05), .014, 'rail', 5, mt); None
    else: box((w, .09, .62), (x, y - .26, 1.69), 'rexine', skip='-z'); box((w, .40, .10), (x, y, 1.42), 'rexine', skip='-z,-y')
def interior():
    if LOD == 2: return
    mt = SEAT if LOD == 0 else None
    # lining: the wall from inside, with the window holes, and the ceiling
    ends_ = [(-S5 + .001, 1.15), (S5 - .001, 1.15), (S5 - .001, 2.70), (-S5 + .001, 2.70)]; H_ = []
    for sd in (1, -1): H_ += [rr_loop(sd * sy(a - .026), sd * sy(b + .026), SILL + .026, HEAD - .026, .03 if LOD == 0 else 0, 1) for a, b in (WIN_R if sd > 0 else WIN_L)] + [rr_loop(sd * (SCREEN[0] + .02), sd * (SCREEN[1] - .02), SCREEN[2] + .02, SCREEN[3] - .02, .07, 1), rr_loop(sd * (S5 - REAR_WIN[0] - .02), sd * (S5 - REAR_WIN[1] + .02), REAR_WIN[2] + .02, REAR_WIN[3] - .02, .04, 1)]
    H_ += [rr_loop(-sy(a), -sy(b), 1.05 - .2, 2.365, 0) for a, b in DOORS]; q = LOD
    patch(ends_, H_, off=-.052, uv='inner', mat=mt, rim=None, flip=True)
    box((2.32, 9.9, .03), (0, -.05, 2.70), 'inner', mt, bev=0, skip='+z,+x,-x,+y,-y'); box((2.34, 9.0, .04), (0, -.45, 1.145), 'floor', mt, bev=0, skip='-z,+x,-x')
    box((2.3, .8, .04), (0, 4.45, .92), 'floor', mt, bev=0, skip='-z')
    box((2.16, .34, .34), (0, 4.74, 1.16), 'dash', mt, bev=.05); box((.62, .95, .42), (-.12, 4.15, 1.12), 'dash', mt, bev=.08)       # dash and engine cover
    # driver on the right
    dx = .66
    box((.48, .46, .12), (dx, 3.98, 1.33), 'brown', mt, bev=.04); box((.46, .10, .62), (dx, 3.72, 1.66), 'brown', mt, bev=.04, R=rot('x', .14)); person(dx, 3.92, 1.38, 'khaki', lean_=.03)
    ax = nrm(np.array([0, -.45, 1.])); c = np.array([dx, 4.44, 1.60]); u = np.array([1., 0, 0]); w = np.cross(ax, u); n = 20 if LOD == 0 else 10; P_ = [c + (u * math.cos(t) + w * math.sin(t)) * .235 for t in np.linspace(0, 2 * PI, n + 1)]; tube(P_, .014, 'plastic', 6, mt); tube([c, c - ax * .42 + [0, .1, 0]], .025, 'plastic', 6, mt)
    for t in (.3, 2.84, 4.71): tube([c - ax * .02, c + (u * math.cos(t) + w * math.sin(t)) * .235], .009, 'plastic', 4, mt)
    if LOD == 0:
        for sd in (1, -1): a = np.array([dx + sd * .215, 3.99, 1.80]); e = np.array([dx + sd * .26, 4.14, 1.60]); h = c + np.array([sd * .20, -.01, .03]); tube([a, e], .045, 'khaki', 6, mt); tube([e, h], .034, 'skin', 6, mt)
    ys_ = np.arange(2.95, -4.7, -.79); seats = []
    for i, y in enumerate(ys_):
        seat2(.66, y); seats += [(.45, y), (.86, y)]
        if not any(a + .15 > y > b - .25 for a, b in DOORS): seat2(-.66, y); seats += [(-.45, y), (-.86, y)]
    r = random.Random(21); r.shuffle(seats); cl = ['shirtA', 'shirtB', 'sareeA', 'sareeB', 'ochre', 'shirtA', 'brown', 'teal']
    seats.sort(key=lambda q: -abs(q[0]) + r.random() * .5)
    for i, (x, y) in enumerate(seats[:13 if LOD == 0 else 15]): person(x, y - .06, 1.45, cl[i % len(cl)], turn=r.uniform(-.35, .35), woman=cl[i % len(cl)].startswith('saree'), lean_=r.uniform(-.02, .05))
    if LOD == 0:
        for x in (.34, -.34): tube([(x, 3.4, 2.52), (x, -4.7, 2.52)], .014, 'rail', 6, mt)
        for x, y in ((.34, 2.6), (-.34, 1.55), (.34, -.6), (-.34, -2.8), (-.34, 2.75), (.34, -3.9)): tube([(x, y, 1.05), (x, y, 2.52)], .015, 'rail', 6, mt)
        patch(rr_loop(-1.18, 1.18, 2.12, 2.30, 0), off=-.03, uv='glassdark', mat=mt, rim=None)        # tinted sun strip

def wheels():
    sg = {0: 36, 1: 22, 2: 16}[LOD]; W = W_TYRE / 2; R_ = R_WHEEL
    def tyre(g, x, walls=(1, -1)):
        if LOD == 0:
            pr = [(.283, -W + .035), (.300, -W + .012), (.36, -W + .001), (.43, -W), (.482, -W + .014), (.505, -W + .034)]; vv = [0, .10, .38, .66, .88, 1.]
            tr = [(.505, -W + .034), (.514, -W + .06), (R_, 0), (.514, W - .06), (.505, W - .034)]; lathe(tr, (x, 0, 0), (1, 0, 0), sg, None, g=g, uv=('tread', 10, [0, .12, .5, .88, 1]), crease=50); hf = pr[::-1]
            1 in walls and lathe([(r, -a) for r, a in hf], (x, 0, 0), (1, 0, 0), sg, None, g=g, uv=('wall', 5, vv[::-1]), crease=60); -1 in walls and lathe(pr, (x, 0, 0), (1, 0, 0), sg, None, g=g, uv=('wall', 5, vv), crease=60)
        else: tr = [(.48, -W), (R_, -W * .62), (R_, W * .62), (.48, W)] if LOD == 1 else [(R_ * .95, -W), (R_, -W * .6), (R_, W * .6), (R_ * .95, W)]; lathe(tr, (x, 0, 0), (1, 0, 0), sg, None, g=g, uv=('tread', 8 if LOD == 1 else 4, [0, .2, .8, 1]), crease=50)
    def face(g, x, d, sd):       # whole wheel face from its picture
        r_ = .48 if LOD == 1 else R_ * .95; ph = np.linspace(0, 2 * PI, sg + 1)[:-1]; q = np.array([[0, math.cos(a) * r_, math.sin(a) * r_] for a in ph]); x0, y0, x1, y1 = REG['rimface']; m = (np.array([x0 + x1, y0 + y1]) / 2); hh = (x1 - x0) / 2 * .97; rings = [(1., 0.), (.55, .0), (.50, d), (0, d)] if LOD == 1 else [(1., 0.)]
        V_, U_, N_ = [], [], []
        for k, dd in rings: V_ += [p * [0, k, k] + [x + sd * dd, 0, 0] for p in q]; U_ += [uv_px(m[0] + p[1] / r_ * k * hh, m[1] - p[2] / r_ * k * hh) for p in q]; N_ += [(sd, 0, 0)] * sg
        if LOD == 1: F = [(i * sg + a, i * sg + (a + 1) % sg, (i + 1) * sg + (a + 1) % sg, (i + 1) * sg + a) for i in range(2) for a in range(sg)] + [tuple(range(2 * sg, 3 * sg))]
        else: F = [tuple(range(sg))]
        grp(g).add(V_, [f if sd > 0 else f[::-1] for f in F], N_, U_, SKIN)
    for nm, y, sd in (('Wheel_Front_L', AX_F, -1), ('Wheel_Front_R', AX_F, 1), ('Wheel_Rear_L', AX_R, -1), ('Wheel_Rear_R', AX_R, 1)):
        rear = 'Rear' in nm; off = .155 if rear else 0.; PIV[nm] = (sd * (.905 if rear else 1.055), y, R_WHEEL); ax = (sd, 0, 0); X = sd * off
        tyre(nm, X, (sd,) if rear else (1, -1))
        if rear: tyre(nm, -X, (-sd,))
        if LOD: face(nm, X + sd * W * (.98 if LOD == 1 else 1), -.09 if rear else -.02, sd); continue
        # steel disc wheel: rim lip and well, disc (dished in at the rear, out at the front), hub, nuts, hand holes
        lip = W - .012; w0 = -.10 if rear else .012
        lathe([(.268, -lip), (.286, -lip + .004), (.292, -lip - .006)][::-1], (X, 0, 0), ax, sg, 'rim', g=nm) if not rear else None
        lathe([(.292, lip - .02), (.296, lip + .004), (.288, lip + .010), (.278, lip), (.262, lip - .030), (.255, lip - .075), (.250, w0 + .02)], (X, 0, 0), ax, sg, 'rim', g=nm, crease=50)
        disc = [(.250, w0 + .02), (.240, w0), (.205, w0 - .004 if rear else w0 + .035), (.165, w0 - .006 if rear else w0 + .060), (.105, w0 - .006 if rear else w0 + .060)]; lathe(disc, (X, 0, 0), ax, sg, 'rim', g=nm, crease=50)
        h0 = disc[-1][1]; lathe([(.112, h0), (.108, h0 + (.12 if rear else .045)), (.095, h0 + (.135 if rear else .058)), (.045, h0 + (.14 if rear else .062)), (.04, h0 + (.15 if rear else .07)), (0, h0 + (.152 if rear else .072))], (X, 0, 0), ax, 20, 'hub', g=nm, crease=40)
        for k in range(8):       # hand holes
            a = 2 * PI * k / 8 + .2; c = np.array([X + sd * (np.interp(.212, [.205, .240], [disc[2][1], w0]) + .004), .213 * math.cos(a), .213 * math.sin(a)]); slope = np.array([sd, 0, 0]) if rear else nrm(np.array([sd * .72, .6 * math.cos(a), .6 * math.sin(a)])); lathe([(.021, 0), (0, .0008)], c, slope, 8, 'hole', g=nm)
        for k in range(10): a = 2 * PI * k / 10; c = np.array([X + sd * h0, .137 * math.cos(a), .137 * math.sin(a)]); lathe([(.0155, 0), (.0155, .020), (.009, .024), (.009, .036), (0, .037)], c, ax, 6, 'hub', g=nm)
        if rear: lathe([(.25, w0 + .02), (.25, -.25)][::-1], (X, 0, 0), ax, 20, 'hole', g=nm)

# ------------------------------------------------------------ out
PIV = {}
IMG = {}
def image(f, nc=False):
    if f not in IMG: im = bpy.data.images.load(os.path.join(CACHE, f)); im.colorspace_settings.name = 'Non-Color' if nc else 'sRGB'; IMG[f] = im
    return IMG[f]
def material(name):
    m = bpy.data.materials.new(name); m.use_nodes = True; nt = m.node_tree; b = next(x for x in nt.nodes if x.type == 'BSDF_PRINCIPLED'); L = nt.links; t = '' if LOD == 0 else f'_lod{LOD}'; m.use_backface_culling = name != 'Glass'
    def tx(f, nc=False): n = nt.nodes.new('ShaderNodeTexImage'); n.image = image(f, nc); return n.outputs[0]
    if name in (SKIN, SEAT):
        L.new(tx(f'bus_town_col{t}.jpg'), b.inputs['Base Color']); s = nt.nodes.new('ShaderNodeSeparateColor'); L.new(tx(f'bus_town_orm{t}.jpg', True), s.inputs[0]); L.new(s.outputs[1], b.inputs['Roughness']); L.new(s.outputs[2], b.inputs['Metallic'])
        if LOD < 2 and name == SKIN: n = nt.nodes.new('ShaderNodeNormalMap'); n.inputs[0].default_value = 1.; L.new(tx(f'bus_town_nrm{t}.jpg', True), n.inputs['Color']); L.new(n.outputs[0], b.inputs['Normal'])
        return m
    if name in ('Board_Blank', 'Plate'): L.new(tx('bus_town_boards.png' if name == 'Board_Blank' else 'bus_town_plate.png'), b.inputs['Base Color']); b.inputs['Roughness'].default_value = .42; return m
    col, r, al, em = {'Glass': ((.012, .020, .021), .03, .34, 0), 'Lens': ((.80, .84, .88), .04, .30 if LOD == 0 else 1., 0), 'Lamp_Red': ((.48, .006, .008), .12, 1, .05), 'Lamp_Amber': ((.75, .21, .006), .14, 1, .05)}[name]
    b.inputs['Base Color'].default_value = (*col, 1); b.inputs['Roughness'].default_value = r; b.inputs['Alpha'].default_value = al
    if al < 1: m.surface_render_method = 'BLENDED'
    if em: b.inputs['Emission Color'].default_value = (*col, 1); b.inputs['Emission Strength'].default_value = em * 2
    return m
def finish():
    order = [SKIN, SEAT, 'Glass', 'Lens', 'Lamp_Red', 'Lamp_Amber', 'Board_Blank', 'Plate']; MT = {}; root = bpy.data.objects.new('bus_town', None); bpy.context.scene.collection.objects.link(root); objs = [root]; rep = {}
    for g, p in G.items():
        v, n, uv = np.concatenate(p.v), np.concatenate(p.n), np.concatenate(p.uv); piv = np.array(PIV.get(g, (0, 0, 0)), float); me = bpy.data.meshes.new(g); me.from_pydata(v.tolist(), [], p.f); used = [m for m in order if m in p.m]
        for m in used: MT.setdefault(m, None); MT[m] = MT[m] or material(m); me.materials.append(MT[m])
        me.polygons.foreach_set('material_index', [used.index(m) for m in p.m]); li = np.empty(len(me.loops), int); me.loops.foreach_get('vertex_index', li); ul = me.uv_layers.new(name='UVMap'); ul.data.foreach_set('uv', uv[li].astype(np.float32).ravel()); me.shade_smooth(); me.normals_split_custom_set(nrm(n)[li].tolist())
        o = bpy.data.objects.new(g, me); bpy.context.scene.collection.objects.link(o); o.location = piv; o.parent = root; objs.append(o); t = {}
        for f, m in zip(p.f, p.m): t[m] = t.get(m, 0) + len(f) - 2
        rep[g] = t
    if LOD == 0:        # empty places: middle of each lettering panel (its +Z looks outwards after export, +X is the reading direction) and the flag foot
        from mathutils import Matrix
        for n_, b in BOARDS.items():
            sl, sr = board_s(b); s_, z = (sl + sr) / 2, (b[2] + b[3]) / 2; p, nn = surf(np.array(s_), np.array(z), .012); x = surf(np.array(sr), np.array(z))[0] - surf(np.array(sl), np.array(z))[0]; x = nrm(x); up = np.cross(nn, x); e = bpy.data.objects.new(n_, None); bpy.context.scene.collection.objects.link(e); e.parent = root
            e.matrix_local = Matrix(((x[0], -nn[0], up[0], p[0]), (x[1], -nn[1], up[1], p[1]), (x[2], -nn[2], up[2], p[2]), (0, 0, 0, 1))); objs.append(e)
        for n_, p in (('Flag_Front', (.98, 4.05, 2.915)), ('Flag_Rear', (.98, -4.25, 2.905))): e = bpy.data.objects.new(n_, None); e.location = p; bpy.context.scene.collection.objects.link(e); e.parent = root; objs.append(e)
    tot = sum(sum(t.values()) for t in rep.values()); mats = sorted({m for t in rep.values() for m in t}); print('LOD', LOD, 'TRIS', tot, 'MATS', len(mats), mats); [print('   ', g, sum(t.values()), t) for g, t in rep.items()]; return objs
TOP = {}
def make(lod):
    global LOD
    LOD = lod; bpy.ops.wm.read_factory_settings(use_empty=True); G.clear(); PIV.clear(); IMG.clear(); rr.seed(5); last = 0
    for fn in (shell, roof, glazing, doors, arches, under, ends, plates, boards, trims, extras, interior, wheels):
        fn(); now = sum(len(f) - 2 for p in G.values() for f in p.f); TOP[fn.__name__] = now - last; last = now
    print('PARTS', TOP); return finish()
def export(objs):
    bpy.ops.object.select_all(action='DESELECT'); bpy.context.view_layer.update()
    for o in objs: o.select_set(True)
    p = os.path.join(OUT, 'bus_town' + ('' if LOD == 0 else f'_lod{LOD}') + '.glb'); bpy.ops.export_scene.gltf(filepath=p, export_format='GLB', use_selection=True, export_yup=True, export_image_format='AUTO', export_tangents=False, export_animations=False, export_extras=False, export_vertex_color='NONE'); print('WROTE', p, os.path.getsize(p))
if __name__ == '__main__':
    a = sys.argv[sys.argv.index('--') + 1:]
    for l in ((0, 1, 2) if a[0] == 'all' else (int(a[0]),)): export(make(l))
