"""Original metal-bodied scooter "Ottam Theni 150" (theni = honeybee), body only: flat foot board, leg shield, two bulging side
panels with three ribs like a bee's bands, one long seat, round lamp on the bar cover, three equal 12-inch pressed wheels (the third
at the back under a number disc), engine and drive on the swing arm. Race kit: fly screen, crash bars, number discs, open silencer,
front disc brake. Blender +Y = forward, +X = rider's right. Figures for the rider and for the game: docs/bike_scooter.md"""
import json
from mathutils.bvhtree import BVHTree
from kmparts import *
from kmlib import _interp as interp
from bike_naked import shock, CAST
from bike_classic import seat_shell, lug, nut, far
NAME = 'km_scooter'; TREAD = 'road'; CENTRE = (0, 0, .50)
COL = {'paint_primary': (.270, .515, .355), 'paint_secondary': (.86, .78, .60)}       # mint and cream
RIDE = dict(seat=(0, -.300, .786), grip=(.2715, .2455, 1.0010), gax=(.130, -.0275, -.002), peg=(.098, .172, .303))
SEATTOP = (0, -.300, .784); TAIL = (.151, -.770, .7750); FLAG = (-.160, -.800, .790)
R, HW, BEAD = .236, .050, .1524       # tyre radius and half width, rim: all three wheels are the same and can be swapped
PIVOT = (-.270, .330); TOP, FOOT = (-.742, .5983), (-.722, .2920)       # swing arm bolt; spring mounts 0.307 m apart (BikeVisual.SHOCK_LONG)
SL, SW, SH = 'Slider', 'Swing', 'Shock'
IRON = (.34, .335, .33); WARM = (.62, .61, .59); DARK = (.10, .10, .102)
base = lambda o: o.name.split('.')[0]

def put(n0, M=None, group=None):
    """moves everything made since n0"""
    for o in parts[n0:]:
        if M is not None: o.data.transform(M)
        if group: o['group'] = group

def polar(a, r): return V((r * math.cos(a), r * math.sin(a)))
def hexagon(r, a0=0., c=(0, 0)): return [V(c) + polar(a0 + k * PI / 3, r) for k in range(6)]

# ---------------------------------------------------------------- wheels
class Dish:
    """pressed wheel centre: how far out it stands at each radius"""
    r = [0, .030, .050, .066, .084, .104, .120, .133]; x = [.0245, .0245, .0255, .0330, .0350, .0290, .0130, .0050]
    def side(s, y, z, *_): return interp(s.r, s.x, np.hypot(y, z))

def wheel(G, M, brake=False, spare=False):
    """built round the origin with its good side to +X, then put in place by M"""
    n0 = len(parts); tyre(G, 0, 0, R, HW, BEAD, .029, seg=60 if spare else 84, rep=6); rim(G, 0, 0, BEAD, .038, 'paint_secondary', seg=48 if spare else 72, inner=.130)
    slots = [fillet([polar(a + q * h, r) for q, r in ((-.86, .081), (.86, .081), (1, .110), (-1, .110))], .012, 4) for a in np.linspace(0, 2 * PI, 9)[:-1] for h in (.185,)]
    if spare: slots = []
    panel(Dish(), circle2(0, 0, .133, 84), [] if spare else slots, .012, .006, 0, 'paint_secondary', G, 2, bev=.0014, name='wheel disc', mir=False, dense=.009)
    lathe([(.0470, -.010), (.0470, .0165), (.0440, .0195), (0, .0195)], (1, 0, 0), (0, 0, 0), 32, 'metal_dark', G, 2, name='hub')
    if not spare:
        for k in range(5): a = 2 * PI * k / 5 + .3; p = polar(a, .0395); lathe([(.0095, 0), (.0095, .0015), (.0078, .0020)], (1, 0, 0), (.0252, *p), 14, 'metal', G, 0); nut((.0262, *p), (1, 0, 0), .0072, .0085, G, 'chrome', 0)
        lathe([(0, .0400), (.0060, .0397), (.0120, .0380), (.0165, .0345), (.0185, .0300), (.0190, .0250), (.0215, .0245)], (1, 0, 0), (0, 0, 0), 32, 'chrome', G, 1, smooth=60, name='hub cap')
        lathe([(.0445, -.034), (.0445, -.010), (.030, -.010), (.030, -.034)], (1, 0, 0), (0, 0, 0), 28, 'metal_dark', G, 1, name='hub')
    if brake: disc(G, 0, 0, -.050, .098, .058, nh=7, th=.004, n=84)
    tube([(.010, .1230, .020), (.024, .1130, .0185), (.034, .1060, .0175)], .0030, 'rubber', G, 0, seg=7, name='valve')
    for s in (1, -1) if not spare else (1,):
        for a in (2.2, 5.34): ring_text('OTTAM', .1885, .0155, s * .0478, 0, 0, a, G)
        ring_text('100/80-12', .1880, .0085, s * .0478, 0, 0, 3.75, G)
    put(n0, M)

LEFT = Matrix.Rotation(PI, 4, 'Z')          # the good side shows on the left; the engine and the fork leg hold the wheels from the right

# ---------------------------------------------------------------- front end
def guard(G, y, z, R0=.326, W=.138, a0=20, a1=141, drop=.160, n=60, k=27):
    """like kmparts.arch, with a nose that is round from above and from the side"""
    rows = []
    for i in range(n + 1):
        t = (i / n) ** 1.25; a = math.radians(a0 + (a1 - a0) * (1 - (1 - t) ** 1.12)); f = .04 + .96 * max(0, 1 - max(0, 1 - t / .46) ** 2.1) ** .5; b = .74 + .26 * math.sin(min(1, (1 - t) / .50) * PI / 2); row = []
        for j in range(k): s = -1 + 2 * j / (k - 1); r = R0 - .034 * (1 - f) ** 2 - drop * f * b * abs(s) ** 3.1; row.append(V((W * f * b * s, y + r * math.cos(a), z + r * math.sin(a))))
        rows.append(row)
    o = loft(rows, 'paint_primary', G, 2, False, 0, 'mudguard', False); me = o.data; c = V((0, y, z))
    if sum((p.center - c).dot(p.normal) for p in me.polygons) < 0: me.flip_normals()
    return finish_shell(o, .003, .0026, False)

def fork(g):
    F = 'Fork'; X = .080; p = g.fk(X, 0, 0)
    # one leg on the right: the wheel comes off to the left like a car's
    lathe([(0, -.028), (.020, -.028), (.026, -.022), (.0270, -.006), (.0270, .030), (.0235, .044), (.0235, .128), (.0255, .132), (.0255, .148), (.0235, .152), (.0170, .154)], g.a, p, 28, 'metal', SL, 2, name='lower leg')
    lathe([(.0160, .10), (.0160, .262)], g.a, p, 22, 'chrome', F, 1, name='stanchion')
    pr = []; n = 5
    for i in range(n): h = .154 + i * .0150; pr += [(.0190, h), (.0232, h + .0050), (.0232, h + .0078), (.0190, h + .0128)]
    lathe(pr + [(.0180, .230)], g.a, p, 24, 'rubber', SL, 1, smooth=50, name='gaiter')
    lathe([(0, .052), (.018, .052), (.0215, .048), (.0235, .030), (.0255, .010)], (-1, 0, 0), p, 24, 'metal', SL, 1, name='stub axle')
    lathe([(0, .030), (.0085, .030), (.0125, .0275), (.0125, .024)], (1, 0, 0), p, 20, 'chrome', SL, 0)
    n0 = len(parts); caliper(SL, g.yf, g.zf, .050, .098, 168, 50, 'metal_dark', .020, .042)
    plate(fillet([(-.012, -.006), (-.060, .000), (-.092, .012), (-.092, .046), (-.064, .052), (-.012, .050)], .010), .010, (g.fk(X - .010, 0, 0), g.f, g.a), [], .002, 1, 'metal', SL, 1, 'caliper lug')
    # the leg hangs on a bent arm of the steering tube
    off = -g.off; A = catmull([g.fk(0, off, .470), g.fk(0, off, .372), g.fk(.018, off * .9, .334), g.fk(.050, off * .4, .309), g.fk(X - .003, 0, .276), g.fk(X, 0, .240)], 6)
    sweep(A, lambda i, s: circ(.0215 - .0035 * s, 16), 'metal_dark', F, 1, name='fork arm')
    lathe([(.0215, .36), (.0215, .800)], g.a, g.fk(0, off, 0), 26, 'metal_dark', F, 2, name='steering tube'); lathe([(.0250, .372), (.0280, .375), (.0280, .388), (.0250, .391), (.0215, .392)], g.a, g.fk(0, off, 0), 28, 'metal', F, 1, name='bearing cup')
    # deep bell mudguard, turning with the bars; the wheel has 65 mm of room to come up
    guard(F, g.yf, g.zf)
    lathe([(.0215, .368), (.0265, .366), (.0305, .358), (.0360, .342), (.0385, .326), (.0385, .300)], g.a, g.fk(0, off, 0), 28, 'rubber', F, 1, smooth=60, name='boot')
    rows = []
    for t in np.linspace(0, 1, 40):          # raised crest with a chrome bead along the middle
        a = math.radians(32 + 86 * t); w = .0075 * math.sqrt(max(.02, 1 - (2 * t - 1) ** 6)); rows.append([V((x, g.yf + (.3255 + h) * math.cos(a), g.zf + (.3255 + h) * math.sin(a))) for x, h in ((-w, -.001), (-w * .8, .0032), (-w * .3, .0050), (w * .3, .0050), (w * .8, .0032), (w, -.001))])
    loft(rows, 'chrome', F, 1, True, 50, 'guard bead')
    tube([g.fk(.056, -.034, .300), g.fk(.082, -.036, .235), g.fk(.088, -.042, .170), g.fk(.082, -.068, .110), g.fk(.064, -.092, .062)], .0040, 'rubber', SL, 0, n=6, seg=7, name='hose')

