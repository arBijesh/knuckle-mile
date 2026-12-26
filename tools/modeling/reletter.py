"""Changes the old raised lettering on five finished bike models: number plates, the tyre name and the size on the naked's engine.
  blender -b --factory-startup --python-exit-code 1 -P tools/modeling/reletter.py -- [write] [naked] [cruiser] ...
Without write it only prints what it would take away. Works on the GLB itself, so every other point stays as it was. Run it once,
on models that still carry the old words."""
import bpy, json, math, os, struct, sys
import numpy as np
from mathutils import Vector as V, Matrix
HERE = os.path.dirname(os.path.abspath(__file__)); BIKES = os.path.join(HERE, '../../assets/models/bikes'); WRITE = 'write' in sys.argv
DEG = math.radians(181)
# place, facing, width, height, the two new lines (code of the invented state, as on the vehicles)
PLATES = {
    'naked': ((0, -.890, .660), (0, -.94, .33), .180, .115, 'KM 12 T', '4071'),
    'sport': ((0, -.972, .715), (0, -.94, .33), .180, .115, 'KM 04 P', '3047'),
    'cruiser': ((0, -.815 + .372 * math.cos(DEG) - .012, .322 + .372 * math.sin(DEG) + .070), (0, -.97, .25), .180, .115, 'KM 31 C', '8602'),
    'adventure': ((0, -1.052, .640), (0, -.95, .30), .180, .115, 'KM 19 M', '6503'),
    'suzhal': ((0, -.868, .690), (0, -.94, .33), .172, .108, 'KM 07 S', '9501')}
TYRE = [('WheelF', .715, .300, .0592), ('WheelR', -.715, .318, .0895)]       # node, y, z, half width of the naked's tyres


def words(s, size, frame, depth=.0008):
    """the same lettering as kmlib.text: points and triangles in the model's own space"""
    cu = bpy.data.curves.new('t', 'FONT'); cu.body = s; cu.size = size; cu.extrude = depth; cu.align_x = 'CENTER'; cu.align_y = 'CENTER'; cu.resolution_u = 2
    t = bpy.data.objects.new('t', cu); bpy.context.scene.collection.objects.link(t); me = bpy.data.meshes.new_from_object(t.evaluated_get(bpy.context.evaluated_depsgraph_get())); bpy.data.objects.remove(t)
    o, A, B = V(frame[0]), V(frame[1]).normalized(), V(frame[2]).normalized(); C = A.cross(B)
    me.transform(Matrix(((A.x, B.x, C.x, o.x), (A.y, B.y, C.y, o.y), (A.z, B.z, C.z, o.z), (0, 0, 0, 1)))); me.calc_loop_triangles()
    P, N = [], []
    for tri in me.loop_triangles:
        for i in tri.vertices: P.append(me.vertices[i].co[:]); N.append(tri.normal[:])
    return np.array(P), np.array(N)


def yup(a): return np.stack([a[:, 0], a[:, 2], -a[:, 1]], 1)


class Glb:
    def __init__(s, path):
        d = open(path, 'rb').read(); n = struct.unpack('<I', d[12:16])[0]; s.path = path; s.j = json.loads(d[20:20 + n]); s.bin = bytearray(d[28 + n:]); s.new = {}; s.now = {}
    def acc(s, i):
        if i in s.now: return s.now[i].copy()
        a = s.j['accessors'][i]; bv = s.j['bufferViews'][a['bufferView']]; t = {5126: '<f4', 5125: '<u4', 5123: '<u2', 5121: 'u1'}[a['componentType']]; k = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3, 'VEC4': 4}[a['type']]
        assert 'byteStride' not in bv; at = bv.get('byteOffset', 0) + a.get('byteOffset', 0); return np.frombuffer(bytes(s.bin), t, a['count'] * k, at).reshape(-1, k).copy()
    def node(s, name):
        n = next(n for n in s.j['nodes'] if n['name'] == name); q = n.get('rotation', [0, 0, 0, 1]); x, y, z, w = q
        R = np.array([[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)], [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)], [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]])
        up = next((m for m in s.j['nodes'] if s.j['nodes'].index(n) in m.get('children', [])), None); R0, T0 = s.node(up['name'])[1:] if up else (np.eye(3), np.zeros(3))
        return n, R0 @ R, R0 @ np.array(n.get('translation', [0, 0, 0])) + T0
    def put(s, i, arr):
        """accessor i now shows arr, stored in place of the old numbers"""
        a = s.j['accessors'][i]; s.now[i] = arr.astype({5126: '<f4', 5125: '<u4', 5123: '<u2', 5121: 'u1'}[a['componentType']]); s.new[a['bufferView']] = s.now[i].tobytes(); a['count'] = len(arr)
        if 'min' in a: a['min'] = arr.min(0).tolist(); a['max'] = arr.max(0).tolist()
    def save(s):
        out = bytearray()
        for i, bv in enumerate(s.j['bufferViews']):
            at = bv.get('byteOffset', 0); part = s.new.get(i) or bytes(s.bin[at:at + bv['byteLength']]); out += b'\0' * (-len(out) % 4); bv['byteOffset'] = len(out); bv['byteLength'] = len(part); out += part
        out += b'\0' * (-len(out) % 4); s.j['buffers'][0]['byteLength'] = len(out); js = json.dumps(s.j, separators=(',', ':')).encode(); js += b' ' * (-len(js) % 4)
        tmp = s.path + '.part'; open(tmp, 'wb').write(struct.pack('<4sII', b'glTF', 2, 28 + len(js) + len(out)) + struct.pack('<I4s', len(js), b'JSON') + js + struct.pack('<I4s', len(out), b'BIN\0') + out); os.replace(tmp, s.path)


