"""Pictures for the billboards: every thing is modelled here from plain numbers, nothing is copied.
blender -b --factory-startup -P tools/signs/products.py -- <name,name,...> [samples] [scale]   (names: SHOTS below)"""
import bpy, math, os, random, sys
import numpy as np
from mathutils import Vector, Matrix
A = sys.argv[sys.argv.index("--") + 1:]
NAMES = A[0].split(","); NAME = ""; SAMPLES = int(A[1]) if len(A) > 1 else 40; SCALE = float(A[2]) if len(A) > 2 else 1.0
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "build", "art"); os.makedirs(OUT, exist_ok=True)
R = random.Random(7); scene = None

def mat(col, rough=.5, metal=0., glass=0., emit=0., coat=0., ior=1.45, noise=0., nscale=6., bump=0., bscale=40.):
    m = bpy.data.materials.new("m"); m.use_nodes = True; t = m.node_tree; b = t.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*col, 1); b.inputs["Roughness"].default_value = rough; b.inputs["Metallic"].default_value = metal
    b.inputs["Transmission Weight"].default_value = glass; b.inputs["IOR"].default_value = ior; b.inputs["Coat Weight"].default_value = coat
    if emit: b.inputs["Emission Color"].default_value = (*col, 1); b.inputs["Emission Strength"].default_value = emit
    if noise or bump:
        c = t.nodes.new("ShaderNodeTexCoord")
    if noise:
        n = t.nodes.new("ShaderNodeTexNoise"); n.inputs["Scale"].default_value = nscale; n.inputs["Detail"].default_value = 8
        r = t.nodes.new("ShaderNodeMix"); r.data_type = "RGBA"
        r.inputs["A"].default_value = (*[x * (1 - noise) for x in col], 1); r.inputs["B"].default_value = (*[min(1, x * (1 + noise)) for x in col], 1)
        t.links.new(c.outputs["Object"], n.inputs["Vector"]); t.links.new(n.outputs["Fac"], r.inputs["Factor"]); t.links.new(r.outputs["Result"], b.inputs["Base Color"])
    if bump:
        n = t.nodes.new("ShaderNodeTexNoise"); n.inputs["Scale"].default_value = bscale; n.inputs["Detail"].default_value = 6
        u = t.nodes.new("ShaderNodeBump"); u.inputs["Strength"].default_value = bump; u.inputs["Distance"].default_value = .01
        t.links.new(c.outputs["Object"], n.inputs["Vector"]); t.links.new(n.outputs["Fac"], u.inputs["Height"]); t.links.new(u.outputs["Normal"], b.inputs["Normal"])
    return m

def obj(name, v, f, m, smooth=True, at=(0, 0, 0), rot=(0, 0, 0), bevel=0., sub=0):
    me = bpy.data.meshes.new(name); me.from_pydata([tuple(p) for p in v], [], [tuple(q) for q in f]); me.validate(); me.update()
    o = bpy.data.objects.new(name, me); bpy.context.collection.objects.link(o); me.materials.append(m)
    o.location = at; o.rotation_euler = rot
    if smooth: me.shade_smooth()
    if bevel:
        b = o.modifiers.new("b", "BEVEL"); b.width = bevel; b.segments = 3; b.limit_method = "ANGLE"; b.harden_normals = True
    if sub:
        s = o.modifiers.new("s", "SUBSURF"); s.levels = s.render_levels = sub
    return o

def grid(P, closed_u=True, closed_v=False):
    nu, nv = P.shape[:2]; f = []
    for i in range(nu if closed_u else nu - 1):
        for j in range(nv if closed_v else nv - 1):
            a, b = (i + 1) % nu, (j + 1) % nv; f.append((i * nv + j, a * nv + j, a * nv + b, i * nv + b))
    return P.reshape(-1, 3), f

def lathe(prof, m, seg=96, **k):
    a = np.linspace(0, 2 * np.pi, seg, endpoint=False); p = np.array(prof, float)
    P = np.stack([np.outer(np.cos(a), p[:, 0]), np.outer(np.sin(a), p[:, 0]), np.tile(p[:, 1], (seg, 1))], -1)
    return obj("lathe", *grid(P), m, **k)

def box(c, s, m, bevel=.01, rot=(0, 0, 0)):
    x, y, z = [q / 2 for q in s]; v = [(i, j, k) for i in (-x, x) for j in (-y, y) for k in (-z, z)]
    f = [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)]
    return obj("box", v, f, m, False, c, rot, bevel)

def ball(c, r, m, s=(1, 1, 1), rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=40, ring_count=24, radius=r, location=c, rotation=rot); o = bpy.context.object; o.scale = s
    o.data.materials.append(m); o.data.shade_smooth(); return o

def rod(a, b, r, m, r2=None, seg=20):
    a, b = Vector(a), Vector(b); d = b - a; q = d.to_track_quat("Z", "Y").to_euler(); L = d.length; r2 = r if r2 is None else r2
    return lathe([(0, 0), (r, 0), (r2, L), (0, L)], m, seg, at=a, rot=q, smooth=False)

