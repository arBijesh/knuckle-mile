"""Original cafe racer: finned parallel twin leaning forward, long low tank with knee dents and a centre stripe, humped single seat,
clip-on bars with bar-end mirrors, round lamp, wire wheels, two upswept megaphone silencers. Blender +Y = forward, +X = rider's right."""
from kmparts import *
from kmlib import _interp as kmlib_interp
from bike_naked import shock, CAST
from bike_classic import lug, nut, far, seat_shell
NAME = 'km_cafe'; TREAD = 'road'; CENTRE = (0, 0, .52)
COL = {'paint_primary': (.069, .023, .010), 'paint_secondary': (.82, .74, .58), 'seat': (.18, .066, .024)}
RIDE = dict(seat=(0, -.335, .800), grip=(.305, .335, .888), gax=(.122, -.045, -.016), peg=(.203, -.243, .375))
SEATTOP = (0, -.335, .799); TAIL = (.108, -.700, .765)
ALLOY = (1, 1, .99); SATIN = (.80, .80, .79); BLACK = (.075, .075, .078); FRAME = (.050, .047, .045)

PIVOT = (-.165, .375); TOP, FOOT = (-.548, .6890), (-.632, .3937)      # swing arm bolt; rear spring mounts, 0.307 m apart as BikeVisual.SHOCK_LONG expects
SL, SW, SH = 'Slider', 'Swing', 'Shock'       # move with the wheels: Slider under Fork, Swing about the bolt, Shock between its mounts
BOTH = (1, -1); XL = .098; Y1, Y2 = .492, .700
def move(n0, group):
    for o in parts[n0:]: o['group'] = group
def named(n0, name):
    for o in parts[n0:]: o.name = name

def rotor(G, y, z, x, R, r_in, r_hub, nh):
    """drilled disc on a turned alloy bell with six bolts"""
    s = 1 if x > 0 else -1; n0 = len(parts); disc(G, y, z, x, R, r_in, nh=nh, car=False, n=72)
    for o in parts[n0:]: o['lod'] = 0
    o = lathe([(R, .0022), (R, -.0022), (r_in, -.0022), (r_in, .0022), (R, .0022)], (1, 0, 0), (x, y, z), 40, 'metal', G, 1, smooth=30, name='ring'); o['lodmin'] = 1        # further out the holes are gone
    tint(ALLOY); lathe([(r_hub - .004, -.010), (r_hub - .004, .008), (r_hub + .006, .009), (r_hub + .012, .004), (r_in + .003, .0035), (r_in + .003, -.0035), (r_hub + .010, -.006)], (s, 0, 0), (x, y, z), 48, 'metal', G, 1, smooth=30, name='bell'); tint()
    for k in range(6): a = 2 * PI * k / 6 + .3; bolt((x + s * .0035, y + (r_in - .008) * math.cos(a), z + (r_in - .008) * math.sin(a)), (s, 0, 0), .0066, G)

def wheels(g):
    G, y, z = 'WheelF', g.yf, g.zf; tyre(G, y, z, .318, .0510, .2286, .036, rep=9); tint(ALLOY); rim(G, y, z, .2286, .036, 'chrome'); tint(); wire_spokes(G, y, z, .047, .209, .031, 40, 'chrome')
    tint(ALLOY); hub(G, y, z, [(.012, -.050), (.040, -.050), (.054, -.045), (.054, -.030), (.049, -.027), (.034, -.018), (.031, 0), (.034, .018), (.049, .027), (.054, .030), (.054, .045), (.040, .050), (.012, .050)], 'metal'); tint()
    for s in BOTH: rotor(G, y, z, s * .058, .150, .096, .054, 6)
    far(lathe([(0, .100), (.013, .100), (.013, .052), (.052, .048), (.052, -.048), (.013, -.052), (.013, -.100), (0, -.100)], (1, 0, 0), (0, y, z), 12, 'metal', G, 2))
    for s in BOTH: far(lathe([(.150, .002), (.150, -.002), (.086, -.002), (.086, .002), (.150, .002)], (1, 0, 0), (s * .058, y, z), 16, 'metal', G, 2))
    tube([(0, y - .010, z + .214), (0, y - .008, z + .188)], .0035, 'metal', G, 0, smooth_path=False)
    G, y, z = 'WheelR', g.yr, g.zr; tyre(G, y, z, .320, .0650, .2286, .042, rep=9); tint(ALLOY); rim(G, y, z, .2286, .046, 'chrome'); tint(); wire_spokes(G, y, z, .062, .209, .040, 40, 'chrome')
    tint(ALLOY); hub(G, y, z, [(.013, -.076), (.046, -.076), (.062, -.066), (.068, -.052), (.068, -.036), (.060, -.032), (.046, -.022), (.042, 0), (.046, .022), (.060, .032), (.068, .036), (.068, .052), (.050, .060), (.040, .070), (.013, .070)], 'metal'); tint()
    rotor(G, y, z, .076, .118, .074, .050, 5); sprocket(G, y, z, -.092, .096, 40, .046, m='metal'); lathe([(.030, 0), (.050, 0), (.050, .014), (.030, .014)], (1, 0, 0), (-.090, y, z), 28, 'metal_dark', G, 1)
    far(lathe([(0, .110), (.013, .110), (.013, .064), (.066, .056), (.066, -.056), (.013, -.064), (.013, -.110), (0, -.110)], (1, 0, 0), (0, y, z), 14, 'metal', G, 2))
    tube([(0, y - .010, z + .213), (0, y - .008, z + .188)], .0035, 'metal', G, 0, smooth_path=False)
    for G, y, z, w, r in (('WheelF', g.yf, g.zf, .0495, .268), ('WheelR', g.yr, g.zr, .0634, .268)):
        for s in BOTH: ring_text('OTTAM ROADHOLDER', r, .013, s * w, y, z, 2.2, G)

