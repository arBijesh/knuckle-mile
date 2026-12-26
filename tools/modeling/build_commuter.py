"""km_commuter, built in short steps so that no job blocks the shared lane.
  blender -b --factory-startup --python-exit-code 1 -P build_commuter.py -- <0|1|2> [draft]
draft skips the shadow baking and writes to tools/modeling/cache. Same finishing as build_bike.py, but on the CPU with 4 threads."""
import sys, os, time, collections; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); sys.dont_write_bytecode = True
import kmlib
def cpu(samples=64):
    s = bpy.context.scene; s.render.engine = 'CYCLES'; s.cycles.device = 'CPU'; s.render.threads_mode = 'FIXED'; s.render.threads = 4; s.cycles.samples = samples
kmlib.cycles = cpu
from kmlib import *
import bike_commuter as B
a = sys.argv[sys.argv.index('--') + 1:]; lod = int(a[0]); draft = 'draft' in a; T0 = time.time()
ORDER = ['Body', 'Fork', 'WheelF', 'WheelR', 'LightHead', 'LightBrake', 'Slider', 'Swing', 'Shock']; GOAL = (148200, 39900, 7400)
base = lambda o: o.name.split('.')[0].replace('_m', '')
FLAT = ('side cover', 'shoulder', 'number field', 'tank horn', 'tail cowl', 'tail stripe', 'pin', 'plate', 'seat end', 'text')
KEEP = ('shoulder', 'peg', 'text', 'tank', 'tank horn', 'pin', 'knee pad', 'side cover', 'number field', 'tail cowl', 'tail stripe', 'silencer', 'header', 'rim', 'tyre', 'spoke', 'cowl', 'horn', 'lens', 'lamp', 'seat', 'mudguard', 'rear guard', 'disc', 'fin', 'grab rail', 'guard', 'cam cover', 'sump guard', 'heat shield', 'right cover', 'left cover', 'cover boss', 'cam cap', 'valve cap', 'slider', 'fork cap', 'cap', 'shock', 'spring', 'reflector', 'plate', 'bar pad', 'lower leg', 'stanchion', 'dust seal', 'chain case', 'case', 'yoke', 'swingarm', 'bar', 'clock pod', 'bezel', 'mirror', 'mirror glass', 'saree guard', 'tail lamp', 'carburettor', 'bolt', 'nut')
reset(); textures(); COLORS.update(B.COL); tyre_mat(B.TREAD); piv = B.build(lod < 2)        # the far level is one piece with the frame, as on the other bikes
for o in list(parts):
    if o['lod'] < lod or o.get('lodmin', 0) > lod: parts.remove(o); bpy.data.objects.remove(o)
c = collections.Counter()
for o in parts: c[o['group'][:6] + ':' + o.name.split('.')[0]] += tris([o])
print('TOP', c.most_common(200 if "count" in a else 46)); print('RAW', tris(parts), 'built %.0fs' % (time.time() - T0))
if lod == 0 and tris(parts) > GOAL[0]:      # thin out small hardware only; big smooth surfaces stay as drawn
    S = [o for o in parts if base(o) not in KEEP and tris([o]) > 60]; n = tris(S); keep = 1 - (tris(parts) - GOAL[0] + 300) / n
    for o in S: m = o.modifiers.new('d', 'DECIMATE'); m.ratio = keep; m.use_collapse_triangulate = True; apply_mods(o)
    print('SMALL', n, 'x %.2f' % keep, 'total', tris(parts))
if lod and tris(parts) > GOAL[lod]:         # far levels: painted flat shapes keep more of their outline than the rest
    FAR = [o for o in parts if o.name.startswith('far ')]; F = [o for o in parts if base(o) in FLAT + (('right cover', 'left cover', 'cover boss') if lod == 1 else ())]; R = [o for o in parts if o not in F and o not in FAR]; kf = {1: .45, 2: .16}[lod]; keep = (GOAL[lod] - (100, 500)[lod - 1] - tris(FAR) - tris(F) * kf) / tris(R)
    for L, k in ((F, kf), (R, keep)):
        for o in L:
            if tris([o]) > 24: m = o.modifiers.new('d', 'DECIMATE'); m.ratio = max(k, 16 / tris([o])); m.use_collapse_triangulate = True; apply_mods(o)
    print('SMALL far level', 'flat', tris(F), 'rest', tris(R), 'x %.2f' % keep, 'sum', tris(parts))
out = assemble(piv, ORDER); ms = [o for o in out.values() if o.type == 'MESH']
wheels = tris([o for o in ms if o.name.startswith('Wheel')]) if lod == 0 else 0
decimate([o for o in ms if lod or not o.name.startswith('Wheel')], GOAL[lod] - wheels) if lod or tris(ms) > GOAL[0] else None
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
