"""Painted lorry, shapes. Our own design: a coach-built flat-front cab with a painted crown and high ribbed sides.
Blender: +X right (driver), +Y ahead, +Z up, metres, wheels stand on z = 0."""
import bpy, bmesh, math, random, sys, os
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kmlib as K
from kmlib import V, Matrix, PI
from veh_lorry_art import RECT, SPAN, TRIMS, SIGN, N as SHEET
LV = 0                     # 0 near, 1 middle
WHEEL_R = .52; FRONT_Y = 2.45; REAR_Y = -2.0; FX = .96; RX = .935
FRONT, SIDE, HW = 3.62, 1.15, 1.02            # cab front plane, cab side plane, half width of the flat front
Y0, Y1 = -3.70, 1.856                         # load body
MARKS = {}

def _mat(name):
    m = bpy.data.materials.get(name)
    if not m: m = bpy.data.materials.new(name); m.use_nodes = True
    return m
K.mat = _mat
_rr = K.rrect
def rrect(w, h, r, n=3): return _rr(w, h, r, n) if n else [(w / 2, h / 2), (-w / 2, h / 2), (-w / 2, -h / 2), (w / 2, -h / 2)]
K.rrect = rrect
def add(name, vs, fs, m, g='Body', smooth=35, lod=1, recalc=True): return K.obj(name, vs, fs, m, g, lod, None, smooth, recalc)

def cbox(lo, hi, m, g='Body', c=.004, lod=1, M=None):
    """box with chamfered edges; every flat keeps its own normal, so the chamfers read as rounded edges"""
    lo, hi = [min(a, b) for a, b in zip(lo, hi)], [max(a, b) for a, b in zip(lo, hi)]
    C = [(a + b) / 2 for a, b in zip(lo, hi)]; H = [(b - a) / 2 for a, b in zip(lo, hi)]; c = min(c, min(H) * .8)
    if LV or c <= 0:
        vs = [V((C[0] + sx * H[0], C[1] + sy * H[1], C[2] + sz * H[2])) for sx in (-1, 1) for sy in (-1, 1) for sz in (-1, 1)]
        if M: vs = [M @ v for v in vs]
        return add('box', vs, [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)], m, g, 30, lod)
    vs, ns, ix = [], [], {}
    for ax in range(3):
        for s in (-1, 1):
            for p in (-1, 1):
                for q in (-1, 1):
                    a, b = (ax + 1) % 3, (ax + 2) % 3; co = [0, 0, 0]; co[ax] = s * H[ax]; co[a] = p * (H[a] - c); co[b] = q * (H[b] - c)
                    n = [0, 0, 0]; n[ax] = s; sg = [0, 0, 0]; sg[ax], sg[a], sg[b] = s, p, q; ix[(ax, *sg)] = len(vs); vs.append(V([C[i] + co[i] for i in range(3)])); ns.append(V(n))
    fs = []
    for ax in range(3):
        a, b = (ax + 1) % 3, (ax + 2) % 3
        def I(k, **q): return ix[(k, q['s0'], q['s1'], q['s2'])]
        def key(k, sv): return ix[(k, *sv)]
        for s in (-1, 1):
            r = []
            for p, q in ((-1, -1), (1, -1), (1, 1), (-1, 1)): sv = [0, 0, 0]; sv[ax], sv[a], sv[b] = s, p, q; r.append(key(ax, sv))
            fs.append(r if s > 0 else r[::-1])
        for p in (-1, 1):
            for q in (-1, 1):           # edge running along ax between faces a (sign p) and b (sign q)
                r = []
                for k, t in ((a, -1), (a, 1), (b, 1), (b, -1)): sv = [0, 0, 0]; sv[ax], sv[a], sv[b] = t, p, q; r.append(key(k, sv))
                fs.append(r)
    for sx in (-1, 1):
        for sy in (-1, 1):
            for sz in (-1, 1): fs.append([ix[(k, sx, sy, sz)] for k in range(3)])
    # make every face look outward
    c0 = V(C); fs2 = []
    for f in fs:
        n = (vs[f[1]] - vs[f[0]]).cross(vs[f[2]] - vs[f[0]]); mid = sum((vs[i] for i in f), V()) / len(f)
        fs2.append(f if n.dot(sum((ns[i] for i in f), V())) > 0 else f[::-1])
    if M: vs = [M @ v for v in vs]; ns = [(M.to_3x3() @ n).normalized() for n in ns]
    o = add('cbox', vs, fs2, m, g, 180, lod, False); o.data.normals_split_custom_set_from_vertices([tuple(n) for n in ns]); return o

