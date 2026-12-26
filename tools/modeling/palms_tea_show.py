"""Pictures of the plants of palms_tea.py in daylight: blender -b -P tools/modeling/palms_tea_show.py -- <work dir> <out dir> <scene> [samples]
scenes: steps_<plant>  near, light and flat side by side; crown_<plant>  from below against the sky; road, tea, teaclose, oakrow"""
import bpy, numpy as np, json, math, os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import palms_tea as K
from mathutils import Vector as V, noise as mn
W, O, SC = sys.argv[sys.argv.index('--') + 1:][:3]; SPP = int((sys.argv[sys.argv.index('--') + 4:] or [40])[0]); K.OUT = W
bpy.ops.wm.read_factory_settings(use_empty=True); D = json.load(open(f'{W}/palms.json')); sc = bpy.context.scene; col = sc.collection; r = np.random.default_rng(4)

def leaf(atlas, far=False):
    """the sum of plant_card.gdshader in Cycles"""
    m = bpy.data.materials.new(atlas); m.use_nodes = True; n = m.node_tree.nodes; n.clear(); l = m.node_tree.links; o = n.new('ShaderNodeOutputMaterial'); t = n.new('ShaderNodeTexImage'); t.image = bpy.data.images.load(f'{W}/{atlas}.png', check_existing=True)
    gt = K.node(n, 'Math', 'GREATER_THAN', _1=.4); l.new(t.outputs[1], gt.inputs[0]); v = K.node(n, 'VectorMath', 'SCALE'); l.new(t.outputs[0], v.inputs[0])
    rnd = n.new('ShaderNodeObjectInfo'); q = K.node(n, 'Math', 'MULTIPLY_ADD', _1=.26, _2=.88); l.new(rnd.outputs['Random'], q.inputs[0])
    c = n.new('ShaderNodeVertexColor'); c.layer_name = 'Col'; s = n.new('ShaderNodeSeparateColor'); l.new(c.outputs[0], s.inputs[0]); g = K.node(n, 'Math', 'MULTIPLY_ADD', _1=.44, _2=.78); l.new(s.outputs[1], g.inputs[0]); k = K.node(n, 'Math', 'MULTIPLY'); l.new(g.outputs[0], k.inputs[0]); l.new(s.outputs[0], k.inputs[1])
    k2 = K.node(n, 'Math', 'MULTIPLY'); l.new(k.outputs[0], k2.inputs[0]); l.new(q.outputs[0], k2.inputs[1]); l.new(k2.outputs[0], v.inputs['Scale'])
    a = n.new('ShaderNodeAttribute'); a.attribute_name = 'Nrm'; tr = n.new('ShaderNodeVectorTransform'); tr.vector_type = 'NORMAL'; tr.convert_from = 'OBJECT'; tr.convert_to = 'WORLD'; 
    if far:                                                  # the picture's own normal map, in the plane of the card
        ti = n.new('ShaderNodeTexImage'); ti.image = bpy.data.images.load(f'{W}/{atlas}_n.png', check_existing=True); ti.image.colorspace_settings.name = 'Non-Color'; sp = n.new('ShaderNodeSeparateXYZ'); u = K.node(n, 'VectorMath', 'MULTIPLY_ADD'); u.inputs[1].default_value = (2, 2, 2); u.inputs[2].default_value = (-1, -1, -1); l.new(ti.outputs[0], u.inputs[0]); l.new(u.outputs[0], sp.inputs[0]); sm = n.new('ShaderNodeSeparateXYZ'); l.new(a.outputs['Vector'], sm.inputs[0]); mi = K.node(n, 'Math', 'MULTIPLY'); l.new(sp.outputs[0], mi.inputs[0]); l.new(sm.outputs[0], mi.inputs[1]); ne = K.node(n, 'Math', 'MULTIPLY', _1=-1.); l.new(sp.outputs[2], ne.inputs[0]); cm = n.new('ShaderNodeCombineXYZ'); l.new(mi.outputs[0], cm.inputs[0]); l.new(ne.outputs[0], cm.inputs[1]); l.new(sp.outputs[1], cm.inputs[2]); l.new(cm.outputs[0], tr.inputs[0])
    else: l.new(a.outputs['Vector'], tr.inputs[0])
    # Cycles drops light that comes from behind the real surface, the engine does not: turn the normal to the seen side
    ge = n.new('ShaderNodeNewGeometry'); dt = K.node(n, 'VectorMath', 'DOT_PRODUCT'); l.new(tr.outputs[0], dt.inputs[0]); l.new(ge.outputs['True Normal'], dt.inputs[1]); sg = K.node(n, 'Math', 'SIGN'); l.new(dt.outputs['Value'], sg.inputs[0]); tv = K.node(n, 'VectorMath', 'SCALE'); l.new(tr.outputs[0], tv.inputs[0]); l.new(sg.outputs[0], tv.inputs['Scale'])
    if not far:                                              # small leaves from the normal picture, laid over the round body
        ti = n.new('ShaderNodeTexImage'); ti.image = bpy.data.images.load(f'{W}/{atlas}_n.png', check_existing=True); ti.image.colorspace_settings.name = 'Non-Color'; nm = n.new('ShaderNodeNormalMap'); nm.uv_map = 'UV'; l.new(ti.outputs[0], nm.inputs['Color']); d1 = K.node(n, 'VectorMath', 'SUBTRACT'); l.new(nm.outputs[0], d1.inputs[0]); l.new(ge.outputs['Normal'], d1.inputs[1]); d2 = K.node(n, 'VectorMath', 'ADD'); l.new(d1.outputs[0], d2.inputs[0]); l.new(tv.outputs[0], d2.inputs[1]); tv = K.node(n, 'VectorMath', 'NORMALIZE'); l.new(d2.outputs[0], tv.inputs[0])
    d = n.new('ShaderNodeBsdfDiffuse'); tl = n.new('ShaderNodeBsdfTranslucent'); warm = K.node(n, 'VectorMath', 'MULTIPLY'); warm.inputs[1].default_value = (.75, .8, .3); l.new(v.outputs[0], warm.inputs[0]); l.new(v.outputs[0], d.inputs[0]); l.new(warm.outputs[0], tl.inputs[0]); l.new(tv.outputs[0], d.inputs['Normal']); l.new(tv.outputs[0], tl.inputs['Normal'])
    ad = n.new('ShaderNodeAddShader'); l.new(d.outputs[0], ad.inputs[0]); l.new(tl.outputs[0], ad.inputs[1]); gl = n.new('ShaderNodeBsdfGlossy'); gl.inputs['Roughness'].default_value = .62; mg = n.new('ShaderNodeMixShader'); mg.inputs[0].default_value = .015; l.new(tv.outputs[0], gl.inputs['Normal']); l.new(ad.outputs[0], mg.inputs[1]); l.new(gl.outputs[0], mg.inputs[2])
    tp = n.new('ShaderNodeBsdfTransparent'); mx = n.new('ShaderNodeMixShader'); l.new(gt.outputs[0], mx.inputs[0]); l.new(tp.outputs[0], mx.inputs[1]); l.new(mg.outputs[0], mx.inputs[2]); l.new(mx.outputs[0], o.inputs[0]); return m
