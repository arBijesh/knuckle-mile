"""Original light commuter single "Ottam Kaalai 200" (kaalai = bull): small leaning cylinder, slim tank with bull shoulders and a
painted horn, one long flat seat, small faired lamp between two horn-shaped lights, thin tyres on plain alloy wheels, closed chain
case, alloy grab handles, one short silencer. Race kit: bar brace, sump guard, slider blocks, number field, steel brake hoses.
Blender +Y = forward, +X = rider's right."""
import json
from kmparts import *
from bike_naked import shock
import bike_classic as K
from bike_classic import move, far, lug, nut, fins, drum_hub
NAME = 'km_commuter'; TREAD = 'road'; CENTRE = (0, 0, .55)
COL = {'paint_primary': (.012, .050, .250), 'paint_secondary': (.80, .345, .012)}
RIDE = dict(seat=(0, -.265, .787), grip=(.318, .278, 1.016), gax=(.130, -.047, -.004), peg=(.205, -.070, .335))
SEATTOP = (0, -.265, .785); TAIL = (.142, -.760, .838)
CAST = (.90, .89, .87); GUN = (.42, .41, .40); BLACK = (.075, .075, .078); INK = (.115, .115, .12)
PIVOT = (-.150, .350); TOP, FOOT = (-.515, .6790), (-.595, .3826)       # swing arm bolt; rear spring mounts, 0.307 m apart as BikeVisual.SHOCK_LONG expects
SL, SW, SH = 'Slider', 'Swing', 'Shock'

def word(name, hull, y0, z0, size, slope, s, th, m, v, lod=1):
    """a whole shaped word laid on the bodywork; s = side. Letters come from shape_word.swift and are never set one by one"""
    loops = json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'bike_commuter_word.json')))[name]; cu = bpy.data.curves.new(name, 'CURVE'); cu.dimensions = '2D'; cu.fill_mode = 'BOTH'; cu.extrude = th / 2
    w = max(p[0] for l in loops for p in l) / 2
    for l in loops:
        q = cu.splines.new('POLY'); q.points.add(len(l) - 1); q.use_cyclic_u = True
        for p, c in zip(q.points, l): p.co = ((c[0] - w) * size, (c[1] - .28) * size, 0, 1)
    t = bpy.data.objects.new(name, cu); bpy.context.scene.collection.objects.link(t); me = bpy.data.meshes.new_from_object(t.evaluated_get(bpy.context.evaluated_depsgraph_get())); bpy.data.objects.remove(t)
    P = np.array([tuple(p.co) for p in me.vertices]); c, k = math.cos(slope), math.sin(slope); y = y0 + s * P[:, 0] * c; z = z0 + s * P[:, 0] * k + P[:, 1]; x = hull.side(y, z, *v) + th / 2 + P[:, 2]
    for p, a, b, d in zip(me.vertices, x, y, z): p.co = (s * a, b, d)
    me.materials.clear(); me.materials.append(mat(m)); o = bpy.data.objects.new('text', me); bpy.context.scene.collection.objects.link(o)
    bm = bmesh.new(); bm.from_mesh(me); bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-6); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.to_mesh(me); bm.free()
    o['group'] = 'Body'; o['lod'] = lod; o['uvd'] = False; o['tint'] = (0, 0, 0); parts.append(o); return o

def soft(P, n=4): return [V((p.x, p.y)) for p in catmull([(*q, 0) for q in P], n, True)]       # closed outline without corners
def words(s, size, m, group='Body', lod=0, depth=.0008):
    """text() with rounder letters, for the big ones. Lies flat round the origin: the caller places it"""
    cu = bpy.data.curves.new('t', 'FONT'); cu.body = s; cu.size = size; cu.extrude = depth; cu.align_x = 'CENTER'; cu.align_y = 'CENTER'; cu.resolution_u = 5
    t = bpy.data.objects.new('t', cu); bpy.context.scene.collection.objects.link(t); me = bpy.data.meshes.new_from_object(t.evaluated_get(bpy.context.evaluated_depsgraph_get())); bpy.data.objects.remove(t); me.materials.clear(); me.materials.append(mat(m))
    o = bpy.data.objects.new('text', me); bpy.context.scene.collection.objects.link(o); o['group'] = group; o['lod'] = lod; o['uvd'] = False; o['tint'] = (0, 0, 0); parts.append(o); return o
def peg(at, side, L=.098):
    at = V(at); d = V((side, -.10, .08)).normalized(); prof = [(0, 0), (.0110, 0)]
    for i in range(6): h = .006 + (L - .012) * i / 6; w = (L - .012) / 6; prof += [(.0092, h), (.0120, h + w * .25), (.0120, h + w * .65)]
    lathe(prof + [(.0092, L - .006), (.0124, L - .004), (.0124, L), (0, L)], d, at, 12, 'rubber', 'Body', 1, smooth=30, name='peg')

# ---------------------------------------------------------------- wheels
def wheels(g):
    for G, y, z, R, w, cr, rw, x0 in (('WheelF', g.yf, g.zf, .302, .0420, .027, .029, 0), ('WheelR', g.yr, g.zr, .312, .0500, .032, .034, 0)):
        tyre(G, y, z, R, w, .2286, cr, 84, rep=9); tint(GUN); rim(G, y, z, .2286, rw, 'metal_dark', 66)
        spokes(G, y, z, .040 if G == 'WheelF' else .076, .210, 5, 'metal_dark', 'V', PI / 2 + (0 if G == 'WheelF' else .3), .034, .024); tint()
        tube([(0, y - .010, z + .214), (0, y - .008, z + .188)], .0035, 'metal', G, 0, smooth_path=False); parts[-1].name = 'valve'
        for s in (1, -1):
            r = .2286 + (R - cr - .2286) * .52; ring_text('MILESTONE CITY', r, .0125, s * w * .955, y, z, 2.2, G); ring_text('OTTAM', r, .0125, s * w * .955, y, z, 5.2, G)
    G, y, z = 'WheelF', g.yf, g.zf
    tint(GUN); hub(G, y, z, [(.011, -.050), (.036, -.050), (.043, -.046), (.043, -.036), (.031, -.028), (.030, 0), (.031, .028), (.040, .034), (.040, .042), (.030, .048), (.011, .048)], 'metal_dark'); tint(); disc(G, y, z, -.056, .120, .078, nh=6)
    far(lathe([(.120, .003), (.120, -.003), (.078, -.003), (.078, .003), (.120, .003)], (1, 0, 0), (-.056, y, z), 14, 'metal', G, 2))
    drum_hub('WheelR', g.yr, g.zr, .076, -.054, .054, .013)

# ---------------------------------------------------------------- front end
def fork(g):
    xl = .086; Y1, Y2 = .480, .650; F = 'Fork'
    for s in (1, -1):
        p = g.fk(s * xl, 0, 0)
        lathe([(0, -.036), (.014, -.036), (.0195, -.029), (.0215, -.010), (.0215, .235), (.0235, .241), (.0245, .247), (.0245, .272), (.0230, .277), (.0180, .279)], g.a, p, 28, 'metal', SL, 2, name='lower leg')
        lathe([(.0245, .2715), (.0258, .273), (.0258, .286), (.0200, .292), (.0158, .293)], g.a, p, 26, 'rubber', SL, 1, name='dust seal')
        lathe([(.0155, .16), (.0155, Y2 + .006)], g.a, p, 24, 'chrome', F, 2, name='stanchion')
        lathe([(.0165, Y2 + .010), (.0205, Y2 + .012), (.0205, Y2 + .022), (.0175, Y2 + .026), (.0095, Y2 + .027), (.0085, Y2 + .031), (0, Y2 + .031)], g.a, p, 24, 'paint_secondary', F, 1, name='fork cap')
        plate(fillet([(-.020, -.018), (.022, -.018), (.025, .008), (.018, .036), (-.018, .036), (-.023, .008)], .011), .032, (p, g.f, g.a), [], .005, 3, 'metal', SL, 1, 'axle lug'); nut(g.fk(s * (xl + .016), 0, 0), (s, 0, 0), .0135, .012, SL, 'chrome', 1); bolt(g.fk(s * xl, .022, .010), g.f, .0045, SL, 'metal')
    n0 = len(parts); tube([g.fk(-xl - .012, 0, 0), g.fk(xl + .012, 0, 0)], .009, 'metal', F, 1, smooth_path=False)
    caliper(F, g.yf, g.zf, -.056, .120, 162, 46, 'metal_dark', .021, .046)
    plate(fillet([(-.014, .050), (-.056, .060), (-.066, .100), (-.048, .112), (-.014, .098)], .009), .009, (g.fk(-.081, 0, 0), g.f, g.a), [], .002, 1, 'metal', F, 1, 'caliper lug')
    # painted mudguard on two pairs of stays, with a bridge that also ties the legs together
    arch(F, g.yf, g.zf, .322, .0565, 58, 171, 'paint_primary', .040, taper=(.72, .84), pw=2.6, n=40, k=17, bev=.0022)
    for a in (150, 165):
        for s in (1, -1):
            t = math.radians(a); q = V((s * .0555, g.yf + .292 * math.cos(t), g.zf + .292 * math.sin(t))); tube([q, V((s * .066, g.yf + .18 * math.cos(t), g.zf + .18 * math.sin(t))), V((s * .074, g.yf - .018 + .020 * math.cos(t), g.zf + .030 * math.sin(t)))], .0038, 'metal_dark', F, 1, n=4, seg=8, name='stay')
            bolt(q + V((s * .001, 0, 0)), (s, 0, 0), .0055, F, 'chrome')
    B = [g.fk(s_ * x, fo, al) for s_, x, fo, al in ((1, .086, .020, .255), (1, .078, .026, .285), (1, .052, .026, .309), (1, 0, .024, .318), (-1, .052, .026, .309), (-1, .078, .026, .285), (-1, .086, .020, .255))]
    sweep(catmull(B, 5), lambda i, s: rrect(.007, .030, .003, 2), 'metal_dark', F, 1, up=g.f, name='fork brace')
    move(n0, SL)
    for al, th in ((Y1, .030), (Y2, .022)):
        plate(fillet([(-xl - .029, 0), (-xl - .018, .028), (-.045, .024), (.045, .024), (xl + .018, .028), (xl + .029, 0), (xl + .018, -.026), (.032, -g.off - .030), (-.032, -g.off - .030), (-xl - .018, -.026)], .016), th, (g.fk(0, 0, al), (1, 0, 0), g.f), [], .0045, 2, 'metal_dark', F, 2, 'yoke')
        for s in (1, -1): bolt(g.fk(s * (xl + .008), .027, al), g.f, .005, F)
    nut(g.fk(0, -g.off, Y2 + .011), g.a, .018, .012, F, 'chrome', 1)
    lathe([(.026, Y1 + .015), (.031, Y1 + .018), (.031, Y1 + .032), (.026, Y1 + .036), (.026, Y2 - .034), (.031, Y2 - .030), (.031, Y2 - .016), (.026, Y2 - .012)], g.a, g.fk(0, -g.off, 0), 30, 'metal_dark', 'Body', 2, name='headstock')

