"""Coconut palms, palmyra, tea hedges (and a silver oak that is not built): blender -b -P tools/modeling/palms_tea.py -- <work dir> [steps]
leaves  models every frond, fan, spray and tea shoot leaf by leaf and draws them flat into palm_atlas and hill_atlas
trees   builds the plants out of folded cards, near (l0), light (l1) and the flat picture palm_far; then run palms_tea_match.py -- <work dir> palm0,palm1,palm2,palmyra match fresh
All shapes are written by this file, no scans or bought models. Writes palms.json and PNG files; tools/modeling/palms_tea_cache.gd
packs them into assets/models/plants. Method after tools/modeling/plants.py (the firs)."""
import bpy, numpy as np, json, math, os, sys
ARG = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else ['.']
OUT = ARG[0]; PI = math.pi
SIZE = {'palm': (2048, 2048), 'hill': (2048, 1024)}
# x, y (from the top), width, height in pixels
CELL = {'frond0': (4, 4, 392, 1016), 'frond1': (404, 4, 392, 1016), 'frond2': (804, 4, 392, 1016), 'frond3': (1204, 4, 392, 1016),
        'bark_c': (1604, 4, 216, 1016), 'bark_p': (1828, 4, 216, 1016),
        'fan0': (4, 1028, 504, 504), 'fan1': (516, 1028, 504, 504), 'fan2': (1028, 1028, 504, 504), 'fan3': (1540, 1028, 504, 504),
        'nut': (4, 1540, 248, 248), 'fibre': (260, 1540, 248, 248), 'fruit': (4, 1796, 248, 248), 'stem': (516, 1540, 56, 504), 'stem_dry': (580, 1540, 56, 504),
        'boots': (772, 1540, 504, 504), 'flower': (1284, 1540, 376, 504),
        'spray0': (4, 4, 440, 1016), 'spray1': (452, 4, 440, 1016), 'bark_o': (900, 4, 120, 1016),
        'tea_top': (1028, 4, 1016, 504), 'tea_side': (1028, 516, 504, 504), 'shoot0': (1540, 516, 248, 504), 'shoot1': (1796, 516, 248, 504)}
KIND = lambda c: 'hill' if c[:3] in ('spr', 'tea', 'sho') or c == 'bark_o' else 'palm'
def uv(cell, x, y):
    """x across 0..1, y up 0..1 -> picture coordinates, v downwards"""
    a, b, w, h = CELL[cell]; W, H = SIZE[KIND(cell)]; return (a + x * w) / W, (b + (1 - y) * h) / H
lin = lambda c: np.where((c := np.asarray(c, float) / 255) <= .04045, c / 12.92, ((c + .055) / 1.055) ** 2.4)
rot = lambda a: np.array([[math.cos(a), -math.sin(a)], [math.sin(a), math.cos(a)]])
unit = lambda v: v / max(np.linalg.norm(v), 1e-9)

# ---------------------------------------------------------------- high models for the pictures
class Hi:
    def __init__(s): s.P, s.C, s.T, s.n = [], [], [], 0
    def strip(s, L, M, R, cl, cm, cr):
        k = len(L); s.P.append(np.stack([L, M, R], 1).reshape(-1, 3)); s.C.append(np.stack([cl, cm, cr], 1).reshape(-1, 3)); a = s.n + 3 * np.arange(k - 1)[:, None]
        for j in (0, 1): s.T += [a + [j, j + 1, j + 3], a + [j + 1, j + 4, j + 3]]
        s.n += 3 * k
    def blade(s, at, ang, L, w, col, bend=0, lift=0, droop=0, fold=.35, shape='lance', tip=None, rows=7, rib=1.25, roll=0):
        """one leaf: base point, direction in the picture (0 = up), length, width, linear colour"""
        t = np.linspace(0, 1, rows); a = ang + bend * t; st = np.r_[0, np.diff(t)] * L
        c = np.stack([at[0] + np.cumsum(-np.sin(a) * st * 1), at[1] + np.cumsum(np.cos(a) * st), at[2] + lift * t * L - droop * t * t * L], 1)
        prof = {'lance': np.minimum(1, t * 7 + .35) * np.clip(1 - t ** 3.2, 0, 1) + .02, 'leaf': np.sin(np.clip(t, .03, .985) * PI) ** .72, 'kite': np.minimum(t * 1.9 + .04, np.clip((1 - t) * 2.2, .02, 1))}[shape]
        n = np.stack([np.cos(a), np.sin(a), np.zeros(rows)], 1) * (w * .5 * prof)[:, None]; up = np.array([0, 0, 1.]) * (w * .5 * prof * fold)[:, None]; rl = np.array([0, 0, 1.]) * (w * .5 * prof * roll)[:, None]
        cc = np.repeat(np.asarray(col)[None], rows, 0)
        if tip is not None: cc = cc + (np.asarray(tip) - cc) * (np.clip((t - .72) / .28, 0, 1) ** 1.3)[:, None]
        s.strip(c - n + up - rl, c, c + n + up + rl, cc * .92, cc * rib, cc * 1.04)
    def mesh(s, name, off, scale, mat, box):
        P = np.concatenate(s.P); 
        if box[0] < 0: P[:, 0] *= min(1, box[1] * .99 / np.percentile(np.abs(P[:, 0]), 99.7))
        P[:, 0] = np.clip(P[:, 0], *box); P[:, 1] = np.clip(P[:, 1], .001, .999)
        P = P * scale + [off[0], off[1], 0]; T = np.concatenate(s.T); return add_mesh(name, P, None, T, [mat], col=np.c_[np.concatenate(s.C), np.ones(s.n)])

def frond(seed, dry=False):
    r = np.random.default_rng(seed); h = Hi(); g0, g1 = (lin([92, 118, 46]), lin([70, 100, 44])) if not dry else (lin([142, 118, 88]), lin([104, 84, 64])); ph = r.uniform(0, 6, 4)
    t = np.linspace(0, 1, 40); w = .0072 * (1 - t) ** .8 + .0011; z = np.zeros(40); z0 = np.zeros(40)
    st = lin([150, 146, 78]) if not dry else lin([150, 118, 78]); c = np.repeat(st[None], 40, 0) * (1.05 - .25 * t[:, None])
    h.strip(np.stack([-w, t, z0 + .02], 1), np.stack([z, t, z0 + .02 + w], 1), np.stack([w, t, z0 + .02], 1), c * .8, c * 1.1, c * .8)
    n = 104
    for s in (-1, 1):
        for i in range(n):
            q = min(max((i + r.uniform(-.25, .25)) / (n - 1), 0), 1); t = .155 + .84 * min(max(q, 0), 1); wave = .10 * math.sin(q * 21 + ph[0] + s) + .07 * math.sin(q * 47 + ph[1] * s)
            a = math.radians(72 - 50 * q ** 1.25) + wave * (1 - .4 * q) + r.normal(0, .035)
            L = .196 * np.interp(q, [0, .08, .3, .55, .8, 1], [.42, .72, 1, .97, .72, .34]) * r.uniform(.9, 1.06)
            if r.random() < (.05 if not dry else .22): L *= r.uniform(.35, .8)
            if dry and r.random() < .12: continue
            col = (g0 + (g1 - g0) * r.random()) * r.uniform(.8, 1.18) * (1.12 - .2 * q); tip = lin([150, 128, 62]) if r.random() < .45 else col * 1.12
            h.blade((s * .004, t, r.uniform(-.012, .012)), -s * a, L, .0092 * r.uniform(.85, 1.12), col, bend=s * r.uniform(.02, .24) * (1 if not dry else 1.8), droop=r.uniform(-.05, .12), fold=.55, tip=tip, rows=7, rib=1.35, roll=s * r.uniform(-.2, .5))
    top = max(p[:, 1].max() for p in h.P); h.P = [p * [1, .995 / top, 1] for p in h.P]; return h

