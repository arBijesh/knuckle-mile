"""Karuvel Suzhal 950: original big naked with an inline four. Design idea: 'suzhal' = whirl, so wheels, lamp and badge share a swirl,
and every body panel is a thorn. paint_primary = bodywork, paint_secondary = tube frame, spine and tail tip."""
from kmparts import *
from bike_naked import shock, seat_hull
NAME = 'km_suzhal'; TREAD = 'sport'
COL = {'paint_primary': (.42, .045, .008), 'paint_secondary': (.045, .048, .055), 'plastic': (.17, .17, .172), 'metal_dark': (.36, .36, .365), 'metal': (.60, .60, .605)}
ALU = (.86, .87, .88); CASE = (.27, .275, .285); DARK = (.24, .245, .255); COVER = (.46, .465, .48); FORK = (.66, .52, .36)
BOTH = (1, -1)

def swirl_spokes(G, y, z, r0, r1, n, m, wid, dep, turn=1, phase=0.):
    """pairs of curved blades that whirl the same way round"""
    def blade(a0, sw, ra, rb, wa, wb, da, db, N=11):
        P = []
        for i in range(N): t = i / (N - 1); r = ra + (rb - ra) * t; a = a0 + turn * sw * t ** 1.5; P.append(V((r * math.cos(a), r * math.sin(a))))
        S = []
        for i, p in enumerate(P):
            t = i / (N - 1); d = (P[min(i + 1, N - 1)] - P[max(i - 1, 0)]).normalized(); q = V((-d.y, d.x)); fl = 1 + .75 * max(0, (t - .78) / .22) ** 2 + .50 * max(0, (.22 - t) / .22) ** 2; w = (wa + (wb - wa) * t) * fl; dp = da + (db - da) * t
            S.append([V((b, y + p.x + q.x * c, z + p.y + q.y * c)) for c, b in rrect(w, dp, min(w, dp) * .30, 3)])
        loft(S, m, G, 2, True, 38, 'spoke')
    for k in range(n):
        a = phase + 2 * PI * k / n; blade(a, .50, r0, r1, wid, wid * .62, dep * 1.35, dep * .85); blade(a + turn * .10, .92, r0 + .012, r1, wid * .80, wid * .52, dep * 1.15, dep * .75)

def wheels(g, near):
    D = dict() if near else dict(nh=0, wave=0, n=40)       # further out: plain rings, or thinning tears the drilled ones
    y, z = g.yf, g.zf; G = 'WheelF'; m = 'metal_dark'; tint(DARK)
    tyre(G, y, z, .300, .0605, .2159, .036); rim(G, y, z, .2159, .048, m); swirl_spokes(G, y, z, .034, .197, 5, m, .033, .030, 1, .3)
    hub(G, y, z, [(.0125, -.062), (.030, -.062), (.046, -.056), (.048, -.050), (.034, -.040), (.032, 0), (.034, .040), (.048, .050), (.046, .056), (.030, .062), (.0125, .062)], m); tint()
    for s in BOTH: disc(G, y, z, s * .066, .155, .108, **{'wave': .0055, **D})
    y2, z2 = g.yr, g.zr; R = 'WheelR'; tint(DARK)
    tyre(R, y2, z2, .3155, .0915, .2159, .055); rim(R, y2, z2, .2159, .076, m); swirl_spokes(R, y2, z2, .038, .197, 5, m, .038, .038, 1, .8)
    hub(R, y2, z2, [(.014, -.088), (.040, -.088), (.064, -.078), (.068, -.054), (.040, -.044), (.036, 0), (.038, .050), (.046, .060), (.044, .076), (.014, .076)], m); tint()
    disc(R, y2, z2, .084, .115, .072, **{'wave': .0045, 'nh': 6, **D})
    sprocket(R, y2, z2, -.104, .106, 43, .050); [bolt((-.107, y2 + .062 * math.cos(a), z2 + .062 * math.sin(a)), (-1, 0, 0), .007, R) for a in np.linspace(0, 2 * PI, 6)[:-1]]
    for G, y, z, w in (('WheelF', g.yf, g.zf, .0482), ('WheelR', g.yr, g.zr, .0762)):       # rim tape: long broken arcs in the body colour
        for s in BOTH:
            for k in range(3): lathe([(.2215, s * w), (.2218, s * (w + .0007)), (.2246, s * (w - .0010)), (.2246, s * (w - .0022))], (1, 0, 0), (0, y, z), 20, 'paint_primary', G, 0, arc=1.45, name='tape'); parts[-1].data.transform(Matrix.Translation((0, y, z)) @ Matrix.Rotation(k * 2 * PI / 3 + (.5 if s > 0 else 0), 4, 'X') @ Matrix.Translation((0, -y, -z)))
        tube([(.012, y - .012, z + .196), (.012, y - .010, z + .172)], .0035, 'metal', G, 0, smooth_path=False)

def swingarm(g, py, pz, xr=.130):
    """hollow alloy arm with a deep heel, a pressed-in window and a raised brace"""
    for s in BOTH:
        S = []; W = []
        for i, t in enumerate(np.linspace(0, 1, 18)):
            y = py + (g.yr + .015 - py) * t; z = pz + (g.zr - pz) * t + .026 * math.sin(PI * min(1, t * 1.10)); x = s * (.098 + (xr - .098) * min(1, t * 2)); h = .086 - .034 * t + .010 * math.sin(PI * t); w = .036 - .008 * t
            S.append([V((x + a, y, z + b)) for a, b in rrect(w, h, .009, 3)])
            if 4 <= i <= 13: k = max(.15, math.sin(PI * (i - 4) / 9) ** .5); W.append([V((x + s * (w / 2 - .0012) + a, y, z + b)) for a, b in rrect(.0040, (h - .044) * k, .0015, 2)])
        loft(S, 'metal', 'Body', 2, True, 40, 'swingarm'); tint((.34, .34, .35)); loft(W, 'metal', 'Body', 0, True, 38, 'recess'); tint(ALU)
        plate(fillet([(.05, -.026), (-.062, -.024), (-.074, 0), (-.062, .024), (.05, .028)], .012), .026, YZ(s * xr, g.yr, g.zr), [fillet([(-.040, -.0125), (.020, -.0125), (.020, .0125), (-.040, .0125)], .012)], .003, 2, 'metal', 'Body', 2, 'axle block')
        box((.012, .030, .034), (s * (xr + .012), g.yr, g.zr), None, 'metal_dark', 'Body', 0, .002); lathe([(0, .016), (.015, .016), (.017, .014), (.017, 0)], (s, 0, 0), (s * (xr + .017), g.yr, g.zr), 6, 'metal', 'Body', 1)
        lathe([(0, .008), (.016, .008), (.019, .005), (.019, 0)], (s, 0, 0), (s * .116, py, pz), 24, 'metal', 'Body', 1); tube([(s * xr, g.yr - .066, g.zr), (s * xr, g.yr - .094, g.zr)], .0045, 'metal', 'Body', 0, smooth_path=False)
        tube([(s * .092, py - .055, pz + .034), (s * .104, py - .14, pz + .100), (s * .122, py - .25, pz + .078), (s * (xr - .002), py - .350, pz - .004), (s * xr, py - .400, pz - .042)], .0115, 'metal', 'Body', 2, n=6, seg=12, name='brace')
    S = [[V((x, py - .100 + a, pz + .018 + b)) for a, b in rrect(.080, .070, .018, 4)] for x in np.linspace(-.112, .112, 6)]; loft(S, 'metal', 'Body', 2, True, 40, 'bridge')
    tube([(-xr - .01, g.yr, g.zr), (xr + .01, g.yr, g.zr)], .012, 'metal', 'Body', 1, smooth_path=False)

