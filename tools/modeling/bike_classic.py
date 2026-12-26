"""Original upright classic single: one tall finned cylinder, flat-sided ridge tank, six-sided tool boxes, wire wheels,
deep mudguards, two seats, long low silencer, leg guard and saree guard. Blender +Y = forward, +X = rider's right."""
from kmparts import *
from kmlib import _interp as kmlib_interp
from bike_naked import shock, cover_round, CAST, GUN
NAME = 'km_classic'; TREAD = 'road'; CENTRE = (0, 0, .55)
COL = {'paint_primary': (.110, .150, .060), 'paint_secondary': (.60, .53, .40)}
RIDE = dict(seat=(0, -.300, .795), grip=(.325, .280, 1.043), gax=(.130, -.066, -.003), peg=(.215, -.085, .352))
SEATTOP = (0, -.300, .793); TAIL = (.147, -.800, .822)
ALLOY = (.97, .965, .95); BLACK = (.075, .075, .078); IRON = (.30, .295, .29)

PIVOT = (-.165, .375); TOP, FOOT = (-.552, .6880), (-.632, .3916)      # swing arm bolt; rear spring mounts, 0.307 m apart as BikeVisual.SHOCK_LONG expects
SL, SW, SH = 'Slider', 'Swing', 'Shock'       # move with the wheels: Slider under Fork, Swing about the bolt, Shock between its mounts
def move(n0, group):
    for o in parts[n0:]: o['group'] = group
def far(o):
    """only in the far file, never thinned"""
    o.name = 'far ' + o.name; o['lod'] = 2; o['lodmin'] = 2; return o

def lug(at, axis, r, w, m='metal_dark', G='Body', lod=1):
    return lathe([(0, w / 2), (r * .86, w / 2), (r, w / 2 - .002), (r, -w / 2 + .002), (r * .86, -w / 2), (0, -w / 2)], axis, at, 20, m, G, lod, name='lug')

def nut(at, axis, r=.011, h=.010, G='Body', m='chrome', lod=0):
    return lathe([(0, h), (r * .80, h), (r, h - .002), (r, 0)], axis, at, 6, m, G, lod, smooth=20, name='nut')

def drum_hub(G, y, z, R, w0, w1, r_ax, m='metal'):
    """full-width finned alloy hub from x=w0 to x=w1 with flanges for the spokes"""
    p = [(r_ax, w0), (R * .80, w0), (R * .84, w0 + .004), (R + .006, w0 + .006), (R + .006, w0 + .011), (R - .004, w0 + .013)]
    a, b = w0 + .016, w1 - .016; n = 6
    for i in range(n):
        h = a + (b - a) * i / n; s = (b - a) / n; p += [(R - .012, h), (R - .012, h + s * .45), (R - .003, h + s * .50), (R - .003, h + s * .95)]
    p += [(R - .004, w1 - .013), (R + .006, w1 - .011), (R + .006, w1 - .006), (R * .84, w1 - .004), (R * .80, w1), (r_ax, w1)]
    return lathe(p, (1, 0, 0), (0, y, z), 48, m, G, 1, smooth=30, name='hub')

def wheels(g):
    G, y, z = 'WheelF', g.yf, g.zf; tyre(G, y, z, .325, .0500, .2413, .034, rep=9); rim(G, y, z, .2413, .034, 'chrome'); wire_spokes(G, y, z, .044, .222, .032, 40, 'chrome')
    hub(G, y, z, [(.012, -.052), (.040, -.052), (.050, -.047), (.050, -.036), (.032, -.028), (.028, 0), (.032, .028), (.050, .036), (.050, .044), (.034, .052), (.012, .052)], 'metal'); disc(G, y, z, -.060, .142, .094, nh=7)
    tube([(0, y - .010, z + .226), (0, y - .008, z + .200)], .0035, 'metal', G, 0, smooth_path=False); parts[-1].name = 'valve'
    far(lathe([(0, .105), (.013, .105), (.013, .052), (.048, .050), (.048, -.050), (.013, -.052), (.013, -.105), (0, -.105)], (1, 0, 0), (0, y, z), 12, 'metal', G, 2)); far(lathe([(.142, .003), (.142, -.003), (.094, -.003), (.094, .003), (.142, .003)], (1, 0, 0), (-.060, y, z), 16, 'metal_dark', G, 2))
    G, y, z = 'WheelR', g.yr, g.zr; tyre(G, y, z, .318, .0580, .2286, .038, rep=9); rim(G, y, z, .2286, .042, 'chrome'); wire_spokes(G, y, z, .082, .210, .040, 40, 'chrome')
    drum_hub(G, y, z, .082, -.058, .056, .013); far(lathe([(0, .110), (.013, .110), (.013, .058), (.086, .056), (.086, -.058), (.013, -.060), (.013, -.110), (0, -.110)], (1, 0, 0), (0, y, z), 14, 'metal', G, 2)); sprocket(G, y, z, -.078, .098, 40, .046, m='metal_dark'); lathe([(.030, 0), (.046, 0), (.046, .022), (.030, .022)], (1, 0, 0), (-.078, y, z), 28, 'metal_dark', G, 1)
    tube([(0, y - .010, z + .213), (0, y - .008, z + .188)], .0035, 'metal', G, 0, smooth_path=False)
    for G, y, z, w, r in (('WheelF', g.yf, g.zf, .0484, .280), ('WheelR', g.yr, g.zr, .0566, .270)):
        for s in (1, -1): ring_text('MILESTONE HIGHWAY', r, .013, s * w, y, z, 2.2, G)