def fan(seed, dry=False):
    r = np.random.default_rng(seed); h = Hi(); g0, g1 = (lin([104, 124, 78]), lin([78, 100, 62])) if not dry else (lin([146, 124, 96]), lin([104, 86, 68])); n = 58; ph = r.uniform(0, 6, 3)
    for i in range(n):
        u = (i + .5) / n * 2 - 1; a = u * math.radians(158) + r.normal(0, .012); L = .485 * (1 - .20 * abs(u) ** 2.2) * r.uniform(.93, 1.03) * (1 + .03 * math.sin(u * 9 + ph[0]))
        col = (g0 + (g1 - g0) * r.random()) * r.uniform(.84, 1.14); tip = lin([164, 146, 96]) if r.random() < .55 else col
        if dry and r.random() < .15: L *= r.uniform(.4, .8)
        w = 2 * math.tan(math.radians(316 / n / 2)) * .50 * 1.06; k = 12; t = np.linspace(0, 1, k); b = a + r.normal(0, .05 if not dry else .16) * np.clip(t - .45, 0, 1) ** 1.4 * 2.2
        pr = np.where(t < .52, t * 1.0 * .5 / .52 * 2, 0) ; hw = np.where(t < .50, t * L, (.5 * L) * np.clip((1 - t) / .5, 0, 1) ** .78) * w
        x = -np.sin(b) * t * L; y = np.cos(b) * t * L; z = .02 * (i % 2) * 0 + np.zeros(k); e = np.stack([np.cos(b), np.sin(b), np.zeros(k)], 1) * hw[:, None]; c = np.stack([x, y + .5, z], 1); f = np.array([0, 0, 1.]) * (hw * 1.15)[:, None]
        cc = np.repeat(col[None], k, 0); cc = cc + (tip - cc) * np.clip((t - .78) / .22, 0, 1)[:, None] ** 1.5; cc *= (.78 + .30 * t)[:, None]
        h.strip(c - e - f, c, c + e - f, cc * .72, cc * 1.35, cc * .98)
    c = lin([148, 146, 92]) if not dry else lin([146, 116, 80]); h.blade((0, .0, .03), 0,   .60, .020, c, fold=-.6, shape='lance', rows=8); return h

def flower(seed):
    r = np.random.default_rng(seed); h = Hi(); c = lin([188, 160, 84]); h.blade((0, .99, 0), PI, .75, .05, c * .9, fold=-.6, rows=8)
    for i in range(46):
        t = .2 + .75 * i / 46; s = 1 if i % 2 else -1; h.blade((0, 1 - t * .75, .02), PI - s * r.uniform(.2, .8), r.uniform(.2, .42), .014, c * r.uniform(.7, 1.15), bend=s * r.uniform(0, .5), fold=-.7, rows=6)
    return h

def spray(seed):
    """a silver oak branch end: ferny leaves cut twice, golden green, some showing the silver underside"""
    r = np.random.default_rng(seed); h = Hi(); wood = lin([112, 100, 84]); g0, g1 = lin([112, 122, 58]), lin([78, 100, 52]); silver = lin([140, 150, 122])
    h.blade((0, 0, 0), 0, .78, .014, wood, fold=-.8, rows=10)
    twigs = [(0, 0, 0, 1.)] + [(.12 + .5 * (i + .5) / 9 + r.uniform(-.02, .02), (1 if i % 2 else -1), r.uniform(.40, .65), r.uniform(.20, .30) * (1.1 - i * .045)) for i in range(9)]
    def leaf(p, a, L, col):
        b = r.uniform(-.4, .4); m = 9; h.blade(p, a, L, .006, col * 1.1, bend=b, fold=-.5, rows=6)
        for i in range(m):
            t = .16 + .8 * i / (m - 1); aa = a + b * t; q = (p[0] - math.sin(a + b * t * .5) * L * t, p[1] + math.cos(a + b * t * .5) * L * t, p[2] + r.uniform(0, .006))
            ll = L * .42 * math.sin(PI * (.22 + .72 * t)) * r.uniform(.85, 1.1)
            for s in (-1, 1):
                k = aa - s * (.95 - .3 * t); h.blade(q, k, ll, .0062, col * r.uniform(.85, 1.15), bend=s * r.uniform(0, .3), fold=.4, rows=5)
                for g in (.38, .66): h.blade((q[0] - math.sin(k) * ll * g, q[1] + math.cos(k) * ll * g, q[2]), k + (.6 if s > 0 else -.6), ll * .42, .0056, col * r.uniform(.8, 1.1), fold=.4, rows=4); h.blade((q[0] - math.sin(k) * ll * g, q[1] + math.cos(k) * ll * g, q[2]), k - (.6 if s > 0 else -.6), ll * .42, .0056, col * r.uniform(.8, 1.1), fold=.4, rows=4)
    for t, s, a, L in twigs:
        ang = -s * a
        if s: h.blade((0, t, 0), ang, L, .009, wood * 1.1, bend=s * .25, fold=-.8, rows=6)
        k = 8 if not s else 4
        for i in range(k):
            q = (.12 + .66 * (i + .5) / k) if not s else (.35 + .66 * i / (k - 1)); z = r.uniform(0, .05); d = -1 if i % 2 else 1; ln = L if s else 1
            p = (-math.sin(ang + s * .12) * L * q if s else 0, t + math.cos(ang + s * .12) * L * q if s else q, z); col = silver * r.uniform(.6, .9) if r.random() < .06 else (g0 + (g1 - g0) * r.random()) * r.uniform(.8, 1.2)
            leaf(p, ang + d * r.uniform(.35, 1.0) * (1 if i < k - 1 else .1), r.uniform(.17, .27), col)
    return h

def tea(what, seed):
    r = np.random.default_rng(seed); h = Hi(); old, mid, young = lin([56, 84, 38]), lin([96, 126, 48]), lin([164, 180, 78])
    def lf(x, y, z, a, L, col, tilt=0): h.blade((x, y, z), a, L, L * r.uniform(.40, .50), col, bend=r.uniform(-.25, .25), lift=tilt, droop=r.uniform(0, .35), fold=r.uniform(.15, .45), shape='leaf', rows=7, rib=1.3)
    if what == 'top':                                # 2.4 x 1.2 m of a plucked table from above, units of 1.2 m
        for lay, (n, L, c0, c1) in enumerate([(3400, .058, old * .8, old), (3400, .052, old, mid), (2200, .044, mid * .95, mid * 1.15)]):
            for _ in range(n): lf(r.uniform(-.03, 2.03), r.uniform(-.03, 1.03), lay * .03 + r.uniform(0, .03), r.uniform(0, 2 * PI), L * r.uniform(.7, 1.15), c0 + (c1 - c0) * r.random(), r.uniform(-.1, .5))
        for _ in range(760):
            x, y, a = r.uniform(0, 2), r.uniform(0, 1), r.uniform(0, 6.3); c = mid + (young - mid) * r.random() ** .8
            for k in range(3): lf(x, y, .10 + .01 * k, a + k * 2.2 + r.uniform(-.4, .4), r.uniform(.022, .040), c * r.uniform(.9, 1.1), .8)
    elif what == 'side':                             # one metre wide, .85 m of bush and ragged shoots above
        for i in range(60): h.blade((r.uniform(0, 1), -.02, 0), r.uniform(-.5, .5), r.uniform(.3, .55), r.uniform(.008, .02), lin([92, 78, 62]) * r.uniform(.4, .8), fold=-.7, rows=5)
        for lay, (n, L) in enumerate([(1500, .070), (1500, .064), (1300, .056)]):
            for _ in range(n):
                y = r.uniform(.07, .86) if lay else r.uniform(.14, .84); f = max(0, (y - .3) / .55); c = old + (mid - old) * min(1, f * r.uniform(.4, 1.3)); a = PI + r.uniform(-1.1, 1.1) if r.random() < .65 else r.uniform(0, 6.3)
                lf(r.uniform(-.03, 1.03), y, .02 + lay * .03 + r.uniform(0, .03), a, L * r.uniform(.7, 1.15), c * r.uniform(.8, 1.15) * (.55 + .45 * min(1, y / .35)), r.uniform(0, .5))
        for _ in range(230):
            x, y = r.uniform(0, 1), .80 + .10 * r.random() ** 1.5
            for k in range(4): lf(x, y, .12, r.uniform(-1.1, 1.1), r.uniform(.035, .062), (mid + (young - mid) * r.random()) * r.uniform(.85, 1.1), .3)
    else:                                            # shoots: stalk with leaves, 0.25 x 0.5 m
        for j in range(9):
            x = r.uniform(-.10, .10); a = -x * 3.2 + r.uniform(-.12, .12); L = r.uniform(.55, .93); h.blade((x, 0, 0), a, L, .012, mid * .8, fold=-.7, rows=6)
            for i in range(9):
                t = .12 + .86 * i / 8; s = 1 if i % 2 else -1; c = (old + (mid - old) * min(1, t * 1.5) if t < .7 else mid + (young - mid) * r.random()) * r.uniform(.85, 1.15)
                lf(x - math.sin(a) * L * t, math.cos(a) * L * t, .02 + r.uniform(0, .05), a + s * (1.05 - .8 * t) + r.uniform(-.2, .2), r.uniform(.12, .165) * (1.1 - .5 * t), c, .2)
    return h

