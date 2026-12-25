"""Cuts the parts that move with the wheels out of the finished km_* bikes, so that the suspension can be seen working:
  Slider  (under Fork)  fork bottoms, axle, brake calipers, front mudguard: slides up and down the fork legs
  Swing   (root)        swingarm, chain, rear caliper, hugger: turns about the swingarm bolt
  Shock   (root)        only where the springs show (cruiser): origin at the top mount, +Y along the spring
Run once on fresh files, near and _lod1 (at _lod2 distance nobody sees it), then godot --import:
  /Applications/Blender.app/Contents/Resources/*/python/bin/python3.* tools/modeling/split_sprung.py"""
import json, math, os, struct, sys
import numpy as np
D = os.path.join(os.path.dirname(os.path.abspath(__file__)), '../../assets/models/bikes/')
CT = {5121: 'u1', 5123: '<u2', 5125: '<u4', 5126: '<f4'}
NC = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3, 'VEC4': 4}
# low: parts wholly below this height in the fork's own frame slide. pivot: swingarm bolt (y, z). top: highest swingarm part.
BIKES = {
    'km_sport': dict(low=-.28, pivot=(.440, .165), top=.485, x=.152, z=.16, hugger=(.45, .66, .40, .80)),
    'km_naked': dict(low=-.28, pivot=(.440, .165), top=.485, x=.152, z=.16, hugger=(.44, .66, .41, .81)),
    'km_adventure': dict(low=-.30, pivot=(.500, .165), top=.545, x=.152, z=.16, hugger=(.50, .74, .57, 1.13)),
    'km_cruiser': dict(low=-.275, pivot=(.325, .370), top=.480, x=.168, z=.36, hugger=None,
                       shock=((.640, .690), (.345, .775)), shock_box=(.112, .188, .32, .67, .65, .81)),
}

def parts_of(P, I):
    u, inv = np.unique(np.round(P, 4), axis=0, return_inverse=True); T = inv.ravel()[I.reshape(-1, 3)]
    lab = np.arange(len(u))
    while True:
        new = lab.copy(); m = lab[T].min(1)
        for k in range(3): np.minimum.at(new, T[:, k], m)
        new = new[new]
        if (new == lab).all(): break
        lab = new
    L = lab[T[:, 0]]
    for l in np.unique(L):
        q = u[np.unique(T[L == l])]
        yield np.where(L == l)[0], q.min(0), q.max(0)

def where(c, node, mat, lo, hi, tris):
    if node == 'Fork':
        return 'Slider' if hi[1] <= c['low'] or (mat == 'rubber' and lo[1] < -.38) else 'Fork'
    X = max(abs(lo[0]), abs(hi[0]))
    if 'shock' in c:
        a = c['shock_box']
        if X <= a[1] and min(abs(lo[0]), abs(hi[0])) >= a[0] and lo[1] >= a[2] and hi[1] <= a[3] and lo[2] >= a[4] and hi[2] <= a[5]: return 'Shock'
    if X <= c['x'] and lo[1] >= .19 and hi[1] <= c['top'] and lo[2] >= c['z'] and hi[2] >= .317: return 'Swing'
    if -.108 <= lo[0] and hi[0] <= -.080 and (hi[2] - lo[2] < .04 or hi[2] > .6): return 'Swing'       # chain and its guard
    if c['hugger'] and mat == 'plastic' and X <= .102:
        a = c['hugger']
        if lo[1] >= a[0] and hi[1] <= a[1] and lo[2] >= a[2] and hi[2] <= a[3]: return 'Swing'
    return 'Body'