BZ = .952
def bar_at(t):
    """a point on the straight end of the right-hand bar, t metres from its bend"""
    d = V(RIDE['gax']).normalized(); return V(RIDE['grip']) + d * (t - .059)
def cockpit(g):
    F = 'Fork'; top = g.fk(0, -.004, .650); by = top.y + .006
    e, i = bar_at(.120), bar_at(-.075); P = [(-e.x, e.y, e.z), (-i.x, i.y, i.z), (-.142, by - .014, BZ + .046), (-.066, by, BZ), (.066, by, BZ), (.142, by - .014, BZ + .046), tuple(i), tuple(e)]
    tint(INK); tube(P, .0110, 'metal_dark', F, 2, n=6, seg=14, name='bar'); tint()
    for s in (1, -1):
        loft([[V((s * .042 + a, top.y + .010 + (by - top.y - .010) * t + b, top.z + .008 + (BZ - .008 - top.z - .008) * t)) for a, b in rrect(.028, .034, .008, 3)] for t in np.linspace(0, 1, 3)], 'metal_dark', F, 1, True, 40, 'riser'); box((.030, .036, .018), (s * .042, by, BZ + .008), None, 'metal_dark', F, 1, .005, 2)
        for a in (-.011, .011): bolt((s * .042, by + a, BZ + .017), (0, 0, 1), .0042, F)
        d = V((s * RIDE['gax'][0], RIDE['gax'][1], RIDE['gax'][2])).normalized(); p = bar_at(0); grip_set(V((s * p.x, p.y, p.z)), d, s, m_lever='metal', master=s > 0)
        mirror_glass((s * .350, p.y + .010, 1.180), (0, -1, .02), (s, 0, 0), .122, .078, F, [(s * .208, p.y + .038, 1.036), (s * .222, p.y + .056, 1.075), (s * .290, p.y + .052, 1.145)])
    # race kit: cross brace with a pad
    c0 = [V((s * .112, by - .007, BZ + .030)) for s in (-1, 1)]; tube(c0, .0065, 'metal_dark', F, 1, smooth_path=False); [box((.022, .022, .022), q, None, 'metal_dark', F, 1, .004) for q in c0]
    lathe([(0, -.058), (.0115, -.058), (.0145, -.054), (.0145, .054), (.0115, .058), (0, .058)], (1, 0, 0), (0, by - .007, BZ + .030), 24, 'paint_secondary', F, 1, name='bar pad')
    # clocks: one speed dial, one fuel dial, three tell-tales in a hooded pod
    n = V((0, -.62, .785)).normalized(); u = V((0, .785, .62)); c = V((0, .474, .986)); ol = fillet([(-.086, -.040), (-.062, -.048), (.062, -.048), (.086, -.040), (.090, .012), (.066, .046), (-.066, .046), (-.090, .012)], .020, 5)
    plate(ol, .040, (c - n * .023, (1, 0, 0), u), [], .007, 3, 'plastic', F, 2, 'clock pod'); plate([p * .90 for p in ol], .002, (c - n * .0022, (1, 0, 0), u), [], .0006, 1, 'plastic', F, 1, 'dial face')
    sweep([c + V((x, 0, 0)) + u * y + n * .006 for x, y in ((-.090, .004), (-.082, .030), (-.062, .046), (0, .049), (.062, .046), (.082, .030), (.090, .004))], lambda i, s: rrect(.004, .024, .0018, 2), 'plastic', F, 1, up=n, name='hood')
    for (x, dy, r, k) in ((-.030, .000, .0405, 13), (.050, .008, .0245, 5)):
        q = c + V((x, 0, 0)) + u * dy; lathe([(r + .001, -.006), (r + .0024, .002), (r + .001, .0052), (r - .0025, .0052), (r - .003, .001)], n, q, 40, 'chrome', F, 1, name='bezel'); lathe([(0, .0008), (r - .003, .0008)], n, q, 36, 'plastic', F, 1); lathe([(0, .0048), (r - .003, .0046)], n, q, 32, 'glass', F, 0)
        for i in range(k):
            a = math.radians(225 - 270 * i / (k - 1)); e_ = V((math.cos(a), 0, 0)) + u * math.sin(a); L = r * (.24 if i % 2 == 0 else .14); tube([q + n * .0012 + e_ * (r * .86 - L), q + n * .0012 + e_ * (r * .86)], .0007 if r > .03 else .0005, 'plate', F, 0, smooth_path=False, seg=4)
        a = math.radians(222 if r > .03 else 70); e_ = V((math.cos(a), 0, 0)) + u * math.sin(a); tube([q + n * .0022 - e_ * r * .15, q + n * .0022 + e_ * r * .72], .0009, 'light_brake', F, 0, smooth_path=False, seg=5); lathe([(0, .0038), (r * .09, .0034), (r * .11, .001)], n, q, 14, 'metal_dark', F, 0)
        if r > .03:
            for v, a in (('0', 225), ('40', 157), ('80', 90), ('120', 22), ('160', -45)): a = math.radians(a); text(v, .0075, (q + n * .0010 + (V((math.cos(a), 0, 0)) + u * math.sin(a)) * r * .50, (1, 0, 0), u), 'plate', F, 0, .0001)
    for i, m in enumerate(('light_signal', 'paint_primary', 'light_brake')): lathe([(0, .0022), (.0028, .0016), (.0034, 0)], n, c + V((.034 + i * .015, 0, 0)) - u * .031, 10, m, F, 0)
    return lamp(g)

