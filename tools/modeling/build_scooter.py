"""km_scooter, one detail level per run so that no job is long.
  blender -b --factory-startup --python-exit-code 1 -P build_scooter.py -- <0|1|2> [draft]
  ... -- <lod> look <folder> <view,view,...> [samples] [width]     pictures straight from the parts, nothing else is written
  ... -- <lod> count                                               triangles per kind of part, boxes for bike_damage.gd
draft skips the shadow baking and writes to tools/modeling/cache. Same finishing as build_classic.py, on the CPU with 4 threads."""
import sys, os, time, collections; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); sys.dont_write_bytecode = True
import kmlib; sys.stdout.reconfigure(line_buffering=True)
def cpu(samples=64):
    s = bpy.context.scene; s.render.engine = 'CYCLES'; s.cycles.device = 'CPU'; s.render.threads_mode = 'FIXED'; s.render.threads = 4; s.cycles.samples = samples; s.cycles.use_denoising = True
def weather(o):
    """a well kept scooter: clean paint, dust on the dark parts low down, heat colours on the pipe"""
    me = o.data; m = me.materials[0].name; n = len(me.loops); vi = np.empty(n, int); me.loops.foreach_get('vertex_index', vi); co = np.empty(len(me.vertices) * 3); me.vertices.foreach_get('co', co); co = co.reshape(-1, 3)
    T0 = {'metal_dark': (.20, .20, .205), 'plastic': (.12, .12, .122), 'rubber': (.17, .17, .175)}; t = np.array(tuple(o.get('tint', (0, 0, 0))), float); t = np.array(T0.get(m, (1, 1, 1))) if t.sum() == 0 or m in ('plastic', 'rubber') and max(t) > .3 or m not in T0 else t
    c = np.tile(t, (len(co), 1)); z = co[:, 2]; gr = np.clip(.5 + .45 * kmlib._n3(co, .9, 41) + .25 * kmlib._n3(co, 5, 42), 0, 1)
    if m in T0: d = (np.clip((.46 - z) / .46, 0, 1) ** 1.3 * .22 * gr)[:, None]; c = c * (1 - d) + np.array((.62, .56, .48)) * d
    elif m in ('metal', 'paint_primary', 'paint_secondary'): d = (np.clip((.34 - z) / .34, 0, 1) ** 1.3 * .20 * gr)[:, None]; c = c * (1 - d) + c * np.array((.52, .45, .37)) * d
    if o.get('heat'): h = np.clip((z - .20) / .34 + .08 * kmlib._n3(co, 1.5, 43), 0, 1); c = np.stack([np.interp(h, (0, .30, .55, .75, .9, 1), a) for a in ((.80, .84, .80, .62, .46, .40), (.77, .76, .62, .48, .46, .40), (.74, .62, .42, .44, .58, .42))], 1)
    a = np.ones((n, 4), np.float32); a[:, :3] = np.clip(c, 0, 1)[vi]; me.color_attributes['AO'].data.foreach_set('color', a.ravel())
kmlib.cycles = cpu; kmlib.weather = weather
from kmlib import *
import bike_scooter as B
a = sys.argv[sys.argv.index('--') + 1:]; lod = int(a[0]); draft = 'draft' in a; T0 = time.time()
ORDER = ['Body', 'Fork', 'WheelF', 'WheelR', 'LightHead', 'LightBrake', 'Slider', 'Swing', 'Shock']; GOAL = (147500, 39900, 7450)
VIEWS = {'left': (270, 3, 5.2, (0, -.03, .60), 78), 'right': (90, 3, 5.2, (0, -.03, .60), 78), 'front34': (38, 12, 4.4, (0, 0, .60), 72), 'back34': (212, 14, 4.4, (0, -.1, .60), 72), 'front34r': (322, 10, 4.2, (0, 0, .52), 75), 'back34r': (148, 12, 4.2, (0, -.1, .52), 75), 'front': (0, 4, 4.6, (0, 0, .58), 85), 'back': (180, 8, 4.6, (0, 0, .55), 85),
         'head': (42, 16, 2.0, (0, .33, .86), 75), 'dash': (180, 42, 1.7, (0, .28, .92), 60), 'cowl': (118, 12, 1.9, (.05, -.50, .46), 70), 'tail': (196, 14, 2.1, (0, -.85, .58), 75), 'engine': (112, -4, 1.7, (.10, -.50, .28), 70), 'board': (215, 38, 1.9, (0, .12, .38), 60), 'wheel': (292, 4, 1.7, (0, .62, .34), 70), 'low': (140, -12, 3.0, (0, -.2, .32), 70), 'chase': (180, 17, 4.6, (0, 0, .75), 60), 'top': (180, 80, 4.2, (0, -.1, .5), 70), 'forkr': (80, 3, 1.7, (0, .62, .34), 70), 'badge': (20, 6, 1.0, (.12, .36, .74), 70), 'dial': (180, 50, .55, (0, .22, 1.05), 60), 'disc': (270, 0, .8, (0, .665, .236), 70), 'seat': (60, 25, 1.7, (0, -.3, .74), 70), 'cowll': (250, 14, 1.9, (-.05, -.50, .50), 70)}
