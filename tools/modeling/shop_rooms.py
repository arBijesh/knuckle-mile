# Renders the shop interiors, window displays, flats and sign boards of Ironside. All shapes are made here, nothing is copied.
# tools/heavy.sh blender -b --factory-startup -P tools/modeling/shop_rooms.py -- <out folder> [names...]
# A room picture is seen through its opening from CAM metres outside, so the street shader finds any point p in it at
# centre + (p.xy - centre) * CAM / (CAM + p.z). x right, y up, z into the shop there; Blender's y is that z.
import bpy, sys, math, random, os
from mathutils import Vector
args = sys.argv[sys.argv.index("--") + 1:]
OUT, ONLY = args[0], args[1:]
W, H, D, CAM = 5.5, 3.2, 4.5, 4.5
FONT = os.path.join(os.path.dirname(__file__), "../../assets/fonts/")
R = random.Random(1)
MESH = {}

def mat(col, rough=0.6, metal=0.0, em=0.0):
    key = (tuple(round(c, 3) for c in col), rough, metal, em)
    if key in MESH: return MESH[key]
    m = bpy.data.materials.new("m"); m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*col, 1); b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal
    if em: b.inputs["Emission Color"].default_value = (*col, 1); b.inputs["Emission Strength"].default_value = em
    MESH[key] = m; return m

def grained(col, sx, sy, sz, rough=0.6, amount=0.45):  # wood, plaster, worn floors
    m = bpy.data.materials.new("g"); m.use_nodes = True; t = m.node_tree; b = t.nodes["Principled BSDF"]
    co = t.nodes.new("ShaderNodeTexCoord"); mp = t.nodes.new("ShaderNodeMapping"); n = t.nodes.new("ShaderNodeTexNoise"); r = t.nodes.new("ShaderNodeValToRGB")
    mp.inputs["Scale"].default_value = (sx, sy, sz); n.inputs["Scale"].default_value = 1.0; n.inputs["Detail"].default_value = 6
    r.color_ramp.elements[0].position = 0.3; r.color_ramp.elements[1].position = 0.7
    r.color_ramp.elements[0].color = (*[c * (1 - amount) for c in col], 1); r.color_ramp.elements[1].color = (*[min(c * (1 + amount), 1) for c in col], 1)
    t.links.new(co.outputs["Object"], mp.inputs[0]); t.links.new(mp.outputs[0], n.inputs["Vector"]); t.links.new(n.outputs[0], r.inputs[0]); t.links.new(r.outputs[0], b.inputs["Base Color"])
    b.inputs["Roughness"].default_value = rough
    return m

def link(me, m, loc, scale=(1, 1, 1), rot=(0, 0, 0)):
    if m and not me.materials: me.materials.append(m)
    o = bpy.data.objects.new("o", me); bpy.context.collection.objects.link(o)
    o.location = loc; o.scale = scale; o.rotation_euler = rot
    if m: o.material_slots[0].link = "OBJECT"; o.material_slots[0].material = m
    return o

def base(name, make):
    if name not in MESH:
        make(); o = bpy.context.object; MESH[name] = o.data; bpy.data.objects.remove(o)
    return MESH[name]

def bevel():
    bpy.ops.mesh.primitive_cube_add(size=1)

def box(x, y, z, w, h, d, m, turn=0.0):  # x centre, y foot, z centre
    return link(base("cube", bevel), m, (x, z, y + h / 2), (w, d, h), (0, 0, turn))

def lathe(name, prof, seg=14):
    if name in MESH: return MESH[name]
    vs, fs = [], []
    for r, y in prof:
        vs += [(r * math.cos(i * math.tau / seg), r * math.sin(i * math.tau / seg), y) for i in range(seg)]
    for k in range(len(prof) - 1):
        fs += [(k * seg + i, k * seg + (i + 1) % seg, (k + 1) * seg + (i + 1) % seg, (k + 1) * seg + i) for i in range(seg)]
    fs.append(tuple(range((len(prof) - 1) * seg, len(prof) * seg)))
    me = bpy.data.meshes.new(name); me.from_pydata(vs, [], fs); me.shade_smooth(); MESH[name] = me
    return me

BOTTLE = [(.036, 0), (.038, .02), (.038, .17), (.030, .20), (.013, .235), (.013, .29), (.016, .295)]
JAR = [(.05, 0), (.055, .02), (.055, .13), (.042, .15), (.045, .17), (.045, .185)]
CAN = [(.045, 0), (.045, .13)]
PAINT = [(.09, 0), (.09, .2), (.095, .2), (.095, .215), (.08, .215)]
VASE = [(.05, 0), (.09, .08), (.10, .15), (.05, .24), (.06, .28)]
POT = [(.12, 0), (.17, .28), (.18, .30), (.15, .30)]
SHADE = [(.17, 0), (.15, .07), (.05, .16), (.02, .19)]
def turned(name, prof, x, y, z, m, s=1.0): return link(lathe(name, prof), m, (x, z, y), (s, s, s))
def ball(x, y, z, r, m, sy=1.0):
    return link(base("ball", lambda: (bpy.ops.mesh.primitive_uv_sphere_add(segments=14, ring_count=8, radius=1), bpy.ops.object.shade_smooth())), m, (x, z, y), (r, r, r * sy))
def ring(x, y, z, r, t, m, rot=(0, 0, 0)):
    return link(base("ring%.2f" % (t / r), lambda: (bpy.ops.mesh.primitive_torus_add(major_radius=1, minor_radius=t / r, major_segments=28, minor_segments=10), bpy.ops.object.shade_smooth())), m, (x, z, y), (r, r, r), rot)
def disc(x, y, z, r, m, depth=0.02, rot=(math.pi / 2, 0, 0)):
    return link(base("disc", lambda: bpy.ops.mesh.primitive_cylinder_add(vertices=28, radius=1, depth=1)), m, (x, z, y), (r, r, depth), rot)