def curve(pts, r, m):
    c = bpy.data.curves.new("c", "CURVE"); c.dimensions = "3D"; c.bevel_depth = r; c.bevel_resolution = 5; s = c.splines.new("NURBS"); s.points.add(len(pts) - 1)
    for p, q in zip(s.points, pts): p.co = (*q, 1)
    s.use_endpoint_u = True; s.order_u = 4; c.resolution_u = 16; o = bpy.data.objects.new("c", c); bpy.context.collection.objects.link(o); c.materials.append(m); return o

def ground(o): o.is_shadow_catcher = True; return o

def area(at, to, size, watts, col=(1, 1, 1)):
    l = bpy.data.lights.new("l", "AREA"); l.size = size; l.energy = watts; l.color = col; o = bpy.data.objects.new("l", l); bpy.context.collection.objects.link(o)
    o.location = at; o.rotation_euler = (Vector(to) - Vector(at)).to_track_quat("-Z", "Y").to_euler()

def shoot(cam, to, lens, w, h, sky=(.75, .85, 1.), power=.7, expo=0.):
    c = bpy.data.cameras.new("c"); o = bpy.data.objects.new("c", c); bpy.context.collection.objects.link(o); scene.camera = o; c.lens = lens; c.clip_start = .01
    o.location = cam; o.rotation_euler = (Vector(to) - Vector(cam)).to_track_quat("-Z", "Y").to_euler()
    W = bpy.data.worlds.new("w"); scene.world = W; W.use_nodes = True; t = W.node_tree; bg = t.nodes["Background"]
    tc = t.nodes.new("ShaderNodeTexCoord"); s = t.nodes.new("ShaderNodeSeparateXYZ"); r = t.nodes.new("ShaderNodeValToRGB"); e = r.color_ramp.elements
    e[0].position = .42; e[0].color = (.16, .11, .07, 1); e[1].position = .56; e[1].color = (*[min(1, x * 1.05) for x in sky], 1); n = e.new(.5); n.color = (.9, .85, .75, 1)
    mp = t.nodes.new("ShaderNodeMapRange"); mp.inputs["From Min"].default_value = -1
    t.links.new(tc.outputs["Generated"], s.inputs[0]); t.links.new(s.outputs["Z"], mp.inputs[0]); t.links.new(mp.outputs[0], r.inputs[0]); t.links.new(r.outputs[0], bg.inputs[0]); bg.inputs[1].default_value = power
    s = scene; s.render.engine = "CYCLES"; s.cycles.device = "CPU"; s.cycles.samples = SAMPLES; s.cycles.use_denoising = True; s.cycles.max_bounces = 10; s.cycles.use_adaptive_sampling = True
    s.render.threads_mode = "FIXED"; s.render.threads = 4; s.render.film_transparent = True; s.cycles.film_transparent_glass = False; s.view_settings.view_transform = "AgX"; s.view_settings.look = "AgX - Punchy"; s.view_settings.exposure = expo
    s.render.resolution_x, s.render.resolution_y = int(w * SCALE), int(h * SCALE); s.render.image_settings.file_format = "PNG"; s.render.image_settings.color_mode = "RGBA"
    s.render.filepath = os.path.join(OUT, NAME + ".png"); bpy.ops.render.render(write_still=True)

def tyre_mesh(R0=.215, W=.082, H=.075, at=(0, 0, 0), rot=(0, 0, 0), nu=1080, nv=130):
    a = np.linspace(0, 2 * np.pi, nu, endpoint=False)[:, None]; t = np.linspace(-1, 1, nv)[None, :]
    th = t * np.radians(148); r = 1 + 0 * th                                           # carcass section, open at the bead
    x = W * np.sin(th) * np.where(np.abs(th) < 1.9, 1, .93 - .0 * th); z = H * np.cos(th) + H * .12 * np.exp(-(th / .8) ** 2)
    s = (a / (2 * np.pi) * 46) % 1; u = np.abs(th) / 1.35                              # tread: bent grooves, a centre line and shoulder cuts
    arm = (s - .55 * u ** .8 - np.where(th > 0, .5, 0)) % 1
    g = np.clip((.17 - np.abs(arm - .5)) / .04, 0, 1) * (u > .10) * (u < .92) * np.clip((u - .10) / .05, 0, 1)
    s2 = (a / (2 * np.pi) * 92 + np.where(th > 0, .25, .0)) % 1
    g = np.maximum(g, np.clip((.14 - np.abs(s2 - .5)) / .05, 0, 1) * (u > .78) * (u < 1.05))
    g = np.maximum(g, np.clip((.035 - np.abs(np.abs(th) - .62) ) / .012, 0, 1) * .8)
    rib = .0016 * (np.abs(np.abs(th) - 1.62) < .035) + .0022 * (np.abs(np.abs(th) - 2.2) < .05) + .0012 * ((np.abs(np.abs(th) - 1.9) < .15) & (((a / (2 * np.pi) * 180) % 1) < .5))
    k = 1 - g * .085 + rib / H
    rr = R0 + z * k + 0 * a; xx = x * k + 0 * a
    P = np.stack([xx, rr * np.cos(a), rr * np.sin(a)], -1); v, f = grid(P)
    return obj("tyre", v, f, mat((.018, .019, .021), .47, noise=.35, nscale=30, bump=.12, bscale=400), True, at, rot)