LZ = .866
def lamp(g):
    """small cowl with a wide brow that ends in two horns of light"""
    F = 'Fork'; lean = lambda z: (z - LZ) * -.10
    A = [(-.030, -.092), (.030, -.092), (.066, -.066), (.089, .010), (.114, .066), (.090, .086), (0, .062, 0), (-.090, .086), (-.114, .066), (-.089, .010), (-.066, -.066)]       # cowl
    B = [(-.026, -.066), (.026, -.066), (.050, -.050), (.068, -.004), (.074, .024), (.056, .038), (0, .038, 0), (-.056, .038), (-.074, .024), (-.068, -.004), (-.050, -.050)]     # lens
    fa, fb = fillet(A, .016, 3), fillet(B, .012, 3); mid = V((0, -.010))
    ring = lambda y, q, k, f=1.: [V((p.x, y + lean(LZ + p.y) * f, LZ + p.y)) for p in [mid + (a.lerp(b, q) - mid) * k for a, b in zip(fa, fb)]]
    bow = lambda y, q, k: [p - V((0, .55 * p.x * p.x / .11, 0)) for p in ring(y, q, k)]          # the face is rounded when seen from above
    loft([bow(.500, 0, .84), bow(.520, 0, .93), bow(.550, 0, .99), bow(.578, 0, 1.0), bow(.594, .06, .995), bow(.603, .22, .99), bow(.6065, .50, 1.0), bow(.6060, .78, 1.0), bow(.603, .94, 1.01), bow(.596, 1, 1.0)], 'paint_primary', F, 2, False, 42, 'cowl')
    loft([bow(.500, 0, .84), bow(.499, 0, .30)], 'plastic', F, 1, False, 32, 'cowl back'); loft([bow(.597, 1, 1.0), bow(.570, 1, .88), bow(.560, 1, .30)], 'chrome', F, 1, False, 50, 'reflector')
    loft([bow(.5985, 1, .995), bow(.6035, 1, .93), bow(.6075, 1, .70), bow(.6090, 1, .30)], 'glass', F, 1, False, 60, 'lens')
    hc = V((0, .576, LZ - .012)); f = V((0, 1, -.04)).normalized()
    lathe([(0, .016), (.012, .0145), (.022, .009), (.0275, 0), (.0275, -.012)], f, hc, 28, 'light_head', 'LightHead', 2, name='lamp'); lathe([(.0280, .002), (.0330, .005), (.0345, .002), (.0345, -.010)], f, hc, 32, 'metal_dark', F, 1, name='bezel')
    for x in np.linspace(-.054, .054, 9): tube([V((x, .6010 + .55 * -x * x / .11 + lean(LZ + z) + (.0055 if abs(x) < .04 else .003), LZ + z)) for z in np.linspace(-.048 + abs(x) * .55, .030, 5)], .0009, 'glass', F, 0, smooth_path=False, seg=5, caps=False, name='flute')
    for s in (1, -1):       # the horns
        H = catmull([(s * .009, 0, .0500), (s * .042, 0, .0500), (s * .074, 0, .0560), (s * .095, 0, .0655), (s * .1035, 0, .0745)], 6); H = [V((p.x, .6085 - .55 * p.x * p.x / .11 + lean(LZ + p.z) - .010 * max(0, abs(p.x) - .07) / .03, LZ + p.z)) for p in H]
        sweep(H, lambda i, t: rrect(.0062 + .0040 * math.sin(min(1, t * 1.5) * PI) - .0040 * t, .0060, .0012, 2), 'light_head', 'LightHead', 2, up=(0, 1, 0), name='horn')
        plate(fillet([(-.095, .012), (.020, -.012), (.036, .008), (.020, .034), (-.095, .036)], .010), .005, YZ(s * .080, .510, LZ - .006), [], .0014, 1, 'metal_dark', F, 1, 'cowl arm'); indicator((s * .084, .530, LZ - .050), (s, -.10, 0), F)
    # small dark fly screen
    fs = Hull([(.498, [(0, 1.052), (.040, 1.047), (.066, 1.024), (.074, .995)]), (.544, [(0, 1.006), (.050, 1.000), (.080, .978), (.090, .950)]), (.586, [(0, .932), (.050, .932), (.082, .934), (.096, .926)])], sharp=(2,)); strip(fs, .500, .584, 0, 3, 10, 15, .003, 'glass', F, 1, name='screen')
    for s in (1, -1): bolt((s * .066, .576, .9465), (s * .5, .5, 1), .0045, F, 'metal')
    # hoses: braided steel to the brake, black cables
    e = bar_at(-.054); q = g.fk(-.100, -.010, .30)
    tube([(e.x - .006, e.y + .038, e.z + .020), (.170, .398, 1.030), (.118, .440, .985), (.060, .440, .915), g.fk(-.020, .034, .54), g.fk(-.070, .036, .44), g.fk(-.096, .012, .36), q], .0034, 'metal', F, 1, n=8, seg=8, name='hose')
    tube([q + g.a * .070, q, g.fk(-.096, -.022, .20), g.fk(-.080, -.062, .135), (-.078, .588, .372)], .0034, 'metal', SL, 1, n=6, seg=8, name='hose'); box((.016, .016, .016), q + g.a * .012, (g.r, 0, 0), 'metal_dark', F, 0, .003, name='hose clip')
    tube([(-e.x, e.y + .030, e.z), (-.165, .392, 1.020), (-.112, .432, .975), (-.060, .436, .900), (-.036, .398, .800), (-.034, .330, .752)], .0036, 'rubber', F, 1, n=8, seg=8, name='cable')
    tube([(e.x, e.y + .012, e.z - .022), (.160, .380, .985), (.085, .425, .925), (.040, .410, .850), (.030, .345, .770)], .0036, 'rubber', F, 0, n=8, seg=8, name='cable')
    tube([(-.030, .478, .930), (.020, .490, .870), g.fk(.060, .034, .50), g.fk(.100, .006, .38), g.fk(.100, -.004, .30)], .0030, 'rubber', F, 0, n=7, seg=7, name='speedo cable'); q = g.fk(.100, -.004, .30); tube([q + g.a * .070, q, g.fk(.098, -.010, .14), g.fk(.078, -.026, .035), g.fk(.058, -.020, .012)], .0030, 'rubber', SL, 0, n=6, seg=7, name='speedo cable')
    return hc