def fork(g):
    xl = .100; Y1, Y2 = .475, .665; F = 'Fork'
    for s in (1, -1):
        p = g.fk(s * xl, 0, 0)
        lathe([(0, -.040), (.017, -.040), (.023, -.032), (.0255, -.010), (.0255, .285), (.0285, .290), (.0295, .296), (.0295, .318), (.0275, .324), (.0215, .326)], g.a, p, 28, 'metal', SL, 2, name='lower leg')
        lathe([(.0190, .20), (.0190, .70)], g.a, p, 24, 'chrome', F, 2, name='stanchion')
        pr = [(.0265, .322), (.0290, .326)]; n = 7            # rubber gaiter: rides on the lower leg and slips up inside the shroud
        for i in range(n): h = .330 + i * .0165; pr += [(.0252, h), (.0298, h + .0055), (.0298, h + .0085), (.0252, h + .0140)]
        lathe(pr + [(.0255, .446), (.0200, .450)], g.a, p, 26, 'rubber', SL, 1, smooth=50, name='gaiter')
        lathe([(.0302, .444), (.0335, .445), (.0335, .456), (.0315, .458)], g.a, p, 28, 'chrome', F, 1)
        lathe([(.0312, .455), (.0312, .640), (.0330, .642), (.0330, .650), (.028, .652)], g.a, p, 30, 'paint_primary', F, 2, name='shroud')
        lathe([(.0205, .676), (.0225, .679), (.0225, .690), (.0195, .694), (.0110, .695), (.0100, .699), (0, .699)], g.a, p, 24, 'chrome', F, 1, name='fork cap')
        # axle clamp
        plate(fillet([(-.024, -.020), (.024, -.020), (.027, .008), (.020, .040), (-.020, .040), (-.027, .008)], .012), .036, (p, g.f, g.a), [], .005, 3, 'metal', SL, 1, 'axle lug'); nut(g.fk(s * (xl + .018), 0, 0), (s, 0, 0), .0145, .013, SL, 'chrome', 1); bolt(g.fk(s * xl, -.026, .012), -g.f, .0048, SL, 'metal')
        # lamp ear, pressed steel with a raised rim
        e0, e1 = g.fk(s * (xl - .004), .028, .565), None
        plate(fillet([(-.004, -.034), (.052, -.028), (.104, -.016), (.112, .004), (.100, .020), (.050, .030), (-.004, .038)], .012, 4), .004, (g.fk(s * (xl + .001), .026, .562), V((0, .985, .17)), V((0, -.17, .985))), [fillet([(.018, -.012), (.060, -.008), (.060, .010), (.018, .016)], .006, 3)], .0012, 2, 'paint_primary', F, 1, 'lamp ear')
    n0 = len(parts); tube([g.fk(-xl - .012, 0, 0), g.fk(xl + .012, 0, 0)], .010, 'metal', F, 1, smooth_path=False)
    caliper(F, g.yf, g.zf, -.060, .142, 160, 44, 'metal_dark', .024, .054)
    plate(fillet([(-.018, .050), (-.064, .066), (-.070, .118), (-.050, .128), (-.018, .105)], .010), .010, (g.fk(-.094, 0, 0), g.f, g.a), [], .002, 1, 'metal', F, 1, 'caliper lug'); move(n0, SL)
    for al, th in ((Y1, .034), (Y2, .024)):
        plate(fillet([(-xl - .034, 0), (-xl - .022, .032), (-.055, .028), (.055, .028), (xl + .022, .032), (xl + .034, 0), (xl + .022, -.032), (.036, -g.off - .032), (-.036, -g.off - .032), (-xl - .022, -.032)], .018), th, (g.fk(0, 0, al), (1, 0, 0), g.f), [], .005, 3, 'metal_dark' if al == Y1 else 'metal', F, 2, 'yoke')
        for s in (1, -1): bolt(g.fk(s * (xl + .010), -.031, al), -g.f, .0055, F)
    nut(g.fk(0, -g.off, Y2 + .011), g.a, .020, .014, F, 'chrome', 1)
    lathe([(.029, Y1 + .017), (.034, Y1 + .020), (.034, Y1 + .034), (.029, Y1 + .038), (.029, Y2 - .036), (.034, Y2 - .032), (.034, Y2 - .017), (.029, Y2 - .013)], g.a, g.fk(0, -g.off, 0), 30, 'metal_dark', 'Body', 2, name='headstock')
    # deep mudguard with rolled edge, two pairs of stays
    n0 = len(parts); arch(F, g.yf, g.zf, .342, .068, 38, 202, 'paint_primary', .056, taper=(.88, .90), pw=2.7, n=54, k=21, bev=.0024)
    for a, da in ((68, 0), (152, 0), (190, 0)):
        for s in (1, -1):
            t = math.radians(a); q = V((s * .0665, g.yf + .300 * math.cos(t), g.zf + .300 * math.sin(t))); tube([q, V((s * .073, g.yf + .20 * math.cos(t), g.zf + .20 * math.sin(t))), V((s * .080, g.yf - .015 + .035 * math.cos(t), g.zf + .035 * math.sin(t)))], .0042, 'chrome', F, 1, n=4, seg=8, name='stay')
            bolt(q + V((s * .001, 0, 0)), (s, 0, 0), .0058, F, 'chrome')
    for s in (1, -1): plate(fillet([(-.040, .290), (.036, .290), (.026, .330), (-.030, .330)], .008), .005, (g.fk(s * .070, 0, 0), g.f, g.a), [], .0012, 1, 'metal_dark', F, 1, 'guard bridge')
    move(n0, SL)
    return Y2

