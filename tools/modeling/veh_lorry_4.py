"""Stage 4: final materials and the three GLB files; also test pictures.
  ... -- near | mid | far | shot <file> <name> <az> <el> <dist> <tx,ty,tz> <lens> [b] [samples]"""
import sys, os, time, math, json; D = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, D)
import bpy, numpy as np; from mathutils import Matrix, Vector as V
C = os.path.join(D, 'cache'); T = os.path.join(C, 'tex'); OUT = os.path.join(D, '..', '..', 'assets', 'models', 'traffic'); PICS = os.path.join(D, '..', '..', 'pics')
A = sys.argv[sys.argv.index('--') + 1:]; t0 = time.time(); os.makedirs(OUT, exist_ok=True)
def img(n, nc=False):
    p = os.path.join(T, n + '.jpg'); im = bpy.data.images.get(n) or bpy.data.images.load(p); im.name = n; im.colorspace_settings.name = 'Non-Color' if nc else 'sRGB'; return im
def lin(c): return tuple(((q + .055) / 1.055) ** 2.4 if q > .04045 else q / 12.92 for q in c)
def material(name, col=(1, 1, 1), rough=.5, metal=0, tex=None, orm=None, nrm=None, alpha=1, emit=0, ns=1.0, two=False):
    old = bpy.data.materials.get(name)
    if old: old.name = 'old'
    m = bpy.data.materials.new(name); m.use_nodes = True; nt = m.node_tree; b = next(x for x in nt.nodes if x.type == 'BSDF_PRINCIPLED'); L = nt.links; b.inputs['Base Color'].default_value = (*lin(col), 1); b.inputs['Roughness'].default_value = rough; b.inputs['Metallic'].default_value = metal
    def tx(n, nc): t = nt.nodes.new('ShaderNodeTexImage'); t.image = img(n, nc); return t.outputs[0]
    if tex: L.new(tx(tex, False), b.inputs['Base Color'])
    if orm: s = nt.nodes.new('ShaderNodeSeparateColor'); L.new(tx(orm, True), s.inputs[0]); L.new(s.outputs[1], b.inputs['Roughness']); L.new(s.outputs[2], b.inputs['Metallic'])
    if nrm: n = nt.nodes.new('ShaderNodeNormalMap'); n.inputs[0].default_value = ns; L.new(tx(nrm, True), n.inputs['Color']); L.new(n.outputs[0], b.inputs['Normal'])
    if alpha < 1: b.inputs['Alpha'].default_value = alpha; m.surface_render_method = 'BLENDED'
    if emit: b.inputs['Emission Color'].default_value = (*lin(col), 1); b.inputs['Emission Strength'].default_value = emit
    m.use_backface_culling = not two; return m
def mats(lv):
    t = '' if lv == 0 else f'_lod{lv}'; R = {'Livery': material('Livery', tex='paint_a' + t, orm='livery_orm' + ('' if lv == 0 else '_lod1'), nrm=None if lv == 2 else 'livery_n' + t), 'Lamp_Red': material('Lamp_Red', (.55, .03, .025), .14), 'Lens': material('Lens', (.88, .90, .92), .06, alpha=.34 if lv == 0 else 1, metal=0 if lv == 0 else .2)}
    if lv < 2: R.update(Frame=material('Frame', tex='frame' if lv == 0 else 'mid', orm='frame_orm' if lv == 0 else 'mid_orm', two=True), Glass=material('Glass', (.10, .125, .125), .05, alpha=.24), Sign=material('Sign', tex='sign', rough=.48))
    if lv == 0: R.update(Tarp=material('Tarp', tex='tarp', nrm='tarp_n', rough=.78, two=True), Lamp_Amber=material('Lamp_Amber', (.93, .40, .03), .16), Rubber=material('Rubber', tex='tyre', nrm='tyre_n', rough=.86), Chrome=material('Chrome', (.72, .72, .71), .20, 1))
    return R
