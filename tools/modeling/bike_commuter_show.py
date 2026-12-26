"""Studio pictures of a finished bike model, to judge it by eye.
  blender -b --factory-startup --python-exit-code 1 -P bike_commuter_show.py -- <file.glb> <out folder> <views, comma separated> [samples] [width] [paint hex] [accent hex] [wheel travel mm]"""
import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); sys.dont_write_bytecode = True
from kmlib import *
a = sys.argv[sys.argv.index('--') + 1:]; f, out, views = a[0], a[1], a[2].split(','); n = int(a[3]) if len(a) > 3 else 40; W = int(a[4]) if len(a) > 4 else 1280
#         azimuth, up, distance, target, lens
VIEWS = {'right': (90, 4, 5.2, (0, 0, .56), 78), 'left': (270, 4, 5.2, (0, 0, .56), 78), 'front34': (38, 12, 4.4, (0, .05, .56), 72), 'back34': (218, 14, 4.4, (0, -.05, .56), 72), 'back34r': (142, 14, 4.4, (0, -.05, .56), 72), 'front': (0, 5, 4.6, (0, 0, .60), 78), 'back': (180, 6, 4.6, (0, 0, .60), 78), 'top': (90, 62, 4.6, (0, 0, .6), 72),
         'engine_r': (75, 8, 1.75, (0, .06, .42), 70), 'engine_l': (283, 8, 1.75, (0, .02, .42), 70), 'cockpit': (180, 38, 1.75, (0, .28, 1.0), 62), 'lamp': (28, 6, 1.6, (0, .55, .86), 70), 'word_r': (90, 4, .9, (0, .15, .78), 90), 'word_l': (270, 4, .9, (0, .15, .78), 90), 'tank': (62, 28, 1.8, (0, .10, .82), 68), 'seat': (128, 30, 1.9, (0, -.45, .78), 68), 'wheel_f': (62, 6, 1.7, (0, .69, .34), 70), 'wheel_r': (118, 6, 1.8, (0, -.62, .40), 70), 'wheel_l': (242, 8, 1.8, (0, -.55, .42), 70), 'tail': (205, 12, 1.6, (0, -.90, .62), 68)}
reset(); old = set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath=f); lin = lambda h: tuple((int(h[i:i + 2], 16) / 255) ** 2.2 for i in (0, 2, 4)) + (1,)
if len(a) > 6 and a[5] != '-':
    for m in bpy.data.materials:
        for k, h in (('paint_primary', a[5]), ('paint_secondary', a[6])):
            if m.name.startswith(k):
                for q in m.node_tree.nodes:
                    if q.type == 'MIX':
                        for s in q.inputs:
                            if s.type == 'RGBA' and not s.is_linked: s.default_value = lin(h)
if len(a) > 7:          # squeeze the suspension the way the game does, to look for parts that touch
    t = float(a[7]) / 1000; O = bpy.data.objects; w = O['WheelF']; ax = O['Fork'].matrix_world.to_3x3() @ V((0, 0, 1)); d = ax * (t / ax.z)
    for q in ('WheelF', 'Slider'):
        if q in O: M = O[q].matrix_world.copy(); M.translation += d; O[q].matrix_world = M
    if 'Swing' in O:
        p = O['Swing'].matrix_world.translation.copy(); r = O['WheelR'].matrix_world.translation.copy(); L = (r - p).length; r2 = math.asin(min(1, (r.z + t - p.z) / L)); b = r2 - math.asin((r.z - p.z) / L); R = Matrix.Translation(p) @ Matrix.Rotation(-b, 4, 'X') @ Matrix.Translation(-p)
        for q in ('Swing', 'WheelR'): O[q].matrix_world = R @ O[q].matrix_world
piv = studio((W, int(W * .67)), n); s = bpy.context.scene; s.cycles.device = 'CPU'; s.render.threads_mode = 'FIXED'; s.render.threads = 5; s.render.image_settings.file_format = 'JPEG'; s.render.image_settings.quality = 90
print('TRIS', sum(len(p.vertices) - 2 for o in bpy.data.objects if o not in old and o.type == 'MESH' and not o.name.startswith('floor') for p in o.data.polygons))
for v in views: z, e, d, t, l = VIEWS[v]; shot(piv, os.path.join(out, v + '.jpg'), z, e, d, t, l)
