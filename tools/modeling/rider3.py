# continues rider2.py (same namespace): fabric bake, skin, poses, export
COLORS.update({'paint_primary': (.46, .17, .018), 'paint_secondary': (.020, .021, .024), 'leather_accent': (.40, .135, .016), 'plate': (.75, .74, .70), 'leather_trim': (.048, .047, .050)})
for m_ in list(MATS.values()): m_.name = '_old_' + m_.name
MATS.clear()
for o, *_ in OUT:                                         # rebuild with final colours
    n = o.data.materials[0].name.replace('_old_', ''); o.data.materials.clear(); o.data.materials.append(mat(n))
bpy.ops.object.select_all(action='DESELECT'); suit.select_set(True); bpy.context.view_layer.objects.active = suit; bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT'); bpy.ops.uv.select_all(action='SELECT')
bpy.ops.uv.average_islands_scale(); bpy.ops.uv.pack_islands(rotate=True, margin=.004, merge_overlap=False, udim_source='CLOSEST_UDIM'); bpy.ops.object.mode_set(mode='OBJECT')
uvs = np.empty(len(suit.data.loops) * 2, np.float32); suit.data.uv_layers[0].data.foreach_get('uv', uvs); uvs = uvs.reshape(-1, 2); uvs -= uvs.min(0); uvs /= uvs.max() * 1.004; suit.data.uv_layers[0].data.foreach_set('uv', uvs.ravel()); suit['uvd'] = True
suit.data.materials.append(mat('leather')); RES = 2048 if MODE == 'final' else 1024
def fabric():
    for i in range(7): hi.data.attributes.new(f'f{i}', 'FLOAT', 'POINT').data.foreach_set('value', FH[i].astype(np.float32))
    hi.data.attributes.new('st', 'FLOAT', 'POINT').data.foreach_set('value', STH.astype(np.float32)); hi.data.attributes.new('rib', 'FLOAT', 'POINT').data.foreach_set('value', RIB.astype(np.float32))
    m = bpy.data.materials.new('fabric'); m.use_nodes = True; nt = m.node_tree; L = nt.links; b = next(x for x in nt.nodes if x.type == 'BSDF_PRINCIPLED')
    def at(n): a = nt.nodes.new('ShaderNodeAttribute'); a.attribute_name = n; return a.outputs['Fac']
    def M(op, *q):
        n = nt.nodes.new('ShaderNodeMath'); n.operation = op
        for i, v in enumerate(q):
            if isinstance(v, (int, float)): n.inputs[i].default_value = v
            else: L.new(v, n.inputs[i])
        return n.outputs[0]
    d = None
    for i in range(7): q = M('ABSOLUTE', at(f'f{i}')); d = q if d is None else M('MINIMUM', d, q)
    tc = nt.nodes.new('ShaderNodeTexCoord').outputs['Object']
    def tex(t, sc, **k):
        n = nt.nodes.new(t); L.new(tc, n.inputs['Vector']); n.inputs['Scale'].default_value = sc; [setattr(n, a, v) for a, v in k.items()]; return n
    vo = tex('ShaderNodeTexVoronoi', 330, feature='DISTANCE_TO_EDGE').outputs[0]; nz = tex('ShaderNodeTexNoise', 34).outputs[0]; nf = tex('ShaderNodeTexNoise', 9).outputs[0]
    cell = M('MINIMUM', M('MULTIPLY', vo, 5.0), 1.0); st = at('st'); rb = M('ABSOLUTE', M('SINE', M('MULTIPLY', at('rib'), PI / .0085)))
    seam = M('MULTIPLY', M('SMOOTH_MIN', M('DIVIDE', d, .0030), 1.0, .4), .0021)
    sx = nt.nodes.new('ShaderNodeSeparateXYZ'); L.new(tc, sx.inputs[0]); dash = M('GREATER_THAN', M('SINE', M('MULTIPLY', M('ADD', M('ADD', sx.outputs[0], sx.outputs[1]), sx.outputs[2]), 1500)), -.35); line = M('LESS_THAN', M('ABSOLUTE', M('SUBTRACT', d, .0046)), .0007); stitch = M('MULTIPLY', line, dash)
    inv = M('SUBTRACT', 1.0, st); h = M('ADD', M('ADD', seam, M('MULTIPLY', stitch, .0004)), M('ADD', M('MULTIPLY', M('ADD', M('MULTIPLY', cell, .00016), M('MULTIPLY', nz, .0009)), inv), M('MULTIPLY', M('MULTIPLY', rb, st), .0024)))
    bp = nt.nodes.new('ShaderNodeBump'); bp.inputs['Strength'].default_value = 1; bp.inputs['Distance'].default_value = 1; L.new(h, bp.inputs['Height']); L.new(bp.outputs[0], b.inputs['Normal'])
    # albedo: worn black leather, matte stretch fabric, pale thread
    v = M('ADD', .021, M('ADD', M('MULTIPLY', M('POWER', nf, 3.0), .060), M('MULTIPLY', nz, .008))); v = M('MULTIPLY', v, M('ADD', .45, M('MULTIPLY', M('MINIMUM', M('DIVIDE', d, .003), 1.0), .55))); v = M('ADD', M('MULTIPLY', v, inv), M('MULTIPLY', st, M('ADD', .010, M('MULTIPLY', rb, .012)))); v = M('ADD', v, M('MULTIPLY', M('MULTIPLY', stitch, inv), .17))
    cc = nt.nodes.new('ShaderNodeCombineColor'); L.new(M('MULTIPLY', v, 1.04), cc.inputs[0]); L.new(v, cc.inputs[1]); L.new(M('MULTIPLY', v, .95), cc.inputs[2]); L.new(cc.outputs[0], b.inputs['Base Color'])
    rg = M('ADD', M('ADD', .50, M('ADD', M('MULTIPLY', nz, .14), M('MULTIPLY', nf, .30))), M('MULTIPLY', cell, -.12)); rg = M('ADD', M('MULTIPLY', rg, inv), M('MULTIPLY', st, .80)); L.new(rg, b.inputs['Roughness'])
    hi.data.materials.clear(); hi.data.materials.append(m)