def hue(s=0.6, v=0.5):
    import colorsys
    h = R.choice([0.02, 0.06, 0.10, 0.13, 0.30, 0.38, 0.55, 0.60, 0.95, R.random()])
    return colorsys.hsv_to_rgb(h, s * R.uniform(0.3, 1.0), v * R.uniform(0.35, 1.3))
def light(x, y, z, sx, sz, power, col):
    l = bpy.data.lights.new("l", "AREA"); l.shape = "RECTANGLE"; l.size = sx; l.size_y = sz; l.energy = power; l.color = col
    o = bpy.data.objects.new("l", l); bpy.context.collection.objects.link(o); o.location = (x, z, y); return o
def pendant(x, y, z, col=(0.05, 0.05, 0.05), power=26, tone=(1, .72, .42)):
    turned("shade", SHADE, x, y, z, mat(col, .35)); ball(x, y + .03, z, .05, mat(tone, 1, 0, 25))
    box(x, y + .18, z, .012, H - y - .18, .012, mat((.02, .02, .02)))
    l = bpy.data.lights.new("p", "SPOT"); l.energy = power * 6; l.color = tone; l.spot_size = 2.4; l.spot_blend = .6; l.shadow_soft_size = .06
    o = bpy.data.objects.new("p", l); bpy.context.collection.objects.link(o); o.location = (x, z, y - .01)
def tube_lights(tone=(.86, .95, 1), power=120, rows=2):
    for i in range(rows):
        z = D * (i + .6) / rows
        for x in (W * .27, W * .73):
            box(x, H - .07, z, 1.5, .05, .16, mat(tone, 1, 0, 9)); light(x, H - .1, z, 1.5, .16, power / rows, tone)

def shell(wall, floor, ceil=(.7, .7, .68), dado=None, check=None):
    t = .05
    box(W / 2, -t, D / 2, W, t, D, floor)
    box(W / 2, H, D / 2, W, t, D, mat(ceil, .9))
    box(W / 2, 0, D + t / 2, W, H, t, wall); box(-t / 2, 0, D / 2, t, H, D, wall); box(W + t / 2, 0, D / 2, t, H, D, wall)
    if dado:
        for a in ((W / 2, D - .01, W, .02), (.01, D / 2, .02, D), (W - .01, D / 2, .02, D)): box(a[0], 0, a[1], a[2], 1.05, a[3], dado); box(a[0], 1.05, a[1], a[2] + .03, .05, a[3] + .03, dado)
    if check:
        for i in range(12):
            for k in range(10):
                if (i + k) % 2: box((i + .5) * W / 12, 0, (k + .5) * D / 10, W / 12, .004, D / 10, check)

def goods(kind, u, wide, tall):  # one item: list of (offset along, foot, width, builder(x, y, z, turn))
    c = hue(.7, .55)
    if kind == "books":
        w, h = R.uniform(.02, .05), min(tall * R.uniform(.65, .95), .3)
        return w + .002, lambda x, y, z, a: box(x, y, z, *( (w, h, .16) if a == 0 else (.16, h, w)), mat(hue(.65, .4), .7))
    if kind == "bottles":
        g = R.choice([(.02, .10, .03), (.12, .05, .01), (.3, .28, .2), (.10, .02, .02), (.35, .18, .04)])
        s = R.uniform(.85, 1.15); return .085 * s, lambda x, y, z, a: turned("bottle", BOTTLE, x, y, z, mat(g, .12), min(s, tall / .3))
    if kind == "cans":
        return .1, lambda x, y, z, a: [turned("can", CAN, x, y + .132 * k, z, mat(c, .35, .2)) for k in range(1 + (tall > .3 and R.random() < .6))]
    if kind == "jars": return .12, lambda x, y, z, a: turned("jar", JAR, x, y, z, mat(R.choice([(.35, .12, .02), (.4, .3, .08), (.15, .2, .05), (.3, .04, .03)]), .15), min(1, tall / .2))
    if kind == "paint": return .2, lambda x, y, z, a: (turned("paint", PAINT, x, y, z, mat((.45, .45, .46), .3, .8)), turned("can", CAN, x, y + .03, z, mat(c, .5), 2.03) if tall > .29 else None)
    if kind == "loaves": return .24, lambda x, y, z, a: ball(x, y + .055, z, .1, mat((R.uniform(.35, .55), R.uniform(.17, .25), .06), .7), .6)
    if kind == "vases": return .24, lambda x, y, z, a: turned("vase", VASE, x, y, z, mat(hue(.4, .6), .3), min(1, tall / .3))
    w, h = R.uniform(.09, .26), min(tall * R.uniform(.4, .95), .34)  # boxes and packets
    return w + .012, lambda x, y, z, a: (box(x, y, z, *((w, h, .2) if a == 0 else (.2, h, w)), mat(c, .55)), box(x if a == 0 else x - .101 * a, y + h * .3, z - .101 if a == 0 else z, *((w * .8, h * .35, .002) if a == 0 else (.002, h * .35, w * .8)), mat(R.choice([(.75, .72, .6), (.5, .06, .04), (.05, .12, .3), (.7, .5, .08)]), .5)))

def shelves(a, b, wall, kinds, top=2.3, gap=.38, foot=.12, wood=None, deep=.32, back=None):  # wall: "back", "left", "right"
    wood = wood or mat((.32, .19, .09), .5); back = back or wood
    turn = {"back": 0, "left": -1, "right": 1}[wall]
    def at(u, v, w, h, d, y, m):
        if wall == "back": box(u, y, D - v, w, h, d, m)
        else: box(v if wall == "left" else W - v, y, u, d, h, w, m)
    at((a + b) / 2, .012, b - a, top, .02, foot, back)
    n = max(1, round((b - a) / 1.1))
    for i in range(n + 1): at(a + (b - a) * i / n, deep / 2, .035, top + foot, deep, 0, wood)
    y = foot
    while y < top + foot + .01:
        at((a + b) / 2, deep / 2, b - a, .03, deep, y, wood)
        if y < top - .05:
            u = a + .05; kind = R.choice(kinds); run = 0
            while u < b - .1:
                if run <= 0: kind = R.choice(kinds); run = R.randint(4, 14)
                wide, put = goods(kind, u, .2, gap - .05)
                if R.random() < .93:
                    uu, v = u + wide / 2, deep * R.uniform(.5, .72)
                    if wall == "back": put(uu, y + .03, D - v, 0)
                    else: put(v if wall == "left" else W - v, y + .03, uu, turn)
                u += wide + R.uniform(0, .012); run -= 1
        y += gap