def sel(L):
    bpy.ops.object.select_all(action='DESELECT')
    for o in L: o.select_set(True)
    bpy.context.view_layer.objects.active = L[0]
def setmat(o, m): o.data.materials.clear(); o.data.materials.append(m); o.data.polygons.foreach_set('material_index', np.zeros(len(o.data.polygons), np.int32))
def finish(path, pieces, wheelpos):
    """pieces {group: [objects]}; right-hand wheels are turned about to make the left ones, so every wheel keeps an unturned node"""
    out = []
    for g, L in pieces.items():
        for o in L:
            for a in [a.name for a in o.data.uv_layers][1:]: o.data.uv_layers.remove(o.data.uv_layers[a])
            for a in list(o.data.color_attributes): o.data.color_attributes.remove(a)
        sel(L)
        if len(L) > 1: bpy.ops.object.join()
        o = L[0]; o.name = o.data.name = g; o.matrix_world = Matrix(); out.append(o)
    final = [o for o in out if o.name == 'Body']
    for g, n in (('WF', 'Wheel_F'), ('WR', 'Wheel_R')):
        o = next(o for o in out if o.name == g); l = o.copy(); l.data = o.data.copy(); bpy.context.scene.collection.objects.link(l); l.data.transform(Matrix.Rotation(math.pi, 4, 'Z')); x, y = wheelpos[g]
        for q, s, k in ((o, 1, 'R'), (l, -1, 'L')): q.name = q.data.name = n + k; q.location = (s * x, y, .52); final.append(q)
    for o in list(bpy.context.scene.objects):
        if o not in final: bpy.data.objects.remove(o)
    tri = {o.name: sum(len(p.vertices) - 2 for p in o.data.polygons) for o in final}; print(os.path.basename(path), tri, 'total', sum(tri.values()), 'materials', len({m.name for o in final for m in o.data.materials}))
    sel(final); tmp = os.path.join(C, 'tmp.glb'); bpy.ops.export_scene.gltf(filepath=tmp, export_format='GLB', use_selection=True, export_yup=True, export_image_format='AUTO', export_tangents=False, export_animations=False, export_extras=False); os.replace(tmp, path); print(path, os.path.getsize(path) // 1024, 'KB', round(time.time() - t0, 1))
POS = {'WF': (.96, 2.45), 'WR': (.935, -2.0)}
def cleanup(o):
    """drop only the faces that are never visible (zero area)"""
if A[0] == 'near':
    bpy.ops.wm.open_mainfile(filepath=os.path.join(C, 'l1.blend')); M = mats(0); G = {}
    for o in list(bpy.context.scene.objects):
        if '-' not in o.name: continue
        g, k = o.name.split('-'); setmat(o, M['Livery' if k.startswith('Livery') else k]); G.setdefault(g, []).append(o); o.location = (0, 0, 0)
    finish(os.path.join(OUT, 'lorry.glb'), G, POS)
elif A[0] == 'mid':
    import veh_lorry_geo as Q, kmlib as K
    K.reset(); M = mats(1); P = Q.build(1); names = json.load(open(os.path.join(C, 'classes1.json'))); G = {}
    for o in P:
        m = o.data.materials[0].name; g = o['group']
        if m in ('Chrome', 'Lamp_Amber'): m = {'Chrome': 'F_chrome', 'Lamp_Amber': 'F_amber'}[m]
        if m.startswith('F_') or m in ('Tarp', 'Rubber'):
            c, _ = Q.loops(o); u = np.full(len(c), .32) if g != 'Body' else np.clip(c[:, 2] / 3.3, .01, .99); uv = np.stack([u * .5, np.full(len(c), (names.index(m) * 16 + 8) / 512 if m in names else 0)], 1)
            if m in ('Tarp', 'Rubber'):
                e = np.empty(len(c) * 2, np.float32); o.data.uv_layers[0].data.foreach_get('uv', e); e = e.reshape(-1, 2).copy()
                if m == 'Rubber':
                    for p in o.data.polygons: i = list(p.loop_indices); e[i, 0] -= np.floor(e[i, 0].min() + 1e-4)
                uv = np.stack([.5 + .5 * np.clip(e[:, 0], .004, .996), (.5 if m == 'Tarp' else 0) + .5 * np.clip(e[:, 1], .01, .99)], 1)
            Q.uvset(o, uv); setmat(o, M['Frame'])
        else: setmat(o, M['Livery' if m == 'L' else m])
        if not o.data.uv_layers: o.data.uv_layers.new(name='UVMap')
        o.data.uv_layers[0].name = 'UVMap'; G.setdefault(g, []).append(o)
    finish(os.path.join(OUT, 'lorry_lod1.glb'), G, POS)
elif A[0] == 'far':
    import veh_lorry_geo as Q, kmlib as K
    from veh_lorry_art import RECT, N
    K.reset(); Q.LV = 1; M = mats(2); fx, fy, fw, fh = RECT['far']
    def sw(o, k):       # flat swatch: 0 tyre 1 dark steel 2 glass 3 tarpaulin 4 bright metal 5 amber
        c, _ = Q.loops(o); s = c - c.min(0); s = s / (s.max(0) + 1e-6); Q.uvset(o, np.stack([(fx + 262 + 120 * k + 70 * s[:, 1]) / N, 1 - (fy + 20 + 180 * (1 - s[:, 2])) / N], 1)); return o
    B = Q.cbox; F = 3.62
    def disc(x, y, z, r, n, m):      # flat round facing ahead
        o = Q.add('disc', [(x + r * math.sin(2 * math.pi * k / n), y, z + r * math.cos(2 * math.pi * k / n)) for k in range(n)], [tuple(range(n))], m, recalc=False)
        if o.data.polygons[0].normal.y < 0: o.data.flip_normals()
        return o
    for s in (-1, 1):
        o = B((s * 1.17, Q.Y0, 1.09), (s * 1.205, Q.Y1, 2.78), 'L'); Q.art(o, 'side')
        for i in range(0, 11, 2): y = Q.Y0 + .5556 * i; o = B((s * 1.2, y - .025, 1.12), (s * 1.232, y + .025, 2.72), 'L'); Q.art(o, 'side')
        o = B((s * 1.2, Q.Y0, 2.70), (s * 1.24, Q.Y1, 2.785), 'L'); Q.art(o, 'side')
        o = Q.add('cabside', [(s * 1.145, y, z) for y, z in ((1.95, .62), (1.81, .9), (1.95, 2.56), (3.49, .62), (3.49, 2.56), (1.95, 1.17), (3.10, .62), (3.0, 1.0), (2.75, 1.17), (2.15, 1.17), (1.95, .62))], [(5, 9, 8, 7, 6, 3, 4, 2)], 'L', recalc=False); Q.art(o, 'cab')
        if o.data.polygons[0].normal.x * s < 0: o.data.flip_normals()
        for y0, y1 in ((2.03, 2.30), (2.475, 3.285)): sw(B((s * 1.13, y0, 1.80), (s * 1.148, y1, 2.37), 'L'), 2)
        for x0, x1 in ((.035, 1.02),): sw(B((s * x0, F - .05, 1.78), (s * x1, F - .008, 2.385), 'L'), 2)
        p = (s * 290 / 360, F - .02, 1.092); K.lathe([(.145, .0), (.145, .03), (.112, .034)], (0, 1, 0), p, 12, 'L'); sw(K.parts[-1], 4); disc(p[0], F + .034, p[2], .116, 12, 'Lens')
        B((s * .915, -3.735, .925), (s * 1.0, -3.70, 1.005), 'Lamp_Red'); B((s * 1.085, -3.735, .925), (s * 1.16, -3.70, 1.005), 'Lamp_Red'); B((s * 1.01, Q.Y0 - .11, 2.69), (s * 1.11, Q.Y0 - .07, 2.79), 'Lamp_Red')
        sw(B((s * 1.09, -1.30, .56), (s * 1.13, -.06, .86), 'L'), 4); sw(B((s * .66, -2.71, .24), (s * 1.20, -2.69, 1.05), 'L'), 0); sw(B((s * 1.27, 3.56, 1.90), (s * 1.45, 3.62, 2.26), 'L'), 1); sw(B((s * .85, 3.59, 1.41), (s * .76, 3.65, 1.50), 'L'), 5)
        o = B((s * .5, 0.1, .46), (s * 1.09, 1.1, .92), 'L'); (sw(o, 4) if s > 0 else Q.patch(o, 'box', 8, [1, 2]))
        sw(B((s * .35, -3.6, .62), (s * .46, 3.3, 1.02), 'L'), 1)
        # the corner posts
        for z0, z1 in ((.62, 1.72), (1.72, 2.56)):
            o = Q.add('corner', [(s * a, b, z) for z in (z0, z1) for a, b in ((1.02, F), (1.115, F - .045), (1.15, F - .13))], [(0, 1, 4, 3), (1, 2, 5, 4)], 'L', recalc=False, smooth=80); (Q.art(o, 'front', (0, 2), -1) if z0 < 1 else Q.patch(o, 'plain', 8, [0, 2]))
            if o.data.polygons[0].normal.y < 0: o.data.flip_normals()
    o = Q.add('low', [(-1.02, F, .62), (1.02, F, .62), (1.02, F, 1.72), (-1.02, F, 1.72)], [(3, 2, 1, 0)], 'L', recalc=False); Q.art(o, 'front', (0, 2), -1)
    if o.data.polygons[0].normal.y < 0: o.data.flip_normals()
    sw(B((-.50, F - .01, .80), (.50, F + .012, 1.44), 'L'), 1)
    for i in range(4): Q.trim(B((-.47, F + .01, .85 + .15 * i), (.47, F + .025, .90 + .15 * i), 'L'), 'border2')
    o = disc(0, F + .048, 1.12, .155, 12, 'L'); Q.patch(o, 'hub', 14, [0, 2])
    for z0, z1 in ((1.72, 1.78), (2.385, 2.58)): Q.patch(B((-1.02, F - .06, z0), (1.02, F - .003, z1), 'L'), 'plain')
    Q.patch(B((-.035, F - .06, 1.75), (.035, F - .003, 2.4), 'L'), 'plain'); Q.patch(B((-1.13, 1.95, 2.54), (1.13, F - .1, 2.60), 'L'), 'plain'); Q.patch(B((-1.21, 1.82, 1.1), (1.21, 1.88, 2.92), 'L'), 'plain'); Q.patch(B((-1.13, 1.94, .62), (1.13, 1.96, 2.56), 'L'), 'plain'); sw(B((-1.12, 1.97, .9), (1.12, 3.5, 1.2), 'L'), 1)
    Q.crown(); Q.bumper()
    vs = [(-1.08, F, 2.565), (1.08, F, 2.565), (1.08, F + .2, 2.41), (-1.08, F + .2, 2.41)]; o = Q.add('visor', vs + [(a, b, c - .015) for a, b, c in vs], [(0, 1, 2, 3), (7, 6, 5, 4), (3, 2, 6, 7), (0, 3, 7, 4), (2, 1, 5, 6)], 'L'); Q.trim(o, 'accent')
    o = B((-1.22, Q.Y0 - .056, 1.09), (1.22, Q.Y0, 2.78), 'L'); Q.art(o, 'tail', (0, 2)); Q.trim(B((-1.19, -3.70, .80), (1.19, -3.64, 1.085), 'L'), 'main'); o = B((-1.15, -3.735, .47), (1.15, -3.655, .60), 'L'); Q.art(o, 'bumper', (0, 2)); sw(B((-1.16, Q.Y0, 1.0), (1.16, Q.Y1, 1.12), 'L'), 1); sw(B((-.35, -2.2, .4), (.35, -1.8, .75), 'L'), 1); sw(B((-.8, 2.4, .42), (.8, 2.5, .62), 'L'), 1); sw(B((-.34, 1.75, .55), (.34, 3.05, 1.0), 'L'), 1)
    ym = (Q.Y0 + Q.Y1) / 2
    def board(P, how, *a):      # plain boards where the near model has lettering
        o = Q.add('board', P, [(0, 1, 2, 3)], 'L', recalc=False); how(o, *a); return o
    for s in (-1, 1):
        for x, y, z, W, H in ((1.236, ym, 1.512, 2.20, .341), (1.158, 2.93, 1.475, .56, .28)): board([(s * x, y + s * a * W / 2, z + b * H / 2) for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))], Q.patch if 0 else Q.trim, 'signred')
    board([(a * .75, Q.Y0 - .062, 1.512 + b * .15) for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))], sw, 5)
    e = Q.add('end', [(1.262 * (j / 4 - 1), Q.Y0 - .05, Q.tz(1.262 * (j / 4 - 1), Q.Y0) if 0 < j < 8 else 2.70) for j in range(8, -1, -1)], [tuple(range(9))], 'L', recalc=False); sw(e, 3)
    nx, ny = 8, 11; vs = [(1.262 * (j / nx * 2 - 1), Q.Y0 - .05 + 5.61 * i / ny, Q.tz(1.262 * (j / nx * 2 - 1), min(Q.Y1, max(Q.Y0, Q.Y0 + 5.556 * i / ny))) if 0 < j < nx else 2.70) for i in range(ny + 1) for j in range(nx + 1)]; o = Q.add('tarp', vs, [(i * 9 + j, i * 9 + j + 1, i * 9 + 10 + j, i * 9 + 9 + j) for i in range(ny) for j in range(nx)], 'L', recalc=False, smooth=80); sw(o, 3)
    if o.data.polygons[36].normal.z < 0: o.data.flip_normals()
    hx, hy, hr = fx + 112, fy + 112, 110 / .52
    for g, xs in (('WF', (0,)), ('WR', (-.143, .143))):
        for x in xs:
            o = K.lathe([(.0, .05), (.27, .06), (.29, .125), (.47, .13), (.52, .09), (.52, -.09), (.47, -.13), (.25, -.12)], (1, 0, 0), (x, 0, 0), 12, 'L', g, 1, None, 30); c, n = Q.loops(o); uv = np.stack([(hx + c[:, 1] * hr) / N, 1 - (hy - c[:, 2] * hr) / N], 1); r = np.hypot(c[:, 1], c[:, 2]); f = np.repeat([p.center.yz.length > .44 for p in o.data.polygons], [len(p.vertices) for p in o.data.polygons]); uv[f] = ((fx + 290) / N, 1 - (fy + 100) / N); Q.uvset(o, uv)
    G = {}
    for o in list(K.parts):
        m = o.data.materials[0].name
        if o.get('lod', 1) == 0: bpy.data.objects.remove(o); continue
        if m == 'Lamp_Amber': sw(o, 5)
        elif m in ('Chrome', 'F_galv', 'F_black', 'F_steel'): sw(o, 1)
        elif m == 'Sign': (sw(o, 5) if o.name.startswith('Plate') else Q.trim(o, 'cream'))
        if not o.data.uv_layers: o.data.uv_layers.new(name='UVMap')
        setmat(o, M[m if m in ('Lens', 'Lamp_Red') else 'Livery']); o.data.uv_layers[0].name = 'UVMap'; G.setdefault(o['group'], []).append(o)
    finish(os.path.join(OUT, 'lorry_lod2.glb'), G, POS)
