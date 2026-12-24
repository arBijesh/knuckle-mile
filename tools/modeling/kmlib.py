"""Knuckle Mile modelling kit (Blender 5 Python). Blender +Y = bike forward = Godot -Z, +X = rider's right."""
import bpy, bmesh, math, os
import numpy as np
from mathutils import Vector as V, Matrix, geometry

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..'))
PI = math.pi
parts = []            # every created object, with custom props group / lod

def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    parts.clear()

# ---------------------------------------------------------------- textures
def _img(name, arr, noncolor):
    h, w = arr.shape[:2]
    im = bpy.data.images.new(name, w, h, alpha=False)
    if noncolor: im.colorspace_settings.name = 'Non-Color'
    a = np.ones((h, w, 4), np.float32); a[..., :3] = arr if arr.ndim == 3 else arr[..., None]
    im.pixels.foreach_set(a.ravel()); im.update(); im.pack()
    return im

def noise(n, beta, seed, lo=1, hi=1e9, aniso=(1, 1)):
    """periodic filtered noise, std 1"""
    r = np.random.default_rng(seed)
    f = np.fft.fft2(r.standard_normal((n, n)))
    fy = np.fft.fftfreq(n) * n * aniso[1]; fx = np.fft.fftfreq(n) * n * aniso[0]
    k = np.hypot(*np.meshgrid(fx, fy)); k[0, 0] = 1
    f *= np.where((k >= lo) & (k <= hi), k ** (-beta), 0); f[0, 0] = 0
    a = np.real(np.fft.ifft2(f)); return a / a.std()