def tyre():
    tyre_mesh(rot=(0, 0, math.radians(38)), at=(0, 0, .29))
    tyre_mesh(rot=(math.radians(84), math.radians(4), .3), at=(.33, .22, .075), nu=900)
    area((-1.2, -1.4, 1.5), (0, 0, .3), .9, 60); area((1.5, -.6, .9), (0, 0, .3), .5, 45, (.7, .85, 1)); area((.3, 1.2, 1.4), (0, 0, .3), .8, 70, (1, .85, .6))
    shoot((-.35, -1.75, .52), (.1, 0, .27), 62, 860, 860)

STEEL = lambda: mat((.78, .79, .80), .16, 1., bump=.05, bscale=9)
def coffee():
    st = STEEL(); T = .0012
    # the glass (tumbler) with a rolled lip, standing in its bowl
    o = [(0, 0), (.026, 0), (.0275, .002), (.0285, .03), (.0325, .075), (.0355, .094), (.0385, .1005), (.0392, .1025), (.038, .1035), (.036, .1015), (.034, .094), (.031, .075), (.027, .03), (.0255, .003), (0, .003)]
    lathe(o, st, at=(0, 0, .012))
    b = [(0, 0), (.036, 0), (.038, .002), (.0395, .008), (.050, .020), (.0545, .040), (.0555, .047), (.0625, .0495), (.0635, .051), (.0625, .052), (.0548, .0498), (.053, .040), (.0485, .0215), (.037, .009), (0, .008)]
    lathe(b, st)
    foam = mat((.63, .40, .21), .62, noise=.25, nscale=120, bump=.9, bscale=260)
    a = np.linspace(0, 2 * np.pi, 80, endpoint=False); r = np.linspace(0, 1, 26); Z = .103 + .011 * np.sqrt(np.clip(1 - r ** 2.6, 0, 1))
    P = np.stack([np.outer(np.cos(a), r * .0352), np.outer(np.sin(a), r * .0352), np.tile(Z, (80, 1))], -1); P[..., 2] += np.random.RandomState(1).rand(80, 26) * .0007
    obj("foam", *grid(P), foam)
    bub = mat((.78, .56, .34), .2, coat=.6)
    for i in range(70):
        q, rr = R.random() * 6.283, math.sqrt(R.random()) * .033; ball((rr * math.cos(q), rr * math.sin(q), .103 + .011 * math.sqrt(max(0, 1 - (rr / .0352) ** 2.6))), R.uniform(.0006, .0022), bub)
    liq = mat((.16, .055, .02), .12, coat=.5); lathe([(0, .030), (.0515, .030)], liq)
    bean = mat((.10, .035, .014), .33, noise=.4, nscale=60); 
    for i in range(34):
        q = R.uniform(-2.9, .6); d = R.uniform(.075, .155); c = (d * math.cos(q) * 1.15, d * math.sin(q) * .62 - .008, .0045); rot = (R.uniform(-.5, .5), R.uniform(-.5, .5), R.random() * 6.28)
        v = []; n = 26; mm = 14
        th = np.linspace(0, 2 * np.pi, n, endpoint=False)[:, None]; ph = np.linspace(.001, np.pi - .001, mm)[None, :]
        X = .0078 * np.cos(ph) + 0 * th; Y = .0054 * np.sin(ph) * np.cos(th); Zz = .0042 * np.sin(ph) * np.sin(th); Zz = np.where(Zz < 0, Zz, Zz * .9) - .0016 * np.exp(-(Y / .0007) ** 2) * (Zz > 0)
        obj("bean", *grid(np.stack([X, Y, Zz], -1)), bean, at=c, rot=rot)
    ground(lathe([(0, -.0005), (.6, -.0005)], mat((.45, .20, .08), .4)))
    area((-.35, -.35, .42), (0, 0, .06), .22, 4.2, (1, .93, .82)); area((.4, -.12, .28), (0, 0, .06), .12, 2.2, (1, .8, .55)); area((0, .42, .3), (0, 0, .07), .3, 3)
    shoot((0, -.56, .265), (0, 0, .054), 68, 900, 800, (1, .92, .8), .42, -.25)

