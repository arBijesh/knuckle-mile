"""Makes the number plate of a finished bike model empty, so that the game can put each rider's own number on it.
  /Applications/Blender.app/Contents/Resources/5.3/python/bin/python3.13 tools/modeling/plates_tn.py [write] [dir=FOLDER] naked commuter ...
(any Python with numpy). Takes off the stamped letters and the two bolts, makes the panel and its frame 200 x 100 mm like the plates of
Indian two-wheelers, on all three detail levels, and prints the line for PLACES in scripts/data/number_plates.gd. The plate is found
by itself: the largest rearward piece of the material "plate". Without write it changes nothing. Running it again does no harm.
Works on the GLB, every other point stays as it was. Afterwards: godot --import. With check it fails if any letters are left."""
import json, os, struct, sys
import numpy as np
DIR = os.path.join(os.path.dirname(os.path.abspath(__file__)), '../../assets/models/bikes')
SIZE = (.200, .100)
KIND = {5126: '<f4', 5125: '<u4', 5123: '<u2', 5121: 'u1'}; WIDE = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3, 'VEC4': 4}


class Glb:
    def __init__(s, path):
        d = open(path, 'rb').read(); n = struct.unpack('<I', d[12:16])[0]; s.path = path; s.j = json.loads(d[20:20 + n]); s.bin = d[28 + n:]; s.new = {}
        s.users = {}
        for a in s.j['accessors']: s.users[a['bufferView']] = s.users.get(a['bufferView'], 0) + 1
    def acc(s, i):
        a = s.j['accessors'][i]; v = s.j['bufferViews'][a['bufferView']]; k = WIDE[a['type']]; assert 'byteStride' not in v
        if a['bufferView'] in s.new: return np.frombuffer(s.new[a['bufferView']], KIND[a['componentType']]).reshape(-1, k).copy()
        return np.frombuffer(s.bin, KIND[a['componentType']], a['count'] * k, v.get('byteOffset', 0) + a.get('byteOffset', 0)).reshape(-1, k).copy()
    def put(s, i, arr):
        a = s.j['accessors'][i]; assert s.users[a['bufferView']] == 1 and not a.get('byteOffset', 0)
        arr = arr.astype(KIND[a['componentType']]); s.new[a['bufferView']] = arr.tobytes(); a['count'] = len(arr)
        if 'min' in a: a['min'] = arr.min(0).tolist(); a['max'] = arr.max(0).tolist()
    def save(s):
        out = bytearray()
        for i, v in enumerate(s.j['bufferViews']):
            at = v.get('byteOffset', 0); part = s.new[i] if i in s.new else s.bin[at:at + v['byteLength']]; out += b'\0' * (-len(out) % 4); v['byteOffset'] = len(out); v['byteLength'] = len(part); out += part
        out += b'\0' * (-len(out) % 4); s.j['buffers'][0]['byteLength'] = len(out); js = json.dumps(s.j, separators=(',', ':')).encode(); js += b' ' * (-len(js) % 4); tmp = s.path + '.part'
        with open(tmp, 'wb') as f: f.write(struct.pack('<4sII', b'glTF', 2, 28 + len(js) + len(out)) + struct.pack('<I4s', len(js), b'JSON') + js + struct.pack('<I4s', len(out), b'BIN\0') + out)
        os.replace(tmp, s.path)


def pieces(P, I):
    """number of the loose piece each triangle belongs to"""
    w = np.unique(np.round(P, 4), axis=0, return_inverse=True)[1].reshape(-1)[I]; par = np.arange(w.max() + 1)
    while True:
        new = par.copy(); lo = par[w].min(1)
        for c in range(3): np.minimum.at(new, w[:, c], lo)
        new = new[new]
        if (new == par).all(): return par[w[:, 0]]
        par = new