def cockpit(g):
    F = 'Fork'; bz = .982
    P = [(-.385, .2489, 1.0417), (-.240, .3225, 1.0450), (-.150, .376, 1.020), (-.062, .394, bz), (.062, .394, bz), (.150, .376, 1.020), (.240, .3225, 1.0450), (.385, .2489, 1.0417)]
    tube(P, .0112, 'chrome', F, 2, n=6, seg=14, name='bar'); tc = g.fk(0, -.010, .677)
    for s in (1, -1):
        loft([[V((s * .047 + a, tc.y + (.394 - tc.y) * t + b, tc.z + (bz - .008 - tc.z) * t)) for a, b in rrect(.030, .036, .008, 3)] for t in np.linspace(0, 1, 4)], 'metal', F, 1, True, 40, 'riser'); box((.032, .038, .020), (s * .047, .394, bz + .008), None, 'metal', F, 1, .005, 2)
        for a in (-.012, .012): bolt((s * .047, .394 + a, bz + .018), (0, 0, 1), .0045, F)
        d = V((s * RIDE['gax'][0], RIDE['gax'][1], RIDE['gax'][2])).normalized(); p = V((s * .272, .3063, 1.0443)); grip_set(p, d, s, m_lever='metal', master=s > 0)
        mirror_glass((s * .372, .318, 1.205), (0, -1, .02), (s, 0, 0), .106, .106, F, [(s * .226, .334, 1.056), (s * .240, .352, 1.100), (s * .318, .350, 1.172)], shape='round', chrome=True)
    # one alloy pod: big clock left of centre, small fuel clock on the right
    n = V((0, -.50, .866)).normalized(); u = V((0, .866, .50)); c = V((0, .462, 1.004)); ol = fillet([(-.088, -.036), (-.076, -.056), (.012, -.056), (.076, -.040), (.090, -.012), (.082, .022), (.020, .052), (-.066, .056), (-.090, .036)], .026, 6)
    plate(ol, .034, (c - n * .020, (1, 0, 0), u), [], .007, 3, 'metal_dark', F, 2, 'clock pod')
    for (x, dy, r, k) in ((-.030, 0, .0465, 13), (.052, -.010, .0265, 5)):
        q = c + V((x, 0, 0)) + u * dy; lathe([(r + .001, -.010), (r + .003, .004), (r + .001, .0085), (r - .003, .0085), (r - .004, .003)], n, q, 40, 'chrome', F, 1, name='bezel'); lathe([(0, .0012), (r - .003, .0012)], n, q, 36, 'plastic', F, 1); lathe([(0, .0062), (r - .004, .0060)], n, q, 32, 'glass', F, 0)
        for i in range(k):
            a = math.radians(225 - 270 * i / (k - 1)); e = V((math.cos(a), 0, 0)) + u * math.sin(a); L = r * (.24 if i % 2 == 0 else .14); tube([q + n * .0016 + e * (r * .86 - L), q + n * .0016 + e * (r * .86)], .0007 if r > .03 else .0005, 'plate', F, 0, smooth_path=False, seg=4)
        a = math.radians(222 if r > .03 else 80); e = V((math.cos(a), 0, 0)) + u * math.sin(a); tube([q + n * .0026 - e * r * .15, q + n * .0026 + e * r * .72], .0009, 'light_brake', F, 0, smooth_path=False, seg=5); lathe([(0, .0045), (r * .09, .0040), (r * .11, .001)], n, q, 14, 'metal_dark', F, 0)
        if r > .03:
            for v, a in (('0', 225), ('40', 157), ('80', 90), ('120', 22), ('160', -45)): a = math.radians(a); text(v, .0085, (q + n * .0014 + (V((math.cos(a), 0, 0)) + u * math.sin(a)) * r * .50, (1, 0, 0), u), 'plate', F, 0, .0001)
    for i, m in enumerate(('light_signal', 'paint_primary')): lathe([(0, .0022), (.0028, .0016), (.0034, 0)], n, c + V((.040 + i * .018, 0, 0)) + u * (.022 - i * .004), 10, m, F, 0)
    # head lamp
    hc = g.fk(0, .122, .562); f = V((0, 1, -.03)).normalized()
    lathe([(0, -.112), (.022, -.110), (.046, -.099), (.068, -.076), (.082, -.042), (.0885, -.004), (.0895, .012)], f, hc, 48, 'paint_primary', F, 2, name='lamp shell'); lathe([(.0890, .008), (.0935, .010), (.0955, .015), (.0955, .024), (.0930, .031), (.0880, .034), (.0845, .031)], f, hc, 52, 'chrome', F, 2, name='lamp rim')
    lathe([(.0855, .030), (.078, .010), (.062, -.014), (.040, -.030), (.024, -.036), (0, -.037)], f, hc, 44, 'chrome', F, 1, name='reflector'); lathe([(0, .0475), (.025, .0465), (.050, .0425), (.072, .0360), (.0860, .0300)], f, hc, 44, 'glass', F, 1, name='lens')
    lathe([(0, .004), (.014, .002), (.026, -.006), (.033, -.018), (.034, -.030)], f, hc, 28, 'light_head', 'LightHead', 2, name='lamp'); lathe([(.0700, .016), (.0735, .0195), (.0775, .018), (.0790, .012), (.0700, .012)], f, hc, 44, 'light_head', 'LightHead', 1, name='halo')
    u2 = V((0, .03, 1)).normalized()
    for x in np.linspace(-.066, .066, 13):      # pressed flutes in the glass
        h = math.sqrt(.080 ** 2 - x * x); tube([hc + V((x, 0, 0)) + u2 * h * t + f * (.0480 - .0175 * ((x * x + (h * t) ** 2) / .0065)) for t in np.linspace(-1, 1, 7)], .0011, 'glass', F, 0, smooth_path=False, seg=5, caps=False, name='flute')
    for s in (1, -1): lug(hc + V((s * .096, -.004, 0)), (1, 0, 0), .012, .016, 'chrome', F); d = V((s, 0, 0)); indicator(g.fk(s * .103, .034, .500), d, F, .040, style='round')
    lathe([(0, .0), (.0032, .0), (.0032, .010), (0, .010)], f, hc + V((0, 0, -.0925)) + f * .024, 8, 'chrome', F, 0)
    # cables and brake hose
    tube([(.232, .356, 1.045), (.200, .392, 1.052), (.165, .452, 1.035), (.120, .505, .955), (.115, .490, .84), (.112, .515, .70), (.112, .585, .55)][:4] + [(.085, .470, .84), (.030, .425, .72)], .0040, 'rubber', F, 1, n=8, seg=8, name='cable')
    tube([(-.232, .356, 1.045), (-.200, .392, 1.052), (-.160, .455, 1.03), (-.112, .500, .95), g.fk(-.128, -.020, .60), g.fk(-.142, -.012, .52), g.fk(-.142, -.012, .42)], .0044, 'rubber', F, 1, n=8, seg=8, name='hose')
    for s in (1, -1): box((.018, .020, .020), g.fk(s * .139, -.012, .420), (g.r, 0, 0), 'metal_dark', F, 0 if s > 0 else 1, .003, name='hose clip'); box((.014, .008, .012), g.fk(s * .131, -.006, .450), (g.r, 0, 0), 'metal_dark', F, 0, .001, name='hose clip')
    q = g.fk(-.142, -.012, .42); tube([q + g.a * .100, q, q - g.a * .120, g.fk(-.136, -.024, .220), (-.098, .600, .455)], .0042, 'rubber', SL, 1, n=6, seg=8, name='hose')        # the lower half slides in the clip
    q = g.fk(.142, -.012, .42); tube([q + g.a * .100, q, q - g.a * .250, g.fk(.134, -.034, .070), g.fk(.068, -.030, .030)], .0032, 'rubber', SL, 0, n=6, seg=7, name='speedo cable')
    tube([(-.030, .470, .965), (-.05, .478, .90), (.045, .440, .85), g.fk(.060, -.046, .565), g.fk(.112, -.050, .535), g.fk(.140, -.022, .480), g.fk(.142, -.012, .420)], .0034, 'rubber', F, 0, n=7, seg=7, name='speedo cable')
    return hc