def paint():
    cols = [(.86, .10, .28), (.98, .62, .05), (.05, .52, .58), (.50, .13, .55)]; W = mat((.9, .88, .82), .7); dark = mat((.05, .08, .11), .15, coat=.6)
    x = -4.4
    for i, c in enumerate(cols):
        w, h = [2.7, 2.35, 2.9, 2.3][i], [3.1, 4.1, 2.75, 3.7][i]; m = mat(c, .55, noise=.08, nscale=2); X = x + w / 2; y = R.uniform(-.2, .3)
        box((X, 1.6 + y, h / 2), (w - .04, 3, h), m, .02); d = y + .1
        box((X, y + .02, h + .02), (w + .12, .26, .14), W, .02)
        for k in range(int(w / .24)): lathe([(.0, 0), (.05, 0), (.035, .06), (.06, .16), (.035, .28), (.05, .34), (0, .34)], W, 14, at=(x + .16 + k * (w - .3) / (int(w / .24) - 1), y + .02, h + .08))
        box((X, y + .02, h + .46), (w + .06, .2, .09), W, .02)
        for k in range(2 if w > 2.5 else 1):
            wx = X + (k - .5) * 1.25 if w > 2.5 else X + .3
            for z in ([.95, 2.35] if h < 3.3 else [.95, 2.55]):
                if z + .5 > h: continue
                box((wx, y + .09, z), (.72, .06, .86), W, .015); box((wx, y + .06, z), (.58, .06, .72), dark, .005); box((wx, y - .12, z + .56), (.95, .42, .07), W, .015)
                for q in range(5): rod((wx - .24 + q * .12, y + .02, z - .36), (wx - .24 + q * .12, y + .02, z + .36), .012, W, seg=8)
        x += w
    tank = mat((.03, .03, .035), .5); lathe([(0, 0), (.42, 0), (.45, .1), (.43, .2), (.45, .3), (.43, .4), (.45, .5), (.43, .62), (.2, .74), (.2, .8), (0, .8)], tank, 40, at=(-3.8, 1.2, 3.35))
    for q in (-.3, .3): rod((-3.8 + q, 1.2, 3), (-3.8 + q, 1.2, 3.36), .04, W)
    # washing on the line
    rod((-1.55, .8, 4.1), (-1.55, .8, 5.2), .025, W); rod((.35, .8, 4.1), (.35, .8, 5.2), .025, W); curve([(-1.55, .8, 5.15), (-.6, .8, 5.02), (.35, .8, 5.15)], .01, W)
    # the neighbour, leaning on his parapet
    sk = mat((.36, .18, .10), .55); hair = mat((.012, .01, .01), .5); sh = mat((.95, .93, .86), .8); P = (1.75, .12, 3.25)
    ball((P[0], P[1] + .12, P[2] + .05), .36, sh, (1, .7, 1.1)); ball((P[0] - .05, P[1] - .08, P[2] + .60), .235, sk, (.88, .92, 1.08), (.15, 0, .3)); ball((P[0] - .04, P[1] - .02, P[2] + .73), .235, hair, (.95, .95, .72), (.1, 0, 0))
    for s in (-1, 1):
        ball((P[0] - .10 + s * .085, P[1] - .275, P[2] + .645), .042, mat((.95, .95, .95), .3)); ball((P[0] - .115 + s * .085, P[1] - .312, P[2] + .645), .021, hair)
        ball((P[0] - .10 + s * .065, P[1] - .30, P[2] + .505), .062, hair, (1.35, .5, .42), (0, s * .35, 0)); ball((P[0] - .1 + s * .22, P[1] - .05, P[2] + .60), .05, sk, (.5, .8, 1.2))
        curve([(P[0] + s * .3, P[1], P[2] + .2), (P[0] + s * .48, P[1] - .1, P[2] + .02), (P[0] + s * .22, P[1] - .26, P[2] - .0 + .02)], .075, sk)
    ball((P[0] - .105, P[1] - .315, P[2] + .575), .042, sk, (.8, .9, 1.2))
    # big open tin in front, its paint running out
    B = (-2.3, -2.2, 0); lathe([(0, 0), (.62, 0), (.66, .03), (.66, 1.32), (.70, 1.36), (.66, 1.40), (.60, 1.36), (.60, .3), (0, .3)], mat((.75, .76, .77), .25, 1), at=B)
    lathe([(.664, .22), (.668, .24), (.668, 1.14), (.664, 1.16)], mat((.93, .91, .84), .5), at=B); lathe([(.670, .5), (.672, .51), (.672, .82), (.670, .83)], mat((.62, .03, .22), .5), at=B)
    pk = mat((.90, .06, .30), .16, coat=.8); lathe([(0, 1.30), (.60, 1.30)], pk, at=B)
    for q, L in ((-1.1, .75), (-1.45, 1.12), (-1.8, .5), (-.75, .38), (-2.15, .9)):
        c, s = math.cos(q), math.sin(q); curve([(B[0] + c * .55, B[1] + s * .55, 1.30), (B[0] + c * .72, B[1] + s * .72, 1.46), (B[0] + c * .705, B[1] + s * .705, 1.2), (B[0] + c * .70, B[1] + s * .70, 1.35 - L)], .065, pk); ball((B[0] + c * .70, B[1] + s * .70, 1.35 - L), .085, pk, (1, 1, 1.3))
    H = curve([(B[0] - .67, B[1], 1.2), (B[0] - .85, B[1] - .5, 1.0), (B[0], B[1] - 1.0, .75), (B[0] + .85, B[1] - .5, 1.0), (B[0] + .67, B[1], 1.2)], .016, STEEL())
    # brush lying across
    box((-.7, -2.4, .12), (.55, .13, .2), mat((.8, .8, .8), .3, 1), .02, (0, 0, .4)); box((-1.15, -2.59, .12), (.5, .11, .19), pk, .04, (0, 0, .4)); box((.0, -2.1, .12), (1.0, .11, .13), mat((.55, .28, .08), .4, coat=.5), .05, (0, 0, .4))
    area((-6, -9, 9), (0, 0, 2), 3, 1700, (1, .95, .85)); area((7, -5, 5), (0, 0, 2), 3, 500, (.8, .9, 1))
    shoot((-.2, -14.5, 3.0), (.15, 0, 2.35), 47, 1300, 860, (.75, .85, 1), .40, -.25)