def voronoi(n, cells, seed):
    """periodic F1,F2 distance"""
    r = np.random.default_rng(seed); g = int(cells)
    px = (np.arange(g)[None, :] + r.random((g, g))) / g; py = (np.arange(g)[:, None] + r.random((g, g))) / g
    y, x = np.mgrid[0:n, 0:n] / n; ci = (x * g).astype(int); cj = (y * g).astype(int)
    d = []
    for dj in (-1, 0, 1):
        for di in (-1, 0, 1):
            i = ci + di; j = cj + dj
            X = px[j % g, i % g] + (i // g); Y = py[j % g, i % g] + (j // g)
            d.append(np.hypot(X - x, Y - y) * g)
    d = np.sort(np.array(d), 0); return d[0], d[1]

def normal_from(h, strength):
    dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * strength; dy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * strength
    n = np.stack([-dx, -dy, np.ones_like(h)], -1); n /= np.linalg.norm(n, axis=-1, keepdims=True)
    return (n * .5 + .5).astype(np.float32)

TEX = {}
def textures(which=None):
    if TEX: return
    n = 512
    h = noise(n, .6, 1, 20, 220); TEX['cast_n'] = normal_from(h, .05); TEX['cast_r'] = .5 + .05 * noise(n, 1.4, 2, 2)
    f1, f2 = voronoi(n, 42, 3); e = np.clip((f2 - f1) * 2.2, 0, 1) ** .6; h = e + .10 * noise(n, 1, 4, 4)
    TEX['leather_n'] = normal_from(h, .55); TEX['leather_r'] = .54 - .10 * e + .05 * noise(n, 1.5, 5, 2)
    h = noise(n, .8, 6, 30, 200); TEX['rubber_n'] = normal_from(h, .14); TEX['rubber_r'] = .72 + .05 * noise(n, 1.2, 7, 2)
    TEX['seat_n'] = normal_from(np.clip((lambda a: a[1] - a[0])(voronoi(n, 64, 8)) * 2, 0, 1), .30); TEX['seat_r'] = .60 + .04 * noise(n, 1.2, 9, 2)
    h = noise(n, .3, 10, 3, 250, (1, 30)); TEX['brush_n'] = normal_from(h, .03); TEX['brush_r'] = .30 + .018 * noise(n, .4, 11, 12)
    _paint_tex()
    TEX['plas_n'] = normal_from(noise(n, .3, 12, 60, 200), .05); TEX['plas_r'] = .58 + .03 * noise(n, 1, 13, 2)

def _paint_tex(n=1024):
    dust = np.clip(noise(n, 1.1, 31, 3) * .5 + .3, 0, 1) * np.clip(noise(n, .2, 32, 60) * .5 + .45, 0, 1); r = np.random.default_rng(33); scr = np.zeros((n, n))
    for _ in range(170):
        x, y = r.integers(0, n, 2); a = r.normal(0, .5) + (PI / 2 if r.random() < .2 else 0); L = r.integers(20, 130); c = r.random() * .02
        for t in range(L): scr[int(y + math.sin(a + c * t) * t) % n, int(x + math.cos(a + c * t) * t) % n] = r.random() * .5 + .3
    TEX['paint_n'] = normal_from(noise(n, 1.0, 34, 24, 120) * .5 + scr * -.6, .010); TEX['paint_r'] = .20 + .14 * dust + .12 * scr + .03 * noise(n, 1.5, 35, 2, 20)

def tread(style, n=(1024, 512)):
    """tyre tread: u repeats around circumference, v across the tread face. returns height 0(groove)..1"""
    w, h = n; v, u = np.mgrid[0:h, 0:w].astype(float); u /= w; v = v / h * 2 - 1
    H = np.ones((h, w))
    def groove(u0, v0, u1, v1, wd, taper=.0):
        for k in (-1, 0, 1):
            ax, ay = (u - u0 - k) * 2.0, v - v0; bx, by = (u1 - u0) * 2.0, v1 - v0
            t = np.clip((ax * bx + ay * by) / (bx * bx + by * by), 0, 1)
            d = np.hypot(ax - bx * t, ay - by * t); ww = wd * (1 - taper * t)
            H[:] = np.minimum(H, np.clip((d - ww) / .018, 0, 1))
    if style == 'sport':
        for s, o in ((1, 0), (-1, .5)):
            groove(o + .02, s * .10, o + .34, s * .46, .030, .3); groove(o + .34, s * .46, o + .42, s * .80, .021, .6)
            groove(o + .46, s * .30, o + .74, s * .68, .024, .5)
    elif style == 'trail':      # chunky dual-purpose blocks
        for q in np.linspace(0, 1, 5)[:-1]:
            groove(q, -.30, q + .05, .02, .046); groove(q + .125, .30, q + .175, -.02, .046)
            for s, o in ((1, .06), (-1, .185)): groove(q + o, s * .34, q + o + .03, s * .92, .044)
        for c in (-.32, .32):
            for i in range(8): groove(i / 8, c + .03 * (-1) ** i, (i + 1) / 8, c - .03 * (-1) ** i, .034)
    else:
        for c in (-.22, .22):
            for a in np.linspace(0, 1, 17)[:-1]: groove(a, c + .035 * math.sin(a * 4 * PI), a + 1 / 16, c + .035 * math.sin((a + 1 / 16) * 4 * PI), .024)
        for s, o in ((1, 0), (-1, .25)):
            for q in (0, .5): groove(o + q, s * .33, o + q + .18, s * .86, .028, .25); groove(o + q + .26, s * .42, o + q + .36, s * .72, .018, .4)
        for q in (0, .25, .5, .75): groove(q, -.08, q + .06, .08, .014)
    return H

MATS = {}; COLORS = {}; CT = [None]
TINT0 = {'metal_dark': (.17, .17, .175), 'plastic': (.13, .13, .14), 'rubber': (.17, .17, .18)}
def tint(c=None): CT[0] = c
def mat(name):
    if name in MATS:
        try: MATS[name].name; return MATS[name]
        except ReferenceError: pass
    textures()
    #            base colour           metal rough coat normal rough-tex
    D = {'paint_primary': ((.42, .012, .014), .3, .28, 1, 'paint_n', 'paint_r'),
         'paint_secondary': ((.018, .019, .022), .3, .30, 1, 'paint_n', 'paint_r'),
         'metal': ((.56, .56, .57), 1, .34, 0, 'brush_n', 'brush_r'),
         'metal_dark': ((.34, .335, .33), .72, .46, 0, 'cast_n', 'cast_r'),
         'chrome': ((.82, .82, .84), 1, .06, 0, None, None),
         'rubber': ((.12, .113, .105), 0, .72, 0, 'rubber_n', 'rubber_r'),
         'tyre': ((.020, .020, .021), 0, .8, 0, None, None),
         'plastic': ((.17, .16, .145), 0, .58, 0, 'plas_n', 'plas_r'),
         'glass': ((.05, .055, .065), 0, .03, 0, None, None),
         'seat': ((.020, .020, .022), 0, .6, 0, 'seat_n', 'seat_r'),
         'light_head': ((.9, .93, 1), 0, .15, 0, None, None),
         'light_brake': ((.45, .008, .008), 0, .12, 0, None, None),
         'light_signal': ((.75, .22, .01), 0, .12, 0, None, None),
         'plate': ((.8, .8, .76), 0, .4, 0, None, None),
         'leather': ((.030, .030, .033), 0, .5, 0, 'leather_n', 'leather_r'),
         'leather_accent': ((.42, .012, .014), 0, .5, 0, 'leather_n', 'leather_r'),
         'leather_trim': ((.022, .022, .024), 0, .5, 0, 'leather_n', 'leather_r'),
         'visor': ((.012, .014, .02), .4, .04, 0, None, None)}[name]
    if name in COLORS: D = (COLORS[name], *D[1:])
    m = bpy.data.materials.new(name); MATS[name] = m; m.use_nodes = True
    nt = m.node_tree; b = next(x for x in nt.nodes if x.type == 'BSDF_PRINCIPLED'); L = nt.links
    b.inputs['Metallic'].default_value = D[1]; b.inputs['Roughness'].default_value = D[2]
    b.inputs['Coat Weight'].default_value = D[3]; b.inputs['Coat Roughness'].default_value = .04
    m.diffuse_color = (*D[0], 1)
    vc = nt.nodes.new('ShaderNodeVertexColor'); vc.layer_name = 'AO'
    mx = nt.nodes.new('ShaderNodeMix'); mx.data_type = 'RGBA'; mx.blend_type = 'MULTIPLY'; mx.inputs[0].default_value = 1
    mx.inputs[6].default_value = (*D[0], 1); L.new(vc.outputs[0], mx.inputs[7]); L.new(mx.outputs[2], b.inputs['Base Color'])
    if name.startswith('light'):
        b.inputs['Emission Color'].default_value = (*D[0], 1); b.inputs['Emission Strength'].default_value = {'light_head': .8, 'light_brake': .5, 'light_signal': .12}[name]
    if name == 'glass':
        b.inputs['Alpha'].default_value = .20; m.surface_render_method = 'BLENDED'
    m.use_backface_culling = name not in ('paint_primary', 'paint_secondary', 'plastic', 'glass', 'plate')
    if D[4]:
        def tx(k, nc=True):
            im = bpy.data.images.get('km_' + k) or _img('km_' + k, np.clip(TEX[k], 0, 1), nc)
            t = nt.nodes.new('ShaderNodeTexImage'); t.image = im; return t
        nm = nt.nodes.new('ShaderNodeNormalMap'); L.new(tx(D[4]).outputs[0], nm.inputs['Color']); L.new(nm.outputs[0], b.inputs['Normal'])
        # glTF needs roughness in G
        L.new(tx(D[5]).outputs[0], (sp := nt.nodes.new('ShaderNodeSeparateColor')).inputs[0]); L.new(sp.outputs[1], b.inputs['Roughness'])
    return m

def tyre_mat(style):
    m = mat('tyre'); nt = m.node_tree
    if any(x.type == 'TEX_IMAGE' for x in nt.nodes): return m
    H = tread(style); b = next(x for x in nt.nodes if x.type == 'BSDF_PRINCIPLED'); L = nt.links
    g = noise(512, .7, 21, 20, 250); g = np.tile(g, (1, 2))
    nm = nt.nodes.new('ShaderNodeNormalMap'); t = nt.nodes.new('ShaderNodeTexImage'); t.image = _img('km_tread_n', normal_from(H * 1.0 + g * .012, 2.2), True)
    L.new(t.outputs[0], nm.inputs['Color']); L.new(nm.outputs[0], b.inputs['Normal'])
    c = nt.nodes.new('ShaderNodeTexImage'); vv = np.abs(np.linspace(-1, 1, H.shape[0]))[:, None]; wear = np.clip(1 - vv / .55, 0, 1) ** .6; col = np.clip(.011 + H * (.012 + .040 * wear * (.8 + .25 * noise(512, 1.2, 22, 2)[:, :1])) + .004 * g, 0, 1)
    c.image = _img('km_tread_c', np.where(col <= .0031308, col * 12.92, 1.055 * np.maximum(col, 1e-6) ** (1 / 2.4) - .055), False)
    mx = next(x for x in nt.nodes if x.type == 'MIX'); L.new(c.outputs[0], mx.inputs[6]); return m

# ---------------------------------------------------------------- mesh creation
def obj(name, verts, faces, material, group='Body', lod=1, uvs=None, smooth=35, recalc=True, normals=None):
    """lod: highest LOD index in which the part survives (0,1,2)"""
    me = bpy.data.meshes.new(name); me.from_pydata([tuple(map(float, v)) for v in verts], [], [tuple(map(int, f)) for f in faces])
    if uvs is not None:
        ul = me.uv_layers.new(name='UVMap'); li = np.empty(len(me.loops), int); me.loops.foreach_get('vertex_index', li)
        uv = np.asarray(uvs, np.float32); uv = uv[li] if len(uv) == len(verts) else uv; ul.data.foreach_set('uv', uv.ravel())
    if recalc:
        bm = bmesh.new(); bm.from_mesh(me); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.to_mesh(me); bm.free()
    me.materials.append(mat(material)); o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o)
    me.shade_smooth()
    if smooth and smooth < 180: me.set_sharp_from_angle(angle=math.radians(smooth))
    o['group'] = group; o['lod'] = lod; o['uvd'] = uvs is not None; o['tint'] = CT[0] or (0, 0, 0); parts.append(o); return o

