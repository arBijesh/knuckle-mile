"""Test pictures: the boards on simple stands in daylight, to judge them as things and not as flat art. The stands are only for the test.
blender -b --factory-startup -P tools/signs/scene.py -- <view,view> [samples]"""
import bpy, json, math, os, sys
from mathutils import Vector
A = sys.argv[sys.argv.index("--") + 1:]; ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")); T = ROOT + "/assets/textures/signs/"; J = json.load(open(T + "signs.json")); SM = int(A[1]) if len(A) > 1 else 32
def clean():
    global mats; bpy.ops.wm.read_factory_settings(use_empty=True); mats = {}
def plain(col, rough=.7, metal=0., bump=0., scale=20.):
    m = bpy.data.materials.new("p"); m.use_nodes = True; t = m.node_tree; b = t.nodes["Principled BSDF"]; b.inputs["Roughness"].default_value = rough; b.inputs["Metallic"].default_value = metal
    n = t.nodes.new("ShaderNodeTexNoise"); n.inputs["Scale"].default_value = scale; n.inputs["Detail"].default_value = 8; c = t.nodes.new("ShaderNodeTexCoord"); x = t.nodes.new("ShaderNodeMix"); x.data_type = "RGBA"; x.inputs["A"].default_value = (*[v * .6 for v in col], 1); x.inputs["B"].default_value = (*[min(1, v * 1.3) for v in col], 1)
    t.links.new(c.outputs["Object"], n.inputs["Vector"]); t.links.new(n.outputs["Fac"], x.inputs["Factor"]); t.links.new(x.outputs["Result"], b.inputs["Base Color"])
    if bump: u = t.nodes.new("ShaderNodeBump"); u.inputs["Strength"].default_value = bump; u.inputs["Distance"].default_value = .02; t.links.new(n.outputs["Fac"], u.inputs["Height"]); t.links.new(u.outputs["Normal"], b.inputs["Normal"])
    return m
def sheet(n, lit=0.):
    if (n, lit) in mats: return mats[n, lit]
    m = bpy.data.materials.new(n); m.use_nodes = True; t = m.node_tree; b = t.nodes["Principled BSDF"]; b.inputs["Specular IOR Level"].default_value = .45
    a = t.nodes.new("ShaderNodeTexImage"); a.image = bpy.data.images.load(T + f"signs_{n}_color.webp"); a.image.alpha_mode = "CHANNEL_PACKED"; s = t.nodes.new("ShaderNodeTexImage"); s.image = bpy.data.images.load(T + f"signs_{n}_surf.png"); s.image.colorspace_settings.name = "Non-Color"; s.image.alpha_mode = "CHANNEL_PACKED"
    p = t.nodes.new("ShaderNodeSeparateColor"); q = t.nodes.new("ShaderNodeCombineColor"); q.inputs[2].default_value = 1; nm = t.nodes.new("ShaderNodeNormalMap")
    t.links.new(a.outputs[0], b.inputs["Base Color"]); t.links.new(s.outputs[0], p.inputs[0]); t.links.new(p.outputs[0], q.inputs[0]); t.links.new(p.outputs[1], q.inputs[1]); t.links.new(q.outputs[0], nm.inputs["Color"]); t.links.new(nm.outputs[0], b.inputs["Normal"]); t.links.new(p.outputs[2], b.inputs["Roughness"])
    if n in ("road", "walls"): t.links.new(a.outputs[1], b.inputs["Alpha"])
    if lit: t.links.new(a.outputs[0], b.inputs["Emission Color"]); g = t.nodes.new("ShaderNodeMath"); g.operation = "MULTIPLY"; g.inputs[1].default_value = lit; t.links.new(s.outputs[1], g.inputs[0]); t.links.new(g.outputs[0], b.inputs["Emission Strength"])
    mats[n, lit] = m; return m