# ---------------------------------------------------------------- frame, swing arm, springs
def frame(g):
    T = lambda pts, r=.0125, l=2, m='metal_dark', n=4: [tube([(s * x, y, z) for x, y, z in pts], r, m, 'Body', l, n=n, seg=12, name='frame') for s in (1, -1)]
    tint(INK); tube([(0, .390, .846), (0, .290, .800), (0, .10, .756), (0, -.060, .724)], .0200, 'metal_dark', 'Body', 2, seg=14, name='frame'); tube([(0, .418, .760), (0, .356, .655), (0, .316, .530), (0, .294, .390), (0, .280, .315)], .0175, 'metal_dark', 'Body', 2, seg=14, name='frame')
    T([(.010, .385, .725), (.024, .300, .742), (.030, .150, .728)], .0085, 1)
    T([(.0, -.050, .724), (.060, -.075, .708), (.092, -.120, .630), (.098, -.150, .500), (.096, -.155, .350), (.088, -.130, .240)], .0135)
    T([(.045, -.050, .718), (.100, -.160, .690), (.112, -.300, .690), (.112, -.520, .706), (.106, -.700, .738), (.080, -.840, .762), (0, -.862, .766)], .0115); T([(.095, -.165, .395), (.100, -.300, .510), (.110, -.470, .685)], .0100)
    tube([(-.115, *PIVOT), (.115, *PIVOT)], .0155, 'metal_dark', 'Body', 1, smooth_path=False); tube([(-.112, TOP[0], TOP[1] + .012), (.112, TOP[0], TOP[1] + .012)], .011, 'metal_dark', 'Body', 1, smooth_path=False)
    for s in (1, -1):
        nut((s * .115, *PIVOT), (s, 0, 0), .0135, .010, lod=1)
        plate(fillet([(.309, .400), (.300, .325), (.215, .280), (.180, .320), (.215, .365)], .012), .006, YZ(s * .046), [circle2(.255, .335, .009, 12)], .0015, 1, 'metal_dark', 'Body', 1, 'engine plate'); [bolt((s * .050, a, b), (s, 0, 0), .0068, 'Body', 'chrome', 0, .006) for a, b in ((.294, .388), (.288, .336), (.220, .305))]
        plate(fillet([(.140, .755), (.225, .775), (.222, .690), (.200, .684)], .010), .006, YZ(s * .026), [], .0015, 1, 'metal_dark', 'Body', 0, 'head stay')
        # peg plates: rider, then a pierced hanger for the pillion
        plate(fillet([(-.190, .400), (-.135, .405), (-.035, .352), (-.035, .318), (-.105, .306), (-.190, .318)], .015), .007, YZ(s * .114), [circle2(-.120, .352, .012, 14)], .002, 2, 'metal_dark', 'Body', 1, 'peg plate')
        tube([(s * .114, *RIDE['peg'][1:]), (s * .160, *RIDE['peg'][1:])], .0105, 'metal', 'Body', 1, smooth_path=False); peg((s * .156, *RIDE['peg'][1:]), s)
        plate(fillet([(-.240, .464), (-.198, .456), (-.355, .346), (-.440, .350), (-.445, .390), (-.350, .450), (-.292, .468)], .013), .007, YZ(s * .1315), [fillet([(-.292, .448), (-.258, .434), (-.350, .372), (-.396, .380)], .010)], .0018, 1, 'metal_dark', 'Body', 1, 'pillion hanger'); peg((s * .134, -.418, .372), s, .072); tube([(s * .095, -.226, .449), (s * .137, -.226, .449)], .0075, 'metal', 'Body', 1, smooth_path=False, name='hanger bolt')
    tint(); n0 = len(parts)
    for s in (1, -1):
        tint(INK); loft([[V((s * (.092 + .020 * min(1, t * 2.4)) + a, PIVOT[0] + (g.yr - PIVOT[0] + .030) * t, PIVOT[1] + (g.zr - PIVOT[1]) * t + b)) for a, b in rrect(.024, .046 - .010 * t, .009, 4)] for t in np.linspace(0, 1, 10)], 'metal_dark', 'Body', 2, True, 40, 'swingarm')
        plate(fillet([(g.yr - .046, g.zr - .018), (g.yr + .042, g.zr - .020), (g.yr + .042, g.zr + .022), (g.yr - .046, g.zr + .018)], .010), .011, YZ(s * .112), [fillet([(g.yr - .028, g.zr - .0085), (g.yr + .020, g.zr - .0085), (g.yr + .020, g.zr + .0085), (g.yr - .028, g.zr + .0085)], .008)], .002, 1, 'metal_dark', 'Body', 1, 'axle plate'); tint()
        nut((s * .118, g.yr, g.zr), (s, 0, 0), .0150, .012, lod=1); tube([(s * .112, g.yr - .034, g.zr), (s * .112, g.yr - .060, g.zr)], .0045, 'metal', 'Body', 0, smooth_path=False)
        plate(fillet([(-.572, .322), (-.628, .318), (FOOT[0] - .016, FOOT[1] + .010), (FOOT[0], FOOT[1] + .016), (FOOT[0] + .016, FOOT[1] + .010)], .008), .011, YZ(s * .117), [], .002, 1, 'metal_dark', 'Body', 1, 'spring foot')
    tube([(-.116, g.yr, g.zr), (.116, g.yr, g.zr)], .0100, 'metal', 'Body', 1, smooth_path=False)
    lathe([(0, .074), (.016, .074), (.020, .070), (.046, .068), (.064, .062), (.071, .057), (.073, .051)], (1, 0, 0), (0, g.yr, g.zr), 40, 'metal', 'Body', 2, name='brake plate'); plate(fillet([(-.011, -.058), (.011, -.058), (.008, -.118), (-.008, -.118)], .007), .005, ((.080, g.yr + .028, g.zr + .010), (0, 1, 0), (0, 0, 1)), [], .001, 1, 'metal', 'Body', 1, 'brake arm')
    tube([(.084, g.yr + .028, g.zr - .098), (.094, -.40, .232), (.112, -.14, .262), (.134, -.040, .282)], .0036, 'metal', 'Body', 1, n=5, seg=8, name='brake rod'); [lathe([(.0045, 0), (.0062, .001), (.0062, .003), (.0045, .004)], (0, 1, .02), (.0845, g.yr + .034 + .006 * k, g.zr - .098), 10, 'metal', 'Body', 0) for k in range(6)]
    # closed chain case: two pressed halves with a raised field, a seam and a look-in plug
    case = []
    for k in range(25): a = math.radians(100 + 160 * k / 24); case.append(V((g.yr + .098 * math.cos(a), g.zr + .098 * math.sin(a))))
    case += [V((-.520, .222)), V((-.300, .272)), V((-.110, .292)), V((-.085, .312)), V((-.085, .382)), V((-.110, .400)), V((-.300, .405)), V((-.520, .412))]
    C = V((g.yr + .10, g.zr)); inner = lambda k, d=0: [p + ((V((max(-.60, min(-.12, p.x)), g.zr + (.036 * min(1, max(0, (p.x + .60) / .5))))) - p).normalized() * d) for p in case]
    plate(case, .030, YZ(-.080), [], .006, 3, 'metal_dark', 'Body', 2, 'chain case'); plate(inner(1, -.0035), .003, YZ(-.080), [], .001, 1, 'metal_dark', 'Body', 0, 'case seam'); plate(inner(1, .022), .006, YZ(-.0935), [], .0025, 2, 'metal_dark', 'Body', 1, 'case field')
    lathe([(0, .005), (.015, .005), (.018, .003), (.018, 0)], (-1, 0, 0), (-.0965, -.330, .345), 24, 'metal_dark', 'Body', 1); lathe([(.030, .002), (.040, .004), (.044, 0)], (-1, 0, 0), (-.0965, g.yr, g.zr), 32, 'metal', 'Body', 0)
    for y, z in ((-.200, .395), (-.440, .402), (-.200, .290), (-.440, .247)): bolt((-.0955, y, z), (-1, 0, 0), .0055, 'Body', 'metal')
    move(n0, SW); n0 = len(parts)
    for s in (1, -1):
        a, b = V((s * .136, *TOP)), V((s * .136, *FOOT)); shock(a, b, .0275, 'paint_secondary', 'Body', 7, r=.0044); e = (b - a).normalized(); nut(a + V((s * .016, 0, 0)), (s, 0, 0), .0105, .009); nut(b + V((s * .016, 0, 0)), (s, 0, 0), .0105, .009)
        lathe([(.0310, .026), (.0325, .030), (.0325, .062), (.0310, .066)], e, a, 26, 'metal_dark', 'Body', 1, name='shock cover'); far(lathe([(0, 0), (.0195, 0), (.0195, .300), (0, .300)], e, a, 6, 'paint_secondary', 'Body', 2))
    move(n0, SH)
    for s in (1, -1): lathe([(0, .012), (.016, .012), (.016, -.016), (0, -.016)], (s, 0, 0), (s * .112, *TOP), 18, 'metal_dark', 'Body', 1, name='spring mount')
    # stands: centre stand folded up, side stand
    T([(.066, -.180, .245), (.082, -.270, .172), (.100, -.360, .146)], .0085, 1); tube([(-.094, -.300, .160), (.094, -.300, .160)], .0075, 'metal_dark', 'Body', 1, smooth_path=False)
    tube([(-.110, -.050, .262), (-.150, -.150, .232), (-.164, -.262, .238)], .0085, 'metal_dark', 'Body', 1); box((.032, .044, .007), (-.166, -.277, .240), (.1, .1, 0), 'metal_dark', 'Body', 0, .002)

# ---------------------------------------------------------------- engine
LEAN = math.radians(20); E0 = V((0, .112, .400)); TALL = .016
def at(x, a, h): h += TALL * (h > .1175); return E0 + V((x, 0, 0)) + V((0, math.cos(LEAN), -math.sin(LEAN))) * a + V((0, math.sin(LEAN), math.cos(LEAN))) * h
def thin(sizes, m, th, lod):
    """square cooling fins across the cylinder"""
    for h, w, d, r in sizes: plate(fillet([(-w / 2, -d / 2), (w / 2, -d / 2), (w / 2, d / 2), (-w / 2, d / 2)], r, 4), th, (at(0, 0, h), (1, 0, 0), at(0, 1, 0) - at(0, 0, 0)), [], .0005, 1 if lod else 0, m, 'Body', lod, 'fin')