# ---------------------------------------------------------------- drawing
def add_mesh(name, q, uvs, tri, mats, col=None, nrm=None):
    me = bpy.data.meshes.new(name); me.vertices.add(len(q)); me.vertices.foreach_set('co', q.astype(np.float32).ravel()); me.loops.add(tri.size); me.loops.foreach_set('vertex_index', tri.ravel().astype(np.int32))
    me.polygons.add(len(tri)); me.polygons.foreach_set('loop_start', np.arange(0, tri.size, 3, dtype=np.int32))
    if uvs is not None: me.uv_layers.new(name='UV').data.foreach_set('uv', uvs[tri.ravel()].astype(np.float32).ravel())
    if col is not None: me.color_attributes.new('Col', 'FLOAT_COLOR', 'POINT').data.foreach_set('color', col.astype(np.float32).ravel())
    if nrm is not None: me.attributes.new('Nrm', 'FLOAT_VECTOR', 'POINT').data.foreach_set('vector', nrm.astype(np.float32).ravel())
    for m in mats: me.materials.append(m)
    me.update(); o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o); return o

def node(n, kind, op=None, **vals):
    x = n.new('ShaderNode' + kind)
    if op: x.operation = op
    for k, v in vals.items(): x.inputs[int(k[1:])].default_value = v
    return x

def flat_mat(name, build):
    """plain colour, or the camera's view of the normal, switched by the node SW"""
    m = bpy.data.materials.new(name); m.use_nodes = True; n = m.node_tree.nodes; n.clear(); l = m.node_tree.links
    o = n.new('ShaderNodeOutputMaterial'); e = n.new('ShaderNodeEmission'); sw = n.new('ShaderNodeMix'); sw.data_type = 'RGBA'; sw.name = 'SW'; sw.inputs[0].default_value = 0
    col, alpha, normal = build(n, l); l.new(col, sw.inputs[6]); vt = n.new('ShaderNodeVectorTransform'); vt.vector_type = 'NORMAL'; vt.convert_from = 'WORLD'; vt.convert_to = 'CAMERA'; l.new(normal, vt.inputs[0])
    ma = n.new('ShaderNodeVectorMath'); ma.operation = 'MULTIPLY_ADD'; ma.inputs[1].default_value = (.5, .5, -.5); ma.inputs[2].default_value = (.5, .5, .5)
    l.new(vt.outputs[0], ma.inputs[0]); l.new(ma.outputs[0], sw.inputs[7]); l.new(sw.outputs[2], e.inputs[0])
    if alpha is None: l.new(e.outputs[0], o.inputs[0]); return m
    tr = n.new('ShaderNodeBsdfTransparent'); mx = n.new('ShaderNodeMixShader'); l.new(alpha, mx.inputs[0]); l.new(tr.outputs[0], mx.inputs[1]); l.new(e.outputs[0], mx.inputs[2]); l.new(mx.outputs[0], o.inputs[0]); return m

def leaf_mat(name, reach, dark):
    def build(n, l):
        c = n.new('ShaderNodeVertexColor'); c.layer_name = 'Col'; ao = n.new('ShaderNodeAmbientOcclusion'); ao.inputs['Distance'].default_value = reach; ao.samples = 4
        k = node(n, 'MapRange', _1=.15, _2=.9, _3=dark, _4=1.08); l.new(ao.outputs['AO'], k.inputs[0]); mul = node(n, 'VectorMath', 'SCALE'); l.new(c.outputs[0], mul.inputs[0]); l.new(k.outputs[0], mul.inputs['Scale'])
        return mul.outputs[0], None, n.new('ShaderNodeNewGeometry').outputs['Normal']
    return flat_mat(name, build)

def draw(path, w, h, size, centre, spp, look='Z'):
    sc = bpy.context.scene; cam = bpy.data.cameras.new('c'); cam.type = 'ORTHO'; cam.ortho_scale = size; cam.clip_end = 500; co = bpy.data.objects.new('c', cam); sc.collection.objects.link(co); sc.camera = co; co.location = centre
    if look == '-Y': co.rotation_euler = (PI / 2, 0, 0)
    sc.render.resolution_x, sc.render.resolution_y = w, h; sc.render.film_transparent = True; sc.render.engine = 'CYCLES'; sc.render.threads_mode = 'FIXED'; sc.render.threads = 4; sc.render.filter_size = 1.1
    cy = sc.cycles; cy.device = 'CPU'; cy.samples = spp; cy.use_denoising = False; cy.use_adaptive_sampling = False; cy.transparent_max_bounces = 128; cy.max_bounces = 0; sc.render.image_settings.file_format = 'PNG'; sc.render.image_settings.color_mode = 'RGBA'
    for tag in ('', '_n'):
        cy.samples = spp if not tag else 12
        sc.view_settings.view_transform = 'Raw' if tag else 'Standard'
        for m in bpy.data.materials:
            if m.use_nodes and 'SW' in m.node_tree.nodes: m.node_tree.nodes['SW'].inputs[0].default_value = 1. if tag else 0.
        sc.render.filepath = path + tag + '.png'; bpy.ops.render.render(write_still=True)

# ---------------------------------------------------------------- bark, nuts and other solid patches, written as numbers
def noise(h, w, beta, seed, stretch=(1, 1), lo=1):
    f = np.fft.fft2(np.random.default_rng(seed).standard_normal((h, w))); k = np.hypot(np.fft.fftfreq(h)[:, None] * h * stretch[0], np.fft.fftfreq(w)[None] * w * stretch[1]); k[0, 0] = 1
    f *= np.where(k >= lo, k ** -beta, 0); f[0, 0] = 0; a = np.real(np.fft.ifft2(f)); return a / a.std()