fabric(); hi.modifiers.clear(); ss = hi.modifiers.new('s', 'SUBSURF'); ss.levels = ss.render_levels = 1
lm = MATS['leather']; nt = lm.node_tree
for n in [n for n in nt.nodes if n.type in ('TEX_IMAGE', 'NORMAL_MAP', 'SEPARATE_COLOR')]: nt.nodes.remove(n)
pb_ = next(x for x in nt.nodes if x.type == 'BSDF_PRINCIPLED'); mx = next(x for x in nt.nodes if x.type == 'MIX'); IMG = {}
def bake(kind, nc):
    im = bpy.data.images.new('km_suit_' + kind.lower(), RES, RES, alpha=False); im.colorspace_settings.name = 'Non-Color' if nc else 'sRGB'; t = nt.nodes.new('ShaderNodeTexImage'); t.image = im; nt.nodes.active = t; IMG[kind] = t
    bpy.ops.object.select_all(action='DESELECT'); hi.select_set(True); suit.select_set(True); bpy.context.view_layer.objects.active = suit; bk = SC.render.bake; bk.use_selected_to_active = True; bk.cage_extrusion = .006; bk.max_ray_distance = .014; bk.margin = 10; bk.use_pass_direct = bk.use_pass_indirect = False; bk.use_pass_color = True
    bpy.ops.object.bake(type=kind); im.pack(); log('baked', kind)