def fork(g):
    F = 'Fork'
    for s in BOTH:
        p = g.fk(s * XL, 0, 0)
        tint(ALLOY); lathe([(0, -.040), (.017, -.040), (.024, -.031), (.0265, -.010), (.0265, .120), (.0275, .124), (.0275, .134), (.0265, .138), (.0265, .292), (.0290, .297), (.0300, .303), (.0300, .324), (.0285, .329)], g.a, p, 32, 'metal', SL, 2, name='lower leg'); tint()
        lathe([(.0288, .327), (.0288, .336), (.0262, .342), (.0208, .344)], g.a, p, 28, 'rubber', SL, 1, name='dust seal')
        lathe([(.0205, .20), (.0205, .726)], g.a, p, 28, 'chrome', F, 2, name='stanchion')
        lathe([(.0205, .724), (.0225, .727), (.0225, .733), (.0190, .737), (.0135, .7375), (.0125, .742), (0, .742)], g.a, p, 28, 'metal', F, 1, name='fork cap'); nut(g.fk(s * XL, 0, .741), g.a, .0085, .006, F, 'metal')
        # axle clamp with a split and two pinch bolts
        tint(ALLOY); plate(fillet([(-.026, -.022), (.026, -.022), (.030, .008), (.022, .042), (-.022, .042), (-.030, .008)], .012), .038, (p, g.f, g.a), [], .005, 3, 'metal', SL, 1, 'axle lug'); tint(); nut(g.fk(s * (XL + .019), 0, 0), (s, 0, 0), .0145, .012, SL, 'chrome', 1)
        for q in (-.009, .009): bolt(g.fk(s * XL + q, -.029, .004), -g.f, .0046, SL, 'metal')
        n0 = len(parts); caliper(F, g.yf, g.zf, s * .058, .150, 158, 46, 'metal', .025, .056); plate(fillet([(-.018, .056), (-.064, .070), (-.072, .122), (-.052, .134), (-.018, .112)], .010), .010, (g.fk(s * .096, 0, 0), g.f, g.a), [], .002, 1, 'metal', F, 1, 'caliper lug'); move(n0, SL)
    tube([g.fk(-XL - .012, 0, 0), g.fk(XL + .012, 0, 0)], .010, 'metal', SL, 1, smooth_path=False)
    for al, th in ((Y1, .036), (Y2, .024)):
        hole = [] if al == Y1 else [fillet([(s * .032, -.030), (s * .068, -.022), (s * .066, .008), (s * .036, .004)], .008, 4) for s in BOTH]
        tint(SATIN if al == Y1 else ALLOY); plate(fillet([(-XL - .034, 0), (-XL - .022, .032), (-.055, .026), (.055, .026), (XL + .022, .032), (XL + .034, 0), (XL + .022, -.032), (.036, -g.off - .032), (-.036, -g.off - .032), (-XL - .022, -.032)], .018), th, (g.fk(0, 0, al), (1, 0, 0), g.f), hole, .004, 2, 'metal', F, 2, 'yoke'); tint()
        for s in BOTH: bolt(g.fk(s * (XL + .010), -.031, al), -g.f, .0055, F)
    lathe([(.026, .010), (.026, .016), (.022, .019), (.012, .020), (.010, .016), (0, .016)], g.a, g.fk(0, -g.off, Y2), 28, 'metal', F, 1, name='stem nut'); nut(g.fk(0, -g.off, Y2 + .015), g.a, .0098, .009, F, 'chrome', 1)
    lathe([(.029, Y1 + .018), (.034, Y1 + .021), (.034, Y1 + .036), (.029, Y1 + .040), (.029, Y2 - .038), (.034, Y2 - .034), (.034, Y2 - .017), (.029, Y2 - .013)], g.a, g.fk(0, -g.off, 0), 30, 'metal_dark', 'Body', 2, name='headstock')
    # short polished guard on a brace between the legs, one pair of stays
    n0 = len(parts); tint(ALLOY); arch(F, g.yf, g.zf, .338, .060, 60, 168, 'chrome', .038, taper=(.50, .58), pw=2.4, n=40, k=17, bev=.0022); tint()
    for s in BOTH:
        for a in (84, 150):
            t = math.radians(a); q = V((s * .0585, g.yf + .311 * math.cos(t), g.zf + .311 * math.sin(t))); e = g.fk(s * .074, -.004, .305) if a == 84 else g.fk(s * .074, -.024, .050)
            tube([q, q.lerp(e, .5) + V((s * .006, 0, 0)), e], .0040, 'chrome', F, 1, n=4, seg=8, name='stay'); bolt(q + V((s * .001, 0, 0)), (s, 0, 0), .0055, F, 'chrome')
    move(n0, SL)

def clip_ons(g):
    """returns per side where the lever pivot, the switch box and the brake reservoir are"""
    F = 'Fork'; ends = {}
    for s in BOTH:
        d = V((s * RIDE['gax'][0], RIDE['gax'][1], RIDE['gax'][2])).normalized(); c = V((s * RIDE['grip'][0], RIDE['grip'][1], RIDE['grip'][2])); p = c - d * .059; k = (p.x - s * XL) / d.x; e = p - d * (k - .020); al = (e - g.ax).dot(g.a)
        tint(SATIN); lathe([(.0212, -.017), (.0305, -.017), (.0320, -.015), (.0320, .015), (.0305, .017), (.0212, .017)], g.a, g.fk(s * XL, 0, al), 32, 'metal', F, 1, name='clip clamp'); box((.022, .020, .028), g.fk(s * (XL - .012), -.034, al), Matrix((V((1, 0, 0)), g.f, g.a)).transposed(), 'metal', F, 1, .004, 2, 'clip clamp')
        [bolt(g.fk(s * (XL - .012), -.044, al + q), -g.f, .0046, F) for q in (-.007, .007)]; loft([[e + d * t + (d.cross(g.a)).normalized() * a + g.a * b for a, b in rrect(w, h, .010, 4)] for t, w, h in ((0, .034, .032), (.018, .030, .029), (.034, .0245, .0245))], 'metal', F, 1, True, 40, 'clip boss'); tint()
        tube([e, p + d * .02], .0112, 'chrome', F, 2, smooth_path=False, seg=16, name='bar'); grip_set(p, d, s, F, m_lever='metal', master=s > 0)
        ff = V((0, 1, 0)); ff = (ff - d * ff.dot(d)).normalized(); uu = ff.cross(d); uu = uu if uu.z > 0 else -uu; b = p - d * .054; ends[s] = (b + ff * .036 - d * .004, p - d * .030 + ff * .020 + uu * .006, b + ff * .012 + uu * .040 - d * .024, d, ff)
        # bar-end mirror
        q = p + d * .142; mc = V((s * .418, .352, .952)); mirror_glass(mc, (-s * .06, -1, .05), (s, 0, 0), .092, .092, F, [q, q + V((s * .022, .008, .008)), q + V((s * .040, .024, .034))], shape='round', chrome=True)
    return ends