def face(i, at, yaw=0., lit=0., k=1.):
    s = J["signs"][i]; W, H = J["sheets"][s["sheet"]]; x, y, w, h = s["px"]; a, b = s["size"][0] * k / 2, s["size"][1] * k / 2; me = bpy.data.meshes.new(i); me.from_pydata([(-a, 0, -b), (a, 0, -b), (a, 0, b), (-a, 0, b)], [], [(0, 1, 2, 3)]); u = me.uv_layers.new()
    for l, q in zip(u.data, [(x, y + h), (x + w, y + h), (x + w, y), (x, y)]): l.uv = (q[0] / W, 1 - q[1] / H)
    o = bpy.data.objects.new(i, me); bpy.context.collection.objects.link(o); me.materials.append(sheet(s["sheet"], lit)); o.location = at; o.rotation_euler = (0, 0, yaw); return o
def box(c, s, m, yaw=0., bevel=.006):
    bpy.ops.mesh.primitive_cube_add(size=1, location=c, rotation=(0, 0, yaw)); o = bpy.context.object; o.scale = s; bpy.ops.object.transform_apply(location=False, rotation=False); o.data.materials.append(m)
    if bevel: b = o.modifiers.new("b", "BEVEL"); b.width = bevel; b.segments = 2
    return o
def pole(x, y, h, r, m): bpy.ops.mesh.primitive_cylinder_add(radius=r, depth=h, location=(x, y, h / 2)); bpy.context.object.data.materials.append(m); bpy.context.object.data.shade_smooth()
def world(sun=(48, 0, 35), power=3.6, sky=.75, col=(.45, .62, .95)):
    s = bpy.context.scene; w = bpy.data.worlds.new("w"); s.world = w; w.use_nodes = True; w.node_tree.nodes["Background"].inputs[0].default_value = (*col, 1); w.node_tree.nodes["Background"].inputs[1].default_value = sky
    l = bpy.data.lights.new("s", "SUN"); l.energy = power; l.angle = .01; l.color = (1, .93, .82); o = bpy.data.objects.new("s", l); bpy.context.collection.objects.link(o); o.rotation_euler = [math.radians(v) for v in sun]
def land(road=True):
    bpy.ops.mesh.primitive_plane_add(size=600, location=(0, 200, -.02)); bpy.context.object.data.materials.append(plain((.42, .30, .19), .95, 0, .6, 3))
    if road: box((-6, 100, -.05), (9, 300, .1), plain((.10, .10, .105), .85, 0, .4, 60), bevel=0); [box((-6, -20 + i * 9, .002), (.14, 3, .004), plain((.8, .78, .7)), bevel=0) for i in range(24)]
def shoot(name, cam, to, lens, w=960, h=540):
    s = bpy.context.scene; c = bpy.data.cameras.new("c"); o = bpy.data.objects.new("c", c); bpy.context.collection.objects.link(o); s.camera = o; c.lens = lens; o.location = cam; o.rotation_euler = (Vector(to) - Vector(cam)).to_track_quat("-Z", "Y").to_euler()
    s.render.engine = "CYCLES"; s.cycles.device = "CPU"; s.cycles.samples = SM; s.cycles.use_denoising = True; s.cycles.max_bounces = 4; s.render.threads_mode = "FIXED"; s.render.threads = 4; s.view_settings.view_transform = "AgX"; s.view_settings.look = "AgX - Medium High Contrast"
    s.render.resolution_x, s.render.resolution_y = w, h; s.render.filepath = ROOT + f"/previews/{name}.png"; bpy.ops.render.render(write_still=True); print("DONE", name, flush=True)
def hoard(i, x, y, yaw, base=2.6):
    steel = plain((.20, .19, .18), .6, .4, 0, 6); c, s = math.cos(yaw), math.sin(yaw); at = lambda u, v, z: (x + c * u - s * v, y + s * u + c * v, z)
    box(at(0, .08, base + 1.5), (7.14, .1, 3.14), steel, yaw); face(i, at(0, .02, base + 1.5), yaw)
    for u in (-2.6, 0, 2.6): box(at(u, .24, base / 2 + 1.4), (.18, .18, base + 3), steel, yaw)
    for z in (base - .05, base + 3.05): box(at(0, .02, z), (7.24, .12, .08), steel, yaw)
    box(at(0, -.35, base - .12), (7.1, .6, .04), steel, yaw)