def oil():
    st = mat((.62, .63, .65), .24, 1., noise=.1, nscale=30); pin = mat((.45, .46, .48), .3, 1); gold = mat((.70, .42, .10), .28, 1.)
    n = 16; pr = .0127; r = pr / (2 * math.sin(math.pi / n)) 
    # sprocket
    k = 32 * n; a = np.linspace(0, 2 * np.pi, k, endpoint=False); f = (a / (2 * np.pi) * n) % 1; e = r + .0030 - .0076 * np.exp(-((f - .5) / .24) ** 2)
    ring = lambda q, y: np.stack([q * np.cos(a), y + 0 * a, q * np.sin(a)], -1)
    P = np.stack([ring(e * 0 + r * .42, -.0018), ring(e - .0006, -.0018), ring(e, -.0012), ring(e, .0012), ring(e - .0006, .0018), ring(e * 0 + r * .42, .0018)], 1); v, F = grid(P, True, True); obj("sp", v, F, gold, False)
    holes = mat((.02, .06, .05), .8)
    for i in range(5): lathe([(0, 0), (.0062, 0)], holes, 40, at=(r * .67 * math.cos(i * 1.2566), -.00185, r * .67 * math.sin(i * 1.2566)), rot=(math.pi / 2, 0, 0)); 
    lathe([(0, .004), (.007, .004), (.0095, .003), (.0095, -.004), (0, -.004)], st, 6, rot=(math.pi / 2, 0, 0), smooth=False)
    pts = []
    off = math.pi / n
    pts = [((r) * math.cos(off + i * 2 * math.pi / n), r * math.sin(off + i * 2 * math.pi / n)) for i in range(-1, 9)]
    x0, z0 = pts[0]; lead = [(x0 + .0008 * j - .0001 * j * j * 0, z0 - pr * j) for j in range(6, 0, -1)]; x1, z1 = pts[-1]; tail = [(x1 - .0008 * j, z1 - pr * j) for j in range(1, 8)]
    pts = lead + pts + tail
    def plate(p, q, y, m):
        d = Vector((q[0] - p[0], q[1] - p[1])); L = d.length; an = math.atan2(d.y, d.x); o = []; m0 = 14
        for i in range(m0 + 1): t = math.pi / 2 + math.pi * i / m0; o.append((.0056 * math.cos(t), .0056 * math.sin(t)))
        o.append((L * .5, -.0040))
        for i in range(m0 + 1): t = -math.pi / 2 + math.pi * i / m0; o.append((L + .0056 * math.cos(t), .0056 * math.sin(t)))
        o.append((L * .5, .0040)); c, s = math.cos(an), math.sin(an); N = len(o)
        v = [(p[0] + x * c - z * s, y + w, p[1] + x * s + z * c) for w in (-.0007, .0007) for x, z in o]
        obj("pl", v, [tuple(range(N)), tuple(range(2 * N - 1, N - 1, -1))] + [(i, i + N, (i + 1) % N + N, (i + 1) % N) for i in range(N)], m, False, bevel=.00025)
    for i in range(len(pts) - 1):
        y = .0036 if i % 2 else .0053
        for s in (-1, 1): plate(pts[i], pts[i + 1], s * y, st)
    for x, z in pts:
        lathe([(0, -.0068), (.0019, -.0068), (.0021, -.0064), (.0021, .0064), (.0019, .0068), (0, .0068)], pin, 24, at=(x, 0, z), rot=(math.pi / 2, 0, 0)); lathe([(.0042, -.0027), (.0042, .0027)], st, 30, at=(x, 0, z), rot=(math.pi / 2, 0, 0))
    amber = mat((1., .52, .04), .02, glass=.85, ior=1.47, coat=.5); d = []
    for i in range(41):
        t = i / 40; th = math.pi * t; d.append((.0125 * math.sin(th) * math.sin(th / 2) ** 1.5 * 1.15, .036 * (1 + math.cos(th)) / 2 - .002))
    lathe(d, amber, 72, at=(.001, -.004, r + .021))
    ball((.012, -.010, r + .0135), .0021, amber); ball((-.013, -.008, r + .017), .0016, amber)
    area((-.12, -.18, .16), (0, 0, .03), .06, .55, (1, .95, .85)); area((.16, -.1, .06), (0, 0, .02), .05, .28, (.6, .9, 1)); area((0, .14, .15), (0, 0, .06), .1, .5, (1, .85, .5))
    shoot((-.045, -.30, .062), (0, 0, .024), 88, 780, 900, (.8, 1, .95), .8)

