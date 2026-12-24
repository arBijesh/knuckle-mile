# continues rider.py (same namespace): seams, overlays, boots, helmet, bake, poses, export
SG = {'Right': 1, 'Left': -1}
P = np.array([v.co[:] for v in suit.data.vertices]); LF = [tuple(p.vertices) for p in suit.data.polygons]; TRI = np.array([t for f in LF for t in ([f] if len(f) == 3 else [(f[0], f[1], f[2]), (f[0], f[2], f[3])])])
def weights(o):
    W = np.zeros((len(o.data.vertices), len(BN))); m = {g.index: BI[g.name] for g in o.vertex_groups if g.name in BI}
    for v in o.data.vertices:
        for g in v.groups:
            if g.group in m: W[v.index, m[g.group]] = g.weight
    return W / np.maximum(W.sum(1, keepdims=True), 1e-9)
W = weights(suit); PH = np.array([v.co[:] for v in hi.data.vertices]); WH = weights(hi); g_ = lambda W, *n: W[:, [BI[x] for x in n]].sum(1)

def limb(P, A, B, front=(0, 1, 0)):
    """along (m), signed arc angle from the front direction, radius"""
    ax = (B - A) / np.linalg.norm(B - A); d = P - A; t = d @ ax; r = d - np.outer(t, ax); f = np.array(front, float); f -= ax * (f @ ax); f /= np.linalg.norm(f); sd = np.cross(ax, f); return t, np.arctan2(r @ sd, r @ f), np.linalg.norm(r, axis=1), np.linalg.norm(B - A)
def tuck(Q):
    for S, sg in SG.items():
        k_ = (.93 if F_ else 1.) * .337; m = (Q[:, 2] < k_ + .05) & (Q[:, 0] * sg > 0); a_, b_ = J[S + 'Ankle'], J[S + 'Knee']; tt = (Q[m, 2] - a_[2]) / (b_[2] - a_[2]); c = a_ + np.outer(tt, b_ - a_); r = (Q[m] - c) * [1, 1, 0]; L = np.linalg.norm(r, axis=1, keepdims=True); w = np.clip((k_ + .05 - Q[m, 2]) / .06, 0, 1)[:, None]; w = w * w * (3 - 2 * w); Q[m] = Q[m] + r / np.maximum(L, 1e-6) * (np.minimum(L, .055) - L) * w
    return Q
P = tuck(P); PH = tuck(PH); suit.data.vertices.foreach_set('co', P.ravel()); hi.data.vertices.foreach_set('co', PH.ravel()); suit.data.update(); hi.data.update()
NO = .08
def seams(P, W):
    """signed distances (m) to sewing lines, and stretch-panel mask + rib coordinate"""
    n = len(P); x, y, z = P.T; yy = y - .0; tor = g_(W, 'Hips', 'Spine', 'Chest', 'UpperChest', 'LeftShoulder', 'RightShoulder'); F = np.full((7, n), NO); g = tor > .45; ax = np.abs(x); fr = y > -.005
    def put(k, v, m): F[k][m] = v[m]
    put(0, ax - (.088 + .035 * np.clip((z - 1.05 * s) / .35, -.4, 1.2)), g & fr); put(0, ax - (.075 + .050 * np.clip((z - 1.05 * s) / .35, -.4, 1.2) ** 2), g & ~fr)
    put(1, z - (1.030 * s), g); put(2, z - (1.315 * s + .25 * ax), g & ~fr); put(2, z - (1.375 * s - .16 * ax), g & fr)
    bk_ = g & ~fr & (z > 1.03 * s) & (z < 1.30 * s); put(6, np.minimum(ax, np.abs(z - (1.215 * s + .30 * ax))), bk_); put(6, ax, g & ~fr & (z < 1.03 * s))
    st = np.zeros(n); rib = np.zeros(n)
    lo = g & ~fr & (np.abs(z - 1.085 * s) < .055) & (ax < .115); st[lo] = 1; rib[lo] = z[lo]
    for S, sg in SG.items():
        up = g_(W, S + 'UpperArm') > .5; la = g_(W, S + 'LowerArm') > .5; ul = g_(W, S + 'UpperLeg') > .5; ll = g_(W, S + 'LowerLeg') > .5
        t, a, r, L = limb(P, J[S + 'Shoulder'], J[S + 'Elbow'], (0, 1, 0)); put(3, (np.abs(a) - 1.15) * r, up); put(4, t - L * .52, up); m = up & (t > L * .70) & (np.abs(a) < 1.1); st[m] = 1; rib[m] = t[m]
        t, a, r, L = limb(P, J[S + 'Elbow'], J[S + 'Wrist'], (0, 1, 0)); put(3, (np.abs(a) - 1.15) * r, la); put(4, t - L * .40, la); m = la & (t < L * .30) & (np.abs(a) < 1.1); st[m] = 1; rib[m] = t[m] + .5
        t, a, r, L = limb(P, J[S + 'Hip'], J[S + 'Knee'], (0, 1, 0)); put(3, (np.abs(a) - .95) * r, ul); put(4, t - L * .60, ul); m = ul & (t > L * .62) & (t < L * .82) & (np.abs(a) < .95); st[m] = 1; rib[m] = t[m]; m = ul & (t > L * .80) & (np.abs(a) > 2.2); st[m] = 1; rib[m] = t[m]
        t, a, r, L = limb(P, J[S + 'Knee'], J[S + 'Ankle'], (0, 1, 0)); put(3, (np.abs(a) - 1.05) * r, ll); m = ll & (t < L * .35) & (np.abs(a) > 2.0); st[m] = 1; rib[m] = t[m] + .5
        h = g_(W, S + 'Hand', *[b for b in BN if b.startswith(S) and any(q in b for q in ('Thumb', 'Index', 'Middle', 'Ring', 'Little'))]) > .6
        t, a, r, L = limb(P, J[S + 'Wrist'], J[S + 'Middle0'], (sg, 0, .3)); put(5, t - L * .32, h)
    return F, st, rib