def apply_mods(o):
    dg = bpy.context.evaluated_depsgraph_get(); me = bpy.data.meshes.new_from_object(o.evaluated_get(dg), depsgraph=dg)
    o.modifiers.clear(); old = o.data; o.data = me; bpy.data.meshes.remove(old); return o

def bevel(o, w, seg=2, ang=30):
    m = o.modifiers.new('b', 'BEVEL'); m.width = w; m.segments = seg; m.limit_method = 'ANGLE'; m.angle_limit = math.radians(ang); m.harden_normals = True
    return apply_mods(o)

def mirror(o, group=None):
    """x-mirrored copy"""
    me = o.data.copy(); me.transform(Matrix.Scale(-1, 4, (1, 0, 0))); me.flip_normals()
    n = bpy.data.objects.new(o.name + '_m', me); bpy.context.scene.collection.objects.link(n)
    for k in ('group', 'lod', 'uvd', 'tint', 'heat'):
        if k in o: n[k] = o[k]
    if group: n['group'] = group
    parts.append(n); return n
def both(o): return o, mirror(o)

def basis(axis):
    a = V(axis).normalized(); t = V((0, 0, 1)) if abs(a.z) < .9 else V((0, 1, 0)); u = t.cross(a).normalized(); return u, a.cross(u), a

