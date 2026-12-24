"""Original armoured motorcycle rider. Anatomy: Blender Studio Human Base Meshes (Dan Ulrich, CC0).
blender -b -P rider.py -- <base_meshes.blend> <male|female> <quick|final> [tag] [views]"""
import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); sys.dont_write_bytecode = True
from kmlib import *
import kmlib, time; kmlib.RIM_ARC = (PI / 4, PI / 2)
a = sys.argv[sys.argv.index('--') + 1:]; SRC, SEX, MODE = a[:3]; TAG = a[3] if len(a) > 3 else 'wip'; VIEWS = (a[4] if len(a) > 4 else 'q,back').split(',')
NAME = 'km_rider_' + SEX; F_ = SEX == 'female'; SCALE = 1.022 if F_ else 1.062; T0 = time.time(); log = lambda *x: print('RIDER', round(time.time() - T0, 1), *x, flush=True)

# ------------------------------------------------------------- 1. anatomy + joints (male and female share vertex order)
reset(); SC = bpy.context.scene; bpy.context.preferences.filepaths.use_scripts_auto_execute = False
with bpy.data.libraries.load(SRC) as (A, Bb): Bb.objects = ['GEO-body_male_realistic', 'GEO-body_female_realistic']
def grab(o): co = np.array([v.co[:] for v in o.data.vertices]) * [-1, -1, 1]; return co
om, of = Bb.objects; M0 = om.data; fs = np.zeros(len(M0.polygons), int); M0.attributes['.sculpt_face_set'].data.foreach_get('value', fs)
FV = [set() for _ in range(104)]
for p, g in zip(M0.polygons, fs): FV[g].update(p.vertices)
RAW = grab(of if F_ else om) * SCALE; src = of.data if F_ else M0
FACES = [tuple(p.vertices) for p in src.polygons]; ul = src.uv_layers['UVMap'].data; UVF = [[tuple(ul[l].uv) for l in p.loop_indices] for p in src.polygons]
assert all(set(p.vertices) == set(q) for p, q in list(zip(M0.polygons, FACES))[:200]), 'vertex order differs'
ring = lambda x, y: RAW[list(set().union(*[FV[i] for i in np.atleast_1d(x)]) & set().union(*[FV[i] for i in np.atleast_1d(y)]))].mean(0); cen = lambda x: RAW[list(FV[x])].mean(0)
J = {}
def side(S, up, lo, hand, th, sh, ft, fing, thumb):
    J[S + 'Elbow'] = ring(up, lo); J[S + 'Wrist'] = ring(lo, hand); shr = ring(1, up); el = J[S + 'Elbow']; J[S + 'Shoulder'] = shr + (shr - el) / np.linalg.norm(shr - el) * .028 * SCALE + np.array([0, 0, .012])
    k = ring(th, sh); an = ring(sh, ft); J[S + 'Knee'] = k; J[S + 'Ankle'] = an + np.array([0, .004, .012]); J[S + 'Hip'] = np.array([.098 * np.sign(k[0]) * SCALE, .006, .885 * SCALE * (.9745 if F_ else 1.)])
    tb = cen(36 if S == 'Right' else 46); J[S + 'Ball'] = np.array([tb[0] * .98, tb[1] - .035, .028]); J[S + 'Toe'] = np.array([tb[0] * 1.06, tb[1] + .035, .022])
    for n, q in zip(('Index', 'Middle', 'Ring', 'Little'), fing): J[S + n + '0'] = ring(hand, q) * 1.0; J[S + n + '1'] = ring(q, q + 1); J[S + n + '2'] = ring(q + 1, q + 2); J[S + n + '3'] = cen(q + 3)
    J[S + 'Thumb0'] = J[S + 'Wrist'] * .42 + ring(hand, thumb) * .58; J[S + 'Thumb1'] = ring(hand, thumb) * .35 + ring(thumb, thumb + 1) * .65; J[S + 'Thumb2'] = ring(thumb + 1, thumb + 2); J[S + 'Thumb3'] = cen(thumb + 3)