smooth = lambda x, a, b: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1))
def patches():
    """name -> (linear colour, height in pixels); rows run from the top"""
    out = {}; mix = lambda a, b, t: a + (b - a) * t[..., None]
    _, _, w, h = CELL['bark_c']; y, x = np.mgrid[0:h, 0:w].astype(float); r = np.random.default_rng(5)
    ys = [0.]; 
    while ys[-1] < h: ys.append(ys[-1] + r.uniform(26, 44))      # ring scars five to nine centimetres apart
    wob = noise(h, w, 1.6, 6, (1, 2)) * 3 + 3 * np.sin(x / w * 2 * PI); d = np.min(np.abs((y + wob)[..., None] - np.array(ys)), -1); ring = 1 - smooth(d, 1.5, 6.5); lip = smooth(d, 4, 8) * (1 - smooth(d, 8, 15))
    crack = smooth(noise(h, w, .9, 7, (.25, 1.6), 6), 1.2, 2.0); n1 = noise(h, w, 1.3, 8); n2 = noise(h, w, .5, 9, lo=20); lich = smooth(noise(h, w, 1.5, 10), .7, 1.4) * smooth(n2, -.6, .6)
    c = mix(lin([134, 124, 110]), lin([164, 154, 140]), np.clip(.5 + .3 * n1 + .12 * n2, 0, 1)); c = mix(c, lin([196, 192, 178]), lich * .5); c = mix(c, lin([64, 55, 46]), np.clip(ring * .72 + crack * .55, 0, .85)); out['bark_c'] = c, lip * 1.6 - ring * 3 - crack * 2.4 + n2 * .35 + n1 * .5
    n1 = noise(h, w, 1.2, 21); n2 = noise(h, w, .5, 22, lo=16); cr = smooth(noise(h, w, .8, 23, (.3, 1.5), 5), .7, 1.7); rg = np.clip(np.sin((y + noise(h, w, 1.5, 24) * 5) / 11.) * 2 - 1.1, 0, 1)
    c = mix(lin([74, 68, 63]), lin([112, 104, 97]), np.clip(.5 + .35 * n1 + .15 * n2, 0, 1)); c = mix(c, lin([36, 32, 30]), np.clip(cr * .7 + rg * .35, 0, .85)); out['bark_p'] = c, -cr * 3 - rg * 1.8 + n2 * .5
    _, _, w, h = CELL['bark_o']; n1 = noise(h, w, 1.2, 31); cr = smooth(noise(h, w, .8, 33, (.2, 1.6), 4), .3, 1.5); c = mix(lin([118, 112, 102]), lin([150, 144, 132]), np.clip(.5 + .4 * n1, 0, 1)); out['bark_o'] = mix(c, lin([58, 52, 45]), cr * .75), -cr * 3
    _, _, w, h = CELL['nut']; y, x = np.mgrid[0:h, 0:w] / h; n1 = noise(h, w, 1.4, 41); c = mix(lin([118, 134, 52]), lin([176, 150, 62]), smooth(y + .12 * n1, .15, 1.05)); c = mix(c, lin([104, 78, 48]), smooth(noise(h, w, 1.1, 42), 1.1, 1.9) * .8); c = mix(c, lin([96, 78, 50]), 1 - smooth(y, .03, .15)); out['nut'] = c, n1 * .5
    c = mix(lin([44, 34, 34]), lin([92, 60, 44]), smooth(y + .1 * n1, .5, 1)); out['fruit'] = c, n1 * .4
    _, _, w, h = CELL['fibre']; y, x = np.mgrid[0:h, 0:w].astype(float); wv = np.sin((x + y * .6) / 2.6) + np.sin((x - y * .6) / 2.9) + noise(h, w, .8, 51); c = mix(lin([70, 50, 34]), lin([150, 118, 78]), smooth(wv, -2, 2.4)); out['fibre'] = c, wv * .9
    for k, a, b in (('stem', [120, 126, 58], [160, 158, 86]), ('stem_dry', [118, 92, 62], [158, 128, 88])):
        _, _, w, h = CELL[k]; n1 = noise(h, w, .8, 61, (.15, 1.5)); y, x = np.mgrid[0:h, 0:w] / [[[h]], [[w]]]; out[k] = mix(lin(a), lin(b), np.clip(.5 + .3 * n1, 0, 1)) * (.7 + .4 * np.sin(x * PI))[..., None], n1 * .4
    # old leaf bases below a palmyra crown, a criss-cross of black stubs
    _, _, w, h = CELL['boots']; y, x = np.mgrid[0:h, 0:w].astype(float); u = x / w * 7 + y / h * 5; v = x / w * 7 - y / h * 5; fu, fv = np.abs((u % 1) - .5) * 2, np.abs((v % 1) - .5) * 2; e = np.maximum(fu, fv); n1 = noise(h, w, .9, 71)
    c = mix(lin([128, 112, 90]), lin([84, 72, 60]), np.clip(.5 + .4 * n1, 0, 1)); out['boots'] = mix(c, lin([24, 20, 18]), smooth(e + .05 * n1, .72, .92)), -smooth(e, .55, 1) * 9 + n1 * .5
    return out

def load(p):
    im = bpy.data.images.load(p); w, h = im.size; a = np.empty(w * h * 4, np.float32); im.pixels.foreach_get(a); bpy.data.images.remove(im); return a.reshape(h, w, 4)[::-1].copy()
def store(p, a):
    h, w = a.shape[:2]; im = bpy.data.images.new('x', w, h, alpha=True); im.alpha_mode = 'CHANNEL_PACKED'; im.pixels.foreach_set(np.clip(a, 0, 1)[::-1].astype(np.float32).ravel()); im.filepath_raw = p; im.file_format = 'PNG'; im.save(); bpy.data.images.remove(im)

def leaves(which=('palm', 'hill')):
    for kind in which:
        bpy.ops.wm.read_factory_settings(use_empty=True); W, H = SIZE[kind]; U = 1024.
        jobs = {'palm': [('frond0', frond, (11,), .10), ('frond1', frond, (12,), .10), ('frond2', frond, (13,), .10), ('frond3', frond, (14, True), .10), ('fan0', fan, (21,), .06), ('fan1', fan, (22,), .06), ('fan2', fan, (23,), .06), ('fan3', fan, (24, True), .06), ('flower', flower, (31,), .06)],
                'hill': [('spray0', spray, (41,), .05), ('spray1', spray, (42,), .05), ('tea_top', tea, ('top', 51), .06), ('tea_side', tea, ('side', 52), .07), ('shoot0', tea, ('shoot', 53), .06), ('shoot1', tea, ('shoot', 54), .06)]}[kind]
        for name, f, a, reach in jobs:
            x, y, w, h = CELL[name]; hi = f(*a); s = h / U; mid = 0 if name in ('tea_top', 'tea_side') else w / 2; m = leaf_mat(name, reach * s, .30 if name[:3] == 'tea' else .45)
            hi.mesh(name, ((x + mid) / U, (H - y - h) / U), s, m, (0, w / h) if name[:3] == 'tea' else (-w / h * .5, w / h * .5)); print(name, 'tris', sum(map(len, hi.T)), 'half width', round(max(np.abs(p[:, 0]).max() for p in hi.P), 3), 'of', round(w / h / 2, 3))
        draw(f'{OUT}/{kind}_raw', W, H, max(W, H) / U, (W / 2 / U, H / 2 / U, 5), 24)
        compose(kind)

def compose(kind):
    """cuts every picture to its cell, adds the solid patches, bleeds leaf colour into the empty parts"""
    from numpy import roll
    W, H = SIZE[kind]; a, n = load(f'{OUT}/{kind}_raw.png'), load(f'{OUT}/{kind}_raw_n.png'); keep = np.zeros((H, W), bool)
    for c, (x, y, w, h) in CELL.items():
        if KIND(c) == kind: keep[y:y + h, x:x + w] = True
    for c, low in (('tea_top', 0), ('tea_side', .19)):   # no holes through a hedge
        if KIND(c) == kind: x, y, w, h = CELL[c]; q = a[y + int(h * low):y + int(h * .97) if low else y + h, x:x + w]; k = q[..., 3:]; q[..., :3] = q[..., :3] * k + np.array([.10, .15, .07]) * (1 - k); q[..., 3] = 1
    a[~keep] = 0; al = a[..., 3]; n[..., :3] = np.where(al[..., None] > .02, n[..., :3], [.5, .5, 1])
    v = n[..., :3] * 2 - 1; v[..., 2] = np.abs(v[..., 2]); back = (n[..., 2] < .5); v[back, :2] *= -1; v[..., :2] *= .8; v /= np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-6); n[..., :3] = v * .5 + .5; n[..., 3] = 1
    for c, (col, hgt) in patches().items():
        if KIND(c) != kind: continue
        x, y, w, h = CELL[c]; s = np.where(col <= .0031308, col * 12.92, 1.055 * np.clip(col, 0, 1) ** (1 / 2.4) - .055); dx = np.gradient(hgt, axis=1); dy = np.gradient(hgt, axis=0); q = np.stack([-dx * .5, dy * .5, np.ones_like(dx)], -1); q /= np.linalg.norm(q, axis=-1, keepdims=True)
        for g in (3,): a[max(y - g, 0):y + h + g, max(x - g, 0):x + w + g] = np.pad(np.dstack([s, np.ones((h, w))]), ((min(y, g), g), (min(x, g), g), (0, 0)), 'edge')[:min(H, y + h + g) - max(y - g, 0), :min(W, x + w + g) - max(x - g, 0)]
        n[y:y + h, x:x + w, :3] = q * .5 + .5
    c = a[..., :3].copy(); m = (a[..., 3] > .5).astype(np.float32); src = c * m[..., None]; wt = m.copy(); fill = c.copy(); done = m > 0
    for k in (1, 2, 4, 8, 16, 32):
        for ax in (0, 1): src = src + roll(src, k, ax) + roll(src, -k, ax); wt = wt + roll(wt, k, ax) + roll(wt, -k, ax)
        t = ~done & (wt > 0); fill[t] = src[t] / wt[t][:, None]; done |= t; mx = max(wt.max(), 1); src /= mx; wt /= mx
    a[..., :3] = fill; store(f'{OUT}/{kind}_atlas.png', a); store(f'{OUT}/{kind}_atlas_n.png', n)

