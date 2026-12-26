# Part of veh_small.py: joining, unwrapping, baking and writing the file.
def join(L, name):
    bpy.ops.object.select_all(action='DESELECT')
    for o in L: o.select_set(True)
    bpy.context.view_layer.objects.active = L[0]
    if len(L) > 1: bpy.ops.object.join()
    L[0].name = name; L[0].data.name = name; return L[0]
def uvs(o): a = np.empty(len(o.data.loops) * 2, np.float32); o.data.uv_layers[0].data.foreach_get('uv', a); return a.reshape(-1, 2)
def edit(o, f): bpy.ops.object.select_all(action='DESELECT'); o.select_set(True); bpy.context.view_layer.objects.active = o; bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT'); bpy.ops.uv.select_all(action='SELECT'); f(); bpy.ops.object.mode_set(mode='OBJECT')
def slim(L, goal):
    """share the triangle budget: small parts keep theirs, large ones are collapsed by one common factor"""
    t = np.array([tris([o]) for o in L], float); base = np.maximum(np.full(len(L), (150., 40., 12.)[LOD]), [float(o.get('keep', 0)) for o in L]); lo, hi = 0., 1.
    if t.sum() <= goal: return
    want = lambda k: np.minimum(t, base + np.maximum(0, t - base) * k)
    for _ in range(30): m = (lo + hi) / 2; lo, hi = (m, hi) if want(m).sum() < goal else (lo, m)
    for o, a, b in zip(L, t, want(lo)):
        if b < a * .97: decimate([o], b); o.data.shade_smooth(); o.data.set_sharp_from_angle(angle=math.radians(44))
    log('slim', t.sum(), '->', tris(L), 'factor', round(lo, 2))
def build():
    MATS.clear(); vehicle(); L = []
    for o in list(parts):
        if o['lod'] < LOD: bpy.data.objects.remove(o)
        else: L.append(o)
    parts.clear(); groups = sorted({o['group'] for o in L}); wheels_in = LOD == 2
    if wheels_in:                             # far off the wheels do not turn and stand in the body's own mesh
        for o in [o for o in L if o['group'] == 'Wheel']:
            for sx, y in ((1, WY[0]), (1, WY[1]), (-1, WY[0]), (-1, WY[1])):
                c = o.copy(); c.data = o.data.copy(); SC.collection.objects.link(c); c.data.transform(Matrix.Translation(V((sx * WX, y, WZ))) @ Matrix.Scale(sx, 4, (1, 0, 0)) @ Matrix.Translation(-WC))
                if sx < 0: c.data.flip_normals()
                c['group'] = 'Body'; L.append(c)
            L.remove(o); bpy.data.objects.remove(o)
        groups = sorted({o['group'] for o in L})
    for g_ in groups: slim([o for o in L if o['group'] == g_], GOAL[g_.split('_')[0]][LOD]); log(g_, len([o for o in L if o['group'] == g_]), tris([o for o in L if o['group'] == g_]))
    if os.environ.get('BIG'): [log('   ', o['group'], o.name, o.data.materials[0].name, tris([o])) for o in sorted(L, key=lambda o: -tris([o]))[:40]]
    cls = {}
    for o in L:
        baked = 'base' in o.data.materials[0]
        if 'AO' in o.data.color_attributes: o.data.color_attributes.remove(o.data.color_attributes['AO'])
        while o.data.uv_layers: o.data.uv_layers.remove(o.data.uv_layers[0])
        o.data.uv_layers.new(name='UVMap'); a = o.data.attributes.new('grp', 'INT', 'FACE'); a.data.foreach_set('value', [groups.index(o['group'])] * len(o.data.polygons)); cls.setdefault(round(float(o.get('den', 1.)), 2) if baked else 'flat', []).append(o)
    J = []
    for d, Lx in cls.items():
        o = join(Lx, 'flat' if d == 'flat' else f'chunk{len(J)}')
        if d == 'flat': box_uv(o, 4.); continue
        edit(o, lambda: bpy.ops.uv.smart_project(angle_limit=math.radians(58), island_margin=0., area_weight=.3, scale_to_bounds=False))
        u = uvs(o); me = o.data; me.calc_loop_triangles(); t = np.array([x.loops[:] for x in me.loop_triangles]); a = u[t[:, 1]] - u[t[:, 0]]; b = u[t[:, 2]] - u[t[:, 0]]; au = np.abs(a[:, 0] * b[:, 1] - a[:, 1] * b[:, 0]).sum() / 2; u *= math.sqrt(sum(p.area for p in me.polygons) / au) * d * .1; me.uv_layers[0].data.foreach_set('uv', u.ravel()); J.append(o)
    o = join(J, 'baked'); edit(o, lambda: bpy.ops.uv.pack_islands(rotate=True, margin_method='FRACTION', margin=(2.5 / RES), shape_method='CONCAVE' if LOD else 'AABB')); u = uvs(o); log('packed', u.min(0), u.max(0)); SC['groups'] = groups
    with open(f'{WORK}/{KIND}_panels.txt', 'w') as f: f.write(',\n'.join(PANELS))
    bpy.ops.wm.save_as_mainfile(filepath=BLEND); al = [o for o in bpy.data.objects if o.type == 'MESH']; P = np.array([v.co[:] for o in al for v in o.data.vertices if v.co.y < 5]); log('saved', tris(al), 'size', P.min(0).round(3), P.max(0).round(3))