def lathe(prof, axis=(1, 0, 0), at=(0, 0, 0), seg=48, mat_='metal', group='Body', lod=1, uvrep=None, smooth=35, arc=2 * PI, name='lathe', uvv=None):
    """prof: [(radius, along-axis)]"""
    u, w, a = basis(axis); at = V(at); full = arc > 6.28; ns = seg if full else seg + 1; vs = []; uv = []
    d = [0]
    for i in range(1, len(prof)): d.append(d[-1] + math.dist(prof[i], prof[i - 1]))
    for i, (r, h) in enumerate(prof):
        for j in range(ns): t = arc * j / seg; vs.append(at + a * h + (u * math.cos(t) + w * math.sin(t)) * r)
    fs = []; fuv = []; n = len(prof)
    circ = max(p[0] for p in prof) * arc
    for i in range(n - 1):
        for j in range(seg):
            k = (j + 1) % ns; f = (i * ns + j, i * ns + k, (i + 1) * ns + k, (i + 1) * ns + j); quv = [(j, i), (j + 1, i), (j + 1, i + 1), (j, i + 1)]
            if prof[i][0] < 1e-6: f = (f[0], f[2], f[3]); quv = [quv[0], quv[2], quv[3]]
            elif prof[i + 1][0] < 1e-6: f = f[:3]; quv = quv[:3]
            fs.append(f)
            for (x, y) in quv: fuv.append((x / seg * (uvrep or circ * 4), (uvv[y] if uvv else d[y] / d[-1] if uvrep else d[y] * 4)))
    o = obj(name, vs, fs, mat_, group, lod, None if not uvrep else fuv, smooth, recalc=not uvrep)
    if uvrep:   # orientation check without reordering loops
        me = o.data; p = me.polygons[len(me.polygons) // 2]; c = V(p.center) - at; rad = c - a * c.dot(a)
        if p.normal.dot(rad) < 0: me.flip_normals()
    return o

def catmull(P, n=8, closed=False):
    P = np.asarray([tuple(p) for p in P], float); N = len(P); out = []
    if N < 3 and not closed: return [V(P[0] + (P[-1] - P[0]) * i / n) for i in range(n + 1)]
    segs = N if closed else N - 1
    for i in range(segs):
        g = (lambda k: P[k % N]) if closed else (lambda k: P[k] if 0 <= k < N else (2 * P[0] - P[1] if k < 0 else 2 * P[-1] - P[-2]))
        p0, p1, p2, p3 = g(i - 1), g(i), g(i + 1), g(i + 2)
        t0 = 0; t1 = np.linalg.norm(p1 - p0) ** .5 + 1e-9; t2 = t1 + np.linalg.norm(p2 - p1) ** .5 + 1e-9; t3 = t2 + np.linalg.norm(p3 - p2) ** .5 + 1e-9
        for t in np.linspace(t1, t2, n, endpoint=False):
            A1 = (t1 - t) / (t1 - t0) * p0 + (t - t0) / (t1 - t0) * p1; A2 = (t2 - t) / (t2 - t1) * p1 + (t - t1) / (t2 - t1) * p2; A3 = (t3 - t) / (t3 - t2) * p2 + (t - t2) / (t3 - t2) * p3
            B1 = (t2 - t) / (t2 - t0) * A1 + (t - t0) / (t2 - t0) * A2; B2 = (t3 - t) / (t3 - t1) * A2 + (t - t1) / (t3 - t1) * A3
            out.append((t2 - t) / (t2 - t1) * B1 + (t - t1) / (t2 - t1) * B2)
    if not closed: out.append(P[-1])
    return [V(p) for p in out]

def frames(pts, up=None):
    T = [(pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized() for i in range(len(pts))]
    u = V(up) if up is not None else (V((0, 0, 1)) if abs(T[0].z) < .9 else V((0, 1, 0))); u = (u - T[0] * u.dot(T[0])).normalized(); out = []
    for i, t in enumerate(T):
        if i: u = T[i - 1].rotation_difference(t) @ u
        if up is not None: u = V(up)
        u = (u - t * u.dot(t)).normalized(); out.append((t.cross(u), u, t))
    return out

def sweep(pts, sect, mat_='metal', group='Body', lod=1, up=None, caps=True, smooth=40, name='sweep', closed=False):
    """sect(i, s01) -> list of (a,b) section points"""
    fr = frames(pts, up); vs = []; fs = []; K = None
    for i, (p, (sx, sy, _)) in enumerate(zip(pts, fr)):
        S = sect(i, i / (len(pts) - 1)); K = len(S); vs += [p + sx * a + sy * b for a, b in S]
    n = len(pts)
    for i in range(n if closed else n - 1):
        for k in range(K): q = (k + 1) % K; j = (i + 1) % n; fs.append((i * K + k, i * K + q, j * K + q, j * K + k))
    if caps and not closed: fs += [tuple(range(K)), tuple(range((n - 1) * K, n * K))]
    return obj(name, vs, fs, mat_, group, lod, None, smooth)

def circ(r, n=12): return [(r * math.cos(2 * PI * k / n), r * math.sin(2 * PI * k / n)) for k in range(n)]
def tube(pts, r, mat_='metal', group='Body', lod=1, n=5, seg=10, smooth_path=True, caps=True, closed=False, name='tube', up=None):
    p = catmull(pts, n, closed) if smooth_path and len(pts) > 2 else [V(q) for q in pts]
    rr = r if callable(r) else (lambda s: r); return sweep(p, lambda i, s: circ(rr(s), seg), mat_, group, lod, up, caps, 50, name, closed)

def hose(pts, r, mat_='tyre_', group='Body', wall=.0, **k): return tube(pts, r, 'rubber', group, **k)

def rrect(w, h, r, n=3):
    r = min(r, w / 2 - 1e-5, h / 2 - 1e-5); out = []
    for cx, cy, a in ((w / 2 - r, h / 2 - r, 0), (-w / 2 + r, h / 2 - r, 90), (-w / 2 + r, -h / 2 + r, 180), (w / 2 - r, -h / 2 + r, 270)):
        for i in range(n + 1): t = math.radians(a + 90 * i / n); out.append((cx + r * math.cos(t), cy + r * math.sin(t)))
    return out

def loft(sections, mat_='metal', group='Body', lod=1, caps=True, smooth=40, name='loft', closed_sect=True, recalc=True):
    """sections: equal-length lists of 3D points"""
    K = len(sections[0]); vs = [p for s in sections for p in s]; fs = []
    for i in range(len(sections) - 1):
        for k in range(K if closed_sect else K - 1): q = (k + 1) % K; fs.append((i * K + k, i * K + q, (i + 1) * K + q, (i + 1) * K + k))
    if caps and closed_sect: fs += [tuple(range(K)), tuple(range(len(vs) - K, len(vs)))]
    return obj(name, vs, fs, mat_, group, lod, None, smooth, recalc)

def box(size, at, rot=None, mat_='metal', group='Body', lod=1, bev=.002, seg=2, name='box'):
    x, y, z = [s / 2 for s in size]; R = rot if isinstance(rot, Matrix) else (Matrix.Rotation(0, 3, 'X') if rot is None else (Matrix.Rotation(rot[2], 3, 'Z') @ Matrix.Rotation(rot[1], 3, 'Y') @ Matrix.Rotation(rot[0], 3, 'X')))
    vs = [V(at) + R @ V((sx * x, sy * y, sz * z)) for sx in (-1, 1) for sy in (-1, 1) for sz in (-1, 1)]
    o = obj(name, vs, [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)], mat_, group, lod)
    return bevel(o, bev, seg) if bev else o

def fillet(P, r, n=5):
    """round polygon corners. P items (x,y) or (x,y,r)"""
    out = []; N = len(P)
    for i in range(N):
        p = V(P[i][:2]); a = V(P[i - 1][:2]) - p; b = V(P[(i + 1) % N][:2]) - p; rr = P[i][2] if len(P[i]) > 2 else r
        la, lb = a.length, b.length; ang = a.angle(b)
        if rr <= 0 or ang > 3.10: out.append(p); continue
        d = min(rr / math.tan(ang / 2), la * .48, lb * .48); A = p + a / la * d; B = p + b / lb * d
        for k in range(n + 1): t = k / n; out.append(A * (1 - t) ** 2 + p * 2 * t * (1 - t) + B * t * t)
    return out
def circle2(cx, cy, r, n=16): return [V((cx + r * math.cos(2 * PI * k / n), cy + r * math.sin(2 * PI * k / n))) for k in range(n)]

def plate(outline, th, frame, holes=(), bev=.0015, bres=2, mat_='metal', group='Body', lod=1, name='plate'):
    """2D outline (a,b) -> extruded plate with rounded edges. frame=(origin, axisA, axisB); thickness centred on origin along A x B"""
    cu = bpy.data.curves.new(name, 'CURVE'); cu.dimensions = '2D'; cu.fill_mode = 'BOTH'; cu.extrude = max(th / 2 - bev, 1e-5); cu.bevel_depth = bev; cu.bevel_resolution = bres; cu.offset = -bev
    def area(l): return sum(l[i - 1][0] * l[i][1] - l[i][0] * l[i - 1][1] for i in range(len(l)))
    for q, l in enumerate([outline, *holes]):
        l = [tuple(p[:2]) for p in l]
        if (area(l) > 0) != (q == 0): l = l[::-1]
        s = cu.splines.new('POLY'); s.points.add(len(l) - 1); s.use_cyclic_u = True
        for p, c in zip(s.points, l): p.co = (c[0], c[1], 0, 1)
    t = bpy.data.objects.new(name, cu); bpy.context.scene.collection.objects.link(t)
    me = bpy.data.meshes.new_from_object(t.evaluated_get(bpy.context.evaluated_depsgraph_get())); bpy.data.objects.remove(t)
    o0, A, B = V(frame[0]), V(frame[1]).normalized(), V(frame[2]).normalized(); C = A.cross(B)
    M = Matrix((( A.x, B.x, C.x, o0.x), (A.y, B.y, C.y, o0.y), (A.z, B.z, C.z, o0.z), (0, 0, 0, 1))); me.transform(M)
    bm = bmesh.new(); bm.from_mesh(me); bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.to_mesh(me); bm.free()
    me.materials.clear(); me.materials.append(mat(mat_)); me.shade_smooth(); me.set_sharp_from_angle(angle=math.radians(38))
    o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o); o['group'] = group; o['lod'] = lod; o['uvd'] = False; o['tint'] = CT[0] or (0, 0, 0); parts.append(o); return o