# ---------------------------------------------------------------- plants (y up, metres)
class Mesh:
    def __init__(s): s.p, s.n, s.u, s.c, s.t = [], [], [], [], []
    def grid(s, P, N, U, C):
        """rows x cols x k arrays; every quad once, both sides are drawn"""
        r, c = P.shape[:2]; o = len(s.p); s.p += list(P.reshape(-1, 3)); s.n += list(N.reshape(-1, 3)); s.u += list(U.reshape(-1, 2)); s.c += list(C.reshape(-1, 3))
        for i in range(r - 1):
            for j in range(c - 1):
                a = o + i * c + j; q = [(a, a + c, a + 1), (a + 1, a + c, a + c + 1)]
                for t in q:
                    x, y, z = (s.p[k] for k in t)
                    if np.linalg.norm(np.cross(y - x, z - x)) < 1e-7: continue
                    # clockwise from outside, as the engine wants: the face the vertex normals point out of
                    s.t.append(t if np.dot(np.cross(y - x, z - x), s.n[t[0]] + s.n[t[1]] + s.n[t[2]]) < 0 else (t[0], t[2], t[1]))
    def out(s):
        n = np.array(s.n, float); n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9); return np.array(s.p, float), n, np.array(s.u, float), np.c_[np.clip(np.array(s.c, float), 0, 1), np.ones(len(s.c))], np.array(s.t)

def tube(m, path, rad, cell, sides, shade, metres=2.0, sway=None, tone=.5, turns=1, step=.5):
    """stem along a path; the bark picture runs up and down again so that its ends meet"""
    path = np.asarray(path, float); k = len(path); T = np.gradient(path, axis=0); T /= np.linalg.norm(T, axis=1, keepdims=True); ln = np.r_[0, np.cumsum(np.linalg.norm(np.diff(path, axis=0), axis=1))]
    P = np.zeros((k, sides + 1, 3)); N = P.copy(); U = np.zeros((k, sides + 1, 2)); C = P.copy(); ref = np.array([0, 0, 1.]) if abs(T[0][1]) > .5 else np.array([0, 1., 0])
    for i in range(k):
        a = unit(np.cross(ref, T[i])); b = np.cross(T[i], a); v = abs((i * step + 1) % 2 - 1)
        for j in range(sides + 1):
            q = 2 * PI * j / sides; d = a * math.cos(q) + b * math.sin(q); P[i, j] = path[i] + d * (rad[i](q) if callable(rad[i]) else rad[i]); N[i, j] = d; U[i, j] = uv(cell, .02 + .96 * abs((j / sides * turns + 1) % 2 - 1) if turns > 1 else .02 + .96 * j / sides, .01 + .98 * v); C[i, j] = shade[i], tone, (sway[i] if sway is not None else 0)
    m.grid(P, N, U, C)

def ball(m, c, r, cell, sides, rings, ao, tone, sway, squash=1.15, tilt=(0, 0)):
    P = np.zeros((rings + 1, sides + 1, 3)); N = P.copy(); U = np.zeros((rings + 1, sides + 1, 2)); C = P.copy()
    for i in range(rings + 1):
        t = PI * i / rings
        for j in range(sides + 1):
            a = 2 * PI * j / sides; d = np.array([math.sin(t) * math.cos(a), math.cos(t) * squash, math.sin(t) * math.sin(a)]); d[0] += d[1] * tilt[0]; d[2] += d[1] * tilt[1]
            P[i, j] = c + d * r; N[i, j] = d; U[i, j] = uv(cell, .05 + .9 * j / sides, .97 - .94 * i / rings); C[i, j] = ao * (.75 + .25 * math.cos(t)), tone, sway
    m.grid(P, N, U, C)

# name, height, lean (x, z), wave, fronds, frond length, seed
COCO = [('palm0', 11.6, (4.3, .3), .35, 30, 4.9, 3), ('palm1', 8.6, (2.2, -.7), -.45, 28, 4.6, 8), ('palm2', 14.4, (2.9, .9), .55, 31, 5.0, 15)]
def trunk_path(H, lean, wave, n):
    t = np.linspace(0, 1, n); e = 1 - (1 - t) ** 1.9; x = lean[0] * e + wave * np.sin(t * PI * 1.6) * .5; z = lean[1] * e + wave * np.sin(t * PI * 1.1) * .6; return np.stack([x, H * t, z], 1), t