MATS = {}; MESH = {}
def mat(a): MATS[a] = MATS.get(a) or leaf(a); return MATS[a]
def mesh(k, l):
    if (k, l) not in MESH:
        rec = D['plants'][k]; e = rec['lods'][l]; p, n = (np.array(e[x]).reshape(-1, 3) for x in 'vn'); u = np.array(e['u']).reshape(-1, 2); c = np.array(e['c']).reshape(-1, 4); t = np.array(e['i']).reshape(-1, 3)
        o = K.add_mesh(f'{k}_{l}', K.zup(p), np.stack([u[:, 0], 1 - u[:, 1]], 1), t, [mat(rec['atlas'] + '_atlas')], col=c, nrm=K.zup(n)); MESH[k, l] = o.data; bpy.data.objects.remove(o)
    return MESH[k, l]
def put(k, l, x, y, z=0, yaw=0, s=1.):
    o = bpy.data.objects.new(k, mesh(k, l)); col.objects.link(o); o.location = (x, y, z); o.rotation_euler = (0, 0, yaw); o.scale = (s, s, s); return o
def card(k, x, y, z, yaw, cam, s=1.):
    """the flat picture as plant_far.gdshader turns and picks it"""
    name = next(f for f, v in D['far'].items() if any(e['id'] == k for e in v)); rows = D['far'][name]; i = next(j for j, e in enumerate(rows) if e['id'] == k); e = rows[i]; _, cw, ch = K.FAR[name]; to = V((cam[0] - x, cam[1] - y)).normalized()
    a = math.atan2(to.x, -to.y) - yaw; q = round(a / (math.pi / 4)) % 8; v = q % 4; mir = -1 if q > 3 else 1; h = e['size'] * s; w = h * cw / ch; right = V((-to.y, to.x, 0)); mid = right * e['mid'][v] * mir * s; n = len(rows)
    mx = e['mid'][v] * mir * s; P = np.array([(mx + w * (c - .5) * mir, 0, h * b) for b in (0, 1) for c in (0, 1)]); U = np.array([((v + .5 + (c - .5) * .99) / 4, 1 - (i + 1 - b * .995) / n) for b in (0, 1) for c in (0, 1)])
    MATS[name] = MATS.get(name) or leaf(name, True); o = K.add_mesh('card', P, U, np.array([[0, 1, 3], [0, 3, 2]]), [MATS[name]], col=np.array([[1, .5, 0, 1.]] * 4), nrm=np.array([(mir, 0, 0)] * 4)); o.location = (x, y, z); o.rotation_euler = (0, 0, math.atan2(to.x, -to.y))