SP = .092; PORTS = [(i - 1.5) * SP for i in range(4)]
def engine(cy=.060, cz=.378, tilt=24):
    """liquid-cooled inline four, crank across the frame. returns B(x, forward, up) in cylinder coordinates"""
    tint(CASE); C = V((cy - .02, cz))
    low = [(cy + .165, cz + .020), (cy + .150, cz - .045), (cy + .085, cz - .118), (cy - .100, cz - .118), (cy - .205, cz - .080), (cy - .238, cz + .000), (cy - .235, cz + .020)]
    upp = [(cy + .168, cz + .024), (cy + .150, cz + .085), (cy + .050, cz + .118), (cy - .120, cz + .128), (cy - .215, cz + .090), (cy - .236, cz + .024)]
    plate(fillet(low, .035, 6), .370, YZ(0), [], .012, 3, 'metal_dark', 'Body', 2, 'case low'); plate(fillet(upp, .030, 6), .370, YZ(0), [], .012, 3, 'metal_dark', 'Body', 2, 'case up')
    for s in BOTH:
        plate(fillet([C + (V(p) - C) * 1.03 for p in low], .035, 6), .010, YZ(s * .150), [], .003, 1, 'metal_dark', 'Body', 1, 'flange'); plate(fillet([C + (V(p) - C) * 1.03 for p in upp], .030, 6), .010, YZ(s * .150), [], .003, 1, 'metal_dark', 'Body', 1, 'flange')
    box((.350, .398, .012), (0, cy - .036, cz + .022), None, 'metal_dark', 'Body', 1, .003, 1, 'split')
    for x in np.linspace(-.150, .150, 6): lathe([(0, .012), (.0075, .012), (.0085, .010), (.0085, -.012)], (0, 0, -1), (x, cy + .160, cz + .016), 8, 'metal', 'Body', 0); box((.007, .030, .070), (x, cy + .140, cz - .050), (.55, 0, 0), 'metal_dark', 'Body', 0, .002, 1)
    plate(fillet([(cy + .075, cz - .112), (cy + .050, cz - .185), (cy - .085, cz - .190), (cy - .120, cz - .112)], .022, 5), .200, YZ(0), [], .010, 3, 'metal_dark', 'Body', 1, 'sump')
    for k in range(8): box((.004, .150, .010), (-.084 + .024 * k, cy - .018, cz - .190), None, 'metal_dark', 'Body', 0, .001, 1)
    t = math.radians(tilt); up = V((0, math.sin(t), math.cos(t))); fo = V((0, math.cos(t), -math.sin(t))); o = V((0, cy + .078, cz + .092)); R = Matrix(((1, 0, 0), tuple(fo), tuple(up))).transposed()
    B = lambda x, a, h: o + V((x, 0, 0)) + fo * a + up * h; W = 4 * SP + .012
    box((W, .104, .110), B(0, 0, .040), R, 'metal_dark', 'Body', 2, .010, 3, 'block')
    for x in PORTS: lathe([(.0500, -.005), (.0500, .010), (.0530, .012), (.0530, .018), (.0500, .020), (.0500, .036), (.0530, .038), (.0530, .044), (.0500, .046), (.0500, .062), (.0530, .064), (.0530, .070), (.0500, .072), (.0500, .096)], up, B(x, 0, 0), 32, 'metal_dark', 'Body', 1, name='barrel')
    tint(ALU); box((W + .006, .150, .005), B(0, 0, .098), R, 'metal', 'Body', 1, .001, 1, 'gasket'); tint(CASE); box((W, .158, .074), B(0, 0, .138), R, 'metal_dark', 'Body', 2, .010, 3, 'head')
    for x in PORTS: box((.060, .016, .050), B(x, .083, .134), R, 'metal_dark', 'Body', 1, .006, 2, 'port'); [bolt(B(x + q, .092, .134 + q * .3), fo, .0058) for q in (-.025, .025)]; box((.050, .020, .046), B(x, -.083, .140), R, 'metal_dark', 'Body', 0, .006, 2)
    # cam cover: two cam ridges and a valley with four coil caps
    tint(COVER); ol = [(-.080, .174), (.080, .174), (.083, .200), (.072, .222), (.054, .231), (.034, .224), (.026, .211), (-.026, .211), (-.034, .224), (-.054, .231), (-.072, .222), (-.083, .200)]
    ol = [tuple(p) for p in fillet(ol, .008, 4)]; S = [[B(x, a * k, .174 + (h - .174) * k) for a, h in ol] for x, k in ((-W / 2 + .002, .93), (-W / 2 + .010, 1), (W / 2 - .010, 1), (W / 2 - .002, .93))]; loft(S, 'metal', 'Body', 2, True, 35, 'cam cover')
    for x in np.linspace(-W / 2 + .030, W / 2 - .030, 5): [box((.007, .040, .058), B(x, q * .056, .205), R, 'metal', 'Body', 0, .003, 1) for q in BOTH]
    for x in PORTS: lathe([(0, .030), (.011, .030), (.015, .027), (.015, .006), (.019, .004), (.019, -.004)], up, B(x, 0, .210), 20, 'plastic', 'Body', 0); tube([B(x, -.010, .238), B(x * .9, -.060, .262), B(x * .5, -.13, .262)], .0042, 'rubber', 'Body', 0)
    for s in BOTH:
        for a in (-.052, .052): lathe([(0, .012), (.020, .012), (.0245, .008), (.0245, 0)], (s, 0, 0), B(s * (W / 2 - .003), a, .196), 28, 'metal', 'Body', 1); bolt(B(s * (W / 2 + .009), a, .196), (s, 0, 0), .006)
        for a, h in ((-.050, .125), (.050, .125), (-.036, .060), (.036, .060), (-.036, .010), (.036, .010)): bolt(B(s * W / 2, a, h), (s, 0, 0), .0062)
    tint(CASE); plate(fillet([(-.045, .005), (.040, .005), (.046, .090), (.070, .110), (.070, .165), (-.070, .165), (-.070, .110), (-.050, .090)], .014), .014, (B(W / 2 + .002, 0, 0), fo, up), [], .004, 2, 'metal_dark', 'Body', 1, 'cam chain side')
    # right: clutch, ignition and water pump covers. left: generator and sprocket covers
    def cover(x, y, z, R0, s, dp, rib=0, tn=COVER, nb=9):
        tint(tn); lathe([(0, dp), (R0 * .42, dp), (R0 * .46, dp - .003), (R0 * .70, dp - .004), (R0 * .80, dp - .007), (R0 * .88, dp * .55), (R0 * .91, .009), (R0, .0085), (R0 + .002, .006), (R0 + .002, -.014)], (s, 0, 0), (x, y, z), 56, 'metal', 'Body', 2, smooth=32, name='cover')
        for k in range(rib): a = 2 * PI * k / rib; P = [V((x + s * (dp - .0035), y + r * math.cos(a + w), z + r * math.sin(a + w))) for r, w in ((R0 * .50, 0), (R0 * .60, .16), (R0 * .70, .40))]; tube(P, .0026, 'metal', 'Body', 0, n=3, seg=6)
        for k in range(nb): a = 2 * PI * (k + .3) / nb; c = V((x, y + (R0 + .004) * math.cos(a), z + (R0 + .004) * math.sin(a))); lathe([(0, .010), (.0075, .010), (.009, .0085), (.009, -.010)], (s, 0, 0), c, 14, 'metal', 'Body', 0); bolt(c + V((s * .010, 0, 0)), (s, 0, 0), .0052)
    tint(COVER); plate(fillet([(-.150, .330), (-.110, .278), (.000, .268), (.130, .286), (.200, .325), (.208, .385), (.165, .440), (.060, .478), (-.060, .490), (-.140, .445)], .030, 5), .026, YZ(.186), [], .007, 3, 'metal', 'Body', 2, 'clutch case')
    plate(fillet([(-.010, .310), (.080, .282), (.180, .300), (.208, .360), (.185, .430), (.090, .468), (.000, .440)], .030, 5), .026, YZ(-.186), [], .007, 3, 'metal', 'Body', 2, 'generator case')
    cover(.199, -.040, .388, .083, 1, .030, 9); cover(.199, .122, .360, .047, 1, .020, 0, nb=5); cover(-.199, .100, .374, .070, -1, .030, 7)
    tint(ALU); text('950', .021, ((.2293, -.040, .388), (0, 1, 0), (0, 0, 1)), 'metal'); text('950', .019, ((-.2293, .100, .374), (0, -1, 0), (0, 0, 1)), 'metal'); tint()
    lathe([(0, .003), (.013, .003), (.017, .004), (.017, 0)], (1, 0, 0), (.200, .060, .296), 20, 'glass', 'Body', 0)
    plate(fillet([(-.185, .375), (-.060, .410), (-.022, .400), (-.020, .325), (-.075, .285), (-.180, .300)], .022), .030, YZ(-.186), [], .006, 3, 'plastic', 'Body', 1, 'sprocket cover'); [plate(fillet([(-.160 + k * .034, .318), (-.146 + k * .034, .318), (-.132 + k * .034, .372), (-.146 + k * .034, .372)], .004), .004, YZ(-.202), [], .001, 1, 'metal_dark', 'Body', 0) for k in range(4)]
    # gearbox top, starter, filter, water pipes
    tint(CASE); box((.300, .190, .075), (0, -.105, .515), (.12, 0, 0), 'metal_dark', 'Body', 2, .022, 3); lathe([(0, 0), (.026, 0), (.028, .003), (.028, .120), (.022, .128), (0, .128)], (1, 0, 0), (-.150, -.005, .528), 24, 'metal_dark', 'Body', 1); tint()
    lathe([(0, .062), (.030, .062), (.034, .056), (.034, 0)], (0, .92, -.38), (0, .190, .318), 28, 'metal_dark', 'Body', 1); [lathe([(.0345, 0), (.0352, .001), (.0352, .003), (.0345, .004)], (0, .92, -.38), V((0, .190, .318)) + V((0, .92, -.38)) * h, 12, 'metal_dark', 'Body', 0) for h in (.020, .034, .048)]
    tube([(.212, .150, .372), (.238, .205, .410), (.215, .270, .480), (.165, .345, .520)], .0140, 'rubber', 'Body', 1); lathe([(.0145, -.004), (.0165, -.004), (.0165, .004), (.0145, .004)], (.2, .7, .6), (.234, .200, .405), 16, 'metal', 'Body', 0)
    tube([B(-.10, -.070, .165), (-.150, .200, .705), (-.165, .300, .690), (-.150, .355, .680)], .0130, 'rubber', 'Body', 1)
    return B