FH, STH, RIB = seams(PH, WH); STH = smooth_field(STH, 2, E3)

# ------------------------------------------------------------- overlays: panels cut from the suit along smooth implicit outlines
OUT = []
def reg(name, Pn, Fn, Wn, m, uv=None):
    o = raw_obj(name, Pn, Fn); o.data.materials.append(mat(m)); o['uvd'] = False; o['lod'] = 2; OUT.append([o, np.asarray(Pn, float), Wn]); return o
def clip(P, F, W, f, snap=.18):
    f = f.copy(); ed = {}; f[np.abs(f) < 1e-7] = 1e-7; F = np.asarray(F); F = F[(f[F] > 0).any(1)]
    if not len(F): return None
    P2 = list(P); W2 = list(W); fv = list(f); out = []
    def cut(i, j):
        k = (min(i, j), max(i, j))
        if k not in ed: t = fv[k[0]] / (fv[k[0]] - fv[k[1]]); ed[k] = len(P2); P2.append(P[k[0]] * (1 - t) + P[k[1]] * t); W2.append(W[k[0]] * (1 - t) + W[k[1]] * t)
        return ed[k]
    for tri in F:
        q = [f[i] > 0 for i in tri]
        if not any(q): continue
        if all(q): out.append(tuple(tri)); continue
        poly = []
        for a in range(3):
            i, j = tri[a], tri[(a + 1) % 3]
            if f[i] > 0: poly.append(i)
            if (f[i] > 0) != (f[j] > 0): poly.append(cut(i, j))
        out.append(tuple(poly))
    if not out: return None
    ids = np.unique([i for t in out for i in t]); m = {v: k for k, v in enumerate(ids)}; return np.array(P2)[ids], [tuple(m[i] for i in t) for t in out], np.array(W2)[ids]
def clean(o, d=.0016):
    bm = bmesh.new(); bm.from_mesh(o.data); bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=d); bmesh.ops.dissolve_degenerate(bm, edges=bm.edges, dist=d * .5); bm.to_mesh(o.data); bm.free()
_KD = {}
from mathutils.kdtree import KDTree
def srckd(P_, F_):
    if id(P_) not in _KD:
        kd = KDTree(len(P_)); [kd.insert(q, i) for i, q in enumerate(P_)]; kd.balance(); _KD[id(P_)] = (kd, smooth_field(vnormals(P_, F_), 2, np.vstack([F_[:, :2], F_[:, 1:], F_[:, ::2]])), P_)
    return _KD[id(P_)][:2]
def overlay(name, f, m, off=.0015, th=.004, bev=.0012, dome=0., R=.05, src_=None, smooth_n=2, pw=.5):
    """panel where f>0 (metres inside its outline), lifted off the suit, optionally domed"""
    P_, F_, W_ = src_ or (P, TRI, W); r = clip(P_, F_, W_, f); off = off + (.0010 if src_ is None else 0)
    if r is None: log('EMPTY overlay', name); return
    p, t, w = r; kd, Ns = srckd(P_, F_); nn = np.array([np.mean([Ns[i] * 1 / (d + 1e-4) for _, i, d in kd.find_n(q, 3)], 0) for q in p]); nn /= np.linalg.norm(nn, axis=1, keepdims=True); fi = np.array([np.average([f[i] for _, i, d in L], weights=[1 / (d + 1e-5) for _, i, d in L]) for L in (kd.find_n(q, 3) for q in p)])
    o = reg(name, p, t, w, m); clean(o); me = o.data; q = np.array([v.co[:] for v in me.vertices]); idx = [kd.find(v)[1] for v in q]; kp = KDTree(len(p)); [kp.insert(a, i) for i, a in enumerate(p)]; kp.balance(); ii = [kp.find(v)[1] for v in q]
    q = q + nn[ii] * (off + dome * np.clip(np.clip(fi[ii], 0, None) / R, 0, 1) ** pw)[:, None]
    e = np.array([x.vertices[:] for x in me.edges]); q = smooth_field(q, smooth_n, e, .35) if dome else q
    me.vertices.foreach_set('co', q.ravel()); me.update(); finish_shell(o, th, bev, False); OUT[-1][1] = p
    return o