def frame(g):
    T = lambda pts, r=.0145, l=2, m='metal_dark', n=4: [tube([(s * x, y, z) for x, y, z in pts], r, m, 'Body', l, n=n, seg=12, name='frame') for s in (1, -1)]
    tube([(0, .425, .855), (0, .300, .812), (0, .10, .775), (0, -.10, .742)], .0215, 'metal_dark', 'Body', 2, seg=14, name='frame'); tube([(0, .432, .780), (0, .372, .690), (0, .318, .565), (0, .280, .430), (0, .266, .370)], .0205, 'metal_dark', 'Body', 2, seg=14, name='frame')
    T([(.012, .405, .745), (.030, .330, .770), (.036, .180, .752)], .0095, 1); T([(.0, -.095, .742), (.070, -.115, .722), (.100, -.150, .640), (.108, -.172, .500), (.106, -.170, .360), (.095, -.150, .262)], .0145)
    T([(.045, -.085, .738), (.112, -.200, .706), (.124, -.340, .702), (.124, -.560, .708), (.120, -.760, .728), (.085, -.880, .735), (0, -.900, .737)], .0125); T([(.106, -.185, .420), (.110, -.330, .540), (.120, -.500, .700)], .0110)
    tube([(-.125, -.165, .375), (.125, -.165, .375)], .017, 'metal_dark', 'Body', 1, smooth_path=False); tube([(-.120, -.560, .700), (.120, -.560, .700)], .012, 'metal_dark', 'Body', 1, smooth_path=False)
    for s in (1, -1):
        nut((s * .124, -.165, .375), (s, 0, 0), .014, .010, lod=1)
        plate(fillet([(.300, .455), (.300, .375), (.215, .335), (.175, .370), (.215, .415)], .014), .007, YZ(s * .052), [circle2(.258, .395, .010, 12)], .0015, 1, 'metal_dark', 'Body', 1, 'engine plate'); [bolt((s * .056, a, b), (s, 0, 0), .0072, 'Body', 'chrome', 0, .006) for a, b in ((.287, .438), (.285, .386), (.222, .356))]
        plate(fillet([(-.120, .735), (.055, .752), (.075, .722), (.040, .700), (-.090, .700)], .012), .006, YZ(s * .030), [], .0015, 1, 'metal_dark', 'Body', 0, 'head stay')
        # peg plates: rider and pillion
        plate(fillet([(-.205, .420), (-.150, .430), (-.045, .372), (-.045, .335), (-.110, .325), (-.200, .335)], .016), .008, YZ(s * .124), [circle2(-.085, .352, .0075, 10)], .002, 2, 'metal_dark', 'Body', 1, 'peg plate')
        tube([(s * .124, -.085, .352), (s * .170, -.085, .352)], .0115, 'metal', 'Body', 1, smooth_path=False); footpeg((s * .166, -.085, .352), s, L=.098)
        plate(fillet([(-.300, .505), (-.262, .510), (-.440, .372), (-.480, .376), (-.476, .408)], .012), .007, YZ(s * .129), [], .0018, 1, 'metal_dark', 'Body', 1, 'pillion plate'); tube([(s * .115, -.285, .505), (s * .131, -.285, .505)], .008, 'metal', 'Body', 0, smooth_path=False); footpeg((s * .133, -.458, .392), s, L=.078)
    n0 = len(parts)
    # swing arm: round-cornered steel section, open axle slots
    for s in (1, -1):
        loft([[V((s * (.098 + .012 * min(1, t * 2.2)) + a, -.165 + (g.yr + .165 - .035) * t, .375 + (g.zr - .375) * t + b)) for a, b in rrect(.026, .052 - .014 * t, .010, 4)] for t in np.linspace(0, 1, 10)], 'metal_dark', 'Body', 2, True, 40, 'swingarm')
        plate(fillet([(g.yr - .052, g.zr - .020), (g.yr + .045, g.zr - .022), (g.yr + .045, g.zr + .024), (g.yr - .052, g.zr + .020)], .010), .012, YZ(s * .110), [fillet([(g.yr - .032, g.zr - .009), (g.yr + .022, g.zr - .009), (g.yr + .022, g.zr + .009), (g.yr - .032, g.zr + .009)], .008)], .002, 1, 'metal_dark', 'Body', 1, 'axle plate')
        nut((s * .116, g.yr, g.zr), (s, 0, 0), .0165, .013, lod=1); tube([(s * .110, g.yr - .040, g.zr), (s * .110, g.yr - .066, g.zr)], .005, 'metal', 'Body', 0, smooth_path=False)
        plate(fillet([(-.606, .318), (-.660, .312), (FOOT[0] - .017, FOOT[1] + .010), (FOOT[0], FOOT[1] + .017), (FOOT[0] + .017, FOOT[1] + .010)], .008), .012, YZ(s * .118), [], .002, 1, 'metal_dark', 'Body', 1, 'spring foot')
    tube([(-.118, g.yr, g.zr), (.118, g.yr, g.zr)], .0105, 'metal', 'Body', 1, smooth_path=False)
    # drum brake plate, arm and rod on the right
    lathe([(0, .078), (.018, .078), (.022, .074), (.050, .072), (.070, .066), (.078, .060), (.080, .054)], (1, 0, 0), (0, g.yr, g.zr), 40, 'metal', 'Body', 2, name='brake plate'); plate(fillet([(-.012, -.062), (.012, -.062), (.008, -.128), (-.008, -.128)], .007), .005, ((.084, g.yr + .030, g.zr + .010), (0, 1, 0), (0, 0, 1)), [], .001, 1, 'metal', 'Body', 1, 'brake arm')
    tube([(.088, g.yr + .030, g.zr - .108), (.099, -.40, .232), (.117, -.14, .268), (.143, -.045, .290)], .0038, 'metal', 'Body', 1, n=5, seg=8, name='brake rod'); tube([(.074, g.yr + .045, g.zr + .030), (.092, -.50, .372), (.098, -.42, .366)], .006, 'metal_dark', 'Body', 0)
    # final drive with a pressed chain cover
    chain(-.088, .372, .034, g.yr, g.zr, .098, -.078)
    plate(fillet([(-.800, .330), (-.770, .410), (-.700, .438), (-.600, .432), (-.200, .440), (-.185, .418), (-.560, .392), (-.690, .400), (-.755, .372), (-.775, .322)], .012), .020, YZ(-.079), [], .004, 2, 'metal_dark', 'Body', 1, 'chain cover')
    move(n0, SW); n0 = len(parts)
    for s in (1, -1):
        # rear springs: chrome coils under a pressed top cover
        a, b = V((s * .141, *TOP)), V((s * .141, *FOOT)); shock(a, b, .0290, 'chrome', 'Body', 9, r=.0046); e = (b - a).normalized(); lathe([(.0335, .012), (.0345, .016), (.0345, .125), (.0335, .130), (.031, .128)], e, a, 30, 'metal_dark', 'Body', 1, name='shock cover'); lathe([(.0348, .118), (.0358, .120), (.0358, .128), (.0348, .130)], e, a, 30, 'chrome', 'Body', 0); nut(a + V((s * .016, 0, 0)), (s, 0, 0), .011, .009); nut(b + V((s * .016, 0, 0)), (s, 0, 0), .011, .009)
        far(lathe([(0, 0), (.030, 0), (.030, .300), (0, .300)], e, a, 6, 'metal_dark', 'Body', 2))
    move(n0, SH)
    for s in (1, -1): lathe([(0, .012), (.017, .012), (.017, -.016), (0, -.016)], (s, 0, 0), (s * .118, *TOP), 18, 'metal_dark', 'Body', 1, name='spring mount')
    # stands
    T([(.075, -.215, .262), (.092, -.300, .180), (.112, -.390, .150)], .0095, 1); tube([(-.104, -.330, .166), (.104, -.330, .166)], .008, 'metal_dark', 'Body', 1, smooth_path=False)
    tube([(-.120, -.040, .262), (-.165, -.150, .236), (-.180, -.270, .243)], .0095, 'metal_dark', 'Body', 1); box((.034, .046, .007), (-.182, -.285, .245), (.1, .1, 0), 'metal_dark', 'Body', 0, .002)

def fins(at, sizes, x_off=0, m='metal_dark', th=.0030, lod=0, notch=None):
    for h, w, d, r in sizes:
        o, A, B = at(x_off, 0, h), V((1, 0, 0)), at(0, 1, 0) - at(0, 0, 0)
        plate(fillet([(-w / 2, -d / 2), (w / 2, -d / 2), (w / 2, d / 2), (-w / 2, d / 2)], r, 5), th, (o, A, B), [], .0009, 1, m, 'Body', lod, 'fin')

