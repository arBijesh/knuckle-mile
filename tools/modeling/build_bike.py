"""blender -b -P build_bike.py -- <sport|naked|cruiser> <quick|final> [view ...]"""
import sys, os, importlib, time; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); sys.dont_write_bytecode = True
from kmlib import *
a = sys.argv[sys.argv.index('--') + 1:]; kind, mode = a[0], a[1]; tag = a[2] if len(a) > 2 else 'wip'; views = a[3].split(',') if len(a) > 3 else ['q', 'side']
B = importlib.import_module('bike_' + kind); ORDER = ['Body', 'Fork', 'WheelF', 'WheelR', 'LightHead', 'LightBrake']; T0 = time.time()
VW = {'q': (38, 10, 4.4), 'side': (90, 3, 4.6), 'left': (-90, 3, 4.6), 'rq': (142, 14, 4.4), 'front': (0, 6, 4.4), 'rear': (180, 8, 4.4), 'lq': (-40, 12, 4.4), 'top': (120, 50, 4.4),
      'zf': (55, 6, 1.7, (0, .62, .55)), 'zfr': (35, 12, 1.6, (0, .5, .9)), 'ze': (90, 4, 1.7, (0, .05, .45)), 'zel': (-80, 6, 1.7, (0, .05, .45)), 'zr': (125, 10, 1.7, (0, -.62, .55)), 'zc': (180, 40, 1.5, (0, .30, 1.0))}
# SeatTop, right-hand tail lifting point (Blender axes)
MARK = {'naked': ((0, -.33, .838), (.105, -.62, .815)), 'sport': ((0, -.33, .846), (.105, -.66, .880)), 'cruiser': ((0, -.33, .689), (.125, -.80, .655)), 'adventure': ((0, -.29, .888), (.120, -.80, .905))}
SHELL = ('tank', 'tail', 'nose', 'cowl', 'belly', 'side cowl', 'screen', 'seat', 'grip', 'shroud', 'side panel', 'hugger', 'mudguard')
def make(lod):
    reset(); MATS.clear(); COLORS.clear(); COLORS.update(getattr(B, 'COL', {})); textures(); tyre_mat(getattr(B, 'TREAD', 'sport')); piv = B.build(); q = MARK[kind]; T = Matrix.Translation
    piv['SeatTop'] = (T(q[0]), None); piv['TailRail'] = (T((0, *q[1][1:])), None); piv['TailRailR'] = (T(q[1]), None); piv['TailRailL'] = (T((-q[1][0], *q[1][1:])), None)
    for o in list(parts):
        if o['lod'] < lod or o.get('lodmin', 0) > lod: parts.remove(o); bpy.data.objects.remove(o)
    if lod == 0:
        import collections; c = collections.Counter()
        for o in parts: c[o['group'][:6] + ':' + o.name.split('.')[0]] += tris([o])
        print('TOP', c.most_common(26))
    if lod == 0 and tris(parts) > 149000:      # save triangles on big smooth shells, never on discs and small hardware
        S = [o for o in parts if o.name.split('.')[0].replace('_m', '') in SHELL]; n = tris(S); keep = max(.42, 1 - (tris(parts) - 148500) / n)
        for o in S: m = o.modifiers.new('d', 'DECIMATE'); m.ratio = keep; m.use_collapse_triangulate = True; apply_mods(o)
        print('SHELLS', n, '->', tris(S), 'total', tris(parts))
    out = assemble(piv, ORDER); return out, [o for o in out.values() if o.type == 'MESH']
def render(out, samples=48):
    p = studio(samples=samples); C = getattr(B, 'CENTRE', (0, 0, .56)); d = os.path.join(ROOT, 'previews', 'models'); os.makedirs(d, exist_ok=True)
    for v in views: k = VW[v]; shot(p, f'{d}/{B.NAME}_{v}_{tag}.png', k[0], k[1], k[2] * (getattr(B, 'DIST', 1) if len(k) < 4 else 1), k[3] if len(k) > 3 else C)
out, ms = make(0); print('TRIS lod0', {o.name: tris([o]) for o in ms}, tris(ms)); print('BUILT', time.time() - T0)
if mode == 'quick': render(out)
else:
    D = os.path.join(ROOT, 'assets', 'models', 'bikes'); os.makedirs(D, exist_ok=True)
    for lod, tgt in ((0, 149000), (1, 40000), (2, 8000)):
        if lod: out, ms = make(lod)
        decimate([o for o in ms if lod or not o.name.startswith('Wheel')], tgt - (0 if lod else tris([o for o in ms if o.name.startswith('Wheel')]))); bake_ao(ms); print('FINAL', lod, {o.name: tris([o]) for o in ms}, tris(ms))
        if lod == 1:
            for im_ in bpy.data.images:
                if im_.size[0] >= 256: im_.scale(im_.size[0] // 4, im_.size[1] // 4); im_.pack()
        if lod == 2:      # far LOD: flat materials, no textures
            for m in bpy.data.materials:
                nt = m.node_tree
                for n in [n for n in nt.nodes if n.type in ('TEX_IMAGE', 'NORMAL_MAP', 'SEPARATE_COLOR')]: nt.nodes.remove(n)
        export(f'{D}/{B.NAME}' + ('' if lod == 0 else f'_lod{lod}') + '.glb', list(out.values()))
        if lod == 0: render(out, 96)