def coconut(spec, lod):
    _, H, lean, wave, count, FL, seed = spec; r = np.random.default_rng(seed); m = Mesh(); path, t = trunk_path(H, lean, wave, (17, 8)[lod]); path[0, 1] = -.45
    ph = r.uniform(0, 6); rad = [.125 + .035 * (1 - q) + .20 * math.exp(-q * H / .55) + .012 * math.sin(q * 31 + ph) for q in t]
    tube(m, path, rad, 'bark_c', (10, 5)[lod], [.62 + .38 * min(1, q * H / 1.2) - .35 * smooth(q, .93, 1.0) for q in t], 2.0, sway=t ** 2 * .35, step=(.5, 1)[lod]); top = path[-1]; ax = unit(path[-1] - path[-2]); ax = unit(ax + [0, 1.2, 0])
    s1 = np.cross(ax, [0, 0, 1.]); s1 = unit(s1); s2 = np.cross(ax, s1)
    # brown sheaths between the leaf bases
    tube(m, [top - ax * .35, top + ax * .05, top + ax * .45, top + ax * .95], [.135, .25, .22, .06], 'fibre', (8, 5)[lod], [.55, .6, .6, .7], .6, sway=[.35] * 4, turns=2)
    dead = 3
    for i in range(count + dead):
        q = i / (count - 1); old = i >= count; a = i * 2.39996 + r.uniform(-.16, .16); d = s1 * math.cos(a) + s2 * math.sin(a)
        e0 = math.radians(np.interp(q, [0, .12, .4, .75, 1], [86, 68, 42, 8, -22])) + r.uniform(-.09, .09); bend = math.radians(np.interp(q, [0, .12, .4, .75, 1], [10, 48, 82, 72, 52])) * r.uniform(.85, 1.2); L = FL * np.interp(q, [0, .06, .2, .9, 1], [.55, .78, .98, 1, .93]) * r.uniform(.93, 1.05)
        if old: e0 = -r.uniform(.85, 1.15); bend = r.uniform(.25, .5); L = FL * r.uniform(.62, .8)
        cell = 'frond3' if old or (q > .93 and r.random() < .5) else f'frond{r.integers(3)}'; rows = (9, 5)[lod]; half = (2, 1)[lod]; cols = half * 2 + 1; roll = r.uniform(-.45, .45) * min(1, q * 3); swing = r.uniform(-.22, .22) * min(1, q * 2); g = r.random(); flip = r.random() < .5
        fold = math.radians(np.interp(q, [0, .1, .5, 1], [-34, -8, 24, 40])) if not old else .9; pos = top + ax * (.62 - .72 * min(q, 1.1)) + d * .10; W = L * CELL['frond0'][2] / CELL['frond0'][3] * .5; prev = 0; P = np.zeros((rows, cols, 3)); N = P.copy(); U = np.zeros((rows, cols, 2)); C = P.copy()
        for k in range(rows):
            w = (k / (rows - 1)) ** .92; mid = (w + prev) / 2; e = e0 - bend * mid ** 1.35; dd = unit(d + np.cross(ax, d) * swing * mid * 2); pos = pos + (dd * math.cos(e) + np.array([0, 1, 0]) * math.sin(e)) * L * (w - prev) if k else pos; prev = w
            e = e0 - bend * w ** 1.35; fw = dd * math.cos(e) + np.array([0, 1, 0]) * math.sin(e); sd = unit(np.cross([0, 1., 0], dd)); up = np.cross(fw, sd); up *= 1 if (up[1] >= 0 or e > 1.2) else -1; ro = roll * w ** .8; sd, up = sd * math.cos(ro) + up * math.sin(ro), up * math.cos(ro) - sd * math.sin(ro)
            f = fold + .30 * w; f2 = f + .62                    # leaflets hang from the rib, more at their ends
            for c in range(cols):
                x = (c - half) / half; s = np.sign(x); ax_ = abs(x); y1 = min(ax_, .5) * 2 if half == 2 else 0
                if half == 2: off = sd * s * W * (min(ax_, .5) * math.cos(f) + max(ax_ - .5, 0) * math.cos(f2)) - up * W * (min(ax_, .5) * math.sin(f) + max(ax_ - .5, 0) * math.sin(f2))
                else: off = sd * s * W * ax_ * math.cos(f + .31) - up * W * ax_ * math.sin(f + .31)
                p = pos + off; P[k, c] = p; body = p - (top + ax * .3 - np.array([0, 1.6, 0])); N[k, c] = unit(body) * .55 + (up * math.cos(f * .8) + sd * s * math.sin(f * .8)) * .75
                out = np.linalg.norm((p - top)[[0, 2]]) / FL; ao = .42 + .62 * min(1, out * 1.9) - .16 * ax_ + (.10 if q < .35 else 0) - .12 * max(0, q - .6)
                U[k, c] = uv(cell, .5 + .5 * x * (-1 if flip else 1), max(.002, w)); C[k, c] = ao * (.85 if old else 1), g, .35 + .65 * w * w
        m.grid(P, N, U, C)
        if lod == 0 and q > .05:                                # the thick lower part of the rib
            pth = [P[0, half] - d * .08, P[1, half], P[2, half], P[3, half]]; tube(m, np.array(pth), [.075, .036, .026, .010], 'stem_dry' if old else 'stem', 3, [.55, .7, .9, 1], 1.4, sway=[.35, .36, .40, .45])
    for b in range(4):                                          # nuts in bunches under the leaves
        a = b * 1.75 + r.uniform(-.3, .3) + seed; d = s1 * math.cos(a) + s2 * math.sin(a); c = top + d * .42 + ax * r.uniform(-.55, -.15); g = r.random()
        if lod == 0:
            for k in range(7):
                q = c + d * r.uniform(-.12, .22) + np.cross(ax, d) * r.uniform(-.24, .24) + [0, r.uniform(-.34, .12), 0]; ball(m, q, r.uniform(.105, .135), 'nut', 6, 3, .85, np.clip(g + r.uniform(-.2, .2), 0, 1), .36, tilt=r.uniform(-.25, .25, 2))
        else: ball(m, c + d * .06 - [0, .08, 0], .27, 'nut', 5, 3, .7, g, .36, squash=.95)
        if b < 3:
            d2 = s1 * math.cos(a + .8) + s2 * math.sin(a + .8); sd = np.cross([0, 1., 0], d2); P = np.array([[top + ax * .25 + d2 * (.16 + .75 * w ** .7) + sd * x * .30 + [0, -.75 * w * w, 0] for x in (-1, 1)] for w in (0, .5, 1)]); N = np.broadcast_to(d2 + [0, .6, 0], P.shape); U = np.array([[uv('flower', .5 + .5 * x, 1 - w) for x in (-1, 1)] for w in (0, .5, 1)]); m.grid(P, N, U, np.broadcast_to([.8, .5, .4], P.shape))
    return m.out()

def palmyra(lod):
    r = np.random.default_rng(77); m = Mesh(); H = 15.6; n = (15, 6)[lod]; t = np.linspace(0, 1, n); path = np.stack([.10 * np.sin(t * 4), H * t, .08 * np.sin(t * 3 + 1)], 1); path[0, 1] = -.5
    rad = [.21 + .06 * (1 - q) + .22 * math.exp(-q * H / .7) + .035 * math.exp(-((q - .62) / .12) ** 2) for q in t]; tube(m, path, rad, 'bark_p', (12, 6)[lod], [.62 + .38 * min(1, q * H / 1.4) for q in t], 2.0, turns=2, step=(.5, 1)[lod])
    top = path[-1]; tube(m, [top - [0, 1.55, 0], top - [0, 1.2, 0], top - [0, .4, 0], top + [0, .35, 0], top + [0, .9, 0]], [.225, .33, .38, .34, .16], 'boots', (10, 6)[lod], [.55, .75, .6, .5, .5], 1.5, turns=2)
    live, dead = (46, 46)[lod], 11
    for i in range(live + dead):
        old = i >= live; q = i / (live - 1); a = i * 2.39996 + r.uniform(-.18, .18); d = np.array([math.cos(a), 0, math.sin(a)]); el = math.asin(np.clip(np.interp(q, [0, 1], [.99, -.62]), -1, 1)) + r.uniform(-.07, .07) if not old else -r.uniform(1.05, 1.35)
        pl = np.interp(q, [0, .1, 1], [.95, 1.05, 1.25]) * r.uniform(.9, 1.1) if not old else r.uniform(.8, 1.25); R = np.interp(q, [0, .1, .3, 1], [1.05, 1.15, 1.28, 1.25]) * r.uniform(.93, 1.06) * (.86 if old else 1) * (1, 1.12)[lod]
        base = top + [0, .45 - .75 * min(q, 1.2), 0] + d * .16; fw = d * math.cos(el) + np.array([0, math.sin(el), 0]); fw = unit(fw - [0, .10, 0]); hub = base + fw * pl; sd = unit(np.cross([0, 1., 0], d)); ro = r.uniform(-.7, .7); up = np.cross(fw, sd); up *= np.sign(up[1]) or 1; sd, up = sd * math.cos(ro) + up * math.sin(ro), up * math.cos(ro) - sd * math.sin(ro)
        cell = 'fan3' if old else f'fan{r.integers(3)}'; fold = r.uniform(.28, .62) if not old else r.uniform(.8, 1.15); tip = r.uniform(.10, .30) if not old else .3; g = r.random(); flip = r.random() < .5; xs = (np.linspace(-1, 1, 5), np.linspace(-1, 1, 3))[lod]; ys = (np.array([-1, -.33, .33, 1]), np.array([-1, 1.]))[lod]
        P = np.zeros((len(ys), len(xs), 3)); N = P.copy(); U = np.zeros((len(ys), len(xs), 2)); C = P.copy()
        for k, y in enumerate(ys):
            for c, x in enumerate(xs):
                ax_ = abs(x); f = fold * (.55 + .45 * ax_); p = hub + fw * R * (y - .06) + sd * np.sign(x) * R * ax_ * math.cos(f) + up * R * (ax_ * math.sin(f) * (1 if not old else -1) - tip * max(y, 0) ** 2 - .10 * (y < -.9)); P[k, c] = p
                body = p - (top - [0, .5, 0]); N[k, c] = unit(body) * .75 + (up - sd * x * math.sin(f) * .8) * .55; rho = np.linalg.norm(body) / 2.6; U[k, c] = uv(cell, .5 + .5 * x * (-1 if flip else 1), .5 + .5 * y); C[k, c] = (.30 + .72 * min(1, rho ** 1.3) + .08 * (q < .4)) * (.8 if old else 1), g, .3 + .3 * rho
        m.grid(P, N, U, C)
        if lod == 0: tube(m, [base, base + fw * pl * .5, hub + fw * R * .05], [.05, .026, .018], 'stem_dry' if old else 'stem', 3, [.35, .6, .8], 1.3, sway=[.3, .35, .4])
    for k in range((16, 5)[lod]):
        a = k * 2.4; d = np.array([math.cos(a), 0, math.sin(a)]); ball(m, top + d * r.uniform(.42, .62) + [0, r.uniform(-.75, -.15), 0], (.105, .19)[lod], 'fruit', (6, 5)[lod], (4, 3)[lod], .7, r.random(), .3, squash=.95)
    return m.out()