def engine(g):
    cy, cz = .105, .345; lean = math.radians(5); up = V((0, math.sin(lean), math.cos(lean))); fo = V((0, math.cos(lean), -math.sin(lean))); o = V((0, cy, .425)); at = lambda x, a, h: o + V((x, 0, 0)) + fo * a + up * h; R = Matrix(((1, 0, 0), tuple(fo), tuple(up))).transposed()
    # crankcase: round flywheel chamber flowing into the gearbox, centre joint and sump ribs
    tint(CAST); case = [(.262, .360), (.246, .420), (.190, .446), (.030, .446), (-.030, .438), (-.125, .452), (-.172, .420), (-.176, .330), (-.140, .262), (-.040, .222), (.120, .212), (.215, .240), (.255, .300)]
    ol = fillet(case, .045, 6); plate(ol, .150, YZ(0), [], .010, 3, 'metal_dark', 'Body', 2, 'case'); C = V((.045, .335)); plate([C + (p - C) * 1.022 for p in ol], .009, YZ(0), [], .002, 1, 'metal_dark', 'Body', 1, 'case joint')
    for k in range(6): box((.120, .0045, .012), (0, -.010 + k * .034, .217 - .002 * abs(k - 3)), None, 'metal_dark', 'Body', 0, .001, 1, 'sump rib')
    for y, z in ((.262, .375), (.236, .262), (.090, .205), (-.080, .232), (-.180, .372), (-.100, .455), (.030, .452)): lathe([(0, .007), (.0075, .007), (.0085, .005), (.0085, -.007), (.0075, -.007), (0, -.007)], (1, 0, 0), (0, y, z), 10, 'metal', 'Body', 0)
    # barrel (dark) and head (raw alloy) with deep square fins that grow upwards
    tint(IRON); box((.136, .122, .175), at(0, 0, .085), R, 'metal_dark', 'Body', 1, .012, 2, 'barrel'); fins(at, [(.020 + i * .0131, .176 + .0036 * i, .156 + .0022 * i, .030) for i in range(10)], th=.0046, lod=1); frus = lambda L: far(loft([[at(a * w / 2, b * d / 2, h) for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))] for h, w, d in L], 'metal_dark', 'Body', 2, True, 20)); frus(((-.010, .168, .150), (.146, .206, .174)))
    tint(CAST); box((.146, .132, .125), at(0, 0, .215), R, 'metal_dark', 'Body', 1, .012, 2, 'head'); fins(at, [(.1555 + i * .0150, w, d, .026) for i, (w, d) in enumerate(((.218, .180), (.222, .182), (.222, .182), (.214, .178), (.200, .170), (.182, .160)))], th=.0052, lod=1); frus(((.146, .214, .178), (.200, .218, .180), (.244, .176, .156)))
    box((.128, .134, .006), at(0, 0, .1475), R, 'metal', 'Body', 0, .001, 1)
    # one-piece cam cover: stepped, with a ridge that repeats the tank's
    ro = lambda q, w=.156, d=.142: [(p.x, p.y) for p in fillet([(-w / 2 * q, -d / 2 * q), (w / 2 * q, -d / 2 * q), (w / 2 * q, d / 2 * q), (-w / 2 * q, d / 2 * q)], .034 * q, 5)]
    loft([[at(a, b, h) for a, b in ro(q)] for q, h in ((1.0, .242), (1.0, .262), (.975, .266), (.965, .280), (.90, .291), (.74, .297), (.30, .299))], 'metal', 'Body', 2, True, 34, 'cam cover'); box((.014, .108, .012), at(0, 0, .300), R, 'metal', 'Body', 1, .004, 2)
    for a in (-1, 1):
        for b in (-1, 1): nut(at(a * .054, b * .054, .284), up, .0085, .012); tube([at(a * .078, b * .068, .010), at(a * .078, b * .068, .150)], .0045, 'metal', 'Body', 0, smooth_path=False, seg=8)
    # cam-chain tunnel on the left, cast into the fins; spark plug on the right
    tint(CAST); loft([[at(-.098 + a, b, h) for a, b in rrect(.038, .076 + d, .013, 4)] for h, d in ((-.012, .010), (.010, 0), (.150, 0), (.240, .012))], 'metal_dark', 'Body', 1, True, 40, 'cam tunnel'); tint()
    lathe([(0, .020), (.021, .020), (.025, .016), (.025, .0)], (-1, 0, 0), at(-.078, 0, .262), 24, 'metal', 'Body', 1); sp = at(.080, .018, .205); sd = V((.88, .15, .45)).normalized()
    lathe([(.008, 0), (.011, .001), (.011, .012), (.0065, .013), (.0065, .030)], sd, sp, 6, 'metal', 'Body', 0); tube([sp + sd * .026, sp + sd * .060, sp + sd * .080 + V((.004, -.030, .012)), V((.100, -.02, .700)), V((.045, -.075, .708))], lambda s: .0095 if s < .42 else .0040, 'rubber', 'Body', 1, n=6, seg=10, name='plug lead')
    # right cover: long stepped casting. left covers: round generator and sprocket cover
    tint(None); L1 = fillet([(.250, .352), (.226, .418), (.140, .440), (.020, .418), (-.080, .425), (-.142, .398), (-.156, .340), (-.112, .282), (-.010, .258), (.100, .236), (.205, .262)], .042, 6)
    plate(L1, .012, YZ(.080), [], .002, 1, 'metal_dark', 'Body', 1, 'gasket'); plate([C + (p - C) * .985 for p in L1], .036, YZ(.098), [], .009, 4, 'metal', 'Body', 2, 'right cover')
    c1, c2 = V((.135, .338)), V((-.055, .345))
    for c, r, h in ((c1, .076, .015), (c2, .054, .010)): lathe([(0, h), (r * .30, h), (r * .34, h - .002), (r * .80, h - .0035), (r * .88, h + .0005), (r * .96, h - .001), (r, h - .006), (r, -.004)], (1, 0, 0), (.115, *c), 48, 'metal', 'Body', 1, smooth=32, name='cover boss')
    for i, p in enumerate(L1[3::8]): q = C + (p - C) * .945; lathe([(0, .0215), (.0062, .0215), (.0075, .020), (.0075, 0)], (1, 0, 0), (.098, *q), 12, 'metal', 'Body', 0)
    lathe([(0, .004), (.011, .004), (.015, .005), (.015, 0)], (1, 0, 0), (.1158, .035, .290), 20, 'chrome', 'Body', 0); lathe([(0, .0052), (.0105, .0045)], (1, 0, 0), (.1158, .035, .290), 16, 'light_signal', 'Body', 0)
    lathe([(0, .012), (.012, .012), (.014, .010), (.014, 0)], (1, 0, 0), (.116, -.010, .402), 12, 'plastic', 'Body', 0)
    plate(fillet([(.238, .345), (.215, .415), (.130, .436), (.045, .410), (.022, .340), (.050, .262), (.130, .236), (.215, .268)], .04, 6), .034, YZ(-.090), [], .008, 4, 'metal', 'Body', 2, 'left cover'); lathe([(0, .017), (.022, .017), (.026, .014), (.062, .011), (.067, .014), (.073, .013), (.077, .006), (.077, -.004)], (-1, 0, 0), (-.107, .130, .338), 48, 'metal', 'Body', 1, smooth=32, name='cover boss')
    for k in range(5): a = 2 * PI * k / 5 + .5; bolt((-.118, .130 + .045 * math.cos(a), .338 + .045 * math.sin(a)), (-1, 0, 0), .0052, 'Body', 'metal')
    plate(fillet([(.020, .422), (-.120, .432), (-.158, .395), (-.158, .325), (-.110, .290), (.030, .282), (.050, .350)], .028, 5), .030, YZ(-.090), [fillet([(-.060 - k * .024, .392), (-.048 - k * .024, .392), (-.048 - k * .024, .330), (-.060 - k * .024, .330)], .005, 2) for k in range(3)], .006, 3, 'metal_dark', 'Body', 1, 'sprocket cover')
    # kick starter, brake pedal, rocking gear pedal
    lathe([(0, .030), (.013, .030), (.016, .027), (.016, 0)], (1, 0, 0), (.112, -.112, .345), 18, 'chrome', 'Body', 1); K = catmull([(.136, -.112, .345), (.146, -.150, .400), (.158, -.205, .480), (.166, -.222, .512)], 6); sweep(K, lambda i, s: rrect(.013, .020 - .006 * s, .005, 3), 'chrome', 'Body', 1, up=(1, 0, 0), name='kick arm'); lathe([(0, 0), (.0085, 0), (.0110, .004), (.0110, .068), (.0085, .072), (0, .072)], (.97, -.10, .2), (.160, -.222, .514), 16, 'rubber', 'Body', 1)
    P = catmull([(.150, -.030, .305), (.166, .030, .292), (.178, .080, .305), (.186, .098, .318)], 6); sweep(P, lambda i, s: rrect(.009, .018 - .004 * s, .003, 2), 'chrome', 'Body', 1, up=(0, 0, 1), name='pedal'); box((.052, .034, .008), (.196, .104, .324), (.25, 0, 0), 'rubber', 'Body', 1, .003); lug((.146, -.030, .305), (1, 0, 0), .013, .020)
    P = catmull([(-.196, .118, .362), (-.186, .085, .345), (-.158, .025, .335), (-.158, -.020, .345), (-.178, -.135, .412), (-.190, -.165, .420)], 6); sweep(P, lambda i, s: rrect(.009, .014, .003, 2), 'chrome', 'Body', 1, up=(0, 0, 1), name='pedal'); lug((-.150, .000, .338), (1, 0, 0), .012, .030)
    for q in (P[0], P[-1]): lathe([(0, 0), (.0095, 0), (.0105, .003), (.0105, .042), (.0095, .045), (0, .045)], (-1, 0, 0), q + V((.006, 0, 0)), 14, 'rubber', 'Body', 1)
    # intake and centre box
    tint(BLACK); tube([at(0, -.062, .215), at(0, -.110, .220), (0, -.030, .628)], .0235, 'rubber', 'Body', 1, n=5, seg=18); lathe([(0, -.034), (.026, -.034), (.029, -.030), (.029, .030), (.026, .034), (0, .034)], (0, 1, .1), (0, -.062, .622), 26, 'metal_dark', 'Body', 1, name='throttle body'); box((.055, .040, .036), (.036, -.062, .628), None, 'metal_dark', 'Body', 0, .006); tint(); tube([(0, -.090, .618), (0, -.150, .612)], .027, 'rubber', 'Body', 1, smooth_path=False, seg=18)
    plate(fillet([(-.150, .4625), (-.150, .6975), (-.420, .6975), (-.420, .632), (-.374, .567), (-.338, .502), (-.326, .4625)], .014, 3), .195, YZ(0), [], .008, 3, 'plastic', 'Body', 2, 'air box'); box((.120, .060, .16), (0, -.165, .54), None, 'plastic', 'Body', 1, .012, 2)
    # exhaust on the right, long low silencer
    a = at(0, .070, .200); H = [a, a + V((.004, .040, -.004)), (.038, .268, .578), (.082, .285, .490), (.112, .262, .372), (.126, .205, .268), (.135, .110, .222), (.142, -.040, .215), (.148, -.190, .222)]
    tube(H, .0205, 'chrome', 'Body', 2, n=8, seg=18, name='header'); lathe([(.0205, .006), (.036, .006), (.038, .010), (.038, .018), (.036, .021), (.0215, .024)], V((0, 1, -.1)), a, 24, 'metal', 'Body', 1)
    for s in (1, -1): nut(a + V((s * .030, .020, 0)), (0, 1, -.1), .0065, .010)
    p0, ax = V((.148, -.175, .2215)), V((.030, -1, .062)).normalized(); L = .800
    lathe([(.0205, -.012), (.0235, -.010), (.0250, -.004), (.0250, .016), (.0235, .020), (.0262, .040), (.0340, .110), (.0405, .180), (.0432, .230), (.0440, .270), (.0440, .600), (.0452, .604), (.0452, .612), (.0438, .616), (.0425, .660), (.0370, .730), (.0300, L - .012), (.0290, L), (.0255, L + .001), (.0240, L - .010), (.0240, L - .080), (0, L - .080)], ax, p0, 40, 'chrome', 'Body', 2, smooth=28, name='silencer')
    box((.008, .040, .100), p0 + ax * .330 + V((-.040, 0, .060)), (0, .2, 0), 'metal_dark', 'Body', 1, .002); lathe([(.0445, .322), (.0458, .324), (.0458, .340), (.0445, .342)], ax, p0, 36, 'metal_dark', 'Body', 0)
    # leg guard: one chrome hoop in front of the engine, rubber sliders at the widest point
    for s in (1, -1):
        LG = catmull([(0, .372, .640), (s * .070, .372, .632), (s * .165, .352, .592), (s * .222, .335, .520), (s * .226, .325, .420), (s * .185, .312, .330), (s * .090, .296, .285), (0, .288, .282)], 8); tube(LG, .0115, 'chrome', 'Body', 2, seg=14, smooth_path=False, name='leg guard'); tube(LG[23:34], lambda q: .0148 + .0022 * (abs(q - .5) > .44), 'rubber', 'Body', 1, smooth_path=False, seg=14, name='sleeve')
    for z, y in ((.640, .372), (.282, .288)): box((.050, .040, .034), (0, y - .012, z), None, 'metal_dark', 'Body', 1, .005)
    tube([(0, .290, .400), (0, .288, .282)], .012, 'metal_dark', 'Body', 1, smooth_path=False)
    # horn and rectifier
    hq = V((-.112, .338, .692)); hn = V((-.10, 1, .05)).normalized(); lathe([(0, -.030), (.014, -.030), (.016, -.012), (.036, -.010), (.0395, -.004), (.0395, .004), (.037, .007), (.030, .006), (.012, .009), (0, .009)], hn, hq, 32, 'chrome', 'Body', 1, name='horn'); tube([(-.008, .372, .694), hq - hn * .028], .005, 'metal_dark', 'Body', 0, smooth_path=False); box((.062, .020, .046), (.054, .338, .692), (.35, 0, 0), 'metal_dark', 'Body', 1, .003); [box((.0025, .016, .046), (.030 + k * .008, .354, .692), (.35, 0, 0), 'metal_dark', 'Body', 0, 0) for k in range(7)]
    tube([(.030, .425, .720), (.050, .320, .752), (.060, .100, .738), (.088, -.052, .690), (.106, -.075, .560), (.098, -.062, .440)], .0040, 'rubber', 'Body', 0, name='cable'); tube([(-.040, .360, .745), (-.046, .180, .742), (-.060, -.040, .722), (-.100, -.140, .640), (-.098, -.200, .600)], .0055, 'rubber', 'Body', 0, name='loom')