def soda():
    gl = mat((.72, .95, .90), .015, glass=1., ior=1.46); T = .0032
    o = [(0, 0), (.027, 0), (.0305, .002), (.0315, .006), (.0315, .098), (.030, .110), (.0215, .122), (.0165, .130), (.0165, .137), (.0225, .145), (.0235, .156), (.0205, .168), (.0150, .180), (.0135, .196), (.0165, .198), (.0172, .204), (.0165, .210), (.0140, .212)]
    n = [(x - T if x > .004 else 0, z) for x, z in o[::-1]]; n[-1] = (0, .004); n[-2] = (.024, .004); n[-3] = (.0275, .006)
    lathe(o + n[0:], gl, 96)
    liq = mat((.80, .97, .55), .0, glass=1., ior=1.33); lathe([(0, .0045), (.0272, .0045), (.0280, .008), (.0280, .098), (.0266, .108), (.0182, .120), (.0132, .129), (.0132, .1365), (.0185, .145), (.0190, .150), (0, .150)], liq, 96)
    ball((.0, 0, .1585), .0088, mat((.02, .22, .75), .02, glass=.55, coat=1)); lathe([(.0138, .197), (.0175, .197), (.0185, .200), (.0185, .206), (.0138, .206)], mat((.85, .12, .05), .5))
    bu = mat((1, 1, 1), .0, glass=1., ior=1.0 / 1.2)
    for i in range(60):
        q, rr = R.random() * 6.28, .027 * math.sqrt(R.random()); ball((rr * math.cos(q), rr * math.sin(q), R.uniform(.012, .105)), R.uniform(.0005, .0014), bu)
    dr = mat((.9, 1, 1), .0, glass=1., ior=1.33)
    for i in range(170):
        q, z = R.uniform(-3.4, .3), R.uniform(.006, .098); s = R.uniform(.0006, .0019); ball((.0316 * math.cos(q), .0316 * math.sin(q), z), s, dr, (1, 1, 1.35))
    ice = mat((.93, .98, 1), .06, glass=1., ior=1.31, bump=.35, bscale=60)
    for c, s, rz in (((-.056, -.004, .013), .026, .4), ((.058, -.012, .012), .024, -.5), ((-.040, -.040, .010), .020, .9), ((.040, -.046, .009), .018, .2), ((.075, .018, .013), .026, 1.1), ((-.083, .012, .011), .022, 1.4)): box(c, (s, s, s), ice, .003, (R.uniform(-.25, .25), R.uniform(-.25, .25), rz))
    # half a lime, cut face forward
    y = mat((.30, .52, .05), .4, bump=.4, bscale=90); fl = mat((.72, .86, .28), .25, coat=.4, noise=.15, nscale=90); wh = mat((.92, .95, .78), .5); L = Matrix.Rotation(-.25, 4, "Z") @ Matrix.Rotation(1.35, 4, "X")
    at = (.066, -.052, .024); r = .023
    pr = [(0, -r)] + [(r * math.cos(t), r * math.sin(t)) for t in np.linspace(-1.5, 0, 16)] + [(r * .93, .0005), (0, .0005)]
    lathe(pr[:-2], y, 60, at=at, rot=L.to_euler()); lathe([(r, 0), (r * .92, .0006), (0, .0006)], wh, 60, at=at, rot=L.to_euler())
    for i in range(9):
        a0 = i * 2 * math.pi / 9; p = [(0.0025, 0)] + [(r * .86, t) for t in np.linspace(-.29, .29, 8)]; v = [(q * math.cos(a0 + t), q * math.sin(a0 + t), .0010) for q, t in p]; obj("seg", v, [tuple(range(len(v)))], fl, False, at, L.to_euler())
    ground(lathe([(0, -.0004), (.6, -.0004)], mat((.45, .78, .88), .3)))
    area((-.22, -.2, .3), (0, 0, .1), .12, 2.0); area((.25, -.05, .2), (0, 0, .1), .10, 1.2, (.75, .95, 1)); area((.0, .30, .12), (0, 0, .1), .22, 2.6, (.85, 1, .95))
    shoot((.02, -.62, .165), (.0, 0, .102), 84, 720, 940, (.55, .85, 1), .40, -.3)