def lamp_c(): return V((0, .398, 1.004))
def headset(g):
    """bar cover with the lamp in it, wings over the bars, clock, screen, mirrors"""
    F = 'Fork'; c = lamp_c(); K = 13; st = []
    def ring(y, w, up, dn, zc, n=2.3):
        out = []
        for a in np.linspace(PI / 2, -PI / 2, K): ca, sa = math.cos(a), math.sin(a); out.append((w * abs(ca) ** (2 / n), zc + (up if sa > 0 else dn) * math.copysign(abs(sa) ** (2 / n), sa)))
        return (y, out)
    for y, w, up, dn, zc in ((.1755, .0015, .001, .001, 1.012), (.1765, .022, .013, .013, 1.0115), (.180, .040, .025, .024, 1.010), (.192, .056, .037, .036, 1.007), (.215, .067, .046, .046, 1.005), (.255, .074, .054, .056, 1.003), (.310, .078, .064, .070, 1.002), (.355, .0805, .074, .078, 1.003), (.388, .0815, .0800, .0800, 1.004)): st.append(ring(y, w, up, dn, zc, 2.0 if y > .37 else 2.35))
    H = Hull(st)
    strip(H, .1755, .388, 0, K - 1, 32, 27, .008, 'paint_primary', F, 2, bev=.0016, name='bar cover')
    for s in (1, -1):         # wings
        P = catmull([(s * .050, .286, 1.001), (s * .100, .280, 1.002), (s * .150, .270, 1.003), (s * .192, .262, 1.002), (s * .206, .2592, 1.0015)], 7)
        sweep(P, lambda i, q: [(a, b) for a, b in rrect(.100 - .054 * q ** .8, .082 - .036 * q ** .8, .040 - .018 * q ** .8, 6)], 'paint_primary', F, 2, up=(0, 0, 1), smooth=50, name='bar wing')
        lathe([(.0232, -.004), (.0246, -.002), (.0246, .003), (.0225, .005), (.0160, .005)], (s, -.21, -.015), (s * .2065, .2590, 1.0015), 30, 'chrome', F, 1, name='wing ring')
        d = V((s * RIDE['gax'][0], RIDE['gax'][1], RIDE['gax'][2])).normalized(); p0 = V((s * .2130, .2578, 1.0013)); grip(p0, d, s)
        mirror_glass((s * .302, .262, 1.196), (0, -1, .02), (s, 0, 0), .104, .104, F, [(s * .150, .280, 1.030), (s * .160, .287, 1.075), (s * .238, .288, 1.160)], shape='round', chrome=True)
        lathe([(.0125, 0), (.0125, .006), (.0095, .009), (.0070, .012)], (0, 0, 1), (s * .150, .280, 1.0265), 16, 'chrome', F, 0)
        box((.020, .006, .013), (s * .118, .2320, 1.016), (0, 0, s * .06), 'plastic', F, 0, .0025); box((.012, .006, .010), (s * .146, .2345, 1.012), (0, 0, s * .16), 'plastic' if s > 0 else 'light_signal', F, 0, .002)
    # neck between bars and leg shield
    a = g.a; o = g.fk(0, -g.off, 0); lathe([(.0480, .772), (.0500, .782), (.0500, .800), (.0460, .812), (.0440, .850)], a, o, 40, 'paint_primary', F, 2, name='neck'); lathe([(.0455, .764), (.0490, .766), (.0490, .773), (.0455, .775)], a, o, 40, 'metal_dark', F, 1, name='neck ring')
    # head lamp
    f = V((0, 1, -.02)).normalized(); lathe([(.0800, -.016), (.0850, -.013), (.0875, -.006), (.0875, .005), (.0850, .012), (.0800, .0150), (.0765, .012)], f, c, 54, 'chrome', F, 2, name='lamp rim')
    lathe([(.0775, .010), (.071, -.008), (.057, -.028), (.038, -.041), (.022, -.046), (0, -.047)], f, c, 44, 'chrome', F, 1, name='reflector'); lathe([(0, .0290), (.024, .0282), (.047, .0245), (.066, .0185), (.0785, .0110)], f, c, 44, 'glass', F, 1, name='lens')
    lathe([(0, -.006), (.012, -.008), (.022, -.015), (.028, -.026), (.029, -.038)], f, c, 28, 'light_head', 'LightHead', 2, name='lamp'); lathe([(.0635, .0010), (.0670, .0045), (.0705, .0030), (.0720, -.003), (.0635, -.003)], f, c, 44, 'light_head', 'LightHead', 1, name='halo')
    for x in np.linspace(-.058, .058, 9): h = math.sqrt(.0725 ** 2 - x * x); tube([c + V((x, 0, h * t)) + f * (.0292 - .0190 * ((x * x + (h * t) ** 2) / .0062)) for t in np.linspace(-1, 1, 7)], .0010, 'glass', F, 0, smooth_path=False, seg=5, caps=False, name='flute')
    # race tape is for the old days: a wire guard with three bars instead
    for z in (-.034, 0, .034): h = math.sqrt(.0835 ** 2 - z * z); tube([c + V((h * t, .012 + .034 * (1 - abs(t) ** 4), z)) for t in np.linspace(-1, 1, 9)], .0022, 'metal_dark', F, 0, smooth_path=False, seg=6, name='lamp guard')
    # clock
    n = V((0, -.58, .815)).normalized(); u = V((0, .815, .58)); q = V((0, .2230, 1.0530)); el = lambda k, d=0: [q + V((.0465 * k * math.cos(t), 0, 0)) + u * .0330 * k * math.sin(t) + n * d for t in np.linspace(0, 2 * PI, 40, endpoint=False)]
    loft([el(1.18, -.022), el(1.13, .000), el(1.06, .007)], 'paint_primary', F, 2, False, 50, 'clock pod'); loft([el(1.07, .005), el(1.07, .0095), el(1.00, .0115), el(.955, .0085), el(.95, .002)], 'chrome', F, 1, False, 40, 'bezel')
    loft([el(.98, .0025), el(.5, .0026), el(.02, .0027)], 'plastic', F, 1, True, 30, 'dial'); loft([el(.97, .0085), el(.6, .0100), el(.02, .0105)], 'glass', F, 0, True, 40)
    for i in range(11):
        a = math.radians(205 - 230 * i / 10); e = V((.0465 * math.cos(a), 0, 0)) + u * .033 * math.sin(a); tube([q + n * .0034 + e * (.72 if i % 2 == 0 else .80), q + n * .0034 + e * .92], .0006, 'plate', F, 0, smooth_path=False, seg=4)
        if i % 5 == 0: text(str(i * 12), .0072, (q + n * .0034 + e * .52, (1, 0, 0), u), 'plate', F, 0, .0001)
    a = math.radians(200); e = V((.0465 * math.cos(a), 0, 0)) + u * .033 * math.sin(a); tube([q + n * .0044 - u * .008, q + n * .0044 - u * .008 + e * .70], .0008, 'light_brake', F, 0, smooth_path=False, seg=5); lathe([(0, .0060), (.004, .0055), (.0048, .002)], n, q - u * .008, 14, 'metal_dark', F, 0)
    # small smoked screen
    rows = []
    for t in 1 - np.linspace(1, 0, 13) ** 1.7:
        y = .412 - .078 * t - .020 * t * t; z = 1.078 + .150 * t; w = .102 * math.sqrt(max(.004, 1 - max(0, (t - .30) / .702) ** 2.6)) * (.62 + .38 * math.sqrt(max(0, 1 - (1 - min(1, t / .26)) ** 2))); rows.append([V((w * s, y - .055 * abs(s) ** 2.0, z - .010 * s * s)) for s in np.linspace(-1, 1, 21)])
    o = loft(rows, 'glass', F, 2, False, 0, 'screen', False); finish_shell(o, .0030, .0012, False)
    edge = [r[0] for r in rows] + rows[-1][1:-1] + [r[-1] for r in rows[::-1]]; tube(edge + [p for p in rows[0][-2:0:-1]], .0024, 'plastic', F, 1, smooth_path=False, seg=7, closed=True, name='screen edge')
    for s in (1, -1): tube([(s * .060, .372, 1.064), (s * .064, .386, 1.082), rows[3][10 + s * 6] - V((0, .004, 0))], .0036, 'metal', F, 1, n=4, seg=8, name='screen stay'); bolt(rows[3][10 + s * 6], (s * .3, 1, .4), .0056, F, 'chrome')