def split(name, level):
    path = D + name + level + '.glb'; c = BIKES[name]; b = open(path, 'rb').read()
    n = struct.unpack('<I', b[12:16])[0]; g = json.loads(b[20:20 + n]); raw = b[28 + n:]
    names = [x.get('name') for x in g['nodes']]
    if 'Slider' in names: print(path, 'already split'); return
    def read(i):
        a = g['accessors'][i]; v = g['bufferViews'][a['bufferView']]; k = NC[a['type']]; t = np.dtype(CT[a['componentType']])
        assert 'sparse' not in a and v.get('byteStride', t.itemsize * k) == t.itemsize * k
        return np.frombuffer(raw, t, a['count'] * k, v.get('byteOffset', 0) + a.get('byteOffset', 0)).reshape(-1, k), a
    out = bytearray(); views = []; accs = []
    def put(data, target=None):
        while len(out) % 4: out.append(0)
        views.append({'buffer': 0, 'byteOffset': len(out), 'byteLength': len(data)}); out.extend(data)
        if target: views[-1]['target'] = target
        return len(views) - 1
    def emit(arr, a, target):
        d = {k: v for k, v in a.items() if k not in ('bufferView', 'byteOffset', 'min', 'max', 'count')}; d['count'] = len(arr); d['bufferView'] = put(arr.tobytes(), target)
        if 'min' in a: d['min'] = arr.min(0).tolist(); d['max'] = arr.max(0).tolist()
        accs.append(d); return len(accs) - 1
    for im in g.get('images', []):
        v = g['bufferViews'][im['bufferView']]; o = v.get('byteOffset', 0); im['bufferView'] = put(raw[o:o + v['byteLength']])
    top, bot = c.get('shock', ((0, 0), (0, 0))); phi = -math.asin((bot[1] - top[1]) / math.dist(top, bot)) if 'shock' in c else 0.
    made = {}; count = {}
    node_of = {x['mesh']: x['name'] for x in g['nodes'] if 'mesh' in x}
    for mi, m in enumerate(g['meshes']):
        node = node_of.get(mi); keep = []
        for p in m['primitives']:
            A = {k: read(i) for k, i in p['attributes'].items()}; I, ia = read(p['indices']); I = I.ravel(); P = A['POSITION'][0]; mat = g['materials'][p['material']]['name']
            groups = {node: np.ones(len(I) // 3, bool)}; bend = np.zeros(len(P))
            if node in ('Fork', 'Body') and level != '_lod2':
                for tri, lo, hi in parts_of(P, I):
                    to = where(c, node, mat, lo, hi, len(tri))
                    vs = np.unique(I.reshape(-1, 3)[tri])
                    if node == 'Fork' and mat == 'chrome' and hi[1] - lo[1] > .1:     # the tubes reach further into each other than was drawn
                        if to == 'Slider': bend[vs] = np.where(P[vs, 1] > (lo[1] + hi[1]) / 2, .07, 0)
                        elif lo[1] < -.25: bend[vs] = np.where(P[vs, 1] < (lo[1] + hi[1]) / 2, -.09, 0)
                    if to != node:
                        groups[node][tri] = False; groups.setdefault(to, np.zeros(len(I) // 3, bool))[tri] = True
            for to, sel in groups.items():
                if not sel.any(): continue
                J = I.reshape(-1, 3)[sel].ravel(); used, idx = np.unique(J, return_inverse=True); q = dict(p); q['attributes'] = {}
                for k, (v, a) in A.items():
                    w = v[used].copy()
                    if k == 'POSITION':
                        w[:, 1] += bend[used]
                        if to == 'Swing': w -= np.array([0, *c['pivot']], '<f4')
                        if to == 'Shock': w -= np.array([0, *top], '<f4')
                    if to == 'Shock' and k in ('POSITION', 'NORMAL', 'TANGENT'):
                        y, z = w[:, 1].copy(), w[:, 2].copy(); cs, sn = math.cos(phi), math.sin(phi); w[:, 1] = y * cs + z * sn; w[:, 2] = -y * sn + z * cs
                    q['attributes'][k] = emit(w, a, 34962)
                q['indices'] = emit(idx.ravel().astype(CT[ia['componentType']]).reshape(-1, 1), ia, 34963)
                if 'min' in accs[-1]: accs[-1]['min'] = [int(idx.min())]; accs[-1]['max'] = [int(idx.max())]
                (keep if to == node else made.setdefault(to, [])).append(q); count[to] = count.get(to, 0) + int(sel.sum())
        m['primitives'] = keep
    fork = g['nodes'][names.index('Fork')]
    for to, prims in made.items():
        g['meshes'].append({'name': to, 'primitives': prims}); d = {'name': to, 'mesh': len(g['meshes']) - 1}; i = len(g['nodes']); g['nodes'].append(d)
        if to == 'Swing': d['translation'] = [0, *c['pivot']]
        if to == 'Shock': d['translation'] = [0, *top]; d['rotation'] = [math.sin(phi / 2), 0, 0, math.cos(phi / 2)]
        if to == 'Slider': fork.setdefault('children', []).append(i)
        else:
            body = names.index('Body'); par = [x for x in g['nodes'] if body in x.get('children', [])]
            (par[0]['children'] if par else g['scenes'][g.get('scene', 0)]['nodes']).append(i)
    g['accessors'] = accs; g['bufferViews'] = views
    while len(out) % 4: out.append(0)
    g['buffers'] = [{'byteLength': len(out)}]; j = json.dumps(g, separators=(',', ':')).encode(); j += b' ' * (-len(j) % 4)
    open(path, 'wb').write(struct.pack('<4sII', b'glTF', 2, 28 + len(j) + len(out)) + struct.pack('<I4s', len(j), b'JSON') + j + struct.pack('<I4s', len(out), b'BIN\0') + out)
    print(name + level, count, {k: len(v) for k, v in made.items()}, len(b), '->', 28 + len(j) + len(out))

for bike in BIKES:
    for level in ('', '_lod1'): split(bike, level)
