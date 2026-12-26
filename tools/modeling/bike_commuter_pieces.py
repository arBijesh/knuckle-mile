"""Checks which triangles of km_commuter would come off as damage pieces, with the same rule as BikeDamage._split().
  /Applications/Blender.app/Contents/Resources/*/python/bin/python3.* tools/modeling/bike_commuter_pieces.py <file.glb> <coarse 0|1>
The boxes are the entry for BikeDamage.PIECES (the part's own metres; right side; mirrored for the left)."""
import json, struct, sys
import numpy as np
PIECES = [
    ('mirror', 'Fork', 1, [('plastic', (.285, .28, -.13), (.42, .40, -.05)), ('chrome', (.285, .315, -.11), (.415, .395, -.06))]),
    ('blinker', 'Fork', 1, [('light_signal', (.09, -.09, -.145), (.18, -.045, -.09)), ('plastic', (.092, -.09, -.145), (.18, -.045, -.09))]),
    ('rear blinker', 'Body', 1, [('light_signal', (.04, .675, .955), (.13, .715, 1.005)), ('plastic', (.041, .675, .955), (.13, .715, 1.005))]),
    ('saree guard', 'Body', 1, [('metal_dark', (.166, .395, .438), (.19, .66, .84))]),
    ('panel', 'Body', 1, [('paint_primary', (.0875, .465, .072), (.15, .728, .457)), ('plate', (.105, .50, .115), (.15, .68, .385)), ('paint_secondary', (.105, .50, .115), (.15, .68, .385)), ('plastic', (.122, .565, .155), (.155, .655, .32)), ('chrome', (.108, .475, .095), (.147, .705, .43))]),
    ('shoulder', 'Body', 1, [('paint_primary', (.095, .625, -.34), (.142, .7695, -.128)), ('plastic', (.112, .655, -.31), (.142, .735, -.235))]),
    ('screen', 'Fork', 0, [('glass', (-.105, -.002, -.235), (.105, .16, -.166))]),
    ('plate', 'Body', 0, [('', (-.108, .545, 1.015), (.108, .653, 1.060))])]

def load(f):
    b = open(f, 'rb').read(); n = struct.unpack('<I', b[12:16])[0]; j = json.loads(b[20:20 + n]); d = b[28 + n:]; out = []
    T = {5121: 'u1', 5123: '<u2', 5125: '<u4', 5126: '<f4'}
    def acc(i):
        a = j['accessors'][i]; v = j['bufferViews'][a['bufferView']]; k = 3 if a['type'] == 'VEC3' else 1; o = v.get('byteOffset', 0) + a.get('byteOffset', 0); return np.frombuffer(d, T[a['componentType']], a['count'] * k, o).reshape(-1, k)
    for q in j['nodes']:
        if 'mesh' in q:
            for p in j['meshes'][q['mesh']]['primitives']: out.append((q['name'], j['materials'][p['material']]['name'].split('.')[0], acc(p['attributes']['POSITION']).astype(float), acc(p['indices']).ravel().astype(int)))
    return out

def main(f, coarse):
    pad = .006 if coarse else .004; got = {}
    for node, m, P, I in load(f):
        B = []
        for name, on, side, boxes in PIECES:
            if on != node: continue
            for s in ((-1, 1) if side else (0,)):
                for bm, lo, hi in boxes:
                    if bm not in ('', m): continue
                    lo2, hi2 = (np.array((-hi[0], *lo[1:])), np.array((-lo[0], *hi[1:]))) if s < 0 else (np.array(lo), np.array(hi)); B.append((name + {-1: ' left', 1: ' right', 0: ''}[s], lo2 - pad, hi2 + pad))
        if not B: continue
        lab = np.zeros(len(P), int)
        for k in range(len(B))[::-1]: lab[((P >= B[k][1]) & (P <= B[k][2])).all(1)] = k + 1
        T = I.reshape(-1, 3); L = lab[T]; _, pid = np.unique(np.round(P / .0002).astype(int), axis=0, return_inverse=True); pid = pid.ravel(); fixed = np.zeros(pid.max() + 1, bool); whole = (L[:, 0] > 0) & (L[:, 0] == L[:, 1]) & (L[:, 0] == L[:, 2]); t = T[~whole]; fixed[pid[t[lab[t] > 0]]] = True
        for k in range(1, len(B) + 1):
            q = T[whole & (L[:, 0] == k)]
            while len(q):
                bad = fixed[pid[q]].any(1)
                if not bad.any(): break
                fixed[pid[q[bad]].ravel()] = True; q = q[~bad]
            w = P[q.ravel()] if len(q) else np.zeros((1, 3)); got.setdefault(B[k - 1][0], []).append((m, len(q), w.min(0).round(3).tolist(), w.max(0).round(3).tolist()))
    for k, v in sorted(got.items()): print(k, *['\n    %s' % (e,) for e in v])
if __name__ == '__main__': main(sys.argv[1], int(sys.argv[2]))
