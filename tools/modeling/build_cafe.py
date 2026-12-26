"""km_cafe, one detail level per run so that no job is long. Finishing as in build_classic.py, on the CPU with 4 threads.
  blender -b --factory-startup --python-exit-code 1 -P build_cafe.py -- <0|1|2> [draft] [count]
  ... -- <lod> look <prefix> <view,view> [samples] [width]     pictures straight from the parts, nothing is written
draft skips the shadow baking and writes to tools/modeling/cache."""
import sys, os, time, collections; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); sys.dont_write_bytecode = True
import kmlib; sys.stdout.reconfigure(line_buffering=True)
def cpu(samples=64):
    s = bpy.context.scene; s.render.engine = 'CYCLES'; s.cycles.device = 'CPU'; s.render.threads_mode = 'FIXED'; s.render.threads = 4; s.cycles.samples = samples
def weather(o):
    """an owner who polishes: bright metals, a little road dust low down, heat colours on the headers near the ports"""
    me = o.data; m = me.materials[0].name; n = len(me.loops); vi = np.empty(n, int); me.loops.foreach_get('vertex_index', vi); co = np.empty(len(me.vertices) * 3); me.vertices.foreach_get('co', co); co = co.reshape(-1, 3)
    T0 = {'metal_dark': (.15, .148, .145), 'plastic': (.11, .108, .104), 'rubber': (.16, .158, .155)}; t = np.array(tuple(o.get('tint', (0, 0, 0))), float); t = np.array(T0.get(m, (1, 1, 1))) if t.sum() == 0 or m in ('plastic', 'rubber') and max(t) > .3 else t
    if m not in ('metal', 'metal_dark', 'chrome', 'plastic', 'rubber'): t = np.ones(3)
    c = np.tile(t, (len(co), 1)); z = co[:, 2]; gr = np.clip(.5 + .45 * kmlib._n3(co, .9, 41) + .25 * kmlib._n3(co, 5, 42), 0, 1)
    if m in ('metal_dark', 'plastic', 'rubber'): d = (np.clip((.50 - z) / .5, 0, 1) ** 1.4 * .22 * gr)[:, None]; c = c * (1 - d) + np.array((.62, .56, .48)) * d
    elif m in ('metal', 'chrome', 'paint_primary', 'paint_secondary'): d = (np.clip((.45 - z) / .5, 0, 1) * (.24 if m == 'metal' else .12) * gr)[:, None]; c = c * (1 - d) + c * np.array((.50, .44, .37)) * d
    if o.get('heat'): h = np.clip((co[:, 1] - .10) / .20, 0, 1) * np.clip((z - .22) / .40, 0, 1) + .05 * kmlib._n3(co, 1.5, 43); c = c * np.stack([np.interp(h, (0, .30, .55, .75, .9, 1), a) for a in ((1, 1, .96, .78, .58, .62), (1, .95, .78, .60, .58, .56), (1, .84, .54, .56, .74, .62))], 1)
    a = np.ones((n, 4), np.float32); a[:, :3] = np.clip(c, 0, 1)[vi]; me.color_attributes['AO'].data.foreach_set('color', a.ravel())
kmlib.cycles = cpu; kmlib.weather = weather
from kmlib import *
# Long thin parts have points only at their buried ends; the baked shadow there must not run along the whole part.
LIFT = {'wire': .80, 'stanchion': .80, 'bar': .85, 'stay': .85, 'brake': .8, 'silencer hanger': .7, 'gear rod': .8}
def mark():
    for o in parts: a = o.data.attributes.new('lift', 'FLOAT', 'POINT'); a.data.foreach_set('value', np.full(len(a.data), LIFT.get(base(o), 0), np.float32))
def bake(objs):
    get = lambda o: (lambda a, c: (a.data.foreach_get('color', c), c.reshape(-1, 4))[1])(o.data.color_attributes['AO'], np.empty(len(o.data.loops) * 4, np.float32)); was = {o: get(o) for o in objs}; bake_ao(objs)
    for o in objs:
        me = o.data; f = np.empty(len(me.vertices), np.float32); me.attributes['lift'].data.foreach_get('value', f); vi = np.empty(len(me.loops), int); me.loops.foreach_get('vertex_index', vi); f = f[vi][:, None]; c = get(o)
        c[:, :3] = np.maximum(c[:, :3], was[o][:, :3] * f); me.color_attributes['AO'].data.foreach_set('color', c.ravel()); me.attributes.remove(me.attributes['lift'])
