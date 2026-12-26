"""Firs for Pine Hollow: blender -b -P tools/modeling/plants.py -- <work dir> [split] [boughs] [trees]
split   cuts Poly Haven's "Fir Sapling Medium" scan (CC0, Rob Tuytel and Rico Cilliers) into single branches
boughs  puts dense boughs together from those branches and draws them flat into fir_atlas (colour, normal)
trees   builds the trees out of folded bough cards and draws them from two sides into fir_far
Writes trees.json and PNG files; tools/modeling/plants_cache.gd packs them into assets/models/plants."""
import bpy, numpy as np, json, math, os, sys
ARG = sys.argv[sys.argv.index('--') + 1:]
OUT = ARG[0]; STEPS = ARG[1:] or ['split', 'boughs', 'trees']
SRC = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', '_incoming/models/ph_fir_sapling_medium/')
AW, AH, BARK, CELL, CW = 2048, 1024, 224, 456, 448  # atlas size, bark strip, bough cell pitch and width in pixels
FW, FH = 256, 512                                   # one far picture
HALF = 0.5 * CW / AH                                # half width of a bough one metre long


# ---------------------------------------------------------------- branches out of the scan
def split():
    from mathutils.kdtree import KDTree
    g = json.load(open(SRC + 'fir_sapling_medium_2k.gltf')); buf = open(SRC + 'fir_sapling_medium.bin', 'rb').read()
    def acc(i):
        a = g['accessors'][i]; bv = g['bufferViews'][a['bufferView']]
        t = {5126: np.float32, 5125: np.uint32, 5123: np.uint16}[a['componentType']]; k = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3}[a['type']]
        return np.frombuffer(buf, t, a['count'] * k, bv.get('byteOffset', 0) + a.get('byteOffset', 0)).reshape(-1, k)
    def comps(co, tri):
        inv = np.unique(np.round(co * 1e4).astype(np.int64), axis=0, return_inverse=True)[1].ravel(); t = inv[tri]
        e = np.concatenate([t[:, :2], t[:, 1:]]); lab = np.arange(inv.max() + 1)
        while True:
            old = lab.copy(); m = np.minimum(lab[e[:, 0]], lab[e[:, 1]]); np.minimum.at(lab, e[:, 0], m); np.minimum.at(lab, e[:, 1], m); lab = lab[lab]
            if (old == lab).all(): return np.unique(lab[inv], return_inverse=True)[1]
    for nd in g['nodes']:
        if 'mesh' not in nd: continue
        s = {}
        for p in g['meshes'][nd['mesh']]['primitives']:
            a = p['attributes']; s[g['materials'][p['material']]['name'][19:]] = [acc(a['POSITION']), acc(a['NORMAL']), acc(a['TEXCOORD_0']), acc(p['indices']).reshape(-1, 3).astype(np.int64)]
        (bp, bn, bu, bt), (tp, tn, tu, tt) = s['branches'], s['twigs']
        bl = comps(bp, bt); trunk = np.argmax([np.ptp(bp[bl == k], axis=0).max() for k in range(bl.max() + 1)])
        tl = comps(tp, tt); n = tl.max() + 1; order = np.argsort(tl, kind='stable'); start = np.concatenate([[0], np.cumsum(np.bincount(tl))])
        mn = np.full((n, 3), 1e9); mx = -mn; np.minimum.at(mn, tl, tp); np.maximum.at(mx, tl, tp); ext = (mx - mn).max(1)
        def tree(q):
            kd = KDTree(len(q)); [kd.insert(v, i) for i, v in enumerate(q)]; kd.balance(); return kd
        near = bl != trunk; pts = bp[near][::3]; own = bl[near][::3]; kd = tree(pts); who = np.zeros(n, int); q = [pts]; o = [own]
        for w in np.where(ext > 0.12)[0]:           # twigs go to the branch their inner end touches
            z = tp[order[start[w]:start[w + 1]]]; who[w] = own[kd.find(z[np.argsort(np.hypot(z[:, 0], z[:, 2]))[:3]].mean(0))[1]]
            q.append(z[::4]); o.append(np.full(len(z[::4]), who[w]))
        kd = tree(np.concatenate(q)); o = np.concatenate(o)
        for c in np.where(ext <= 0.12)[0]: who[c] = o[kd.find((mn[c] + mx[c]) / 2)[1]]  # needles to the nearest wood
        np.savez(f"{OUT}/sap_{nd['name'][19]}.npz", bp=bp, bn=bn, bu=bu, bt=bt, bl=bl, tp=tp, tn=tn, tu=tu, tt=tt, vo=who[tl])