def ground(name, h, box, step, c0, c1, c2=None):
    xs, ys = np.arange(box[0], box[1] + step, step), np.arange(box[2], box[3] + step, step); X, Y = np.meshgrid(xs, ys); Z = np.array([[h(x, y) for x in xs] for y in ys]); P = np.stack([X, Y, Z], -1).reshape(-1, 3); w = len(xs); q = (np.arange(len(ys) - 1)[:, None] * w + np.arange(w - 1)).ravel(); T = np.concatenate([np.stack([q, q + 1, q + w + 1], 1), np.stack([q, q + w + 1, q + w], 1)])
    m = bpy.data.materials.new(name); m.use_nodes = True; n = m.node_tree.nodes; l = m.node_tree.links; b = n['Principled BSDF']; b.inputs['Roughness'].default_value = .95; b.inputs['Specular IOR Level'].default_value = .15; g = n.new('ShaderNodeNewGeometry'); a = K.node(n, 'TexNoise', _2=.35); f = K.node(n, 'TexNoise', _2=9.); f.inputs['Detail'].default_value = 8
    l.new(g.outputs['Position'], a.inputs[0]); l.new(g.outputs['Position'], f.inputs[0]); rp = n.new('ShaderNodeValToRGB'); rp.color_ramp.elements[0].position = .42; rp.color_ramp.elements[1].position = .58; rp.color_ramp.elements[0].color = (*K.lin(c0), 1); rp.color_ramp.elements[1].color = (*K.lin(c1), 1); mx = K.node(n, 'Math', 'MULTIPLY_ADD', _1=.5, _2=.25); l.new(f.outputs[0], mx.inputs[0]); ad = K.node(n, 'Math', 'MULTIPLY_ADD', _1=.5); l.new(a.outputs[0], ad.inputs[0]); l.new(mx.outputs[0], ad.inputs[2]); l.new(ad.outputs[0], rp.inputs[0]); l.new(rp.outputs[0], b.inputs[0]); bp = n.new('ShaderNodeBump'); bp.inputs['Strength'].default_value = .6; bp.inputs['Distance'].default_value = .03; l.new(f.outputs[0], bp.inputs['Height']); l.new(bp.outputs[0], b.inputs['Normal'])
    o = K.add_mesh(name, P, None, T, [m]); o.data.shade_smooth(); return o