def cement():
    # a filled paper sack: soft box, pinched at its sewn ends
    def sack(at, rot, m):
        nu, nv = 120, 90; a = np.linspace(0, 2 * np.pi, nu, endpoint=False)[:, None]; t = np.linspace(-1, 1, nv)[None, :]; q = np.random.RandomState(int(abs(at[0]) * 99) + 3)
        full = (1 - np.abs(t) ** 7) ** .55; X = np.sign(np.cos(a)) * np.abs(np.cos(a)) ** .45 * .25 * (1 - .05 * (1 - full)); Y = np.sign(np.sin(a)) * np.abs(np.sin(a)) ** .72 * (.008 + .075 * full); Z = t * .36 + 0 * a
        for k in range(26):
            f, p, g = q.uniform(8, 40), q.uniform(0, 6.3), q.uniform(-22, 22); amp = .0021 * (.35 + np.abs(t) ** 2 * 2.2); Y = Y + amp * np.sin(X * f + Z * g + p) * np.sign(Y); 
        P = np.stack([X, Y, Z], -1); v, f = grid(P); f += [tuple(i * nv for i in range(nu))[::-1], tuple(i * nv + nv - 1 for i in range(nu))]
        o = obj("sack", v, f, m, True, at, rot); 
        for z in (-.335, .335):
            for i in range(24): 
                b = box((0, 0, 0), (.012, .021, .003), mat((.75, .2, .1), .8), .001); b.parent = o; b.location = (-.23 + i * .02, 0, z)
        return o
    paper = mat((.66, .55, .38), .85, noise=.12, nscale=9, bump=.25, bscale=60); grey = mat((.52, .44, .32), .85, noise=.15, nscale=9, bump=.25, bscale=60)
    sack((0, -.05, .372), (-.10, 0, .10), paper); sack((.52, .10, .10), (math.pi / 2, 0, 1.45), grey); sack((.55, .08, .245), (math.pi / 2, 0, 1.65), paper)
    blk = mat((.50, .48, .45), .95, noise=.22, nscale=25, bump=.7, bscale=90)
    for r in range(4):
        for i in range([5, 4, 4, 3][r]):
            x = -.86 + i * .41 + (.2 if r % 2 else 0) + (.41 if r == 3 else 0); box((x, .52 + R.uniform(-.004, .004), .1 + r * .205), (.40, .2, .195), blk, .008)
    # the bent wheel that lost
    rub = mat((.02, .02, .022), .6); st = STEEL(); C = Vector((-.62, .18, .29)); rot = Matrix.Rotation(.35, 3, "Z")
    ring = lambda rad: [tuple(C + rot @ Vector(((rad - .10 * max(0, math.cos(t - 1.0)) ** 5 - .05 * max(0, math.cos(t - 2.6)) ** 6) * math.cos(t), .05 * math.sin(2 * t), (rad - .10 * max(0, math.cos(t - 1.0)) ** 5) * math.sin(t)))) for t in np.linspace(0, 2 * math.pi, 72)]
    a, b = ring(.27), ring(.225); curve(a, .036, rub); curve(b, .012, st); lathe([(0, -.04), (.03, -.04), (.03, .04), (0, .04)], st, 24, at=C, rot=(math.pi / 2, 0, .35))
    for i in range(0, 72, 3): rod(C + Vector((.02 * math.cos(i), 0, .02 * math.sin(i))), b[i], .0022, st, seg=6)
    # rock
    rk = mat((.34, .29, .25), .95, noise=.35, nscale=6, bump=.9, bscale=14)
    for c, s in (((.33, -.24, .05), (.15, .1, .09)), ((-.36, -.22, .04), (.11, .09, .07)), ((.88, -.12, .07), (.16, .12, .12)), ((-.95, -.05, .03), (.09, .08, .06))):
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=3, radius=1, location=c); o = bpy.context.object; q = np.random.RandomState(int(abs(c[0]) * 100)); D = q.normal(size=(9, 3)); D /= np.linalg.norm(D, axis=1)[:, None]
        for v in o.data.vertices:
            for d in D: k = v.co.dot(Vector(d)) - .78; v.co -= Vector(d) * max(0, k)
            v.co = Vector([v.co[i] * s[i] for i in range(3)])
        o.data.materials.append(rk)
    ground(lathe([(0, -.002), (4, -.002)], mat((.55, .48, .38), .95)))
    area((-1.5, -2.2, 2.4), (0, 0, .4), .8, 95, (1, .94, .82)); area((2, -1, 1.2), (0, 0, .4), .8, 40, (.75, .85, 1))
    shoot((.05, -3.0, .86), (.05, 0, .40), 51, 1080, 820, (.75, .85, 1), .38, -.35)