for o, *_ in OUT: o.hide_render = True
if not SC.world: SC.world = bpy.data.worlds.new('w')
hi.hide_render = False; suit.hide_render = False; cycles(8 if MODE == 'final' else 3); SC.cycles.use_denoising = False
if 'AO' not in suit.data.color_attributes: suit.data.color_attributes.new('AO', 'BYTE_COLOR', 'CORNER')
bake('NORMAL', True); bake('ROUGHNESS', True); bake('DIFFUSE', False); bpy.data.objects.remove(hi); SC.render.bake.use_selected_to_active = False
L = nt.links; nm = nt.nodes.new('ShaderNodeNormalMap'); L.new(IMG['NORMAL'].outputs[0], nm.inputs['Color']); L.new(nm.outputs[0], pb_.inputs['Normal']); sp_ = nt.nodes.new('ShaderNodeSeparateColor'); L.new(IMG['ROUGHNESS'].outputs[0], sp_.inputs[0]); L.new(sp_.outputs[1], pb_.inputs['Roughness']); L.new(IMG['DIFFUSE'].outputs[0], mx.inputs[6])

# ------------------------------------------------------------- one skinned mesh
suit.vertex_groups.clear(); ALL = [(suit, P, W)] + [tuple(q) for q in OUT]
for o, P0, W0_ in ALL:
    o.hide_render = False; ww = W0_ if o is suit else nearest_w(o, P0, W0_); top4 = np.sort(ww, 1)[:, -4][:, None]; ww = np.where(ww >= top4, ww, 0); ww /= ww.sum(1, keepdims=True); box_uv(o, 5.0)
    if 'AO' not in o.data.color_attributes: o.data.color_attributes.new('AO', 'BYTE_COLOR', 'CORNER')
    o.data.color_attributes['AO'].data.foreach_set('color', np.ones(len(o.data.loops) * 4, np.float32))
    if o.data.materials[0].name in ('plastic', 'rubber', 'metal_dark'): o['tint'] = (.14, .14, .15); weather(o)
    o.vertex_groups.clear()
    for k in range(len(BN)):
        g = o.vertex_groups.new(name=BN[k])
        for i in np.nonzero(ww[:, k] > .002)[0]: g.add([int(i)], float(ww[i, k]), 'REPLACE')
    if 'origin' in o.data.attributes: o.data.attributes.remove(o.data.attributes['origin'])
bpy.ops.object.select_all(action='DESELECT'); [o.select_set(True) for o, *_ in ALL]; bpy.context.view_layer.objects.active = suit; bpy.ops.object.join(); suit.name = suit.data.name = 'RiderMesh'; [bpy.data.objects.remove(o) for o in list(SC.objects) if o.type == 'MESH' and o != suit]
log('joined tris', tris([suit]), 'mats', [m.name for m in suit.data.materials])
if MODE == 'final': bake_ao([suit], .8, .10)
suit.parent = arm; md = suit.modifiers.new('Armature', 'ARMATURE'); md.object = arm