def counter(x0, x1, z, m, top, h=1.0, deep=.6):
    box((x0 + x1) / 2, 0, z, x1 - x0, h, deep, m); box((x0 + x1) / 2, h, z, x1 - x0 + .08, .05, deep + .1, top)
    n = int((x1 - x0) / .55)
    for i in range(n): box(x0 + (i + .5) * (x1 - x0) / n, .15, z - deep / 2 - .008, (x1 - x0) / n - .1, h - .3, .015, m)
def till(x, y, z): box(x, y, z, .3, .12, .3, mat((.04, .04, .045), .4)); box(x, y + .15, z, .3, .22, .03, mat((.03, .03, .03), .3), .2); box(x, y + .17, z - .02, .26, .17, .012, mat((.3, .5, .65), .3, 0, .8), .2)
def stool(x, z, seat): disc(x, .72, z, .18, seat, .07, (0, 0, 0)); box(x, 0, z, .04, .7, .04, mat((.5, .5, .5), .25, 1)); ring(x, .25, z, .15, .012, mat((.5, .5, .5), .25, 1)); disc(x, .015, z, .2, mat((.4, .4, .4), .3, 1), .03, (0, 0, 0))
def table(x, z, wood):
    disc(x, .74, z, .36, wood, .04, (0, 0, 0)); box(x, 0, z, .06, .72, .06, mat((.03, .03, .03))); disc(x, .015, z, .22, mat((.03, .03, .03)), .03, (0, 0, 0))
    for s in (-1, 1): chair(x + s * .55, z + .05, s, wood)
    turned("vase", VASE, x, .76, z, mat((.6, .6, .55), .3), .5)
def chair(x, z, s, wood):
    box(x, .44, z, .4, .04, .4, wood)
    for a in (-.17, .17):
        for b in (-.17, .17): box(x + a, 0, z + b, .035, .45 if a * s < 0 else .9, .035, wood)
    for y in (.6, .75, .88): box(x + s * .17, y, z, .025, .05, .36, wood)
def plant(x, y, z, s=1.0, pot=(.35, .15, .08)):
    turned("pot", POT, x, y, z, mat(pot, .8), s)
    for i in range(60):
        a, r, h = R.uniform(0, 6.28), R.uniform(.02, .26) * s, R.uniform(.05, .8) * s
        o = ball(x + r * math.cos(a), y + .24 * s + h * .62, z + r * math.sin(a), .085 * s, mat((R.uniform(.02, .07), R.uniform(.10, .22), .03), .5)); o.scale = (.03 * s, .06 * s, .12 * s); o.rotation_euler = (R.uniform(-1, 1), R.uniform(-1, 1), a)
def frame(x, y, z, w, h, col, art, wall=0):
    if wall == 0: box(x, y, z, w, h, .03, mat(col, .4)); box(x, y + .04, z - .018, w - .08, h - .08, .01, mat(art, .6))
    else: box(x, y, z, .03, h, w, mat(col, .4)); box(x - .018 * wall, y + .04, z, .01, h - .08, w - .08, mat(art, .6))
def board(x, y, z, w, h, cols=2):  # chalk menu: strokes, no words
    box(x, y, z, w + .08, h + .08, .03, mat((.25, .14, .06), .5)); box(x, y + .04, z - .018, w, h, .012, mat((.025, .028, .026), .9))
    for c in range(cols):
        yy = y + h - .1
        while yy > y + .12:
            u = x - w / 2 + .08 + c * w / cols
            for k in range(R.randint(2, 4)):
                l = R.uniform(.05, .14); 
                if u + l < x - w / 2 + (c + 1) * w / cols - .15: box(u + l / 2, yy, z - .026, l, .022, .003, mat((.7, .68, .6), .9))
                u += l + .025
            box(x - w / 2 + (c + 1) * w / cols - .1, yy, z - .026, .06, .022, .003, mat((.75, .6, .3), .9)); yy -= .085
def figure(x, z, y0=0.0, cloth=None, s=1.0, turn=0.0):  # shop dummy
    skin = mat((.55, .5, .45), .35); cloth = cloth or mat(hue(.6, .35), .85); low = mat(hue(.3, .15), .9)
    def e(dx, y, r, sx, sy, sz, m): o = ball(x + dx * s, y0 + y * s, z, r * s, m); o.scale = (r * sx * s, r * sy * s, r * sz * s)
    e(0, 1.70, .092, .85, 1, 1.25, skin); link(lathe("neck", [(.05, 1.44), (.045, 1.62)]), skin, (x, z, y0), (s, s, s))
    coat = [(.17, .60), (.175, .80), (.15, 1.04), (.175, 1.26), (.19, 1.38), (.17, 1.46), (.10, 1.51), (.055, 1.53)] if R.random() < .5 else [(.15, .92), (.145, 1.04), (.17, 1.26), (.185, 1.38), (.165, 1.46), (.10, 1.51), (.055, 1.53)]
    link(lathe("coat%d" % len(coat), coat, 24), cloth, (x, z, y0), (s, .62 * s, s)); link(lathe("hips", [(.10, .74), (.145, .84), (.15, .95), (.13, 1.03)], 20), low, (x, z, y0), (s, .66 * s, s))
    for k in (-1, 1):
        link(lathe("arm", [(.030, .86), (.036, .92), (.045, 1.12), (.052, 1.34), (.048, 1.42), (.02, 1.47)], 12), cloth, (x + k * .195 * s, z, y0), (s, s, s), (0, k * .03, 0)); e(k * .20, .82, .03, 1, 1, 1.9, skin)
        link(lathe("leg", [(.052, .06), (.056, .30), (.068, .50), (.082, .84)], 14), low, (x + k * .075 * s, z, y0), (s, s, s)); e(k * .075, .04, .05, 1, 1.9, .7, mat((.03, .02, .02), .4))