_z = {}
def branch(name):
    """one scanned branch laid flat: base at the origin, tip along +y, sky side +z, one metre long"""
    if name in _z: return _z[name]
    f, k = name.split(':'); k = int(k)
    if f not in _z: _z[f] = dict(np.load(f'{OUT}/sap_{f}.npz').items())
    z = _z[f]; bl, vo = z['bl'] == k, z['vo'] == k
    sel = np.concatenate([bl, vo]); P, N, U = (np.concatenate([z['b' + c], z['t' + c]])[sel] for c in 'pnu')
    sb, st = bl[z['bt'][:, 0]], vo[z['tt'][:, 0]]
    tri = (np.cumsum(sel) - 1)[np.concatenate([z['bt'][sb], z['tt'][st] + len(z['bp'])])]; mi = np.repeat([0, 1], [sb.sum(), st.sum()])
    b = z['bp'][bl]; r = np.hypot(b[:, 0], b[:, 2]); base = b[r <= r.min() + 0.05].mean(0)
    y = b[r.argmax()] - base; y /= np.linalg.norm(y); x = np.cross(y, [0, 1, 0]); x /= np.linalg.norm(x); M = np.stack([x, y, np.cross(x, y)], 1)
    q = (P - base) @ M; s = (b - base) @ M; q[:, 0] -= np.polyval(np.polyfit(s[:, 1], s[:, 0], 2), np.clip(q[:, 1], 0, None))
    _z[name] = q / q[:, 1].max(), N @ M, np.stack([U[:, 0], 1 - U[:, 1]], 1), tri, mi
    return _z[name]


# ---------------------------------------------------------------- drawing
def nodes(m, build):
    m.use_nodes = True; n = m.node_tree.nodes; n.clear(); l = m.node_tree.links
    o = n.new('ShaderNodeOutputMaterial'); e = n.new('ShaderNodeEmission'); sw = n.new('ShaderNodeMix'); sw.data_type = 'RGBA'; sw.name = 'SW'; sw.inputs[0].default_value = 0
    col, alpha, normal = build(n, l); l.new(col, sw.inputs[6])
    vt = n.new('ShaderNodeVectorTransform'); vt.vector_type = 'NORMAL'; vt.convert_from = 'WORLD'; vt.convert_to = 'CAMERA'; l.new(normal, vt.inputs[0])
    ma = n.new('ShaderNodeVectorMath'); ma.operation = 'MULTIPLY_ADD'; ma.inputs[1].default_value = (.5, .5, -.5); ma.inputs[2].default_value = (.5, .5, .5)
    l.new(vt.outputs[0], ma.inputs[0]); l.new(ma.outputs[0], sw.inputs[7]); l.new(sw.outputs[2], e.inputs[0])
    if alpha is None: l.new(e.outputs[0], o.inputs[0]); return
    tr = n.new('ShaderNodeBsdfTransparent'); mx = n.new('ShaderNodeMixShader')
    l.new(alpha, mx.inputs[0]); l.new(tr.outputs[0], mx.inputs[1]); l.new(e.outputs[0], mx.inputs[2]); l.new(mx.outputs[0], o.inputs[0])

def node(n, kind, op=None, **vals):
    x = n.new('ShaderNode' + kind)
    if op: x.operation = op
    for k, v in vals.items(): x.inputs[int(k[1:])].default_value = v
    return x

def scan_mat(name, tex, keyed):
    def build(n, l):
        t = n.new('ShaderNodeTexImage'); t.image = bpy.data.images.load(SRC + 'textures/fir_sapling_medium_' + tex, check_existing=True)
        ao = n.new('ShaderNodeAmbientOcclusion'); ao.inputs['Distance'].default_value = 0.10; ao.samples = 6
        k = node(n, 'MapRange', _1=0.25, _2=0.95, _3=0.22, _4=1.15); l.new(ao.outputs['AO'], k.inputs[0]) # the gaps between needles are dark
        mul = node(n, 'VectorMath', 'SCALE'); l.new(t.outputs[0], mul.inputs[0]); l.new(k.outputs[0], mul.inputs['Scale'])
        a = None
        if keyed:
            bw = n.new('ShaderNodeRGBToBW'); gt = node(n, 'Math', 'GREATER_THAN', _1=0.012); l.new(t.outputs[0], bw.inputs[0]); l.new(bw.outputs[0], gt.inputs[0]); a = gt.outputs[0]
        return mul.outputs[0], a, n.new('ShaderNodeNewGeometry').outputs['Normal']
    m = bpy.data.materials.new(name); nodes(m, build); return m