def billboards(): 
    land(); world(); hoard("ad_tyre", 4.2, 14, .28); hoard("ad_coffee", 4.8, 32, .22); hoard("ad_paint", -17.5, 27, -.25); hoard("ad_soda", 5.5, 56, .15); shoot("ride_billboards", (-4, 0, 1.6), (-1.6, 20, 2.9), 30)
def billboard_close(): land(False); world(); hoard("ad_soda", -3.75, 9, .1); hoard("ad_cement", 3.75, 9, -.1); shoot("near_billboards", (0, -4.4, 2.4), (0, 9, 3.6), 30)
def street():
    land(False); world((50, 0, 25)); w = [plain(c, .9, 0, .25, 4) for c in ((.72, .42, .46), (.42, .66, .58), (.78, .66, .36))]; dark = plain((.05, .045, .04), .6)
    for k, (i, bl) in enumerate((("shop_tea", "blade_tea"), ("shop_flower", "blade_flower"), ("shop_tyre", "blade_tyre"))):
        x = (k - 1) * 5.5; box((x, 5.2, 3.6), (5.46, .4, 7.2), w[k]); box((x, 4.97, 1.4), (4.6, .12, 2.7), dark); box((x, 4.93, 3.42), (4.96, .1, .70), dark); face(i, (x, 4.87, 3.42)); box((x + 2.2, 4.0, 4.9), (.18, 1.74, .66), dark); face(bl, (x + 2.10, 4.0, 4.9), -math.pi / 2)
    face("wall_nobills", (-6, 4.99, 5.6)); shoot("shops", (-4.6, -5.2, 1.7), (.6, 5, 3.0), 28)
def roadside():
    land(); world(); gv = plain((.45, .46, .47), .45, .8); bk = plain((.35, .36, .36), .5, .6)
    def post(i, x, y, z, yaw=0.):
        s = J["signs"][i]["size"]; pole(x, y + .06, z + s[1] / 2 - .03, .032, gv); 
        if not J["signs"][i]["cut"]: box((x, y + .02, z), (s[0], .02, s[1]), bk, yaw, .002)
        face(i, (x, y + .005, z), yaw)
    post("caution_slow", .6, 7.0, 1.75); post("caution_rocks", -.55, 9.2, 1.8); post("bend", 2.2, 10, 1.35); post("way_coconut", 2.0, 6.0, .95); post("bend_arrow_right", -.2, 14, 1.35); post("bend_arrow_right", .6, 17, 1.35)
    st = plain((.72, .69, .62), .9, 0, .5, 30); x, y = -.45, 5.2; box((x, y + .12, .22), (.44, .2, .5), st, 0, .02); face("km_cutter", (x, y, .46)); face("num_dark_1", (x - .04, y - .004, .36), k=.75); face("num_dark_2", (x + .04, y - .004, .36), k=.75); shoot("roadside", (-2.0, 0, 1.45), (.45, 8, 1.35), 40)
def gantry():
    land(); world((50, 0, 30)); g = plain((.45, .46, .47), .45, .8)
    for x in (-13, 1): pole(x, 16, 7.6, .18, g)
    for z in (6.4, 7.5): box((-6, 16, z), (14, .14, .14), g)
    box((-8.4, 15.85, 6.95), (5.24, .05, 1.74), g); face("road_pinehollow_2", (-8.4, 15.81, 6.95)); hoard_ = box((3.9, 9.4, 1.55), (2.5, .16, 1.5), plain((.6, .55, .45), .9, 0, .4)); face("welcome_pinehollow", (3.9, 9.3, 1.6))
    wall = box((-15.5, 14, 1.2), (.3, 14, 2.4), plain((.66, .60, .50), .92, 0, .5, 5)); f = face("wall_oil", (-15.34, 11, 1.2), math.pi / 2); shoot("ride_gantry", (-6, 0, 1.6), (-5.6, 16, 3.6), 26)