def decal(s, size, y, z, hull, slope, m, lod=0, off=.0016, v=(0, None), bump=None):
    for sd in BOTH:
        o = text(s, size, ((0, y, z), (0, sd * math.cos(slope), math.sin(slope) if sd > 0 else -math.sin(slope)), (0, -math.sin(slope), math.cos(slope))), m, 'Body', lod, .0005); c = np.empty(len(o.data.vertices) * 3); o.data.vertices.foreach_get('co', c); c = c.reshape(-1, 3); c[:, 0] = sd * (hull.side(c[:, 1], c[:, 2], *v) + off + sd * c[:, 0] + (np.array([bump(q[1], q[2]) for q in c]) if bump else 0)); o.data.vertices.foreach_set('co', c.ravel()); o.data.update()

def whirl(sd, y, z, r, hull, m, v=(0, None)):
    """our badge: three commas that chase each other"""
    for k in range(3):
        a0 = 2 * PI * k / 3; ou = [(r * (.30 + .70 * t) * math.cos(a0 + 1.9 * t), r * (.30 + .70 * t) * math.sin(a0 + 1.9 * t)) for t in np.linspace(0, 1, 12)]; inn = [(r * (.30 + .70 * t - .34 * math.sin(PI * min(1, t * .95 + .05)) ** .8) * math.cos(a0 + 1.9 * t + .1), r * (.30 + .70 * t - .34 * math.sin(PI * min(1, t * .95 + .05)) ** .8) * math.sin(a0 + 1.9 * t + .1)) for t in np.linspace(.97, .06, 11)]
        x = float(hull.side([y], [z], *v)[0]); o = plate([(p, q) for p, q in ou + inn], .0016, YZ(0, y, z), [], .0003, 0, m, 'Body', 0, 'badge')
        for q in o.data.vertices: q.co.x = sd * (float(hull.side([q.co.y], [q.co.z], *v)[0]) + .0008 + q.co.x)
        if sd < 0: o.data.flip_normals()