YZ = lambda x, y=0, z=0: ((x, y, z), (0, 1, 0), (0, 0, 1))          # plate in side view at x

def bolt(at, axis, r=.005, group='Body', mat_='metal', lod=0, h=.004):
    """button-head hex socket bolt"""
    n = 10; u, w, a = basis(axis); at = V(at); vs = []; fs = []
    rings = [(r, 0, n), (r * .86, h, n), (r * .52, h, n), (r * .5, h * .3, n)]
    for rr, hh, m in rings: vs += [at + a * hh + (u * math.cos(2 * PI * j / m) + w * math.sin(2 * PI * j / m)) * rr for j in range(m)]
    for i in range(3):
        for j in range(n): fs.append((i * n + j, i * n + (j + 1) % n, (i + 1) * n + (j + 1) % n, (i + 1) * n + j))
    fs.append(tuple(range(3 * n, 4 * n))); return obj('bolt', vs, fs, mat_, group, lod, recalc=True)

def spring(p0, p1, R, r, turns, mat_='paint_primary', group='Body', lod=1, seg=8, per=18):
    p0, p1 = V(p0), V(p1); u, w, a = basis(p1 - p0); L = (p1 - p0).length; n = int(turns * per)
    pts = [p0 + a * (L * i / n) + (u * math.cos(2 * PI * i / per) + w * math.sin(2 * PI * i / per)) * R for i in range(n + 1)]
    return sweep(pts, lambda i, s: circ(r, seg), mat_, group, lod, name='spring')

# ---------------------------------------------------------------- body hulls: lofted surface + trimmed panels
def _interp(ys, vals, q):
    """cubic Hermite with finite-difference tangents; vals (n, ...)"""
    ys = np.asarray(ys, float); vals = np.asarray(vals, float); q = np.clip(np.asarray(q, float), ys[0], ys[-1]); n = len(ys)
    d = np.diff(vals, axis=0) / np.diff(ys).reshape(-1, *[1] * (vals.ndim - 1)); m = np.empty_like(vals); m[0] = d[0]; m[-1] = d[-1]
    if n > 2:
        h = np.diff(ys).reshape(-1, *[1] * (vals.ndim - 1)); m[1:-1] = (d[:-1] * h[1:] + d[1:] * h[:-1]) / (h[1:] + h[:-1])
    i = np.clip(np.searchsorted(ys, q, 'right') - 1, 0, n - 2); hh = ys[i + 1] - ys[i]; t = (q - ys[i]) / hh; sh = (-1, *[1] * (vals.ndim - 1)); t = t.reshape(sh); hh = hh.reshape(sh)
    return (2 * t ** 3 - 3 * t ** 2 + 1) * vals[i] + (t ** 3 - 2 * t ** 2 + t) * hh * m[i] + (-2 * t ** 3 + 3 * t ** 2) * vals[i + 1] + (t ** 3 - t ** 2) * hh * m[i + 1]

class Hull:
    """stations: [(y, [(x,z)...])] half section from top centre downwards; same count each. sharp: indices with a crease"""
    def __init__(s, stations, sharp=()):
        st = sorted(stations, key=lambda a: a[0]); s.ys = np.array([a[0] for a in st]); s.P = np.array([a[1] for a in st], float); s.K = s.P.shape[1]; s.sharp = set(sharp)
    def section(s, y, vs):
        C = _interp(s.ys, s.P, np.atleast_1d(y))               # (ny,K,2)
        out = np.empty((C.shape[0], len(vs), 2)); br = sorted({0, s.K - 1} | s.sharp)
        for a, b in zip(br[:-1], br[1:]):
            m = (vs >= a) & (vs <= b)
            if m.any(): out[:, m] = np.moveaxis(_interp(np.arange(a, b + 1), np.moveaxis(C[:, a:b + 1], 1, 0), vs[m]), 0, 1)
        return out
    def at(s, y, v): r = s.section(np.array([y]), np.array([float(v)]))[0, 0]; return V((r[0], y, r[1]))
    def side(s, y, z, v0=0, v1=None):
        """x on the hull at side-view position (y,z) (vectorised)"""
        vs = np.linspace(v0, v1 if v1 is not None else s.K - 1, 160); y = np.atleast_1d(y); z = np.atleast_1d(z); S = s.section(y, vs); x = np.empty(len(y))
        for i in range(len(y)):
            zz = S[i, :, 1]; o = np.argsort(zz); x[i] = np.interp(z[i], zz[o], S[i, o, 0])
        return x