def radio():
    body = mat((.80, .10, .06), .28, coat=.7); cream = mat((.93, .86, .68), .45); st = STEEL(); blk = mat((.015, .015, .018), .5); Y = -.105
    box((0, 0, .50), (1.05, .20, .62), body, .05); box((0, Y + .012, .50), (.97, .03, .54), cream, .03)
    lathe([(0, 0), (.185, 0), (.20, .008), (.205, .018), (.19, .022), (0, .022)], st, 72, at=(-.23, Y - .002, .47), rot=(math.pi / 2, 0, 0)); lathe([(0, .023), (.175, .023)], blk, 72, at=(-.23, Y - .002, .47), rot=(math.pi / 2, 0, 0))
    for i in range(-9, 10):
        for j in range(-9, 10):
            x, z = i * .0185 + (.00925 if j % 2 else 0), j * .0162
            if x * x + z * z < .0275: lathe([(.0052, 0), (.0085, 0), (.0085, .002), (.0052, .002)], st, 12, at=(-.23 + x, Y - .0255, .47 + z), rot=(math.pi / 2, 0, 0))
    box((.24, Y - .006, .60), (.42, .02, .13), mat((.95, .75, .30), .3, emit=.5), .01); 
    for i in range(17): box((.055 + i * .023, Y - .017, .615), (.003, .004, .05 if i % 4 == 0 else .028), blk, 0)
    box((.27, Y - .02, .60), (.006, .006, .115), mat((.8, .05, .03), .4, emit=.6), 0)
    for x, r in ((.12, .055), (.27, .055), (.40, .034)): lathe([(0, .05), (r * .8, .05), (r * .92, .045), (r, .0), (0, 0)], st if r > .04 else blk, 36, at=(x, Y - .004, .40), rot=(math.pi / 2, 0, 0)); box((x, Y - .056, .40 + r * .5), (.006, .005, r * .7), blk, 0)
    curve([(-.44, 0, .80), (-.44, 0, .99), (-.30, 0, 1.0), (.30, 0, 1.0), (.44, 0, .99), (.44, 0, .80)], .020, blk); rod((.47, .04, .80), (.86, .10, 1.42), .008, st, .004); ball((.86, .10, 1.42), .011, st)
    # four lanes run out of the loudspeaker, all of them full
    tar = mat((.055, .057, .065), .8, noise=.2, nscale=30); wh = mat((.92, .9, .82), .6); n = 40; L, Rr, ln = [], [], [[], [], []]
    def way(t): 
        z = .47 * (1 - t) ** 2.6 + .03; return Vector((-.23 + .30 * t ** 1.3, Y - .02 - 1.02 * t, z)), .085 + .47 * t
    v = []; 
    for i in range(n + 1): c, w = way(i / n); v += [c + Vector((-w, 0, 0)), c + Vector((w, 0, 0)), c + Vector((-w, 0, -.02)), c + Vector((w, 0, -.02))]
    f = [q for i in range(n) for q in ((i * 4, i * 4 + 1, i * 4 + 5, i * 4 + 4), (i * 4 + 2, i * 4 + 6, i * 4 + 7, i * 4 + 3), (i * 4, i * 4 + 4, i * 4 + 6, i * 4 + 2), (i * 4 + 1, i * 4 + 3, i * 4 + 7, i * 4 + 5))]; obj("road", v, f, tar, True)
    for l in (-1, 0, 1):
        for i in range(0, n, 2):
            a, wa = way(i / n); b, wb = way((i + 1) / n); u = Vector((0, 0, .003)); k = .035
            obj("ln", [a + u + Vector((wa * (l * .5 - k * .5), 0, 0)), a + u + Vector((wa * (l * .5 + k * .5), 0, 0)), b + u + Vector((wb * (l * .5 + k * .5), 0, 0)), b + u + Vector((wb * (l * .5 - k * .5), 0, 0))], [(0, 1, 2, 3)], wh, False)
    pal = [(.95, .62, .05), (.05, .35, .65), (.90, .90, .86), (.10, .50, .28), (.75, .10, .10), (.45, .70, .80), (.55, .2, .5)]; gl = mat((.02, .03, .04), .1, coat=.8); lamp = mat((1, .9, .6), .3, emit=3)
    for l in range(4):
        t = .30 + .06 * (l % 2)
        while t < .97:
            c, w = way(t); c2, _ = way(min(1, t + .02)); s = w * .5; x = c.x + w * (-.75 + l * .5); d = (c2 - c); ang = math.atan2(-d.z, -d.y) if d.y else 0; k = R.random(); e = bpy.data.objects.new("e", None); bpy.context.collection.objects.link(e); parts = []
            m = mat(R.choice(pal), .3, coat=.6); W2 = s * .70
            def P(c0, s0, mm, bv=.006): o = box(c0, s0, mm, bv); parts.append(o)
            if k < .35: yl = mat((.95, .68, .05), .35, coat=.5); ln2 = s * .95; P((0, 0, .32 * s), (W2 * .8, ln2, .42 * s), yl, .02 * s); P((0, .06 * s, .72 * s), (W2 * .78, ln2 * .8, .42 * s), blk, .10 * s); P((0, -ln2 * .43, .66 * s), (W2 * .62, .03 * s, .30 * s), gl, .01)
            elif k < .72: ln2 = s * 1.45; P((0, 0, .30 * s), (W2, ln2, .32 * s), m, .07 * s); P((0, .08 * s, .58 * s), (W2 * .84, ln2 * .52, .30 * s), gl, .08 * s); P((0, .08 * s, .73 * s), (W2 * .74, ln2 * .40, .03 * s), m, .01)
            else: ln2 = s * 1.9; P((0, 0, .66 * s), (W2 * 1.05, ln2, 1.05 * s), m, .05 * s); P((0, -ln2 * .5, .86 * s), (W2 * .9, .03 * s, .42 * s), gl, .01); P((0, 0, .9 * s), (W2 * 1.07, ln2 * .86, .28 * s), gl, .01)
            for sx in (-1, 1):
                P((sx * W2 * .32, -ln2 * .5, .32 * s), (.10 * s, .03 * s, .09 * s), lamp, .01)
                for sy in (-1, 1): q = lathe([(0, -.05 * s), (.15 * s, -.05 * s), (.15 * s, .05 * s), (0, .05 * s)], blk, 18, at=(sx * W2 * .44, sy * ln2 * .32, .15 * s), rot=(0, math.pi / 2, 0)); parts.append(q)
            for o in parts: o.parent = e
            e.location = (x, c.y, c.z + .002); e.rotation_euler = (math.atan2(d.z, d.y) + math.pi if d.y < 0 else 0, 0, R.uniform(-.09, .09)); t += (ln2 + s * R.uniform(.16, .30)) / 1.05
    area((-1.3, -2.0, 1.9), (0, -.3, .4), .7, 75, (1, .95, .88)); area((1.6, -1.2, 1.0), (0, -.3, .3), .5, 45, (1, .7, .9)); area((0, 1.2, 1.8), (0, 0, .6), .8, 60, (.7, .8, 1))
    shoot((.18, -3.1, 1.28), (.10, -.38, .52), 58, 960, 900, (.8, .8, 1), .45, -.2)

import time
for NAME in NAMES:
    t = time.time(); bpy.ops.wm.read_factory_settings(use_empty=True); scene = bpy.context.scene; R.seed(7)
    try: globals()[NAME](); print("DONE", NAME, round(time.time() - t, 1), flush=True)
    except Exception as e: import traceback; traceback.print_exc()