def empty(path, write):
    """returns part, middle, facing, letters taken off, panel size before"""
    g = Glb(path); all_ = []
    for node in g.j['nodes']:
        if 'mesh' not in node or node['name'] not in ('Body', 'Swing'): continue
        assert not {'rotation', 'scale', 'matrix'} & set(node); up = [n for n in g.j['nodes'] if g.j['nodes'].index(node) in n.get('children', [])]; assert not up or 'translation' not in up[0]
        T = np.array(node.get('translation', (0, 0, 0)))
        for q in g.j['meshes'][node['mesh']]['primitives']:
            P = g.acc(q['attributes']['POSITION']) + T; I = g.acc(q['indices']).reshape(-1, 3).astype(int); C = pieces(P, I); m = g.j['materials'][q['material']]['name']
            for c in np.unique(C): t = I[C == c]; X = P[np.unique(t)]; all_.append((node['name'], q, m, t, X, P[t]))
    best = max((a for a in all_ if a[2] == 'plate' and a[4][:, 2].mean() > .7), key=lambda a: np.prod(np.ptp(a[4], 0)[:2])); part = best[0]
    t = best[5]; cr = np.cross(t[:, 1] - t[:, 0], t[:, 2] - t[:, 0]); n = cr[np.argmax(np.linalg.norm(cr, axis=1))]; n = n / np.linalg.norm(n) * np.sign(n[2])
    if abs(n[0]) < .01: n[0] = 0; n /= np.linalg.norm(n)
    F = np.stack([np.cross((0, 1, 0), n) / np.linalg.norm(np.cross((0, 1, 0), n)), np.zeros(3), n]); F[1] = np.cross(F[2], F[0])     # right, up, out
    A = best[4] @ F.T; lo, hi = A.min(0), A.max(0); o = np.array([(lo[0] + hi[0]) / 2, (lo[1] + hi[1]) / 2, hi[2]]); size = (hi - lo)[:2]; grow = np.array([SIZE[0] / size[0], SIZE[1] / size[1], 1.])
    drop, move = {}, {}; gone = 0
    for name, q, m, tri, X, _ in all_:
        B = X @ F.T - o; l, h = B.min(0), B.max(0); key = (name, id(q))
        inside = (abs(np.stack([l, h])[:, :2]) < size * .5 + .001).all()
        if m in ('plastic', 'metal', 'paint_primary') and inside and l[2] > -.0016 and .0003 < h[2] < .006: drop.setdefault(key, (name, q, []))[2].append(tri); gone += len(tri)
        elif (m == 'plate' and inside and l[2] > -.006) or (m == 'plastic' and l[2] > -.010 and h[2] < 0 and (abs(np.stack([l, h])[:, :2]) < size * .5 + .006).all() and h[0] - l[0] > size[0]): move.setdefault(key, (name, q, []))[2].append(tri)
    changed = gone > 0 or abs(grow - 1).max() > .012
    if write and changed:
        for name, q, tris in move.values():
            i = q['attributes']['POSITION']; P = g.acc(i); T = np.array(next(x for x in g.j['nodes'] if x['name'] == name).get('translation', (0, 0, 0))); u = np.unique(np.concatenate(tris)); B = (P[u] + T) @ F.T - o; P[u] = (B * grow + o) @ F - T; g.put(i, P)
        for name, q, tris in drop.values():
            I = g.acc(q['indices']).reshape(-1, 3); bad = {tuple(t) for t in np.concatenate(tris).tolist()}; keep = np.array([t for t in I.tolist() if tuple(t) not in bad])
            if not len(keep): next(m for m in g.j['meshes'] if q in m['primitives'])['primitives'].remove(q); continue       # the letters were all it held
            used, back = np.unique(keep, return_inverse=True)
            for i in q['attributes'].values(): g.put(i, g.acc(i)[used])
            g.put(q['indices'], back.reshape(-1, 1))
        g.save()
    return part, F.T @ o, n, gone, size


if __name__ == '__main__':
    args = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else sys.argv[1:]; write = 'write' in args; bad = 0
    for a in args:
        if a.startswith('dir='): DIR = a[4:]
    names = [a for a in args if a not in ('write', 'check') and '=' not in a] or sorted(f[3:-4] for f in os.listdir(DIR) if f.startswith('km_') and f.endswith('.glb') and 'lod' not in f)
    for b in names:
        for tail in ('', '_lod1', '_lod2'):
            path = os.path.join(DIR, 'km_%s%s.glb' % (b, tail))
            if not os.path.exists(path): continue
            part, at, n, gone, size = empty(path, write); print('km_%s%s: %d triangles of letters and bolts %s, panel was %.0f x %.0f mm' % (b, tail, gone, 'gone' if write else 'found', size[0] * 1000, size[1] * 1000))
            bad += gone if 'check' in args else 0
            if tail == '': line = '\t"km_%s": ["%s", Vector3(%.1f, %.4f, %.4f), Vector3(%.1f, %.4f, %.4f), Vector2(%.3f, %.3f)],' % (b, part, abs(round(at[0], 3)), at[1], at[2], abs(round(n[0], 2)), n[1], n[2], *SIZE)
        print(line)
    if bad: sys.exit('%d triangles of letters left' % bad)