def oak(lod):
    r = np.random.default_rng(91); m = Mesh(); H = 16.8; n = (13, 6)[lod]; t = np.linspace(0, 1, n); axis = lambda q: np.array([.16 * math.sin(q * 5), H * q, .14 * math.sin(q * 4 + 1)]); path = np.array([axis(q) for q in t]); path[0, 1] = -.4
    tube(m, path, [.022 + .125 * (1 - q) ** .85 + .09 * math.exp(-q * H / .5) for q in t], 'bark_o', (9, 5)[lod], [.75] * n, 2.6, sway=t ** 2 * .5, step=(.5, 1)[lod]); y = .20; k = 0
    num = 60
    for i in range(num):
        q = .17 + .80 * ((i + .5) / num) ** .92; gap = math.sin(q * 17 + 1) * .16; a = i * 2.39996 + r.uniform(-.35, .35); d = np.array([math.cos(a), 0, math.sin(a)]); f = (q - .17) / .8; L = np.interp(f, [0, .12, .4, .75, 1], [1.5, 2.5, 2.75, 1.7, .75]) * r.uniform(.62, 1.22) * (1 + gap * 1.4); el = math.radians(np.interp(f, [0, .5, 1], [30, 46, 70])) + r.uniform(-.2, .2)
        base = axis(q); fw = d * math.cos(el) + np.array([0, math.sin(el), 0])
        if lod == 0: tube(m, [base, base + fw * L * .35, base + fw * L * .7 + [0, .05 * L, 0]], [.035 * (1 - f) + .014, .018, .008], 'bark_o', 3, [.55, .7, .8], 2., sway=[q * q * .5] * 3)
        parts = [(.52, 0, .62), (.34, .9, .52), (.48, -.85, .52), (.70, .7, .46), (.72, -.65, .44), (.18, -.5, .42), (.14, .6, .42)][:(7, 5)[lod]]
        for at, turn, size in parts:
            tr = turn + r.uniform(-.25, .25) if turn else 0; dd = unit(d * math.cos(tr) + np.cross([0, 1., 0], d) * math.sin(tr)); ee = el + r.uniform(-.40, .55); LL = max(.55, L * size * r.uniform(.9, 1.15)) * (1.0, 1.28)[lod]; p0 = base + fw * L * at; sd = unit(np.cross([0, 1., 0], dd)); ro = r.uniform(-1.35, 1.35); cell = f'spray{r.integers(2)}'; W = LL * CELL['spray0'][2] / CELL['spray0'][3] * .5 * r.uniform(1.0, 1.3); g = r.random(); flip = r.random() < .5; rows = (3, 2)[lod]; fold = r.uniform(.35, .95)
            P = np.zeros((rows, 3, 3)); N = P.copy(); U = np.zeros((rows, 3, 2)); C = P.copy(); pos = p0.copy(); pv = 0
            for kk in range(rows):
                w = kk / (rows - 1); e = ee + .30 - .85 * w; pos = pos + (dd * math.cos(e) + np.array([0, math.sin(e), 0])) * LL * (w - pv); pv = w; fv = dd * math.cos(e) + np.array([0, math.sin(e), 0]); up = np.cross(fv, sd); up *= np.sign(up[1]) or 1; s2, u2 = sd * math.cos(ro) + up * math.sin(ro), up * math.cos(ro) - sd * math.sin(ro)
                for c in range(3):
                    x = c - 1; p = pos + s2 * x * W * math.cos(fold) - u2 * abs(x) * W * math.sin(fold); P[kk, c] = p; ctr = axis(q); body = p - ctr + [0, .5, 0]; N[kk, c] = unit(body) * .7 + (u2 + s2 * x * .6) * .45; rho = np.linalg.norm((p - ctr)[[0, 2]]) / (3.0 * (1 - f) ** .6 + .6); C[kk, c] = .36 + .66 * min(1, rho), g, .25 + .5 * q * w; U[kk, c] = uv(cell, .5 + .5 * x * (-1 if flip else 1), max(w, .002))
            m.grid(P, N, U, C)
    return m.out()

# half length, half depth, height, how square, bend of the row in metres, seed
TEA = [('tea0', 1.25, .62, .86, 3.2, 0., 5), ('tea1', .78, .66, .80, 2.4, 0., 6), ('tea2', 1.62, .60, .84, 3.6, .30, 7)]
def teabush(spec, lod):
    """lod 0 near, 1 light, 2 flat: five leafy faces"""
    _, A, B, H, sq, arc, seed = spec; r = np.random.default_rng(seed); m = Mesh(); ph = r.uniform(0, 6, 3); g = .5
    def at(a, k, y):
        c, s = math.cos(a), math.sin(a); q = (abs(c) ** sq + abs(s) ** sq) ** (-1 / sq) * k * (1 + (.045 * math.sin(a * 3 + ph[0]) + .03 * math.sin(a * 7 + ph[1])) * (lod < 2)); x, z = c * q * A, s * q * B; return np.array([x, y, z + arc * ((x / A) ** 2 - .4)])
    def lump(p): return .025 * math.sin(p[0] * 5 + ph[1]) * math.cos(p[2] * 6 + ph[2])
    if lod == 2:
        for a, b in (((-1, -1), (1, -1)), ((1, -1), (1, 1)), ((1, 1), (-1, 1)), ((-1, 1), (-1, -1))):
            P = np.zeros((2, 2, 3)); N = P.copy(); U = np.zeros((2, 2, 2)); C = P.copy()
            for i, (y, v, ao) in enumerate(((-.25, .03, .30), (H * 1.09, .96, 1.))):
                for j, e in enumerate((a, b)): k = (.93, .90)[i]; P[i, j] = [e[0] * A * k, y, e[1] * B * k + arc * .25]; N[i, j] = [e[0] * .8, .35 + i * .6, e[1] * .8]; U[i, j] = uv('tea_side', j if abs(a[0] - b[0]) else j * .5, v); C[i, j] = ao, g, 0
            m.grid(P, N, U, C)
        P = np.array([[[x * A * .93, H, z * B * .93 + arc * .25] for x in (-1, 1)] for z in (-1, 1)]); N = np.array([[[x * .25, 1, z * .3] for x in (-1, 1)] for z in (-1, 1)]); U = np.array([[uv('tea_top', .5 + .48 * x * min(1, A / 1.25), .5 + .48 * z) for x in (-1, 1)] for z in (-1, 1)]); m.grid(P, N, U, np.broadcast_to([1., g, 0], P.shape)); return m.out()
    S = (16, 8)[lod]; ring = [(.80, -.30, .02, .16), (.96, H * .40, .36, .46), (1.0, H * .70, .66, .78), (.98, H * .86, .78, .95), (.90, H * .97, .88, 1.0)] if lod == 0 else [(.80, -.30, .02, .16), (.94, H * .22, .24, .36), (1.0, H * .70, .64, .74), (.90, H * .97, .77, .88)]
    P = np.zeros((len(ring), S + 1, 3)); N = P.copy(); U = np.zeros((len(ring), S + 1, 2)); C = P.copy()
    fine = np.linspace(0, 2 * PI, 721); q = np.array([at(x, 1, 0) for x in fine]); ln = np.r_[0, np.cumsum(np.linalg.norm(np.diff(q, axis=0), axis=1))]; ang = np.interp(np.linspace(0, ln[-1], S + 1), ln, fine)   # equal steps round the edge, so leaves keep their size
    per = 4 if ln[-1] < 5.7 else 8                   # pictures round the bush; every fold lands on a corner
    for i, (k, y, v, ao) in enumerate(ring):
        for j, a in enumerate(ang):
            p = at(a, k, y); p[1] += lump(p) * (i > 1); P[i, j] = p; d = np.array([math.cos(a) / A, 0, math.sin(a) / B]); N[i, j] = unit(d) + [0, ((-.05, .2, .45, .9, 1.5) if lod == 0 else (-.05, .1, .4, 1.4))[i], 0]; w = j / S * per; U[i, j] = uv('tea_side', .01 + .98 * abs((w + 1) % 2 - 1), v); C[i, j] = ao, g, 0
    m.grid(P, N, U, C)
    # table: an inner ring and the middle line
    rr = [(.90, .97), (.5, 1.03), (0., 1.05)] if lod == 0 else [(.90, .97), (0., 1.05)]; P = np.zeros((len(rr), S + 1, 3)); N = P.copy(); U = np.zeros((len(rr), S + 1, 2)); C = P.copy()
    for i, (k, y) in enumerate(rr):
        for j, a in enumerate(ang):
            p = at(a, k, H * y); p[1] += lump(p); P[i, j] = p; N[i, j] = [math.cos(a) * .35 * k, 1, math.sin(a) * .35 * k]; U[i, j] = uv('tea_top', .5 + .47 * p[0] / max(A, 1.2), .5 + .47 * np.clip((p[2] - arc * ((p[0] / A) ** 2 - .4)) / .76, -1, 1)); C[i, j] = 1 if lod == 0 else 1 - .10 * k, g, 0
    m.grid(P, N, U, C)
    for i in range((44, 14)[lod]):                  # shoots break the outline: a rim and a few on the table
        rim = i % 3 != 2; a = (i + r.uniform(-.3, .3)) * 2.39996; k = r.uniform(.84, .96) if rim else r.uniform(.15, .75); p = at(a, k, H * (.86 if rim else .95)); s = r.uniform(.15, .25) * (1, 1.5)[lod]; o = unit(np.array([math.cos(a) / A, 0, math.sin(a) / B])); ya = r.uniform(0, 6.3); x = np.array([math.cos(ya), 0, math.sin(ya)]) if not rim else unit(np.cross(o, [0, 1., 0]) + o * r.uniform(-.6, .6)); up = unit(np.array([0, 1., 0]) + (o * r.uniform(.2, .8) if rim else r.uniform(-.3, .3, 3))); cell = f'shoot{i % 2}'
        P = np.array([[p + x * e * s * .5 + up * s * w for e in (-1, 1)] for w in (0, 1)]); N = np.broadcast_to(o * .5 * rim + [0, 1, 0], P.shape); U = np.array([[uv(cell, .5 + .5 * e, w) for e in (-1, 1)] for w in (0, 1)]); m.grid(P, N, U, np.array([[[.62, g, 0]] * 2, [[1, g, .25]] * 2]))
    return m.out()