def ell(P, c, rad, sg=1, exp=2.0):
    """signed-distance-like ellipsoid field: >0 inside, metres"""
    d = np.abs((P - c) / np.array(rad)); return (1 - (d ** exp).sum(1) ** (1 / exp)) * min(rad)
def lframe(P, c, ax, n):
    ax = np.array(ax, float); ax /= np.linalg.norm(ax); n = np.array(n, float); n -= ax * (n @ ax); n /= np.linalg.norm(n); b = np.cross(ax, n); d = P - c; return np.c_[d @ ax, d @ b, d @ n]
ACC, TRIM = 'leather_accent', 'leather_trim'
EL = np.array([e.vertices[:] for e in suit.data.edges]); P_low, W_low = P, W; PF = smooth_field(P, 3, EL) + vnormals(P, TRI) * .001; P = smooth_field(P, 12, EL); _n = vnormals(P, TRI); _d = np.maximum(np.einsum('ij,ij->i', P_low - P, _n), 0)
for _ in range(2): _e = _d.copy(); np.maximum.at(_e, EL[:, 0], _d[EL[:, 1]]); np.maximum.at(_e, EL[:, 1], _d[EL[:, 0]]); _d = _e
P = P + _n * (.0022 + smooth_field(_d, 3, EL))[:, None]
x, y, z = P.T; tor = g_(W, 'Hips', 'Spine', 'Chest', 'UpperChest', 'LeftShoulder', 'RightShoulder')
for S, sg in SG.items():
    sh, el, wr, hp, kn, an = [J[S + q] for q in ('Shoulder', 'Elbow', 'Wrist', 'Hip', 'Knee', 'Ankle')]; ua = (el - sh) / np.linalg.norm(el - sh); la = (wr - el) / np.linalg.norm(wr - el); tl = (kn - hp) / np.linalg.norm(kn - hp); sl = (an - kn) / np.linalg.norm(an - kn)
    outw = np.array([sg * .82, 0, .57]); arm_ = g_(W, S + 'UpperArm', S + 'Shoulder', S + 'LowerArm') > .25
    q = lframe(P, sh + ua * .035 + outw * .055, ua, outw); f = ell(q, 0, (.088, .066, .075), exp=2.4); overlay(S + 'cup', np.where(arm_ | (sg * x > .10), f, -.05), ACC, .002, .006, .0016, .008, .05)
    q = lframe(P, sh + ua * .025 + outw * .06, ua, outw); f = ell(q, 0, (.050, .036, .075), exp=2.6); overlay(S + 'cap', np.where(arm_ | (sg * x > .10), f, -.05), 'plastic', .0115, .006, .0016, .004, .03)
    t, a_, r, L = limb(P, sh, el, outw); f = np.minimum.reduce([.021 - np.abs(a_ * r), t - .128, L - .055 - t]); overlay(S + 'armstripe', np.where(g_(W, S + 'UpperArm') > .3, f, -.05), ACC, .0014, .003, .001)
    bk = np.array([0, -1, 0]) + np.array([sg * .35, 0, 0]); q = lframe(P, el + la * .012, la, bk); f = ell(q, 0, (.082, .046, .09), exp=2.3); overlay(S + 'elbow', np.where(arm_, np.minimum(f, q[:, 2] + .015), -.05), ACC, .002, .006, .0016, .009, .04)
    q = lframe(P, el + la * .010, la, bk); f = ell(q, 0, (.046, .025, .09), exp=2.6); overlay(S + 'elbow slider', np.where(arm_, np.minimum(f, q[:, 2] + .015), -.05), 'plastic', .012, .006, .0016, .004, .02)
    t, a_, r, L = limb(P, el, wr, outw); fa = g_(W, S + 'LowerArm') > .4; f = np.minimum.reduce([.017 - np.abs(a_ * r), t - .095, L - .075 - t]); overlay(S + 'forestripe', np.where(fa, f, -.05), ACC, .0014, .003, .001)
    # gauntlet cuff + strap
    hd = g_(W, S + 'LowerArm', S + 'Hand') > .5; f = np.minimum(t - (L - .088), L + .012 - t); overlay(S + 'cuff', np.where(hd, f, -.05), TRIM, .0050, .006, .002, .0045, .05, pw=.8); f = np.minimum(t - (L - .034), L - .010 - t); overlay(S + 'strap', np.where(hd, f, -.05), ACC, .0112, .003, .0012)
    # knuckles
    kc = np.mean([J[S + n + '0'] for n in ('Index', 'Middle', 'Ring', 'Little')], 0); ka = J[S + 'Index0'] - J[S + 'Little0']; hx = J[S + 'Middle1'] - wr; dn = np.cross(hx, ka); dn /= np.linalg.norm(dn); dn *= np.sign(dn[0]) * sg; J[S + 'Dorsal'] = dn; hnd = g_(W, S + 'Hand', S + 'IndexProximal', S + 'MiddleProximal', S + 'RingProximal', S + 'LittleProximal') > .5
    q = lframe(P, kc + dn * .012 - hx / np.linalg.norm(hx) * .010, ka, dn); f = ell(q, 0, (.043, .017, .05), exp=2.8); overlay(S + 'knuckle', np.where(hnd, np.minimum(f, q[:, 2] + .008), -.05), 'plastic', .0022, .004, .0014, .0055, .014)
    for n in ('Index', 'Middle', 'Ring', 'Little'):
        c0 = J[S + n + '0'] * .45 + J[S + n + '1'] * .55; q = lframe(P, c0 + dn * .008, J[S + n + '1'] - J[S + n + '0'], dn); f = ell(q, 0, (.014, .0068, .02), exp=2.6); overlay(S + n + 'pad', np.where((q[:, 2] > -.006) & (g_(W, S + n + 'Proximal', S + n + 'Intermediate') > .5), f, -.05), 'plastic', .0012, .003, .0009, .0025, .006)
    # knee cup, puck, thigh stripe
    lg = g_(W, S + 'UpperLeg', S + 'LowerLeg') > .5; fw = np.array([sg * .10, 1, 0]); q = lframe(P, kn + sl * .015 + np.array([0, .045, 0]), sl, fw); f = ell(q, 0, (.112, .062, .09), exp=2.4); overlay(S + 'knee', np.where(lg, np.minimum(f, q[:, 2] + .050), -.05), ACC, .002, .007, .002, .010, .05)
    q = lframe(P, kn + sl * .005 + np.array([0, .05, 0]), sl, fw); f = ell(q, 0, (.060, .036, .09), exp=2.7); overlay(S + 'kneecap', np.where(lg, np.minimum(f, q[:, 2] + .045), -.05), 'plastic', .0135, .006, .0016, .004, .03)
    of_ = np.array([sg, .22, 0]); q = lframe(P, kn + sl * .040 + of_ * .05, sl, of_); f = ell(q, 0, (.044, .030, .06), exp=3); overlay(S + 'slider', np.where(lg, np.minimum(f, q[:, 2] + .035), -.05), 'plastic', .003, .014, .003, .008, .02)
    t, a_, r, L = limb(P, hp, kn, of_); f = np.minimum.reduce([.026 - np.abs(a_ * r), t - .10, L - .125 - t]); overlay(S + 'thighstripe', np.where(g_(W, S + 'UpperLeg') > .5, f, -.05), ACC, .0014, .003, .001)