def bake(kind):
    bpy.ops.wm.open_mainfile(filepath=BLEND); s = bpy.context.scene; s.render.engine = 'CYCLES'; s.cycles.device = 'CPU'; s.render.threads_mode = 'FIXED'; s.render.threads = 4; s.cycles.samples = {'color': 7, 'orm': 4, 'normal': 3}[kind]; s.cycles.use_denoising = False; s.cycles.max_bounces = 0
    o = bpy.data.objects['baked']; im = bpy.data.images.new('b', RES, RES, alpha=False); im.colorspace_settings.name = 'sRGB' if kind == 'color' else 'Non-Color'
    for m in o.data.materials:
        nt = m.node_tree; t = nt.nodes.new('ShaderNodeTexImage'); t.image = im; nt.nodes.active = t; out = next(x for x in nt.nodes if x.type == 'OUTPUT_MATERIAL')
        if kind != 'normal': nt.links.new(nt.nodes['COL' if kind == 'color' else 'ORM'].outputs[0], nt.nodes['EM'].inputs[0]); nt.links.new(nt.nodes['EM'].outputs[0], out.inputs[0])
    if not s.world: s.world = bpy.data.worlds.new('w')
    bpy.ops.object.select_all(action='DESELECT'); o.select_set(True); bpy.context.view_layer.objects.active = o; s.render.bake.margin = 6; s.render.bake.use_selected_to_active = False
    bpy.ops.object.bake(type='NORMAL' if kind == 'normal' else 'EMIT'); im.filepath_raw = f'{WORK}/{KIND}{LOD}_{kind}.png'; im.file_format = 'PNG'; im.save(); log('baked', kind)