def grip(p0, d, side):
    """rubber, bar end and lever; the lever comes out of the wing"""
    G = 'Fork'; f = (V((0, 1, 0)) - d * d.y).normalized(); u = f.cross(d); u = u if u.z > 0 else -u; L = .118
    prof = [(.0165, 0), (.0215, .001), (.0225, .004), (.0180, .007)]; n = 10
    for i in range(n): h = .009 + (L - .015) * i / n; w = (L - .015) / n; prof += [(.0160, h), (.0172, h + w * .22), (.0172, h + w * .72), (.0160, h + w * .9)]
    lathe(prof + [(.0182, L - .004), (.0186, L - .001), (.0165, L)], d, p0, 20, 'rubber', G, 1, smooth=50, name='grip'); lathe([(.0145, L), (.0168, L + .002), (.0172, L + .014), (.0150, L + .020), (0, L + .021)], d, p0, 24, 'metal', G, 1, name='bar end')
    lathe([(.0212, -.004), (.0218, .000), (.0212, .003)], d, p0, 28, 'metal', G, 0)
    pv = p0 - d * .022 + f * .030 - u * .002; box((.030, .030, .018), pv - f * .006, Matrix((d, f, u)).transposed(), 'metal', G, 1, .005, 2, 'perch'); lathe([(0, .012), (.0062, .012), (.0072, .010), (.0072, -.010), (.0062, -.012), (0, -.012)], u, pv, 16, 'metal_dark', G, 0)
    P = catmull([pv, pv + d * .030 + f * .012, pv + d * .070 + f * .014 - u * .002, pv + d * .112 + f * .004 - u * .004, pv + d * .142 + f * .002 - u * .005], 5)
    sweep(P, lambda i, s: [(a * (1.25 - .50 * s), b) for a, b in rrect(.0130, .0100, .0045, 3)], 'metal', G, 1, up=u, name='lever'); lathe([(0, .0088), (.005, .0070), (.0082, .0035), (.0090, 0), (.0082, -.0035), (.005, -.0070), (0, -.0088)], u, P[-1], 16, 'metal', G, 1, name='lever')

# ---------------------------------------------------------------- foot board and leg shield, one pressed sheet
#        y      z      half width  curl of the edge (up / to the rider)
LINE = [(-.150, .300, .150, -.020), (-.060, .3005, .168, -.024), (.060, .3010, .184, -.026), (.180, .3015, .194, -.024), (.262, .3030, .201, -.014), (.322, .3170, .207, .000), (.357, .3600, .213, .012),
        (.374, .4200, .220, .022), (.383, .5000, .229, .028), (.384, .6000, .238, .032), (.379, .7000, .243, .034), (.368, .8000, .240, .034), (.352, .8800, .226, .030), (.3375, .9270, .200, .020)]
class Sheet:
    def __init__(s):
        C = catmull(LINE, 8); s.C = np.array([tuple(c) for c in C]); P = s.C[:, :2]; T = np.gradient(P, axis=0); T /= np.linalg.norm(T, axis=1)[:, None]; s.N = np.c_[-T[:, 1], T[:, 0]]; s.T = T; s.d = np.r_[0, np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))]; s.L = s.d[-1]
    def at(s, l, x, off=0.):
        """point at length l along the middle line, x metres to the side, off in front of the rider's side"""
        f = lambda A: np.array([np.interp(l, s.d, A[:, k]) for k in range(A.shape[1])]); y, z, w, c = f(s.C); n = f(s.N); q = min(1, abs(x) / w); k = c * q ** 4.5 + off; return V((x, y + n[0] * k, z + n[1] * k))
    def width(s, l):
        w = float(np.interp(l, s.d, s.C[:, 2])); e = s.L - l; return w * (math.sqrt(max(0, 1 - (1 - e / .085) ** 2.4)) * .45 + .55 if e < .085 else 1)
    def len_z(s, z): i = np.searchsorted(s.C[60:, 1], z) + 60; return s.d[min(i, len(s.d) - 1)]
    def front(s, x, z): return s.at(s.len_z(z), x, -.0145)

def board(g):
    S = Sheet(); ls = np.r_[np.linspace(0, S.L - .090, 44), S.L - .085 * (1 - np.sin(np.linspace(.12, PI / 2, 9)))]; xs = np.sin(np.linspace(-PI / 2, PI / 2, 27)) * .35 + np.linspace(-1, 1, 27) * .65
    for off, nm, rev in ((0, 'shield inside', False), (-.0135, 'shield', True)):
        rows = [[S.at(l, q * S.width(l), off) for q in xs] for l in ls]; o = loft(rows, 'paint_primary', 'Body', 2, False, 0, nm, False); me = o.data; up = sum(p.normal.z * p.area for p in me.polygons if p.center.z < .33)
        if (up < 0) != rev: me.flip_normals()
        finish_shell(o, .006, .0016, False)
    # bright bead round the shield
    k = [i for i, l in enumerate(ls) if S.at(l, 0).z > .335]; e = [S.at(ls[i], -S.width(ls[i]), -.0068) for i in k] + [S.at(ls[-1], q * S.width(ls[-1]), -.0068) for q in xs[1:-1]] + [S.at(ls[i], S.width(ls[i]), -.0068) for i in k[::-1]]
    tube(e, .0092, 'chrome', 'Body', 2, smooth_path=False, seg=10, name='shield bead')
    for s in (1, -1): e = [S.at(l, s * S.width(l), -.0068) for l in ls if S.at(l, 0).z <= .345]; tube(e, .0088, 'metal', 'Body', 1, smooth_path=False, seg=9, name='board edge')
    # rubber treads in bright rails, running up the curve
    for x, l0, l1 in ((.034, .100, .560), (.072, .085, .600), (.110, .085, .600), (.148, .105, .560)):
        for s in (1, -1):
            P = [S.at(l, s * x) for l in np.r_[l0, np.linspace(.36, l1, 11)]]; sweep([p + V((0, 0, .0012)) for p in P], lambda i, q: rrect(.0215, .0040, .0015, 1), 'metal', 'Body', 1, name='tread rail')
            sweep([p + V((0, 0, .0040)) for p in P], lambda i, q: [(-.0074, -.002), (.0074, -.002), (.0066, .0032), (.0020, .0018), (-.0020, .0018), (-.0066, .0032)], 'rubber', 'Body', 1, name='tread'); [lathe([(0, .0022), (.0042, .0012), (.0046, 0)], (0, 0, 1), P[i] + V((0, 0, .0030)), 10, 'metal', 'Body', 0) for i in (0,)]
    # nose over the steering tube with the horn behind a honeycomb
    Z = [(.548, .118, .062), (.556, .121, .066), (.600, .110, .074), (.680, .080, .080), (.760, .062, .080), (.840, .046, .072), (.880, .032, .060), (.906, .018, .050)]; zz, dd, ww = zip(*Z); rows = []
    nose = lambda z: (float(interp(zz, dd, [z])[0]), float(interp(zz, ww, [z])[0]))
    def nrow(z, k=1., dz=0.):
        d, w = nose(z); y0 = S.front(0, z).y - .006; return [V((w * k * math.copysign(abs(math.cos(t)) ** .78, math.cos(t)), y0 + (d + .006) * k * math.sin(t) ** .72, z + dz)) for t in np.linspace(0, PI, 29)]
    rows = [nrow(z) for z in np.linspace(.550, .906, 26)]; rows = [nrow(.550, .90, .004), nrow(.550, .975, .0005)] + rows + [nrow(.906, .8, .004), nrow(.906, .4, .006)]
    loft(rows, 'paint_primary', 'Body', 2, True, 50, 'nose')
    zc = .690; d, w = nose(zc); y0 = S.front(0, zc).y + d; d2 = nose(zc + .03)[0]; y1 = S.front(0, zc + .03).y + d2; d3 = nose(zc - .03)[0]; y3 = S.front(0, zc - .03).y + d3; u = V((0, y1 - y3, .06)).normalized(); n = V((0, u.z, -u.y)); c = V((0, y0, zc))
    hx = fillet(hexagon(.0540, PI / 6), .010, 4); cells = [hexagon(.0074, PI / 6, (x * .0152 + (j % 2) * .0076, j * .01316)) for j in range(-2, 3) for x in range(-3, 4) if max(abs((x * .0152 + (j % 2) * .0076)), abs((x * .0152 + (j % 2) * .0076)) * .5 + abs(j * .01316) * .866) < .0375]
    plate(hx, .022, (c - n * .0010, (1, 0, 0), u), [fillet(hexagon(.0455, PI / 6), .007, 3)], .003, 2, 'chrome', 'Body', 1, 'horn ring'); plate(fillet(hexagon(.0475, PI / 6), .007, 2), .003, (c + n * .0052, (1, 0, 0), u), cells, .0006, 0, 'metal_dark', 'Body', 1, 'horn comb'); tint(DARK); plate(fillet(hexagon(.0470, PI / 6), .007, 2), .0024, (c + n * .0022, (1, 0, 0), u), [], .0004, 0, 'plastic', 'Body', 1, 'horn back'); tint()
    # glove box, lock, bag hook on the rider's side
    y = S.at(S.len_z(.70), 0).y; gb = lambda y, k, r: [V((a * k, y, .706 + b * k)) for a, b in rrect(.284, .170, r, 5)]
    loft([[S.at(S.len_z(p.z), p.x, .001) for p in gb(y, 1, .035)], gb(y - .036, .985, .035), gb(y - .050, .960, .034), gb(y - .055, .905, .030), gb(y - .0552, .88, .029), gb(y - .0552, .10, .003)], 'paint_primary', 'Body', 2, True, 34, 'glove box'); loft([gb(y - .0555, .860, .026), gb(y - .0590, .850, .025), gb(y - .0605, .825, .024), gb(y - .0608, .800, .023), gb(y - .0608, .06, .0015)], 'paint_secondary', 'Body', 1, True, 34, 'glove lid')
    lathe([(0, .0060), (.0060, .0060), (.0095, .0045), (.0110, .0010), (.0110, 0)], (0, -1, 0), (0, y - .0608, .756), 20, 'chrome', 'Body', 1, name='lock'); box((.0018, .002, .010), (0, y - .0673, .756), None, 'metal_dark', 'Body', 0, 0)
    tube([(0, y - .020, .830), (0, y - .062, .822), (0, y - .080, .806), (0, y - .072, .794), (0, y - .058, .798)], .0042, 'chrome', 'Body', 1, seg=9, name='bag hook'); rows = []
    for z in np.linspace(.785, .912, 9): q = S.at(S.len_z(z), 0).y; w = .046 - .004 * (z - .785) / .15; rows.append([V((w * math.cos(t), q + .004 - (.030 + .012 * (z - .785) / .15) * math.sin(t) ** .8, z)) for t in np.linspace(0, PI, 17)])
    loft(rows, 'paint_primary', 'Body', 1, True, 50, 'tube cover'); lathe([(0, .004), (.011, .004), (.014, .001), (.014, 0)], (0, -1, .12), (0, S.at(S.len_z(.875), 0).y - .034, .876), 22, 'chrome', 'Body', 1, name='key switch'); box((.0022, .020, .012), (0, S.at(S.len_z(.875), 0).y - .047, .878), None, 'metal', 'Body', 0, .0008, 1)
    # round amber lamps in the upper corners
    for s in (1, -1):
        p = S.front(s * .176, .815); n = V((s * .22, 1, .10)).normalized(); lathe([(.0305, -.010), (.0305, .0050), (.0280, .0085), (.0255, .0085)], n, p, 28, 'chrome', 'Body', 1, name='blinker'); lathe([(.0258, .0060), (.0252, .0100), (.0225, .0145), (.0170, .0180), (.0090, .0200), (.0030, .0205), (0, .0205)], n, p, 26, 'light_signal', 'Body', 1, name='blinker')
        # crash bars
        F = lambda x, z, d: S.front(x, z) + V((0, d, 0)); B = catmull([F(s * .096, .640, .000), F(s * .110, .646, .026), F(s * .175, .640, .046), F(s * .240, .600, .046), F(s * .264, .520, .042), F(s * .256, .432, .040), F(s * .206, .380, .042), F(s * .130, .366, .030), F(s * .112, .366, .000)], 8)
        tube(B, .0110, 'chrome', 'Body', 2, smooth_path=False, seg=10, name='crash bar'); tube([F(s * .1785, .640, .046), F(s * .185, .52, .052), F(s * .172, .3685, .041)], .0080, 'chrome', 'Body', 1, n=5, seg=10, name='crash bar'); tube(B[29:37], lambda q: .0142 + .0020 * (abs(q - .5) > .42), 'rubber', 'Body', 1, smooth_path=False, seg=14, name='sleeve')
        for z, x in ((.640, .096), (.366, .112)): lathe([(.020, -.004), (.020, .004), (.014, .007), (.0110, .007)], (0, 1, 0), F(s * x, z, 0), 20, 'chrome', 'Body', 1, name='bar foot')
    # rear brake pedal
    P = catmull([(.026, .150, .262), (.026, .215, .290), (.026, .242, .330), (.028, .248, .352)], 5); sweep(P, lambda i, s: rrect(.010, .016, .003, 2), 'metal', 'Body', 1, up=(1, 0, 0), name='pedal'); box((.046, .010, .040), (.028, .248, .362), (-.95, 0, 0), 'rubber', 'Body', 1, .0035, 2, 'pedal pad')
    return S