side('Right', 20, 11, 10, 23, 16, 13, (88, 92, 96, 100), 84); side('Left', 21, 12, 9, 24, 15, 14, (76, 72, 68, 64), 80)
s = SCALE * (.9745 if F_ else 1.); TOP = RAW[:, 2].max()
J.update(Hips=np.array([0, -.004, .925 * s]), Spine=np.array([0, -.022, 1.03 * s]), Chest=np.array([0, -.030, 1.145 * s]), UpperChest=np.array([0, -.022, 1.26 * s]), Neck=np.array([0, .004 * s, 1.415 * s]), Head=np.array([0, .038 * s, 1.500 * s]), Top=np.array([0, .045 * s, TOP]))
log('joints', {k: J[k].round(3).tolist() for k in ('RightShoulder', 'RightElbow', 'RightWrist', 'RightKnee', 'RightAnkle', 'RightIndex1', 'Head')}, 'height', round(TOP, 3))

# ------------------------------------------------------------- 2. skeleton with Godot humanoid names
BONES = [('Hips', None, 'Hips', 'Spine'), ('Spine', 'Hips', 'Spine', 'Chest'), ('Chest', 'Spine', 'Chest', 'UpperChest'), ('UpperChest', 'Chest', 'UpperChest', 'Neck'), ('Neck', 'UpperChest', 'Neck', 'Head'), ('Head', 'Neck', 'Head', 'Top')]
for S in ('Left', 'Right'):
    J[S + 'Clav'] = J['UpperChest'] * .35 + J['Neck'] * .65 + np.array([.022 * (1 if S == 'Right' else -1), .030, -.004])
    BONES += [(S + 'Shoulder', 'UpperChest', S + 'Clav', S + 'Shoulder'), (S + 'UpperArm', S + 'Shoulder', S + 'Shoulder', S + 'Elbow'), (S + 'LowerArm', S + 'UpperArm', S + 'Elbow', S + 'Wrist'), (S + 'Hand', S + 'LowerArm', S + 'Wrist', S + 'Middle0'),
              (S + 'UpperLeg', 'Hips', S + 'Hip', S + 'Knee'), (S + 'LowerLeg', S + 'UpperLeg', S + 'Knee', S + 'Ankle'), (S + 'Foot', S + 'LowerLeg', S + 'Ankle', S + 'Ball'), (S + 'Toes', S + 'Foot', S + 'Ball', S + 'Toe')]
    for n in ('Thumb', 'Index', 'Middle', 'Ring', 'Little'):
        L = ('Metacarpal', 'Proximal', 'Distal') if n == 'Thumb' else ('Proximal', 'Intermediate', 'Distal'); par = S + 'Hand'
        for i, l in enumerate(L): BONES.append((S + n + l, par, S + n + str(i), S + n + str(i + 1))); par = S + n + l
ad = bpy.data.armatures.new('Skeleton'); arm = bpy.data.objects.new('Rider', ad); SC.collection.objects.link(arm); bpy.context.view_layer.objects.active = arm; arm.select_set(True); bpy.ops.object.mode_set(mode='EDIT')
for n, par, h, t in BONES:
    e = ad.edit_bones.new(n); e.head = J[h]; e.tail = J[t]
    if par: e.parent = ad.edit_bones[par]; e.use_connect = False
    d = V(J[t] - J[h]).normalized(); e.align_roll(V((0, 1, 0)) if abs(d.y) < .8 else V((0, 0, 1)))
bpy.ops.object.mode_set(mode='OBJECT'); BN = [b[0] for b in BONES]; BI = {n: i for i, n in enumerate(BN)}

def raw_obj(name, P, F, uv=None):
    me = bpy.data.meshes.new(name); me.from_pydata([tuple(map(float, p)) for p in P], [], [tuple(map(int, f)) for f in F]); me.shade_smooth(); o = bpy.data.objects.new(name, me); SC.collection.objects.link(o)
    if uv is not None: me.uv_layers.new(name='UVMap').data.foreach_set('uv', np.array([c for f in uv for c in f], np.float32).ravel())
    return o
body = raw_obj('bodyref', RAW, FACES)
bpy.ops.object.select_all(action='DESELECT'); body.select_set(True); arm.select_set(True); bpy.context.view_layer.objects.active = arm; bpy.ops.object.parent_set(type='ARMATURE_AUTO')
W0 = np.zeros((len(RAW), len(BN))); gi = {g.index: BI[g.name] for g in body.vertex_groups}
for v in body.data.vertices:
    for g in v.groups: W0[v.index, gi[g.group]] = g.weight
