"""Offline pictures of one vehicle file from eight directions, on a magenta ground so that gaps show (the light itself is grey).
  blender -b --factory-startup -P tools/modeling/lod_render.py -- out_dir file.glb [file2.glb ...]
"""
import bpy, sys, os, math
from mathutils import Vector

args = sys.argv[sys.argv.index("--") + 1:]
out = args[0]
os.makedirs(out, exist_ok=True)
for path in args[1:]:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=path)
    pts = [o.matrix_world @ Vector(c) for o in bpy.data.objects if o.type == "MESH" for c in o.bound_box]
    lo = Vector([min(p[i] for p in pts) for i in range(3)])
    hi = Vector([max(p[i] for p in pts) for i in range(3)])
    mid = (lo + hi) / 2
    s = bpy.context.scene
    s.render.engine = "BLENDER_EEVEE"
    s.eevee.taa_render_samples = 16
    s.render.resolution_x, s.render.resolution_y = 800, 450
    w = bpy.data.worlds.new("w")
    s.world = w
    w.use_nodes = True
    t = w.node_tree
    sky, ground = t.nodes["Background"], t.nodes.new("ShaderNodeBackground")
    sky.inputs[0].default_value = (0.6, 0.65, 0.7, 1.0)
    ground.inputs[0].default_value = (1.0, 0.0, 0.9, 1.0)
    mix, path_node = t.nodes.new("ShaderNodeMixShader"), t.nodes.new("ShaderNodeLightPath")
    t.links.new(path_node.outputs["Is Camera Ray"], mix.inputs[0])
    t.links.new(sky.outputs[0], mix.inputs[1])
    t.links.new(ground.outputs[0], mix.inputs[2])
    t.links.new(mix.outputs[0], t.nodes["World Output"].inputs[0])
    s.view_settings.view_transform = "Standard"
    for e in ((50, 0, 30), (50, 0, 210)):
        sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
        sun.data.energy = 2.0
        sun.rotation_euler = [math.radians(a) for a in e]
        s.collection.objects.link(sun)
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    cam.data.type = "ORTHO"
    s.collection.objects.link(cam)
    s.camera = cam
    for k in range(8):
        a, up = math.radians(45 * k), math.radians(14)
        away = Vector((math.sin(a) * math.cos(up), -math.cos(a) * math.cos(up), math.sin(up)))
        cam.location = mid + away * 40
        cam.rotation_euler = (-away).to_track_quat("-Z", "Y").to_euler()
        wide = abs(math.cos(a)) * (hi.x - lo.x) + abs(math.sin(a)) * (hi.y - lo.y)
        cam.data.ortho_scale = max(wide, (hi.z - lo.z + 0.25 * (hi.y - lo.y)) * 16 / 9) * 1.04
        s.render.filepath = os.path.join(out, "%s_%d.png" % (os.path.basename(path)[:-4], k))
        bpy.ops.render.render(write_still=True)