def engine(g):
    up = at(0, 0, 1) - at(0, 0, 0); fo = at(0, 1, 0) - at(0, 0, 0); R = Matrix(((1, 0, 0), tuple(fo), tuple(up))).transposed()
    tint(GUN); case = [(.245, .330), (.232, .385), (.180, .412), (.030, .408), (-.030, .398), (-.105, .412), (-.150, .386), (-.152, .312), (-.122, .250), (-.030, .218), (.110, .210), (.205, .232), (.240, .280)]
    ol = soft(case, 3); plate(ol, .140, YZ(0), [], .010, 2, 'metal_dark', 'Body', 2, 'case'); C = V((.045, .315)); plate([C + (p - C) * 1.022 for p in ol], .008, YZ(0), [], .002, 1, 'metal_dark', 'Body', 1, 'case joint')
    for y, z in ((.246, .350), (.222, .246), (.080, .204), (-.075, .230), (-.156, .345), (-.085, .413), (.020, .410)): lathe([(0, .007), (.007, .007), (.008, .005), (.008, -.007), (.007, -.007), (0, -.007)], (1, 0, 0), (0, y, z), 10, 'metal', 'Body', 0)
    # small black cylinder with bright fin edges, square head, two-bolt covers
    tint(BLACK); box((.112, .108, .142), at(0, 0, .064), R, 'metal_dark', 'Body', 1, .010, 2, 'barrel'); sz = [(.022 + i * .0135, .146 + .0027 * i, .136 + .0020 * i, .024) for i in range(8)]; thin(sz, 'metal_dark', .0046, 1)
    tint(CAST); thin([(h, w + .0022, d + .0022, r) for h, w, d, r in sz], 'metal', .0017, 0)
    tint(BLACK); box((.124, .118, .092), at(0, 0, .160), R, 'metal_dark', 'Body', 1, .012, 2, 'head'); hs = [(.1235 + i * .0145, w, d, .022) for i, (w, d) in enumerate(((.176, .158), (.180, .160), (.178, .158), (.168, .150)))]; thin(hs, 'metal_dark', .0050, 1); tint(CAST); thin([(h, w + .0022, d + .0022, r) for h, w, d, r in hs], 'metal', .0018, 0)
    frus = lambda L: far(loft([[at(a * w / 2, b * d / 2, h) for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))] for h, w, d in L], 'metal_dark', 'Body', 2, True, 20)); tint(BLACK); frus(((-.005, .140, .130), (.112, .166, .150), (.170, .174, .156), (.190, .140, .130)))
    ro = lambda q, w=.128, d=.124: [(p.x, p.y) for p in fillet([(-w / 2 * q, -d / 2 * q), (w / 2 * q, -d / 2 * q), (w / 2 * q, d / 2 * q), (-w / 2 * q, d / 2 * q)], .026 * q, 5)]
    tint(GUN); loft([[at(a, b, h) for a, b in ro(q)] for q, h in ((1.0, .186), (1.0, .212), (.97, .216), (.955, .226), (.88, .235), (.70, .239), (.30, .240))], 'metal_dark', 'Body', 2, True, 34, 'cam cover'); tint()
    for k in (-1, 0, 1): box((.0075, .092, .006), at(k * .026, 0, .2395), R, 'metal_dark', 'Body', 0, .0018, 1, 'cover rib')
    for a in (-1, 1):
        for b in (-1, 1): bolt(at(a * .050, b * .049, .2255), up, .0062, 'Body', 'metal', 0, .008)
    for b in (-1, 1): e = at(0, b * .062, .200); lathe([(0, .012), (.019, .012), (.024, .009), (.024, 0)], fo * b, e, 26, 'metal', 'Body', 1, name='valve cap')
    # cam-chain side and spark plug
    lathe([(0, .012), (.024, .012), (.029, .008), (.030, -.004)], (-1, 0, 0), at(-.064, 0, .196), 28, 'metal', 'Body', 1, name='cam cap'); [bolt(at(-.075, .018 * k, .196), (-1, 0, 0), .0042, 'Body', 'metal') for k in (-1, 1)]
    tint(GUN); loft([[at(-.079 + a, b, h) for a, b in rrect(.032, .058 + d, .010, 4)] for h, d in ((-.012, .008), (.008, 0), (.112, 0), (.180, .008))], 'metal_dark', 'Body', 1, True, 40, 'cam tunnel'); tint()
    sp = at(.066, .016, .150); sd = V((.90, .12, .42)).normalized(); lathe([(.008, 0), (.011, .001), (.011, .012), (.0065, .013), (.0065, .030)], sd, sp, 6, 'metal', 'Body', 0); tube([sp + sd * .024, sp + sd * .056, sp + sd * .074 + V((.002, -.028, .012)), V((.078, .060, .640)), V((.040, .000, .702))], lambda s: .0092 if s < .42 else .0038, 'rubber', 'Body', 1, n=6, seg=10, name='plug lead')
    # right cover: clutch side, one wide casting with a raised round field and the engine size
    L1 = soft([(.226, .318), (.204, .376), (.130, .400), (.020, .390), (-.070, .390), (-.122, .364), (-.132, .314), (-.098, .264), (-.010, .244), (.095, .230), (.186, .250)], 4)
    plate(L1, .010, YZ(.074), [], .002, 1, 'metal_dark', 'Body', 1, 'gasket'); plate([C + (p - C) * .985 for p in L1], .032, YZ(.090), [], .010, 3, 'metal', 'Body', 2, 'right cover')
    lathe([(0, .008), (.034, .008), (.037, .0055), (.060, .0050), (.063, .0085), (.068, .0080), (.071, .003), (.071, -.004)], (1, 0, 0), (.106, .010, .316), 48, 'metal', 'Body', 1, smooth=32, name='cover boss'); lathe([(0, .006), (.030, .006), (.033, .003), (.033, -.004)], (1, 0, 0), (.106, .138, .312), 32, 'metal_dark', 'Body', 1, smooth=32, name='cover boss')
    o = words('200', .030, 'metal_dark'); o.data.transform(Matrix(((0, 0, 1, .1138), (1, 0, 0, .010), (0, 1, 0, .316), (0, 0, 0, 1))))
    for p in L1[2::4]: q = C + (p - C) * .945; lathe([(0, .0195), (.0058, .0195), (.0070, .018), (.0070, 0)], (1, 0, 0), (.090, *q), 12, 'metal', 'Body', 0)
    lathe([(0, .012), (.012, .012), (.014, .010), (.014, 0)], (1, 0, 0), (.105, -.075, .366), 12, 'plastic', 'Body', 0); lathe([(0, .004), (.0095, .004), (.013, .005), (.013, 0)], (1, 0, 0), (.1058, .112, .252), 18, 'chrome', 'Body', 0, name='bezel'); lathe([(0, .0048), (.009, .0042)], (1, 0, 0), (.1058, .112, .252), 14, 'light_signal', 'Body', 0, name='bezel')
    # left: generator cover and sprocket cover
    plate(soft([(.120 + .094 * math.cos(a), .312 + .088 * math.sin(a)) for a in np.linspace(0, 2 * PI, 9)[:-1]], 5), .030, YZ(-.082), [], .008, 3, 'metal', 'Body', 2, 'left cover'); lathe([(0, .012), (.018, .012), (.021, .009), (.050, .008), (.053, .0115), (.060, .0105), (.064, .004), (.064, -.004)], (-1, 0, 0), (-.097, .120, .312), 48, 'metal', 'Body', 1, smooth=32, name='cover boss')
    for k in range(3): a = 2 * PI * k / 3 + .5; bolt((-.1055, .120 + .036 * math.cos(a), .312 + .036 * math.sin(a)), (-1, 0, 0), .005, 'Body', 'metal')
    plate(soft([(.030, .384), (-.030, .394), (-.090, .394), (-.126, .364), (-.128, .304), (-.092, .270), (-.030, .262), (.030, .264), (.046, .322)], 4), .036, YZ(-.084), [fillet([(-.040 - k * .020, .356), (-.030 - k * .020, .356), (-.040 - k * .020, .306), (-.050 - k * .020, .306)], .004, 2) for k in range(3)], .006, 2, 'metal_dark', 'Body', 1, 'sprocket cover')
    # kick starter, brake pedal, rocking gear pedal
    lathe([(0, .026), (.012, .026), (.015, .023), (.015, 0)], (1, 0, 0), (.104, -.092, .322), 18, 'chrome', 'Body', 1); Q = catmull([(.126, -.092, .322), (.134, -.128, .372), (.144, -.182, .446), (.150, -.198, .476)], 6); sweep(Q, lambda i, s: rrect(.012, .018 - .005 * s, .0045, 3), 'chrome', 'Body', 1, up=(1, 0, 0), name='kick arm'); lathe([(0, 0), (.0080, 0), (.0102, .004), (.0102, .062), (.0080, .066), (0, .066)], (.97, -.10, .2), (.145, -.198, .478), 16, 'rubber', 'Body', 1)
    P = catmull([(.140, -.020, .288), (.154, .036, .272), (.166, .084, .284), (.174, .102, .298)], 6); sweep(P, lambda i, s: rrect(.009, .017 - .004 * s, .003, 2), 'metal_dark', 'Body', 1, up=(0, 0, 1), name='pedal'); box((.048, .032, .008), (.184, .108, .304), (.25, 0, 0), 'metal', 'Body', 1, .003); lug((.136, -.020, .288), (1, 0, 0), .012, .020); [box((.044, .003, .003), (.184, .098 + k * .007, .3085 + k * .0018), (.25, 0, 0), 'metal_dark', 'Body', 0, .0005, 1) for k in range(4)]
    P = catmull([(-.184, .118, .342), (-.174, .085, .324), (-.146, .025, .306), (-.146, -.015, .312), (-.166, -.125, .378), (-.178, -.152, .386)], 6); sweep(P, lambda i, s: rrect(.009, .013, .003, 2), 'chrome', 'Body', 1, up=(0, 0, 1), name='pedal'); lug((-.136, .002, .306), (1, 0, 0), .011, .030)
    for q in (P[0], P[-1]): lathe([(0, 0), (.0090, 0), (.0100, .003), (.0100, .040), (.0090, .043), (0, .043)], (-1, 0, 0), q + V((.006, 0, 0)), 14, 'rubber', 'Body', 1)
    # intake, small carburettor, air box
    c = V((0, -.022, .566)); ca = V((0, 1, .10)).normalized(); tube([at(0, -.052, .160), at(0, -.076, .168), c + ca * .030], .0205, 'metal_dark', 'Body', 1, n=5, seg=18, name='intake')
    lathe([(0, -.034), (.0225, -.034), (.0245, -.031), (.0245, -.022), (.0205, -.020), (.0205, .022), (.0250, .024), (.0250, .032), (.0225, .034), (0, .034)], ca, c, 24, 'metal', 'Body', 1, name='carburettor')
    loft([[V((a, c.y + b, z)) for a, b in rrect(w, d, .010, 3)] for z, w, d in ((c.z - .010, .044, .042), (c.z + .026, .042, .040), (c.z + .030, .046, .044), (c.z + .036, .046, .044), (c.z + .040, .036, .034))], 'metal', 'Body', 1, True, 34, 'carburettor'); loft([[V((a, c.y + b, z)) for a, b in rrect(w, d, .008, 3)] for z, w, d in ((c.z - .012, .052, .056), (c.z - .018, .052, .056), (c.z - .020, .046, .050), (c.z - .044, .044, .046), (c.z - .050, .034, .036))], 'metal', 'Body', 1, True, 34, 'float bowl')
    lathe([(0, 0), (.0095, 0), (.0095, .008), (.005, .012), (.005, .026), (0, .026)], (0, 0, 1), c + V((0, 0, .040)), 14, 'rubber', 'Body', 0); tube([c + V((0, 0, .062)), c + V((.004, .010, .100)), (.030, .100, .706)], .0036, 'rubber', 'Body', 0, name='cable')
    for s in (1, -1): bolt(c + V((s * .018, .021, -.015)), (0, 1, 0), .0036, 'Body', 'metal'); bolt(c + V((s * .026, 0, -.004)), (s, 0, 0), .0050, 'Body', 'chrome')
    tube([c - ca * .030, (0, -.110, .556)], .0255, 'rubber', 'Body', 1, smooth_path=False, seg=18); lathe([(.0255, 0), (.0275, .001), (.0275, .008), (.0255, .009)], -ca, c - ca * .034, 22, 'metal', 'Body', 0)
    tint(BLACK); plate(fillet([(-.105, .470), (-.105, .690), (-.440, .690), (-.440, .655), (-.352, .560), (-.290, .485), (-.270, .455)], .014, 3), .165, YZ(0), [], .008, 3, 'plastic', 'Body', 2, 'air box'); tint()
    exhaust(g, fo); guard(g)