def panel(hull, outline, holes=(), h=.014, th=.008, off=0., mat_='paint_primary', group='Body', lod=2, v=(0, None), bump=None, bev=.0014, name='panel', mir=True, dense=.010):
    """Trimmed bodywork panel. outline/holes: side-view (y,z) loops. Returned on +x and mirrored."""
    def resample(l):
        out = []
        for i in range(len(l)):
            a, b = V(l[i][:2]), V(l[(i + 1) % len(l)][:2]); n = max(1, int((b - a).length / dense))
            out += [a.lerp(b, k / n) for k in range(n)]
        return out
    loops = [resample(outline)] + [resample(l) for l in holes]; pts = []; edges = []
    for l in loops:
        b = len(pts); pts += l; edges += [(b + i, b + (i + 1) % len(l)) for i in range(len(l))]
    A = np.array([tuple(p) for p in pts]); lo, hi = A.min(0), A.max(0)
    def inside(P, loop):
        L = np.array([tuple(p) for p in loop]); r = np.zeros(len(P), bool); x1, y1 = L[:, 0], L[:, 1]; x2, y2 = np.roll(x1, -1), np.roll(y1, -1)
        for a, b, c, d in zip(x1, y1, x2, y2):
            if b != d: r ^= ((b > P[:, 1]) != (d > P[:, 1])) & (P[:, 0] < (c - a) * (P[:, 1] - b) / (d - b) + a)
        return r
    g = np.array([(x + (.5 * h if j % 2 else 0), y) for j, y in enumerate(np.arange(lo[1], hi[1], h * .866)) for x in np.arange(lo[0], hi[0] + h, h)])
    k = inside(g, loops[0])
    for l in loops[1:]: k &= ~inside(g, l)
    g = g[k]; dmin = np.min(np.hypot(g[:, None, 0] - A[None, :, 0], g[:, None, 1] - A[None, :, 1]), 1) if len(g) else np.array([]); g = g[dmin > .55 * h] if len(g) else g
    P2 = pts + [V(p) for p in g]
    vo, _, fo, *_ = geometry.delaunay_2d_cdt(P2, edges, [], 0, 1e-6)
    vo = np.array([tuple(p) for p in vo]); cen = np.array([vo[list(f)].mean(0) for f in fo]); ok = inside(cen, loops[0])
    for l in loops[1:]: ok &= ~inside(cen, l)
    fo = [f for f, q in zip(fo, ok) if q]
    x = hull.side(vo[:, 0], vo[:, 1], *v) + off
    if bump: x = x + np.array([bump(a, b) for a, b in vo])
    o = obj(name, np.c_[x, vo], fo, mat_, group, lod, smooth=0, recalc=False)
    me = o.data; bm = bmesh.new(); bm.from_mesh(me); bmesh.ops.delete(bm, geom=[a for a in bm.verts if not a.link_faces], context='VERTS')
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    if sum(f.normal.x * f.calc_area() for f in bm.faces) < 0: bmesh.ops.reverse_faces(bm, faces=bm.faces)
    bm.to_mesh(me); bm.free(); return finish_shell(o, th, bev, mir)

RIM_ARC = (PI / 5, PI * .36, PI / 2)
def finish_shell(o, th, bev, mir=True):
    """give an open surface a rolled edge (radius bev) and an inward return of depth th"""
    r = max(bev, .0008); me = o.data; me.update(); N = [v.normal.copy() for v in me.vertices]; bm = bmesh.new(); bm.from_mesh(me); bm.verts.ensure_lookup_table(); bm.normal_update(); bv = list(bm.verts)
    out = {}; segs = []
    for e in bm.edges:
        if len(e.link_faces) != 1: continue
        f = e.link_faces[0]; l = next(l for l in f.loops if l.edge == e); a, b = l.vert, l.link_loop_next.vert; d = (b.co - a.co).cross(f.normal)
        if d.length < 1e-12: continue
        d.normalize(); segs.append((a.index, b.index))
        for v in (a, b): out.setdefault(v.index, []).append(d)
    rows = [(math.sin(t) * r, r * (1 - math.cos(t))) for t in RIM_ARC] + [(r, max(th, r * 1.5))]; new = {}
    for i, D in out.items():
        n = N[i]; d = sum(D, V()); d = (d - n * d.dot(n)); k = min(1.6, 1 / max(.3, d.length / len(D))); d.normalize(); p = bv[i].co.copy(); new[i] = [bv[i]] + [bm.verts.new(p + d * a * k - n * h) for a, h in rows]
    for a, b in segs:
        A, B = new[a], new[b]
        for k in range(len(rows)): bm.faces.new((B[k], A[k], A[k + 1], B[k + 1])).smooth = True
    bm.to_mesh(me); bm.free(); me.shade_smooth(); me.set_sharp_from_angle(angle=math.radians(62))
    if mir: mirror(o)
    return o

def strip(hull, y0, y1, v0, v1, ny=40, nv=24, th=.006, mat_='paint_primary', group='Body', lod=2, off=0., bev=.0014, trim=None, name='strip', across=True):
    """panel in (y, v) parameter space spanning the centre line when across (v0 = 0). v0/v1 may be functions of y"""
    f0 = v0 if callable(v0) else lambda y: v0; f1 = v1 if callable(v1) else lambda y: v1
    rows = []
    for y in np.linspace(y0, y1, ny):
        q = np.linspace(f0(y), f1(y), nv); S = hull.section(np.array([y]), q)[0]; r = [V((a, y, b)) for a, b in S]
        rows.append([V((-p.x, p.y, p.z)) for p in r[:0:-1]] + r if across else r)
    o = loft(rows, mat_, group, lod, caps=False, closed_sect=False, smooth=0, name=name, recalc=True)
    me = o.data; s = 0
    cx = np.mean([[p.x, p.z] for r in rows for p in r], 0)
    for p in me.polygons: s += p.normal.dot(V((p.center.x - (0 if across else 0), 0, p.center.z - cx[1] + (.05 if across else 0)))) * p.area
    if s < 0: me.flip_normals()
    if off:
        me.update(); n = [v.normal.copy() for v in me.vertices]
        for v_, k in zip(me.vertices, n): v_.co += k * off
    return finish_shell(o, th, bev, mir=not across)