bad = (W0.sum(1) < .01).sum(); log('heat weights, unweighted verts', bad)
body.modifiers.clear(); body.parent = None
E2 = np.array([e.vertices[:] for e in body.data.edges])
def smooth_field(x, it, E=E2, k=.5, n=None):
    x = x.astype(float).copy(); n = n or len(x); d = np.maximum(np.bincount(E.ravel(), minlength=n), 1)
    for _ in range(it):
        s_ = np.zeros_like(x)
        if x.ndim == 1: s_ = np.bincount(E[:, 0], x[E[:, 1]], n) + np.bincount(E[:, 1], x[E[:, 0]], n); x = x * (1 - k) + k * s_ / d
        else: np.add.at(s_, E[:, 0], x[E[:, 1]]); np.add.at(s_, E[:, 1], x[E[:, 0]]); x = x * (1 - k) + k * s_ / d[:, None]
    return x
if bad: 
    for _ in range(30): m = W0.sum(1) < .01; W0[m] = smooth_field(W0, 1)[m]
W0 /= W0.sum(1, keepdims=True); W0 = smooth_field(W0, 3); W0 /= W0.sum(1, keepdims=True)

# ------------------------------------------------------------- 3. suit target surface: soften anatomy, give leather its own volume
def vnormals(P, F):
    F = np.asarray(F); T = np.vstack([F[:, [0, 1, 2]], F[:, [0, 2, 3]]]) if F.shape[1] == 4 else F; n = np.cross(P[T[:, 1]] - P[T[:, 0]], P[T[:, 2]] - P[T[:, 0]]); N = np.zeros_like(P)
    for k in range(3): np.add.at(N, T[:, k], n)
    return N / np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-12)
Fq = np.array([f if len(f) == 4 else (*f, f[2]) for f in FACES]); torso = W0[:, [BI[n] for n in ('Hips', 'Spine', 'Chest', 'UpperChest', 'LeftShoulder', 'RightShoulder')]].sum(1); legs = W0[:, [BI[S + n] for S in ('Left', 'Right') for n in ('UpperLeg', 'LowerLeg')]].sum(1); uarm = W0[:, [BI[S + 'UpperArm'] for S in ('Left', 'Right')]].sum(1); larm = W0[:, [BI[S + 'LowerArm'] for S in ('Left', 'Right')]].sum(1)
finger = np.zeros(len(RAW), bool)
for g in list(range(64, 104)): finger[list(FV[g])] = True
handm = np.zeros(len(RAW)); handm[list(FV[9] | FV[10])] = 1; handm[finger] = 1; hs = smooth_field(handm, 4)
soft = smooth_field(RAW, 34); soft2 = smooth_field(RAW, 5); bl = np.clip(torso * 1.15, 0, 1)[:, None]; T = soft * bl + soft2 * (1 - bl); T = T * (1 - hs[:, None]) + smooth_field(RAW, 1) * hs[:, None]
N = vnormals(T, Fq); lose = np.einsum('ij,ij->i', RAW - T, N)              # keep volume lost by smoothing
off = .013 * torso + .0105 * uarm + .0085 * larm + .0105 * legs; off = off * (1 - hs) + .0024 * hs + np.clip(smooth_field(lose, 6), -.002, .02) * (1 - hs); T = T + N * off[:, None]
# never inside the body
bvh = None
from mathutils.bvhtree import BVHTree
bvh = BVHTree.FromPolygons([tuple(p) for p in RAW], FACES)
for i, p in enumerate(T):
    if hs[i] > .5: continue
    c, n, _, d = bvh.find_nearest(V(p))
    if (V(p) - c).dot(n) < .005: T[i] = np.array(c + n * .005)

# ------------------------------------------------------------- 4. keep suit faces, densify torso and legs, simulate oversize leather
neck_z = 1.462 * s; boot_z = .235 * s; keep = []
for i, f in enumerate(FACES):
    c = T[list(f)].mean(0); g = fs[i]
    if g in (17, 2, 3, 4, 5, 7, 8) or (g == 22 and c[2] > neck_z + (c[1] - .05) * -.35): continue
    if (13 <= g <= 14 or 25 <= g <= 63) or (g in (15, 16) and c[2] < boot_z): continue
    keep.append(i)
def submesh(P, faces, attrs):
    ids = np.unique([v for f in faces for v in f]); m = -np.ones(len(P), int); m[ids] = np.arange(len(ids)); return P[ids], [tuple(m[list(f)]) for f in faces], [x[ids] for x in attrs], ids
