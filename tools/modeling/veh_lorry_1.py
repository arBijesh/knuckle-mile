import sys, os, collections; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy, time, json, veh_lorry_geo as G, kmlib as K
t = time.time(); K.reset(); P = G.build(0); print('build', round(time.time() - t, 1), len(P)); c = collections.Counter(); w = collections.Counter()
for o in P: n = K.tris([o]); c[o.data.materials[0].name] += n; w[o['group']] += n
n=collections.Counter()
for o in P: n[o.name.split('.')[0]+'|'+o.data.materials[0].name]+=K.tris([o])
print(n.most_common(22)); print(c); print(w, 'whole', w['Body'] + 2 * w['WF'] + 2 * w['WR'])
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(os.path.dirname(os.path.abspath(__file__)), 'cache', 'l0.blend')); json.dump(G.MARKS, open(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'cache', 'marks.json'), 'w'), indent=1)
