"""Stage 2: joins the near model, unwraps the bare parts and bakes shade, place, facing and part number."""
import sys, os, time; D = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, D)
import bpy, bmesh, numpy as np, json; from mathutils import Matrix
C = os.path.join(D, 'cache'); t0 = time.time(); step = sys.argv[-1]; RES = 2048
def log(*a): print(f'[{time.time()-t0:.1f}]', *a, flush=True)
def cyc(n):
    s = bpy.context.scene; s.render.engine = 'CYCLES'; s.cycles.device = 'CPU'; s.cycles.samples = n; s.render.threads_mode = 'FIXED'; s.render.threads = 4; s.cycles.use_denoising = False; s.render.bake.margin = 6; s.render.bake.margin_type = 'EXTEND'; s.render.bake.use_clear = True
    if not s.world: s.world = bpy.data.worlds.new('w')
    s.world.light_settings.distance = .55
def sel(L):
    bpy.ops.object.select_all(action='DESELECT')
    for o in L: o.select_set(True)
    bpy.context.view_layer.objects.active = L[0]
def target(img, objs):
    for o in objs:
        for m in o.data.materials:
            nt = m.node_tree; n = nt.nodes.get('BK') or nt.nodes.new('ShaderNodeTexImage'); n.name = 'BK'; n.image = img
            for q in nt.nodes: q.select = False
            n.select = True; nt.nodes.active = n
def image(name, res):
    im = bpy.data.images.new(name, res, res, float_buffer=True, alpha=False); im.colorspace_settings.name = 'Non-Color'; return im
def grab(im): a = np.empty(im.size[0] * im.size[1] * 4, np.float32); im.pixels.foreach_get(a); return a.reshape(im.size[1], im.size[0], 4)[..., :3]
if step == 'join':
    bpy.ops.wm.open_mainfile(filepath=os.path.join(C, 'l0.blend')); G = {}
    for o in list(bpy.context.scene.objects):      # hidden back faces share the paint's place: keep them out of the shade bake
        if o.get('prim'):
            ax, sg = o['out']; q = o.copy(); q.data = o.data.copy(); q['prim'] = False; bpy.context.scene.collection.objects.link(q)
            for ob, keep in ((o, True), (q, False)):
                bm = bmesh.new(); bm.from_mesh(ob.data); bmesh.ops.delete(bm, geom=[f for f in bm.faces if (f.normal[ax] * sg > .3) != keep], context='FACES'); bm.to_mesh(ob.data); bm.free()
            if not q.data.polygons: bpy.data.objects.remove(q)
    for o in list(bpy.context.scene.objects):
        m = o.data.materials[0].name; k = 'Frame' if m.startswith('F_') else ('LiveryA' if o.get('prim') else 'LiveryB') if m == 'L' else m; G.setdefault((o['group'], k), []).append(o)
    for (g, k), L in G.items():
        for o in L:
            if not o.data.uv_layers: o.data.uv_layers.new(name='UVMap')
            o.data.uv_layers[0].name = 'UVMap'
        sel(L); bpy.ops.object.join(); L[0].name = f'{g}-{k}'; L[0].data.name = f'{g}-{k}'
    log('joined', [o.name for o in bpy.context.scene.objects])
    F = [o for o in bpy.context.scene.objects if o.name.endswith('-Frame')]; sel(F); bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT')
    bpy.ops.uv.smart_project(angle_limit=1.15, island_margin=.0012, area_weight=.2, correct_aspect=False, scale_to_bounds=False); bpy.ops.object.mode_set(mode='OBJECT'); log('unwrapped')
    names = sorted({m.name for o in F for m in o.data.materials}); json.dump(names, open(os.path.join(C, 'classes.json'), 'w'))
    for i, n in enumerate(names):
        nt = bpy.data.materials[n].node_tree; nt.nodes.clear(); e = nt.nodes.new('ShaderNodeEmission'); e.inputs[0].default_value = ((i + .5) / 64,) * 3 + (1,); u = nt.nodes.new('ShaderNodeOutputMaterial'); nt.links.new(e.outputs[0], u.inputs[0])
    for o in list(bpy.context.scene.objects):      # wheels: one set in place to shade the body, the real ones aside
        g = o.name.split('-')[0]
        if g == 'Body': continue
        y, x = (2.45, .96) if g == 'WF' else (-2.0, .935)
        for s in (1, -1): q = o.copy(); q.name = 'occ'; q.matrix_world = Matrix.Translation((s * x, y, .52)) @ (Matrix() if s > 0 else Matrix.Rotation(np.pi, 4, 'Z')); bpy.context.scene.collection.objects.link(q)
        o.location = (20 if g == 'WF' else 30, 0, .52)
    bpy.ops.mesh.primitive_plane_add(size=80); bpy.context.object.name = 'ground'
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(C, 'l1.blend')); log('saved')
else:
    bpy.ops.wm.open_mainfile(filepath=os.path.join(C, 'l1.blend')); S = bpy.context.scene.objects; F = [o for o in S if o.name.endswith('-Frame')]
    if step == 'maps':
        cyc(1)
        for ty, kw in (('EMIT', {}), ('POSITION', {}), ('NORMAL', dict(normal_space='OBJECT'))):
            im = image(ty, RES); target(im, F); sel(F); bpy.ops.object.bake(type=ty, **kw); np.save(os.path.join(C, ty + '.npy'), grab(im).astype(np.float16)); log(ty)
    elif step == 'ao':
        cyc(24); im = image('AO', RES); target(im, F); sel(F); bpy.ops.object.bake(type='AO'); np.save(os.path.join(C, 'AO.npy'), grab(im)[..., 0].astype(np.float16)); log('ao')
    elif step == 'aol':
        cyc(48); A = [o for o in S if o.name.endswith('-LiveryA')]; im = image('AOL', 1024); im.generated_color = (1, 1, 1, 1); bpy.context.scene.render.bake.use_clear = False; im.pixels.foreach_set(np.ones(1024 * 1024 * 4, np.float32)); target(im, A); sel(A); bpy.ops.object.bake(type='AO'); np.save(os.path.join(C, 'AOL.npy'), grab(im)[..., 0].astype(np.float16)); log('aol')