base = lambda o: o.name.split('.')[0].replace('_m', '')
FLAT = ('number disc', 'number ring', 'plate', 'seat end', 'comb', 'comb hole', 'band', 'spare cover', 'wheel disc')
KEEP = ('text', 'tread', 'tread rail', 'bar foot', 'bezel', 'clock pod', 'blinker', 'rear blinker', 'neck', 'mirror', 'mirror glass', 'hub cap', 'nut', 'cover bead', 'seat strip', 'shield bead', 'reflector', 'lamp', 'tail lamp', 'tail lamp rim', 'horn ring', 'screen', 'band', 'cowl', 'shield', 'shield inside', 'saddle', 'nose', 'mudguard', 'silencer', 'header', 'rim', 'tyre', 'lamp rim', 'lens', 'seat', 'disc', 'bar cover', 'crash bar', 'grab rail', 'spare cover', 'wheel disc', 'bar wing', 'number disc', 'number ring')
reset(); textures(); COLORS.update(B.COL); tyre_mat(B.TREAD); piv = B.build(lod < 2)        # the far level is one piece with the frame, as on the other bikes
for o in parts:       # the middle of every turned part is one point, or its shading shows a star
    if not o['uvd']: bm = bmesh.new(); bm.from_mesh(o.data); bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-6); bm.to_mesh(o.data); bm.free()
if 'bare' in a:       # look under the side panels
    for o in list(parts):
        if base(o) in ('cowl', 'cowl seam', 'comb', 'comb hole', 'band', 'catch') or base(o).startswith('number') and o.data.vertices[0].co.y < -.3 and o.data.vertices[0].co.y > -.6: parts.remove(o); bpy.data.objects.remove(o)
if 'count' in a and lod == 0:        # in the frame of the node the piece hangs on, Godot axes, right side
    for nm, grp in (('mirror', 'Fork'), ('mirror glass', 'Fork'), ('screen', 'Fork'), ('screen edge', 'Fork'), ('screen stay', 'Fork'), ('blinker', 'Body'), ('rear blinker', 'Body'), ('cowl', 'Body'), ('cowl seam', 'Body'), ('number disc', 'Body'), ('comb', 'Body'), ('band', 'Body'), ('catch', 'Body'), ('plate', 'Body'), ('plate frame', 'Body'), ('spare cover', 'Body'), ('crash bar', 'Body'), ('sleeve', 'Body')):
        by = {}
        for o in parts:
            if o['group'] == grp and base(o) == nm: by.setdefault(o.data.materials[0].name, []).extend(piv[grp][0].inverted() @ v.co for v in o.data.vertices)
        for m, P in by.items(): P = [V((abs(p.x), p.z, -p.y)) for p in P]; print('BOX', grp, nm, m, [round(min(p[i] for p in P), 3) for i in range(3)], [round(max(p[i] for p in P), 3) for i in range(3)])
for o in list(parts):
    if o['lod'] < lod or o.get('lodmin', 0) > lod: parts.remove(o); bpy.data.objects.remove(o)
c = collections.Counter()
for o in parts: c[o['group'][:6] + ':' + base(o)] += tris([o])
print('TOP', c.most_common(120 if 'count' in a else 40)); print('RAW', tris(parts), 'built %.0fs' % (time.time() - T0))
if 'count' in a: sys.stdout.flush(); os._exit(0)
if lod == 0 and tris(parts) > GOAL[0]:      # thin out small hardware only; big smooth surfaces stay as drawn
    S = [o for o in parts if base(o) not in KEEP and tris([o]) > 60]; n = tris(S); keep = 1 - (tris(parts) - GOAL[0] + 300) / n
    for o in S: m = o.modifiers.new('d', 'DECIMATE'); m.ratio = keep; m.use_collapse_triangulate = True; apply_mods(o)
    print('SMALL', n, 'x %.2f' % keep, 'total', tris(parts))
if lod and tris(parts) > GOAL[lod]:         # far levels: painted flat shapes keep more of their outline than the rest
    FAR = [o for o in parts if o.name.startswith('far ')]; F = [o for o in parts if base(o) in FLAT]; R = [o for o in parts if o not in F and o not in FAR]; kf = {1: .45, 2: .16}[lod]; keep = (GOAL[lod] - (100, 300)[lod - 1] - tris(FAR) - tris(F) * kf) / tris(R)
    for L, k in ((F, kf), (R, keep)):
        for o in L:
            if tris([o]) > 24: m = o.modifiers.new('d', 'DECIMATE'); m.ratio = max(k, 16 / tris([o])); m.use_collapse_triangulate = True; apply_mods(o)
    print('SMALL far level', 'flat', tris(F), 'rest', tris(R), 'x %.2f' % keep, 'sum', tris(parts))
out = assemble(piv, ORDER); ms = [o for o in out.values() if o.type == 'MESH']
if 'look' in a:
    i = a.index('look'); folder = a[i + 1]; os.makedirs(folder, exist_ok=True); num = a[i + 3:]; smp = int(num[0]) if num else 24; wd = int(num[1]) if len(num) > 1 else 1200
    st = studio((wd, int(wd * .67)), smp)
    for v in a[i + 2].split(','): shot(st, os.path.join(folder, v + '.png'), VIEWS[v][0], VIEWS[v][1], VIEWS[v][2], VIEWS[v][3], VIEWS[v][4]); print('SHOT', v, '%.0fs' % (time.time() - T0))
    sys.stdout.flush(); os._exit(0)
wheels = tris([o for o in ms if o.name.startswith('Wheel')]) if lod == 0 else 0
if lod or tris(ms) > GOAL[0]: decimate([o for o in ms if lod or not o.name.startswith('Wheel')], GOAL[lod] - wheels)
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