def add_mesh(name, q, uv, tri, mats, mi=None, col=None, nrm=None):
    me = bpy.data.meshes.new(name); me.vertices.add(len(q)); me.vertices.foreach_set('co', q.astype(np.float32).ravel())
    me.loops.add(tri.size); me.loops.foreach_set('vertex_index', tri.ravel().astype(np.int32)); me.polygons.add(len(tri))
    me.polygons.foreach_set('loop_start', np.arange(0, tri.size, 3, dtype=np.int32))
    if mi is not None: me.polygons.foreach_set('material_index', mi.astype(np.int32))
    me.uv_layers.new(name='UV').data.foreach_set('uv', uv[tri.ravel()].astype(np.float32).ravel())
    if col is not None: me.color_attributes.new('Col', 'FLOAT_COLOR', 'POINT').data.foreach_set('color', col.astype(np.float32).ravel())
    if nrm is not None: me.attributes.new('Nrm', 'FLOAT_VECTOR', 'POINT').data.foreach_set('vector', nrm.astype(np.float32).ravel())
    for m in mats: me.materials.append(m)
    me.update(); o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o); return o

def draw(path, w, h, size, centre, spp, look='Z'):
    sc = bpy.context.scene; cam = bpy.data.cameras.new('c'); cam.type = 'ORTHO'; cam.ortho_scale = size; cam.clip_end = 500; co = bpy.data.objects.new('c', cam)
    sc.collection.objects.link(co); sc.camera = co; co.location = centre
    if look == '-Y': co.rotation_euler = (math.pi / 2, 0, 0)
    sc.render.resolution_x, sc.render.resolution_y = w, h; sc.render.film_transparent = True; sc.render.engine = 'CYCLES'; sc.render.threads_mode = 'FIXED'; sc.render.threads = 4
    cy = sc.cycles; cy.samples = spp; cy.use_denoising = False; cy.transparent_max_bounces = 128; cy.max_bounces = 0
    sc.render.image_settings.file_format = 'PNG'; sc.render.image_settings.color_mode = 'RGBA'
    for tag in ('', '_n'):
        sc.view_settings.view_transform = 'Raw' if tag else 'Standard'
        for m in bpy.data.materials:
            if m.use_nodes and 'SW' in m.node_tree.nodes: m.node_tree.nodes['SW'].inputs[0].default_value = 1.0 if tag else 0.0
        sc.render.filepath = path + tag + '.png'; bpy.ops.render.render(write_still=True)