TY = [-.118, -.060, .020, .110, .200, .290, .343]          # tank lines seen from the side and from above
TZ = {'top': [.845, .873, .900, .914, .913, .899, .884], 'half': [.092, .106, .120, .130, .131, .124, .116], 'low': [.703, .702, .705, .713, .724, .739, .750]}
def tank_line(k, y): return float(kmlib_interp(TY, TZ[k], [y])[0])
def tank_hull():
    out = []
    for y in np.r_[np.linspace(-.118, -.088, 5)[:-1], np.linspace(-.088, .262, 13)[:-1], np.linspace(.262, .343, 9)]:
        k = 1.0
        if y > .262: k = math.sqrt(max(0, 1 - ((y - .262) / .0835) ** 2))
        if y < -.088: k = math.sqrt(max(0, 1 - ((-.088 - y) / .036) ** 2))
        zt, w, zb = tank_line('top', y), tank_line('half', y), tank_line('low', y); zt -= .040 * (1 - k); zb += .030 * (1 - k) * (y > 0); w *= .60 + .40 * k; h = zt - zb
        out.append((y, [(0, zt + .002), (.013, zt - .0015), (.021, zt - .0110), (w * .70, zt - .0110 - h * .085), (w * .955, zt - .010 - h * .22), (w * .995, zt - h * .50), (w, zt - h * .80), (w * .90, zb + .008), (w * .66, zb)]))
    return Hull(out, sharp=(2,))
def tank_shape(y0, y1, v0, v1, n, k=72):
    """rounded outline that follows the tank's own top and bottom lines (v 0 = bottom, 1 = top)"""
    P = []
    for t in np.linspace(0, 2 * PI, k, endpoint=False):
        c, q = math.cos(t), math.sin(t); y = (y0 + y1) / 2 + (y1 - y0) / 2 * math.copysign(abs(c) ** (2 / n), c); v = (v0 + v1) / 2 + (v1 - v0) / 2 * math.copysign(abs(q) ** (2 / n), q)
        a, b = tank_line('low', y), tank_line('top', y); P.append(V((y, a + (b - a) * v)))
    return P