def world(el, az, strength=.32, sun=3.6, haze=0):
    w = bpy.data.worlds.new('w'); sc.world = w; w.use_nodes = True; n = w.node_tree.nodes; l = w.node_tree.links; bg = n['Background']; c = n.new('ShaderNodeTexCoord'); s = n.new('ShaderNodeSeparateXYZ'); l.new(c.outputs['Generated'], s.inputs[0]); rp = n.new('ShaderNodeValToRGB'); e = rp.color_ramp.elements; e[0].position = 0; e[0].color = (.80, .86, .92, 1) if not haze else (.78, .82, .84, 1); e[1].position = .75; e[1].color = (.10, .25, .62, 1); x = e.new(.16); x.color = (.46, .66, .90, 1); l.new(s.outputs[2], rp.inputs[0])
    nz = K.node(n, 'TexNoise', _2=3.2); nz.inputs['Detail'].default_value = 9; mp = n.new('ShaderNodeMapping'); mp.inputs['Scale'].default_value = (1, 1, 3.5); l.new(c.outputs['Generated'], mp.inputs[0]); l.new(mp.outputs[0], nz.inputs[0]); cr = K.node(n, 'MapRange', _1=.52, _2=.74, _3=0, _4=.85); l.new(nz.outputs[0], cr.inputs[0]); mx = n.new('ShaderNodeMix'); mx.data_type = 'RGBA'; l.new(cr.outputs[0], mx.inputs[0]); l.new(rp.outputs[0], mx.inputs[6]); mx.inputs[7].default_value = (.95, .96, .98, 1); l.new(mx.outputs[2], bg.inputs[0]); bg.inputs[1].default_value = 1.
    L = bpy.data.lights.new('s', 'SUN'); L.energy = sun; L.angle = .01; L.color = (1, .95, .87); o = bpy.data.objects.new('s', L); col.objects.link(o); d = V((math.cos(az) * math.cos(el), math.sin(az) * math.cos(el), math.sin(el))); o.rotation_euler = d.to_track_quat('Z', 'Y').to_euler()

def shoot(name, at, to, lens=32, res=(960, 540)):
    c = bpy.data.cameras.new('c'); c.lens = lens; c.clip_end = 3000; o = bpy.data.objects.new('c', c); col.objects.link(o); o.location = at; o.rotation_euler = (V(to) - V(at)).to_track_quat('-Z', 'Y').to_euler(); sc.camera = o; R = sc.render; R.engine = 'CYCLES'; R.threads_mode = 'FIXED'; R.threads = 4; R.resolution_x, R.resolution_y = res; y = sc.cycles; y.device = 'CPU'; y.samples = SPP; y.use_denoising = True; y.max_bounces = 4; y.transparent_max_bounces = 48; y.use_adaptive_sampling = True; y.adaptive_threshold = .04; sc.view_settings.view_transform = 'AgX'; sc.view_settings.look = 'AgX - Medium High Contrast'; sc.view_settings.exposure = .25; R.image_settings.file_format = 'JPEG'; R.image_settings.quality = 90; R.filepath = f'{O}/{name}.jpg'; bpy.ops.render.render(write_still=True)

hill = lambda x, y: mn.noise(V((x * .05, y * .05, 3))) * .5 + mn.noise(V((x * .3, y * .3, 9))) * .08
SAND = ([164, 146, 112], [122, 124, 66])
def road(x0=-3.6, x1=3.6, far=400):
    m = bpy.data.materials.new('asphalt'); m.use_nodes = True; b = m.node_tree.nodes['Principled BSDF']; b.inputs[0].default_value = (.055, .055, .057, 1); b.inputs['Roughness'].default_value = .85; w = bpy.data.materials.new('line'); w.use_nodes = True; w.node_tree.nodes['Principled BSDF'].inputs[0].default_value = (.6, .6, .57, 1)
    q = lambda a, b_, y0, y1, z, mm: K.add_mesh('q', np.array([[a, y0, z], [b_, y0, z], [b_, y1, z], [a, y1, z]], float), None, np.array([[0, 1, 2], [0, 2, 3]]), [mm]); q(x0, x1, -30, far, .10, m); q(x0 + .3, x0 + .42, -30, far, .106, w); q(x1 - .42, x1 - .3, -30, far, .106, w); [q(-.06, .06, y, y + 3, .106, w) for y in range(-30, far, 9)]