elif A[0] == 'shot':
    f, name, az, el, dist, tgt, lens = A[1:8]; b = 'b' in A[8:]; bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.gltf(filepath=os.path.join(OUT, f + '.glb')); s = bpy.context.scene
    if b:
        t = {'lorry': '', 'lorry_lod1': '_lod1', 'lorry_lod2': '_lod2'}[f]
        for m in bpy.data.materials:
            if m.name == 'Livery':
                for n in m.node_tree.nodes:
                    if n.type == 'TEX_IMAGE' and n.image.colorspace_settings.name == 'sRGB': n.image = img('paint_b' + t)
    for m in bpy.data.materials:
        if m.name in ('Glass', 'Lens'): pass
    s.render.engine = 'CYCLES'; s.cycles.device = 'CPU'; s.cycles.samples = 32; s.cycles.use_denoising = True; s.render.threads_mode = 'FIXED'; s.render.threads = 4; s.cycles.max_bounces = 6; s.cycles.transparent_max_bounces = 8; s.render.resolution_x, s.render.resolution_y = 960, 540; s.view_settings.view_transform = 'AgX'; s.view_settings.look = 'AgX - Medium High Contrast'
    w = bpy.data.worlds.new('w'); s.world = w; w.use_nodes = True; nt = w.node_tree; bg = next(n for n in nt.nodes if n.type == 'BACKGROUND'); tc = nt.nodes.new('ShaderNodeTexCoord'); sp = nt.nodes.new('ShaderNodeSeparateXYZ'); r = nt.nodes.new('ShaderNodeValToRGB'); nt.links.new(tc.outputs['Generated'], sp.inputs[0]); nt.links.new(sp.outputs[2], r.inputs[0]); nt.links.new(r.outputs[0], bg.inputs[0]); r.color_ramp.elements[0].position = 0; r.color_ramp.elements[0].color = (.55, .52, .46, 1); r.color_ramp.elements[1].position = .55; r.color_ramp.elements[1].color = (.10, .22, .50, 1); q = r.color_ramp.elements.new(.03); q.color = (.80, .84, .88, 1); bg.inputs[1].default_value = .9
    l = bpy.data.lights.new('sun', 'SUN'); l.energy = 4.2; l.angle = .01; l.color = (1, .93, .82); o = bpy.data.objects.new('sun', l); s.collection.objects.link(o); a0 = math.radians(float(az)); sa = a0 + math.radians(38 if 'l' not in A[8:] else -38); o.rotation_euler = V((math.sin(sa), math.cos(sa), .95)).to_track_quat('Z', 'Y').to_euler()
    bpy.ops.mesh.primitive_plane_add(size=400); g = bpy.context.object; m = bpy.data.materials.new('road'); m.use_nodes = True; pb = next(x for x in m.node_tree.nodes if x.type == 'BSDF_PRINCIPLED'); nz = m.node_tree.nodes.new('ShaderNodeTexNoise'); nz.inputs['Scale'].default_value = 400; rp = m.node_tree.nodes.new('ShaderNodeValToRGB'); rp.color_ramp.elements[0].color = (.045, .044, .042, 1); rp.color_ramp.elements[1].color = (.17, .16, .145, 1); m.node_tree.links.new(nz.outputs[0], rp.inputs[0]); m.node_tree.links.new(rp.outputs[0], pb.inputs['Base Color']); pb.inputs['Roughness'].default_value = .85; g.data.materials.append(m)
    a, e = a0, math.radians(float(el)); d = V((math.sin(a) * math.cos(e), math.cos(a) * math.cos(e), math.sin(e))); cam = bpy.data.cameras.new('c'); co = bpy.data.objects.new('c', cam); s.collection.objects.link(co); s.camera = co; co.location = V([float(q) for q in tgt.split(',')]) + d * float(dist); co.rotation_euler = (-d).to_track_quat('-Z', 'Y').to_euler(); cam.lens = float(lens); s.render.image_settings.file_format = 'JPEG'; s.render.filepath = os.path.join(PICS, name + '.jpg'); bpy.ops.render.render(write_still=True); print('shot', name, round(time.time() - t0, 1))