import bike_cafe as B
a = sys.argv[sys.argv.index('--') + 1:]; lod = int(a[0]); draft = 'draft' in a; T0 = time.time()
ORDER = ['Body', 'Fork', 'WheelF', 'WheelR', 'LightHead', 'LightBrake', 'Slider', 'Swing', 'Shock']; GOAL = (148300, 39800, 7450)      # not above km_classic
base = lambda o: o.name.split('.')[0].removesuffix('_m')
FLAT = ('side box', 'box inset', 'pin', 'plate', 'tank', 'hump', 'figures', 'ring', 'bell')
# share of triangles each kind of part keeps at the near level: round hardware loses hidden rings first, lettering and big shapes lose none
KEEP = dict(tube=.5, tank=.75, hump=.7, frame=.6, grip=.45, peg=.45, box=.6, sprocket=.55, barrel=.5, head=.5, hanger=.6, lever=.6, caliper=.7, swingarm=.8, mirror=.75, spring=.7, hose=.5, cable=.45, loom=.45, stay=.6, case=.6, pads=.3, bridge=.3,
            header=.8, pedal=.5, wire=1, seat=.75, bolt=.75, spoke=.8, mudguard=.8)
KEEP.update({'pivot plate': .4, 'engine plate': .4, 'head stay': .4, 'caliper lug': .4, 'case joint': .5, 'plug lead': .5, 'oil hose': .4, 'air box': .5, 'chain cover': .5, 'clip boss': .5, 'silencer hanger': .5, 'rear guard': .8,
             'clip clamp': .7, 'spring foot': .5, 'cam tunnel': .4, 'plate hanger': .4, 'plate frame': .6, 'gear arm': .4, 'clock plate': .5, 'sump rib': .5, 'hose clip': .4, 'axle lug': .8, 'gasket': .5})
reset(); textures(); COLORS.update(B.COL); tyre_mat(B.TREAD); piv = B.build(lod < 2)        # the far level is one piece with the frame, as on the other bikes
if lod == 0:        # boxes for bike_damage.gd PIECES, in the frame of the node the piece hangs on (Godot axes)
    for nm, grp in (('mirror', 'Fork'), ('mirror glass', 'Fork'), ('indicator', 'Fork'), ('indicator', 'Body'), ('side box', 'Body'), ('box inset', 'Body'), ('hump', 'Body'), ('plate', 'Body'), ('plate frame', 'Body')):
        P = collections.defaultdict(list)
        for o in parts:
            if o['group'] == grp and base(o) == nm: P[o.data.materials[0].name] += [piv[grp][0].inverted() @ v.co for v in o.data.vertices]
        for m, q in P.items(): q = [V((abs(p.x), p.z, -p.y)) for p in q]; print('BOX', grp, nm, m, [round(min(p[i] for p in q), 3) for i in range(3)], [round(max(p[i] for p in q), 3) for i in range(3)])
for o in list(parts):
    if o['lod'] < lod or o.get('lodmin', 0) > lod: parts.remove(o); bpy.data.objects.remove(o)
c = collections.Counter()
for o in parts: c[o['group'][:6] + ':' + base(o)] += tris([o])
print('TOP', c.most_common(120 if 'count' in a else 30)); print('RAW', tris(parts), 'built %.0fs' % (time.time() - T0))
if 'count' in a: sys.exit(0)
def thin(o, k): m = o.modifiers.new('d', 'DECIMATE'); m.ratio = k; m.use_collapse_triangulate = True; apply_mods(o)
if lod == 0 and tris(parts) > GOAL[0]:
    S = [(o, KEEP[base(o)]) for o in parts if base(o) in KEEP]; fixed = tris(parts) - tris([o for o, _ in S]); lo, hi = 0, 3
    for _ in range(30): f = (lo + hi) / 2; n = sum(tris([o]) * min(1, k * f) for o, k in S); lo, hi = (f, hi) if n < GOAL[0] - 1300 - fixed else (lo, f)
    for o, k in S:
        if k * f < .97 and tris([o]) > 24: thin(o, k * f)
    print('HARD fixed', fixed, 'factor %.2f' % f, 'total', tris(parts))