# ---------------------------------------------------------------- boughs
def boughs():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    mats = [scan_mat('bark', 'branches_diff_2k.jpg', False), scan_mat('twig', 'twigs_diff_2k.jpg', True)]
    side = ['b:37', 'b:39', 'a:36', 'a:5', 'a:67', 'a:55']
    # main branch, side branches, their share of the length, spread
    kinds = [('a:5', 26, 0.44, 1.0), ('a:40', 22, 0.36, 0.85), ('a:36', 30, 0.40, 1.0), ('a:33', 18, 0.46, 1.15)]
    for c, (stem, count, reach, spread) in enumerate(kinds):
        r = np.random.default_rng(40 + c); Q, N, U, T, M, off = [], [], [], [], [], 0
        def put(name, at, ang, size, tilt, lift):
            nonlocal off
            q, n, u, t, mi = branch(name); ca, sa, ct, st = math.cos(ang), math.sin(ang), math.cos(tilt), math.sin(tilt)
            R = np.array([[ca, sa, 0], [-sa, ca, 0], [0, 0, 1.]]).T @ np.array([[ct, 0, -st], [0, 1, 0], [st, 0, ct]])
            Q.append(q * size @ R.T + [0, at, lift]); N.append(n @ R.T); U.append(u); T.append(t + off); M.append(mi); off += len(q)
        put(stem, 0, 0, 0.99, 0, 0)
        for i in range(count):
            t = 0.03 + 0.80 * (i + 0.5) / count; s = 1 if i % 2 else -1
            size = reach * (1 - t) ** 0.55 * r.uniform(0.75, 1.1) * min(1, 0.55 + t * 2.2)
            put(side[r.integers(len(side))], t, s * (1.05 - 0.45 * t) * spread * r.uniform(0.85, 1.15), size, s * r.uniform(-0.3, 0.3), r.uniform(-0.05, 0.03))
        q = np.concatenate(Q); k = np.abs(q[:, 0]).max(); q[:, 0] *= min(1, HALF * 0.985 / np.percentile(np.abs(q[:, 0]), 99.8)); q[:, 1] = np.minimum(q[:, 1], 0.997)
        q[:, 0] = np.clip(q[:, 0], -HALF, HALF) + (BARK + 4 + CELL * c + CW / 2) / AH
        print('BOUGH', c, 'width', round(k, 2), 'tris', sum(map(len, T)))
        add_mesh(f'b{c}', q, np.concatenate(U), np.concatenate(T), mats, np.concatenate(M), nrm=None)
    w = BARK / AH                                    # bark strip, two metres of trunk up
    add_mesh('strip', np.array([[0, 0, 0], [w, 0, 0], [w, 1, 0], [0, 1, 0.]]), np.array([[.1, .1], [.32, .1], [.32, 1.0], [.1, 1.0]]), np.array([[0, 1, 2], [0, 2, 3]]), [mats[0]])
    draw(f'{OUT}/fir_atlas', AW, AH, AW / AH, (AW / AH / 2, 0.5, 5), 48)


# ---------------------------------------------------------------- trees (y up, metres)
# height, crown radius, bare share of the trunk, crown taper, whorl spacing, boughs a whorl, sag, unevenness
# Hill pines with a tall bare trunk and a rounded, upswept crown; the fourth is as slim as a silver oak, the fifth a sapling.
TREES = [(18.0, 2.9, 0.46, 0.50, 0.66, 5, -0.10, 0.30), (15.6, 2.6, 0.40, 0.44, 0.64, 5, 0.02, 0.32),
         (17.0, 2.4, 0.54, 0.40, 0.60, 5, -0.16, 0.34), (16.4, 1.9, 0.26, 0.36, 0.66, 5, -0.20, 0.26),
         (4.6, 1.35, 0.02, 0.95, 0.34, 5, 0.10, 0.10)]

class Card:
    def __init__(s): s.p, s.n, s.u, s.c, s.t = [], [], [], [], []
    def grid(s, rows, cols, flip=False):
        o = len(s.p) - rows * cols
        for i in range(rows - 1):
            for j in range(cols - 1):
                a = o + i * cols + j; s.t += [(a, a + cols, a + 1), (a + 1, a + cols, a + cols + 1)] # clockwise from outside, as the engine wants

