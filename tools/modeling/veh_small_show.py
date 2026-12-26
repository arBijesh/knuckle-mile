"""Daylight pictures of a small vehicle, painted as the game paints it.
  blender -b -P veh_small_show.py -- <glb> <out prefix> <views comma> <body colour r,g,b> [roof r,g,b] [roof height] [hidden node names comma] [samples]"""
import bpy, sys, math
from mathutils import Vector as V
a = sys.argv[sys.argv.index('--') + 1:]; bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.gltf(filepath=a[0]); s = bpy.context.scene
rgb = lambda t: tuple(float(x) for x in t.split(',')); body = rgb(a[3]); roof = rgb(a[4]) if len(a) > 4 else body; high = float(a[5]) if len(a) > 5 else 9.; hide = a[6].split(',') if len(a) > 6 else []
for o in bpy.data.objects:
    if o.name in hide: o.hide_render = True
for m in bpy.data.materials:
    if not m.name.startswith('Coat'): continue
    nt = m.node_tree; b = next(x for x in nt.nodes if x.type == 'BSDF_PRINCIPLED'); col = b.inputs['Base Color'].links[0].from_socket; sep = b.inputs['Roughness'].links[0].from_node; L = nt.links
    geo = nt.nodes.new('ShaderNodeNewGeometry'); sx = nt.nodes.new('ShaderNodeSeparateXYZ'); L.new(geo.outputs['Position'], sx.inputs[0]); gt = nt.nodes.new('ShaderNodeMath'); gt.operation = 'GREATER_THAN'; gt.inputs[1].default_value = high; L.new(sx.outputs[2], gt.inputs[0])
    def mix(f, x, y, op='MIX'):
        n = nt.nodes.new('ShaderNodeMix'); n.data_type = 'RGBA'; n.blend_type = op
        for v, i in ((f, 0), (x, 6), (y, 7)):
            if isinstance(v, bpy.types.NodeSocket): L.new(v, n.inputs[i])
            else: n.inputs[i].default_value = v
        return n.outputs[2]
    L.new(mix(1., col, mix(sep.outputs[0], (1, 1, 1, 1), mix(gt.outputs[0], (*body, 1), (*roof, 1))), 'MULTIPLY'), b.inputs['Base Color']); L.new(sep.outputs[0], b.inputs['Coat Weight']); b.inputs['Coat Roughness'].default_value = .06
VW = {'q': (38, 8, 6.4, .78, 50), 'front': (0, 5, 7, .8, 60), 'side': (90, 4, 7.4, .8, 60), 'rear': (180, 6, 7, .8, 60), 'rq': (142, 9, 6.4, .78, 50), 'lq': (-40, 8, 6.4, .78, 50), 'cab': (68, 14, 3.0, 1.05, 45), 'nose': (24, 8, 3.4, .72, 50), 'tail': (158, 8, 3.6, .8, 50), 'top': (35, 42, 6.8, .8, 50), 'far': (150, 5, 22, .9, 70)}
s.render.engine = 'CYCLES'; s.cycles.device = 'CPU'; s.render.threads_mode = 'FIXED'; s.render.threads = 4; s.cycles.samples = int(a[7]) if len(a) > 7 else 24; s.cycles.use_denoising = True; s.cycles.max_bounces = 6; s.cycles.transparent_max_bounces = 12; s.render.resolution_x, s.render.resolution_y = 1100, 640; s.view_settings.view_transform = 'AgX'; s.view_settings.look = 'AgX - Medium High Contrast'
w = bpy.data.worlds.new('sky'); s.world = w; w.use_nodes = True; nt = w.node_tree; bg = next(x for x in nt.nodes if x.type == 'BACKGROUND'); tc = nt.nodes.new('ShaderNodeTexCoord'); sx = nt.nodes.new('ShaderNodeSeparateXYZ'); nt.links.new(tc.outputs['Generated'], sx.inputs[0]); r = nt.nodes.new('ShaderNodeValToRGB'); nt.links.new(sx.outputs[2], r.inputs[0])
e = r.color_ramp.elements; e[0].position = 0.; e[0].color = (.20, .16, .12, 1); e[1].position = .6; e[1].color = (.14, .28, .55, 1)
for p, c in ((.02, (.30, .28, .24, 1)), (.05, (.66, .68, .68, 1)), (.2, (.42, .54, .68, 1))): e.new(p).color = c
nt.links.new(r.outputs[0], bg.inputs[0]); su = bpy.data.lights.new('sun', 'SUN'); su.energy = 4.; su.angle = .009; su.color = (1, .94, .84); so = bpy.data.objects.new('sun', su); s.collection.objects.link(so)
me = bpy.data.meshes.new('road'); me.from_pydata([(-200, -200, 0), (200, -200, 0), (200, 200, 0), (-200, 200, 0)], [], [(0, 1, 2, 3)]); o = bpy.data.objects.new('road', me); s.collection.objects.link(o); m = bpy.data.materials.new('road'); m.use_nodes = True; next(q for q in m.node_tree.nodes if q.type == 'BSDF_PRINCIPLED').inputs['Base Color'].default_value = (.10, .095, .09, 1); me.materials.append(m)
cd = bpy.data.cameras.new('c'); co = bpy.data.objects.new('c', cd); s.collection.objects.link(co); s.camera = co
for v in a[2].split(','):
    az, el, d, tz, lens = VW[v]; A, E = math.radians(az), math.radians(el); k = V((math.sin(A) * math.cos(E), math.cos(A) * math.cos(E), math.sin(E))); tgt = V((.2 if v == 'cab' else 0, .1 if v == 'cab' else 1.2 if v == 'nose' else -1.2 if v == 'tail' else 0, tz)); co.location = tgt + k * d; co.rotation_euler = (-k).to_track_quat('-Z', 'Y').to_euler(); cd.lens = lens
    sa = A + math.radians(48 if az >= 0 else -48); so.rotation_euler = V((math.sin(sa) * .75, math.cos(sa) * .75, .95)).to_track_quat('Z', 'Y').to_euler(); s.render.filepath = f'{a[1]}_{v}.png'; bpy.ops.render.render(write_still=True); print('PIC', v, flush=True)
