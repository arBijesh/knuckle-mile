"""km_suzhal, one detail level per run so that no job is long.
  blender -b --factory-startup --python-exit-code 1 -P build_suzhal.py -- <0|1|2> [draft]
  ... -- <lod> look <prefix> <look> <views> [samples] [width]     quick pictures straight from the parts, nothing is written
draft skips the shadow baking and writes to tools/modeling/cache. Same steps as build_bike.py, on the CPU with 4 threads."""
import sys, os, time, collections; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); sys.dont_write_bytecode = True
import kmlib; sys.stdout.reconfigure(line_buffering=True)
def cpu(samples=64):
    s = bpy.context.scene; s.render.engine = 'CYCLES'; s.cycles.device = 'CPU'; s.render.threads_mode = 'FIXED'; s.render.threads = 4; s.cycles.samples = samples
def weather(o):
    """a looked-after road bike: cool metals, a little dust low down, heat colours on the headers"""
    me = o.data; m = me.materials[0].name; n = len(me.loops); vi = np.empty(n, int); me.loops.foreach_get('vertex_index', vi); co = np.empty(len(me.vertices) * 3); me.vertices.foreach_get('co', co); co = co.reshape(-1, 3)
    T0 = {'metal_dark': (.20, .205, .215), 'plastic': (.11, .112, .116), 'rubber': (.19, .19, .195)}; t = np.array(tuple(o.get('tint', (0, 0, 0))), float); t = np.array(T0.get(m, (1, 1, 1))) if t.sum() == 0 or m in ('plastic', 'rubber') and max(t) > .3 else t
    c = np.tile(t, (len(co), 1)); z = co[:, 2]; gr = np.clip(.5 + .45 * kmlib._n3(co, .9, 41) + .25 * kmlib._n3(co, 5, 42), 0, 1)
    if m in ('metal_dark', 'plastic', 'rubber'): d = (np.clip((.50 - z) / .5, 0, 1) ** 1.4 * .20 * gr)[:, None]; c = c * (1 - d) + np.array((.62, .57, .50)) * d
    elif m in ('metal', 'paint_primary', 'paint_secondary'): d = (np.clip((.45 - z) / .5, 0, 1) * .22 * gr)[:, None]; c = c * (1 - d) + c * np.array((.50, .44, .37)) * d
    if o.get('heat'): h = np.clip((z - .14) / .42 + .10 * kmlib._n3(co, 1.5, 43), 0, 1); c = np.stack([np.interp(h, (0, .30, .55, .75, .9, 1), a) for a in ((.80, .84, .80, .62, .46, .40), (.77, .76, .62, .48, .46, .40), (.74, .62, .42, .44, .58, .42))], 1)
    a = np.ones((n, 4), np.float32); a[:, :3] = np.clip(c, 0, 1)[vi]; me.color_attributes['AO'].data.foreach_set('color', a.ravel())
kmlib.cycles = cpu; kmlib.weather = weather
from kmlib import *
import bike_suzhal as B
a = sys.argv[sys.argv.index('--') + 1:]; lod = int(a[0]); draft = 'draft' in a; T0 = time.time()
ORDER = ['Body', 'Fork', 'WheelF', 'WheelR', 'LightHead', 'LightBrake', 'Slider', 'Swing']; GOAL = (149000, 40000, 8000)
# share of triangles each kind of part keeps at the near level: round hardware loses hidden rings first, lettering and covers lose none
KEEP = dict(tube=.5, tank=.85, frame=.5, header=.6, seat=.6, grip=.45, peg=.4, box=.55, carrier=.5, sprocket=.6, yoke=.4, barrel=.35, spine=.5, foot=.4, flange=.3, hanger=.4, spring=.6, shroud=.8, horn=.5, lever=.5, plate=.4, caliper=.5,
            deflector=.4, mudguard=.7, hugger=.6, muffler=.6, collector=.6, heelguard=.4, duct=.35, swingarm=.8, badge=.5, mirror=.6, dash=.5, rim=.7, spoke=.75, cover=.8, lathe=.8, tape=.6, reservoir=.6, bar=.7)