def tree(spec, lod, seed):
    H, R, bare, taper, gap, per, sag, rough = spec; r = np.random.default_rng(seed); m = Card()
    sides, segs = ((8, 6), (4, 2))[lod]; rt = 0.013 * H + 0.03; wob = r.uniform(-1, 1, 4) * 0.012 * H
    axis = lambda y: np.array([wob[0] * math.sin(y / H * 3), 0, wob[1] * math.sin(y / H * 2.4)])
    for i in range(segs + 1):
        y = H * 0.93 * i / segs; rad = max(rt * (1 - y / H) ** 0.8 * (1.35 if i == 0 else 1), 0.015)
        for j in range(sides + 1):
            a = 2 * math.pi * j / sides; d = np.array([math.cos(a), 0, math.sin(a)])
            m.p.append(axis(y) + d * rad + [0, y - (0.4 if i == 0 else 0), 0]); m.n.append(d)
            m.u.append(((6 + (BARK - 12) * j / sides) / AW, 0.02 + 0.96 * (i % 2 if lod else (i % 2)))); m.c.append((0.5 if y > H * 0.12 else 0.85, 0.5, 0, 1))
    m.grid(segs + 1, sides + 1)
    y = H * bare + 0.25; k = 0; turn = r.uniform(0, 6)
    step, count, wide = ((gap, per, 1.0), (gap * 1.75, per - 1, 1.55))[lod]
    top = H * 0.965
    while y < top:
        f = (y - H * bare) / (H * (1 - bare))         # 0 at the foot of the crown, 1 at the top
        env = R * min(1, 0.72 + f * 3.0) * (1 - f) ** taper + 0.05 * R + 0.12
        n = count if f < 0.86 else 3; hang = n if f < 0.93 else 0
        for j in range(n + hang):
            a = turn + 2 * math.pi * j / n + r.uniform(-0.28, 0.28); L = env * r.uniform(1 - rough * 2.2, 1 + rough) * 1.06
            yy = y + r.uniform(-0.45, 0.45) * step; pitch = 0.55 * f ** 1.6 * 1.7 - sag * (1 - f) ** 0.7 + r.uniform(-0.12, 0.12); bend = -0.45 * (1 - f) + 0.25
            fold = r.uniform(0.5, 0.95); roll = r.uniform(-0.45, 0.45); hw = min(L * HALF * wide * r.uniform(1.1, 1.4), L * 0.8); start = 0.0
            if j >= n:                                # inner boughs hang like shingles and hide the trunk from the side
                a += math.pi / n; start = env * r.uniform(0.10, 0.30); yy = y + step * r.uniform(0.3, 1.0); pitch = -r.uniform(0.75, 1.15) + 0.35 * f
                L = max(env * r.uniform(0.62, 0.86), 0.5); bend = 0.35; fold = r.uniform(0.15, 0.45); roll *= 0.6; hw = min(L * HALF * 1.75, L * 0.85) * (1.2 if lod else 1.0)
            cell = r.integers(4); g = r.random()
            out = np.array([math.cos(a), 0, math.sin(a)]); acr = np.array([-math.sin(a), 0, math.cos(a)]); rows = (4, 3)[lod] if L > 0.8 else 2
            pos = axis(yy) + [0, yy, 0] + out * start; prev = 0.0; u0 = BARK + 4 + CELL * cell; flip = r.random() < 0.5
            for q in range(rows):
                t = q / (rows - 1); ang = pitch + bend * (t - 0.3)
                fwd = out * math.cos(ang) + np.array([0, math.sin(ang), 0]); pos = pos + fwd * L * (t - prev); prev = t; up = np.cross(acr, fwd); up *= np.sign(up[1]) or 1
                x_ = acr * math.cos(roll) + up * math.sin(roll); up_ = up * math.cos(roll) - acr * math.sin(roll)
                for c in (-1, 0, 1):
                    p = pos + x_ * c * hw * math.cos(fold) - up_ * abs(c) * hw * math.sin(fold)
                    m.p.append(p); rho = math.hypot(p[0], p[2]) / (env + 0.01)
                    crown = np.array([p[0], 0.55 * R * (0.35 + f), p[2]]); crown /= np.linalg.norm(crown) # shaded as one round body
                    nn = crown * 0.72 + (up_ + x_ * c * 0.7) * 0.38; m.n.append(nn / np.linalg.norm(nn))
                    ao = np.clip(0.20 + 0.85 * min(rho, 1.05) ** 1.25 - 0.10 * abs(c) + 0.22 * f, 0.14, 1.0) * (0.80 + 0.20 * min(1, (y / H) * 5))
                    m.u.append(((u0 + CW * (0.5 + 0.5 * (-c if flip else c))) / AW, 1 - t)); m.c.append((ao, g, t * min(1, L / 2.5), 1))
            m.grid(rows, 3)
        y += step * (1.0 if f < 0.7 else 0.72); turn += 2.4; k += 1
    # the leader: two upright cards
    for a in (0.3, 1.87):
        d = np.array([math.cos(a), 0, math.sin(a)]); L = 0.10 * H + 0.35; hw = L * HALF * 1.0; b = axis(H) + [0, H - L * 0.97, 0]
        for t in (0, 1):
            for c in (-1, 1):
                m.p.append(b + d * c * hw + [0, L * t, 0]); m.n.append((d[0] * c * .5, .8, d[2] * c * .5)); m.u.append(((BARK + 4 + CELL * 1 + CW * (.5 + .5 * c)) / AW, 1 - t)); m.c.append((1, .6, t * .5, 1))
        m.grid(2, 2)
    return [np.array(x, float) for x in (m.p, m.n, m.u, m.c)] + [np.array(m.t)]