def vehicles():
    land(False); world(); body = plain((.55, .22, .06), .5); teal = plain((.05, .33, .35), .4)
    box((-1.9, 5, 1.5), (2.4, .3, 2.2), body); face("tail_horn", (-1.9, 4.84, 1.05)); face("tail_home", (-1.9, 4.84, 1.75)); box((1.5, 5, 1.5), (2.4, .3, 2.2), teal); face("bus_pinehollow", (1.5, 4.84, 2.3), lit=2.2); face("bus_side", (1.3, 4.84, 1.7)); face("bus_in", (.75, 4.84, 1.25)); face("auto_smile", (1.9, 4.84, .95))
    shoot("vehicles", (0, -.4, 1.6), (0, 5, 1.55), 34)
def walls():
    land(False); world((50, 0, 25)); box((0, 7, 1.3), (12, .3, 2.6), plain((.70, .64, .53), .92, 0, .6, 4)); box((0, 7, 2.66), (12.1, .4, .12), plain((.55, .52, .47), .9, 0, .4, 8))
    face("wall_oil", (-2.9, 6.84, 1.3)); face("wall_soda", (2.6, 6.84, 1.3)); box((-1.2, 3.6, 1.0), (2.46, .14, 1.26), plain((.6, .55, .45), .9, 0, .4)); box((-1.2, 3.62, .2), (2.7, .4, .5), plain((.6, .55, .45), .9, 0, .4)); face("welcome_gullcoast", (-1.2, 3.52, 1.0)); shoot("walls", (.9, -1.6, 1.6), (.1, 6, 1.35), 30)
def stall():
    land(False); world(); wd = plain((.30, .18, .10), .8, 0, .4, 12); box((0, 5.4, 1.3), (3.2, .1, 2.6), plain((.32, .48, .52), .9, 0, .3, 5)); box((0, 4.4, 2.35), (3.4, 1.9, .05), wd); box((0, 3.44, 2.62), (2.46, .05, .76), wd); face("tea_board", (0, 3.40, 2.62)); box((-1.1, 5.32, 1.45), (.82, .04, 1.12), wd); face("tea_prices", (-1.1, 5.29, 1.45)); box((.7, 5.32, 1.65), (.92, .03, .47), wd); face("tea_credit", (.7, 5.29, 1.65)); box((.2, 4.2, .45), (1.9, .7, .9), wd)
    [pole(x, 3.6, 2.35, .04, wd) for x in (-1.6, 1.6)]; shoot("tea_stall", (-1.0, -.3, 1.6), (0, 4.4, 1.75), 32)
def night():
    land(False); world((60, 0, 30), .02, .03); w = [plain(c, .9, 0, .25, 4) for c in ((.72, .42, .46), (.42, .66, .58), (.78, .66, .36))]; dark = plain((.05, .045, .04), .6)
    for k, (i, bl, t) in enumerate((("shop_saloon", "blade_barber", "tall_lodge"), ("shop_pharmacy", "blade_pharmacy", "tall_pharmacy"), ("shop_cloth", "blade_cloth", "tall_cloth"))):
        x = (k - 1) * 5.5; box((x, 5.2, 4.6), (5.46, .4, 9.2), w[k]); box((x, 4.97, 1.4), (4.6, .12, 2.7), dark); face(i, (x, 4.9, 3.42), lit=1.4); box((x + 2.2, 4.0, 4.9), (.18, 1.74, .66), dark); face(bl, (x + 2.10, 4.0, 4.9), -math.pi / 2, 1.6); face(t, (x - 1.2, 4.7, 6.4), 0, 1.4)
    shoot("night", (-4.6, -6.2, 1.7), (.6, 5, 3.7), 26)
for v in A[0].split(","): clean(); globals()[v]()