def under(g):
    # pressed floor beam, cross pieces, centre stand folded up
    tint(IRON)
    for s in (1, -1): loft([[V((s * .092 + a, y, z + b)) for a, b in rrect(.044, h, .008, 3)] for y, z, h in ((-.200, .275, .040), (-.100, .262, .044), (.080, .262, .044), (.220, .264, .036), (.290, .274, .022))], 'metal_dark', 'Body', 2, True, 40, 'floor beam')
    box((.150, .030, .030), (0, .150, .266), None, 'metal_dark', 'Body', 1, .004); box((.230, .040, .034), (0, -.085, .262), None, 'metal_dark', 'Body', 1, .005)
    loft([[V((a, y, z + b)) for a, b in rrect(w, .036, .008, 3)] for y, z, w in ((-.110, .272, .200), (-.210, .285, .200), (-.262, .330, .190))], 'metal_dark', 'Body', 2, True, 40, 'pivot beam')
    tint(); U = [(.118, -.120, .250), (.120, -.200, .196), (.122, -.300, .158), (.086, -.338, .152), (-.086, -.338, .152), (-.122, -.300, .158), (-.120, -.200, .196), (-.118, -.120, .250)]; tube(U, .0110, 'metal', 'Body', 1, n=6, seg=10, name='stand')
    for s in (1, -1): lathe([(.0150, -.020), (.0150, .020)], (1, 0, 0), (s * .112, -.334, .152), 12, 'rubber', 'Body', 0); tube([(s * .070, -.150, .262), (s * .098, -.262, .180)], .0050, 'metal_dark', 'Body', 0, smooth_path=False)
    tube([(-.118, -.330, .160), (-.146, -.352, .180)], .0085, 'metal', 'Body', 1, smooth_path=False); lathe([(0, 0), (.011, 0), (.012, .004), (.012, .030), (0, .032)], (-1, 0, 0), (-.140, -.350, .179), 12, 'rubber', 'Body', 0)
    # fold-out pegs for a passenger
    for s in (1, -1): lathe([(0, .052), (.0100, .052), (.0115, .048), (.0115, -.040), (.0085, -.044), (0, -.044)], (0, 1, 0), (s * .178, -.190, .292), 14, 'rubber', 'Body', 1, name='passenger peg'); box((.040, .030, .014), (s * .160, -.225, .288), None, 'metal', 'Body', 1, .003)

# ---------------------------------------------------------------- rear body
def body_hull():
    """station: y, half width, top, bottom"""
    out = []; Y = [-.930, -.900, -.850, -.780, -.700, -.600, -.480, -.360, -.260, -.180, -.120, -.085]
    W = [.070, .096, .118, .134, .143, .147, .147, .142, .134, .126, .118, .104]; T = [.560, .630, .690, .708, .712, .712, .710, .706, .702, .700, .697, .690]; B = [.448, .445, .440, .420, .365, .350, .335, .315, .300, .297, .297, .297]
    for y, w, t, b in zip(Y, W, T, B): h = t - b; out.append((y, [(0, t), (w * .60, t - .001), (w * .93, t - .016), (w * 1.0, t - .060), (w * 1.02, t - h * .42), (w * 1.0, b + h * .22), (w * .97, b + .004)]))
    return out
def rear(y0=-.930, y1=-.085):
    """closes both ends of the hull in plan, so nose and tail are round"""
    st = body_hull(); ys = [a[0] for a in st]; P = np.array([a[1] for a in st]); K = []
    for y in np.r_[-.930 + .060 * (1 - np.cos(np.linspace(0, PI / 2, 9)))[1:], np.linspace(-.860, -.150, 22), -.085 - .055 * (1 - np.sin(np.linspace(0, PI / 2, 9)))[1:]]:
        q = interp(ys, P, [y])[0].copy(); k = 1.
        if y < -.870: k = max(.006, max(0, 1 - ((-.870 - y) / .0600) ** 2) ** .5)
        if y > -.140: k = max(.006, max(0, 1 - ((y + .140) / .0550) ** 2.3) ** (1 / 2.3))
        q[:, 0] *= k; out = [tuple(p) for p in q]; K.append((float(y), out))
    K.sort(key=lambda a: a[0]); return Hull([k for i, k in enumerate(K) if i == 0 or k[0] - K[i - 1][0] > 1e-4])