def text(s, size, frame, mat_='plastic', group='Body', lod=0, depth=.0008, align='CENTER'):
    cu = bpy.data.curves.new('t', 'FONT'); cu.body = s; cu.size = size; cu.extrude = depth; cu.align_x = align; cu.align_y = 'CENTER'; cu.resolution_u = 2
    t = bpy.data.objects.new('t', cu); bpy.context.scene.collection.objects.link(t); me = bpy.data.meshes.new_from_object(t.evaluated_get(bpy.context.evaluated_depsgraph_get())); bpy.data.objects.remove(t)
    o0, A, B = V(frame[0]), V(frame[1]).normalized(), V(frame[2]).normalized(); C = A.cross(B)
    me.transform(Matrix(((A.x, B.x, C.x, o0.x), (A.y, B.y, C.y, o0.y), (A.z, B.z, C.z, o0.z), (0, 0, 0, 1)))); me.materials.clear(); me.materials.append(mat(mat_))
    o = bpy.data.objects.new('text', me); bpy.context.scene.collection.objects.link(o); o['group'] = group; o['lod'] = lod; o['uvd'] = False; o['tint'] = CT[0] or (0, 0, 0); parts.append(o); return o

# ---------------------------------------------------------------- finishing
def box_uv(o, scale=5.0):
    me = o.data
    if o.get('uvd'): return
    while me.uv_layers: me.uv_layers.remove(me.uv_layers[0])
    ul = me.uv_layers.new(name='UVMap'); n = len(me.loops); vi = np.empty(n, int); me.loops.foreach_get('vertex_index', vi)
    co = np.empty(len(me.vertices) * 3); me.vertices.foreach_get('co', co); co = co.reshape(-1, 3)[vi]
    pn = np.empty(len(me.polygons) * 3); me.polygons.foreach_get('normal', pn); pn = np.abs(pn.reshape(-1, 3)); lt = np.empty(len(me.polygons), int); me.polygons.foreach_get('loop_total', lt)
    ax = np.repeat(np.argmax(pn, 1), lt); uv = np.where((ax == 0)[:, None], co[:, [1, 2]], np.where((ax == 1)[:, None], co[:, [0, 2]], co[:, [0, 1]])) * scale
    ul.data.foreach_set('uv', uv.astype(np.float32).ravel())

_NZ = {}
def _n3(p, f, seed):
    if seed not in _NZ: _NZ[seed] = noise(256, .9, seed, 2)
    a = _NZ[seed]; q = (p * f * 256).astype(int) % 256; return (a[q[:, 0], q[:, 1]] + a[q[:, 1], q[:, 2]] + a[q[:, 2], q[:, 0]]) / 1.7

def weather(o):
    """initial vertex colour: part tint, road dust low down and on upward faces, heat colours on headers"""
    me = o.data; m = me.materials[0].name; n = len(me.loops); vi = np.empty(n, int); me.loops.foreach_get('vertex_index', vi); co = np.empty(len(me.vertices) * 3); me.vertices.foreach_get('co', co); co = co.reshape(-1, 3); no = np.empty(len(me.vertices) * 3); me.vertices.foreach_get('normal', no); no = no.reshape(-1, 3)
    t = np.array(tuple(o.get('tint', (0, 0, 0))), float); t = np.array(TINT0.get(m, (1, 1, 1))) if t.sum() == 0 else t; c = np.tile(t, (len(co), 1)); z = co[:, 2]
    grime = np.clip(.55 + .45 * _n3(co, .9, 41) + .25 * _n3(co, 5, 42), 0, 1)
    if m in TINT0:
        d = np.clip((.62 - z) / .5, 0, 1) ** 1.2 * .42 + np.clip(no[:, 2], 0, 1) * .10; d = (d * grime)[:, None]; c = c * (1 - d) + np.array((.95, .88, .76)) * d
    elif m in ('metal', 'chrome', 'paint_primary', 'paint_secondary'):
        d = (np.clip((.55 - z) / .5, 0, 1) * (.42 if m == 'metal' else .22) * grime)[:, None]; c = c * (1 - d) + c * np.array((.42, .36, .29)) * d
    if o.get('heat'):
        h = np.clip((z - .14) / .42 + .10 * _n3(co, 1.5, 43), 0, 1); c = np.stack([np.interp(h, (0, .35, .6, .78, 1), a) for a in ((.80, .86, .78, .55, .42), (.74, .72, .56, .48, .40), (.66, .50, .36, .52, .38))], 1)
    a = np.ones((n, 4), np.float32); a[:, :3] = np.clip(c, 0, 1)[vi]; me.color_attributes['AO'].data.foreach_set('color', a.ravel())

def tris(objs): return sum(len(p.vertices) - 2 for o in objs for p in o.data.polygons)

def assemble(pivots, order):
    """join parts per group -> objects named by group with origin/orientation from pivots {group: (Matrix, parent or None)}"""
    out = {}; groups = {g: [o for o in parts if o['group'] == g] for g in order}; parts.clear()
    for g in order:
        L = groups[g]
        if not L: continue
        for o in L: box_uv(o)
        for o in L:
            if 'AO' not in o.data.color_attributes: o.data.color_attributes.new('AO', 'BYTE_COLOR', 'CORNER')
            weather(o)
        bpy.ops.object.select_all(action='DESELECT')
        for o in L: o.select_set(True)
        bpy.context.view_layer.objects.active = L[0]; bpy.ops.object.join(); o = L[0]; o.name = g; o.data.name = g
        out[g] = o
    for g, (M, par) in pivots.items():
        if g in out: out[g].data.transform(M.inverted())
        else:
            e = bpy.data.objects.new(g, None); e.empty_display_size = .05; bpy.context.scene.collection.objects.link(e); out[g] = e
    for g, (M, par) in pivots.items():
        o = out[g]
        if par: o.parent = out[par]; o.matrix_local = pivots[par][0].inverted() @ M
        else: o.matrix_world = M
    parts.clear(); bpy.context.view_layer.update(); return out

def cycles(samples=64):
    s = bpy.context.scene; s.render.engine = 'CYCLES'; p = bpy.context.preferences.addons['cycles'].preferences; p.compute_device_type = 'METAL'; p.get_devices()
    for d in p.devices: d.use = d.type == 'METAL'
    s.cycles.device = 'GPU'; s.cycles.samples = samples; s.cycles.use_denoising = True