def rail(x0, x1, z, y=1.5, wall=None):
    chrome = mat((.6, .6, .6), .2, 1)
    if wall is None:
        box((x0 + x1) / 2, y, z, x1 - x0, .03, .03, chrome)
        for x in (x0, x1): box(x, 0, z, .03, y, .03, chrome)
        u = x0 + .06
        while u < x1 - .06: h = R.uniform(.65, 1.05); box(u, y - .06 - h, z, R.uniform(.03, .06), h, R.uniform(.4, .5), mat(hue(.55, .4), .9), R.uniform(-.1, .1)); u += R.uniform(.05, .075)
    else:
        X = .32 if wall == "left" else W - .32; box(X, y, (x0 + x1) / 2, .03, .03, x1 - x0, chrome); u = x0 + .06
        while u < x1 - .06: h = R.uniform(.65, 1.05); box(X, y - .06 - h, u, R.uniform(.4, .5), h, R.uniform(.03, .06), mat(hue(.55, .4), .9)); u += R.uniform(.05, .075)
def washer(x, z, turn):  # turn 0 faces the street, 1 faces left, -1 faces right
    white = mat((.68, .7, .71), .3); f = {0: (0, -1), 1: (-1, 0), -1: (1, 0)}[turn]; rot = (math.pi / 2, 0, 0) if turn == 0 else (0, math.pi / 2, 0)
    box(x, .1, z, .64, .95, .64, white); box(x, 0, z, .6, .1, .6, mat((.1, .1, .1)))
    X, Z = x + f[0] * .33, z + f[1] * .33
    ring(X, .52, Z, .2, .035, mat((.55, .56, .58), .2, 1), rot); disc(X, .52, Z, .19, mat((.03, .045, .06), .05), .02, rot)
    for k in range(4): ball(X + f[0] * -.01 + (R.uniform(-.1, .1) if turn == 0 else 0), .45 + R.uniform(-.04, .06), Z + (R.uniform(-.1, .1) if turn else 0), .06, mat(hue(.5, .5), .9))
    box(X, .92, Z, *((.5, .08, .01) if turn == 0 else (.01, .08, .5)), mat((.12, .14, .2), .4)); ball(X, .96, Z, .02, mat((.2, .9, .4), 1, 0, 6))
def crate(x, y, z, col, w=.5, tilt=True):
    wood = mat((.42, .27, .13), .8)
    box(x, y, z, w, .02, .36, wood)
    for s in (-1, 1):
        for k in (0, .09): box(x, y + k, z + s * .18, w, .07, .015, wood); box(x + s * w / 2, y + k, z, .015, .07, .36, wood)
    for i in range(int(w / .085)):
        for k in range(4): ball(x - w / 2 + .05 + i * .085, y + .15 + R.uniform(-.01, .03), z - .13 + k * .088, .043, mat(tuple(c * R.uniform(.8, 1.15) for c in col), .4))
def tyres(x, z, n, y=0): [ (ring(x + R.uniform(-.02, .02), y + .1 + i * .2, z, .25, .095, mat((.022, .022, .024), .75)), ) for i in range(n)]
def rack_tyres(a, b, y, wall):
    u = a
    while u < b:
        X = .3 if wall == "left" else W - .3; ring(X, y, u, .24, .09, mat((.022, .022, .024), .75), (math.pi / 2, 0, 0)); u += .21
FRUIT = [(.55, .12, .02), (.5, .03, .02), (.6, .42, .04), (.14, .3, .04), (.5, .25, .02), (.25, .02, .06)]

def bakery():
    shell(grained((.60, .48, .33), 1, 1, 1, .9, .1), grained((.30, .18, .09), 1.2, 9, 1), dado=grained((.10, .16, .14), 8, 8, .8, .5, .2))
    dark = grained((.24, .13, .06), 12, 12, 1); counter(1.6, 5.2, 3.0, dark, mat((.6, .57, .52), .2)); till(4.8, 1.05, 3.0)
    shelves(2.0, 5.1, "back", ["loaves", "jars", "loaves"], 1.9, .36, .9); board(1.15, 1.5, D - .03, 1.2, 1.2)
    for i in range(3): box(2.0 + i * .75, 1.05, 2.9, .7, .02, .4, mat((.7, .7, .7), .2, 1)); [goods("loaves", 0, 0, 1)[1](1.75 + i * .75 + k * .2, 1.07, 2.85, 0) for k in range(3)]
    for x, z in ((.9, 1.3), (.95, 2.6), (4.4, 1.1)): table(x, z, dark)
    for x in (1.2, 2.6, 4.0): pendant(x, 2.25, 2.4)
    for z in (1.0, 2.2, 3.4): frame(.04, 1.35, z, .5, .65, (.05, .04, .03), hue(.5, .4), -1); frame(W - .04, 1.35, z, .7, .5, (.05, .04, .03), hue(.5, .4), 1)
    light(W / 2, H - .05, 2, 4, 2, 60, (1, .8, .55))
