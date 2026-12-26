# Part of veh_small.py: an upright five-door family hatchback, 3.60 x 1.55 x 1.55 m.
WY, WZ, WX, WR = (1.16, -1.20), .265, .682, .265
GOAL = {'Body': (38500, 10300, 2900), 'Wheel': (1450, 380, 90)}
HIP = (.345, -.18, .60); HEAD = (HIP[0], HIP[1] - .035, HIP[2] + .655)
AR = .322
def flare(x, y, z):                           # soft bulge round the wheels, a crease along the doors
    o = 0.
    for wy in WY: d = np.hypot(y - wy, z - WZ); o = o + .016 * np.exp(-((d - AR) / .055) ** 2) * (x > .5)
    return o + .007 * np.exp(-((z - .735) / .030) ** 2) * (x > .6) - .006 * np.exp(-((z - .54) / .07) ** 2) * (x > .6) * sm(1.0, .6, np.abs(y + .05))
B = Plan(cv([.20, .32, .50, .66, .80, .95], [.725, .742, .756, .762, .762, .758]), cv([.22, .45, .60, .72, .80, .95], [1.715, 1.745, 1.742, 1.722, 1.700, 1.700]), cv([.22, .5, .8, 1.0], [-1.715, -1.745, -1.735, -1.725]), -.10, 3.9, 5.0, .6, flare)
zs = cv([-1.76, -.5, .75, 1.35, 1.72], [.955, .945, .915, .865, .800]); D = Deck(.7582, 1.700, -1.7265, -.10, 3.9, 5.0, zs, cv([-1.8, 0, .9, 1.72], [.045, .06, .075, .050]), 2.5, lambda x, y: -.010 * np.exp(-((np.abs(x) - .43) / .05) ** 2) * sm(.8, 1.1, y))
V_ = Plan(cv([.88, 1.10, 1.30, 1.47, 1.50], [.735, .700, .655, .608, .598]), cv([.88, 1.10, 1.30, 1.50], [1.065, .800, .560, .320]), cv([.88, 1.05, 1.25, 1.50], [-1.700, -1.672, -1.605, -1.475]), -.25, 4.8, 5.2, 1.1)
ZT = 1.478
RF = Deck(float(V_.W(ZT)), float(V_.F(ZT)), float(V_.R(ZT)), -.25, 4.8, 5.2, cv([-2, 2], [ZT, ZT]), cv([-1.5, -.4, .4], [.055, .072, .055]), 2.6, lambda x, y: .006 * np.cos(np.clip(np.abs(x) / .42, 0, 1) * 4 * PI) * sm(.15, 0, y) * sm(-1.40, -1.2, y) * (LOD == 0))
def vehicle():
    sb, sv = Shell(B, -.45, .6), Shell(V_, -.238, 1.0); ar = [(wy, WZ, AR) for wy in WY]
    # ---- lower body
    top = sb.row(zs); head = front_hole(B, [(.405, .618), (.725, .640), (.735, .735), (.60, .762), (.415, .742)], .030, .05); tail = back_hole(B, [(.590, .640), (.742, .640), (.748, .900), (.640, .905)], .022, .05); gr = front_hole(B, symm([(-.365, .668), (-.350, .738)])[::1], .022)
    door = [[(.735, .925), (.725, .62), (.700, .345), (.655, .312), (-.76, .312), (-.795, .36), (-.815, .46), (-.90, .60), (-1.000, .72), (-1.035, .955)], [(-.258, .945), (-.258, .312)]]
    ln = [x for l in door for x in sb.both(side_line(B, l))]; hood = B.front(dense([(-.595, .800), (-.560, .772), (.560, .772), (.595, .800)], .05, False)); ln.append(hood)
    gate = B.back(dense([(.565, .952), (.560, .56), (.545, .535), (-.545, .535), (-.560, .56), (-.565, .952)], .05, False)); ln.append(gate); cap = side_hole(B, [(-1.42, .72), (-1.27, .72), (-1.27, .87), (-1.42, .87)], .03, .04); ln.append(closed_(sb.left(cap)))
    holes = sb.both(head) + sb.both(tail) + [gr]
    drape(B, sb.outline(.262, top, ar), 'paint', holes, ln, (.11, .055), sym=False, name='body', ref=(0, 0, .6))
    for o in sb.both(head): lamp(B, o, 'light_head', .055, sym=False)
    for o in sb.both(tail): lamp(B, o, 'light_brake', 0, sym=False)
    for s in (1, -1):
        p = B(B.front([(.555, .688)]), -.012)[0]; at = V((p[0] * s, p[1], p[2])); turn([(.050, .008), (.044, .010), (.030, -.022), (.008, -.030), (0, -.030)], (s * .12, 1, 0), at, 'bowl', 26, 1); 
        am = sb.both(front_hole(B, [(.640, .655), (.715, .662), (.722, .725), (.655, .735)], .012, .04))[0 if s > 0 else 1]; drape(B, am, 'light_signal', off=-.004, sym=False, h=(.05, .05), lod=1) if LOD < 2 else None
        for z0, z1, m in ((.655, .712, 'light_signal'),): drape(B, sb.both(back_hole(B, [(.602, z0), (.735, z0), (.735, z1), (.602, z1)], .010, .05))[0 if s > 0 else 1], m, off=.0075, sym=False, h=(.05, .05), lod=1)
        if LOD < 2: drape(B, sb.both(back_hole(B, [(.602, .722), (.738, .722), (.738, .768), (.602, .768)], .010, .05))[0 if s > 0 else 1], 'chrome', off=.0075, sym=False, h=(.05, .05), lod=1)
    # grille: dark mouth, one body-coloured bar with an own plain ring badge
    if LOD < 2:
        grid([[V(p) for p in B(gr * (1, 0) + (0, z), -.05)] for z in (.65, .75)], 'hole', 1, (0, 0, .7), .4)
        for z in (.690, .714): band(B, [(-.022, -.006), (-.004, -.006), (0, 0), (-.004, .006), (-.022, .006)], B.front([(x, z) for x in np.linspace(-.362, .362, q(15, 6))]), 'black' if z > .7 else 'chrome', 1, False, .6)
        p = B(np.array([[0., .703]]), .004)[0]; turn([(.026, -.02), (.028, 0), (.025, .005), (.021, .004), (.018, 0), (0, 0)], (0, 1, 0), V(p), 'chrome', 24, 1)
    else: drape(B, gr * (1.02, 1), 'hole', off=-.004, sym=False, h=(.12, .06))
    # ---- bonnet, wings and the ledge under the windows
    ring = lambda P, s_=1.: D.at(np.stack([P[:, 0], P[:, 1]], -1))
    ft = V_(sv.row(.94)); inn = ft[:, :2] * .985; dl = []
    e = B(B.front([(.595, .8)]))[0]; hl = dense([(e[0], e[1] - .002), (.620, 1.45), (.655, 1.10), (.645, .985)], .06, False); dl = [D.at(hl), D.at(hl * (-1, 1))]
    tp = B(top); drape(D, D.at(tp[:, :2]), 'paint', [D.at(inn)], dl, (.085, .085), sym=False, name='deck', ref=(0, 0, 0))
    if LOD < 2: band(V_, [(.0, -.03), (.022, -.028), (.026, -.006), (.016, .012), (0, .014)], V_.front([(x, .968) for x in np.linspace(-.63, .63, q(19, 7))]), 'black', 1, False, .6)      # scuttle under the wipers
    # ---- glasshouse
    ws = V_.front(dense(round_(symm([(.625, .985), (.548, 1.440)])[::-1], .05), .07 * (1, 1.8, 3.5)[LOD])); f1 = side_hole(V_, [(.735, .975), (.375, 1.385), (.315, 1.415), (-.205, 1.420), (-.205, .975)], .028); f2 = side_hole(V_, [(-.300, .975), (-.300, 1.420), (-.930, 1.412), (-1.045, .985)], .028)
    f3 = side_hole(V_, [(-1.135, .995), (-1.030, 1.395), (-1.270, 1.375), (-1.425, 1.010)], .028); bw = back_hole(V_, symm([(.545, 1.035), (.480, 1.400)])[::-1], .05)
    holes = sv.both(f1) + sv.both(f2) + sv.both(f3) + [ws, bw]; gl = [x for l in ([(-.252, .93), (-.252, 1.447)], [(-1.062, .93), (-.985, 1.30), (-.950, 1.447)], [(.800, .945), (.420, 1.392), (.330, 1.447), (-.950, 1.447)]) for x in sv.both(side_line(V_, l))]
    gl += [V_.back(dense([(.588, .935), (.505, 1.455)], .06, False)), V_.back(dense([(-.588, .935), (-.505, 1.455)], .06, False)), V_.back(dense([(.505, 1.455), (-.505, 1.455)], .06, False))]
    drape(V_, sv.outline(.905, ZT), 'paint', holes, gl, (.10, .06), sym=False, name='house', ref=(0, -.2, 1.1))
    for o in holes: window(V_, o, sym=False, seal=.0065 if o is not ws else .009)
    bl = V_.side(np.stack([np.linspace(.80, -1.47, q(26, 8)), np.full(q(26, 8), .957)], -1)); band(V_, [(0, -.010), (.007, -.008), (.008, .005), (0, .009)], bl, 'black', 1, False, .6); band(V_, [(0, -.010), (.007, -.008), (.008, .005), (0, .009)], sv.left(bl)[::-1], 'black', 1, False, .6)
    if LOD == 0:                              # inner side of doors, pillars and roof
        drape(V_, sv.outline(.905, ZT), 'liner', [np.asarray(o.mean(0) + (o - o.mean(0)) * .99) for o in holes], (), (.16, .10), off=-.030, sym=False, inside=True, den=.35, name='trim', lod=0); 
        c = side_hole(B, [(.76, .36), (.76, .90), (-1.02, .93), (-.80, .36)], .05, .12); drape(B, c, 'card', off=-.055, inside=True, sym=True, h=(.2, .12), den=.4, name='card', lod=0)
    drape(RF, RF.at(V_(sv.row(ZT))[:, :2]), 'paint', (), (), (.11, .11), sym=False, name='roof', ref=(0, 0, 0)); 
    drape(RF, RF.at(V_(sv.row(ZT))[:, :2]), 'liner', (), (), (.25, .25), off=-.028, sym=False, inside=True, den=.3, name='lining', lod=1, ref=(0, 0, 0))
    for s in (1, -1): r = V_.side(np.stack([np.linspace(.26, -1.38, q(20, 6)), np.full(q(20, 6), ZT + .001)], -1)); band(V_, [(-.004, -.004), (.006, -.006), (.008, 0), (.002, .007), (-.008, .010)], r if s > 0 else sv.left(r)[::-1], 'paint', 1, False, .7)
    # ---- arches, bumpers, sills
    for wy in WY: arch(B, wy, WZ, AR)
    for fr, e in ((True, WY[0] + AR + .012), (False, WY[1] - AR - .012)):
        bumper(B, [(.0, .395), (.034, .398), (.044, .415), (.050, .470), (.046, .520), (.030, .546), (-.002, .552)], e, .42, 'paint', fr); bumper(B, [(-.02, .205), (.012, .215), (.030, .245), (.036, .300), (.036, .385), (.034, .398)], e, .42, 'bumper', fr, den=.8)
    if LOD < 2:
        for z in (.285, .315, .345): band(B, [(.030, -.010), (.040, -.010), (.040, .010), (.030, .010)], B.front([(x, z) for x in np.linspace(-.42, .42, q(13, 6))]), 'hole', 1, False, .4)
        for s in (1, -1): p = B(B.front([(.535, .320)]), .034)[0]; turn([(.046, -.006), (.050, .006), (.044, .008), (.030, .010), (0, .013)], (s * .15, 1, 0), V((p[0] * s, p[1] - .008, p[2])), 'chrome', 22, 1)
        r = side_line(B, [(.70, .565), (-.80, .565)], .1); [band(B, [(.0, -.026), (.012, -.022), (.014, 0), (.012, .022), (0, .026)], x, 'bumper', 1, False, .7) for x in (r, sb.left(r)[::-1])]
    for s in (1, -1): box_((.10, 1.66, .075), (s * .690, -.02, .238), 'under', lod=2, bev=.02, den=.4)
    box_((.98, 3.2, .05), (0, 0, .235), 'under', lod=2, bev=.01, den=.2); 
    if LOD < 2: pipe([(-.45, -.9, .25), (-.45, -1.60, .24), (-.45, -1.765, .235)], .021, 'exhaust', 1, seg=10, den=.5); box_((.34, .42, .14), (-.35, -1.42, .27), 'metal_dark', lod=1, bev=.04, den=.3)
    # ---- lids, handles, mirrors, wipers, aerial
    number((0, 1.806, .455), (0, 1, .03), .34, .085); number((0, -1.756, .655), (0, -1, .10), .34, .085); 
    if LOD < 2:
        box_((.44, .035, .030), (0, -1.752, .745), 'chrome', lod=1, bev=.008); box_((.16, .018, .02), (0, -1.752, .722), 'plastic', lod=1, bev=.004)
        for s in (1, -1):
            for y in (-.13, -.90): p = B(B.side([(y, .838)]), .012)[0]; o = box_((.022, .165, .026), (p[0] * s, y, .838), 'black', lod=1, bev=.008, seg=2); drape(B, sb.both(side_hole(B, [(y - .065, .815), (y + .045, .815), (y + .045, .862), (y - .065, .862)], .015, .05))[0 if s > 0 else 1], 'gap', off=.0015, sym=False, h=(.1, .1), lod=0)
        wiper(V_, V_.front([(-.05, .955)])[0], V_.front([(.44, 1.07)])[0]); wiper(V_, V_.front([(-.55, .955)])[0], V_.front([(-.02, 1.12)])[0]); wiper(V_, V_.back([(0., 1.005)])[0], V_.back([(.30, 1.12)])[0])
    mirror_((.800, .635, 1.010), (.690, .665, .985), 1., 'black')
    if LOD == 0: pipe([(.42, .24, 1.535), (.44, .05, 1.72)], .0028, 'black', 0, seg=5)
    # ---- inside
    cabin(.26, 1.02, .905, HIP, -1.42, (0, .29, 1.415))
    driver(HIP, (.150, .42, .295)); wheel(WR, .078, .170, 'cover')