# ------------------------------------------------------------- riding poses (solved against each bike's grips, pegs and seat)
REST = {n: np.array(ad.bones[n].matrix_local) for n in BN}; PAR = {b[0]: b[1] for b in BONES}
def rot(ax, deg): return np.array(Matrix.Rotation(math.radians(deg), 3, V(ax)))
def bas(d, h): d = np.array(d, float); d /= np.linalg.norm(d); h = np.array(h, float); h -= d * (h @ d); h /= np.linalg.norm(h); return np.c_[d, h, np.cross(d, h)]
def ride(name, seat, grip, gax, peg, lean, head, kneeout=.10, elbow=(.55, -.35, -.75), foot=(.10, 1, -.12), seat_h=.100):
    R = {}; H = {}; nr = lambda v: np.array(v, float) / np.linalg.norm(v)
    hipj = (J['LeftHip'] + J['RightHip']) / 2; H['Hips'] = np.array(seat) + np.array([0, 0, seat_h]) - rot((1, 0, 0), -lean[0]) @ (hipj - J['Hips'])
    for n, l in zip(('Hips', 'Spine', 'Chest', 'UpperChest'), lean): R[n] = rot((1, 0, 0), -l)
    R['Neck'] = rot((1, 0, 0), -(lean[3] * .45 + head * .3)); R['Head'] = rot((1, 0, 0), -head)
    head_of = lambda n: H[PAR[n]] + R[PAR[n]] @ (REST[n][:3, 3] - REST[PAR[n]][:3, 3])
    for n in ('Spine', 'Chest', 'UpperChest', 'Neck', 'Head'): H[n] = head_of(n)
    def two(root, tgt, l1, l2, pole):
        v = tgt - root; D_ = np.linalg.norm(v)
        if D_ > (l1 + l2) * .995: log('REACH', name, round(D_, 3), '>', round(l1 + l2, 3)); D_ = (l1 + l2) * .995
        v = nr(v); a = (l1 * l1 - l2 * l2 + D_ * D_) / (2 * D_); hgt = math.sqrt(max(l1 * l1 - a * a, 0)); p = np.array(pole, float); p = nr(p - v * (p @ v)); return root + v * a + p * hgt, root + v * D_, p
    ang = {}
    for S, sg in SG.items():
        m = np.array([sg, 1, 1]); n = S + 'Shoulder'; H[n] = head_of(n); R[n] = rot((0, 0, 1), sg * 10) @ rot((0, 1, 0), sg * 3) @ R['UpperChest']
        a = S + 'UpperArm'; H[a] = head_of(a); el, wr = J[S + 'Elbow'], J[S + 'Wrist']; l1 = np.linalg.norm(el - J[S + 'Shoulder']); l2 = np.linalg.norm(wr - el)
        k0 = (J[S + 'Index0'] + J[S + 'Middle0'] + J[S + 'Ring0'] + J[S + 'Little0']) / 4; hv_ = nr(k0 - wr); rb = bas(hv_, J[S + 'Dorsal'])
        g = np.array(grip) * m; ga = nr(np.array(gax) * m); fwd = nr(np.cross(np.array([0, 0, 1.]), ga)); fwd = fwd if fwd[1] > 0 else -fwd; hd = nr(fwd * math.cos(math.radians(14)) + np.array([0, 0, 1]) * math.sin(math.radians(14))); nb = bas(hd, np.array([0, 0, 1])); Rh = nb @ rb.T
        ln = np.linalg.norm(k0 - wr); tgt = g - hd * (ln * .80) + nb[:, 1] * .034
        Eb, Wp, pl = two(H[a], tgt, l1, l2, np.array(elbow) * m); dr = nr(el - J[S + 'Shoulder']); lr = nr(wr - el); back = np.array([.35 * sg, -1, 0]); R[a] = bas(Eb - H[a], pl) @ bas(dr, back).T; H[S + 'LowerArm'] = Eb; Rl = bas(Wp - Eb, pl) @ bas(lr, back).T
        rel = Rh @ Rl.T; ax = nr(Wp - Eb); q_ = Matrix(rel.tolist()).to_quaternion(); tw = 2 * math.atan2(np.dot(np.array(q_[1:]), ax), q_[0]); tw = (tw + PI) % (2 * PI) - PI; R[S + 'LowerArm'] = np.array(Matrix.Rotation(tw * .6, 3, V(ax))) @ Rl; R[S + 'Hand'] = Rh; H[S + 'Hand'] = Wp; ang[S] = round(math.degrees(tw))
        fl = nr(np.cross(hd, nb[:, 1])); s_ = 1 if (rot(fl, 10) @ hd)[2] < hd[2] else -1
        for n in ('Index', 'Middle', 'Ring', 'Little'):
            tot = 0
            for l, c in zip(('Proximal', 'Intermediate', 'Distal'), (46, 62, 38) if n != 'Index' else (38, 56, 34)): b = S + n + l; tot += c; H[b] = head_of(b); R[b] = rot(fl, s_ * tot) @ Rh
        for l, c, d_ in zip(('Metacarpal', 'Proximal', 'Distal'), (18, 34, 52), (6, 10, 16)): b = S + 'Thumb' + l; H[b] = head_of(b); R[b] = rot(fl, s_ * c) @ rot(nb[:, 1], sg * d_) @ Rh
        a = S + 'UpperLeg'; H[a] = head_of(a); kn, an, bl_ = J[S + 'Knee'], J[S + 'Ankle'], J[S + 'Ball']; fd = nr(np.array(foot) * m); flat = nr((bl_ - an) * [1, 1, 0]); zup = np.array([0, 0, 1.]); fb = bas(fd, zup); Rf = fb @ bas(flat, zup).T
        tgt = np.array(peg) * m + fb[:, 1] * .043 - Rf @ (bl_ - an); l1 = np.linalg.norm(kn - J[S + 'Hip']); l2 = np.linalg.norm(an - kn); Kp, Ap, pl = two(H[a], tgt, l1, l2, np.array([sg * kneeout, 1, .55])); fw = np.array([sg * .10, 1, 0])
        R[a] = bas(Kp - H[a], pl) @ bas(kn - J[S + 'Hip'], fw).T; H[S + 'LowerLeg'] = Kp; R[S + 'LowerLeg'] = bas(Ap - Kp, pl) @ bas(an - kn, fw).T; H[S + 'Foot'] = Ap; R[S + 'Foot'] = Rf; H[S + 'Toes'] = head_of(S + 'Toes'); R[S + 'Toes'] = Rf
    log('pose', name, 'forearm twist', ang)
    act = bpy.data.actions.new(name); arm.animation_data_create(); arm.animation_data.action = act; PM = {}
    for n in BN:
        M = np.eye(4); M[:3, :3] = R[n] @ REST[n][:3, :3]; M[:3, 3] = H[n]; PM[n] = M; base = REST[n] if not PAR[n] else PM[PAR[n]] @ np.linalg.inv(REST[PAR[n]]) @ REST[n]; pb = arm.pose.bones[n]; pb.rotation_mode = 'QUATERNION'; pb.matrix_basis = Matrix((np.linalg.inv(base) @ M).tolist())
        for f in (1, 2): pb.keyframe_insert('rotation_quaternion', frame=f); pb.keyframe_insert('location', frame=f)
    tr = arm.animation_data.nla_tracks.new(); tr.name = name; tr.strips.new(name, 1, act); tr.mute = True; arm.animation_data.action = None; return act