def change(g, node, material, inside, fresh, what, limit, tone=None):
    """takes away the loose pieces that lie wholly inside and adds the fresh lettering with the colour of what was there, or with tone"""
    n, R, T = g.node(node); done = 0
    pieces = g.j['meshes'][n['mesh']]['primitives']
    for p in list(pieces):
        if g.j['materials'][p['material']]['name'] != material: continue
        A = p['attributes']; P = g.acc(A['POSITION']); idx = g.acc(p['indices']).reshape(-1, 3); W = P @ R.T + T; W = np.stack([W[:, 0], -W[:, 2], W[:, 1]], 1)
        hit = inside(W)[idx].all(1); print('  %s %s %s: %d triangles go, box %s' % (os.path.basename(g.path), node, what, hit.sum(), np.round([W[idx[hit]].reshape(-1, 3).min(0), W[idx[hit]].reshape(-1, 3).max(0)], 4).tolist() if hit.any() else '-')); assert hit.sum() < limit
        if not hit.any() and tone is None: continue
        done += int(hit.sum()); keep = idx[~hit]; used, back = np.unique(keep, return_inverse=True); C = g.acc(A['COLOR_0']); g.tone = tone if tone is not None else C[idx[hit][0][0]]
        if not len(keep) and not fresh: pieces.remove(p); continue       # nothing else was painted so
        new = {k: g.acc(i)[used] for k, i in A.items()}; back = back.reshape(-1)
        if fresh:
            FP = np.concatenate([f[0] for f in fresh]); FN = np.concatenate([f[1] for f in fresh]); ax = np.argmax(np.abs(FN), 1)
            uv = np.where((ax == 0)[:, None], FP[:, [1, 2]], np.where((ax == 1)[:, None], FP[:, [0, 2]], FP[:, [0, 1]])) * 5.0
            add = {'POSITION': (yup(FP) - T) @ R, 'NORMAL': yup(FN) @ R, 'TEXCOORD_0': uv, 'COLOR_0': np.repeat(g.tone[None], len(FP), 0)}
            back = np.concatenate([back, np.arange(len(FP)) + len(used)]); new = {k: np.concatenate([v, add[k]]) for k, v in new.items()}; fresh = None
        for k, i in A.items(): g.put(i, new[k])
        ia = g.j['accessors'][p['indices']]; ia['componentType'] = 5125 if len(new['POSITION']) > 65535 else ia['componentType']; g.put(p['indices'], back.reshape(-1, 1))
    return done


for bike, (at, n, w, h, one, two) in PLATES.items():
    if [a for a in sys.argv if a in PLATES] and bike not in sys.argv: continue
    g = Glb(os.path.join(BIKES, 'km_%s.glb' % bike)); at, n = V(at), V(n).normalized(); r = V((0, 0, 1)).cross(n).normalized(); u = n.cross(r); o = at + n * .0013; total = 0
    def near(W, low, high, side=.47): d = W - np.array(at); a, b, c = d @ np.array(r), d @ np.array(u), d @ np.array(n); return (abs(a) < w * side) & (b > low * h) & (b < high * h) & (c > .0002) & (c < .0030)
    for part in ('Body', 'Swing'): total += change(g, part, 'paint_primary', lambda W: near(W, .15, .47), None, 'old state name', 1200)
    lines = [words(one, h * .33, (o + u * h * .235, r, u)), words(two, h * .47, (o - u * h * .20, r, u))]
    # The new number goes on the part that holds the plate: only the cruiser's hangs on the swing arm.
    home = 'Swing' if bike == 'cruiser' else 'Body'; away = 'Body' if home == 'Swing' else 'Swing'; g.tone = None
    total += change(g, away, 'plastic', lambda W: near(W, -.42, .16), None, 'old number', 1200)
    total += change(g, home, 'plastic', lambda W: near(W, -.42, .16), lines, 'old number', 1200, g.tone)
    if bike == 'naked':
        size = np.array((-.1805, .175, .430)); total += change(g, 'Body', 'metal', lambda W: (abs(W - size) < (.0016, .030, .014)).all(1), [words('400', .024, (tuple(size), (0, -1, 0), (0, 0, 1)))], 'engine size', 700)
        for node, y, z, half in TYRE:
            def ring(W):
                a = np.arctan2(W[:, 2] - z, W[:, 1] - y); R_ = np.hypot(W[:, 1] - y, W[:, 2] - z); q = (a - 5.2 + math.pi) % (2 * math.pi) - math.pi
                return (abs(R_ - .2515) < .0095) & (abs(q) < .30) & (abs(abs(W[:, 0]) - half) < .0011)
            fresh = []
            for sd in (1, -1):
                for i, ch in enumerate('KARUVEL'):       # the makers' own tyre
                    a = 5.2 - sd * i * .015 * .74 / .2515; uu = V((0, math.cos(a), math.sin(a))); right = V((0, math.sin(a), -math.cos(a))) * sd; fresh.append(words(ch, .015, (V((sd * half, y, z)) + uu * .2515, right, uu), .0006))
            total += change(g, node, 'rubber', ring, fresh, 'tyre name', 2500) or change(g, node, 'tyre', ring, fresh, 'tyre name', 2500)
    print('%s: %d old triangles%s' % (bike, total, ', written' if WRITE and total else ''))
    if WRITE and total: g.save()