def cockpit(g):
    F = 'Fork'; ends = clip_ons(g)
    n = V((0, -.56, .828)).normalized(); u = V((0, .828, .56)).normalized()
    plate(fillet([(-.098, -.020), (-.090, .022), (-.030, .030), (.030, .030), (.090, .022), (.098, -.020), (.030, -.030), (-.030, -.030)], .014), .006, (V((0, .472, .966)), (1, 0, 0), u), [], .002, 2, 'metal_dark', F, 1, 'clock plate')
    for sx, hi, vals, a1 in ((-1, 220, (0, 40, 80, 120, 160, 200), 0), (1, 9, (0, 2, 4, 6, 8), 0)):       # speed on the left, revs on the right
        q = V((sx * .0505, .474, 1.004)); r = .0410; tint(ALLOY)
        lathe([(0, -.040), (.024, -.039), (.034, -.032), (.0405, -.014), (.0420, .004), (.0438, .005), (.0438, .010), (.0420, .0125), (.0385, .0125), (.0370, .006)], n, q, 40, 'chrome', F, 2, name='bezel'); tint()
        lathe([(0, .0050), (.0375, .0050)], n, q, 36, 'plastic', F, 1); lathe([(0, .0100), (.0380, .0098)], n, q, 32, 'glass', F, 0); K = 21 if sx < 0 else 19
        for i in range(K):
            a = math.radians(225 - 270 * i / (K - 1)); e = V((math.cos(a), 0, 0)) + u * math.sin(a); L = .0085 if i % 2 == 0 else .0050; tube([q + n * .0055 + e * (.0355 - L), q + n * .0055 + e * .0355], .0006, 'light_brake' if sx > 0 and i > 15 else 'plate', F, 0, smooth_path=False, seg=4)
        for i, v in enumerate(vals): a = math.radians(225 - 270 * v / (220 if sx < 0 else 9)); text(str(v), .0068, (q + n * .0054 + (V((math.cos(a), 0, 0)) + u * math.sin(a)) * .0225, (1, 0, 0), u), 'plate', F, 0, .0001)
        a = math.radians(222); e = V((math.cos(a), 0, 0)) + u * math.sin(a); tube([q + n * .0066 - e * .006, q + n * .0066 + e * .030], .0009, 'light_brake', F, 0, smooth_path=False, seg=5); lathe([(0, .0085), (.0040, .0080), (.0045, .005)], n, q, 14, 'metal_dark', F, 0)
    for i, m in enumerate(('light_signal', 'paint_primary', 'light_brake')): lathe([(0, .0060), (.0028, .0055), (.0036, .003), (.0036, 0)], n, V((0, .474, .996)) + u * (.014 - i * .014), 10, m, F, 0)
    lathe([(0, .010), (.0075, .010), (.0085, .008), (.0085, .003), (.012, .002), (.012, 0)], g.a, g.fk(0, .010, Y2 + .012), 18, 'metal', F, 0, name='key switch')
    # round lamp in two alloy ears
    hc = g.fk(0, .130, .545); f = V((0, 1, -.035)).normalized()
    lathe([(0, -.106), (.022, -.104), (.046, -.093), (.068, -.071), (.082, -.040), (.0885, -.004), (.0895, .012)], f, hc, 48, 'paint_primary', F, 2, name='lamp shell'); lathe([(.0890, .008), (.0935, .010), (.0960, .015), (.0960, .026), (.0930, .033), (.0880, .036), (.0845, .032)], f, hc, 52, 'chrome', F, 2, name='lamp rim')
    lathe([(.0855, .031), (.078, .010), (.062, -.014), (.040, -.030), (.024, -.036), (0, -.037)], f, hc, 44, 'chrome', F, 1, name='reflector'); lathe([(0, .0500), (.025, .0490), (.050, .0445), (.072, .0375), (.0860, .0310)], f, hc, 44, 'glass', F, 1, name='lens')
    lathe([(0, .004), (.014, .002), (.026, -.006), (.033, -.018), (.034, -.030)], f, hc, 28, 'light_head', 'LightHead', 2, name='lamp'); lathe([(.0700, .016), (.0735, .0195), (.0775, .018), (.0790, .012), (.0700, .012)], f, hc, 44, 'light_head', 'LightHead', 1, name='halo')
    u2 = V((0, .035, 1)).normalized()
    for x in np.linspace(-.066, .066, 11): h = math.sqrt(.080 ** 2 - x * x); tube([hc + V((x, 0, 0)) + u2 * h * t + f * (.0500 - .0185 * ((x * x + (h * t) ** 2) / .0065)) for t in np.linspace(-1, 1, 7)], .0011, 'glass', F, 0, smooth_path=False, seg=5, caps=False, name='flute')
    for s in BOTH:
        for al in (.522, .572): lathe([(.0208, -.007), (.0262, -.007), (.0270, -.005), (.0270, .005), (.0262, .007), (.0208, .007)], g.a, g.fk(s * XL, 0, al), 24, 'metal', F, 1, name='ear clamp')
        plate(fillet([(.016, -.034), (.060, -.020), (.128, -.014), (.146, 0), (.128, .014), (.060, .022), (.016, .036)], .010, 4), .005, (g.fk(s * (XL + .003), 0, .547), g.f, g.a), [fillet([(.034, -.012), (.066, -.008), (.066, .010), (.034, .014)], .005, 3), circle2(.090, 0, .005, 10)], .0014, 2, 'metal', F, 1, 'lamp ear')
        nut(hc + V((s * (XL + .005), 0, 0)), (s, 0, 0), .011, .008, F, 'chrome', 1); indicator(g.fk(s * (XL + .006), .034, .500), V((s, 0, 0)), F, .034, style='round')
    # cables and brake hoses, the clutch cable on the left, throttle on the right
    pl, ps, pr = ends[-1][0], ends[1][1], ends[1][2]
    tube([pl, pl + ends[-1][4] * .022 - ends[-1][3] * .012, (-.150, .482, .900), (-.108, .512, .840), (-.066, .478, .790), (-.030, .430, .745)], .0038, 'rubber', F, 1, n=8, seg=8, name='cable'); tube([ps, ps + ends[1][4] * .030 - ends[1][3] * .025, (.150, .488, .895), (.112, .512, .835), (.068, .478, .790), (.034, .430, .752)], .0038, 'rubber', F, 1, n=8, seg=8, name='cable')
    tube([pr, pr - ends[1][3] * .020 + ends[1][4] * .012, (.158, .458, .930), (.140, .474, .870), g.fk(.140, -.012, .56), g.fk(.140, -.012, .42)], .0042, 'rubber', F, 1, n=8, seg=8, name='hose'); tube([g.fk(.140, -.012, .505), g.fk(.10, -.050, .455), g.fk(-.10, -.050, .455), g.fk(-.140, -.012, .42)], .0042, 'rubber', F, 1, n=8, seg=8, name='hose')
    for s in BOTH: box((.022, .020, .020), g.fk(s * .137, -.012, .420), (g.r, 0, 0), 'metal_dark', F, 1, .003, name='hose clip')
    for s in BOTH: q = g.fk(s * .140, -.012, .42); tube([q + g.a * .060, q, q - g.a * .120, g.fk(s * .134, -.026, .230), g.fk(s * .096, -.070, .168)], .0042, 'rubber', SL, 1, n=6, seg=8, name='hose')        # the lower half slides in the clip
    return hc