def tube(pts, r, m, g='Body', seg=8, n=5, lod=1, sm=True, closed=False): return K.tube(pts, r, m, g, lod, max(2, n // 2) if LV else n, max(4, seg // 2) if LV else seg, sm, True, closed)
def lathe(prof, axis, at, seg, m, g='Body', lod=1, smooth=35): return K.lathe(prof, axis, at, max(8, seg // 2) if LV else seg, m, g, lod, None, smooth)
def plate(out, th, fr, holes=(), m='L', g='Body', lod=1, bev=.003): return K.plate(out, th, fr, holes, .0004 if LV else bev, 0 if LV or bev < .003 else 1, m, g, lod)
def rr(x0, z0, x1, z1, r, n=4):
    n = 2 if LV else n; cx, cz = (x0 + x1) / 2, (z0 + z1) / 2; return [(cx + a, cz + b) for a, b in K.rrect(abs(x1 - x0), abs(z1 - z0), r, n)]

# ---------------------------------------------------------------- placing the paint
def uvset(o, U):
    me = o.data
    while me.uv_layers: me.uv_layers.remove(me.uv_layers[0])
    ul = me.uv_layers.new(name='UVMap'); ul.data.foreach_set('uv', np.asarray(U, np.float32).ravel()); o['uvd'] = True
def loops(o):
    me = o.data; n = len(me.loops); vi = np.empty(n, int); me.loops.foreach_get('vertex_index', vi); co = np.empty(len(me.vertices) * 3); me.vertices.foreach_get('co', co); co = co.reshape(-1, 3)
    pn = np.empty(len(me.polygons) * 3); me.polygons.foreach_get('normal', pn); lt = np.empty(len(me.polygons), int); me.polygons.foreach_get('loop_total', lt)
    return co[vi], np.repeat(pn.reshape(-1, 3), lt, 0)
def art(o, name, ax=(1, 2), flip=1, prim=True):
    """project a panel onto its place in the sheet; edges take the colour just inside, so the paint wraps round"""
    c, n = loops(o); d = 3 - ax[0] - ax[1]; a = c[:, ax[0]] * flip; b = c[:, ax[1]].copy(); dep = np.abs(c[:, d]); dep = dep.max() - dep
    na, nb, nd = n[:, ax[0]] * flip, n[:, ax[1]], np.abs(n[:, d]); a = a - np.where(np.abs(na) > .75, np.sign(na) * np.minimum(dep, .04), 0); b = b - np.where(np.abs(nb) > .75, np.sign(nb) * np.minimum(dep, .04), 0)
    x, y, w, h = RECT[name]; a0, b0, a1, b1 = SPAN[name]
    uvset(o, np.stack([(x + (a - a0) / (a1 - a0) * w) / SHEET, 1 - (y + (b1 - b) / (b1 - b0) * h) / SHEET], 1)); o['prim'] = prim; o['out'] = [d, {'tail': -1}.get(name, 1)]; return o
def patch(o, name, inset=8, ax=None):
    """stretch over a whole patch (plain colour, box or roundel)"""
    c, n = loops(o); lo, hi = c.min(0), c.max(0); s = hi - lo + 1e-6
    if ax is None: ax = [i for i in range(3) if i != int(np.argmin(s))]
    x, y, w, h = RECT[name]; p = (c - lo) / s; uvset(o, np.stack([(x + inset + p[:, ax[0]] * (w - 2 * inset)) / SHEET, 1 - (y + h - inset - p[:, ax[1]] * (h - 2 * inset)) / SHEET], 1)); return o
def trim(o, name):
    c, n = loops(o); lo, hi = c.min(0), c.max(0); s = hi - lo; ax = int(np.argmax(s)); x, y, w, h = RECT['trim']; k = TRIMS.index('bed' if name == 'signred' else name)
    a = c[:, ax] - lo[ax]; m = c.sum(1) - c[:, ax]; m = (m - m.min()) / (np.ptp(m) + 1e-6); q = min(360, (w - 8) / max(s[ax], .01)); off = random.random() * max(0, w - 8 - s[ax] * q)
    uvset(o, np.stack([(x + 4 + off + a * q) / SHEET, 1 - (y + 28 * k + 7 + 14 * m) / SHEET], 1)); return o
def L(o, how, *a, **k): return {'art': art, 'patch': patch, 'trim': trim}[how](o, *a, **k)

def sign(name, at, right, up):
    """blank lettering panel: a flat board with its own place in the Sign sheet"""
    x, y, w, h, W, H = SIGN[name]; r, u = V(right).normalized(), V(up).normalized(); n = r.cross(u); at = V(at); t = .008
    q = [at + r * a * W / 2 + u * b * H / 2 + n * t for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))]; k = [p - n * t for p in q]
    o = add(name, q + k, [(0, 1, 2, 3), (1, 0, 4, 5), (2, 1, 5, 6), (3, 2, 6, 7), (0, 3, 7, 4)], 'Sign', smooth=30, recalc=False)
    U = {0: (x, y + h), 1: (x + w, y + h), 2: (x + w, y), 3: (x, y)}; uv = []
    for p in o.data.polygons:
        for vi in p.vertices:
            e = 2.0; a, b = U[vi % 4]; uv.append(((a) / 1024, 1 - (b) / 1024) if p.index == 0 else ((x - 3 if vi % 4 in (0, 3) else x + w + 3) / 1024, 1 - (y - 3 if vi % 4 > 1 else y + h + 3) / 1024))
    uvset(o, uv)
    MARKS[name] = dict(at=[round(v, 4) for v in at + n * t], right=list(r), up=list(u), out=list(n), metres=[W, H]); return o

def mirror(o, g=None): 
    m = K.mirror(o, g); m['uvd'] = o.get('uvd', False); m['prim'] = False
    return m
def cut(o, axis, step):
    """slice long flat faces so that they can bend"""
    bm = bmesh.new(); bm.from_mesh(o.data); lo = min(v.co[axis] for v in bm.verts); hi = max(v.co[axis] for v in bm.verts); n = max(1, round((hi - lo) / step)); no = [0, 0, 0]; no[axis] = 1
    for i in range(1, n):
        co = [0, 0, 0]; co[axis] = lo + (hi - lo) * i / n; bmesh.ops.bisect_plane(bm, geom=list(bm.verts) + list(bm.edges) + list(bm.faces), plane_co=co, plane_no=no, dist=1e-5)
    bm.to_mesh(o.data); bm.free(); return o
def bis(o, axis, at_):
    bm = bmesh.new(); bm.from_mesh(o.data); no = [0, 0, 0]; no[axis] = 1; co = [0, 0, 0]; co[axis] = at_
    bmesh.ops.bisect_plane(bm, geom=list(bm.verts) + list(bm.edges) + list(bm.faces), plane_co=co, plane_no=no, dist=1e-5); bm.to_mesh(o.data); bm.free(); return o
def cabshape(objs):
    """bows the flat cab front by 45 mm, leans the screen back and tucks the roof in a little"""
    for o in objs:
        for v in o.data.vertices:
            x, y, z = v.co; f = min(1, max(0, (y - 2.0) / 1.5)); y2 = y - .045 * (x / 1.15) ** 2 * f
            if z > 1.72: y2 -= .13 * (z - 1.72) * f; x = x * (1 - .035 * (z - 1.72))
            v.co = (x, y2, z)
        o.data.update()

# ---------------------------------------------------------------- parts
def tyre(x, g, lod=1):
    """crossply lorry tyre with its own UV: u round the wheel (4 repeats), v across the section"""
    R, w = WHEEL_R, .27; P = [(.262, -.105), (.285, -.122), (.39, -.137), (.462, -.130), (.503, -.117), (.518, -.085), (.520, 0)]
    P = P + [(r, -h) for r, h in P[-2::-1]]
    if LV: P = [P[i] for i in (0, 2, 4, 8, 10, 12)]
    d = [0.]
    for i in range(1, len(P)): d.append(d[-1] + math.dist(P[i], P[i - 1]))
    seg = 16 if LV else 36
    return K.lathe(P, (1, 0, 0), (x, 0, 0), seg, 'Rubber', g, lod, 4, 40, uvv=[q / d[-1] for q in d])
def rim(x, g, s, dish):
    """ten-stud steel disc wheel. s: outward side, dish: where the disc stands on the axle line"""
    A = (s, 0, 0)
    lathe([(.238, -.10), (.238, .05), (.248, .108), (.262, .124), (.276, .120), (.262, .100)], A, (x, 0, 0), 28, 'F_rim', g)
    dx = x + s * dish; prof = [(.240, -.035), (.225, -.020), (.200, .0), (.168, .012), (.118, .012), (.112, .010)]
    lathe(prof, A, (dx, 0, 0), 28, 'F_rim', g)
    if not LV:
        for i in range(8):      # hand holes, drawn as dark dished ovals
            a = 2 * PI * (i + .5) / 8; u = V((0, math.cos(a), math.sin(a))); t = V((0, -math.sin(a), math.cos(a))); c = V((dx, 0, 0)) + u * .205
            vs = [c + V((s * .0035, 0, 0)) + (u * math.cos(q) * .016 + t * math.sin(q) * .030) for q in np.linspace(0, 2 * PI, 10, endpoint=False)]
            vs = [v + V((-s * (v.yz.length - .200) * .8, 0, 0)) for v in vs]; add('hole', vs, [tuple(range(10))], 'F_void', g, 0, 0); f = K.parts[-1].data
            if f.polygons[0].normal.x * s < 0: f.flip_normals()
    return dx
def hub(dx, s, g, deep):
    A = (s, 0, 0); lathe([(.150, .010), (.146, .022), (.098, .026), (.094, .060), (.088, deep - .012), (.076, deep), (.0, deep + .004)], A, (dx, 0, 0), 24, 'F_hub', g)
    lathe([(.0900, deep * .60), (.0935, deep * .66), (.0915, deep * .86)], A, (dx, 0, 0), 24, 'F_hubring', g, 0)
    for i in range(10 if not LV else 0):
        a = 2 * PI * i / 10; c = V((dx + s * .012, .135 * math.cos(a), .135 * math.sin(a))); lathe([(.0165, 0), (.0155, .022), (.008, .024), (.008, .040), (0, .041)], A, c, 5, 'F_stud', g, 0, 25)
def wheels():
    # right-hand wheels are built, the left ones are turned copies made at export
    tyre(0, 'WF'); hub(rim(0, 'WF', 1, .085), 1, 'WF', .085); lathe([(0, -.13), (.20, -.13), (.205, -.10), (.205, .02), (0, .03)], (1, 0, 0), (0, 0, 0), 20, 'F_drum', 'WF', 0)
    tyre(.143, 'WR'); tyre(-.143, 'WR'); rim(.143, 'WR', 1, -.085); None; hub(.058, 1, 'WR', .16)
    lathe([(0, -.24), (.20, -.24), (.205, -.21), (.205, .03), (0, .03)], (1, 0, 0), (0, 0, 0), 20, 'F_drum', 'WR', 0)

def leaves(x, yc, half, zt, n, drop):
    for i in range(n if not LV else 1):
        h = half * (1 - .16 * i); z = zt - i * .013; P = [V((x, yc + h * t, z + drop * (abs(t) * h / half) ** 2)) for t in np.linspace(-1, 1, 7 if not LV else 5)]
        K.sweep(P, lambda i_, s_: [(-.035, -.0055 - (.05 if LV else 0)), (.035, -.0055 - (.05 if LV else 0)), (.035, .0055), (-.035, .0055)], 'F_axle', 'Body', 1, (1, 0, 0) if 0 else None, True, 30)
    for q in (-.055, .055): cbox((x - .05, yc + q - .009, zt - .013 * n - .04), (x + .05, yc + q + .009, zt + .03), 'F_axle', c=.002, lod=0)

def chassis():
    for s in (-1, 1):
        cbox((s * .39, -3.60, .80), (s * .45, 3.35, 1.00), 'F_steel', c=.006); cbox((s * .33, -3.60, .985), (s * .45, 3.3, 1.00), 'F_steel', lod=0)
        for y in np.arange(-3.3, 3.2, .84): lathe([(.013, 0), (.013, .009), (0, .010)], (s, 0, 0), (s * .45, y, .90), 6, 'F_steel', lod=0)
        leaves(s * .58, FRONT_Y, .70, .66, 4, .16); leaves(s * .60, REAR_Y, .78, .69, 6, .15)
        for yc, h in ((FRONT_Y, .70), (REAR_Y, .78)):
            for q in (-1, 1): cbox((s * .45, yc + q * h - .05, .78), (s * .63, yc + q * h + .05, .92), 'F_steel', c=.006, lod=0)
    for y in (-3.4, -2.6, -1.3, -.2, .9, 1.7, 3.1): cbox((-.39, y - .05, .84), (.39, y + .05, .96), 'F_steel', lod=1 if y < -3 else 0)
    cbox((-.80, FRONT_Y - .045, .44), (.80, FRONT_Y + .045, .55), 'F_axle', c=.012); lathe([(0, -.68), (.075, -.68), (.075, -.24), (.17, -.16), (.19, 0), (.17, .16), (.075, .24), (.075, .68), (0, .68)], (1, 0, 0), (0, REAR_Y, .52), 20, 'F_axle')
    lathe([(0, -.13), (.12, -.13), (.18, -.06), (.18, .03), (0, .10)], (0, 1, 0), (0, REAR_Y + .13, .53), 16, 'F_axle', lod=0); tube([(0, REAR_Y + .2, .56), (0, -.1, .70), (0, 1.4, .82)], .045, 'F_axle', seg=8, sm=False)
    cbox((-.34, 1.75, .58), (.34, 3.05, 1.02), 'F_axle', c=.05); lathe([(0, 0), (.20, .02), (.22, .10), (.15, .24), (.11, .60), (0, .60)], (0, -1, 0), (0, 1.75, .82), 14, 'F_axle', lod=0)      # engine and gearbox
    # right: fuel tank on straps. left: painted tool box, battery, air bottles
    T = [(.86 + a, .69 + b) for a, b in K.rrect(.46, .46, .09, 2 if LV else 5)]
    K.loft([[(a, y, b) for a, b in T] for y in (.12, 1.16)], 'F_tank', 'Body', 1); 
    for y in (.32, .96): K.loft([[(.86 + (a - .86) * 1.02, y + q, .69 + (b - .69) * 1.02) for a, b in T] for q in (-.022, .022)], 'F_steel', 'Body', 0)
    lathe([(.045, 0), (.045, .03), (.058, .03), (.058, .055), (0, .06)], (.75, 0, .66), (1.055, .74, .885), 14, 'Chrome', lod=0)
    cbox((.45, .30, .84), (.66, .34, .90), 'F_steel', lod=0); cbox((.45, .94, .84), (.66, .98, .90), 'F_steel', lod=0)
    o = cbox((-.63, .10, .46), (-1.10, .92, .92), 'L', c=.012); L(o, 'patch', 'box', 8, [1, 2]); cbox((-1.105, .45, .80), (-1.125, .57, .85), 'Chrome', c=.004, lod=0)
    for y in (.14, .88): cbox((-1.098, y - .02, .47), (-1.108, y + .02, .91), 'F_steel', c=.002, lod=0)
    cbox((-.60, 1.02, .52), (-1.04, 1.46, .86), 'F_black', c=.012)
    for z in (.62, .80): lathe([(0, 0), (.07, .02), (.09, .05), (.09, .55), (.07, .58), (0, .60)], (0, 1, 0), (-.58, -.95, z), 14, 'F_steel', lod=0)
    # exhaust
    lathe([(0, 0), (.09, .01), (.10, .04), (.10, .76), (.09, .79), (0, .80)], (0, -1, 0), (.58, -.05, .60), 16, 'F_rust', lod=0); tube([(.3, 1.8, .7), (.5, 1.2, .62), (.58, .1, .6), (.58, -.2, .6)], .035, 'F_rust', lod=0); tube([(.58, -.82, .6), (.60, -1.05, .60), (.72, -1.22, .52), (.98, -1.28, .46)], .033, 'F_rust', lod=0)
    # spare wheel under the tail
    lathe([(.15, -.10), (.27, -.12), (.40, -.135), (.49, -.12), (.52, -.06), (.52, .06), (.49, .12), (.40, .135), (.27, .12), (.15, .10)], (0, 0, 1), (0, -3.02, .66), 24, 'F_tyre'); cbox((-.3, -3.06, .50), (.3, -2.98, .53), 'F_steel', lod=0)
    for s in (-1, 1):
        for z in (.56, .80): cbox((s * 1.10, -1.30, z), (s * 1.135, -.06, z + .055), 'F_guard', c=.008)
        for y in (-1.18, -.20): cbox((s * 1.07, y - .025, .56), (s * 1.10, y + .025, 1.06), 'F_guard', c=.005)
        # flaps behind the rear wheels, and a bent guard in front of and over them
        cbox((s * .66, -2.70, .24), (s * 1.20, -2.685, 1.02), 'F_flap', c=.004); o = cbox((s * .74, -2.705, .52), (s * 1.12, -2.700, .60), 'L', c=.001, lod=0); L(o, 'trim', 'border2')
        cbox((s * .66, -1.36, .55), (s * 1.18, -1.345, 1.02), 'F_flap', c=.004, lod=0)

def body():
    cbox((-1.16, Y0, 1.10), (1.16, Y1, 1.135), 'F_wood', c=0)
    for y in np.arange(Y0 + .1, Y1, .5556 * (1 if not LV else 3)): cbox((-1.14, y - .035, 1.00), (1.14, y + .035, 1.10), 'F_steel', c=.006)
    rng = np.random.default_rng(5); S = []
    # side skin: planks sagging a few millimetres between the ribs
    ny, nz = (20, 6) if not LV else (1, 1); ys = np.linspace(Y0, Y1, ny + 1); zs = np.linspace(1.10, 2.767, nz + 1); vs = []; dent = rng.normal(0, .004, (ny + 1, nz + 1))
    for i, y in enumerate(ys):
        for j, z in enumerate(zs): vs.append((1.186 + (dent[i, j] - (.004 if j not in (0, nz) else 0) if i % 2 and not LV else 0), y, z))
    fs = [(i * (nz + 1) + j, (i + 1) * (nz + 1) + j, (i + 1) * (nz + 1) + j + 1, i * (nz + 1) + j + 1) for i in range(ny) for j in range(nz)]
    o = add('skin', vs, fs, 'L', recalc=False, smooth=60)
    if o.data.polygons[0].normal.x < 0: o.data.flip_normals()
    S.append(o); inner = cbox((1.14, Y0, 1.10), (1.160, Y1, 2.74), 'F_wood', c=0, lod=0); mirror(inner)
    for i in range(11):
        y = Y0 + (Y1 - Y0) * i / 10; a = max(Y0, y - .025); b = min(Y1, y + .025)
        if i in (0, 10): a, b = (Y0, Y0 + .04) if i == 0 else (Y1 - .04, Y1)
        S.append(cbox((1.170, a, 1.12), (1.228, b, 2.72), 'L', c=.007, lod=1))
    for z0, z1, x1, c in ((2.70, 2.765, 1.240, .012), (1.757, 1.861, 1.208, .006), (1.085, 1.267, 1.215, .008)): S.append(cbox((1.150, Y0, z0), (x1, Y1, z1), 'L', c=c))
    for o in S: L(o, 'art', 'side')
    for o in S: mirror(o)
    for s in (-1, 1):
        for i in range(10):
            y = Y0 + .28 + .5556 * i; tube([(s * 1.21, y - .045, 1.17), (s * 1.245, y - .040, 1.15), (s * 1.25, y, 1.135), (s * 1.245, y + .040, 1.15), (s * 1.21, y + .045, 1.17)], .006, 'F_galv', seg=4, lod=0, sm=False)     # rope hooks
            pass
    ym = (Y0 + Y1) / 2; sign('Sign_Side_R', (1.232, ym, 1.512), (0, 1, 0), (0, 0, 1)); sign('Sign_Side_L', (-1.232, ym, 1.512), (0, -1, 0), (0, 0, 1))
    # head board behind the cab
    o = cbox((-1.21, Y1 - .035, 1.10), (1.21, Y1 + .012, 2.92), 'L', c=.01); L(o, 'patch', 'plain')
    for x in (-.8, -.27, .27, .8): o = cbox((x - .03, Y1 + .01, 1.12), (x + .03, Y1 + .045, 2.90), 'L', c=.006, lod=0); L(o, 'trim', 'border1')
    # tail gate
    T = [cbox((-1.21, Y0 - .030, 1.10), (1.21, Y0 + .004, 2.767), 'L', c=.004)]
    for px in (0, 294, 577, 871): x = -1.21 + px / 360; a, b = max(-1.232, x - .025), min(1.232, x + .025); T.append(cbox((a if px else -1.234, Y0 - .068, 1.12), (b if px < 871 else 1.234, Y0 - .012, 2.72), 'L', c=.007))
    for z0, z1, d in ((2.70, 2.785, .078), (1.812, 1.861, .056), (1.757, 1.806, .056), (1.085, 1.267, .062)): T.append(cbox((-1.236, Y0 - d, z0), (1.236, Y0 + .0, z1), 'L', c=.008))
    for o in T: L(o, 'art', 'tail', (0, 2))
    for s in (-1, 1):
        cbox((s * 1.205, Y0 - .085, 1.70), (s * 1.255, Y0 + .02, 1.90), 'F_galv', c=.006, lod=0); lathe([(0, -.05), (.012, -.05), (.012, .05), (0, .05)], (0, 0, 1), (s * 1.24, Y0 - .09, 1.80), 8, 'F_galv', lod=0)
        for x in (.40, 1.08): cbox((s * x - .035, Y0 - .082, 1.72), (s * x + .035, Y0 - .05, 1.90), 'F_galv', c=.004, lod=0)
        P = [V((s * 1.22, Y0 - .09, 1.74)), V((s * 1.12, Y0 - .10, 1.42)), V((s * .80, Y0 - .09, 1.30))]; tube(P, .007, 'F_galv', seg=4, n=6, lod=0)       # gate chain
    sign('Sign_Tail_Upper', (0, Y0 - .070, 1.512), (1, 0, 0), (0, 0, 1))
    # under the tail: painted cross board, lamps, under-run bar
    o = cbox((-1.19, -3.70, .80), (1.19, -3.64, 1.085), 'L', c=.008); L(o, 'trim', 'main'); sign('Sign_Tail_Lower', (-.12, -3.702, .945), (1, 0, 0), (0, 0, 1)); sign('Plate_Rear', (.70, -3.702, .940), (1, 0, 0), (0, 0, 1))
    o = cbox((-1.15, -3.735, .47), (1.15, -3.655, .60), 'L', c=.012); L(o, 'art', 'bumper', (0, 2), prim=False)
    for s in (-1, 1):
        cbox((s * .50, -3.70, .52), (s * .58, -3.55, .84), 'F_steel', c=.006)
        cbox((s * .905, -3.715, .855), (s * 1.17, -3.70, 1.035), 'F_black', c=.004)
        for x, m in ((.955, 'Lamp_Red'), (1.040, 'Lamp_Amber'), (1.122, 'Lens')):
            r = .038; lathe([(r + .006, 0), (r + .006, .012), (r, .014)], (0, -1, 0), (s * x, -3.714, .965), 16, 'Chrome', lod=0); lathe([(r, .012), (r * .93, .020), (r * .6, .027), (0, .030)], (0, -1, 0), (s * x, -3.714, .965), 16, 'Lamp_Red' if m == 'Lens' else m)
        cbox((s * .92, -3.722, .868), (s * 1.155, -3.714, .905), 'Lamp_Red', c=.002, lod=0)          # reflector
        o = lathe([(.05, 0), (.05, .02), (.03, .035), (0, .04)], (0, -1, 0), (s * 1.06, Y0 - .085, 2.742), 14, 'Lamp_Red')

def tz(x, y):
    """height of the load under the tarpaulin"""
    k = abs(x) / 1.2; bay = (y - Y0) / (Y1 - Y0) * 7; a = .5 - .5 * math.cos(2 * PI * bay)
    lump = .035 * math.sin(3.1 * x + 1.7 * y) + .03 * math.sin(5.3 * x - 2.9 * y + 1) + .018 * math.sin(9 * x + 7 * y + 2)
    ends = min(1, max(0, (y - Y0) / .45)) ** .6 * min(1, max(0, (Y1 - y) / .35)) ** .6
    return 2.80 + max(0, 1 - k ** 2.6) * (.17 + .24 * ends + .045 * a * (1 - .3 * k) + lump * ends)
def tarp():
    nx, ny = (24, 44) if not LV else (12, 14); vs, uv = [], []; half = ([k / 12 for k in range(9)] + [.77, .86, .90, 1]) if not LV else [0, .25, .5, .72, .86, .90, 1]; cols = [-q for q in half[:0:-1]] + half
    for i in range(ny + 1):
        y = Y0 - .055 + (Y1 - Y0 + .06) * i / ny; bay = (min(Y1, max(Y0, y)) - Y0) / (Y1 - Y0) * 7; a = .5 - .5 * math.cos(2 * PI * bay)
        for j in range(nx + 1):
            t = cols[j]; s = 1 if t > 0 else -1; q = abs(t)
            if q < .86: x = s * 1.205 * (q / .86) ** .92; z = tz(x, min(Y1, max(Y0, y)))
            else:
                r = (q - .86) / .14; hem = .105 + .035 * math.sin(y * 7 + s) * a + .02 * math.sin(y * 17); x = s * (1.205 + .055 * min(1, r * 2.2) + .012 * a * math.sin(y * 23) * r); z = 2.80 - hem * r ** 1.3 + .004
            if i in (0, ny): z -= .06 * (1 - (abs(x) / 1.3) ** 4) + .02
            vs.append((x, y, z)); uv.append((i / ny * .98 + .01, (t * .5 + .5) * .98 + .01))
    fs = [(i * (nx + 1) + j, i * (nx + 1) + j + 1, (i + 1) * (nx + 1) + j + 1, (i + 1) * (nx + 1) + j) for i in range(ny) for j in range(nx)]
    o = K.obj('tarp', vs, fs, 'Tarp', 'Body', 1, uv, 80, False)
    if sum(p.normal.z for p in o.data.polygons) < 0: o.data.flip_normals()
    # end curtains close the load
    for y, sg in ((Y0 - .056, -1), (Y1 + .004, 1)):
        P = [q for q in (vs[:nx + 1] if sg < 0 else vs[-nx - 1:]) if abs(q[0]) < 1.225]; n = len(P); B = [(q[0], y - sg * .02, 2.72) for q in P]
        c = K.obj('curtain', P + B, [(k, k + 1, n + 1 + k, n + k) for k in range(n - 1)], 'Tarp', 'Body', 1, [(.02 + .06 * (k // n), .05 + .9 * (k % n) / (n - 1)) for k in range(2 * n)], 80, False)
        if c.data.polygons[0].normal.y * sg < 0: c.data.flip_normals()
    from mathutils.bvhtree import BVHTree
    T = BVHTree.FromPolygons([V(q) for q in vs], fs)
    def lay(path, r):       # rope laid on the finished cloth, points only where it bends
        P = []
        for x, y in path:
            h = T.ray_cast(V((x, y, 5)), V((0, 0, -1)))
            if h[0]: P.append(h[0] + V((0, 0, r + .003)))
        def thin(P, tol):
            if len(P) < 3: return P
            a, b = P[0], P[-1]; d = [((q - a) - (b - a) * max(0, min(1, (q - a).dot(b - a) / (b - a).length_squared))).length for q in P]; k = max(range(len(P)), key=lambda i: d[i])
            return [a, b] if d[k] < tol else thin(P[:k + 1], tol)[:-1] + thin(P[k:], tol)
        return thin(P, .008 if not LV else .010)
    for k in range(1, 7):
        y = Y0 + (Y1 - Y0) * k / 7; P = [V((-1.262, y - .06, 2.70)), V((-1.272, y, 2.76))] + lay([(x, y + .02 * math.sin(4 * x)) for x in np.linspace(-1.235, 1.235, 96)], .011) + [V((1.272, y, 2.76)), V((1.262, y + .06, 2.70))]
        K.tube(P, .011, 'F_rope', 'Body', 1, 1, 3, False)
    for s in (-1, 1): 
        P = lay([(s * (.62 + .42 * math.sin(t * 7 * PI)), Y0 + .35 + (Y1 - Y0 - .60) * t) for t in np.linspace(0, 1, 281)], .009); K.tube(P, .009, 'F_rope', 'Body', 1, 1, 3, False)

def cab():
    n0 = len(K.parts); F = ((0, FRONT - .006, 0), (1, 0, 0), (0, 0, 1)); hx, hz = 290 / 360, 1.72 - 226 / 360
    lamp = [(s * hx + .122 * math.cos(a), hz + .122 * math.sin(a)) for s in (1,) for a in np.linspace(0, 2 * PI, 12 if LV else 28, endpoint=False)]; lamp2 = [(-a, b) for a, b in lamp]
    low = plate([(-HW, .80), (HW, .80), (HW, 1.72), (-HW, 1.72)], .012, F, [lamp, lamp2, rr(-.50, .86, .50, 1.44, .10)], 'L', bev=.001); cut(low, 0, .29 if not LV else .5); art(low, 'front', (0, 2), -1)
    top = plate([(-HW, 1.72), (HW, 1.72), (HW, 2.56), (-HW, 2.56)], .012, F, [rr(.035, 1.775, .985, 2.385, .07), rr(-.985, 1.775, -.035, 2.385, .07)], 'L', bev=.001); cut(top, 0, .29 if not LV else .5); patch(top, 'plain', 8, [0, 2])
    for me in (low, top): me.data.shade_smooth(); me.data.set_sharp_from_angle(angle=.6)
    # rounded corners
    for s in (1, -1):
        for z0, z1, how in ((.80, 1.72, 0), (1.72, 2.56, 1)):
            n = 3 if LV else 7; A = [(HW + .13 * math.sin(t), FRONT - .13 + .13 * math.cos(t)) for t in np.linspace(0, PI / 2, n)]; Z = [z0, z1] if LV else list(np.linspace(z0, z1, 4))
            o = add('corner', [(s * a, b, z) for z in Z for a, b in A], [(j * n + i, j * n + i + 1, (j + 1) * n + i + 1, (j + 1) * n + i) for j in range(len(Z) - 1) for i in range(n - 1)], 'L', recalc=False, smooth=80)
            if o.data.polygons[0].normal.y < 0: o.data.flip_normals()
            art(o, 'front', (0, 2), -1) if how == 0 else patch(o, 'plain', 8, [0, 2])
    # sides with the door as its own panel in a real gap
    R = .655; c = (FRONT_Y, WHEEL_R); a0 = math.asin((.62 - c[1]) / R); arch = [(c[0] - R * math.cos(t), c[1] + R * math.sin(t)) for t in np.linspace(a0, PI - a0, 9 if LV else 19)]
    out = [(1.95, .62)] + arch + [(FRONT - .13, .62), (FRONT - .13, 2.56), (1.95, 2.56)]; D = (2.39, 1.215, 3.37, 2.455); G = .007 if not LV else 0
    SF = ((SIDE - .006, 0, 0), (0, 1, 0), (0, 0, 1)); win = (2.475, 1.80, 3.285, 2.375); qw = (2.03, 1.80, 2.30, 2.375)
    side = plate(out, .012, SF, [rr(D[0] - G, D[1] - G, D[2] + G, D[3] + G, .06), rr(*qw, .06)], 'L', bev=.001); door = plate(rr(*D, .055), .016, ((SIDE - .003, 0, 0), (0, 1, 0), (0, 0, 1)), [rr(*win, .07)], 'L', bev=.004)
    P = [side, door]
    if not LV: P += [cbox((SIDE, D[0] + .10, 1.665), (SIDE + .008, D[2] - .06, 1.70), 'L', c=.003, lod=0)]
    for o in P: bis(o, 2, 1.72); art(o, 'cab'); mirror(o)
    for s in (-1, 1):
        cbox((s * 1.10, D[0] - .03, 1.18), (s * 1.128, D[2] + .03, 1.76), 'F_black', c=0, lod=0)         # dark behind the gaps
        for y0, y1 in ((D[0] - .03, win[0]), (win[2], D[2] + .03)): cbox((s * 1.112, y0, 1.72), (s * 1.128, y1, 2.47), 'F_black', c=0, lod=0)
        K.sweep([V((s * (SIDE + .012), c[0] - (R + .004) * math.cos(t), c[1] + (R + .004) * math.sin(t))) for t in np.linspace(a0, PI - a0, 9 if LV else 21)], lambda i, q: K.rrect(.05, .024, .009, 0), 'F_flap', 'Body', 1, (s, 0, 0), True, 50)
        # inner arch keeps the road out of sight
        n = 9; Q = [(c[0] - R * math.cos(t), c[1] + R * math.sin(t)) for t in np.linspace(a0, PI - a0, n)]; o = add('liner', [(s * x, a, b) for x in (.66, 1.14) for a, b in Q], [(i, i + 1, n + i + 1, n + i) for i in range(n - 1)], 'F_flap', recalc=False, smooth=80)
        if o.data.polygons[n // 2].normal.z > 0: o.data.flip_normals()
        for q, h in ((win, 'd'), (qw, 'q')):
            fr = rr(*q, .07, 2); K.sweep([V((s * (SIDE + .001), a, b)) for a, b in fr], lambda i, t: K.rrect(.022, .018, .006, 0), 'F_black', 'Body', 0, (s, 0, 0), False, 50, closed=True)
            g = add('glass', [(s * (SIDE - .010), a, b) for a, b in fr], [tuple(range(len(fr)))], 'Glass', recalc=False)
            if g.data.polygons[0].normal.x * s < 0: g.data.flip_normals()
        cbox((s * (SIDE - .012), 2.735, 1.79), (s * (SIDE + .004), 2.755, 2.38), 'F_black', c=.002, lod=0)      # slider post
        # handle, hinges, grab rail
        tube([(s * 1.155, 2.455, 1.585), (s * 1.19, 2.462, 1.585), (s * 1.19, 2.56, 1.585), (s * 1.155, 2.567, 1.585)], .009, 'Chrome', seg=6, n=2, lod=0, sm=False); cbox((s * 1.150, 2.44, 1.565), (s * 1.158, 2.585, 1.61), 'Chrome', c=.003, lod=0)
        for z in (1.32, 2.36 - .62): tube([(s * 1.158, D[2] + .002, z - .045), (s * 1.158, D[2] + .002, z + .045)], .011, 'F_black', seg=6, lod=0, sm=False)
        tube([(s * 1.15, 3.435, 1.34), (s * 1.20, 3.44, 1.36), (s * 1.20, 3.44, 2.10), (s * 1.15, 3.435, 2.12)], .013, 'Chrome', seg=8, n=3, lod=0)
        # steps
        cbox((s * .95, 3.14, .40), (s * 1.17, 3.44, .425), 'F_galv', c=.004); cbox((s * .97, 3.16, .42), (s * .99, 3.18, .64), 'F_steel', lod=0); cbox((s * .97, 3.40, .42), (s * .99, 3.42, .64), 'F_steel', lod=0)
    sign('Sign_Door_R', (SIDE + .006, 2.93, 1.475), (0, 1, 0), (0, 0, 1)); sign('Sign_Door_L', (-SIDE - .006, 2.93, 1.475), (0, -1, 0), (0, 0, 1))
    # roof, rear wall, belt mouldings
    ny, nx = (3, 6) if LV else (6, 14); vs = []
    for i in range(ny + 1):
        for j in range(nx + 1): x = -1.15 + 2.3 * j / nx; y = 1.95 + (FRONT - 1.95) * i / ny; y = y if i < ny else FRONT - .13 * (1 - math.sqrt(max(0, 1 - (max(0, abs(x) - HW) / .13) ** 2))); vs.append((x, y, 2.56 + .055 * (1 - (abs(x) / 1.15) ** 3)))
    o = add('roof', vs, [(i * (nx + 1) + j, i * (nx + 1) + j + 1, (i + 1) * (nx + 1) + j + 1, (i + 1) * (nx + 1) + j) for i in range(ny) for j in range(nx)], 'L', recalc=False, smooth=60); patch(o, 'plain', 8, [0, 1])
    if o.data.polygons[0].normal.z < 0: o.data.flip_normals()
    o = cbox((-1.15, 1.94, .62), (1.15, 1.955, 2.56), 'L', c=0); patch(o, 'plain')
    path = [V((-1.155, 1.95, 0)), V((-1.155, 3.40, 0))] + [V((-HW - .135 * math.cos(t), FRONT - .13 + .135 * math.sin(t), 0)) for t in np.linspace(0, PI / 2, 5)] + [V((x, FRONT + .005, 0)) for x in np.linspace(-.8, .8, 9)] + [V((HW + .135 * math.sin(t), FRONT - .13 + .135 * math.cos(t), 0)) for t in np.linspace(0, PI / 2, 5)] + [V((1.155, 3.40, 0)), V((1.155, 1.95, 0))]
    for z, h, t in ((1.722, .030, 'border2'), (2.548, .036, 'border1')):
        o = K.sweep([p + V((0, 0, z)) for p in path], lambda i, s: K.rrect(.022, h, .008, 0), 'L', 'Body', 1 if z > 2 else 0, (0, 0, 1), True, 50); trim(o, t)
    # screens
    for s in (-1, 1):
        q = rr(s * .035, 1.775, s * .985, 2.385, .07); xs = np.linspace(.035, .985, 6)
        fr = [V((a, FRONT, b)) for a, b in q]; K.sweep(fr, lambda i, t: K.rrect(.026, .022, .008, 0), 'F_black', 'Body', 0, (0, 1, 0), False, 50, closed=True)
        g = plate(q, .004, ((0, FRONT - .012, 0), (1, 0, 0), (0, 0, 1)), (), 'Glass', bev=.0002)
        bm = bmesh.new(); bm.from_mesh(g.data); bmesh.ops.delete(bm, geom=[f for f in bm.faces if f.normal.y < .5], context='FACES'); bm.to_mesh(g.data); bm.free(); cut(g, 0, .19 if not LV else .5); g.data.shade_smooth()
        for x0, x1 in ((s * .50, s * .12), (s * .92, s * .56)):       # wipers at rest
            tube([(x0, FRONT + .020, 1.752), (x0 * .6 + x1 * .4, FRONT + .034, 1.80), (x1 * .72 + x0 * .28, FRONT + .026, 1.835)], .006, 'F_black', seg=5, n=3, lod=0); cbox((min(x0, x1), FRONT + .010, 1.822), (max(x0, x1), FRONT + .022, 1.838), 'F_black', c=.003, lod=0); lathe([(.016, 0), (.016, .025), (0, .028)], (0, 1, 0), (x0, FRONT, 1.752), 10, 'F_black', lod=0)
    # headlamps
    for s in (-1, 1):
        A = (0, 1, 0); p = (s * hx, FRONT - .01, hz); lathe([(.120, -.02), (.146, .004), (.150, .014), (.143, .026), (.124, .028), (.113, .016)], A, p, 28, 'Chrome'); lathe([(.114, .012), (.100, -.035), (.060, -.075), (.022, -.085), (0, -.085)], A, p, 24, 'Chrome', lod=0)
        lathe([(0, -.03), (.013, -.03), (.013, -.08)], A, p, 8, 'Lens', lod=0); lathe([(.114, .014), (.098, .030), (.060, .042), (0, .047)], A, p, 24, 'Lens')
        for i in range(0 if LV else 13):    # painted brow over the lamp
            pass
        a = np.linspace(.15 * PI, .85 * PI, 5 if LV else 13); o = add('brow', [(p[0] + r * math.cos(t), p[1] + d, p[2] + r * math.sin(t)) for r, d in ((.150, .012), (.158, .062), (.151, .062), (.143, .012)) for t in a], [(k * len(a) + i, k * len(a) + i + 1, ((k + 1) % 4) * len(a) + i + 1, ((k + 1) % 4) * len(a) + i) for k in range(4) for i in range(len(a) - 1)], 'L', smooth=40, lod=0); trim(o, 'accent')
        # indicator and side lamp
        p = (s * hx, FRONT - .004, 1.455); lathe([(.052, 0), (.052, .016), (.046, .020)], A, p, 16, 'Chrome', lod=0); lathe([(.046, .018), (.040, .032), (.022, .042), (0, .044)], A, p, 12, 'Lamp_Amber')
        lathe([(.026, 0), (.026, .012), (.016, .022), (0, .024)], (s, 0, 0), (s * SIDE, 3.44, 1.24), 10, 'Lamp_Amber', lod=0)
    # grille: dark well, chrome lip, bowed painted slats, a dished roundel
    cbox((-.52, FRONT - .10, .78), (.52, FRONT - .08, 1.46), 'F_void', c=0)
    q = rr(-.50, .86, .50, 1.44, .10, 4); K.sweep([V((a, FRONT + .004, b)) for a, b in q], lambda i, t: K.rrect(.034, .026, .010, 1 if not LV else 0), 'Chrome', 'Body', 1, (0, 1, 0), False, 50, closed=True)
    for i in range(7 if not LV else 4):
        z = .915 + (.47 / (6 if not LV else 3)) * i; w = .482 - (.03 if i in (0, 6) else 0); nn = 3 if LV else 9
        o = K.sweep([V((x, FRONT - .018 + .030 * (1 - (x / .5) ** 2), z)) for x in np.linspace(-w, w, nn)], lambda i_, s_: [(-.016, -.020), (.016, -.026), (.020, .012), (-.008, .024)] if not LV else [(-.016, -.024), (.016, -.024), (.016, .024), (-.016, .024)], 'L', 'Body', 1, (0, 0, 1), True, 30); trim(o, ('border2', 'border1')[i % 2] if not LV else 'border2')
    for x in (-.25, .25): cbox((x - .012, FRONT - .03, .81), (x + .012, FRONT - .012, 1.43), 'F_black', lod=0)
    o = lathe([(.150, .02), (.158, .030), (.150, .042), (.135, .040), (.08, .054), (0, .060)], (0, 1, 0), (0, FRONT - .01, 1.15), 28, 'L'); patch(o, 'hub', 14, [0, 2])
    # visor
    vs = []; nx = 4 if LV else 14
    for x in np.linspace(-1.08, 1.08, nx + 1): vs += [(x, FRONT + .004, 2.565), (x, FRONT + .20, 2.425 + .02 * (x / 1.08) ** 2), (x, FRONT + .205, 2.405 + .02 * (x / 1.08) ** 2), (x, FRONT + .197, 2.405 + .02 * (x / 1.08) ** 2), (x, FRONT + .004, 2.550)]
    o = add('visor', vs, [(i * 5 + k, i * 5 + (k + 1) % 5, i * 5 + 5 + (k + 1) % 5, i * 5 + 5 + k) for i in range(nx) for k in range(5)] + [(0, 1, 2, 3, 4), tuple(nx * 5 + k for k in range(5))], 'L', smooth=35); cc, _ = loops(o); x, y, w, h = RECT['visor']; uvset(o, np.stack([(x + 6 + (1.08 - cc[:, 0]) / 2.16 * (w - 12)) / SHEET, 1 - (y + 5 + (2.565 - cc[:, 2]) / .16 * (h - 10)) / SHEET], 1)); o['prim'] = True; o['out'] = [1, 1]
    inside()
    cabshape(K.parts[n0:])
    crown(); bumper(); mirrors()

def inside():
    cbox((-1.10, 1.98, 1.10), (1.10, 3.50, 1.14), 'F_black', c=0); cbox((-1.10, 3.20, 1.14), (1.10, 3.56, 1.70), 'F_dash', c=.03); cbox((-1.09, 1.965, 1.14), (1.09, 1.985, 2.54), 'F_lining', c=0); cbox((-1.09, 1.98, 2.52), (1.09, 3.50, 2.54), 'F_lining', c=0)
    cbox((-.26, 2.2, 1.14), (.26, 3.2, 1.40), 'F_dash', c=.05, lod=0)
    if LV:
        cbox((.33, 2.30, 1.14), (.80, 2.75, 1.55), 'F_seat'); K.box((.44, .26, .56), (.56, 2.47, 1.80), None, 'F_shirt', bev=0); lathe([(0, -.13), (.09, -.08), (.10, .02), (.06, .11), (0, .13)], (0, 0, 1), (.56, 2.56, 2.17), 10, 'F_skin'); return
    for x in (-.56, .56):
        cbox((x - .25, 2.28, 1.36), (x + .25, 2.80, 1.50), 'F_seat', c=.045); cbox((x - .19, 2.34, 1.14), (x + .19, 2.74, 1.37), 'F_black', c=.01); K.box((.48, .11, .62), (x, 2.27, 1.78), (.17, 0, 0), 'F_seat', bev=.04, seg=2)
    # steering wheel on the right, column, dials
    c = V((.56, 3.10, 1.665)); ax = V((0, -.46, .89)).normalized(); u = V((1, 0, 0)); w = ax.cross(u); ring = [c + (u * math.cos(t) + w * math.sin(t)) * .235 for t in np.linspace(0, 2 * PI, 28, endpoint=False)]
    K.tube(ring, .014, 'F_black', 'Body', 0, 1, 6, False, False, True)
    for t in (PI / 2, PI * 7 / 6, PI * 11 / 6): tube([c, c + (u * math.cos(t) + w * math.sin(t)) * .235], .010, 'F_black', seg=5, lod=0, sm=False)
    tube([c, c - ax * .42], .028, 'F_black', seg=8, lod=0, sm=False); lathe([(.05, 0), (.045, .02), (0, .03)], ax, c, 12, 'F_black', lod=0)
    cbox((.32, 3.17, 1.70), (.80, 3.36, 1.76), 'F_black', c=.02); tube([(.18, 2.75, 1.4), (.20, 2.72, 1.62), (.22, 2.70, 1.72)], .010, 'F_black', seg=6, lod=0); lathe([(0, -.025), (.02, -.018), (.026, 0), (.02, .018), (0, .025)], (0, 0, 1), (.22, 2.70, 1.735), 10, 'F_black', lod=0)
    # driver
    x = .56; sec = lambda w, d, y, z: [(x + w * math.cos(t), y + d * math.sin(t), z) for t in np.linspace(0, 2 * PI, 14, endpoint=False)]
    K.loft([sec(.165, .125, 2.52, 1.48), sec(.175, .13, 2.50, 1.60), sec(.185, .125, 2.46, 1.76), sec(.205, .115, 2.45, 1.90), sec(.19, .09, 2.45, 1.98), sec(.075, .065, 2.47, 2.035)], 'F_shirt', 'Body', 0, True, 60)
    K.loft([sec(.055, .055, 2.485, 2.02), sec(.054, .055, 2.50, 2.08), sec(.062, .078, 2.525, 2.11), sec(.074, .092, 2.525, 2.16), sec(.078, .098, 2.518, 2.22), sec(.070, .090, 2.508, 2.28), sec(.03, .045, 2.50, 2.315)], 'F_skin', 'Body', 0, True, 70)
    K.loft([sec(.079, .070, 2.488, 2.17), sec(.084, .098, 2.504, 2.235), sec(.077, .098, 2.506, 2.29), sec(.035, .05, 2.50, 2.328)], 'F_hair', 'Body', 0, True, 70); tube([(x - .035, 2.622, 2.135), (x, 2.632, 2.142), (x + .035, 2.622, 2.135)], .008, 'F_hair', seg=6, lod=0)
    for s in (-1, 1):
        h = c + u * s * .225 + w * .06; sh = V((x + s * .19, 2.46, 1.93)); el = V((x + s * .27, 2.68, 1.70)); tube([sh, sh.lerp(el, .55) + V((0, 0, -.01)), sh.lerp(el, .72)], lambda q: .056 - .008 * q, 'F_shirt', seg=8, n=3, lod=0); tube([sh.lerp(el, .66), el, h], lambda q: .042 - .014 * q, 'F_skin', seg=8, n=4, lod=0); lathe([(0, -.05), (.032, -.03), (.036, .01), (.02, .045), (0, .05)], (s * .2, .8, -.3), h, 8, 'F_skin', lod=0)
        tube([(x + s * .10, 2.55, 1.55), (x + s * .13, 2.95, 1.58), (x + s * .13, 3.06, 1.30), (x + s * .12, 3.08, 1.18)], lambda q: .078 - .025 * q, 'F_trouser', seg=8, n=3, lod=0)
    # flower string along the top of the screen
    for i in range(27): 
        xx = -.95 + 1.9 * i / 26; z = 2.36 - .05 * abs(math.sin(PI * i / 6.5)); r = .021; lathe([(0, -r), (r * .87, -r * .5), (r * .87, r * .5), (0, r)], (0, 0, 1), (xx, FRONT - .07, z), 6, 'F_marigold' if i % 3 else 'F_white', lod=0, smooth=80)

def crown():
    n0 = len(K.parts); y = FRONT - .10; T = []
    n = 5 if LV else 7
    for lobe in range(7):                      # seven scallops along the top, the middle one highest
        xc = -1.18 + 2.36 * (lobe + .5) / 7; h = [2.86, 2.93, 3.00, 3.075, 3.00, 2.93, 2.86][lobe]
        for t in np.linspace(PI, 0, n)[(1 if lobe else 0):]: T.append((xc + .1686 * math.cos(t), h + .085 * math.sin(t)))
    out = [(-1.18, 2.57)] + [(1.18, 2.57)] + T[::-1]; o = plate(out, .030, ((0, y, 0), (1, 0, 0), (0, 0, 1)), (), 'L', bev=.005); cut(o, 0, .2 if not LV else .6); art(o, 'crown', (0, 2), -1)
    o.data.shade_smooth(); o.data.set_sharp_from_angle(angle=.6)
    e = K.sweep([V((a, y + .012, b)) for a, b in T], lambda i, s: K.circ(.013, 6 if not LV else 3), 'L', 'Body', 1, (0, 1, 0), True, 60); trim(e, 'border2')
    for i, x in enumerate((-.9, -.45, 0, .45, .9)):
        z = (2.935, 3.02, 3.155, 3.02, 2.935)[i]; z -= .055; lathe([(.036, .012), (.036, .024), (.031, .026)], (0, 1, 0), (x, y, z), 14, 'Chrome', lod=0); lathe([(.031, .024), (.026, .038), (.012, .046), (0, .047)], (0, 1, 0), (x, y, z), 8, 'Lamp_Amber')
    sign('Sign_Crown', (0, y + .017, 2.775), (-1, 0, 0), (0, 0, 1)); cut(K.parts[-1], 0, .2 if not LV else .4)
    # returns along the roof and a rack
    for s in (-1, 1):
        o = plate([(2.02, 2.575), (y, 2.575), (y, 2.86), (3.2, 2.80), (2.6, 2.74), (2.02, 2.72)], .024, ((s * 1.135, 0, 0), (0, 1, 0), (0, 0, 1)), (), 'L', bev=.004); patch(o, 'box', 14, [1, 2])
        for yy in (2.05, 2.75): tube([(s * 1.13, yy, 2.60), (s * 1.13, yy, 2.86)], .012, 'F_galv', seg=6, lod=0, sm=False)
        tube([(s * 1.13, 2.03, 2.86), (s * 1.13, 2.75, 2.86), (s * 1.13, 3.45, 2.90)], .013, 'F_galv', seg=6, n=2, lod=0)
        for q in (.35, .85): tube([(s * q, y - .01, 2.80), (s * q, y - .42, 2.60)], .011, 'F_steel', seg=6, lod=0, sm=False)
    for yy in (2.2, 2.6, 3.0): tube([(-1.13, yy, 2.70), (1.13, yy, 2.70)], .013, 'F_galv', seg=6, lod=0, sm=False)
    for o in K.parts[n0:]:
        for v in o.data.vertices: v.co.y -= .045 * (v.co.x / 1.15) ** 2 * min(1, max(0, (v.co.y - 2) / 1.5)) + .02
        o.data.update()
    for k in ('Sign_Crown',): MARKS[k]['at'][1] -= .02

def bumper():
    n = 9 if LV else 25; P = [V((x, 3.735 - .055 * (x / 1.0) ** 2 - (0 if abs(x) < 1.0 else (abs(x) - 1.0) ** 1.5 * 1.3), .62)) for x in np.linspace(-1.2, 1.2, n)]
    prof = [(-.17, -.030), (-.165, .012), (-.145, .028), (-.05, .034), (.05, .034), (.145, .028), (.165, .012), (.17, -.030), (.16, -.034), (.15, .0), (-.15, .0), (-.16, -.034)]
    if LV: prof = [(-.17, -.03), (-.15, .03), (.15, .03), (.17, -.03)]
    o = K.sweep(P, lambda i, s: [(b, a) for a, b in prof], 'L', 'Body', 1, (0, 0, 1), True, 40); 
    art(o, 'bumper', (0, 2), -1); sign('Plate_Front', (0, 3.772, .62), (-1, 0, 0), (0, 0, 1))
    for s in (-1, 1):
        cbox((s * .39, 3.30, .56), (s * .45, 3.71, .70), 'F_steel', c=.006, lod=0); tube([(s * .60, 3.755, .54), (s * .60, 3.80, .54), (s * .60, 3.80, .47), (s * .60, 3.74, .47)], .012, 'F_galv', seg=6, n=3, lod=0)
        for x in (.32, 1.02):
            for z in (.51, .73): lathe([(.013, 0), (.011, .007), (0, .009)], (0, 1, 0), (s * x, 3.735 - .055 * x ** 2 + .026 - (.0 if x < 1 else .01), z), 8, 'F_galv', lod=0)
        tassel((s * 1.13, 3.60, .45), .20, 'F_tassel_black', .030)
def tassel(at, L_, m, r):
    if LV: return
    x, y, z = at; lathe([(.006, .02), (r * .5, 0), (r * .62, -.02), (r * .35, -.035)], (0, 0, 1), at, 8, 'F_marigold', lod=0)
    for i in range(9):
        a = 2 * PI * i / 9; d = V((math.cos(a), math.sin(a), 0)); t = V((-d.y, d.x, 0)); p = V(at) + V((0, 0, -.03)); q = V(at) + V((0, 0, -L_ * (.85 + .15 * ((i * 7) % 5) / 4))) + d * r * 1.0
        add('strand', [p - t * r * .22, p + t * r * .22, q + t * r * .30, q - t * r * .22, p + d * .008, q + d * .008], [(0, 1, 2, 3), (1, 0, 4), (2, 5, 3), (1, 4, 5, 2), (4, 0, 3, 5)], m, lod=0, smooth=60)
def mirrors():
    for s in (-1, 1):
        y = 3.50; tube([(s * 1.09, y - .02, 2.36), (s * 1.33, y + .12, 2.38), (s * 1.36, y + .13, 2.30), (s * 1.36, y + .13, 1.86), (s * 1.33, y + .12, 1.80), (s * 1.12, y - .01, 1.80)], .011, 'F_black', seg=6, n=3)
        M = Matrix.Translation((s * 1.36, y + .10, 2.08)) @ Matrix.Rotation(s * -.22, 4, 'Z'); cbox((-.095, -.028, -.185), (.095, .020, .185), 'F_black', c=.014, M=M)
        o = add('mirror', [M @ V(p) for p in ((-.083, -.0295, -.170), (.083, -.0295, -.170), (.083, -.0295, .170), (-.083, -.0295, .170))], [(0, 1, 2, 3)], 'Chrome', recalc=False)
        if o.data.polygons[0].normal.y > 0: o.data.flip_normals()
        tassel((s * 1.37, y + .11, 1.86), .17, 'F_tassel_red', .024)

def build(level=0):
    global LV
    LV = level; random.seed(3); K.parts.clear(); MARKS.clear(); wheels(); chassis(); body(); tarp(); cab()
    if LV:
        for o in [o for o in K.parts if o.get('lod', 1) == 0]: K.parts.remove(o); bpy.data.objects.remove(o)
    return list(K.parts)
