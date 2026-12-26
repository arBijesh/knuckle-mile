"""Daylight pictures of a finished GLB, Cycles on 4 processor threads.  blender -b --factory-startup -P bus_render.py -- file.glb out_prefix view,view [samples]"""
import bpy, sys, math, os
import numpy as np
from mathutils import Vector as V
a = sys.argv[sys.argv.index('--') + 1:]; SM = int(a[3]) if len(a) > 3 else 40
bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.gltf(filepath=a[0]); s = bpy.context.scene
s.render.engine = 'CYCLES'; s.cycles.device = 'CPU'; s.render.threads_mode = 'FIXED'; s.render.threads = 4; s.cycles.samples = SM; s.cycles.use_denoising = True; s.cycles.max_bounces = 5; s.cycles.transparent_max_bounces = 10; s.render.resolution_x, s.render.resolution_y = [int(q) for q in os.environ.get("RES", "960x540").split("x")]; s.view_settings.view_transform = 'AgX'; s.view_settings.look = 'AgX - Medium High Contrast'
w = bpy.data.worlds.new('w'); s.world = w; w.use_nodes = True; nt = w.node_tree; bg = next(n for n in nt.nodes if n.type == 'BACKGROUND'); sky = nt.nodes.new('ShaderNodeTexSky')
sky.sky_type = [i.identifier for i in sky.bl_rna.properties['sky_type'].enum_items if 'SCATTER' in i.identifier or 'NISHITA' in i.identifier][-1]; sky.sun_elevation = math.radians(42); sky.sun_rotation = math.radians(float(os.environ.get('SUN', 150))); sky.sun_intensity = .35; nt.links.new(sky.outputs[0], bg.inputs[0]); bg.inputs[1].default_value = .12
m = bpy.data.materials.new('g'); m.use_nodes = True; t = m.node_tree; b = next(n for n in t.nodes if n.type == 'BSDF_PRINCIPLED'); b.inputs['Roughness'].default_value = .85; n = t.nodes.new('ShaderNodeTexNoise'); n.inputs['Scale'].default_value = 60; r = t.nodes.new('ShaderNodeValToRGB'); r.color_ramp.elements[0].color = (.045, .044, .042, 1); r.color_ramp.elements[1].color = (.10, .096, .09, 1); c = t.nodes.new('ShaderNodeTexCoord'); t.links.new(c.outputs['Object'], n.inputs['Vector']); t.links.new(n.outputs[0], r.inputs[0]); t.links.new(r.outputs[0], b.inputs['Base Color'])
def quad(x0, x1, y0, y1, z, col=None):
    me = bpy.data.meshes.new('q'); me.from_pydata([(x0, y0, z), (x1, y0, z), (x1, y1, z), (x0, y1, z)], [], [(0, 1, 2, 3)]); o = bpy.data.objects.new('q', me); s.collection.objects.link(o)
    if col: q = bpy.data.materials.new('c'); q.use_nodes = True; k = next(n for n in q.node_tree.nodes if n.type == 'BSDF_PRINCIPLED'); k.inputs['Base Color'].default_value = (*col, 1); k.inputs['Roughness'].default_value = .95; me.materials.append(q)
    else: me.materials.append(m)
quad(-6, 6, -80, 80, 0); quad(-300, 300, -300, 300, -.03, (.26, .19, .12))
for x in (-34, 34):         # a green belt so that glass and paint have something to mirror
    me = bpy.data.meshes.new('t'); rng = np.random.default_rng(3); V_, F_ = [], []
    for i in range(60): y = -90 + 3 * i; h = rng.uniform(3, 8); k = len(V_); V_ += [(x, y, 0), (x, y + 3.2, 0), (x, y + 3.2, h * .8), (x, y + 1.6, h), (x, y, h * .8)]; F_.append(tuple(range(k, k + 5)))
    me.from_pydata(V_, [], F_); o = bpy.data.objects.new('t', me); s.collection.objects.link(o); q = bpy.data.materials.new('t'); q.use_nodes = True; next(n for n in q.node_tree.nodes if n.type == 'BSDF_PRINCIPLED').inputs['Base Color'].default_value = (.05, .09, .03, 1); me.materials.append(q)
if os.environ.get('BOARDTEST'):      # red top left, green top right of every panel: shows whether lettering will read the right way round
    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); from bus_spec import BOARDS
    for i in bpy.data.images:
        if 'board' in i.name:
            px = np.array(i.pixels[:]).reshape(1024, 1024, 4)
            for b in BOARDS.values(): x0, y0, x1, y1 = b[5]; h = (y1 - y0) // 2; w = (x1 - x0) // 4; px[1024 - y0 - h:1024 - y0, x0:x0 + w, :3] = (1, 0, 0); px[1024 - y0 - h:1024 - y0, x1 - w:x1, :3] = (0, 1, 0)
            i.pixels[:] = px.ravel(); i.update()
VW = {  # azimuth from the front towards the right-hand side, height of the eye, distance, target, lens
 'fl': (-38, 1.7, 13, (0, .6, 1.45), 38), 'fr': (38, 1.7, 13, (0, .6, 1.45), 38), 'rl': (-145, 1.7, 13, (0, -.8, 1.45), 38), 'rr': (145, 1.7, 13, (0, -.8, 1.45), 38), 'left': (-90, 1.6, 21, (0, 0, 1.5), 58), 'right': (90, 1.6, 21, (0, 0, 1.5), 58), 'front': (0, 1.5, 13, (0, 5, 1.5), 85), 'rear': (180, 1.5, 13, (0, -5, 1.5), 85),
 'ride': (172, 1.35, 16, (.9, -5, 1.2), 32), 'far': (176, 1.35, 45, (1.5, -5, 1.4), 60), 'zf': (-25, 1.3, 4.6, (0, 5, 1.0), 45), 'zd': (-68, 1.5, 4.6, (-1.2, 2.6, 1.45), 32), 'zw': (112, .9, 3.0, (1.1, -2.1, .7), 40), 'zr': (155, 1.4, 4.4, (.3, -5.1, 1.2), 38), 'zc': (62, 1.7, 5.0, (.9, 4.2, 1.7), 45), 'top': (30, 7, 13, (0, 0, 1.6), 38), 'arch': (75, .6, 3.0, (1.1, 3.4, .6), 40)}
cam = bpy.data.objects.new('c', bpy.data.cameras.new('c')); s.collection.objects.link(cam); s.camera = cam
for v in a[2].split(','):
    az, h, d, tg, ln = VW[v]; q = math.radians(az); p = V((tg[0] + math.sin(q) * d, tg[1] + math.cos(q) * d, h)); cam.location = p; cam.rotation_euler = (V(tg) - p).to_track_quat('-Z', 'Y').to_euler(); cam.data.lens = ln; s.render.filepath = f'{a[1]}_{v}.png'; bpy.ops.render.render(write_still=True)