def bake_ao(objs, strength=.85, dist=.22):
    s = bpy.context.scene; cycles(48); s.cycles.use_denoising = False
    if not s.world: s.world = bpy.data.worlds.new('w')
    s.world.light_settings.distance = dist
    for o in objs:
        bpy.ops.object.select_all(action='DESELECT'); o.select_set(True); bpy.context.view_layer.objects.active = o
        a = o.data.color_attributes['AO']; base = np.empty(len(a.data) * 4, np.float32); a.data.foreach_get('color', base); base = base.reshape(-1, 4); o.data.color_attributes.active_color = a; o.data.color_attributes.render_color_index = o.data.color_attributes.find('AO')
        bpy.ops.object.bake(type='AO', target='VERTEX_COLORS'); n = len(a.data); c = np.empty(n * 4, np.float32); a.data.foreach_get('color', c); c = c.reshape(-1, 4)
        # average across corners of each vertex to remove noise
        vi = np.empty(n, int); o.data.loops.foreach_get('vertex_index', vi); nv = len(o.data.vertices)
        q = np.bincount(vi, c[:, 0], nv) / np.maximum(np.bincount(vi, minlength=nv), 1)
        e = np.empty(len(o.data.edges) * 2, int); o.data.edges.foreach_get('vertices', e); e = e.reshape(-1, 2)
        for _ in range(2):
            sm = np.bincount(e[:, 0], q[e[:, 1]], nv) + np.bincount(e[:, 1], q[e[:, 0]], nv); ct = np.bincount(e.ravel(), minlength=nv); q = .5 * q + .5 * sm / np.maximum(ct, 1)
        q = 1 - strength * (1 - np.clip(q * 1.05, 0, 1)); c[:, :3] = q[vi][:, None] * base[:, :3]; c[:, 3] = 1; a.data.foreach_set('color', c.ravel())

def decimate(objs, target):
    t = tris(objs)
    if t <= target: return
    for o in objs:
        m = o.modifiers.new('d', 'DECIMATE'); m.ratio = target / t; m.use_collapse_triangulate = True; apply_mods(o)

def export(path, objs):
    bpy.ops.object.select_all(action='DESELECT')
    for o in objs: o.select_set(True)
    final = path; tmp = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'cache'); os.makedirs(tmp, exist_ok=True); path = os.path.join(tmp, f'tmp_{os.getpid()}_' + os.path.basename(final))
    bpy.ops.export_scene.gltf(filepath=path, export_format='GLB', use_selection=True, export_apply=False, export_yup=True, export_vertex_color='ACTIVE', export_all_vertex_colors=False,
                              export_image_format='AUTO', export_tangents=False, export_animations=False, export_extras=False)
    os.replace(path, final)     # never leave a half-written GLB in the game folder

# ---------------------------------------------------------------- studio
def studio(res=(1280, 860), samples=64, dark=False):
    cycles(samples); s = bpy.context.scene; s.render.resolution_x, s.render.resolution_y = res; s.view_settings.view_transform = 'AgX'; s.view_settings.look = 'AgX - Medium High Contrast'
    w = bpy.data.worlds.new('studio'); s.world = w; w.use_nodes = True; bg = next(x for x in w.node_tree.nodes if x.type == 'BACKGROUND'); bg.inputs[0].default_value = (.5, .52, .55, 1); bg.inputs[1].default_value = .22
    fm = bpy.data.meshes.new('floor'); R = 8; pts = [(-R, 0)] ; prof = [(-R, 0), (2.5, 0)] + [(2.5 + 2 * math.sin(a), 2 - 2 * math.cos(a)) for a in np.linspace(.15, PI / 2, 10)] + [(4.5, 7)]
    fv = [(x, y, z) for x in (-9, 9) for y, z in prof]; n = len(prof); fm.from_pydata(fv, [], [(i, i + 1, n + i + 1, n + i) for i in range(n - 1)]); fm.shade_smooth()
    fo = bpy.data.objects.new('floor', fm); m = bpy.data.materials.new('floor'); m.use_nodes = True; b = next(x for x in m.node_tree.nodes if x.type == 'BSDF_PRINCIPLED'); b.inputs['Base Color'].default_value = (.20, .205, .21, 1); b.inputs['Roughness'].default_value = .45; fm.materials.append(m)
    piv = bpy.data.objects.new('floorpiv', None); s.collection.objects.link(piv); fo.parent = piv; s.collection.objects.link(fo)
    def area(loc, tgt, size, power, col=(1, 1, 1)):
        l = bpy.data.lights.new('a', 'AREA'); l.shape = 'RECTANGLE'; l.size, l.size_y = size; l.energy = power; l.color = col; o = bpy.data.objects.new('a', l); o.location = loc; o.rotation_euler = (V(tgt) - V(loc)).to_track_quat('-Z', 'Y').to_euler(); o.parent = piv; s.collection.objects.link(o)
    area((0, -.4, 3.2), (0, 0, 0), (3.2, 1.1), 130); area((-3.2, -2.2, 1.7), (0, 0, .6), (.7, 2.6), 70, (1, .96, .9)); area((3.4, -1.6, 1.5), (0, 0, .5), (.5, 2.4), 60, (.9, .95, 1)); area((1.5, 2.3, 1.8), (0, 0, .7), (1.6, .5), 45)
    cam = bpy.data.cameras.new('c'); co = bpy.data.objects.new('c', cam); s.collection.objects.link(co); s.camera = co; return piv

def shot(piv, path, az, el, dist, tgt=(0, 0, .56), lens=70, fstop=None):
    """az 0 = from the front (+Y), 90 = from rider's right (+X)"""
    a, e = math.radians(az), math.radians(el); d = V((math.sin(a) * math.cos(e), math.cos(a) * math.cos(e), math.sin(e))); s = bpy.context.scene; c = s.camera
    c.location = V(tgt) + d * dist; c.rotation_euler = (-d).to_track_quat('-Z', 'Y').to_euler(); c.data.lens = lens
    piv.rotation_euler = (0, 0, math.atan2(-d.y, -d.x) - PI / 2); s.render.filepath = path; bpy.ops.render.render(write_still=True)

def ring_text(txt, r, size, x, y, z, a0, group, step=None, m='rubber'):
    """raised lettering around a tyre sidewall, readable from outside"""
    sd = 1 if x > 0 else -1; step = step or size * .74 / r
    for i, ch in enumerate(txt):
        if ch == ' ': continue
        a = a0 - sd * i * step * 1; u = V((0, math.cos(a), math.sin(a))); right = V((0, math.sin(a), -math.cos(a))) * sd; text(ch, size, (V((x, y, z)) + u * r, right, u), m, group, 0, .0006)