def seat_shell(st, y0, y1, pleats, name='seat', ny=68):
    H = Hull(st); o = strip(H, y0, y1, 0, 4, ny, 11, .016, 'seat', 'Body', 2, bev=.004, name=name); me = o.data; me.update(); N = [v.normal.copy() for v in me.vertices]
    edge = {}
    for v, n in zip(me.vertices, N):
        p = v.co; k = max(0, n.z) ** 1.2 * sum(math.exp(-((p.y - q) / .0042) ** 2) for q in pleats); fluff = max(0, n.z) * .0028 * (abs(math.sin(PI * (p.y - pleats[0]) / (pleats[1] - pleats[0]))) if min(pleats) < p.y < max(pleats) else 0); v.co = p + n * (fluff - .0042 * k)
    for s in (1, -1): tube([(s * q[0], y, q[1] + .0005) for y in np.linspace(y0 + .010, y1 - .010, 40) for q in [H.section(np.array([y]), np.array([2.0]))[0, 0]]], .0026, 'plate', 'Body', 1, smooth_path=False, seg=6, name='piping')
    return H

def bodywork(g):
    T = tank_hull(); strip(T, -.118, .343, 0, 8, 56, 30, .010, 'paint_primary', name='tank')
    # second colour: a flat-sided field that stops short of the edges, edged with a thin line
    fld = lambda g: tank_shape(-.080 - g, .292 + g, .17 - g * 5, .66 + g * 5, 5.0)
    panel(T, fld(.0038), [], .016, .0026, .0014, 'plate', name='pin', lod=1, v=(3, 7), bev=.0006); panel(T, fld(0), [], .014, .0030, .0024, 'paint_secondary', name='tank field', lod=2, v=(3, 7), bev=.0006)
    # knee pad: moulded rubber with five ribs
    kp = tank_shape(-.066, .092, .25, .58, 4.0); panel(T, kp, [], .014, .005, .0050, 'rubber', name='knee pad', lod=1, v=(3, 7), bev=.0022)
    for v in (.315, .365, .415, .465, .515):
        ys = np.linspace(-.054, .080, 12); zs = np.array([tank_line('low', y) + (tank_line('top', y) - tank_line('low', y)) * v for y in ys]); xs = T.side(ys, zs, 3, 7) + .0052
        for s in (1, -1): tube([(s * x, y, z) for x, y, z in zip(xs, ys, zs)], .0026, 'rubber', 'Body', 0, smooth_path=False, seg=8, name='pad rib')
    lathe([(.040, -.004), (.040, .003), (.0375, .006), (.034, .006), (.0330, .010), (.030, .013), (.018, .0145), (0, .015)], (0, -.02, 1), (0, .150, .9085), 44, 'chrome', 'Body', 1, name='cap'); [box((.0045, .012, .006), (.0335 * math.cos(a), .150 + .0335 * math.sin(a), .9170), (0, 0, a), 'chrome', 'Body', 0, .001, 1) for a in np.linspace(0, 2 * PI, 17)[:-1]]
    lathe([(0, 0), (.009, 0), (.009, .022), (0, .022)], (0, 0, -1), (-.060, .030, .716), 12, 'metal', 'Body', 0); tube([(-.060, .030, .694), (-.075, .010, .670), (-.040, -.055, .640)], .0045, 'rubber', 'Body', 0)
    # seats: broad rider saddle and a separate stepped pillion pad
    st = [(-.508, [(0, .772), (.080, .770), (.110, .762), (.116, .738), (.104, .712)]), (-.496, [(0, .812), (.096, .810), (.136, .794), (.143, .756), (.128, .712)]), (-.440, [(0, .809), (.104, .809), (.150, .792), (.158, .752), (.140, .708)]), (-.340, [(0, .795), (.104, .797), (.152, .783), (.160, .745), (.142, .704)]), (-.250, [(0, .797), (.084, .797), (.126, .782), (.136, .746), (.122, .704)]), (-.170, [(0, .815), (.060, .813), (.090, .798), (.099, .760), (.092, .708)]), (-.130, [(0, .829), (.050, .826), (.076, .808), (.085, .768), (.080, .712)]), (-.122, [(0, .812), (.044, .810), (.068, .796), (.076, .766), (.074, .718)])]
    seat_shell(st, -.508, -.122, list(np.arange(-.455, -.19, .036)))
    st = [(-.822, [(0, .800), (.060, .798), (.080, .790), (.088, .770), (.084, .726)]), (-.808, [(0, .838), (.074, .836), (.104, .822), (.114, .784), (.104, .726)]), (-.740, [(0, .846), (.088, .845), (.122, .830), (.130, .790), (.118, .726)]), (-.600, [(0, .843), (.090, .842), (.126, .826), (.134, .786), (.120, .724)]), (-.525, [(0, .836), (.084, .834), (.118, .818), (.126, .780), (.114, .722)]), (-.514, [(0, .800), (.070, .798), (.098, .788), (.106, .764), (.100, .724)])]
    seat_shell(st, -.822, -.514, list(np.arange(-.770, -.555, .036)), name='seat', ny=60)
    box((.215, .660, .022), (0, -.475, .716), (-.045, 0, 0), 'plastic', 'Body', 2, .006); [box((.030, .026, .010), (s * .080, -.512, .742), None, 'metal_dark', 'Body', 0, .002) for s in (1, -1)]
    for y, w, z, h in ((-.8185, .172, .763, .078), (-.5175, .196, .762, .078), (-.5035, .208, .738, .056)): box((w, .013, h), (0, y, z), None, 'seat', 'Body', 1, .006, 3, 'seat end')
    # rear mudguard, valance and stays
    arch('Body', g.yr, g.zr, .380, .080, 52, 193, 'paint_primary', .074, taper=(.86, .84), n=58, k=23, pw=3.0, name='rear guard', bev=.0026)
    for s in (1, -1):
        for a in (168,): t = math.radians(a); q = V((s * .0815, g.yr + .312 * math.cos(t), g.zr + .312 * math.sin(t))); tube([q, (s * .0905, -.968, .465), (s * .0900, -.915, .562)], .0048, 'chrome', 'Body', 1, n=4, seg=8, name='stay'); bolt(q, (s, 0, 0), .006, 'Body', 'chrome')
        plate(fillet([(-.700, .735), (-.780, .735), (-.900, .600), (-.930, .545), (-.905, .535), (-.720, .650)], .014), .005, YZ(s * .0855), [], .0015, 1, 'metal_dark', 'Body', 1, 'guard strut')
    # six-sided tool boxes
    hx = [(-.158, .580), (-.196, .682), (-.326, .682), (-.384, .580), (-.336, .478), (-.204, .478)]; hc = V((-.268, .580)); sc = lambda k, r: fillet([hc + (V(p) - hc) * k for p in hx], r, 5)
    for s in (1, -1):
        rows = [(.070, 1.0), (.137, 1.0), (.1415, .990), (.1440, .965), (.1452, .925), (.1452, .860), (.1428, .846), (.1428, .10)]
        loft([[V((s * x, p.x, p.y)) for p in sc(k, .022 * max(k, .3))] for x, k in rows], 'paint_primary', 'Body', 2, True, 34, 'side box'); loft([[V((s * x, p.x, p.y)) for p in sc(k, .018)] for x, k in ((.1428, .800), (.1440, .795), (.1444, .780), (.1444, .10))], 'paint_secondary', 'Body', 2, True, 34, 'box inset')
        k0 = V((s * .1440, -.268, .580)); lathe([(0, .013), (.010, .013), (.013, .011), (.0155, .010), (.0165, .006), (.019, .004), (.019, 0)], (s, 0, 0), k0, 26, 'chrome', 'Body', 1, name='box knob'); box((.003, .003, .015), k0 + V((s * .013, 0, 0)), None, 'metal_dark', 'Body', 0, .0005, 1)
        for p in (hx[1], hx[4]): q = hc + (V(p) - hc) * .87; bolt((s * .1450, *q), (s, 0, 0), .0062, 'Body', 'chrome')
    # grab rail round the pillion pad
    tube([(s_ * x, y, z) for s_, x, y, z in ((1, .128, -.535, .716), (1, .146, -.600, .778), (1, .148, -.700, .815), (1, .146, -.800, .822), (1, .112, -.872, .826), (1, .040, -.893, .828), (-1, .040, -.893, .828), (-1, .112, -.872, .826), (-1, .146, -.800, .822), (-1, .148, -.700, .815), (-1, .146, -.600, .778), (-1, .128, -.535, .716))], .0100, 'chrome', 'Body', 2, n=6, seg=12, name='grab rail')
    for s in (1, -1): tube([(s * .118, -.785, .732), (s * .140, -.795, .775), (s * .146, -.800, .816)], .0075, 'chrome', 'Body', 1, seg=10)
    # saree guard on the left: hoop with slanted bars, bolted at spring top, pillion plate and swing-arm end
    X = -.187; hoop = [(X, -.500, .640), (X, -.560, .690), (X, -.700, .688), (X, -.830, .610), (X, -.872, .490), (X, -.820, .402), (X, -.700, .372), (X, -.560, .378), (X, -.500, .440), (X, -.488, .540)]
    tube(hoop, .0062, 'chrome', 'Body', 1, closed=True, seg=10, name='saree guard'); Hp = np.array([(p.y, p.z) for p in catmull(hoop, 10, True)])
    for y in np.linspace(-.812, -.545, 8):
        k = .16; line = Hp[:, 0] - k * (Hp[:, 1] - .53) - y; sg = np.where(np.diff(np.sign(np.r_[line, line[:1]])) != 0)[0]; e = sorted([tuple(Hp[i]) for i in sg], key=lambda q: q[1])
        if len(e) >= 2: tube([(X, *e[0]), (X, *e[-1])], .0030, 'chrome', 'Body', 1, smooth_path=False, seg=6, name='saree bar')
    for a, b in (((X, -.560, .690), (-.120, -.560, .706)), ((X, -.500, .440), (-.133, -.470, .395)), ((X, -.830, .610), (-.088, -.850, .570))): tube([a, b], .0055, 'metal_dark', 'Body', 1, smooth_path=False)