def grocer():
    shell(mat((.62, .64, .6), .9), grained((.42, .42, .40), 2, 2, 2, .35, .12))
    metal = mat((.62, .62, .6), .4); shelves(.1, 4.3, "left", ["boxes", "cans", "jars", "bottles", "boxes"], 2.0, .36, .15, metal); shelves(.1, 4.3, "right", ["boxes", "cans", "jars", "boxes"], 2.0, .36, .15, metal)
    for i in range(4):  # chilled cabinets glowing at the back
        x = .8 + i * 1.3; box(x, .1, D - .1, 1.25, 2.1, .1, mat((.75, .82, .85), 1, 0, .9))
        for y in (.3, .72, 1.14, 1.56):
            box(x, y, D - .3, 1.2, .02, .35, metal); u = x - .55
            while u < x + .5: w, p = goods(R.choice(["bottles", "bottles", "boxes", "cans"]), 0, 0, .33); p(u + w / 2, y + .02, D - .38, 0); u += w + .01
        for s in (-1, 1): box(x + s * .62, 0, D - .32, .06, 2.3, .5, mat((.12, .12, .13), .4))
        box(x, 2.2, D - .32, 1.3, .22, .5, mat((.10, .28, .16), .5))
    for x in (1.95, 3.55):  # an island of low shelves
        box(x, 0, 2.3, .5, 1.25, 1.9, metal)
        for y in (.2, .55, .9, 1.25):
            u = 1.4
            while u < 3.2: w, p = goods(R.choice(["boxes", "cans", "boxes"]), 0, 0, .3); [p(x + s * .3, y, u, s) for s in (-1, 1)]; u += .16
        u = x - .2
        for y in (.2, .55, .9):
            for k in range(3): goods("boxes", 0, 0, .3)[1](x - .17 + k * .17, y, 1.28, 0)
    tube_lights(power=75)
def bar():
    shell(grained((.16, .06, .04), 1, 1, 1, .8, .25), grained((.14, .07, .035), 1.2, 9, 1, .35), (.12, .09, .08), grained((.10, .05, .025), 9, 9, .7, .4))
    dark = grained((.13, .06, .03), 10, 10, 1, .3); counter(.5, 4.6, 3.1, dark, mat((.22, .11, .05), .12), 1.08)
    box(2.6, .95, D - .03, 3.9, 1.5, .02, mat((1, .55, .22), 1, 0, 1.1)); shelves(.6, 4.6, "back", ["bottles"], 1.45, .4, .95, dark, .26, mat((1, .55, .22), 1, 0, .7))
    for i in range(6): stool(.9 + i * .68, 2.45, mat((.25, .03, .02), .35))
    for i in range(5): pendant(.9 + i * .85, 2.1, 3.0, (.35, .22, .06), 14, (1, .6, .28))
    for k in range(4): box(3.9 + k * .13, 1.13, 3.0, .04, .28, .04, mat((.55, .4, .1), .2, 1))
    for x, z in ((.9, 1.2), (4.6, 1.2)): table(x, z, dark)
    for z in (.9, 2.0): frame(.04, 1.3, z, .7, .5, (.2, .13, .04), hue(.5, .3), -1); frame(W - .04, 1.3, z, .6, .8, (.2, .13, .04), hue(.5, .3), 1)
    ring(W - .06, 2.2, 3.2, .28, .02, mat((1, .08, .15), 1, 0, 14), (0, math.pi / 2, 0)); box(W - .06, 2.18, 3.2, .02, .03, .9, mat((.1, .6, 1), 1, 0, 10))
    light(2.7, 3.1, 2, 3, 2, 22, (1, .6, .35))
def laundry():
    shell(mat((.52, .62, .64), .7), mat((.55, .55, .52), .3), check=mat((.20, .27, .30), .3))
    for i in range(6): washer(.75 + i * .8, D - .36, 0); box(.75 + i * .8, 1.25, D - .3, .74, .8, .5, mat((.66, .68, .7), .35)); disc(.75 + i * .8, 1.65, D - .56, .24, mat((.03, .04, .05), .08)); ring(.75 + i * .8, 1.65, D - .57, .25, .03, mat((.6, .6, .6), .2, 1), (math.pi / 2, 0, 0))
    for i in range(5): washer(.36, .5 + i * .72, -1)
    for i in range(3): washer(W - .36, 1.9 + i * .72, 1)
    box(2.8, .42, 1.8, 2.2, .06, .45, mat((.55, .33, .13), .4)); [box(x, 0, 1.8, .06, .42, .4, mat((.3, .3, .3), .3, 1)) for x in (1.9, 3.7)]
    for x in (2.2, 3.2): crate(x, .48, 1.8, (.6, .6, .65), .42)
    frame(W - .04, 1.3, .9, 1.0, 1.1, (.1, .2, .3), (.75, .72, .62), 1); box(2.7, 2.35, D - .02, 3.4, .35, .03, mat((.08, .25, .42), .5)); tube_lights(power=70)
def books():
    shell(grained((.42, .36, .26), 1, 1, 1, .9, .1), grained((.25, .13, .06), 1.2, 9, 1))
    wood = grained((.27, .15, .07), 9, 9, 1); shelves(.05, 5.45, "back", ["books"], 2.55, .34, .1, wood); shelves(.1, 4.3, "left", ["books"], 2.55, .34, .1, wood); shelves(.1, 4.3, "right", ["books"], 2.55, .34, .1, wood)
    for x, z in ((1.7, 1.6), (3.8, 1.6), (2.7, 3.0)):
        box(x, .72, z, 1.2, .05, .7, wood); [box(x + a * .55, 0, z + b * .3, .06, .72, .06, wood) for a in (-1, 1) for b in (-1, 1)]
        for i in range(5):
            for k in range(3):
                y = .77
                for n in range(R.randint(1, 7)): h = R.uniform(.02, .045); box(x - .46 + i * .23, y, z - .22 + k * .22, .15, h, .2, mat(hue(.65, .45), .6), R.uniform(-.15, .15)); y += h
    box(4.9, 0, 3.4, .03, 2.4, .5, wood, .2)
    for x in (1.3, 2.75, 4.2): pendant(x, 2.35, 1.9, (.08, .14, .11), 24, (1, .76, .48))
    light(W / 2, H - .05, 2, 4, 2.4, 75, (1, .8, .56))