def frame(g):
    tint(FRAME); T = lambda pts, r=.0145, l=2, m='metal_dark', n=4: [tube([(s * x, y, z) for x, y, z in pts], r, m, 'Body', l, n=n, seg=14, name='frame') for s in BOTH]
    tube([(0, .418, .858), (0, .300, .815), (0, .10, .782), (0, -.10, .752)], .0205, 'metal_dark', 'Body', 2, seg=14, name='frame')
    T([(.016, .428, .775), (.046, .372, .665), (.064, .322, .520), (.072, .292, .385), (.074, .262, .262), (.078, .205, .214), (.084, .080, .203), (.090, -.080, .212), (.098, -.158, .262), (.104, -.170, .360), (.106, -.166, .470), (.096, -.138, .640), (.052, -.094, .748)], .0140, n=5)
    T([(.020, .405, .742), (.036, .300, .752), (.040, .120, .748), (.030, .020, .764)], .0095, 1)
    T([(.045, -.085, .748), (.104, -.190, .728), (.114, -.330, .724), (.114, -.560, .730), (.106, -.700, .752), (.074, -.790, .768), (0, -.812, .772)], .0120); T([(.106, -.180, .440), (.111, -.330, .570), (.114, -.505, .722)], .0110)
    tube([(-.122, -.165, .375), (.122, -.165, .375)], .017, 'metal_dark', 'Body', 1, smooth_path=False); tube([(-.112, -.548, .722), (.112, -.548, .722)], .012, 'metal_dark', 'Body', 1, smooth_path=False)
    for s in BOTH:
        plate(fillet([(-.120, .420), (-.150, .330), (-.196, .322), (-.212, .372), (-.196, .440), (-.150, .470)], .018), .008, YZ(s * .1165), [], .002, 2, 'metal_dark', 'Body', 1, 'pivot plate')
        plate(fillet([(.310, .478), (.306, .390), (.236, .352), (.200, .380), (.232, .440)], .014), .007, YZ(s * .058), [circle2(.270, .412, .011, 12)], .0015, 1, 'metal_dark', 'Body', 1, 'engine plate'); [bolt((s * .062, a, b), (s, 0, 0), .0072, 'Body', 'chrome', 0, .006) for a, b in ((.296, .460), (.292, .402), (.240, .372))]
        plate(fillet([(.010, .772), (.110, .772), (.100, .700), (.030, .695)], .012), .006, YZ(s * .030), [circle2(.062, .735, .010, 10)], .0015, 1, 'metal_dark', 'Body', 1, 'head stay')
    tint()
    for s in BOTH: nut((s * .121, -.165, .375), (s, 0, 0), .015, .010, lod=1); lathe([(0, .012), (.017, .012), (.017, -.024), (0, -.024)], (s, 0, 0), (s * .120, *TOP), 18, 'metal_dark', 'Body', 1, name='spring mount')
    n0 = len(parts)
    # polished swing arm, open axle slots, brake on the right
    for s in BOTH:
        tint(ALLOY); loft([[V((s * (.098 + .022 * min(1, t * 2.4)) + a, -.165 + (g.yr + .165 - .030) * t, .375 + (g.zr - .375) * t + .010 * math.sin(PI * t) + b)) for a, b in rrect(.024, .056 - .014 * t, .009, 4)] for t in np.linspace(0, 1, 12)], 'metal', 'Body', 2, True, 40, 'swingarm')
        plate(fillet([(g.yr - .052, g.zr - .022), (g.yr + .050, g.zr - .024), (g.yr + .050, g.zr + .026), (g.yr - .052, g.zr + .022)], .010), .014, YZ(s * .120), [fillet([(g.yr - .034, g.zr - .0095), (g.yr + .024, g.zr - .0095), (g.yr + .024, g.zr + .0095), (g.yr - .034, g.zr + .0095)], .009)], .002, 1, 'metal', 'Body', 1, 'axle plate')
        plate(fillet([(-.606, .330), (-.660, .322), (FOOT[0] - .017, FOOT[1] + .010), (FOOT[0], FOOT[1] + .017), (FOOT[0] + .017, FOOT[1] + .010)], .008), .008, YZ(s * .120), [], .002, 1, 'metal', 'Body', 1, 'spring foot'); tint()
        nut((s * .127, g.yr, g.zr), (s, 0, 0), .0165, .012, lod=1); tube([(s * .120, g.yr - .040, g.zr), (s * .120, g.yr - .064, g.zr)], .0045, 'metal', 'Body', 0, smooth_path=False)
    tube([(-.112, -.285, .368), (.112, -.285, .368)], .015, 'metal', 'Body', 1, smooth_path=False); tube([(-.128, g.yr, g.zr), (.128, g.yr, g.zr)], .0105, 'metal', 'Body', 1, smooth_path=False)
    caliper('Body', g.yr, g.zr, .076, .118, 52, 46, 'metal', .022, .050); plate(fillet([(-.600, .345), (-.562, .352), (-.590, .432), (-.628, .438)], .010), .008, YZ(.106), [], .002, 1, 'metal', 'Body', 1, 'caliper lug'); tube([(.100, -.600, .432), (.112, -.540, .420), (.126, -.440, .392), (.124, -.300, .398), (.126, -.215, .440)], .0040, 'rubber', 'Body', 1, n=6, seg=8, name='hose')
    chain(-.088, .372, .036, g.yr, g.zr, .096, -.092)
    plate(fillet([(-.792, .352), (-.752, .420), (-.690, .440), (-.600, .434), (-.220, .432), (-.205, .414), (-.560, .400), (-.690, .412), (-.738, .392), (-.768, .346)], .010), .020, YZ(-.092), [], .004, 2, 'metal_dark', 'Body', 1, 'chain cover')
    move(n0, SW); n0 = len(parts)
    for s in BOTH:
        a, b = V((s * .142, *TOP)), V((s * .142, *FOOT)); e = (b - a).normalized(); shock(a, b, .0275, 'chrome', 'Body', 9.5, r=.0044); tint(ALLOY); lathe([(.0300, .010), (.0315, .013), (.0315, .046), (.0300, .049), (.020, .049)], e, a, 28, 'metal', 'Body', 1, name='shock cap'); tint()
        for q in (a, b): nut(q + V((s * .014, 0, 0)), (s, 0, 0), .010, .007)
        far(lathe([(0, 0), (.028, 0), (.028, .300), (0, .300)], e, a, 6, 'metal_dark', 'Body', 2))
    move(n0, SH)
    # rear-set pegs on polished plates, gear rod on the left, side stand
    y, z = RIDE['peg'][1], RIDE['peg'][2]; tint(ALLOY)
    for s in BOTH: heel_hanger(y, z, s, .134, 'Body', s > 0, 'metal')
    tint()
    for s in BOTH: footpeg((s * .142, y, z), s, L=.092); tube([(s * .106, -.140, .488), (s * .130, -.128, .489)], .008, 'metal', 'Body', 0, smooth_path=False); tube([(s * .110, -.286, .498), (s * .130, -.281, .501)], .008, 'metal', 'Body', 0, smooth_path=False)
    tube([(-.150, -.158, .372), (-.147, -.112, .360)], .0045, 'metal', 'Body', 0, smooth_path=False, name='gear rod'); plate(fillet([(-.102, .368), (-.122, .368), (-.119, .318), (-.105, .318)], .006), .006, YZ(-.142), [], .001, 1, 'metal', 'Body', 0, 'gear arm'); lathe([(0, 0), (.008, 0), (.008, .024), (0, .024)], (1, 0, 0), (-.146, -.112, .326), 12, 'metal', 'Body', 0)
    tint(FRAME); tube([(-.092, -.020, .214), (-.140, -.110, .190), (-.160, -.205, .186)], .0090, 'metal_dark', 'Body', 1); box((.032, .044, .007), (-.162, -.222, .186), (.05, .1, 0), 'metal_dark', 'Body', 0, .002); tint()

def fin_ol(w, d, r, waist):
    """a fin round two bores: square corners, pinched between the cylinders"""
    return fillet([(-w / 2, -d / 2), (-.030, -d / 2), (0, -d / 2 + waist), (.030, -d / 2), (w / 2, -d / 2), (w / 2, d / 2), (.030, d / 2), (0, d / 2 - waist), (-.030, d / 2), (-w / 2, d / 2)], r, 4)