def export_():
    bpy.ops.wm.open_mainfile(filepath=BLEND); s = bpy.context.scene; im = {}; groups = list(s['groups'])
    for k in ('color', 'orm', 'normal'): i = bpy.data.images.load(f'{WORK}/{KIND}{LOD}_{k}.png'); i.name = k; i.colorspace_settings.name = 'sRGB' if k == 'color' else 'Non-Color'; i.pack(); im[k] = i
    F = {}
    def final(n):
        if n in F: return F[n]
        m = bpy.data.materials.new(n + '_'); F[n] = m; m.use_nodes = True; nt = m.node_tree; b = next(x for x in nt.nodes if x.type == 'BSDF_PRINCIPLED'); L = nt.links; m.use_backface_culling = n != 'Glass'
        if n == 'Coat':
            t = {k: nt.nodes.new('ShaderNodeTexImage') for k in im}
            for k in t: t[k].image = im[k]
            L.new(t['color'].outputs[0], b.inputs['Base Color']); sp_ = nt.nodes.new('ShaderNodeSeparateColor'); L.new(t['orm'].outputs[0], sp_.inputs[0]); L.new(sp_.outputs[1], b.inputs['Roughness']); L.new(sp_.outputs[2], b.inputs['Metallic']); nm = nt.nodes.new('ShaderNodeNormalMap'); L.new(t['normal'].outputs[0], nm.inputs['Color']); L.new(nm.outputs[0], b.inputs['Normal'])
        else:
            nm, c, me, ro, al = next(v for v in FLAT.values() if v[0] == n); b.inputs['Base Color'].default_value = (*c, 1); b.inputs['Metallic'].default_value = me; b.inputs['Roughness'].default_value = ro; b.inputs['Alpha'].default_value = al
            if al < 1: m.surface_render_method = 'BLENDED'
            if n in ('Lens_Red', 'Lamp_Amber'): b.inputs['Emission Color'].default_value = (*c, 1); b.inputs['Emission Strength'].default_value = .10
        return m
    for o in [o for o in bpy.data.objects if o.type == 'MESH']:
        me = o.data; names = [m['final'] for m in me.materials]; idx = np.empty(len(me.polygons), int); me.polygons.foreach_get('material_index', idx); u = list(dict.fromkeys(names)); mp = np.array([u.index(n) for n in names]); new = [final(n) for n in u]; me.materials.clear(); [me.materials.append(m) for m in new]; me.polygons.foreach_set('material_index', mp[idx]); me.update()
    al = join([bpy.data.objects[n] for n in ('baked', 'flat') if n in bpy.data.objects], 'all'); O = []
    for gi, gn in enumerate(groups):          # one node for each group
        c = al.copy(); c.data = al.data.copy(); s.collection.objects.link(c); bm = bmesh.new(); bm.from_mesh(c.data); lay = bm.faces.layers.int['grp']; bmesh.ops.delete(bm, geom=[f for f in bm.faces if f[lay] != gi], context='FACES'); bm.to_mesh(c.data); bm.free(); used = {p.material_index for p in c.data.polygons}
        for i in reversed(range(len(c.data.materials))):
            if i not in used: c.data.materials.pop(index=i)
        c.data.attributes.remove(c.data.attributes['grp']); c.name = gn; c.data.name = NAME + '_' + gn
        if gn == 'Wheel':
            c.data.transform(Matrix.Translation(-WC)); ml = c.data.copy(); ml.name = NAME + '_Wheel_L'; ml.transform(Matrix.Scale(-1, 4, (1, 0, 0))); ml.flip_normals()
            for n, sx, y, me in (('Wheel_FR', 1, WY[0], c.data), ('Wheel_RR', 1, WY[1], c.data), ('Wheel_FL', -1, WY[0], ml), ('Wheel_RL', -1, WY[1], ml)): w = bpy.data.objects.new(n, me); w.location = (sx * WX, y, WZ); s.collection.objects.link(w); O.append(w)
            bpy.data.objects.remove(c)
        else: O.append(c)
    bpy.data.objects.remove(al)
    for n, m in F.items(): m.name = n
    root = bpy.data.objects.new(NAME, None); s.collection.objects.link(root)
    for o in O: o.parent = root
    bpy.context.view_layer.update(); bpy.ops.object.select_all(action='DESELECT'); [o.select_set(True) for o in O + [root]]; out = f'{ROOT}/assets/models/traffic/{NAME}.glb'
    bpy.ops.export_scene.gltf(filepath=out, export_format='GLB', use_selection=True, export_yup=True, export_vertex_color='NONE', export_image_format='JPEG', export_image_quality=92, export_tangents=False, export_animations=False, export_extras=False)
    log('EXPORT', os.path.getsize(out) // 1024, 'KB, triangles', tris(O), {o.name: tris([o]) for o in O}, 'materials', len(F), [m.name for m in F.values()])

SC = bpy.context.scene
def run(s):
    global SC
    if s == 'build': reset(); SC = bpy.context.scene; build()
    elif s == 'export': export_()
    else: bake(s)
for s_ in (('build', 'color', 'orm', 'normal', 'export') if STEP == 'all' else [STEP]): run(s_)