def exhaust(g, fo):
    a = at(0, .062, .140); H = [a, a + fo * .030 + V((.010, 0, 0)), (.044, .290, .470), (.076, .292, .375), (.104, .262, .275), (.120, .180, .212), (.128, .050, .200), (.134, -.090, .208), (.142, -.190, .226)]
    tint((.62, .56, .48)); tube(H, .0165, 'metal', 'Body', 2, n=8, seg=18, name='header'); parts[-1]['heat'] = 1; tint(); lathe([(.0165, .004), (.030, .004), (.032, .008), (.032, .014), (.030, .017), (.0175, .020)], fo, a, 24, 'metal', 'Body', 1)
    for s in (1, -1): nut(a + V((s * .025, 0, 0)) + fo * .016, fo, .006, .009)
    p0 = V((.142, -.190, .226)); ax = V((.040, -1, .105)).normalized(); L = .500; tint(INK)          # one short silencer
    lathe([(.0165, -.010), (.0195, -.008), (.0205, -.002), (.0205, .016), (.0190, .020), (.0215, .034), (.0330, .080), (.0405, .115), (.0430, .145), (.0430, .420), (.0420, .428)], ax, p0, 40, 'metal_dark', 'Body', 2, smooth=28, name='silencer'); tint()
    lathe([(.0420, .4275), (.0445, .429), (.0445, .444), (.0400, .468), (.0290, L - .008), (.0235, L), (.0195, L + .001), (.0180, L - .008), (.0180, L - .060), (0, L - .060)], ax, p0, 40, 'metal', 'Body', 2, smooth=28, name='silencer')
    lathe([(.0430, .1465), (.0445, .148), (.0445, .160), (.0430, .1615)], ax, p0, 36, 'metal', 'Body', 0)
    # pierced heat shield round the outer half
    u, w, d = basis(ax); out = V((1, 0, .22)); out = (out - d * out.dot(d)).normalized(); si = d.cross(out); rows = []
    for t in np.linspace(.170, .400, 8): rows.append([p0 + d * t + (out * math.cos(b) + si * math.sin(b)) * (.0485 + .0006 * math.cos(b * 2)) for b in np.linspace(-1.05, 1.05, 13)])
    o = loft(rows, 'metal', 'Body', 1, False, 0, 'heat shield', False); me = o.data; me.update(); me.flip_normals() if sum(p.normal.dot(out) for p in me.polygons) < 0 else None; finish_shell(o, .0025, .0010, False)
    for k in range(5):
        for b in (-.42, 0, .42):
            c = p0 + d * (.205 + k * .040) + (out * math.cos(b) + si * math.sin(b)) * .0489; e = (out * math.cos(b) + si * math.sin(b)); loft([[c + e * h + d * x + d.cross(e) * y for x, y in rrect(.028 - i, .0085 - i, .0040, 2)] for h, i in ((0, 0), (.0007, .001))], 'plastic', 'Body', 0, True, 30, 'slot')
    for t in (.182, .388): bolt(p0 + d * t + out * .0488, out, .0045)
    box((.007, .034, .120), (.142, -.418, .310), (0, .10, 0), 'metal_dark', 'Body', 1, .002); bolt((.150, -.418, .356), (1, 0, 0), .0065)

def guard(g):
    """race kit: tube guard with slider blocks round the engine, ribbed sump plate"""
    tint(INK)
    for s in (1, -1):
        L = catmull([(s * .006, .324, .548), (s * .062, .326, .547), (s * .150, .328, .522), (s * .196, .318, .470), (s * .190, .300, .395), (s * .120, .292, .335), (s * .030, .292, .318)], 8); tube(L, .0100, 'metal_dark', 'Body', 2, seg=12, smooth_path=False, name='guard')
        c = V((s * .197, .316, .458)); d = V((s, .15, 0)).normalized(); lathe([(0, .026), (.018, .026), (.024, .021), (.026, .012), (.026, -.010), (0, -.010)], d, c, 24, 'plastic', 'Body', 1, name='slider'); lathe([(0, .0265), (.007, .0265), (.007, .024)], d, c, 12, 'metal', 'Body', 0)
    box((.046, .030, .030), (0, .320, .548), None, 'metal_dark', 'Body', 1, .005)
    S = []; Z = catmull([(y, z, w) for y, z, w, h in ((.300, .300, .058, .010), (.262, .232, .070, .016), (.200, .196, .078, .020), (.080, .182, .082, .022), (-.060, .186, .080, .022), (-.120, .200, .070, .018))], 4)
    for y, z, w in Z: S.append([V((x, y, z + (.020 * (abs(x) / w) ** 2.4))) for x in np.linspace(-w, w, 13)])
    tint(); o = loft(S, 'metal', 'Body', 2, False, 0, 'sump guard', False); me = o.data; me.update(); me.flip_normals() if sum(p.normal.z for p in me.polygons) > 0 else None; finish_shell(o, .005, .0014, False)
    for x in (-.044, -.022, 0, .022, .044): tube([(x, y, z - .0015 + .020 * (abs(x) / .08) ** 2.4) for y, z in ((.195, .1945), (.140, .1865), (.080, .182), (.010, .1825), (-.060, .186))], .0030, 'metal', 'Body', 0, n=3, seg=5, name='sump rib')
    # horn, rectifier, loom
    hq = V((-.070, .368, .668)); hn = V((-.10, 1, .05)).normalized(); lathe([(0, -.028), (.013, -.028), (.015, -.012), (.032, -.010), (.0355, -.004), (.0355, .004), (.033, .007), (.027, .006), (.011, .009), (0, .009)], hn, hq, 32, 'metal_dark', 'Body', 1, name='horn'); lathe([(0, .0095), (.010, .0095), (.012, .008)], hn, hq, 18, 'chrome', 'Body', 0); tube([(-.008, .374, .688), hq - hn * .026], .005, 'metal_dark', 'Body', 0, smooth_path=False)
    box((.054, .018, .042), (.050, .350, .690), (.35, 0, 0), 'metal_dark', 'Body', 1, .003); [box((.0025, .014, .042), (.028 + k * .0074, .363, .690), (.35, 0, 0), 'metal_dark', 'Body', 0, 0) for k in range(7)]
    tube([(.030, .400, .700), (.040, .300, .722), (.052, .080, .705), (.074, -.040, .660), (.088, -.092, .560), (.086, -.100, .420)], .0038, 'rubber', 'Body', 0, name='cable'); tube([(-.036, .340, .722), (-.040, .170, .716), (-.052, -.030, .696), (-.086, -.120, .640), (-.084, -.130, .560)], .0050, 'rubber', 'Body', 0, name='loom')

# ---------------------------------------------------------------- tank, seat, covers
TY = [-.090, -.040, .030, .110, .190, .270, .326]
TZ = {'top': [.838, .860, .884, .902, .909, .900, .884], 'half': [.076, .086, .102, .121, .133, .130, .118], 'low': [.704, .698, .695, .698, .706, .722, .740], 'crease': [.800, .815, .826, .831, .829, .820, .812], 'waist': [.010, .013, .016, .013, .007, .004, .002]}
line = lambda k, y: float(K.kmlib_interp(TY, TZ[k], [y])[0])
def tank_hull():
    out = []
    for y in np.r_[np.linspace(-.090, -.060, 5)[:-1], np.linspace(-.060, .245, 13)[:-1], np.linspace(.245, .326, 9)]:
        k = 1.0
        if y > .245: k = math.sqrt(max(0, 1 - ((y - .245) / .0850) ** 2))
        if y < -.060: k = math.sqrt(max(0, 1 - ((-.060 - y) / .034) ** 2))
        zt, w, zb, zc, r = (line(q, y) for q in ('top', 'half', 'low', 'crease', 'waist')); zt -= .034 * (1 - k); zb += .026 * (1 - k) * (y > 0); w *= .58 + .42 * k; zc = min(zc, zt - .026); h = zt - zc
        out.append((y, [(0, zt), (w * .30, zt - .0010), (w * .56, zt - h * .09), (w * .84, zt - h * .42), (w * .985, zc + .011), (w, zc), (w - .009 - r * .55, zc - .015), (w - .010 - r, (zc + zb) / 2 - .006), (w * .90 - .006, zb + .014), (w * .62, zb)]))
    return Hull(out, sharp=(2, 5))