ACT = {}; ACT['ride_naked'] = ride('ride_naked', (0, -.335, .835), (.318, .325, 1.040), (.13, -.05, -.010), (.225, -.240, .410), (12, 22, 30, 36), 4)
_rt = os.path.join(os.path.dirname(os.path.abspath(kmlib.__file__)), 'ride_targets.py')
if os.path.exists(_rt): exec(open(_rt).read())
def grip_only(src, name='fingers_grip'):
    """finger bones only, so the game can close the hands on top of its own arm IK"""
    act = bpy.data.actions.new(name); arm.animation_data.action = act
    for t in arm.animation_data.nla_tracks: t.mute = t.name != src
    q = {}; arm.animation_data.action = None; SC.frame_set(1); bpy.context.view_layer.update()
    for n in BN:
        if any(k in n for k in ('Thumb', 'Index', 'Middle', 'Ring', 'Little')): q[n] = arm.pose.bones[n].matrix_basis.to_quaternion()
    for t in arm.animation_data.nla_tracks: t.mute = True
    arm.animation_data.action = act
    for n, r in q.items():
        for f in (1, 2): arm.pose.bones[n].rotation_quaternion = r; arm.pose.bones[n].keyframe_insert('rotation_quaternion', frame=f)
    tr = arm.animation_data.nla_tracks.new(); tr.name = name; tr.strips.new(name, 1, act); tr.mute = True; arm.animation_data.action = None; log('fingers_grip bones', len(q))
grip_only('ride_naked')
def show(name):
    for t in arm.animation_data.nla_tracks: t.mute = t.name != name
    if not name:
        for b in arm.pose.bones: b.matrix_basis = Matrix.Identity(4)
    SC.frame_set(1); bpy.context.view_layer.update()