COWL = [(-.176, .585), (-.158, .480), (-.182, .365), (-.300, .312), (-.500, .322), (-.690, .368), (-.830, .438), (-.884, .520), (-.840, .600), (-.690, .652), (-.480, .668), (-.290, .655)]
def cowl(H, s):
    ol = catmull(COWL, 7, True); a, b = V((-.330, .490)), V((-.690, .520)); d = b - a; rows = []
    q0 = H.side(np.array([p[0] for p in ol]), np.array([p[1] for p in ol]), 0, 6); ss = lambda v: (lambda t: t * t * (3 - 2 * t))(min(1, max(0, v)))
    q0 = [x0 + (max(x0, .199) - x0) * ss((-.225 - p.x) / .085) * ss((p.x + .800) / .130) * ss((.440 - p.y) / .060) for p, x0 in zip(ol, q0)]        # hangs open below, round the engine
    for th in np.r_[np.linspace(0, .9, 10), np.linspace(1.0, PI / 2, 9)]:
        k = max(0, math.cos(th)) ** 1.02 if th < 1.57 else 0; row = []
        for p, x0 in zip(ol, q0):
            c = a + d * min(1, max(0, (p - a).dot(d) / d.length_squared)); r = c + (p - c) * k; X = .238 - .050 * max(0, (-.52 - r.x) / .36) ** 1.6 - .018 * max(0, (r.x + .30) / .15) ** 2; h = max(0, 1 - k ** 2.35) ** (1 / 2.0); row.append(V((s * ((x0 - .001) * (1 - h) + X * h), r.x, r.y)))
        rows.append(row)
    o = loft(rows, 'paint_primary', 'Body', 2, False, 60, 'cowl', recalc=False); me = o.data; bm = bmesh.new(); bm.from_mesh(me); bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=2e-4); bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    if sum(f.normal.x * f.calc_area() for f in bm.faces) * s < 0: bmesh.ops.reverse_faces(bm, faces=bm.faces)
    bm.to_mesh(me); bm.free(); me.shade_smooth()
    tube(rows[0], .0036, 'rubber', 'Body', 1, smooth_path=False, seg=5, closed=True, name='cowl seam'); me.calc_loop_triangles(); return BVHTree.FromPolygons([v.co[:] for v in me.vertices], [t.vertices[:] for t in me.loop_triangles])

def onto(T, s, y, z, off):
    """a point on the panel seen from the side s, off metres above it"""
    h = T.ray_cast(V((s * .6, y, z)), V((-s, 0, 0))); n = h[1]; n = n if n.x * s > 0 else -n; return h[0] + n * off, n
def disc_on(T, s, y, z, r, off, m, lod=2, name='number disc', seg=44, rn=4, hexa=False):
    e = [polar(t, 1) for t in np.linspace(0, 2 * PI, seg, endpoint=False)] if not hexa else fillet(hexagon(1, PI / 6), .22, 2); q = [(r, -.0012), (r, off * .7), (r - .0010, off)] + [(r * k, off) for k in (np.linspace(.75, .02, rn) if rn > 1 else (.02,))]
    return loft([[onto(T, s, y + p.x * k, z + p.y * k, h)[0] for p in e] for k, h in q], m, 'Body', lod, True, 30, name)
def number(size, frame):
    """the race number drawn as two strokes, smooth at any size; kmlib.text is too coarse for large figures"""
    a = lambda c, r, d0, d1, n: [(c[0] + r * math.cos(math.radians(d)), c[1] + r * math.sin(math.radians(d))) for d in np.linspace(d0, d1, n)]
    two = a((-.245, .165), .165, 172, -38, 20) + [(-.405, -.330), (-.060, -.330)]; seven = [(.070, .330), (.405, .330), (.190, -.330)]
    A, B = V(frame[1]).normalized(), V(frame[2]).normalized(); C = A.cross(B); o0 = V(frame[0]); w = .052; made = []
    for P in (two, seven):
        P = [V(p) for p in P]; n = len(P); L = []; Rr = []
        for i, p in enumerate(P):
            d0 = (p - P[max(0, i - 1)]).normalized() if i else (P[1] - p).normalized(); d1 = (P[min(n - 1, i + 1)] - p).normalized() if i < n - 1 else d0
            m = (V((-d0.y, d0.x)) + V((-d1.y, d1.x))).normalized(); k = w / max(.35, m.dot(V((-d0.y, d0.x)))); L.append(p + m * k); Rr.append(p - m * k)
        rows = [[(l.lerp(r, j / 2)) for j in range(3)] for l, r in zip(L, Rr)]; vs = [o0 + (A * q.x + B * q.y) * size + C * .0003 for row in rows for q in row]
        fs = [(i * 3 + j, i * 3 + j + 1, (i + 1) * 3 + j + 1, (i + 1) * 3 + j) for i in range(n - 1) for j in range(2)]; made.append((vs, fs))
    vs = made[0][0] + made[1][0]; k = len(made[0][0]); fs = made[0][1] + [tuple(q + k for q in f) for f in made[1][1]]
    me = bpy.data.meshes.new('number'); me.from_pydata(vs, [], fs); me.update()
    if sum(p.normal.dot(C) for p in me.polygons) < 0: me.flip_normals()
    me.materials.append(mat('plastic')); o = bpy.data.objects.new('text', me); bpy.context.scene.collection.objects.link(o); o['group'] = 'Body'; o['lod'] = 1; o['uvd'] = False; o['tint'] = (0, 0, 0); parts.append(o); return o

def fine(o, d=.011):
    """short edges, so that flat lettering can follow a round panel"""
    bm = bmesh.new(); bm.from_mesh(o.data); bmesh.ops.triangulate(bm, faces=bm.faces)
    for _ in range(4):
        e = [q for q in bm.edges if q.calc_length() > d]
        if not e: break
        bmesh.ops.subdivide_edges(bm, edges=e, cuts=1); bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 3])
    bm.to_mesh(o.data); bm.free(); return o
def paint_on(o, T, s, off):
    """lays flat lettering, made at x = 0 in the y-z plane, on the panel"""
    fine(o)
    for v in o.data.vertices: h, n = onto(T, s, v.co.y, v.co.z, off + abs(v.co.x)); v.co = h
    o.data.update(); return o
WORD = None
def tamil(size, frame, m='chrome', lod=1, th=.0024, group='Body'):
    """the maker's word for honeybee, shaped as one whole word beforehand (word_theni.json)"""
    global WORD
    WORD = WORD or json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'word_theni.json')))['loops'];
    P = []; E = []; L = []
    for l in WORD:
        k = []
        for p in l:
            if not k or math.dist(p, k[-1]) > .012: k.append(V(p) * size)
        b = len(P); P += k; E += [(b + q, b + (q + 1) % len(k)) for q in range(len(k))]; L.append(k)
    vo, _, fo, *_ = geometry.delaunay_2d_cdt(P, E, [], 0, 1e-7)
    def inside(c):          # strokes of one letter may overlap, so count turns instead of crossings
        w = 0
        for k in L:
            for p, q in zip(k, k[1:] + k[:1]):
                if (p.y <= c.y) != (q.y <= c.y) and ((q - p).cross(c - p) > 0) == (q.y > p.y): w += 1 if q.y > p.y else -1
        return w != 0
    fo = [f for f in fo if inside(sum((vo[q] for q in f), V((0, 0))) / len(f))]; me = bpy.data.meshes.new('w'); bm = bmesh.new(); vs = [bm.verts.new((*p, th / 2)) for p in vo]; bm.verts.index_update()
    for f in fo: bm.faces.new([vs[q] for q in f])
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context='VERTS'); bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    if sum(f.normal.z for f in bm.faces) < 0: bmesh.ops.reverse_faces(bm, faces=bm.faces)
    for e in [e for e in bm.edges if len(e.link_faces) == 1]:        # sides
        a, b = e.link_loops[0].vert, e.link_loops[0].link_loop_next.vert; c, d = [bm.verts.new((v.co.x, v.co.y, -th / 2)) for v in (a, b)]; bm.faces.new((b, a, c, d))
    bm.to_mesh(me); bm.free()
    o0, A, B = V(frame[0]), V(frame[1]).normalized(), V(frame[2]).normalized(); C = A.cross(B); me.transform(Matrix(((A.x, B.x, C.x, o0.x), (A.y, B.y, C.y, o0.y), (A.z, B.z, C.z, o0.z), (0, 0, 0, 1)))); me.materials.clear(); me.materials.append(mat(m))
    o = bpy.data.objects.new('text', me); bpy.context.scene.collection.objects.link(o); o['group'] = group; o['lod'] = lod; o['uvd'] = False; o['tint'] = (0, 0, 0); parts.append(o); return o