def engine(g):
    lean = math.radians(9); up = V((0, math.sin(lean), math.cos(lean))); fo = V((0, math.cos(lean), -math.sin(lean))); o = V((0, .108, .447)); at = lambda x, a, h: o + V((x, 0, 0)) + fo * a + up * h; R = Matrix(((1, 0, 0), tuple(fo), tuple(up))).transposed(); X = V((1, 0, 0))
    # cases split across the crank line, ribbed sump
    tint(CAST); case = [(.250, .365), (.238, .425), (.196, .452), (.020, .452), (-.060, .470), (-.142, .458), (-.180, .408), (-.178, .330), (-.140, .262), (-.040, .226), (.120, .220), (.206, .246), (.246, .305)]
    ol = fillet(case, .038, 6); plate(ol, .196, YZ(0), [], .010, 3, 'metal_dark', 'Body', 2, 'case'); C = V((.040, .345)); plate([C + (p - C) * 1.020 for p in ol], .008, YZ(0), [], .002, 1, 'metal_dark', 'Body', 1, 'case joint')
    for k in range(7): box((.150, .0045, .012), (0, -.020 + k * .034, .222 - .0015 * abs(k - 3)), None, 'metal_dark', 'Body', 0, .001, 1, 'sump rib')
    lathe([(0, .052), (.024, .052), (.032, .047), (.034, .040), (.034, 0)], (0, 1, -.12), (.020, .235, .300), 28, 'metal', 'Body', 1, name='oil filter'); [box((.0035, .034, .0035), V((.020, .262, .297)) + V((math.cos(a), 0, math.sin(a))) * .0345, None, 'metal', 'Body', 0, 0) for a in np.linspace(0, 2 * PI, 13)[:-1]]
    # two bores in one finned block, all bare alloy; the head a little brighter
    tint((.80, .795, .78)); box((.206, .150, .125), at(0, 0, .060), R, 'metal_dark', 'Body', 1, .014, 2, 'barrel')
    for i in range(9): plate(fin_ol(.248 + .0014 * i, .190 + .0012 * i, .022, .022), .0044, (at(0, 0, .013 + i * .0122), X, fo), [], .0012, 0, 'metal_dark', 'Body', 1, 'fin')
    tint(CAST); box((.216, .156, .078), at(0, 0, .160), R, 'metal_dark', 'Body', 1, .014, 2, 'head')
    for i, (w, d) in enumerate(((.268, .206), (.270, .208), (.268, .206), (.256, .192))): plate(fin_ol(w, d, .022, .024), .0052, (at(0, 0, .1295 + i * .0148), X, fo), [], .0014, 0, 'metal_dark', 'Body', 1, 'fin')
    box((.212, .158, .005), at(0, 0, .1215), R, 'metal', 'Body', 0, .001, 1); frus = lambda L: far(loft([[at(a * w / 2, b * d / 2, h) for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))] for h, w, d in L], 'metal_dark', 'Body', 2, True, 20)); frus(((-.010, .244, .182), (.118, .254, .190))); frus(((.118, .264, .202), (.180, .252, .188)))
    # polished cam cover: round-ended, ribbed along the top, six-sided caps on the ends of the shaft
    ro = lambda w, d: [(p.x, p.y) for p in fillet([(-w / 2, -d / 2), (w / 2, -d / 2), (w / 2, d / 2), (-w / 2, d / 2)], min(w, d) * .30, 6)]
    tint(ALLOY); loft([[at(a, b, h) for a, b in ro(.236 - q, .156 - q)] for q, h in ((0, .182), (0, .198), (.006, .201), (.008, .206), (.012, .222), (.024, .234), (.044, .240), (.090, .2425))], 'metal', 'Body', 2, True, 34, 'cam cover')
    for b in (-.027, -.009, .009, .027): box((.158, .0050, .0085), at(0, b, .243), R, 'metal', 'Body', 1, .002, 2, 'cam rib')
    for s in BOTH:
        lathe([(0, .012), (.017, .012), (.021, .010), (.0225, .006), (.0225, -.012)], (s, 0, 0), at(s * .110, 0, .213), 6, 'metal', 'Body', 1, smooth=24, name='cam cap'); lathe([(0, .0145), (.007, .0145), (.008, .013), (.008, .011)], (s, 0, 0), at(s * .110, 0, .213), 16, 'chrome', 'Body', 0)
        for b in (-.060, .060): nut(at(s * .088, b, .226), up, .0085, .010)
        for a_, b in ((.108, .073), (.108, -.073)): tube([at(s * a_, b, .004), at(s * a_, b, .124)], .0045, 'metal', 'Body', 0, smooth_path=False, seg=8)
    tint(CAST); loft([[at(a, .084 + b, h) for a, b in rrect(.028, .030, .009, 4)] for h in (-.012, .06, .120)], 'metal_dark', 'Body', 1, True, 40, 'cam tunnel'); tint()
    for s in BOTH:
        sp = at(s * .062, .074, .190); sd = (fo * .62 + up * .78).normalized(); lathe([(.008, 0), (.011, .001), (.011, .012), (.0065, .013), (.0065, .030)], sd, sp, 6, 'metal', 'Body', 0); tube([sp + sd * .024, sp + sd * .058, sp + sd * .076 + V((0, -.012, .020)), V((s * .050, .150, .735)), V((s * .044, .090, .745))], lambda t: .0092 if t < .36 else .0038, 'rubber', 'Body', 1, n=6, seg=10, name='plug lead')
    # right: clutch and crank covers in one polished casting. left: generator cover and sprocket cover
    L1 = [p.to_2d() for p in catmull([(.236, .345), (.206, .412), (.142, .434), (.050, .430), (-.050, .446), (-.124, .424), (-.156, .362), (-.128, .294), (-.050, .266), (.050, .252), (.142, .238), (.208, .272)], 5, True)]; tint()
    plate(L1, .010, YZ(.103), [], .002, 1, 'metal_dark', 'Body', 1, 'gasket'); tint(ALLOY); plate([C + (p - C) * .985 for p in L1], .034, YZ(.122), [], .010, 4, 'metal', 'Body', 2, 'right cover')
    for c, r, h in (((-.058, .356), .076, .016), ((.142, .336), .056, .011)): lathe([(0, h), (r * .52, h), (r * .56, h - .0025), (r * .78, h - .003), (r * .86, h + .0005), (r * .95, h - .001), (r, h - .006), (r, -.006)], (1, 0, 0), (.138, *c), 52, 'metal', 'Body', 1, smooth=32, name='cover boss')
    text('650', .024, ((.1542, -.058, .356), (0, 1, 0), (0, 0, 1)), 'metal_dark', depth=.0010); text('TWIN', .011, ((.1542, -.058, .336), (0, 1, 0), (0, 0, 1)), 'metal_dark', depth=.0008)
    for i in range(3, len(L1), 6): d = (V(L1[(i + 1) % len(L1)][:2]) - V(L1[i - 1][:2])).normalized(); q = V(L1[i][:2]) + V((-d.y, d.x)) * .0095; lathe([(0, .0205), (.0060, .0205), (.0072, .019), (.0072, 0)], (1, 0, 0), (.120, *q), 12, 'metal', 'Body', 0)
    lathe([(0, .006), (.010, .006), (.014, .007), (.014, 0)], (1, 0, 0), (.138, .046, .284), 20, 'chrome', 'Body', 0); lathe([(0, .0074), (.0100, .0066)], (1, 0, 0), (.138, .046, .284), 16, 'light_signal', 'Body', 0); lathe([(0, .012), (.012, .012), (.014, .010), (.014, 0)], (1, 0, 0), (.138, .040, .398), 6, 'metal', 'Body', 0)
    plate(circle2(.132, .340, .099, 48), .036, YZ(-.115), [], .009, 4, 'metal', 'Body', 2, 'left cover'); lathe([(0, .018), (.024, .018), (.028, .015), (.056, .012), (.062, .015), (.068, .014), (.073, .006), (.073, -.004)], (-1, 0, 0), (-.132, .132, .340), 52, 'metal', 'Body', 1, smooth=32, name='cover boss')
    for k in range(6): a = 2 * PI * k / 6; bolt((-.144, .132 + .042 * math.cos(a), .340 + .042 * math.sin(a)), (-1, 0, 0), .0050, 'Body', 'metal')
    plate(catmull([(.022, .418), (-.060, .442), (-.128, .428), (-.158, .368), (-.134, .304), (-.060, .280), (.016, .286), (.036, .350)], 5, True), .032, YZ(-.118), [fillet([(-.052 - k * .024, .404), (-.040 - k * .024, .404), (-.040 - k * .024, .338), (-.052 - k * .024, .338)], .005, 2) for k in range(3)], .007, 3, 'metal', 'Body', 1, 'sprocket cover')
    # starter behind the block, twin intakes, filter box
    tint(SATIN); lathe([(0, .070), (.024, .070), (.030, .064), (.030, -.060), (.024, -.066), (0, -.066)], (1, 0, 0), (0, -.040, .492), 28, 'metal', 'Body', 1, name='starter')
    for s in BOTH:
        tint(BLACK); tube([at(s * .060, -.076, .158), at(s * .060, -.100, .162), (s * .058, -.020, .618)], .0225, 'rubber', 'Body', 1, n=4, seg=18); tint(CAST); lathe([(0, -.036), (.026, -.036), (.029, -.032), (.029, .024), (.033, .026), (.033, .034), (.028, .036), (0, .036)], (0, 1, .1), (s * .058, -.052, .614), 28, 'metal', 'Body', 1, name='throttle body')
        lathe([(0, .026), (.020, .026), (.026, .022), (.028, .010), (.028, -.030), (.020, -.036), (0, -.036)], (0, 0, 1), (s * .058, -.052, .652), 24, 'metal', 'Body', 1, name='throttle top'); box((.044, .040, .034), (s * .058, -.052, .578), None, 'metal', 'Body', 1, .008, 2, 'float bowl'); tint(); tube([(s * .058, -.086, .611), (s * .056, -.150, .604)], .027, 'rubber', 'Body', 1, smooth_path=False, seg=18)
    tint(BLACK); box((.110, .040, .080), (0, -.112, .530), (.1, 0, 0), 'metal_dark', 'Body', 1, .004); [box((.0030, .012, .076), (-.046 + k * .0115, -.088, .530), (.1, 0, 0), 'metal_dark', 'Body', 0, 0) for k in range(9)]
    tint(); plate(fillet([(-.140, .490), (-.140, .712), (-.420, .716), (-.420, .650), (-.374, .585), (-.338, .520), (-.326, .480)], .014, 3), .196, YZ(0), [], .008, 3, 'plastic', 'Body', 2, 'air box')
    # exhausts: one header and one megaphone on each side
    for s in BOTH:
        a = at(s * .060, .086, .160); H = [a, a + V((s * .002, .034, -.004)), (s * .078, .286, .565), (s * .100, .318, .470), (s * .114, .306, .345), (s * .122, .262, .250), (s * .130, .185, .207), (s * .146, .040, .202), (s * .172, -.110, .215), (s * .194, -.215, .244)]
        tube(H, .0205, 'chrome', 'Body', 2, n=5, seg=18, name='header')['heat'] = 1; tint(ALLOY); lathe([(.0205, .004), (.034, .004), (.037, .008), (.037, .017), (.034, .021), (.0215, .025)], (0, 1, -.12), a, 28, 'metal', 'Body', 1, name='port ring'); tint()
        for k in (1, -1): nut(a + V((k * .029, .020, 0)), (0, 1, -.12), .0062, .009)
        p0, p1 = V((s * .1915, -.200, .240)), V((s * .206, -.850, .412)); ax = (p1 - p0).normalized(); L = (p1 - p0).length
        lathe([(.0205, -.014), (.0245, -.012), (.0260, -.006), (.0260, .018), (.0245, .024), (.0250, .034), (.0275, .080), (.0330, .200), (.0395, .340), (.0455, .470), (.0500, .560), (.0522, .590), (.0530, .600), (.0530, .610), (.0515, .615), (.0470, .640), (.0405, L), (.0385, L + .002), (.0365, L - .006), (.0362, L - .010)], ax, p0, 44, 'chrome', 'Body', 2, smooth=26, name='silencer'); tint((.030, .028, .026)); lathe([(.0364, L - .008), (.0350, L - .070), (0, L - .072)], ax, p0, 24, 'metal_dark', 'Body', 2, name='silencer bore'); tint()
        lathe([(.0262, -.004), (.0290, -.003), (.0290, .012), (.0262, .013)], ax, p0, 28, 'metal', 'Body', 1, name='pipe clamp'); q = p0 + ax * .300; lathe([(.0384, -.010), (.0400, -.009), (.0408, .009), (.0392, .010)], ax, q, 40, 'metal', 'Body', 1, name='silencer band')
        tint(FRAME); e1 = q + V((-s * .036, 0, .022)); [tube([e0, e0.lerp(e1, .5) + V((s * .012, 0, 0)), e1], .0072, 'metal_dark', 'Body', 1, n=4, seg=10, name='silencer hanger') for e0 in (V((s * .113, -.318, .562)), V((s * .114, -.452, .678)))]; tint()
        lathe([(0, .012), (.013, .012), (.015, .010), (.015, -.012), (0, -.012)], (s, 0, 0), e1, 18, 'metal_dark', 'Body', 1, name='hanger eye'); nut(e1 + V((s * .012, 0, 0)), (s, 0, 0), .009, .006)
    # oil cooler between the front tubes, horn, coils and loom
    n0 = len(parts); coolant_radiator((0, .350, .555), .118, .092, .022, (0, .97, .24), fins=16, rows=10); named(n0, 'cooler'); [tube([(s * .052, .350, .508), (s * .050, .345, .440), (s * .046, .262, .392)], .0060, 'rubber', 'Body', 1, seg=8, name='oil hose') for s in BOTH]
    hq = V((-.074, .405, .660)); hn = V((-.15, 1, .05)).normalized(); lathe([(0, -.030), (.014, -.030), (.016, -.012), (.034, -.010), (.0375, -.004), (.0375, .004), (.035, .007), (.028, .006), (.012, .009), (0, .009)], hn, hq, 32, 'chrome', 'Body', 1, name='horn')
    tube([(.030, .425, .738), (.050, .310, .752), (.060, .080, .728), (.078, -.030, .660)], .0038, 'rubber', 'Body', 0, name='cable'); tube([(-.030, .420, .735), (-.050, .300, .748), (-.064, .080, .722), (-.105, -.070, .600), (-.108, -.105, .470)], .0040, 'rubber', 'Body', 0, name='loom')