P1, F1, (W1, H1), ids1 = submesh(T, [FACES[i] for i in keep], [W0, hs]); suit = raw_obj('suit', P1, F1, [UVF[i] for i in keep]); wt = suit.data.attributes.new('origin', 'FLOAT', 'POINT')
for k in range(len(BN)): suit.vertex_groups.new(name=BN[k])
for vi, k in zip(*np.nonzero(W1 > 1e-4)): suit.vertex_groups[k].add([int(vi)], float(W1[vi, k]), 'REPLACE')
hg = suit.vertex_groups.new(name='_hand'); [hg.add([i], float(H1[i]), 'REPLACE') for i in range(len(P1)) if H1[i] > 0]
def subdiv(o, sel, cuts=1):
    bm = bmesh.new(); bm.from_mesh(o.data); bm.faces.ensure_lookup_table(); fc = [bm.faces[i] for i in range(len(bm.faces)) if sel[i]]; ed = list({e for f in fc for e in f.edges}); bmesh.ops.subdivide_edges(bm, edges=ed, cuts=cuts, use_grid_fill=True, smooth=.6); bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 4]); bm.to_mesh(o.data); bm.free(); o.data.shade_smooth()
coarse = {1, 15, 16, 18, 19, 20, 21, 22, 23, 24}; subdiv(suit, [fs[i] in coarse for i in keep]); log('low suit', len(suit.data.vertices), 'tris', tris([suit]))
hi = suit.copy(); hi.data = suit.data.copy(); SC.collection.objects.link(hi); hi.name = 'hi'; nlow = len(suit.data.vertices); gH = hi.vertex_groups['_hand'].index
def gw(o, gi_): return np.array([next((g.weight for g in v.groups if g.group == gi_), 0.) for v in o.data.vertices])
hw = gw(hi, gH); subdiv(hi, [max(hw[v] for v in p.vertices) < .9 for p in hi.data.polygons]); log('hi suit', len(hi.data.vertices))
hw = gw(hi, gH); hz = np.array([v.co.z for v in hi.data.vertices]); bme = bmesh.new(); bme.from_mesh(hi.data); bd = np.array([v.is_boundary for v in bme.verts]); bme.free()
E3 = np.array([e.vertices[:] for e in hi.data.edges]); pin = np.clip(np.maximum(hw * 1.6, smooth_field(bd.astype(float), 10, E3) * 5), 0, 1); pg = hi.vertex_groups.new(name='_pin'); [pg.add([i], float(x), 'REPLACE') for i, x in enumerate(pin) if x > 0]
col = raw_obj('collider', RAW + vnormals(RAW, Fq) * .0015, FACES); cm = col.modifiers.new('c', 'COLLISION'); col.collision.thickness_outer = .002; col.collision.cloth_friction = 18
cache = os.path.join(ROOT, 'tools', 'modeling', 'cache', f'{SEX}_sim.npy')
if os.path.exists(cache) and np.load(cache).shape[0] == len(hi.data.vertices): X = np.load(cache); log('cached sim')
else:
    c = hi.modifiers.new('cl', 'CLOTH'); q = c.settings; q.quality = 5; q.mass = .45; q.tension_stiffness = 28; q.compression_stiffness = 18; q.shear_stiffness = 9; q.bending_stiffness = 1.1; q.tension_damping = 12; q.compression_damping = 12; q.bending_damping = .6; q.air_damping = 3
    q.vertex_group_mass = '_pin'; q.pin_stiffness = 1; q.shrink_min = -.042; q.effector_weights.gravity = .45; q.use_dynamic_mesh = False; c.collision_settings.distance_min = .0035; c.collision_settings.collision_quality = 3; c.collision_settings.use_self_collision = False
    c.point_cache.frame_start = 1; c.point_cache.frame_end = 28; SC.frame_start = 1; SC.frame_end = 28
    for fr in range(1, 29):
        SC.frame_set(fr)
        if fr % 7 == 0: log("frame", fr)
    ev = hi.evaluated_get(bpy.context.evaluated_depsgraph_get()); X = np.array([v.co[:] for v in ev.data.vertices]); np.save(cache, X); hi.modifiers.remove(c); log('cloth done')
X0 = np.array([v.co[:] for v in hi.data.vertices]); log('sim displacement mm mean/max', (np.linalg.norm(X - X0, axis=1).mean() * 1000).round(1), (np.linalg.norm(X - X0, axis=1).max() * 1000).round(1))
hi.data.vertices.foreach_set('co', X.ravel()); hi.data.update(); suit.data.vertices.foreach_set('co', X[:nlow].ravel()); suit.data.update(); bpy.data.objects.remove(col); body.hide_render = True

for _f in ('rider2.py', 'rider3.py'): exec(open(os.path.join(os.path.dirname(os.path.abspath(kmlib.__file__)), _f)).read())