def bodywork(g, S):
    H = rear(); open_ = lambda y: 6 - 2.75 * (1 / (1 + math.exp((y + .205) / .008))) * (1 / (1 + math.exp((-.812 - y) / .008)))
    rows = []
    for y in np.r_[H.ys[:9], np.linspace(-.862, -.150, 32), H.ys[-9:]]: r = [V((a, y, b)) for a, b in H.section(np.array([y]), np.linspace(0, open_(y), 21))[0]]; rows.append([V((-p.x, p.y, p.z)) for p in r[:0:-1]] + r)
    o = loft(rows, 'paint_primary', 'Body', 2, False, 0, 'saddle', False); me = o.data
    if sum(p.normal.z * p.area for p in me.polygons) < 0: me.flip_normals()
    finish_shell(o, .008, .0016, False)        # open behind the side panels, where the engine sits
    # what shows without the panels: spine, inner arch, battery on the left
    tint(DARK); box((.110, .500, .050), (0, -.440, .672), None, 'plastic', 'Body', 1, .012, 2, 'spine'); box((.150, .040, .300), (0, -.165, .480), None, 'plastic', 'Body', 1, .010, 2, 'bulkhead'); arch('Body', g.yr, g.zr, .322, .068, 28, 141, 'plastic', .030, taper=(.94, .94), n=30, k=9, name='inner arch', bev=.0012); tint()
    box((.070, .150, .120), (-.092, -.275, .420), None, 'plastic', 'Body', 1, .006, 2, 'battery'); box((.066, .146, .022), (-.092, -.275, .489), None, 'metal_dark', 'Body', 0, .004); [lathe([(0, .012), (.006, .012), (.007, 0)], (0, 0, 1), (-.092, -.275 + s * .05, .500), 10, 'metal', 'Body', 0) for s in (1, -1)]; tube([(-.092, -.225, .508), (-.08, -.20, .55), (-.03, -.25, .64)], .0045, 'rubber', 'Body', 0)
    lathe([(0, .020), (.016, .020), (.0175, .016), (.0175, -.016), (.016, -.020), (0, -.020)], (1, 0, 0), (.105, *TOP), 18, 'metal_dark', 'Body', 1, name='spring mount'); box((.050, .050, .070), (.094, TOP[0], TOP[1] + .042), None, 'metal_dark', 'Body', 1, .006)
    for s in (1, -1):
        T = cowl(H, s); right = V((0, s, 0))           # reading direction seen from this side
        disc_on(T, s, -.452, .490, .0905, .0010, 'plastic', 1, 'number ring', rn=3); disc_on(T, s, -.452, .490, .0860, .0016, 'paint_secondary')
        paint_on(number(.128, ((0, -.452, .4895), right, (0, 0, 1))), T, s, .0022)
        # three bands, shorter towards the tail like a bee's
        for y, z0, z1, w in ((-.612, .392, .604, .0095), (-.668, .412, .592, .0085), (-.720, .436, .578, .0075)):
            P = []; N = []
            for t in np.linspace(0, 1, 15): p, n = onto(T, s, y - .030 * (2 * t - 1) ** 2 * 0 - .022 * (t - .5), z0 + (z1 - z0) * t, .0); P.append(p); N.append(n)
            rows = [];
            for i, (p, n) in enumerate(zip(P, N)):
                t = (P[min(i + 1, 14)] - P[max(i - 1, 0)]).normalized(); b = t.cross(n).normalized(); k = math.sqrt(max(.01, 1 - (2 * i / 14 - 1) ** 8)); rows.append([p + b * w * k * a + n * (.0075 * k * h - .0012) for a, h in ((-1, 0), (-.82, .55), (-.45, .92), (0, 1), (.45, .92), (.82, .55), (1, 0))])
            loft(rows, 'chrome', 'Body', 2 if w > .009 else 1, True, 50, 'band')
        # honeycomb of air holes at the front
        for i, (a, b) in enumerate([(0, 0)] + [(math.cos(t) * .0345, math.sin(t) * .0345) for t in np.arange(6) * PI / 3 + PI / 6 * 0]):
            y, z = -.262 + b, .492 + a; disc_on(T, s, y, z, .0172, .0024, 'chrome', 1, 'comb', rn=1, hexa=True); tint(DARK); disc_on(T, s, y, z, .0135, .0032, 'plastic', 1, 'comb hole', rn=1, hexa=True); tint()
        # catch, and the size of the engine
        p, n = onto(T, s, -.770, .470, .001); lathe([(0, .0085), (.0090, .0080), (.0125, .0050), (.0135, 0)], n, p, 20, 'chrome', 'Body', 1, name='catch'); box((.0045, .017, .0050), p + n * .0085, Matrix.Rotation(0, 3, 'X'), 'metal_dark', 'Body', 0, .001, 1)
    # name on the shield, number on its other half
    ww = .060; z = .515; q = S.front(-.150, z); f = V((0, 1, 0)); 
    T = shield_tree(S); at = lambda x, z, off: (lambda h: h[0] + V((0, off, 0)))(T.ray_cast(V((x, 1.2, z)), V((0, -1, 0))))
    o = tamil(.046, ((.154, 0, .7360), (-1, 0, 0), (0, 0, 1)), 'plastic', 1, .0022)
    fine(o)
    for v in o.data.vertices: v.co = at(v.co.x, v.co.z, .0014 + v.co.y)
    o = text('150', .034, ((.154, 0, .6880), (-1, 0, 0), (0, 0, 1)), 'plastic', 'Body', 1, .0014)
    fine(o)
    for v in o.data.vertices: v.co = at(v.co.x, v.co.z, .0014 + v.co.y)
    for r, off, m, nm in ((.0590, .0010, 'plastic', 'number ring'), (.0555, .0017, 'paint_secondary', 'number disc')): loft([[at(-.150 + r * k * math.cos(t), .728 + r * k * math.sin(t), h) for t in np.linspace(0, 2 * PI, 40, endpoint=False)] for k, h in ((1, -.001), (1, off), (.98, off + .0003), (.6, off + .0003), (.02, off + .0003))], m, 'Body', 1, True, 30, nm)
    o = number(.080, ((-.150, 0, .7275), (-1, 0, 0), (0, 0, 1)))
    fine(o)
    for v in o.data.vertices: v.co = at(v.co.x, v.co.z, .0024 + v.co.y)
    # two knobs on the front of the seat box: fuel and choke
    for s, m in ((1, 'chrome'), (-1, 'chrome')): lathe([(0, .024), (.0105, .024), (.0125, .021), (.0125, .015), (.0060, .013), (.0060, .004), (.0115, .003), (.0115, -.012)], (s * .20, 1, 0), (s * .050, -.092, .612), 18, m, 'Body', 1, name='knob')
    # seat, one long pad with a waist, on a bright strip
    B = .708; st = [(-.806, [(0, .752), (.060, .751), (.086, .746), (.096, .730), (.094, B)]), (-.794, [(0, .790), (.078, .789), (.114, .776), (.126, .744), (.118, B)]), (-.730, [(0, .803), (.090, .803), (.130, .788), (.141, .748), (.132, B)]), (-.600, [(0, .804), (.092, .804), (.135, .789), (.146, .748), (.136, B)]),
        (-.500, [(0, .797), (.092, .797), (.136, .782), (.147, .744), (.137, B)]), (-.400, [(0, .787), (.090, .787), (.134, .773), (.146, .740), (.136, B)]), (-.300, [(0, .784), (.082, .784), (.126, .770), (.139, .738), (.131, B)]), (-.210, [(0, .789), (.070, .788), (.108, .773), (.121, .740), (.115, B)]),
        (-.155, [(0, .791), (.058, .789), (.090, .775), (.103, .742), (.100, B)]), (-.134, [(0, .782), (.050, .780), (.076, .767), (.089, .738), (.087, B)]), (-.120, [(0, .765), (.042, .763), (.064, .752), (.076, .731), (.076, B)]), (-.112, [(0, .740), (.034, .738), (.054, .733), (.064, .720), (.065, B)]), (-.109, [(0, .722), (.030, .721), (.048, .718), (.056, .713), (.058, B)])]
    T = seat_shell(st, -.806, -.109, list(np.arange(-.745, -.215, .038)), ny=84)
    for y, d in ((-.806, -.0035), (-.109, .0030)):
        e = [V((q[0], y + d, q[1])) for q in T.section(np.array([y]), np.linspace(0, 4, 12))[0]]; e = e + [V((-p.x, p.y, p.z)) for p in e[:0:-1]]; m = V((0, y + d, B + .02)); loft([[m + (p - m) * k for p in e] for k in (1.0, .90, .5, .02)], 'seat', 'Body', 2, False, 60, 'seat end', recalc=False); o = parts[-1]; q = -1 if y < -.4 else 1
        for i, v in enumerate(o.data.vertices): v.co.y += q * (-.0040, .0010, .0030, .0036)[i // len(e)]
        o.data.update()
        if sum(p.normal.y * p.area for p in o.data.polygons) * q < 0: o.data.flip_normals()
    P = [(.036, -.103), (.070, -.114), (.100, -.150), (.118, -.215), (.134, -.310), (.139, -.420), (.140, -.520), (.139, -.610), (.135, -.720), (.121, -.788), (.096, -.812)]; L = catmull([(x, y, B - .001) for x, y in P], 6); L = L + [V((-p.x, p.y, p.z)) for p in L[::-1]]
    sweep(L, lambda i, s: rrect(.0100, .0085, .003, 1), 'chrome', 'Body', 1, closed=True, name='seat strip'); box((.170, .640, .010), (0, -.465, B - .002), None, 'plastic', 'Body', 1, .003)
    lathe([(0, .010), (.0085, .010), (.0110, .0075), (.0110, -.014)], (0, -1, .1), (.0, -.8125, .728), 18, 'chrome', 'Body', 0)      # seat lock
    return H

def tail(g, H):
    """rail, spare wheel under its number disc, lamp and plate"""
    s_ = [(.116, -.590, .700), (.150, -.632, .722), (.1605, -.700, .7600), (.151, -.770, .7750), (.120, -.838, .7780), (.060, -.862, .7780)]; tube(s_ + [(-x, y, z) for x, y, z in s_[::-1]], .0095, 'chrome', 'Body', 2, n=6, seg=12, name='grab rail')
    c = V((0, -.924, .772)); k = math.radians(14); M = Matrix.Translation(c) @ Matrix.Rotation(-k, 4, 'X') @ Matrix.Rotation(-PI / 2, 4, 'Z'); wheel('Body', M, spare=True); n0 = len(parts)
    # painted cover held by the centre nut, in the wheel's own frame
    lathe([(.1440, .0360), (.1440, .0400), (.1400, .0440), (.1280, .0490), (.0900, .0540), (.0450, .0560), (0, .0565)], (1, 0, 0), (0, 0, 0), 64, 'paint_primary', 'Body', 2, name='spare cover'); lathe([(.1445, .0355), (.1475, .0375), (.1475, .0415), (.1440, .0430)], (1, 0, 0), (0, 0, 0), 64, 'chrome', 'Body', 1, name='cover bead')
    lathe([(.1110, .0500), (.1110, .0528), (.0900, .0550), (.0450, .0571), (0, .0576)], (1, 0, 0), (0, 0, 0), 56, 'plastic', 'Body', 1, name='number ring'); lathe([(.1055, .0510), (.1055, .0541), (.0900, .0557), (.0450, .0578), (0, .0583)], (1, 0, 0), (0, 0, 0), 56, 'paint_secondary', 'Body', 2, name='number disc')
    o = number(.150, ((0, 0, 0), (0, 1, 0), (0, 0, 1)))
    fine(o, .02)
    for v in o.data.vertices: v.co.x += float(interp([0, .045, .09, .1055], [.0590, .0585, .0564, .0548], [math.hypot(v.co.y, v.co.z)])[0])
    put(n0, M); n0 = len(parts)
    for a in np.arange(3) * 2 * PI / 3 + PI / 2: nut((.0470, *polar(a, .124)), (1, 0, 0), .0075, .009, 'Body', 'chrome', 0); lathe([(.0110, 0), (.0110, .0020), (.0080, .0025)], (1, 0, 0), (.0468, *polar(a, .124)), 14, 'metal', 'Body', 0)
    put(n0, M); m = lambda y, z, x=0: M @ V((x, y, z))
    # carrier: two arms from the body, a cross plate behind the wheel
    for s in (1, -1): tube([(s * .046, -.850, .640), m(s * .046, -.070, -.040), m(s * .046, .000, -.030), m(s * .040, .080, -.040), (s * .046, -.858, .775)], .0095, 'metal_dark', 'Body', 1, n=5, seg=10, name='carrier')
    lathe([(0, -.040), (.030, -.040), (.030, -.012), (0, -.012)], M.to_3x3() @ V((1, 0, 0)), c, 20, 'metal_dark', 'Body', 1)
    # lamp: hexagon in a bright frame on a painted plinth
    lc = V((0, -.962, .490)); back = V((0, -1, .10)).normalized(); u = V((0, .10, 1)).normalized(); hx = lambda r, d, z=0.: [lc + back * d + V((p.x * 1.22, 0, 0)) + u * p.y for p in fillet(hexagon(r, 0), r * .28, 4)]
    loft([hx(.052, -.050), hx(.050, -.022), hx(.047, -.004)], 'paint_primary', 'Body', 2, True, 50, 'lamp plinth'); loft([hx(.0475, -.006), hx(.0490, .000), hx(.0490, .006), hx(.0465, .0095), hx(.0435, .0095), hx(.0430, .004)], 'chrome', 'Body', 1, False, 40, 'tail lamp rim')
    loft([hx(.0438, .004), hx(.0432, .0140), hx(.0400, .0200), hx(.0280, .0235), hx(.001, .0245)], 'light_brake', 'LightBrake', 2, True, 40, 'tail lamp'); [loft([hx(r + .0012, .0190), hx(r, .0262 - (r / .04) ** 2 * .003), hx(r - .0012, .0190)], 'light_brake', 'LightBrake', 0, False, 60) for r in (.014, .024, .034)]
    for s in (1, -1):
        y = -.884; p = V((s * float(H.side([y], [.512], 0, 6)[0]), y, .512)); n = V((s * .72, -.69, 0)).normalized(); lathe([(.0280, -.018), (.0280, .008), (.0255, .0115), (.0230, .0115)], n, p, 26, 'chrome', 'Body', 1, name='rear blinker'); lathe([(.0235, .0085), (.0230, .0125), (.0205, .0170), (.0155, .0205), (.0085, .0225), (.0030, .0230), (0, .0230)], n, p, 24, 'light_signal', 'Body', 1, name='rear blinker')
    pc = V((0, -.972, .372)); pn = V((0, -.975, .222)).normalized(); r = V((0, 0, 1)).cross(pn).normalized(); pu = pn.cross(r)
    plate(fillet([(-.034, -.040), (.034, -.040), (.046, .030), (.044, .082), (-.044, .082), (-.046, .030)], .010), .005, (pc - pn * .010, r, pu), [], .0015, 1, 'metal_dark', 'Body', 1, 'plate hanger'); loft([[V((a, y, z + b)) for a, b in rrect(w, h, .006, 2)] for y, z, w, h in ((-.900, .437, .100, .024), (-.950, .432, .092, .020), (-.966, .428, .088, .016))], 'metal_dark', 'Body', 1, True, 40, 'plate arm')
    w, h = .200, .100; ol = fillet([(-w / 2, -h / 2), (w / 2, -h / 2), (w / 2, h / 2), (-w / 2, h / 2)], .008); plate([p * 1.035 for p in ol], .006, (pc - pn * .0035, r, pu), [], .002, 2, 'plastic', 'Body', 1, 'plate frame'); plate(ol, .0022, (pc + pn * .0002, r, pu), [], .0006, 1, 'plate', 'Body', 2, 'plate')
    text('KM 15 T', .039, (pc + pn * .0016 + pu * .024, r, pu), 'plastic', 'Body'); text('2716', .051, (pc + pn * .0016 - pu * .022, r, pu), 'plastic', 'Body'); [bolt(pc + r * q * .088 + pu * .038, pn, .0042) for q in (1, -1)]
    arch('Body', g.yr, g.zr, .322, .070, 141, 163, 'plastic', .024, taper=(.96, .90), n=10, k=9, name='rear flap', bev=.0014)      # flap below the body
    return lc

# ---------------------------------------------------------------- engine, gearbox and wheel on one arm
def engine(g):
    n0 = len(parts); yr, zr = g.yr, g.zr; X = .1075; tint(CAST)
    ol = fillet([(-.312, .306), (-.330, .402), (-.390, .436), (-.470, .424), (-.580, .344), (-.690, .312), (-.735, .262), (-.722, .192), (-.665, .160), (-.590, .166), (-.480, .206), (-.390, .232)], .034, 6); C = V((-.50, .30))
    plate(ol, .068, YZ(X), [], .009, 3, 'metal_dark', 'Body', 2, 'case'); plate([C + (p - C) * 1.018 for p in ol], .008, YZ(X + .004), [], .002, 1, 'metal_dark', 'Body', 1, 'case joint')
    for i in range(0, len(ol), 7): p = C + (ol[i] - C) * 1.004; lathe([(0, .0400), (.0062, .0400), (.0078, .0380), (.0078, -.010)], (1, 0, 0), (X, *p), 10, 'metal', 'Body', 0)
    lathe([(0, .044), (.030, .044), (.036, .040), (.052, .037), (.060, .030), (.062, -.004)], (1, 0, 0), (X, yr, zr), 40, 'metal', 'Body', 1, smooth=32, name='final cover'); [bolt((X + .038, yr + .050 * math.cos(a), zr + .050 * math.sin(a)), (1, 0, 0), .0046) for a in np.arange(5) * 2 * PI / 5]
    lathe([(0, .072), (.024, .072), (.052, .066), (.058, .058), (.058, .030), (.016, .028), (.016, -.004)], (1, 0, 0), (0, yr, zr), 36, 'metal', 'Body', 1, name='hub carrier')
    for t in np.linspace(0, 1, 5): y = -.50 - .115 * t; z = .385 - .070 * t; box((.006, .012, .070), (X + .034, y, z - .060), (.45, 0, 0), 'metal_dark', 'Body', 0, .002, 1, 'case rib')
    # pivot arms with rubber bushes
    for s in (1, -1): plate(fillet([(-.246, .312), (-.246, .350), (-.300, .372), (-.372, .392), (-.372, .312), (-.300, .296)], .012), .014, YZ(.060 + s * .036), [circle2(*PIVOT, .0125, 14)], .003, 2, 'metal_dark', 'Body', 1, 'swing arm')
    lathe([(0, .128), (.0095, .128), (.0095, -.110), (0, -.110)], (1, 0, 0), (0, *PIVOT), 14, 'metal', 'Body', 1, name='pivot bolt'); [nut((x, *PIVOT), (q, 0, 0), .0130, .010, lod=0) for x, q in ((.118, 1), (-.100, -1))]
    loft([[V((.060 + a, y, z + b)) for a, b in rrect(.070, h, .012, 3)] for y, z, h in ((-.262, .332, .036), (-.330, .345, .062), (-.385, .352, .080))], 'metal_dark', 'Body', 1, True, 40, 'arm root')
    # fan cover with a honeycomb mouth, cylinder standing beside the wheel under a tin shroud
    f = V((X + .034, -.410, .336)); tint(DARK); lathe([(0, .0400), (.052, .0400)], (1, 0, 0), f, 24, 'plastic', 'Body', 1); tint(CAST); lathe([(.052, .044), (.056, .0480), (.066, .0490), (.080, .0440), (.092, .0300), (.095, .008), (.095, -.004)], (1, 0, 0), f, 44, 'metal_dark', 'Body', 2, smooth=40, name='fan cover')
    plate(circle2(0, 0, .054, 36), .003, (f + V((.0450, 0, 0)), (0, 1, 0), (0, 0, 1)), [hexagon(.0072, PI / 6, (x * .0150 + (j % 2) * .0075, j * .0130)) for j in range(-3, 4) for x in range(-4, 5) if math.hypot(x * .0150 + (j % 2) * .0075, j * .0130) < .043], .0006, 0, 'metal', 'Body', 1, 'fan mesh')
    tint(IRON); up = V((0, -.10, 1)).normalized(); o = V((X, -.405, .420)); fo = V((0, 1, .10)).normalized(); at = lambda x, a, h: o + V((x, 0, 0)) + fo * a + up * h
    box((.074, .084, .110), at(0, 0, .050), None, 'metal_dark', 'Body', 1, .010, 2, 'barrel'); fin = lambda h, w, d: plate(fillet([(-w / 2, -d / 2), (w / 2, -d / 2), (w / 2, d / 2), (-w / 2, d / 2)], .016, 3), .0032, (at(0, 0, h), (1, 0, 0), fo), [], .0008, 0, 'metal_dark', 'Body', 0, 'fin'); [fin(.022 + i * .0115, .100, .118) for i in range(7)]; tint(CAST); [fin(.106 + i * .0120, .104 - .004 * i, .122 - .006 * i) for i in range(4)]
    box((.070, .080, .044), at(0, 0, .126), None, 'metal_dark', 'Body', 1, .010, 2, 'head'); tint(); tube([at(.020, -.010, .150), at(.034, -.012, .176), at(.010, .060, .188), (.060, -.330, .560)], .0050, 'rubber', 'Body', 0, name='plug lead')
    # intake to the left of the barrel, air box over the arm
    tint(WARM); tube([at(-.030, -.050, .030), (.070, -.520, .470), (.050, -.545, .500)], .0165, 'metal_dark', 'Body', 0); tint(); box((.058, .070, .062), (.074, -.505, .512), None, 'metal_dark', 'Body', 1, .010, 2, 'throttle body')
    # kick starter
    K = V((X + .034, -.545, .262)); lathe([(0, .034), (.012, .034), (.0155, .030), (.0155, 0)], (1, 0, 0), K, 18, 'chrome', 'Body', 1); P = catmull([K + V((.024, 0, 0)), K + V((.050, .055, -.004)), K + V((.070, .130, .000)), K + V((.074, .196, .012))], 6); sweep(P, lambda i, s: rrect(.012, .019 - .006 * s, .005, 3), 'chrome', 'Body', 1, up=(1, 0, 0), name='kick arm'); lathe([(0, 0), (.0085, 0), (.0105, .004), (.0105, .052), (.0085, .056), (0, .056)], (.97, .10, .10), P[-1] - V((.004, 0, 0)), 14, 'rubber', 'Body', 1, name='kick pad')
    # rear brake lever and cables running forward under the board
    plate(fillet([(-.010, .010), (.010, .010), (.007, -.062), (-.007, -.062)], .006), .005, ((X - .040, yr + .050, zr - .030), (0, 1, 0), (0, 0, 1)), [], .001, 1, 'metal', 'Body', 0)
    tube([(X - .044, yr + .050, zr - .088), (.074, -.500, .166), (.060, -.360, .220), (.050, -.270, .262)], .0042, 'rubber', 'Body', 0, name='cable'); tube([(.090, -.420, .232), (.074, -.350, .238), (.066, -.275, .268)], .0042, 'rubber', 'Body', 0, name='cable')
    # pipe and open silencer
    a = at(.012, .056, .108); Hd = [a, a + V((.010, .032, -.004)), (.138, -.312, .470), (.150, -.302, .400), (.166, -.308, .300), (.173, -.348, .232), (.172, -.420, .214), (.170, -.462, .2155)]
    h = tube(Hd, .0155, 'metal', 'Body', 2, n=8, seg=16, name='header'); h['heat'] = 1; p0 = V((.170, -.452, .2155)); ax = V((.030, -1, .085)).normalized()
    lathe([(.0155, -.010), (.0190, -.008), (.0190, .004), (.0175, .008), (.0215, .035), (.0330, .085), (.0400, .120), (.0415, .128)], ax, p0, 36, 'metal', 'Body', 2, smooth=28, name='silencer'); lathe([(.0415, .126), (.0432, .130), (.0432, .300), (.0415, .304)], ax, p0, 36, 'chrome', 'Body', 2, name='silencer')
    lathe([(.0425, .300), (.0440, .303), (.0440, .334), (.0410, .352), (.0290, .366), (.0265, .368), (.0240, .364), (.0240, .300), (0, .300)], ax, p0, 36, 'plastic', 'Body', 2, smooth=30, name='silencer'); lathe([(.0434, .150), (.0446, .152), (.0446, .166), (.0434, .168)], ax, p0, 36, 'metal_dark', 'Body', 0)
    plate(fillet([(-.614, .300), (-.560, .300), (-.560, .262), (-.614, .262)], .006), .004, YZ(.150), [], .001, 1, 'metal_dark', 'Body', 1); plate(hexagon(.017, PI / 6), .0012, (p0 + ax * .230 + V((.0436, 0, .002)), (0, 1, -.085), (0, .085, 1)), [], .0003, 0, 'paint_secondary', 'Body', 0)
    # foot of the spring
    plate(fillet([(-.668, .300), (-.700, .252), (-.738, .262), (FOOT[0] - .018, FOOT[1] + .004), (FOOT[0], FOOT[1] + .018), (FOOT[0] + .016, FOOT[1] + .010)], .008), .014, YZ(.080), [], .003, 1, 'metal_dark', 'Body', 1, 'spring foot'); lathe([(0, .026), (.008, .026), (.008, -.026), (0, -.026)], (1, 0, 0), (.098, *FOOT), 12, 'metal', 'Body', 0)
    put(n0, None, SW); n0 = len(parts); tint(); a, b = V((.1050, *TOP)), V((.1050, *FOOT)); shock(a, b, .0290, 'chrome', 'Body', 9, r=.0048); e = (b - a).normalized(); lathe([(.0325, .012), (.0335, .016), (.0335, .105), (.0325, .110), (.030, .108)], e, a, 28, 'metal_dark', 'Body', 1, name='shock cover'); put(n0, None, SH)

def shield_tree(S):
    vs = []; fs = []; L = np.linspace(S.len_z(.45), S.L - .01, 40); X = np.linspace(-1, 1, 41)
    for l in L: vs += [S.at(l, q * S.width(l), -.0135)[:] for q in X]
    for i in range(39):
        for j in range(40): k = i * 41 + j; fs.append((k, k + 1, k + 42, k + 41))
    return BVHTree.FromPolygons(vs, fs)

def build(sprung=True):
    global SL, SW, SH
    SL, SW, SH = ('Slider', 'Swing', 'Shock') if sprung else ('Fork', 'Body', 'Body')
    g = Geo(.665, R, -.655, R, 25.5, .025); Tr = Matrix.Translation; wheel('WheelF', Tr((0, g.yf, g.zf)) @ LEFT, brake=True); wheel('WheelR', Tr((0, g.yr, g.zr)) @ LEFT)
    fork(g); headset(g); S = board(g); under(g); H = bodywork(g, S); lc = tail(g, H); engine(g); tint()
    I = Matrix.Identity(4); F_ = g.pivot(.60); q = RIDE; m = lambda t: Tr((-t[0], t[1], t[2])); T = TAIL
    extra = {'Slider': (F_, 'Fork'), 'Swing': (Tr((0, *PIVOT)), None), 'Shock': (Tr((0, *TOP)) @ Matrix.Rotation(-math.atan2(TOP[0] - FOOT[0], TOP[1] - FOOT[1]), 4, 'X'), None)} if sprung else {}
    return {'Body': (I, None), 'Fork': (F_, None), 'WheelF': (Tr((0, g.yf, g.zf)), 'Fork'), 'WheelR': (Tr((0, g.yr, g.zr)), None), 'LightHead': (Tr(lamp_c()), 'Fork'), 'LightBrake': (Tr(lc), None), 'GripR': (Tr(q['grip']), 'Fork'), 'GripL': (m(q['grip']), 'Fork'), 'PegR': (Tr(q['peg']), None), 'PegL': (m(q['peg']), None), 'Seat': (Tr(q['seat']), None),
            'SeatTop': (Tr(SEATTOP), None), 'TailRail': (Tr((0, T[1], T[2])), None), 'TailRailR': (Tr(T), None), 'TailRailL': (m(T), None), 'FlagMount': (Tr(FLAG), None), **extra}