TY = [-.150, -.095, 0, .10, .20, .29, .362]          # tank lines seen from the side and from above
TZ = {'top': [.846, .856, .875, .892, .902, .903, .892], 'half': [.092, .106, .124, .137, .143, .140, .130], 'low': [.744, .741, .737, .735, .739, .750, .764]}
def tank_line(k, y): return kmlib_interp(TY, TZ[k], np.atleast_1d(y))
def dent_q(y, z):
    """1 on the edge of the knee dent, smaller inside"""
    b, t = tank_line('low', y), tank_line('top', y); return (np.maximum(0, np.asarray(y) + .175) / .315) ** 2.8 + (np.maximum(0, (np.asarray(z) - b) / (t - b)) / .66) ** 2.8
def dent(y, z): q = np.clip((1.02 - dent_q(y, z)) / .50, 0, 1); return .0225 * q * q * (3 - 2 * q)
def tank_hull():
    out = []
    for y in np.r_[np.linspace(-.150, -.122, 5)[:-1], np.linspace(-.122, .270, 14)[:-1], np.linspace(.270, .362, 10)]:
        k = 1.0
        if y > .270: k = math.sqrt(max(0, 1 - ((y - .270) / .0945) ** 2))
        if y < -.122: k = math.sqrt(max(0, 1 - ((-.122 - y) / .034) ** 2))
        zt, w, zb = (float(tank_line(q, y)[0]) for q in ('top', 'half', 'low')); zt -= .040 * (1 - k); zb += .034 * (1 - k) * (y > 0); w *= .52 + .48 * k; h = zt - zb
        out.append((y, [(0, zt), (min(.034, w * .34), zt - .0010), (w * .60, zt - .0075), (w * .83, zt - .0220), (w * .960, zt - .0480), (w, zt - h * .54), (w * .985, zt - h * .78), (w * .90, zb + .008), (w * .70, zb)]))
    return Hull(out)

def band(hull, y0, y1, ny, v1, nv, cols, name, th=.009, bev=.0014, ys=None):
    """painted shell with the stripe on the middle cols columns each side"""
    if th: o = strip(hull, y0, y1, 0, v1, ny, nv, th, 'paint_primary', name=name, bev=bev)
    else:       # no rolled edge: its rim lies on other parts
        S = hull.section(ys, np.linspace(0, v1, nv)); o = loft([[V((-q[0], y, q[1])) for q in a[:0:-1]] + [V((q[0], y, q[1])) for q in a] for a, y in zip(S, ys)], 'paint_primary', 'Body', 2, False, 0, name, False)
    me = o.data; me.materials.append(mat('paint_secondary')); K = 2 * nv - 2; n = (ny - 1) * K
    edge = {}
    for p in list(me.polygons)[:n]:
        if abs(p.index % K + .5 - K / 2) < cols: p.material_index = 1; [edge.setdefault(v, 1) for v in p.vertices]
    for p in list(me.polygons)[n:]: p.material_index = int(min(p.vertices) < ny * (K + 1) and all(v in edge for v in p.vertices if v < ny * (K + 1)))
    # the rolled rim behind the first ring follows its neighbour
    w = {round(q, 4): max(abs(me.vertices[v].co.x) for v in edge if abs(me.vertices[v].co.y - q) < .003) for q in (y0, y1) if any(abs(me.vertices[v].co.y - q) < .003 for v in edge)}
    for p in list(me.polygons)[n:]:
        for q, x in w.items():
            if abs(p.center.y - q) < .012 and abs(p.center.x) < x and p.normal.z > -.9: p.material_index = 1
    return o