PIVOT = (-.175, .435)       # swingarm bolt
def move(n0, group):
    """parts made since n0 travel with a wheel (Slider under Fork, Swing about the swingarm bolt)"""
    for o in parts[n0:]: o['group'] = group
def build(sprung=True, near=True):
    SL, SW = ('Slider', 'Swing') if sprung else ('Fork', 'Body')
    g = Geo(.725, .300, -.725, .3155, 24.5, .030); wheels(g, near); n0 = len(parts)
    # ---- front end
    usd_fork(g, .108, .700, 'metal', (.53, .680), slider=.185, inner=.0205, outer=.0285)
    for o in parts:
        if o.name.startswith('outer'): o['tint'] = FORK
        elif o.name.startswith('yoke'): o['tint'] = (.26, .26, .27)
    for o in parts[n0:]:        # fork bottoms and chrome tubes slide; the tubes reach well up inside the bronze legs
        if o['group'] == 'Fork' and max((v.co - g.ax).dot(g.a) for v in o.data.vertices) < .26:
            o['group'] = SL
            if o.name.startswith('stanchion'):
                for v in o.data.vertices: v.co += g.a * (.085 if (v.co - g.ax).dot(g.a) > .19 else 0)
    n0 = len(parts)
    tint((.30, .30, .315)); [caliper('Fork', g.yf, g.zf, s * .066, .155, 148, 50, 'metal', .037, .064) for s in BOTH]; tint()
    arch('Fork', g.yf, g.zf, .3115, .067, 62, 150, 'paint_primary', .044, taper=(.16, .50), pw=2.4); arch('Fork', g.yf, g.zf, .3085, .0705, 88, 158, 'plastic', .052, taper=(.30, .55), pw=2.4, lod=1, name='fender liner')
    for s in BOTH: plate(fillet([(-.060, .175), (.030, .185), (.022, .250), (.040, .288), (-.040, .296), (-.050, .245)], .010), .008, (g.fk(s * .0755, 0, 0), g.f, g.a), [fillet([(-.036, .200), (.010, .205), (.002, .240), (-.032, .238)], .006)], .002, 1, 'plastic', 'Fork', 1, 'fender stay')
    move(n0, SL)
    hb = [(s_ * x, y, z) for s_, x, y, z in [(-1, .395, .300, 1.022), (-1, .265, .352, 1.030), (-1, .160, .392, 1.004), (-1, .06, .402, .984), (1, .06, .402, .984), (1, .160, .392, 1.004), (1, .265, .352, 1.030), (1, .395, .300, 1.022)]]
    tint((.22, .22, .23)); tube(hb, lambda s: .0112 + .0034 * max(0, 1 - abs(s - .5) * 5), 'metal_dark', 'Fork', 2, n=5, seg=14, name='bar'); tint()
    for s in BOTH:
        R = g.r; box((.034, .036, .050), (s * .042, .412, .960), (R, 0, 0), 'metal_dark', 'Fork', 1, .006); box((.036, .044, .018), (s * .042, .403, .995), (R, 0, 0), 'metal', 'Fork', 1, .005); [bolt((s * .042 + a, .400 + b, 1.003), (0, -.2, 1), .0045, 'Fork') for a in (-.011, .011) for b in (-.015, .015)]
        d = V((.13, -.052, -.008)).normalized(); d.x *= s; p = V((s * .284, .3445, 1.0290)); grip_set(p, d, s)
        mirror_glass((s * .385, .350, 1.140), (0, -1, .04), (s, 0, .10), .150, .066, 'Fork', [(s * .228, .384, 1.034), (s * .262, .402, 1.078), (s * .330, .392, 1.118)])
        tube([(s * .228, .400, 1.038), (s * .18, .475, 1.015), (s * .10, .515, .94), (s * .080, .512, .85), (s * .078, .5365, .765)], .0042, 'rubber', 'Fork', 1, n=8, seg=8)
        q = V((s * .078, .5365, .765)); tube([q + g.a * .070, q, q - g.a * .100, V((s * .100, .600, .570)), V((s * .118, .622, .47)), V((s * .102, .605, .405))], .0042, 'rubber', SL, 1, n=6, seg=8); box((.016, .018, .022), q, (g.r, 0, 0), 'metal_dark', 'Fork', 0, .003)
        tube([(s * .258, .345, 1.020), (s * .17, .435, .99), (s * .07, .450, .94), (s * .045, .400, .87)], .0048, 'rubber', 'Fork', 0, n=8, seg=8); lathe([(0, .012), (.009, .012), (.011, .010), (.011, 0)], g.a, g.fk(s * .108, 0, .702), 6, 'paint_primary', 'Fork', 0)
    dash_tft((0, .455, 1.012), (0, -.62, .78), .150, .086); tube([(0, .43, .965), (0, .455, 1.000)], .012, 'plastic', 'Fork', 1, smooth_path=False)
    face(g)
    # ---- frame: tubes welded in triangles, engine hung from cast nodes
    def T(pts, r=.0150, l=2, m='paint_secondary'): [tube([(s * x, y, z) for x, y, z in pts], r, m, 'Body', l, n=5, seg=14, name='frame') for s in BOTH]
    a0, a1, a2, a3, a4 = (.042, .418, .855), (.128, .275, .782), (.166, .110, .728), (.172, -.050, .648), (.150, -.160, .520); b0, b1 = (.045, .448, .770), (.196, .205, .640)
    T([a0, a1, a2, a3, a4], .0165); T([b0, (.110, .365, .722), (.180, .262, .664), b1], .0150); T([b1, (.200, .130, .650), a3], .0125)
    T([(.128, .275, .782), (.166, .235, .715), b1], .0115); T([b1, (.192, .160, .690), a2], .0115); T([b0, (.085, .345, .775), (.122, .285, .785)], .0110, 1)
    for s in BOTH:
        for p in (a1, a2, a3, b1): lathe([(0, .010), (.013, .010), (.016, .007), (.016, 0)], (s, 0, 0), (s * (p[0] + .010), p[1], p[2]), 20, 'paint_secondary', 'Body', 0)
        tint(CASE); plate(fillet([(.250, .665), (.165, .668), (.150, .625), (.178, .560), (.222, .555), (.252, .610)], .016), .014, YZ(s * .197), [fillet([(.186, .640), (.222, .640), (.216, .605), (.194, .605)], .007)], .003, 2, 'metal_dark', 'Body', 1, 'engine mount'); bolt((s * .204, .203, .585), (s, 0, 0), .009, 'Body', 'metal', 0, .006); bolt((s * .204, .232, .650), (s, 0, 0), .007, 'Body', 'metal', 0, .005)
        plate(fillet([(-.035, .150), (.020, .155), (.040, .060), (.026, -.050), (-.012, -.118), (-.062, -.112), (-.060, -.010), (-.082, .070)], .020), .032, YZ(s * .150, -.150, .445), [fillet([(-.030, .110), (.004, .110), (.012, .060), (-.034, .056)], .010)], .005, 3, 'metal_dark', 'Body', 2, 'pivot plate'); lathe([(0, .012), (.017, .012), (.020, .009), (.020, 0)], (s, 0, 0), (s * .166, -.175, .435), 6, 'metal', 'Body', 0); tint()
    T([(.150, -.090, .640), (.126, -.250, .728), (.092, -.450, .822), (.056, -.660, .920)], .0125); T([(.146, -.170, .560), (.118, -.300, .660), (.090, -.440, .800)], .0110)
    n0 = len(parts); tint(ALU); swingarm(g, *PIVOT); tint(); move(n0, SW); shock((.0, -.140, .700), (0, -.290, .470), .033)
    # ---- engine and exhaust
    B = engine()
    H = []
    for i, x in enumerate(PORTS):
        a = B(x, .088, .134); k = (.40, .55, .55, .40)[i]; e = (.020, .064, .100, .132)[i]; zl = (.150, .150, .150, .150)[i]
        tube([a, a + V((0, .034, -.018)), (x * .98, .340, .462), (x * .93, .328, .360), (x * .78, .286, .236), (x * .5 + .03, .212, .172), (e * .8 + .008, .120, zl), (e * .7 + .015, .020, zl)], .0195, 'metal', 'Body', 2, n=6, seg=14, name='header')['heat'] = 1
        lathe([(.0200, 0), (.031, 0), (.031, .009), (.0200, .011)], V((0, .92, -.40)), a - V((0, .004, 0)), 20, 'metal', 'Body', 0); [lathe([(0, .013), (.0055, .013), (.0055, 0)], V((0, .92, -.40)), a + V((q, 0, 0)), 6, 'metal', 'Body', 0) for q in (-.025, .025)]
    for q, w in ((0, .3), (2, .3)): tube([(PORTS[q] * .86, .312, .295), (PORTS[q + 1] * .86, .312, .295)], .010, 'metal', 'Body', 0, smooth_path=False)['heat'] = 1
    P = catmull([(.066, .040, .152), (.070, -.040, .156), (.100, -.130, .172), (.150, -.205, .212), (.176, -.250, .236)], 6)
    sweep(P, lambda i, s: rrect(.135 - .075 * min(1, s * 1.5) ** .8, .050 + .006 * s, .024, 5), 'metal', 'Body', 2, up=(0, .3, 1), name='collector')['heat'] = 1
    lathe([(.027, -.012), (.034, -.012), (.034, .012), (.027, .012)], (.05, -.09, .05), P[-2], 24, 'metal', 'Body', 0)
    muffler([(.174, -.245, .234), (.186, -.300, .262), (.198, -.400, .308), (.204, -.515, .362)])
    tint(DARK); coolant_radiator((0, .394, .606), .310, .268, .034, (0, .965, .26)); tint(); [tube([(s * .15, .345, .70), (s * .150, .28, .72), (s * .11, .20, .70)], .015, 'rubber', 'Body', 1) for s in BOTH]
    # throttle bodies, airbox and everything that hides behind the tubes
    for x in PORTS: q = B(x, -.090, .140); tube([q, q + V((0, -.050, .040)), q + V((0, -.085, .085))], .025, 'rubber', 'Body', 1, n=4, seg=16); lathe([(.027, 0), (.030, .002), (.030, .009), (.027, .011)], (0, -.75, .6), q + V((0, -.022, .016)), 18, 'metal', 'Body', 0)
    tint((.16, .16, .165)); box((.300, .235, .120), (0, .055, .765), (-.25, 0, 0), 'plastic', 'Body', 2, .025, 3); box((.235, .250, .100), (0, -.165, .705), (.28, 0, 0), 'plastic', 'Body', 2, .022, 3); box((.250, .16, .09), (0, -.050, .640), (-.45, 0, 0), 'plastic', 'Body', 1, .02, 2); tint()
    # fuel rail, linkage and loom fill the pocket behind the cylinders
    tint((.13, .13, .135)); box((.330, .170, .120), (0, -.015, .590), (-.10, 0, 0), 'plastic', 'Body', 1, .022, 3); tint(CASE)
    for s in BOTH: box((.020, .085, .062), (s * .176, -.010, .592), (-.10, 0, 0), 'metal_dark', 'Body', 1, .006, 2); lathe([(0, .012), (.017, .012), (.020, .009), (.020, 0)], (s, 0, 0), (s * .186, .012, .598), 20, 'metal', 'Body', 0); [bolt((s * .186, y, z), (s, 0, 0), .0045) for y, z in ((-.045, .570), (-.042, .615), (.024, .568))]; tube([(s * .188, -.030, .590), (s * .196, -.095, .575), (s * .180, -.150, .600)], .0055, 'rubber', 'Body', 0)
    tint(); lathe([(.0125, 0), (.0135, .002), (.0135, .330), (.0125, .332), (0, .332)], (1, 0, 0), (-.166, .085, .640), 16, 'metal', 'Body', 0)
    for k in range(4): tube([(.165, -.03 - .012 * k, .640 - .005 * k), (.160 - .01 * k, .02, .60 - .010 * k), (.150, .06, .565 - .01 * k), (.12, .11, .53)], .0026, 'rubber', 'Body', 0, seg=6)
    for s in BOTH: tube([(s * .06, .37, .82), (s * .100, .28, .815), (s * .12, .16, .775), (s * .13, .02, .720), (s * .11, -.12, .70)], .0055, 'rubber', 'Body', 0)
    tube([(.04, .41, .92), (.12, .33, .80), (.205, .215, .690), (.224, .115, .570), (.214, .020, .488)], .0042, 'rubber', 'Body', 0); tube([(-.215, .05, .335), (-.205, -.03, .270), (-.175, -.13, .34), (-.12, -.17, .52)], .0045, 'rubber', 'Body', 0)
    n0 = len(parts); plate(fillet([(-.62, .438), (-.26, .505), (-.22, .492), (-.30, .452), (-.60, .405), (-.64, .414)], .012), .024, YZ(-.108), [], .003, 2, 'plastic', 'Body', 1, 'chain guard'); chain(-.110, .405, .037, g.yr, g.zr, .106, -.104); move(n0, SW)
    body(g); [o.__setitem__('group', SW) for o in parts if o.name.startswith('hugger')]
    # ---- feet, stand, rear brake
    tint((.24, .24, .25))
    for s in BOTH: heel_hanger(-.250, .388, s, .170, brake=s > 0); footpeg((s * .180, -.250, .388), s); footpeg((s * .128, -.480, .535), s, L=.07); tube([(s * .106, -.350, .745), (s * .124, -.440, .575), (s * .128, -.478, .535)], .0085, 'metal_dark', 'Body', 1, smooth_path=False); tube([(s * .092, -.505, .835), (s * .118, -.492, .640), (s * .128, -.482, .535)], .0085, 'metal_dark', 'Body', 1, smooth_path=False); lathe([(0, .012), (.017, .012), (.020, .009), (.020, -.012)], (s, 0, 0), (s * .124, -.480, .535), 18, 'metal_dark', 'Body', 1)
    tint(); tube([(-.208, -.11, .400), (-.215, -.03, .43)], .004, 'metal', 'Body', 0, smooth_path=False); tube([(-.150, -.07, .262), (-.176, -.13, .232), (-.190, -.21, .224), (-.198, -.37, .236)], .010, 'metal_dark', 'Body', 1); box((.022, .038, .008), (-.199, -.385, .237), None, 'metal_dark', 'Body', 0, .002)
    n0 = len(parts); tint((.30, .30, .315)); caliper('Body', g.yr, g.zr, .084, .115, 72, 42, 'metal', .022, .045); tint(); tube([(.108, -.680, .425), (.128, -.640, .436), (.152, -.560, .404), (.153, -.420, .432), (.140, -.300, .474), (.118, -.225, .492)], .004, 'rubber', 'Body', 0); move(n0, SW)
    I = Matrix.Identity(4); F = g.pivot(); Tr = Matrix.Translation
    out = {'Slider': (F, 'Fork'), 'Swing': (Tr((0, *PIVOT)), None)} if sprung else {}
    return {'Body': (I, None), 'Fork': (F, None), 'WheelF': (Tr((0, g.yf, g.zf)), 'Fork'), 'WheelR': (Tr((0, g.yr, g.zr)), None), 'LightHead': (Tr((0, .63, .84)), 'Fork'), 'LightBrake': (Tr((0, -.745, .948)), None),
            'GripR': (Tr((.340, .322, 1.0255)), 'Fork'), 'GripL': (Tr((-.340, .322, 1.0255)), 'Fork'), 'PegR': (Tr((.227, -.255, .400)), None), 'PegL': (Tr((-.227, -.255, .400)), None), 'Seat': (Tr((0, -.310, .822)), None),
            'SeatTop': (Tr((0, -.310, .820)), None), 'TailRail': (Tr((0, -.590, .868)), None), 'TailRailR': (Tr((.105, -.590, .868)), None), 'TailRailL': (Tr((-.105, -.590, .868)), None), **out}