def bodywork(g):
    T = tank_hull(); strip(T, -.090, .326, 0, 9, 42, 31, .010, 'paint_primary', name='tank')
    # second colour: a bull's horn under the crease, thick at the front and curling up to a point at the back
    up_ = [(.292, .800), (.240, .8065), (.170, .8095), (.100, .8060), (.040, .7990), (-.020, .7930), (-.066, .7960)]; lo_ = [(-.030, .7790), (.030, .7710), (.090, .7600), (.150, .7490), (.210, .7480), (.262, .7600), (.290, .7790)]
    horn = [V((p.x, p.y)) for p in catmull([(y, z, 0) for y, z in up_], 8)] + [V((p.x, p.y)) for p in catmull([(y, z, 0) for y, z in lo_], 8)]; big = [p + (p - V((max(-.03, min(.26, p.x)), .779 + .012 * (p.x < 0)))).normalized() * .0030 for p in horn]
    panel(T, big, [], .020, .0024, .0010, 'plate', name='pin', lod=1, v=(5, 9), bev=.0005, dense=.026); panel(T, horn, [], .012, .0028, .0018, 'paint_secondary', name='tank horn', lod=2, v=(5, 9), bev=.0005, dense=.014)
    for s in (1, -1): word('காளை', T, .150, .7790, .0470, .02, s, .0036, 'plastic', (5, 9))
    # bull shoulders: a painted fin on each side that hides the coil, with three black slots
    N = Hull([(.130, [(.108, .800), (.121, .750), (.119, .700), (.106, .640)]), (.240, [(.118, .800), (.135, .755), (.131, .700), (.116, .630)]), (.345, [(.100, .800), (.115, .760), (.112, .700), (.098, .630)])])
    panel(N, fillet([(.306, .764, .010), (.332, .738, .012), (.322, .672, .02), (.284, .632, .012), (.252, .650, .03), (.206, .706, .04), (.134, .716, .008), (.170, .735, .03), (.262, .744, .03)], .02, 6), [], .013, .010, 0, 'paint_primary', name='shoulder', lod=2, bev=.0022)
    for k in range(3): a, b, w = .284 - k * .006, .722 - k * .024, .044 - k * .008; panel(N, fillet([(a + .018, b + .006), (a + .014, b - .006), (a - w, b - .010), (a - w + .006, b)], .004, 3), [], .03, .0016, .0012, 'plastic', name='slot', lod=1, bev=.0004, dense=.03)
    # knee pads
    kp = fillet([(-.062, .770), (.030, .756), (.072, .738), (.066, .722), (-.050, .722), (-.070, .740)], .014, 5); panel(T, kp, [], .014, .005, .0040, 'rubber', name='knee pad', lod=1, v=(5, 9), bev=.0018)
    lathe([(.036, -.004), (.036, .003), (.0340, .0055), (.0300, .006), (.0290, .009), (.0260, .0115), (.016, .0125), (0, .013)], (0, -.02, 1), (0, .150, .9065), 40, 'metal', 'Body', 1, name='cap'); [bolt((.0325 * math.cos(a), .150 + .0325 * math.sin(a), .9115), (0, 0, 1), .0028, 'Body', 'metal', 0, .002) for a in np.linspace(0, 2 * PI, 7)[:-1]]; box((.004, .016, .002), (.006, .150, .9195), None, 'plastic', 'Body', 0, .0005, 1)
    lathe([(0, 0), (.008, 0), (.008, .020), (0, .020)], (0, 0, -1), (-.050, .030, .704), 12, 'metal', 'Body', 0); tube([(-.050, .030, .684), (-.062, .012, .655), (-.024, -.016, .585)], .0042, 'rubber', 'Body', 0)
    # one long flat seat with a strap for the passenger
    st = [(-.806, [(0, .800), (.062, .799), (.086, .790), (.094, .770), (.087, .738)]), (-.792, [(0, .816), (.066, .814), (.093, .803), (.102, .778), (.094, .738)]), (-.740, [(0, .826), (.078, .825), (.109, .812), (.118, .780), (.108, .734)]), (-.600, [(0, .823), (.088, .822), (.121, .808), (.129, .774), (.117, .726)]), (-.500, [(0, .814), (.092, .813), (.127, .798), (.134, .764), (.121, .720)]), (-.400, [(0, .795), (.092, .795), (.131, .781), (.138, .748), (.124, .714)]), (-.290, [(0, .788), (.086, .788), (.127, .774), (.134, .742), (.120, .708)]), (-.190, [(0, .791), (.068, .790), (.102, .776), (.111, .744), (.102, .708)]), (-.110, [(0, .806), (.050, .804), (.080, .788), (.090, .752), (.084, .708)]), (-.066, [(0, .822), (.042, .820), (.068, .803), (.079, .764), (.075, .712)]), (-.058, [(0, .806), (.038, .804), (.062, .792), (.072, .762), (.070, .716)])]
    H = K.seat_shell(st, -.806, -.058, list(np.arange(-.770, -.43, .030)), ny=78); v = np.linspace(-3.1, 3.1, 33); q = H.section(np.array([-.452]), np.abs(v))[0]; sweep([V((math.copysign(a, k), -.452, b + .0015)) for (a, b), k in zip(q, v)], lambda i, s: rrect(.0045, .030, .002, 2), 'seat', 'Body', 1, up=(0, 1, 0), name='strap')
    for s in (1, -1): a = H.at(-.452, 3.1); bolt((s * (a.x + .003), -.452, a.z + .006), (s, 0, 0), .006, 'Body', 'chrome')
    tint(BLACK); box((.190, .700, .020), (0, -.440, .716), (-.036, 0, 0), 'plastic', 'Body', 2, .006); tint(); box((.160, .012, .058), (0, -.7985, .764), None, 'seat', 'Body', 1, .004, 2, 'seat end'); box((.140, .010, .062), (0, -.062, .744), None, 'seat', 'Body', 1, .004, 2, 'seat end')
    covers(); rear(g)

def covers():
    # side cover and tail cowl are one flowing hull, cut by a gap
    S = Hull([(-.920, [(.034, .826), (.050, .812), (.052, .790), (.044, .764)]), (-.860, [(.066, .812), (.083, .800), (.085, .776), (.072, .744)]), (-.790, [(.094, .806), (.110, .786), (.110, .758), (.094, .724)]), (-.720, [(.110, .800), (.1245, .776), (.123, .744), (.106, .706)]), (-.560, [(.122, .782), (.1355, .750), (.134, .714), (.116, .670)]), (-.420, [(.118, .760), (.137, .712), (.136, .640), (.112, .560)]), (-.260, [(.112, .752), (.139, .680), (.138, .560), (.112, .450)]), (-.085, [(.082, .750), (.108, .690), (.110, .560), (.090, .450)])])
    cov = fillet([(-.082, .706, .012), (-.090, .600, .03), (-.142, .510, .022), (-.262, .472, .026), (-.330, .515, .040), (-.420, .640, .03), (-.452, .722, .008), (-.260, .705, .05)], .02, 6)
    panel(S, cov, [], .013, .012, 0, 'paint_primary', name='side cover', lod=2, bev=.0024)
    fld = fillet([(-.128, .668, .016), (-.134, .596, .02), (-.172, .536, .018), (-.258, .512, .02), (-.306, .545, .025), (-.366, .640, .018), (-.372, .672, .010)], .015, 5); C = V((-.245, .600)); panel(S, [C + (p - C) * 1.035 for p in fld], [], .020, .0024, .0010, 'plate', name='pin', lod=1, bev=.0005, dense=.026); panel(S, fld, [], .013, .0030, .0020, 'paint_secondary', name='number field', lod=2, bev=.0005, dense=.014)
    for s in (1, -1):
        o = words('200', .098, 'plastic', 'Body', 1)
        for p in o.data.vertices: a, b, d = p.co; y, z = s * a - .238, b + .606; p.co = (s * (float(S.side(y, z)[0]) + .0026 + d), y, z)
        for y, z in ((-.116, .690), (-.262, .490), (-.418, .694)): q = S.side(y, z)[0]; lathe([(0, .004), (.0055, .004), (.0075, .002), (.0075, -.002)], (s, 0, 0), (s * (q + .0005), y, z), 14, 'chrome', 'Body', 0, name='cover screw')
    tail_ = fillet([(-.462, .722, .008), (-.446, .680, .012), (-.530, .7045, .06), (-.720, .729, .10), (-.905, .772, .012), (-.915, .812, .008), (-.800, .792, .08), (-.640, .757, .08)], .02, 6)
    panel(S, tail_, [], .013, .010, 0, 'paint_primary', name='tail cowl', lod=2, bev=.0022)
    stripe = fillet([(-.500, .706, .002), (-.640, .728, .10), (-.880, .782, .004), (-.880, .790, .004), (-.640, .739, .10), (-.500, .713, .002)], .01, 5); panel(S, stripe, [], .016, .0024, .0014, 'paint_secondary', name='tail stripe', lod=1, bev=.0004, dense=.018)
    tint(BLACK); loft([[V((x * w, y, z + d * (1 - abs(x) ** 3))) for x in np.linspace(-1, 1, 11)] for y, z, w, d in ((-.795, .772, .082, .006), (-.860, .796, .062, .008), (-.918, .806, .046, .006))], 'plastic', 'Body', 2, False, 0, 'tail deck'); tint()