def ribbon(P, N, w, m='paint_secondary', lod=1, off=.0005, name='pin', closed=False):
    """painted line lying on a surface: points and normals"""
    P = [V(p) for p in P]; rows = []
    for i, p in enumerate(P):
        t = (P[min(i + 1, len(P) - 1)] - P[max(i - 1, 0)]).normalized(); n = V(N[i]).normalized(); b = n.cross(t).normalized(); rows.append([p - n * off * .3 - b * w * .58, p + n * off - b * w * .42, p + n * off + b * w * .42, p - n * off * .3 + b * w * .58])
    o = loft(rows, m, 'Body', lod, False, 0, name, False, False); me = o.data
    if sum(p.normal.dot(V(N[0])) for p in list(me.polygons)[:4]) < 0: me.flip_normals()
    return o

def bodywork(g):
    T = tank_hull(); surf = lambda y, z: T.side(y, z, 3, 8) - dent(y, z)
    o = band(T, -.150, .362, 50, 8, 25, 3, 'tank')
    for v in o.data.vertices:
        if v.co.z < float(tank_line('top', v.co.y)[0]) - .012: d = float(dent(v.co.y, v.co.z)[0]); v.co.x -= math.copysign(min(d, abs(v.co.x)), v.co.x)
    def nrm(y, z): e = .003; dy = (surf(np.array([y + e]), np.array([z])) - surf(np.array([y - e]), np.array([z])))[0] / (2 * e); dz = (surf(np.array([y]), np.array([z + e])) - surf(np.array([y]), np.array([z - e])))[0] / (2 * e); return V((1, -dy, -dz)).normalized()
    # cream line round the knee dent and beside the stripe
    P = []
    for t in np.linspace(0, PI / 2, 40):
        r = 1.16 ** (1 / 2.8); y = -.175 + .315 * r * math.sin(t) ** (2 / 2.8); lo, hi = float(tank_line('low', y)[0]), float(tank_line('top', y)[0]); z = lo + (hi - lo) * .66 * r * max(0, math.cos(t)) ** (2 / 2.8)
        if y > -.146 and z > lo + .014: P.append((y, z))
    P = [V((*p, 0)) for p in P]; P = [p.to_2d() for p in catmull(P, 2)]; Q = [V((float(surf(np.array([p.x]), np.array([p.y]))[0]), p.x, p.y)) for p in P]; N = [nrm(p.x, p.y) for p in P]
    mirror(ribbon(Q, N, .0042))
    def line(H, y0, y1, v, w, n=40):
        S = H.section(np.linspace(y0, y1, n), np.array([v, v + .1])); Q = [V((a[0][0], y, a[0][1])) for a, y in zip(S, np.linspace(y0, y1, n))]; N = [V((-(a[1][1] - a[0][1]), 0, a[1][0] - a[0][0])) for a in S]; mirror(ribbon(Q, N, w))
    line(T, -.146, .356, 1.30, .0030)
    # quick-release filler with a lever, on the stripe
    cz = float(tank_line('top', .165)[0]); q = V((0, .165, cz - .001)); up = V((0, -.06, 1)).normalized(); tint(ALLOY)
    lathe([(.043, -.004), (.043, .003), (.040, .006), (.0355, .0065), (.0350, .011), (.0335, .016), (.027, .0195), (.012, .0215), (0, .022)], up, q, 48, 'chrome', 'Body', 1, name='cap'); lathe([(.0170, .0200), (.0185, .0225), (.0200, .0200)], up, q, 32, 'chrome', 'Body', 0)
    loft([[q + up * h + V((a, y, 0)) for a, h in [(p[0], z + p[1]) for p in rrect(w, .007, .0025, 3)]] for y, w, z in ((-.056, .010, .016), (-.048, .015, .017), (-.030, .017, .0215), (.010, .015, .0255), (.030, .018, .0215))], 'chrome', 'Body', 1, True, 40, 'cap lever'); tube([q + V((-.014, .037, .010)), q + V((.014, .037, .010))], .0050, 'chrome', 'Body', 1, smooth_path=False, seg=10); tint()
    # badge: a filter coffee tumbler standing in its saucer
    y, z = .232, .822; c = V((float(surf(np.array([y]), np.array([z]))[0]), y, z)); n = nrm(y, z); a = V((0, 1, 0)); a = (a - n * a.dot(n)).normalized(); b = n.cross(a) * -1; b = b if b.z > 0 else -b
    for s in BOTH:
        M = lambda p: V((s * p.x, p.y, p.z)); cc, nn, aa, bb = M(c), M(n), M(a) * s, M(b); lathe([(.0245, -.006), (.0245, .0022), (.0232, .0034), (.0218, .0034), (.0208, .0020)], nn, cc, 40, 'chrome', 'Body', 1, name='badge'); lathe([(0, .0020), (.0210, .0020)], nn, cc, 32, 'paint_primary', 'Body', 1, name='badge')
        for ol in ([(-.0072, .0125), (.0072, .0125), (.0050, -.0055), (-.0050, -.0055)], [(-.0090, .0122), (.0090, .0122), (.0090, .0142), (-.0090, .0142)], [(-.0125, -.0050), (.0125, -.0050), (.0098, -.0125), (-.0098, -.0125)]): plate(fillet(ol, .0010, 2), .0022, (cc + nn * .0030, aa, bb), [], .0005, 1, 'chrome', 'Body', 0, 'badge')
    lathe([(0, 0), (.009, 0), (.009, .022), (0, .022)], (0, 0, -1), (-.062, -.020, .742), 12, 'metal', 'Body', 0); tube([(-.062, -.020, .722), (-.076, -.030, .690), (-.062, -.052, .664)], .0045, 'rubber', 'Body', 0)
    # seat: thin ribbed pad that turns up against the hump
    st = [(-.590, [(0, .836), (.050, .832), (.078, .816), (.088, .784), (.086, .746)]), (-.548, [(0, .860), (.064, .855), (.094, .838), (.106, .796), (.098, .744)]), (-.528, [(0, .868), (.072, .863), (.106, .843), (.118, .796), (.108, .742)]), (-.500, [(0, .846), (.080, .842), (.114, .824), (.126, .784), (.112, .739)]), (-.450, [(0, .811), (.088, .811), (.126, .797), (.135, .765), (.118, .737)]), (-.350, [(0, .800), (.086, .801), (.126, .788), (.135, .758), (.118, .735)]),
          (-.250, [(0, .804), (.066, .804), (.102, .790), (.113, .759), (.102, .735)]), (-.175, [(0, .820), (.050, .818), (.080, .803), (.091, .769), (.086, .736)]), (-.140, [(0, .842), (.046, .838), (.074, .820), (.086, .778), (.083, .738)]), (-.130, [(0, .838), (.042, .834), (.068, .816), (.080, .776), (.078, .744)])]
    seat_shell(st, -.590, -.130, list(np.arange(-.488, -.17, .026)), ny=84); box((.200, .600, .020), (0, -.440, .742), (-.035, 0, 0), 'plastic', 'Body', 2, .006)
    # hump
    HY = [-.858, -.810, -.750, -.680, -.610, -.560, -.525]; top = [.800, .823, .850, .874, .884, .876, .858]; hw = [.078, .090, .104, .115, .120, .117, .110]; low = [.774, .768, .760, .752, .746, .743, .742]; out = []
    for y in np.r_[-.858 + .058 * np.linspace(0, 1, 13)[:-1] ** 2, np.linspace(-.800, -.525, 10)]:
        k = 1.0 if y > -.800 else math.sqrt(max(0, 1 - ((-.800 - y) / .0592) ** 2)); zt, w, zb = (float(kmlib_interp(HY, q, [y])[0]) for q in (top, hw, low)); zt -= .015 * (1 - k); zb += .001 * (1 - k); w *= .55 + .45 * k; h = zt - zb
        out.append((y, [(0, zt), (min(.034, w * .36), zt - .0012), (w * .62, zt - .0080), (w * .86, zt - .0260), (w * .975, zt - .0480 if h > .11 else zt - h * .44), (w, zt - h * .62), (w * .985, zt - h * .82), (w * .93, zb)]))
    H = Hull(out); ye = np.r_[-.858 + .058 * np.linspace(0, 1, 11)[:-1] ** 2, np.linspace(-.800, -.525, 24)]; band(H, -.858, -.525, 34, 7, 22, 3, 'hump', th=0, ys=ye); line(H, -.850, -.530, 1.30, .0030)
    for s in BOTH: P = [H.at(y, 6.35) for y in np.linspace(-.835, -.545, 30)]; ribbon([V((s * p.x, p.y, p.z)) for p in P], [V((s, 0, 0))] * 30, .0036)
    E = [(p[0], p[1]) for p in H.section(np.array([-.858]), np.linspace(0, 7, 22))[0]]; E = [(-a, b) for a, b in E[:0:-1]] + E; ez = sum(b for _, b in E) / len(E)        # closes the back
    loft([[V((a * k, y, ez + (b - ez) * k)) for a, b in E] for y, k in ((-.8580, 1.0), (-.8602, .985), (-.8622, .90), (-.8630, .40))], 'paint_primary', 'Body', 2, True, 50, 'hump cap')
    box((.150, .250, .010), (0, -.690, .764), (-.09, 0, 0), 'plastic', 'Body', 1, .003, 1, 'hump floor')
    # six-sided side panels with raised figures
    hx = [(-.142, .600), (-.180, .706), (-.392, .712), (-.436, .660), (-.316, .498), (-.190, .498)]; hc = V((-.270, .618)); sc = lambda k, r: fillet([hc + (V(p) - hc) * k for p in hx], r, 5)
    for s in BOTH:
        loft([[V((s * x, p.x, p.y)) for p in sc(k, .020 * max(k, .3))] for x, k in ((.104, 1.0), (.1285, 1.0), (.1330, .990), (.1355, .965), (.1365, .925), (.1365, .10))], 'paint_primary', 'Body', 2, True, 34, 'side box'); L = sc(.800, .016); L = L + L[:2]
        ribbon([V((s * .1365, p.x, p.y)) for p in L], [V((s, 0, 0))] * len(L), .0045, name='box line', lod=1)
        text('650', .066, ((s * .1366, -.276, .628), (0, s, 0), (0, 0, 1)), 'paint_secondary', 'Body', 1, .0009).name = 'figures'; box((.0016, .092, .0045), (s * .1368, -.276, .590), None, 'paint_secondary', 'Body', 1, 0)
        for p in (hx[1], hx[4]): q = hc + (V(p) - hc) * .900; bolt((s * .1366, *q), (s, 0, 0), .0060, 'Body', 'chrome')
    # rear guard in polished metal, stays to the seat loop
    tint(ALLOY); arch('Body', g.yr, g.zr, .386, .078, 66, 157, 'chrome', .058, taper=(.90, .56), n=44, k=19, pw=2.8, name='rear guard', bev=.0024); tint()
    for s in BOTH: t = math.radians(134); q = V((s * .0765, g.yr + .338 * math.cos(t), g.zr + .338 * math.sin(t))); tube([q, (s * .094, -.880, .640), (s * .096, -.760, .748)], .0050, 'chrome', 'Body', 1, n=5, seg=8, name='stay'); bolt(q, (s, 0, 0), .006, 'Body', 'chrome')