def gexport(path):
    show(None); [setattr(t, 'mute', False) for t in arm.animation_data.nla_tracks]; bpy.ops.object.select_all(action='DESELECT'); arm.select_set(True); suit.select_set(True)
    final = path; path = os.path.join(os.path.dirname(os.path.abspath(kmlib.__file__)), 'cache', f'tmp_{os.getpid()}_' + os.path.basename(final))
    bpy.ops.export_scene.gltf(filepath=path, export_format='GLB', use_selection=True, export_yup=True, export_vertex_color='ACTIVE', export_all_vertex_colors=False, export_skins=True, export_animations=True, export_animation_mode='NLA_TRACKS', export_rest_position_armature=True, export_image_format='AUTO')
    os.replace(path, final)
VW = {'q': ('', 32, 6, 5.0, (0, 0, .92)), 'back': ('', 158, 8, 5.0, (0, 0, .92)), 'helmet': ('', 40, 4, 1.5, (0, .05, 1.64)), 'torso': ('', 25, 4, 2.4, (0, 0, 1.28)), 'hback': ('', 158, 6, 1.5, (0, .03, 1.60)), 'tback': ('', 172, 6, 2.4, (0, 0, 1.28)), 'boots': ('', 50, 10, 1.7, (0, 0, .28)), 'hand': ('', 70, 5, 1.0, (.42, .08, .88)),
      'ride': ('ride_naked', 130, 9, 5.0, (0, 0, .72)), 'rideq': ('ride_naked', 40, 8, 5.0, (0, 0, .72)), 'rides': ('ride_naked', 90, 4, 5.0, (0, 0, .72)), 'rideh': ('ride_naked', 60, 14, 1.4, (.28, .30, 1.05)), 'rsport': ('ride_sport', 60, 8, 5.0, (0, 0, .72)), 'radv': ('ride_adventure', 60, 8, 5.4, (0, 0, .85)), 'rcruiser': ('ride_cruiser', 60, 8, 5.0, (0, 0, .72)), 'chase': ('ride_naked', 180, 14, 5.0, (0, 0, .85))}
piv = studio((900, 900), 48 if MODE == 'final' else 24); bk = None
for v in VIEWS:
    nm_, az_, el_, ds, tg = VW[v]; show(nm_)
    kk = nm_.replace('ride_', '')
    if nm_ and bk and bkn != kk: [bpy.data.objects.remove(o) for o in bk]; bk = None
    if nm_ and not bk:
        bkn = kk; before = set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath=f'{ROOT}/assets/models/bikes/km_{kk}.glb'); bk = [o for o in bpy.data.objects if o not in before]
    for o in bk or []: o.hide_render = not nm_
    shot(piv, f'{ROOT}/previews/models/{NAME}_{v}_{TAG}.png', az_, el_, ds, tg, 70); log('shot', v)
[bpy.data.objects.remove(o) for o in bk or []]
if MODE == 'final':
    D_ = os.path.join(ROOT, 'assets', 'models', 'riders'); os.makedirs(D_, exist_ok=True); full = suit.data.copy()
    for lod, tgt in ((0, 58000), (1, 18000), (2, 4500)):
        if lod:
            for im_ in bpy.data.images:
                if im_.size[0] >= 256: im_.scale(*((512, 512) if lod == 1 else (128, 128))); im_.pack()
        suit.data = full.copy(); t_ = tris([suit])
        if t_ > tgt:
            dm = suit.modifiers.new('d', 'DECIMATE'); dm.ratio = tgt / t_; bpy.context.view_layer.objects.active = suit; suit.select_set(True); bpy.ops.object.modifier_move_to_index(modifier='d', index=0); bpy.ops.object.modifier_apply(modifier='d')
        gexport(f'{D_}/{NAME}' + ('' if lod == 0 else f'_lod{lod}') + '.glb'); log('FINAL', lod, tris([suit]))
    suit.data = full