# torso: hump, diagonal sash, belt, zip, collar, back plate
overlay('hump', smooth_field(np.minimum(ell(P, np.array([0, -.10, 1.355 * s]), (.074, .16, .150), exp=2.3), -.02 - y), 4, EL), ACC, .003, .008, .003, .026, .065, pw=.75)
for sg in (1, -1):
    ax_ = sg * x; overlay(f'scapula{sg}', smooth_field(np.minimum.reduce([.036 - np.abs(ax_ - .108 - .16 * (z - 1.245 * s)), .075 - np.abs(z - 1.245 * s), -.02 - y, (tor - .5) * .2]), 3, EL), TRIM, .0022, .005, .002, .006, .03)
for k in range(3): overlay(f'spine{k}', np.minimum(ell(P, np.array([0, -.10, (1.183 - .032 * k) * s]), (.050 - .005 * k, .16, .0135), exp=2.6), -.02 - y), TRIM, .0024, .005, .002, .006, .012)
d = np.array([.80, .60]); f = .030 - np.abs((x - .02) * d[1] * 1. + (z - 1.265 * s) * d[0]); lim = np.minimum.reduce([.158 - np.abs(x), 1.40 * s - z]); overlay('sash', np.minimum.reduce([f, lim, (y + .01) * .8, (tor - .55) * .2]), ACC, .0022, .003, .001, src_=(PF, TRI, W))
f = .014 - np.abs(z - 1.030 * s - .010 * (y < 0)); overlay('belt', np.where(tor + g_(W, 'LeftUpperLeg', 'RightUpperLeg') > .8, f, -.05), TRIM, .0022, .004, .0014)
overlay('zip', np.where((y > .02), np.minimum.reduce([.0060 - np.abs(x), z - 1.05 * s, 1.435 * s - z]), -.05), 'metal', .0052, .003, .0009, src_=(PF, TRI, W)); overlay('zipflap', np.where((y > .02), np.minimum.reduce([.017 - np.abs(x), z - 1.045 * s, 1.44 * s - z]), -.05), TRIM, .0028, .003, .001, src_=(PF, TRI, W))
RT = np.vstack([Fq[:, [0, 1, 2]], Fq[:, [0, 2, 3]]]); RP = smooth_field(RAW, 2); RT = RT[np.linalg.norm(np.cross(RP[RT[:, 1]] - RP[RT[:, 0]], RP[RT[:, 2]] - RP[RT[:, 0]]), axis=1) > 1e-10]; nk = (RP, RT, W0); zz = RP[:, 2] + .30 * (RP[:, 1] - .03); nx = .095 - np.abs(RP[:, 0])
overlay('neck', np.minimum.reduce([zz - 1.395 * s, 1.555 * s - RP[:, 2], nx, .125 - RP[:, 1]]), 'seat', .003, .004, .001, src_=nk); overlay('collar', np.minimum.reduce([zz - 1.372 * s, 1.462 * s - zz, nx]), TRIM, .0135, .008, .004, src_=nk); overlay('collar tab', np.minimum.reduce([zz - 1.425 * s, 1.448 * s - zz, .022 - np.abs(RP[:, 0]), RP[:, 1] - .02]), ACC, .0215, .003, .0012, src_=nk)