def tail(g):
    ang = math.radians(146); n = V((0, math.cos(ang), math.sin(ang))); c = V((0, g.yr, g.zr)) + n * .372
    # one cast bracket carries lamp, blinkers and plate
    back = V((0, -1, .05)).normalized(); lc = V((0, -1.052, .600)); u = V((0, .05, 1)).normalized()
    onto = lambda a, y, z, b: V((a, y if y < -.95 else g.yr + .004 - math.sqrt((.380 - .074 * abs(a / .080) ** 3) ** 2 - (z + b - g.zr) ** 2), z + b))       # its foot follows the mudguard
    loft([[onto(a, y, z, b) for a, b in rrect(w, h, r, 4)] for y, z, w, h, r in ((-.945, .575, .094, .054, .018), (-.985, .588, .084, .064, .022), (-1.018, .598, .080, .076, .030))], 'metal_dark', 'Body', 2, True, 40, 'tail bracket')
    lathe([(0, -.040), (.036, -.036), (.043, -.020), (.045, .000), (.0475, .002), (.0475, .010), (.044, .013)], back, lc, 36, 'chrome', 'Body', 1, name='tail lamp rim'); lathe([(.0445, .010), (.0435, .018), (.036, .026), (.022, .0305), (0, .032)], back, lc, 32, 'light_brake', 'LightBrake', 2, name='tail lamp')
    for r in (.014, .026, .037): lathe([(r - .0012, .024 + .0), (r, .0345 - (r / .0445) ** 2 * .011), (r + .0012, .024)], back, lc, 28, 'light_brake', 'LightBrake', 0)
    for s in (1, -1): indicator((s * .036, -.990, .588), (s, 0, 0), 'Body', .052, style='round', fwd=-1)
    pc = V((0, -1.078, .468)); pn = V((0, -.965, .262)).normalized(); r = V((1, 0, 0)); r = V((0, 0, 1)).cross(pn).normalized(); pu = pn.cross(r)
    plate(fillet([(-.026, -.096), (.026, -.096), (.040, -.04), (.034, .110), (-.034, .110)], .010), .005, (pc - pn * .010, r, pu), [], .0015, 1, 'metal_dark', 'Body', 1, 'plate hanger')
    w, h = .200, .108; ol = fillet([(-w / 2, -h / 2), (w / 2, -h / 2), (w / 2, h / 2), (-w / 2, h / 2)], .008); plate([p * 1.035 for p in ol], .006, (pc - pn * .0035, r, pu), [], .002, 2, 'plastic', 'Body', 1, 'plate frame'); plate(ol, .0022, (pc + pn * .0002, r, pu), [], .0006, 1, 'plate', 'Body', 2, 'plate')
    text('KM 07 K', .042, (pc + pn * .0016 + pu * .026, r, pu), 'plastic', 'Body'); text('3508', .054, (pc + pn * .0016 - pu * .024, r, pu), 'plastic', 'Body'); [bolt(pc + r * s * .088 + pu * .042, pn, .0042) for s in (1, -1)]
    lathe([(0, .008), (.016, .006), (.019, 0)], pn, pc - pu * .076 - pn * .008, 20, 'light_brake', 'Body', 0)
    return lc

def build(sprung=True):
    global SL, SW, SH
    SL, SW, SH = ('Slider', 'Swing', 'Shock') if sprung else ('Fork', 'Body', 'Body')
    g = Geo(.700, .325, -.690, .318, 25.5, .042); wheels(g); fork(g); hc = cockpit(g); frame(g); engine(g); bodywork(g); lc = tail(g)
    I = Matrix.Identity(4); F_ = g.pivot(.60); Tr = Matrix.Translation; q = RIDE; m = lambda t: Tr((-t[0], t[1], t[2])); T = TAIL
    extra = {'Slider': (F_, 'Fork'), 'Swing': (Tr((0, *PIVOT)), None), 'Shock': (Tr((0, *TOP)) @ Matrix.Rotation(-math.atan2(TOP[0] - FOOT[0], TOP[1] - FOOT[1]), 4, 'X'), None)} if sprung else {}
    return {'Body': (I, None), 'Fork': (F_, None), 'WheelF': (Tr((0, g.yf, g.zf)), 'Fork'), 'WheelR': (Tr((0, g.yr, g.zr)), None), 'LightHead': (Tr(hc), 'Fork'), 'LightBrake': (Tr(lc), None), 'GripR': (Tr(q['grip']), 'Fork'), 'GripL': (m(q['grip']), 'Fork'), 'PegR': (Tr(q['peg']), None), 'PegL': (m(q['peg']), None), 'Seat': (Tr(q['seat']), None),
            'SeatTop': (Tr(SEATTOP), None), 'TailRail': (Tr((0, T[1], T[2])), None), 'TailRailR': (Tr(T), None), 'TailRailL': (m(T), None), **extra}