def hardware():
    shell(mat((.5, .5, .46), .9), grained((.28, .27, .26), 2, 2, 2, .7, .25)); steel = mat((.12, .22, .36), .45, .3)
    shelves(.1, 4.3, "left", ["paint", "boxes", "paint", "cans"], 2.2, .42, .12, steel, .4)
    peg = grained((.45, .32, .18), 20, 20, 20, .8, .1); box(3.2, .9, D - .02, 4.4, 1.9, .03, peg)
    for i in range(34):  # hand tools on a board
        x, y = 1.15 + (i % 12) * .36 + R.uniform(-.03, .03), 1.0 + (i // 12) * .62; m = mat(R.choice([(.6, .6, .62), (.5, .06, .03), (.6, .35, .03), (.05, .05, .06)]), .35, .5); h = R.uniform(.25, .48)
        box(x, y, D - .06, .035, h, .025, mat((.4, .22, .09), .5)); box(x, y + h, D - .06, R.uniform(.06, .2), .06, .04, m)
        if i % 5 == 0: ring(x + .12, y + .2, D - .06, .1, .015, m, (math.pi / 2, 0, 0))
    rack_tyres(.4, 4.2, .45, "right"); rack_tyres(.4, 4.2, 1.15, "right"); rack_tyres(.4, 4.2, 1.85, "right"); [box(W - .3, y - .28, 2.2, .5, .04, 4.2, steel) for y in (.45, 1.15, 1.85)]
    counter(1.4, 3.9, 3.3, mat((.33, .10, .04), .5), mat((.45, .43, .4), .3)); till(3.4, 1.05, 3.3)
    for x, z, n in ((2.0, 1.9, 5), (2.65, 1.7, 3), (4.1, 1.5, 6)): tyres(x, z, n)
    for i in range(6): turned("paint", PAINT, 1.2 + (i % 3) * .24, .0 + (i // 3) * .22, .9, mat((.45, .45, .46), .3, .8), 1.15)
    tube_lights((.92, .97, 1), 75)
def clothes():
    shell(mat((.62, .56, .5), .9), grained((.36, .26, .17), 1.2, 9, 1, .4))
    rail(.4, 4.2, 0, 1.75, "left"); rail(.4, 4.2, 0, 1.75, "right"); rail(1.3, 2.5, 2.1); rail(3.1, 4.3, 2.7)
    for y in (2.0, 2.35): [box(X, y, 2.3, .4, .03, 3.9, mat((.35, .22, .12), .5)) for X in (.22, W - .22)]
    for i in range(18):
        for X in (.22, W - .22): h = R.uniform(.08, .24); box(X, 2.03, .5 + i * .2, .3, h, .17, mat(hue(.5, .4), .9))
    for x in (1.0, 2.0): box(x, .5, D - .02, .75, 1.7, .03, mat((.2, .12, .06), .4)); box(x, .56, D - .04, .63, 1.58, .01, mat((.75, .77, .78), .03, 1))
    figure(2.9, D - .6, .15); figure(3.6, D - .55, .15); figure(4.35, D - .6, .15); box(3.6, 0, D - .55, 2.2, .15, .8, mat((.6, .58, .55), .5))
    box(2.8, 0, 1.2, 1.0, .75, .6, mat((.55, .5, .44), .5)); [box(2.45 + (i % 4) * .24, .75 + (i // 4) * .05, 1.2, .2, .05, .3, mat(hue(.5, .4), .9)) for i in range(12)]
    for x in (1.2, 2.75, 4.3):
        for z in (1.0, 2.2, 3.4): disc(x, H - .01, z, .07, mat((1, .85, .65), 1, 0, 22), .02, (0, 0, 0)); light(x, H - .04, z, .3, .3, 15, (1, .84, .64))
def barber():
    shell(mat((.55, .6, .58), .8), mat((.6, .58, .54), .25), check=mat((.04, .04, .045), .25), dado=mat((.32, .05, .045), .4))
    for i in range(3):
        x = 1.0 + i * 1.7; box(x, .85, D - .22, 1.3, .05, .4, mat((.6, .58, .55), .2)); box(x, 1.05, D - .03, 1.05, 1.15, .03, mat((.3, .18, .08), .4)); box(x, 1.1, D - .05, .95, 1.05, .01, mat((.78, .8, .8), .02, 1))
        for k in range(5): [ball(x + s * .58, 1.12 + k * .25, D - .06, .035, mat((1, .82, .6), 1, 0, 14)) for s in (-1, 1)]
        for k in range(7): w, p = goods(R.choice(["bottles", "jars"]), 0, 0, .25); p(x - .5 + k * .15, .9, D - .22, 0)
        red = mat((.35, .03, .025), .3); chrome = mat((.6, .6, .6), .18, 1); z = 3.0
        disc(x, .02, z, .3, chrome, .04, (0, 0, 0)); box(x, 0, z, .12, .45, .12, chrome); box(x, .45, z, .55, .14, .52, red); box(x, .6, z - .24, .5, .62, .12, red); box(x, 1.25, z - .24, .26, .16, .1, red)
        [box(x + s * .31, .72, z, .07, .05, .45, chrome) for s in (-1, 1)]; box(x, .2, z + .45, .4, .04, .2, chrome)
    for i in range(4): chair(.4, .6 + i * .55, -1, mat((.2, .1, .05), .5)); frame(.04, 1.35, .6 + i * .75, .5, .65, (.04, .04, .04), hue(.4, .4), -1)
    for i in range(3): frame(W - .04, 1.35, .7 + i * .9, .55, .7, (.04, .04, .04), hue(.4, .4), 1)
    plant(5.0, 0, 1.0, 1.2); light(W / 2, H - .06, 1.4, 3, 1, 90, (1, .9, .75)); light(W / 2, H - .06, 3.2, 4, .6, 75, (1, .9, .75))

def ledge(h=.55, m=None): box(W / 2, 0, .5, W, h, .5, m or grained((.30, .19, .10), 1, 6, 1)); return h
def d_bakery():
    y = ledge()
    for i in range(7):
        x = .5 + i * .75
        if i % 3 == 2: plant(x, y, .5, .7); continue
        h = R.choice([.18, .34, .5]); box(x, y, .5, .5, h, .4, mat((.5, .38, .24), .6)); [goods("loaves", 0, 0, 1)[1](x - .14 + k * .15, y + h + (.0 if k < 3 else .09), .42, 0) for k in range(3)]
        if i % 2: turned("jar", JAR, x + .32, y, .4, mat((.4, .3, .1), .15), 1.7)
def d_grocer():
    ledge(.35)
    for i in range(9): crate(.35 + i * .6, .36, .4, FRUIT[i % 6], .54); crate(.35 + i * .6, .62, .6, FRUIT[(i + 2) % 6], .54) if i % 4 != 3 else None
    for i in range(3): box(.9 + i * 1.8, 1.75, .5, .5, .7, .01, mat(R.choice([(.65, .1, .05), (.7, .5, .06), (.08, .25, .12)]), .7)); box(.9 + i * 1.8, 1.95, .49, .36, .2, .01, mat((.8, .78, .7), .7))
def d_bar():
    y = ledge(.6); plant(.6, y, .5, .8); plant(4.9, y, .5, .9)
    for i in range(9): turned("bottle", BOTTLE, 1.6 + i * .22 + R.uniform(-.03, .03), y, .5, mat(R.choice([(.02, .10, .03), (.14, .06, .01), (.35, .3, .2)]), .1), R.uniform(1, 1.5))
    ring(4.0, 2.0, .5, .26, .018, mat((1, .12, .06), 1, 0, 8), (math.pi / 2, 0, 0)); [box(4.0, 1.92 + k * .07, .5, .3 - k * .06, .025, .02, mat((1, .55, .1), 1, 0, 8)) for k in range(3)]
def d_laundry():
    y = ledge(.4, mat((.5, .52, .52), .5)); plant(.5, y, .5, .9); plant(3.4, y, .5, .7, (.5, .5, .5))
    for i in range(5): w, p = goods("boxes", 0, 0, .4); p(1.4 + i * .3, y, .5, 0)
    box(4.6, 1.5, .5, .55, .75, .01, mat((.75, .73, .66), .8)); [box(4.6, 1.6 + k * .09, .49, .4 - .05 * (k % 3), .03, .01, mat((.1, .2, .4), .8)) for k in range(6)]
def d_books():
    y = ledge(.6)
    for i in range(14):
        x = .3 + i * .38; h = R.uniform(.24, .34)
        if i % 5 == 4:
            for k in range(6): box(x, y + k * .04, .5, .24, .038, .18, mat(hue(.65, .5), .6), R.uniform(-.2, .2))
        else:
            up = R.choice([0, 0, .22]); box(x, y, .55, .3, up, .2, mat((.5, .4, .28), .6)) if up else None
            o = box(x, y + up, .5, .22, h, .035, mat(hue(.75, .5), .5)); box(x, y + up + h * .55, .478, .15, h * .2, .004, mat((.75, .7, .55), .6))
def d_hardware():
    y = ledge(.4)
    for g in range(4):
        x = .55 + g * 1.4
        if g % 2 == 0:
            for r in range(4): [turned("paint", PAINT, x - .33 + (k + r * .5) * .22, y + r * .22, .5, mat(hue(.75, .45), .4, .2), 1.1) for k in range(4 - r)]
        else: tyres(x, .5, 3, y); box(x + .55, y, .45, .4, .24, .22, mat((.45, .04, .03), .35)); box(x + .55, y + .27, .45, .2, .03, .04, mat((.1, .1, .1)))
    for s in (0, .4): box(4.95 + s, y, .55, .05, 1.8, .04, mat((.6, .6, .6), .3, 1))
    for k in range(6): box(5.15, y + .2 + k * .28, .55, .4, .03, .05, mat((.6, .6, .6), .3, 1))
def d_clothes():
    y = ledge(.35, mat((.55, .52, .48), .5))
    for x in (.6, 1.45, 3.3, 4.2, 5.0): figure(x, .5, y, s=R.uniform(.98, 1.04))
    box(2.4, y, .5, .7, .4, .4, mat((.35, .22, .12), .5)); [box(2.25 + k * .3, y + .4, .5, .2, .12, .28, mat(hue(.5, .3), .5)) for k in range(2)]
def d_barber():
    y = ledge(.55); plant(.5, y, .5, .9); plant(5.0, y, .5, .7)
    for i in range(8): turned("bottle", BOTTLE, 1.3 + i * .16, y, .5, mat(R.choice([(.05, .2, .3), (.3, .15, .03), (.5, .5, .45)]), .15), 1.1)
    for i in range(3): frame(3.0 + i * .62, y, .5, .5, .65, (.04, .04, .04), hue(.4, .4))

def flat(seed):  # a home, 3 x 3 x 3.4 metres
    global W, H, D
    R.seed(seed); walls = [(.55, .47, .34), (.38, .45, .43), (.5, .33, .26), (.52, .52, .47)][seed % 4]
    shell(grained(walls, 1, 1, 1, .9, .08), grained((.25, .14, .07), 1.2, 9, 1), (.72, .70, .66)); wood = grained((.25, .13, .06), 9, 9, 1)
    if seed % 2 == 0: shelves(.1, 1.2, "back", ["books", "books", "vases", "boxes"], 1.8, .36, .1, wood); frame(2.1, 1.35, D - .03, .9, .65, (.08, .05, .03), hue(.5, .5))
    else: box(1.5, 0, D - .3, 2.4, .9, .55, mat((.6, .58, .52), .5)); box(1.5, .9, D - .3, 2.5, .04, .6, wood); box(1.5, 1.6, D - .18, 2.4, .7, .34, mat((.55, .53, .47), .5)); [goods(R.choice(["jars", "bottles", "vases"]), 0, 0, .3)[1](.5 + k * .24, .94, D - .3, 0) for k in range(9)]
    sofa = mat(hue(.5, .35), .95); box(1.8, .15, 2.1, 1.7, .3, .8, sofa); box(1.8, .15, 2.45, 1.7, .75, .2, sofa); [box(1.8 + s * .85, .15, 2.1, .18, .55, .8, sofa) for s in (-1, 1)]; [box(1.4 + k * .8, .46, 2.25, .36, .34, .14, mat(hue(.6, .5), .9), .2) for k in range(2)]
    plant(.35, 0, 1.6, 1.2); frame(.04, 1.4, 2.2, .7, .6, (.06, .05, .04), hue(.5, .5), -1); box(W - .25, 0, 1.6, .45, 1.9, .9, wood)
    if seed % 2: pendant(1.5, 2.2, 1.6, (.5, .45, .35), 26, (1, .78, .5))
    else: box(2.75, 0, 2.9, .03, 1.5, .03, mat((.05, .05, .05))); turned("shade", SHADE, 2.75, 1.45, 2.9, mat((1, .75, .45), 1, 0, 3), 1.3); light(2.6, 1.4, 2.6, .3, .3, 14, (1, .74, .44))
    light(1.5, H - .05, 1.7, 1.6, 1.6, 34, (1, .82, .58))

SIGNS = ["NINE LAMPS BAKERY", "MILL STREET CAFE", "CORNER GROCER", "HARBOUR FOODS", "THE LOW BEAM", "THE IRON KETTLE", "FOUNDRY LAUNDRY", "SUDS & SPIN", "DOCKSIDE BOOKS", "THE BACK PAGE",
         "HOLT TYRES & TOOLS", "MASON HARDWARE", "THREAD & LOOM", "SECOND SLEEVE", "RAZOR ROW", "SHARP'S BARBERS"]

prefs = bpy.context.preferences.addons["cycles"].preferences; prefs.compute_device_type = "METAL"; prefs.get_devices()
for dev in prefs.devices: dev.use = dev.type == "METAL"
def clear():
    for o in list(bpy.data.objects): bpy.data.objects.remove(o)
def shoot(name, w, h, clear_film=False, samples=110):
    s = bpy.context.scene; s.render.engine = "CYCLES"; s.cycles.samples = samples; s.cycles.use_adaptive_sampling = True; s.cycles.device = "GPU"; s.cycles.use_denoising = True; s.cycles.max_bounces = 5
    s.render.resolution_x, s.render.resolution_y = w, h; s.render.film_transparent = clear_film; s.view_settings.view_transform = "Standard"
    s.render.image_settings.file_format = "PNG"; s.render.image_settings.color_mode = "RGBA" if clear_film else "RGB"; s.render.filepath = os.path.join(OUT, name + ".png")
    s.render.threads_mode = "FIXED"; s.render.threads = 6
    bpy.ops.render.render(write_still=True)
def camera(ortho=False, dist=CAM, w=W, cx=W / 2, cy=H / 2):
    c = bpy.data.cameras.new("c"); o = bpy.data.objects.new("c", c); bpy.context.collection.objects.link(o); bpy.context.scene.camera = o
    o.location = (cx, -dist, cy); o.rotation_euler = (math.pi / 2, 0, 0)
    if ortho: c.type = "ORTHO"; c.ortho_scale = w
    else: c.sensor_width = 36; c.lens = 36 * dist / w
    c.clip_start = .01

world = bpy.data.worlds.new("w"); bpy.context.scene.world = world; world.use_nodes = True
def ambient(v): world.node_tree.nodes["Background"].inputs[0].default_value = (v, v, v, 1)
NAMES = ["bakery", "grocer", "bar", "laundry", "books", "hardware", "clothes", "barber"]
for i, n in enumerate(NAMES):
    for pre in ("room_", "show_"):
        if (ONLY and pre + n not in ONLY) or (not ONLY and os.path.exists(os.path.join(OUT, "%s%d.png" % (pre, i)))): continue
        clear(); R.seed(i * 7 + 3)
        if pre == "room_":
            ambient(.10); globals()[n](); camera(); shoot("room_%d" % i, 1024, 596)
        else:
            ambient(.25); globals()["d_" + n](); light(W / 2, 3.1, -.6, 5, .5, 150, (1, .9, .75)); camera(True); shoot("show_%d" % i, 1024, 596, True)
if not ONLY or "flats" in ONLY:
    W, H, D = 3.0, 3.0, 3.4
    for k in range(4): clear(); ambient(0); flat(k); camera(dist=3.4, w=3.0, cx=1.5, cy=1.5); shoot("flat_%d" % k, 512, 512)
if not ONLY or "signs" in ONLY:
    clear(); ambient(0); fonts = [bpy.data.fonts.load(os.path.abspath(FONT + f)) for f in ("Anton-Regular.ttf", "Barlow-Bold.ttf")]
    white = mat((1, 1, 1), 1, 0, 1)
    for i, t in enumerate(SIGNS):
        cu = bpy.data.curves.new("t", "FONT"); cu.body = t; cu.font = fonts[i % 2]; cu.align_x = "CENTER"; cu.align_y = "CENTER"; cu.space_character = 1.12; cu.size = 1; cu.materials.append(white)
        o = bpy.data.objects.new("t", cu); bpy.context.collection.objects.link(o); bpy.context.view_layer.update()
        k = min(.74 / o.dimensions.y, 7.2 / o.dimensions.x); o.scale = (k, k, k); o.location = (4, 0, 15.5 - i); o.rotation_euler = (math.pi / 2, 0, 0)
    camera(True, 5, 16, 4, 8); shoot("signs", 1024, 2048, False, 24)