# ---------------------------------------------------------------- engine data
def tangents(p, n, u, t):
    tan = np.zeros_like(p); bit = np.zeros_like(p); a, b, c = t.T; e1, e2 = p[b] - p[a], p[c] - p[a]; d1, d2 = u[b] - u[a], u[c] - u[a]; det = d1[:, 0] * d2[:, 1] - d2[:, 0] * d1[:, 1]; k = 1 / np.where(np.abs(det) < 1e-12, 1e-12, det)
    T = (e1 * d2[:, 1:] - e2 * d1[:, 1:]) * k[:, None]; B = (e2 * d1[:, :1] - e1 * d2[:, :1]) * k[:, None]
    for i in (a, b, c): np.add.at(tan, i, T); np.add.at(bit, i, B)
    tan -= n * (tan * n).sum(1, keepdims=True); tan /= np.maximum(np.linalg.norm(tan, axis=1, keepdims=True), 1e-9); return np.concatenate([tan, np.where((np.cross(n, tan) * bit).sum(1, keepdims=True) > 0, -1., 1.)], 1)

def zup(p): return np.stack([p[:, 0], -p[:, 2], p[:, 1]], 1)
def models():
    """id -> (atlas, light step meshes)"""
    out = {s[0]: ('palm', [coconut(s, l) for l in (0, 1)]) for s in COCO}; out['palmyra'] = ('palm', [palmyra(l) for l in (0, 1)])   # the silver oak, oak(), is left out of the game: too thin from below
    for s in TEA: out[s[0]] = ('hill', [teabush(s, l) for l in (0, 1, 2)])
    return out

FAR = {'palm_far': (['palm0', 'palm1', 'palm2', 'palmyra'], 384, 384)}
def trees():
    """writes the meshes, and every tall plant seen from 0, 45, 90 and 135 degrees; the other four views are the same mirrored"""
    M = models(); data = {'plants': {}, 'far': {}}
    for k, (atlas, lods) in M.items():
        rec = []
        for l, (p, n, u, c, t) in enumerate(lods):
            tan = tangents(p, n, u, t); rec.append({'v': p.round(4).ravel().tolist(), 'n': n.round(4).ravel().tolist(), 'u': u.round(5).ravel().tolist(), 'c': c.round(3).ravel().tolist(), 'tan': tan.round(4).ravel().tolist(), 'i': t.ravel().tolist()})
            print('PLANT', k, 'l%d' % l, 'tris', len(t), 'verts', len(p), 'low', p.min(0).round(2), 'high', p.max(0).round(2))
        data['plants'][k] = {'atlas': atlas, 'lods': rec}
    for name, (ids, cw, ch) in FAR.items():
        bpy.ops.wm.read_factory_settings(use_empty=True); mat = tree_flat(M[ids[0]][0]); rows = []
        for i, k in enumerate(ids):
            p, n, u, c, t = M[k][1][0]; up = p[:, 1].max() + .15; flat = np.hypot(p[:, 0], p[:, 2]).max() + .1; half = 0; span = []
            for v in range(4): a = v * PI / 4; x = p[:, 0] * math.cos(a) - p[:, 2] * math.sin(a); span.append((x.min() - .1, x.max() + .1))
            wide = max(b - a for a, b in span); s = max(up, wide * ch / cw); rows.append({'id': k, 'size': s, 'mid': [(a + b) / 2 for a, b in span]})
            for v in range(4):
                a = v * PI / 4; ca, sa = math.cos(a), math.sin(a); R = lambda q: np.stack([q[:, 0] * ca - q[:, 2] * sa, q[:, 1], q[:, 0] * sa + q[:, 2] * ca], 1)
                q = R(p); q[:, 0] -= rows[-1]['mid'][v]; q = zup(q) / s * ch / 1024; q += [(v + .5) * cw / 1024, 0, (len(ids) - 1 - i) * ch / 1024]; ok = (p[t][:, :, 1].min(1) > -.02) | (p[t][:, :, 1].max(1) > .3); keep = t[ok]
                q[:, 2] = np.maximum(q[:, 2], (len(ids) - 1 - i) * ch / 1024 + .001); add_mesh(f'{k}{v}', q, np.stack([u[:, 0], 1 - u[:, 1]], 1), keep, [mat], col=c, nrm=zup(R(n)))
        W, H = cw * 4, ch * len(ids); draw(f'{OUT}/{name}', W, H, max(W, H) / 1024, (W / 2048, -20, H / 2048), 32, '-Y'); data['far'][name] = rows
        a = load(f'{OUT}/{name}.png'); g = (a[..., 1] > a[..., 0] * 1.05)[..., None]; a[..., :3] *= np.where(g, [.87, .88, .74], .93); store(f'{OUT}/{name}.png', a)    # sun shining through the leaves, which one flat picture cannot show
    json.dump(data, open(f'{OUT}/palms.json', 'w')); print('FAR', data['far'])

def tree_flat(atlas):
    def build(n, l):
        t = n.new('ShaderNodeTexImage'); t.image = bpy.data.images.load(f'{OUT}/{atlas}_atlas.png'); c = n.new('ShaderNodeVertexColor'); c.layer_name = 'Col'; s = n.new('ShaderNodeSeparateColor'); l.new(c.outputs[0], s.inputs[0])
        g = node(n, 'Math', 'MULTIPLY_ADD', _1=.44, _2=.78); l.new(s.outputs[1], g.inputs[0]); k = node(n, 'Math', 'MULTIPLY'); l.new(g.outputs[0], k.inputs[0]); l.new(s.outputs[0], k.inputs[1]) # the same sum as in plant_card.gdshader
        v = node(n, 'VectorMath', 'SCALE'); l.new(t.outputs[0], v.inputs[0]); l.new(k.outputs[0], v.inputs['Scale']); gt = node(n, 'Math', 'GREATER_THAN', _1=.4); l.new(t.outputs[1], gt.inputs[0]); a = n.new('ShaderNodeAttribute'); a.attribute_name = 'Nrm'; return v.outputs[0], gt.outputs[0], a.outputs['Vector']
    return flat_mat('tree', build)

if __name__ == '__main__':
    for step in ARG[1:] or ['leaves', 'trees']:
        if ':' in step: globals()[step.split(':')[0]](step.split(':')[1:])
        else: globals()[step]()