def tail(g):
    back = V((0, -1, .06)).normalized(); lc = V((0, -.905, .728)); tint(ALLOY)
    loft([[V((a, y, z + b)) for a, b in rrect(w, h, r, 4)] for y, z, w, h, r in ((-.800, .748, .060, .026, .010), (-.850, .738, .060, .036, .014), (-.890, .730, .066, .058, .024))], 'metal_dark', 'Body', 2, True, 40, 'tail bracket')
    lathe([(0, -.040), (.030, -.036), (.037, -.020), (.039, .000), (.0415, .002), (.0415, .010), (.038, .013)], back, lc, 36, 'chrome', 'Body', 1, name='tail lamp rim'); tint(); lathe([(.0385, .010), (.0375, .018), (.031, .026), (.019, .0305), (0, .032)], back, lc, 32, 'light_brake', 'LightBrake', 2, name='tail lamp')
    for r in (.012, .022, .032): lathe([(r - .0012, .024), (r, .0345 - (r / .0385) ** 2 * .011), (r + .0012, .024)], back, lc, 28, 'light_brake', 'LightBrake', 0)
    for s in BOTH: indicator((s * .030, -.862, .735), (s, 0, 0), 'Body', .052, style='round', fwd=-1)
    pc = V((0, -1.070, .520)); pn = V((0, -.940, .342)).normalized(); r = V((0, 0, 1)).cross(pn).normalized(); pu = pn.cross(r)
    plate(fillet([(-.030, -.050), (.030, -.050), (.036, .02), (.030, .082), (-.030, .082)], .010), .005, (pc - pn * .010, r, pu), [], .0015, 1, 'metal_dark', 'Body', 1, 'plate hanger')
    w, h = .190, .106; ol = fillet([(-w / 2, -h / 2), (w / 2, -h / 2), (w / 2, h / 2), (-w / 2, h / 2)], .008); plate([p * 1.035 for p in ol], .006, (pc - pn * .0035, r, pu), [], .002, 2, 'plastic', 'Body', 1, 'plate frame'); plate(ol, .0022, (pc + pn * .0002, r, pu), [], .0006, 1, 'plate', 'Body', 2, 'plate')
    text('KM 09 K', .040, (pc + pn * .0016 + pu * .025, r, pu), 'plastic', 'Body'); text('7126', .053, (pc + pn * .0016 - pu * .024, r, pu), 'plastic', 'Body'); [bolt(pc + r * s * .084 + pu * .041, pn, .0042) for s in BOTH]
    lathe([(0, .008), (.014, .006), (.017, 0)], pn, pc - pu * .068 - pn * .008, 20, 'light_brake', 'Body', 0); box((.050, .006, .034), pc - pu * .062 - pn * .010, Matrix((r, pn, pu)).transposed(), 'metal_dark', 'Body', 0, .001, 1)
    return lc

def build(sprung=True):
    global SL, SW, SH
    SL, SW, SH = ('Slider', 'Swing', 'Shock') if sprung else ('Fork', 'Body', 'Body')
    g = Geo(.705, .318, -.695, .320, 24.5, .042); wheels(g); fork(g); hc = cockpit(g); frame(g); engine(g); bodywork(g); lc = tail(g)
    I = Matrix.Identity(4); F_ = g.pivot(.60); Tr = Matrix.Translation; q = RIDE; m = lambda t: Tr((-t[0], t[1], t[2])); T = TAIL
    extra = {'Slider': (F_, 'Fork'), 'Swing': (Tr((0, *PIVOT)), None), 'Shock': (Tr((0, *TOP)) @ Matrix.Rotation(-math.atan2(TOP[0] - FOOT[0], TOP[1] - FOOT[1]), 4, 'X'), None)} if sprung else {}
    return {'Body': (I, None), 'Fork': (F_, None), 'WheelF': (Tr((0, g.yf, g.zf)), 'Fork'), 'WheelR': (Tr((0, g.yr, g.zr)), None), 'LightHead': (Tr(hc), 'Fork'), 'LightBrake': (Tr(lc), None), 'GripR': (Tr(q['grip']), 'Fork'), 'GripL': (m(q['grip']), 'Fork'), 'PegR': (Tr(q['peg']), None), 'PegL': (m(q['peg']), None), 'Seat': (Tr(q['seat']), None),
            'SeatTop': (Tr(SEATTOP), None), 'TailRail': (Tr((0, T[1], T[2])), None), 'TailRailR': (Tr(T), None), 'TailRailL': (m(T), None), **extra}