KEEP.update({'pivot plate': .4, 'tail side': .7, 'side cover': .5, 'engine mount': .4, 'shroud low': .8, 'cal bracket': .4, 'axle block': .4, 'fender liner': .5, 'tail cap': .6, 'heat shield': .5, 'fender stay': .4, 'clutch case': .5, 'case low': .5, 'case up': .5,
             'generator case': .5, 'cowl stripe': .4, 'knee pad': .5, 'lamp arm': .4, 'nose cowl': .8, 'cam chain side': .5, 'sprocket cover': .5, 'chain guard': .5})
reset(); textures(); COLORS.update(B.COL); tyre_mat(B.TREAD); piv = B.build(lod < 2, lod == 0)        # the far level is one piece with the frame, as on the other bikes
if lod == 0:        # boxes for bike_damage.gd PIECES, in the frame of the node the piece hangs on (Godot axes)
    for nm, grp in (('mirror', 'Fork'), ('mirror glass', 'Fork'), ('indicator', 'Fork'), ('indicator', 'Body'), ('shroud', 'Body'), ('shroud low', 'Body'), ('tail side', 'Body'), ('plate', 'Body')):
        P = [piv[grp][0].inverted() @ v.co for o in parts if o['group'] == grp and o.name.split('.')[0].replace('_m', '') == nm and o.data.materials[0].name != 'metal' for v in o.data.vertices]; P = [V((abs(p.x), p.z, -p.y)) for p in P]
        if P: print('BOX', grp, nm, [round(min(p[i] for p in P), 3) for i in range(3)], [round(max(p[i] for p in P), 3) for i in range(3)])
for o in list(parts):
    if o['lod'] < lod or o.get('lodmin', 0) > lod: parts.remove(o); bpy.data.objects.remove(o)
c = collections.Counter()
for o in parts: c[o['group'][:6] + ':' + o.name.split('.')[0]] += tris([o])
print('TOP', c.most_common(120 if 'count' in a else 30))
if 'count' in a: sys.exit(0)
print(end=''); print('RAW', tris(parts), 'built %.0fs' % (time.time() - T0))
if lod == 0 and tris(parts) > GOAL[0]:
    S = [(o, KEEP[k]) for o in parts for k in [o.name.split('.')[0].removesuffix('_m')] if k in KEEP]; fixed = tris(parts) - tris([o for o, _ in S]); f = min(1.2, (GOAL[0] - 300 - fixed) / sum(tris([o]) * k for o, k in S))
    for o, k in S:
        if k * f < .97: m = o.modifiers.new('d', 'DECIMATE'); m.ratio = k * f; m.use_collapse_triangulate = True; apply_mods(o)
    print('HARD fixed', fixed, 'factor %.2f' % f, 'total', tris(parts))
out = assemble(piv, ORDER); ms = [o for o in out.values() if o.type == 'MESH']
if 'look' in a:
    import runpy; print('ASSEMBLED %.0fs' % (time.time() - T0)); sys.argv = ['blender', '--', 'here', *a[a.index('look') + 1:]]
    runpy.run_path(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'shots_suzhal.py')); print('DONE look %.0fs' % (time.time() - T0)); sys.stdout.flush(); os._exit(0)
wheels = tris([o for o in ms if o.name.startswith('Wheel')]) if lod == 0 else 0
decimate([o for o in ms if lod or not o.name.startswith('Wheel')], GOAL[lod] - wheels)
if not draft: bake_ao(ms); print('BAKED %.0fs' % (time.time() - T0))
if lod:
    for im in bpy.data.images:
        if im.size[0] >= 256: im.scale(im.size[0] // 4, im.size[1] // 4); im.pack()
if lod == 2:
    for m in bpy.data.materials:
        for n in [n for n in m.node_tree.nodes if n.type in ('TEX_IMAGE', 'NORMAL_MAP', 'SEPARATE_COLOR')]: m.node_tree.nodes.remove(n)
D = os.path.join(ROOT, 'tools', 'modeling', 'cache') if draft else os.path.join(ROOT, 'assets', 'models', 'bikes')
export(f'{D}/{B.NAME}' + (f'_lod{lod}' if lod else '') + '.glb', list(out.values()))
print('DONE', lod, {o.name: tris([o]) for o in ms}, tris(ms), 'materials', len({s.material.name for o in ms for s in o.material_slots if s.material}), 'surfaces', sum(len(o.material_slots) for o in ms), '%.0fs' % (time.time() - T0))