def muffler(M):
    """short five-sided silencer with a carbon-dark shell, bare end cap and two slanted mouths"""
    P = catmull(M, 7); L = len(P) - 1; sec = fillet([(-.046, .054), (.030, .062), (.052, .012), (.034, -.056), (-.040, -.060)], .016, 5)
    def f(i, s): k = .52 + .48 * min(1, (s * 3.2)) ** .75 - .10 * max(0, s - .86) / .14; return [tuple(p * k) for p in sec]
    tint((.20, .20, .21)); sweep(P, f, 'metal_dark', 'Body', 2, up=(0, .45, 1), name='muffler'); tint(ALU); e = P[-1]; d = (P[-1] - P[-2]).normalized(); fr = frames(P, (0, .45, 1)); sx, sy, _ = fr[-1]
    q0 = [P[-3] + sx * p.x * .925 + sy * p.y * .925 for p in sec]; loft([[e + (sx * p.x + sy * p.y) * k + d * h for p in sec] for k, h in ((.915, -.020), (.930, -.016), (.915, .002), (.840, .010), (.60, .011))], 'metal', 'Body', 1, True, 32, 'end cap')
    for q in (-.022, .022): lathe([(.0125, .006), (.0165, .006), (.0180, .026), (.0155, .027), (.0135, .010), (0, .009)], d, e + sy * q + sx * .002, 22, 'metal_dark', 'Body', 1)
    m = P[L // 2 + 1]; dd = (P[L // 2 + 2] - P[L // 2]).normalized(); n = V((1, 0, 0)); n = (n - dd * n.x).normalized(); u = n.cross(dd)
    tint((.62, .63, .65)); plate(fillet([(-.075, -.030), (.085, -.022), (.070, .032), (-.060, .026)], .012), .003, (m + n * .0530, dd, u), [fillet([(-.045 + k * .026, -.014), (-.033 + k * .026, -.013), (-.026 + k * .026, .014), (-.038 + k * .026, .013)], .004) for k in range(4)], .001, 1, 'metal', 'Body', 1, 'heat shield'); tint()

def face(g):
    """low shield face. One round projector sits in a pair of horn-shaped light blades"""
    lean = lambda z: (z - .84) * -.16; cz = .850
    half = [(0, .926), (.046, .924), (.092, .906), (.158, .926), (.146, .880), (.100, .824), (.050, .788), (0, .780)]
    ol = fillet(half + [(-x, z) for x, z in half[-2:0:-1]], .010, 4)
    sec = lambda y, k: [V((p.x * k, y + lean(cz + (p.y - cz) * k), cz + (p.y - cz) * k)) for p in ol]
    bow = lambda y, k: [V((p.x * k, y + lean(cz + (p.y - cz) * k) - 1.0 * abs(p.x) ** 1.5, cz + (p.y - cz) * k)) for p in ol]      # the face wraps back at the cheeks
    loft([sec(.470, .52), sec(.505, .72), bow(.575, .97), bow(.634, 1.0), bow(.645, .985), bow(.646, .945), bow(.622, .915)], 'plastic', 'Fork', 2, False, 32, 'mask')
    loft([bow(.624, .920), bow(.604, .84), bow(.600, .30)], 'plastic', 'Fork', 1, False, 32, 'lamp bucket'); loft([sec(.470, .52), sec(.469, .2)], 'plastic', 'Fork', 1, False, 32, 'lamp back')
    G = 'LightHead'; zc = .846; Y = lambda x, z, y=.628: y + lean(z) - 1.0 * abs(x) ** 1.5
    n = V((0, 1, .10)).normalized(); c = V((0, Y(0, zc, .622), zc)); lathe([(0, .017), (.012, .0155), (.022, .010), (.0285, 0), (.0285, -.010)], n, c, 40, 'light_head', G, 2, name='projector')
    lathe([(.0295, .002), (.0335, .008), (.0375, .007), (.0400, .002), (.0410, -.016)], n, c, 44, 'chrome', 'Fork', 1); lathe([(.0415, -.006), (.0500, .000), (.0510, -.010)], n, c, 44, 'metal_dark', 'Fork', 0)
    for s in BOTH:      # horns: from under the lamp, round it, out to the cheek tip
        H = catmull([V((s * x, Y(x, z, .633), z)) for x, z in ((.012, .7945), (.038, .8025), (.0565, .826), (.0630, .854), (.082, .877), (.108, .889), (.137, .906))], 6)
        sweep(H, lambda i, t: rrect(.0085 * (1 - .75 * t ** 2.5) * min(1, .35 + t * 5), .006, .002, 2), 'light_head', G, 2, up=(0, 1, 0), name='horn')
        [box((.0016, .010, .020), (s * (.082 + .012 * k), Y(.082 + .012 * k, .850 + .006 * k, .614), .852 + .006 * k), (0, s * .5, 0), 'metal_dark', 'Fork', 0, 0) for k in range(4)]
    loft([bow(.634, .935), bow(.641, .90), bow(.645, .70), bow(.647, .25)], 'glass', 'Fork', 1, False, 60, 'lens')
    # thorn-shaped cowl over the lamp with a smoked lip
    fs = Hull([(.440, [(0, 1.052), (.052, 1.046), (.092, 1.014), (.112, .972), (.106, .940)]), (.510, [(0, 1.020), (.050, 1.012), (.094, .984), (.124, .944), (.112, .912)]), (.572, [(0, .978), (.040, .970), (.080, .950), (.134, .926), (.116, .900)]), (.622, [(0, .938), (.026, .934), (.052, .922), (.086, .908), (.082, .898)])], sharp=(3,))
    strip(fs, .478, .620, 0, 3.9, 14, 27, .006, 'paint_primary', 'Fork', name='nose cowl'); strip(fs, .400, .500, 0, 2.2, 10, 22, .003, 'glass', 'Fork', lod=1, off=.002, name='deflector')
    strip(fs, .490, .612, 0, .55, 14, 8, .0006, 'paint_secondary', 'Fork', lod=1, off=.0008, bev=.0006, name='cowl stripe')
    for s in BOTH: plate(fillet([(-.085, -.010), (.040, -.020), (.052, .022), (-.010, .040), (-.085, .034)], .012), .007, YZ(s * .090, .510, .850), [], .002, 1, 'metal_dark', 'Fork', 1, 'lamp arm'); indicator((s * .106, .492, .806), (s, -.10, 0), 'Fork')

def body(g):
    tank = Hull([(-.185, [(0, .838), (.034, .837), (.060, .829), (.080, .813), (.092, .792), (.086, .765), (.078, .745)]), (-.100, [(0, .888), (.040, .887), (.072, .876), (.096, .848), (.116, .816), (.098, .775), (.086, .740)]), (.020, [(0, .962), (.047, .960), (.084, .947), (.118, .910), (.152, .872), (.120, .812), (.104, .750)]),
                 (.140, [(0, 1.002), (.051, 1.000), (.094, .986), (.140, .946), (.189, .902), (.150, .836), (.126, .765)]), (.250, [(0, 1.000), (.049, .998), (.094, .984), (.144, .944), (.199, .900), (.162, .836), (.138, .775)]), (.335, [(0, .974), (.043, .972), (.080, .959), (.126, .924), (.182, .884), (.154, .830), (.136, .785)]), (.385, [(0, .932), (.033, .930), (.060, .920), (.092, .896), (.130, .866), (.118, .826), (.108, .795)])], sharp=(2, 4))
    strip(tank, -.185, .385, 0, 6, 42, 31, .010, 'paint_primary', name='tank').data.set_sharp_from_angle(angle=math.radians(33))
    strip(tank, -.178, .378, 0, lambda y: .55 + .75 * max(0, (y + .18) / .56) ** 1.4, 36, 11, .0010, 'paint_secondary', off=.0014, bev=.0012, name='spine', lod=1)
    strip(tank, -.165, .060, lambda y: 4.12 + .30 * max(0, (y + .05) / .11) ** 2, lambda y: 5.6 - .55 * max(0, (y + .05) / .11) ** 2, 20, 8, .0012, 'rubber', off=.0016, bev=.0012, across=False, name='knee pad', lod=0)
    lathe([(0, .009), (.018, .009), (.034, .008), (.040, .005), (.042, -.006)], (0, -.10, 1), (0, .165, 1.0035), 40, 'metal', 'Body', 1, name='cap'); [bolt((.030 * math.cos(a), .165 + .030 * math.sin(a), 1.0105 + .003 * math.sin(a)), (0, -.10, 1), .0035) for a in np.linspace(0, 2 * PI, 8)[:-1]]
    # two thorns a side: one along the tank shoulder, one curling down past the radiator
    sh = Hull([(-.08, [(.130, .90), (.150, .84), (.148, .74), (.140, .52)]), (.10, [(.176, .92), (.196, .85), (.190, .74), (.180, .52)]), (.26, [(.186, .93), (.212, .85), (.210, .74), (.196, .52)]), (.40, [(.158, .92), (.200, .84), (.206, .74), (.190, .52)]), (.52, [(.108, .90), (.150, .83), (.168, .74), (.158, .52)])], sharp=(1,))
    crease = lambda y, z: .011 * max(0, 1 - abs(z - .846 - .03 * y) / .030)
    panel(sh, fillet([(-.070, .806), (.080, .860), (.300, .892), (.420, .868), (.508, .822), (.420, .802), (.260, .790), (.100, .792)], .010, 4), [fillet([(.300, .842), (.392, .842), (.420, .824), (.330, .816)], .006)], .013, .012, .002, 'paint_primary', name='shroud', lod=2, bump=crease)
    panel(sh, fillet([(.486, .806), (.360, .782), (.190, .772), (.262, .738), (.318, .668), (.322, .560), (.306, .500), (.366, .585), (.424, .690)], .010, 5), [fillet([(.318, .748), (.392, .762), (.420, .744), (.372, .690), (.350, .650), (.352, .700)], .008)], .013, .012, -.004, 'paint_primary', name='shroud low', lod=2, bump=lambda y, z: .012 * max(0, 1 - abs(y - .336 - .42 * (z - .64)) / .040))
    panel(sh, fillet([(.465, .815), (.10, .800), (.150, .755), (.262, .700), (.330, .590), (.400, .700)], .012), [], .018, .004, -.020, 'plastic', name='duct', lod=1)
    for s in BOTH: [bolt((s * (float(sh.side([y], [z])[0]) + .001), y, z), (s, 0, 0), .006) for y, z in ((.030, .826), (.238, .808))]
    decal('SUZHAL', .034, .155, .818, sh, .09, 'plate', off=.0040, bump=crease); [whirl(s, .262, .925, .019, tank, 'metal', (2, 4)) for s in BOTH]
    # black covers between frame and seat
    sc = Hull([(-.34, [(.100, .80), (.118, .72), (.105, .60)]), (-.10, [(.124, .80), (.158, .70), (.156, .58)]), (.06, [(.140, .80), (.160, .72), (.160, .60)])]); panel(sc, fillet([(-.300, .752), (-.120, .752), (.040, .772), (.010, .720), (-.070, .672), (-.170, .622), (-.225, .660)], .016), [fillet([(-.190 + k * .030, .672 + k * .010), (-.176 + k * .030, .676 + k * .010), (-.150 + k * .030, .722 + k * .006), (-.164 + k * .030, .720 + k * .006)], .004) for k in range(4)], .014, .010, .004, 'plastic', name='side cover', lod=1)
    # ---- seat and tail
    seat = [(-.165, [(0, .838), (.040, .837), (.070, .826), (.084, .804), (.080, .775)]), (-.230, [(0, .823), (.056, .824), (.102, .813), (.120, .788), (.112, .758)]), (-.330, [(0, .819), (.074, .821), (.132, .811), (.150, .785), (.138, .752)]), (-.410, [(0, .832), (.078, .834), (.132, .822), (.148, .795), (.136, .762)]), (-.455, [(0, .862), (.070, .862), (.116, .846), (.130, .818), (.120, .785)]), (-.482, [(0, .892), (.056, .890), (.092, .874), (.104, .846), (.098, .812)])]
    pil = [(-.476, [(0, .888), (.050, .886), (.080, .874), (.088, .852), (.082, .825)]), (-.505, [(0, .915), (.062, .913), (.098, .899), (.106, .874), (.098, .842)]), (-.600, [(0, .942), (.056, .941), (.085, .929), (.092, .906), (.084, .872)]), (-.672, [(0, .962), (.036, .961), (.056, .952), (.062, .934), (.056, .905)])]
    seat_hull(seat, -.482, -.165, ny=32); seat_hull(pil, -.672, -.476, ny=20); sH, pH = Hull(seat), Hull(pil)
    for h, ys, vm in ((sH, (-.235, -.300, -.365, -.425), 2.3), (pH, (-.530, -.580, -.630), 2.2)):
        for y in ys: tube([(-p[0], y, p[1] + .0010) for p in h.section(np.array([y]), np.linspace(vm, 0, 9))[0]] + [(p[0], y, p[1] + .0010) for p in h.section(np.array([y]), np.linspace(.3, vm, 8))[0]], .0016, 'seat', 'Body', 0, smooth_path=False, seg=5)
    for h, y0, y1 in ((sH, -.470, -.180), (pH, -.655, -.490)):
        for s in BOTH: tube([(s * (p[0] + .0008), y, p[1]) for y in np.linspace(y0, y1, 18) for p in [h.section(np.array([y]), np.array([2.45]))[0, 0]]], .0015, 'seat', 'Body', 0, smooth_path=False, seg=5)
    tail = Hull([(-.150, [(.092, .800), (.112, .765), (.108, .722), (.092, .670)]), (-.340, [(.134, .800), (.158, .766), (.146, .722), (.110, .680)]), (-.500, [(.104, .880), (.132, .840), (.120, .800), (.085, .755)]), (-.620, [(.076, .940), (.104, .905), (.094, .868), (.064, .825)]), (-.760, [(.030, .995), (.056, .972), (.050, .945), (.030, .915)])], sharp=(1,))
    panel(tail, fillet([(-.150, .764), (-.340, .772), (-.445, .806), (-.500, .856), (-.620, .920), (-.756, .984), (-.752, .956), (-.640, .882), (-.500, .795), (-.370, .726), (-.250, .712)], .014, 5), [fillet([(-.470, .806), (-.560, .858), (-.620, .888), (-.560, .842)], .006)], .010, .012, 0, 'paint_primary', name='tail side', lod=2)
    decal('950', .032, -.310, .744, tail, -.20, 'plate', off=.0018)
    strip(Hull([(-.768, [(0, .988), (.026, .987), (.050, .974), (.054, .962)]), (-.720, [(0, .985), (.036, .984), (.064, .966), (.070, .950)]), (-.665, [(0, .968), (.044, .966), (.080, .942), (.090, .922)])]), -.766, -.668, 0, 3, 14, 16, .008, 'paint_secondary', name='tail cap')
    S = [[V((a, y, z + b)) for a, b in rrect(w, h, .008, 3)] for y, z, w, h in ((-.300, .722, .20, .030), (-.460, .776, .170, .036), (-.620, .862, .125, .040), (-.750, .936, .080, .030))]; loft(S, 'plastic', 'Body', 2, True, 40, 'undertail')
    for s in BOTH: loft([[V((s * x, y + a, z + b)) for a, b in rrect(.018, h, .004, 2)] for x, y, z, h in ((.003, -.765, .940, .016), (.024, -.764, .945, .021), (.050, -.756, .966, .017), (.063, -.740, .981, .007))], 'light_brake', 'LightBrake', 2, True, 40, 'tail lamp')
    for s in BOTH: tube([(s * .032, -.690, .885), (s * .032, -.770, .835), (s * .030, -.835, .740), (s * .028, -.858, .690)], .0085, 'plastic', 'Body', 1); indicator((s * .032, -.792, .806), (s, 0, 0), 'Body', fwd=-1)
    box((.10, .05, .018), (0, -.810, .785), (-.62, 0, 0), 'plastic', 'Body', 1, .005); plate(fillet([(-.050, -.060), (.050, -.060), (.062, .060), (-.062, .060)], .012), .010, ((0, -.853, .700), (1, 0, 0), (0, .33, .94)), [], .003, 1, 'plastic', 'Body', 1, 'hanger plate'); number_plate((0, -.868, .690), (0, -.94, .33), .172, .108, line1='KM 07 S', line2='9501')
    arch('Body', g.yr, g.zr, .3285, .097, 46, 112, 'plastic', .060, taper=(.55, .35), lod=1, name='hugger', pw=2.6)