if lod and tris(parts) > GOAL[lod]:         # far levels: painted shapes keep more of their outline than the rest
    FAR = [o for o in parts if o.name.startswith('far ')]; F = [o for o in parts if base(o) in FLAT + (('right cover', 'left cover', 'cover boss', 'silencer', 'lamp rim') if lod == 1 else ('silencer',))]; R = [o for o in parts if o not in F and o not in FAR]; kf = {1: .42, 2: .11}[lod]; keep = (GOAL[lod] - (100, 300)[lod - 1] - tris(FAR) - tris(F) * kf) / tris(R)
    for L, k in ((F, kf), (R, keep)):
        for o in L:
            if tris([o]) > 24: thin(o, max(k, 16 / tris([o])))
    print('SMALL far level', 'flat', tris(F), 'rest', tris(R), 'x %.2f' % keep, 'sum', tris(parts))
mark(); out = assemble(piv, ORDER); ms = [o for o in out.values() if o.type == 'MESH']
wheels = tris([o for o in ms if o.name.startswith('Wheel')]) if lod == 0 else 0
if lod or tris(ms) > GOAL[0]: decimate([o for o in ms if lod or not o.name.startswith('Wheel')], GOAL[lod] - wheels)
if 'look' in a:
    i = a.index('look'); pre, views = a[i + 1], a[i + 2].split(','); smp = int(a[i + 3]) if len(a) > i + 3 else 40; wd = int(a[i + 4]) if len(a) > i + 4 else 1280; bake(ms) if 'ao' in a else None
    VW = {'side': (90, 3, 4.5), 'left': (-90, 3, 4.5), 'q': (40, 11, 4.4), 'rq': (142, 14, 4.4), 'lq': (-40, 12, 4.4), 'lrq': (-140, 13, 4.4), 'front': (0, 6, 4.4), 'rear': (180, 8, 4.4), 'top': (150, 55, 4.4),
          'zf': (62, 8, 1.75, (0, .60, .50)), 'zc': (180, 38, 1.35, (0, .36, .95)), 'zl': (32, 8, 1.35, (0, .52, .86)), 'ze': (90, 5, 1.65, (0, .08, .46)), 'zel': (-78, 7, 1.65, (0, .08, .46)), 'zr': (125, 10, 1.75, (0, -.62, .52)), 'zt': (118, 34, 1.75, (0, -.12, .82)), 'zs': (150, 22, 1.7, (0, -.60, .76)), 'zp': (90, 6, 1.4, (0, -.28, .50)), 'zb': (180, 6, 1.5, (0, -.80, .62)), 'lo': (90, -4, 1.6, (0, .1, .3))}
    p = studio((wd, int(wd * .67)), smp)
    for v in views: k = VW[v]; shot(p, f'{pre}_{v}.png', k[0], k[1], k[2], k[3] if len(k) > 3 else B.CENTRE)
    print('DONE look %.0fs' % (time.time() - T0)); sys.stdout.flush(); os._exit(0)
if not draft: bake(ms); print('BAKED %.0fs' % (time.time() - T0))
if lod:
    for im in bpy.data.images:
        if im.size[0] >= 256: im.scale(im.size[0] // 4, im.size[1] // 4); im.pack()
if lod == 2:
    for m in bpy.data.materials:
        for n in [n for n in m.node_tree.nodes if n.type in ('TEX_IMAGE', 'NORMAL_MAP', 'SEPARATE_COLOR')]: m.node_tree.nodes.remove(n)
D = os.path.join(ROOT, 'tools', 'modeling', 'cache') if draft else os.path.join(ROOT, 'assets', 'models', 'bikes')
export(f'{D}/{B.NAME}' + (f'_lod{lod}' if lod else '') + '.glb', list(out.values()))
print('DONE', lod, {o.name: tris([o]) for o in ms}, tris(ms), 'materials', len({s.material.name for o in ms for s in o.material_slots if s.material}), 'surfaces', sum(len(o.material_slots) for o in ms), '%.0fs' % (time.time() - T0))