if SC.startswith('steps_'):
    k = SC[6:]; world(.75, -2.2); ground('g', lambda x, y: 0, (-60, 60, -20, 90), 10, *SAND); tall = 'tea' not in k; top = max(D['plants'][k]['lods'][0]['v'][1::3]); gap = (.72 * top if tall else 3.6); cam = (0, -top * (1.9 if tall else 6.5), 1.6 if tall else 2.4)
    put(k, 0, -gap, 0); put(k, 1, 0, 0); card(k, gap, 0, 0, 0, cam) if tall else put(k, 2, gap, 0); shoot(SC, cam, (0, 0, top * (.5 if tall else .4)), 26 if tall else 50)
elif SC.startswith('crown_'):
    k = SC[6:]; world(.8, 2.0); ground('g', lambda x, y: 0, (-60, 60, -60, 60), 10, *SAND); put(k, 0, 0, 0); v = np.array(D['plants'][k]['lods'][0]['v']).reshape(-1, 3); h = v[:, 1].max(); tip = v[v[:, 1] > h * .72].mean(0); shoot(SC, (tip[0] - 4, -h * .55, 1.7), (tip[0], -tip[2], h * .80), 32)
elif SC == 'road':
    world(.62, 2.75); ground('g', lambda x, y: hill(x, y) * min(1, max(0, abs(x) - 4) / 5), (-90, 90, -12, 260), 2, *SAND); road(); cam = (1.7, -8, 1.65)
    for side in (-1, 1):
        y = 2.
        while y < 230:
            k = ['palm0', 'palm1', 'palm2'][r.integers(3)]; x = side * (6.2 + r.uniform(0, 4.5) + (r.random() < .35) * r.uniform(4, 14)); d = math.hypot(x - cam[0], y - cam[1]); yaw = r.uniform(-1.3, 1.3) + (math.pi if side > 0 else 0) if r.random() < .75 else r.uniform(0, 6.3); s = r.uniform(.86, 1.14); z = hill(x, y) * .6 - .05
            (put(k, 0 if d < 42 else 1, x, y, z, yaw, s) if d < 110 else card(k, x, y, z, yaw, cam, s)); y += r.uniform(2.5, 9.5)
    shoot('road', cam, (-.2, 40, 6.0), 26)
elif SC in ('tea', 'teaclose', 'oakrow'):
    world(.7, 2.5, haze=1); H = lambda x, y: (0 if x > -5 else 0) + max(0, abs(x) - 5) * (.42 if x < 0 else .30) * (1 + .25 * mn.noise(V((x * .03, y * .025, 1)))) + mn.noise(V((x * .04, y * .04, 5))) * 1.6 * min(1, max(0, abs(x) - 5) / 12)
    ground('g', H, (-70, 60, -12, 170), 1.5, [116, 88, 60], [92, 84, 52]); road(-3.4, 3.4, 170); cam = (1.4, -6, 1.6) if SC != 'teaclose' else (-3.6, 2, 1.7); cnt = [0, 0, 0]
    for side in (-1, 1):
        x = 6.4
        while x < 62:
            y = -8.
            while y < 150:
                k = r.integers(3); L = [2.5, 1.56, 3.24][k]; xx = side * (x + 1.1 * math.sin(y * .05 + side) + r.uniform(-.06, .06)); yy = y + L / 2; d = math.hypot(xx - cam[0], yy - cam[1]); y += L * .97 + (r.random() < .05) * 1.2; l = 0 if d < 14 else 1 if d < 45 else 2; ang = math.atan(1.1 * .05 * math.cos(yy * .05 + side)) * side; g = (H(xx + .5, yy) - H(xx - .5, yy)); u = (H(xx, yy + .8) - H(xx, yy - .8)) / 1.6
                o = put(f'tea{k}', l, xx, yy, H(xx, yy) - .03, 0, r.uniform(.92, 1.06)); fl = r.random() < .5; o.rotation_euler = (math.atan(g) * (1 if fl else -1), math.atan(u) * (1 if fl else -1), math.pi / 2 - ang + (math.pi if fl else 0)); cnt[l] += 1
            x += 1.36
    print('TEA', cnt); shoot(SC, cam, (-6, 24, 3.6) if SC == 'tea' else (-9, 7, 2.2), 26 if SC == 'tea' else 34)