def tangents(p, n, u, t):
    tan = np.zeros_like(p); bit = np.zeros_like(p); a, b, c = t.T; e1, e2 = p[b] - p[a], p[c] - p[a]; d1, d2 = u[b] - u[a], u[c] - u[a]
    k = 1 / np.where(np.abs(det := d1[:, 0] * d2[:, 1] - d2[:, 0] * d1[:, 1]) < 1e-12, 1e-12, det)
    T = (e1 * d2[:, 1:] - e2 * d1[:, 1:]) * k[:, None]; B = (e2 * d1[:, :1] - e1 * d2[:, :1]) * k[:, None]
    for i in (a, b, c): np.add.at(tan, i, T); np.add.at(bit, i, B)
    tan -= n * (tan * n).sum(1, keepdims=True); tan /= np.maximum(np.linalg.norm(tan, axis=1, keepdims=True), 1e-9)
    return np.concatenate([tan, np.where((np.cross(n, tan) * bit).sum(1, keepdims=True) > 0, -1., 1.)], 1) # v runs down the picture

def trees():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    def build(n, l):
        t = n.new('ShaderNodeTexImage'); t.image = bpy.data.images.load(f'{OUT}/fir_atlas.png'); c = n.new('ShaderNodeVertexColor'); c.layer_name = 'Col'
        s = n.new('ShaderNodeSeparateColor'); l.new(c.outputs[0], s.inputs[0])
        # the same sum as in road_fir.gdshader
        g = node(n, 'Math', 'MULTIPLY_ADD', _1=0.5, _2=0.75); l.new(s.outputs[1], g.inputs[0]); k = node(n, 'Math', 'MULTIPLY'); l.new(g.outputs[0], k.inputs[0]); l.new(s.outputs[0], k.inputs[1])
        v = node(n, 'VectorMath', 'SCALE'); l.new(t.outputs[0], v.inputs[0]); l.new(k.outputs[0], v.inputs['Scale'])
        gt = node(n, 'Math', 'GREATER_THAN', _1=0.4); l.new(t.outputs[1], gt.inputs[0]); a = n.new('ShaderNodeAttribute'); a.attribute_name = 'Nrm'
        return v.outputs[0], gt.outputs[0], a.outputs['Vector']
    mat = bpy.data.materials.new('tree'); nodes(mat, build)
    data = {'trees': []}; n = len(TREES); far = max(s[0] for s in TREES)
    for i, spec in enumerate(TREES):
        lods = []
        for lod in (0, 1):
            p, nn, u, c, t = tree(spec, lod, 100 + i); tan = tangents(p, nn, u, t)
            lods.append({'v': p.round(4).ravel().tolist(), 'n': nn.round(4).ravel().tolist(), 'u': u.round(5).ravel().tolist(), 'c': c.round(3).ravel().tolist(), 'tan': tan.round(4).ravel().tolist(), 'i': t.ravel().tolist()})
            print('TREE', i, 'lod', lod, 'tris', len(t), 'radius', np.hypot(p[:, 0], p[:, 2]).max().round(2), 'low', p[:, 1].min().round(2), 'top', p[:, 1].max().round(2))
            if lod == 0:
                size = spec[0] * 1.03; data['trees'].append({'lods': lods, 'size': size})
                for view in (0, 1):
                    q = p.copy(); nv = nn.copy()
                    if view: q = np.stack([p[:, 2], p[:, 1], -p[:, 0]], 1); nv = np.stack([nn[:, 2], nn[:, 1], -nn[:, 0]], 1)
                    q = np.stack([q[:, 0], -q[:, 2], q[:, 1]], 1) / size; nv = np.stack([nv[:, 0], -nv[:, 2], nv[:, 1]], 1)  # z up; the camera looks along +y
                    q += [(i * 2 + view + 0.5) * FW / FH, 0, 0]; keep = q[:, 2] > -0.05
                    add_mesh(f't{i}{view}', q, np.stack([u[:, 0], 1 - u[:, 1]], 1), t, [mat], col=c, nrm=nv)
    w = n * 2 * FW / FH; draw(f'{OUT}/fir_far', n * 2 * FW, FH, w, (w / 2, -20, 0.5), 32, '-Y')
    json.dump(data, open(f'{OUT}/trees.json', 'w'))

for step in STEPS: globals()[step]()