# ------------------------------------------------------------- boots
def boot(S):
    sg = SG[S]; A, B = J[S + 'Ankle'], J[S + 'Toe']; k = .93 if F_ else 1.; d = (B - A) * [1, 1, 0]; d /= np.linalg.norm(d); w = np.array([d[1], -d[0], 0]); kn = J[S + 'Knee']; org = np.array([A[0], A[1], 0])
    R = [((.214, .040), (.213, .026), .010), ((.207, .064), (.208, .018), .030), ((.186, .077), (.187, .015), .042), ((.150, .088), (.150, .015), .049), ((.110, .100), (.112, .015), .050), ((.080, .114), (.070, .015), .046), ((.063, .132), (.025, .017), .043), ((.056, .152), (-.020, .018), .041), ((.054, .174), (-.062, .021), .041), ((.054, .197), (-.083, .048), .042), ((.056, .220), (-.081, .095), .045), ((.060, .247), (-.074, .160), .050), ((.066, .277), (-.075, .225), .057), ((.069, .307), (-.078, .287), .060), ((.070, .337), (-.081, .330), .062)]
    TB = np.array([[*r[0], *r[1], r[2]] for r in R]); TB[:, :4] *= k; TB[:, 4] *= k; TB = np.array(catmull_nd(TB, 4)); K = 36; pts = []; cs = []
    for tx, tz, bx, bz, hw in TB:
        c = np.array([(tx + bx) / 2, (tz + bz) / 2]); u = np.array([tx - bx, tz - bz]) / 2
        for j in range(K):
            th = 2 * PI * j / K; ex = 2 / 2.5; cc = math.copysign(abs(math.cos(th)) ** ex, math.cos(th)); ss = math.copysign(abs(math.sin(th)) ** ex, math.sin(th)); q = c + u * ss; zz = max(q[1], .0145 * k); lean = max(0, zz - A[2]) / (kn[2] - A[2]); pts.append(org + d * q[0] + w * hw * cc + np.array([(kn - A)[0] * lean, (kn - A)[1] * lean, zz])); cs.append((q[0], hw * cc * sg, zz))
    pts = np.array(pts); cs = np.array(cs); n = len(TB); F = [(i * K + j, i * K + (j + 1) % K, (i + 1) * K + (j + 1) % K, (i + 1) * K + j) for i in range(n - 1) for j in range(K)] + [tuple(range(K))[::-1]]
    T3 = []; [T3.extend([(f[0], f[i], f[i + 1]) for i in range(1, len(f) - 1)]) for f in F]; T3 = np.array(T3); mid = pts.mean(0); nn = np.cross(pts[T3[:, 1]] - pts[T3[:, 0]], pts[T3[:, 2]] - pts[T3[:, 0]])
    ring0 = pts[(n // 2) * K:(n // 2 + 1) * K].mean(0); t0 = np.where((T3 // K == n // 2).all(1) | (T3 // K).min(1) == n // 2)[0]
    if np.einsum('ij,ij->i', nn[t0], pts[T3[t0]].mean(1) - ring0).sum() < 0: F = [f[::-1] for f in F]; T3 = T3[:, ::-1]
    ww = np.zeros((len(pts), len(BN))); lo = np.clip((pts[:, 2] - .085) / .10, 0, 1); lo = lo * lo * (3 - 2 * lo); to = np.clip((cs[:, 0] / k - .095) / .05, 0, 1) * (1 - lo); ww[:, BI[S + 'LowerLeg']] = lo; ww[:, BI[S + 'Toes']] = to; ww[:, BI[S + 'Foot']] = 1 - lo - to
    # ankle flex creases
    cr = np.exp(-((cs[:, 0] / k - .055) / .03) ** 2) * np.clip((cs[:, 2] - .10) / .03, 0, 1) * np.clip((.20 - cs[:, 2]) / .03, 0, 1); N_ = vnormals(pts, T3); pts = pts + N_ * (.0024 * np.sin(cs[:, 2] * 420) * cr)[:, None]
    reg(S + 'boot', pts, F, ww, TRIM); sr = (pts, T3, ww); a, b, c = cs[:, 0] / k, cs[:, 1] / k, cs[:, 2] / k
    ov = lambda n, f, m, *q, **kw: overlay(S + n, f * k, m, *q, src_=sr, **kw)
    ov('shin', np.minimum.reduce([.034 - np.abs(b), c - .185, .322 - c, a - .005]), ACC, .002, .006, .002, dome=.007, R=.03); ov('shin rib', np.minimum.reduce([.011 - np.abs(b), c - .205, .312 - c, a - .005]), 'plastic', .010, .005, .0015, dome=.003, R=.01)
    ov('ankle', np.minimum(.028 - np.hypot(a + .008, c - .105), b), 'plastic', .002, .005, .0018, dome=.006, R=.02); ov('heel', np.minimum.reduce([.090 - c, c - .022, .034 - np.abs(b), -.03 - a]), 'plastic', .002, .005, .0015, dome=.004, R=.02)
    ov('toe', np.minimum.reduce([a - .152, .200 - a, b + .012, c - .034]), 'plastic', .0015, .004, .0014, dome=.003, R=.02); ov('strap1', .013 - np.abs(c - .165 - .25 * a), TRIM, .0035, .003, .0012); ov('strap2', np.minimum(.012 - np.abs(a - .085 + (c - .10) * .3), c - .035), TRIM, .003, .003, .0012)
    # sole
    pr = [(.219, 0)] + [(q, h) for q, h in ((.215, .016), (.206, .029), (.184, .041), (.148, .049), (.110, .049), (.066, .041), (.015, .036), (-.040, .036), (-.070, .029), (-.084, .012))]; ol = pr + [(q, -h) for q, h in pr[:0:-1]]; ol = catmull([(q * k, h * k, 0) for q, h in ol], 3, closed=True); ol = np.array([p[:] for p in ol]); secs = []
    for zz, g in ((.0, .95), (.003, .985), (.018, .985), (.021, .95)): secs.append([org + d * (p[0] * g if p[0] < 0 else p[0] * (1 - (1 - g) * .4)) + w * p[1] * g + np.array([0, 0, zz + (.009 * max(0, 1 - abs(p[0] - .030 * k) / .040) if zz < .01 else 0) + .010 * max(0, (p[0] - .15) / .07) ** 2]) for p in ol])
    m_ = len(ol); sp = np.array([q for sec in secs for q in sec]); SF = [(i * m_ + j, i * m_ + (j + 1) % m_, (i + 1) * m_ + (j + 1) % m_, (i + 1) * m_ + j) for i in range(3) for j in range(m_)] + [tuple(range(m_)), tuple(range(3 * m_, 4 * m_))]; o = reg(S + 'sole', sp, SF, None, 'rubber'); bm = bmesh.new(); bm.from_mesh(o.data); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.to_mesh(o.data); bm.free(); o.data.set_sharp_from_angle(angle=.8)
    s_ = (sp - org) @ d / k; w2 = np.zeros((len(sp), len(BN))); to = np.clip((s_ - .095) / .05, 0, 1); w2[:, BI[S + 'Toes']] = to; w2[:, BI[S + 'Foot']] = 1 - to; OUT[-1][2] = w2
    # sleeve top trim
    top = pts[-K:]; c0 = top.mean(0); sw = tube([V(q) for q in top], .0045, TRIM, 'x', closed=True, smooth_path=False, seg=8); kmlib.parts.clear(); w3 = np.zeros((len(sw.data.vertices), len(BN))); w3[:, BI[S + 'LowerLeg']] = 1; OUT.append([sw, np.array([v.co[:] for v in sw.data.vertices]), w3])
def catmull_nd(P, n):
    P = np.asarray(P); out = []; N_ = len(P)
    for i in range(N_ - 1):
        p0, p1, p2, p3 = P[max(i - 1, 0)], P[i], P[i + 1], P[min(i + 2, N_ - 1)]
        for t in np.linspace(0, 1, n, endpoint=False): out.append(.5 * ((2 * p1) + (-p0 + p2) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t * t + (-p0 + 3 * p1 - 3 * p2 + p3) * t ** 3))
    out.append(P[-1]); return out
boot('Right'); boot('Left')

# ------------------------------------------------------------- helmet
hk = .945 if F_ else .975; HC = np.array([0, .054 * s, 1.574 * s]); wH = np.zeros(len(BN)); wH[BI['Head']] = 1
def hsurf(D):
    D = np.asarray(D, float); az = np.arctan2(D[:, 0], D[:, 1]); eln = np.arctan2(D[:, 2], np.hypot(D[:, 0], D[:, 1])); fr = D[:, 1] > 0; up = D[:, 2] > 0
    a = .1275 * np.where(up, 1, 1 - .16 * np.clip(-D[:, 2], 0, 1) ** 1.5); b = np.where(fr, .158, .160); c = np.where(up, .139, .166); p = 2.22
    r = ((np.abs(D[:, 0]) / a) ** p + (np.abs(D[:, 1]) / b) ** p + (np.abs(D[:, 2]) / c) ** p) ** (-1 / p)
    r += .020 * np.exp(-((eln + .62) / .30) ** 2) * np.exp(-(az / .55) ** 2)                               # chin bar
    r -= .006 * np.exp(-((eln + .30) / .10) ** 2) * np.exp(-((np.abs(az) - 1.15) / .45) ** 2)               # cheek scallop
    r += .021 * np.exp(-((eln - .30) / .13) ** 2) * np.exp(-((np.abs(az) - PI) / .55) ** 2)                 # rear spoiler lip
    r -= .008 * np.exp(-((eln - .02) / .13) ** 2) * np.exp(-((np.abs(az) - PI) / .75) ** 2)                # waist under the spoiler
    r += .006 * np.exp(-((eln + .30) / .09) ** 2) * np.exp(-((np.abs(az) - PI) / 1.0) ** 2)                # rear skirt crease
    r += .0045 * np.exp(-(D[:, 0] / .10) ** 2) * (eln > -.1) * np.clip(D[:, 2], 0, 1)                      # crown ridge
    return r * hk
nu, nv = 88, 48; D = []; 
for i in range(nv + 1):
    e = -PI / 2 + PI * i / nv
    for j in range(nu): a_ = 2 * PI * j / nu; D.append((math.cos(e) * math.sin(a_), math.cos(e) * math.cos(a_), math.sin(e)))
D = np.array(D); HR = hsurf(D); HP = D * HR[:, None]; HT = np.array([t for i in range(nv) for j in range(nu) for t in ((i * nu + j, i * nu + (j + 1) % nu, (i + 1) * nu + (j + 1) % nu), (i * nu + j, (i + 1) * nu + (j + 1) % nu, (i + 1) * nu + j))]); A_ = HP[HT]; ok = np.linalg.norm(np.cross(A_[:, 1] - A_[:, 0], A_[:, 2] - A_[:, 0]), axis=1) > 1e-9; HT = HT[ok]
nn = np.cross(HP[HT[:, 1]] - HP[HT[:, 0]], HP[HT[:, 2]] - HP[HT[:, 0]])
if np.einsum('ij,ij->i', nn, HP[HT].mean(1)).sum() < 0: HT = HT[:, ::-1]
az = np.arctan2(D[:, 0], D[:, 1]); hx, hy, hz_ = HP.T / hk; HWt = np.tile(wH, (len(HP), 1)); hs_ = (HP + HC, HT, HWt)
cut_ = hz_ + .122 + .13 * hy * (hy > 0) + .225 * hy * (hy < 0); arc = az * .125
def port(gx, gz, zc=.004): return (1 - ((np.abs(arc) / gx) ** 3.6 + (np.abs(hz_ - zc - .010 * np.cos(az * 1.2)) / gz) ** 3.0) ** (1 / 3.2)) * gz
eye = port(.158, .050); hv = lambda n, f, m, *q, **kw: overlay('helmet ' + n, f * hk, m, *q, src_=hs_, **kw)
hv('shell', np.minimum(cut_, -eye), 'paint_secondary', 0, .012, .002); hv('visor', port(.170, .056), 'visor', .0022, .0025, .001); hv('gasket', np.minimum(port(.164, .0535), .006 - port(.164, .0535)), 'rubber', .0008, .002, .0006)
hv('extractor', np.where(hy < -.05, np.minimum(.052 - np.abs(hx), .0115 - np.abs(hz_ + .030)), -.05), 'plastic', .001, .005, .0016, dome=.004, R=.010); [hv(f'extractor slot{q}', np.where(hy < -.05, np.minimum(.015 - np.abs(hx - q * .027), .0034 - np.abs(hz_ + .030)), -.05), 'rubber', .0056, .002, .0008) for q in (-1, 1)]
hv('pivot R', np.where(hx > 0, .021 - np.hypot(hy + .012, hz_ - .006), -.05), 'plastic', .0045, .006, .0018, dome=.002, R=.02); hv('pivot L', np.where(hx < 0, .021 - np.hypot(hy + .012, hz_ - .006), -.05), 'plastic', .0045, .006, .0018, dome=.002, R=.02)
hv('blade', np.minimum.reduce([.021 - np.abs(hz_ + .035 + .50 * (hy + .01)) * .85, .070 - hy, cut_ - .012, -eye - .010, hz_ + .100]), 'paint_primary', .0006, .0008, .0006)
hv('crown', np.minimum.reduce([.024 - np.abs(hx - .030), hz_ - .068, -eye - .012]), 'paint_primary', .0006, .0008, .0006); hv('crown pin', np.minimum.reduce([.0035 - np.abs(hx + .006), hz_ - .068, -eye - .012]), 'plate', .0006, .0008, .0006)
hv('chin vent', np.where((hy > .1), np.minimum(.030 - np.abs(hx), .0085 - np.abs(hz_ + .083)), -.05), 'plastic', .001, .004, .0014, dome=.002, R=.008)
for q in (-1, 1): hv('brow vent' + str(q), np.where(hy > 0, np.minimum(.013 - np.abs(hx - q * .042), .015 - np.abs(hz_ - .108)), -.05), 'plastic', .0008, .004, .0014, dome=.0035, R=.010); hv('exhaust vent' + str(q), np.where(hy < -.05, np.minimum(.014 - np.abs(hx - q * .045), .010 - np.abs(hz_ - .062)), -.05), 'plastic', .001, .004, .0014, dome=.003, R=.010)
hv('spoiler', np.where((hy < -.05), np.minimum(.075 - np.abs(hx), .012 - np.abs(hz_ - .040)), -.05), 'plastic', .001, .006, .002, dome=.008, R=.012)
c = clip(HP * .90 + HC, HT, HWt, np.minimum(cut_ + .010, 1)); reg('helmet liner', *c, 'seat')
rim_ = clip(HP * .925 + HC, HT, HWt, np.minimum(cut_ + .030, .012 - cut_)); reg('neck roll', *rim_, 'seat')
# neck roll thickness
def nearest_w(o, P0, W0_):
    from mathutils.kdtree import KDTree
    kd = KDTree(len(P0)); [kd.insert(q, i) for i, q in enumerate(P0)]; kd.balance(); return W0_[[kd.find(v.co)[1] for v in o.data.vertices]]
finish_shell(OUT[-1][0], .010, .006, False)
def cut_loop(k, dz, n=64):
    """closed curve along the helmet's lower shell edge"""
    out = []
    for a in np.linspace(0, 2 * PI, n, endpoint=False):
        e = np.linspace(-1.35, .1, 240); D_ = np.c_[np.cos(e) * math.sin(a), np.cos(e) * math.cos(a), np.sin(e)]; H_ = D_ * hsurf(D_)[:, None] / hk
        c_ = H_[:, 2] + .122 + .13 * H_[:, 1] * (H_[:, 1] > 0) + .225 * H_[:, 1] * (H_[:, 1] < 0); i = int(np.argmax(c_ > 0)); out.append(V(H_[i] * hk * k + HC + np.array([0, 0, dz])))
    return out
for k, dz, r_, m_n in ((.995, .0, .0042, 'rubber'), (.905, -.010, .0125, 'seat')):
    sw = tube(cut_loop(k, dz), r_, m_n, 'x', closed=True, smooth_path=False, seg=8); kmlib.parts.clear(); OUT.append([sw, np.array([v.co[:] for v in sw.data.vertices]), np.tile(wH, (len(sw.data.vertices), 1))])
log('overlays', len(OUT), 'tris', tris([o for o, *_ in OUT]))
P, W = P_low, W_low