def rear(g):
    tint(BLACK); arch('Body', g.yr, g.zr, .388, .066, 60, 158, 'plastic', .052, taper=(.90, .92), n=36, k=13, pw=3.0, name='rear guard', bev=.0024)
    # tail part of the guard: flat blade with a mud flap, carries plate and blinkers
    B = [(-.990, .520), (-1.026, .450), (-1.048, .390), (-1.058, .325)]; loft([[V((x * w, y + .010 * abs(x) ** 2, z)) for x in np.linspace(-1, 1, 9)] + [V((x * w, y - .006 + .010 * abs(x) ** 2, z)) for x in np.linspace(1, -1, 9)] for (y, z), w in zip(B, (.050, .058, .062, .064))], 'rubber', 'Body', 2, True, 40, 'mud flap'); tint()
    # grab handles: one alloy casting that runs round the end of the seat
    P = [(s_ * x, y, z) for s_, x, y, z in ((1, .118, -.470, .716), (1, .143, -.505, .758), (1, .148, -.580, .806), (1, .146, -.690, .834), (1, TAIL[0] - .004, TAIL[1], TAIL[2]), (1, .118, -.838, .848), (1, .060, -.872, .850), (-1, .060, -.872, .850), (-1, .118, -.838, .848), (-1, TAIL[0] - .004, TAIL[1], TAIL[2]), (-1, .146, -.690, .834), (-1, .148, -.580, .806), (-1, .143, -.505, .758), (-1, .118, -.470, .716))]
    tube(P, .0098, 'metal', 'Body', 2, n=6, seg=12, name='grab rail')
    for s in (1, -1): tube([(s * .104, -.735, .738), (s * .136, -.748, .772), (s * .142, -.756, .826)], .0080, 'metal', 'Body', 1, seg=10, name='rail foot'); lug((s * .116, -.474, .716), (1, 0, 0), .013, .012, 'metal')
    # saree guard on the left: rounded frame with three long bars
    X = -.176; hoop = [(X, -.470, .610), (X, -.520, .640), (X, -.700, .632), (X, -.800, .590), (X, -.822, .500), (X, -.770, .432), (X, -.600, .410), (X, -.490, .430), (X, -.455, .510)]
    tube(hoop, .0055, 'metal_dark', 'Body', 1, closed=True, seg=10, name='saree guard'); Hp = np.array([(p.y, p.z) for p in catmull(hoop, 10, True)])
    for z in (.470, .525, .580):
        l = Hp[:, 1] + .08 * (Hp[:, 0] + .64) - z; i = np.where(np.diff(np.sign(np.r_[l, l[:1]])) != 0)[0]; e = sorted([tuple(Hp[k]) for k in i], key=lambda q: q[0])
        if len(e) >= 2: tube([(X, *e[0]), (X, *e[-1])], .0032, 'metal_dark', 'Body', 1, smooth_path=False, seg=6, name='saree bar')
    for a, b in (((X, -.560, .642), (-.110, -.540, .698)), ((X, -.480, .440), (-.133, -.425, .385)), ((X, -.735, .625), (-.104, -.715, .728))): tube([a, b], .0050, 'metal_dark', 'Body', 1, smooth_path=False)

def tail(g):
    # lamp set into the end of the tail cowl
    back = V((0, -1, .10)).normalized(); lc = V((0, -.930, .786)); u = V((0, .10, 1)).normalized(); ol = fillet([(-.050, .024), (.050, .024), (.046, -.012), (.030, -.026), (-.030, -.026), (-.046, -.012)], .010, 4); O = lambda k, d: [lc + V((p.x * k, 0, 0)) + u * p.y * k + back * (d - 3.2 * (p.x * k) ** 2) for p in ol]
    loft([O(1.08, -.028), O(1.12, -.006), O(1.10, .000), O(1.0, .002)], 'plastic', 'Body', 2, True, 40, 'tail lamp shell'); loft([O(.99, .000), O(.97, .008), O(.86, .013), O(.40, .015)], 'light_brake', 'LightBrake', 2, True, 50, 'tail lamp')
    for k in (-.012, 0, .012): loft([[lc + V((x, 0, 0)) + u * (k + b) + back * (.0145 - 3.2 * x * x + d) for b, d in ((-.0018, 0), (0, .0020), (.0018, 0))] for x in np.linspace(-.034, .034, 9)], 'light_brake', 'LightBrake', 0, False, 60, 'lens rib', False)
    # plate carrier on the guard
    pc = V((0, -1.040, .600)); pn = V((0, -.955, .296)).normalized(); r = V((0, 0, 1)).cross(pn).normalized(); pu = pn.cross(r)
    tint(BLACK); loft([[V((a, y + b * 0, z + b)) for a, b in rrect(w, h, .008, 3)] for y, z, w, h in ((-.900, .748, .080, .030), (-.955, .720, .070, .030), (-1.005, .680, .060, .034), (-1.026, .640, .056, .040))], 'plastic', 'Body', 2, True, 40, 'tail bracket'); plate(fillet([(-.030, -.180), (.030, -.180), (.040, -.05), (.034, .060), (-.034, .060)], .010), .006, (pc - pn * .011, r, pu), [], .0015, 1, 'plastic', 'Body', 1, 'plate hanger'); tint()
    for s in (1, -1): indicator((s * .028, -.985, .694), (s, -.05, 0), 'Body', fwd=-1)
    w, h = .200, .100; ol = fillet([(-w / 2, -h / 2), (w / 2, -h / 2), (w / 2, h / 2), (-w / 2, h / 2)], .008); plate([p * 1.035 for p in ol], .006, (pc - pn * .0035, r, pu), [], .002, 2, 'plastic', 'Body', 1, 'plate frame'); plate(ol, .0022, (pc + pn * .0002, r, pu), [], .0006, 1, 'plate', 'Body', 2, 'plate')
    M = lambda k: Matrix((( r.x, pu.x, pn.x, 0), (r.y, pu.y, pn.y, 0), (r.z, pu.z, pn.z, 0), (0, 0, 0, 1))) if k is None else Matrix.Translation(pc + pn * .0016 + pu * k) @ M(None)
    words('KM 45 R', .040, 'plastic').data.transform(M(.023)); words('2006', .050, 'plastic').data.transform(M(-.023)); [bolt(pc + r * s * .088 + pu * .040, pn, .0042) for s in (1, -1)]
    lathe([(0, .008), (.014, .006), (.017, 0)], pn, pc - pu * .072 - pn * .008, 20, 'light_brake', 'Body', 0)
    return lc

def build(sprung=True):
    global SL, SW, SH
    SL, SW, SH = ('Slider', 'Swing', 'Shock') if sprung else ('Fork', 'Body', 'Body')
    g = Geo(.685, .302, -.675, .312, 26.0, .040); wheels(g); fork(g); hc = cockpit(g); frame(g); engine(g); bodywork(g); lc = tail(g)
    I = Matrix.Identity(4); F_ = g.pivot(.60); Tr = Matrix.Translation; q = RIDE; m = lambda t: Tr((-t[0], t[1], t[2])); T = TAIL
    extra = {'Slider': (F_, 'Fork'), 'Swing': (Tr((0, *PIVOT)), None), 'Shock': (Tr((0, *TOP)) @ Matrix.Rotation(-math.atan2(TOP[0] - FOOT[0], TOP[1] - FOOT[1]), 4, 'X'), None)} if sprung else {}
    return {'Body': (I, None), 'Fork': (F_, None), 'WheelF': (Tr((0, g.yf, g.zf)), 'Fork'), 'WheelR': (Tr((0, g.yr, g.zr)), None), 'LightHead': (Tr(hc), 'Fork'), 'LightBrake': (Tr(lc), None), 'GripR': (Tr(q['grip']), 'Fork'), 'GripL': (m(q['grip']), 'Fork'), 'PegR': (Tr(q['peg']), None), 'PegL': (m(q['peg']), None), 'Seat': (Tr(q['seat']), None),
            'SeatTop': (Tr(SEATTOP), None), 'TailRail': (Tr((0, T[1], T[2])), None), 'TailRailR': (Tr(T), None), 'TailRailL': (m(T), None), **extra}
