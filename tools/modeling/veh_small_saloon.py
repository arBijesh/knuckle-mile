# Part of veh_small.py: an old rounded saloon, 4.30 x 1.66 x 1.60 m, as a taxi or a private car.
WY, WZ, WX, WR = (1.30, -1.24), .305, .700, .305
GOAL = {'Body': (36500, 9900, 2650), 'Wheel': (1450, 380, 85), 'Carrier': (1500, 420, 170)}
HIP = (.350, -.16, .64); HEAD = (HIP[0], HIP[1] - .035, HIP[2] + .655)
AR = (.355, .335)
def swell(x, y, z):                           # full wings over the wheels, one pressed line under the windows
    o = 0.
    for wy, a in zip(WY, AR): d = np.hypot(y - wy, z - WZ); o = o + .020 * np.exp(-((d - a) / .060) ** 2) * (x > .4)
    return o + .008 * np.exp(-((z - .835) / .022) ** 2) * (x > .55) - .008 * np.exp(-((z - .60) / .10) ** 2) * (x > .6) * sm(1.0, .6, np.abs(y))
B = Plan(cv([.22, .34, .55, .75, .86, 1.02], [.765, .792, .806, .806, .800, .800]), cv([.24, .45, .62, .75, .84, 1.02], [2.005, 2.055, 2.070, 2.060, 2.035, 2.035]), cv([.24, .45, .65, .80, .84, 1.02], [-2.010, -2.065, -2.075, -2.055, -2.045, -2.045]), -.05, 2.9, 2.8, .6, swell)
zs = cv([-2.06, -1.6, -.9, .2, .95, 1.7, 2.05], [.845, .905, .955, .965, .950, .900, .835])
def lines_(x, y):                             # the bonnet stands up between the wings
    f = sm(.80, 1.10, y); g_ = sm(-1.20, -1.5, y); a = np.abs(x); return -.034 * np.exp(-((a - .53) / .055) ** 2) * f + .030 * np.exp(-(a / .10) ** 2) * f - .012 * np.exp(-((a - .56) / .06) ** 2) * g_
D = Deck(.800, 2.035, -2.045, -.05, 2.9, 2.8, zs, cv([-2.05, -1.3, 0, .9, 1.5, 2.05], [.060, .115, .10, .135, .120, .060]), 2.2, lines_)
V_ = Plan(cv([.90, 1.10, 1.30, 1.47, 1.54], [.722, .694, .645, .590, .566]), cv([.90, 1.10, 1.30, 1.54], [.925, .740, .560, .340]), cv([.90, 1.10, 1.30, 1.54], [-1.330, -1.235, -1.090, -.890]), -.15, 3.3, 2.9, 1.1)
ZT = 1.492
RF = Deck(float(V_.W(ZT)), float(V_.F(ZT)), float(V_.R(ZT)), -.15, 3.3, 2.9, cv([-2, 2], [ZT, ZT]), cv([-1., -.2, .4], [.090, .104, .090]), 2.2)
def vehicle():
    sb, sv = Shell(B, -.45, .6), Shell(V_, -.215, 1.0); ar = [(wy, WZ, a) for wy, a in zip(WY, AR)]; k = (1, 1.8, 3.6)[LOD]
    top = sb.row(zs); oval = lambda a, b: np.stack([a * np.sign(np.cos(t := np.linspace(0, 2 * PI, q(44, 14) + 1)[:-1])) * np.abs(np.cos(t)) ** .55, .600 + b * np.sign(np.sin(t)) * np.abs(np.sin(t)) ** .8], -1); gr = B.front(oval(.375, .098))
    # ---- lower body
    door = [[(.690, .95), (.690, .62), (.665, .345), (.62, .322), (-.760, .322), (-.785, .38), (-.815, .52), (-.900, .66), (-.955, .80), (-.960, .96)], [(-.232, .955), (-.232, .322)]]; ln = [x for l in door for x in sb.both(side_line(B, l))]
    boot = B.back(dense([(.595, .870), (.590, .64), (.560, .585), (-.560, .585), (-.590, .64), (-.595, .870)], .05, False)); ln.append(boot); cap = side_hole(B, [(-1.62, .72), (-1.48, .72), (-1.48, .84), (-1.62, .84)], .05, .04); ln.append(closed_(sb.left(cap)))
    drape(B, sb.outline(.285, top, ar), 'paint', [gr], ln, (.10, .055), sym=False, name='body', ref=(0, 0, .6))
    # ---- round lamps in chrome rims, side lamps below, an oval mouth with bars
    for s in (1, -1):
        p = B(B.front([(.515, .690)]))[0]; c = V((.560 * s, p[1] - .020, .690)); ax = V((s * .06, 1, .02)).normalized(); turn([(.140, -.34), (.126, -.14), (.114, -.03), (.106, .004), (.096, .006)], ax, c, 'paint', 40, 2); turn([(.098, -.04), (.103, .010), (.100, .034), (.091, .040), (.086, .030)], ax, c, 'chrome', 40, 2)
        turn([(.088, .026), (.075, -.008), (.050, -.034), (.012, -.050), (0, -.050)], ax, c, 'bowl', 32, 1); turn([(.087, .030), (.066, .042), (.036, .050), (0, .053)], ax, c, 'light_head', 32, 2)
        p = B(B.front([(.620, .520)]))[0]; c = V((p[0] * s, p[1], p[2])); ax = V((s * .5, 1, 0)).normalized(); turn([(.040, -.02), (.042, .008), (.034, .014)], ax, c, 'chrome', 24, 1); turn([(.035, .010), (.024, .022), (0, .028)], ax, c, 'light_signal', 20, 1)
        for z, m, r in ((.745, 'light_signal', .036), (.655, 'light_brake', .047)):       # tail lamps, one over the other
            p = B(B.back([(.655, z)]))[0]; n = normals(B, B.back([(.655, z)]))[0]; n = V((abs(n[0]) * s, -abs(n[1]), 0)).normalized(); c = V((p[0] * s, p[1], z)); turn([(r + .008, -.03), (r + .010, .010), (r + .002, .018), (r - .003, .012)], n, c, 'chrome', 28, 1); turn([(r - .001, .010), (r * .7, .026), (r * .3, .033), (0, .034)], n, c, m, 26, 2)
    along(B, gr, .011, 'chrome', .004, 2, True, 8, .7, False)
    if LOD < 2:
        grid([[V(p) for p in B(B.front([(x, z) for x in np.linspace(-.38, .38, 11)]), -.05)] for z in (.49, .71)], 'hole', 1, (0, 0, .6), .4)
        for i in range(6): z = .535 + .026 * i; x = .372 * (1 - (abs(z - .600) / .098) ** 2.5) ** (.55 / 2); band(B, [(-.03, -.004), (-.006, -.005), (.0, 0), (-.006, .005), (-.03, .004)], B.front([(a, z) for a in np.linspace(-x, x, q(15, 6))]), 'chrome', 1, False, .5)
        band(B, [(-.028, -.090), (.003, -.090), (.006, 0), (.003, .090), (-.028, .090)], B.front([(-.012, .6), (0, .6), (.012, .6)]), 'chrome', 1, False, .6)
    else: drape(B, gr, 'steel', off=-.004, sym=False, h=(.12, .06))
    # ---- bonnet, boot lid, ledge
    ft = V_(sv.row(.955)); inn = ft[:, :2] * .985; hl = dense([(.0, 1.945), (.25, 1.930), (.42, 1.880), (.50, 1.74), (.555, 1.40), (.600, 1.02), (.585, .955)], .06, False); hl = np.vstack([(hl * (-1, 1))[::-1], hl[1:]]); e = B(boot)[0]
    bl = dense([(e[0], e[1]), (.560, -1.65), (.505, -1.42), (.36, -1.365), (0, -1.375)], .06, False); bl = np.vstack([bl, (bl * (-1, 1))[::-1][1:]])
    drape(D, D.at(B(top)[:, :2]), 'paint', [D.at(inn)], [D.at(hl), D.at(bl)], (.080, .080), sym=False, name='deck', ref=(0, 0, 0))
    if LOD < 2:
        z = lambda x, y, o=0.: V((x, y, float(D.z(np.array([x]), np.array([y]))[0]) + o)); pipe([z(0, y, .004) for y in np.linspace(1.90, 1.02, 9)], .006, 'chrome', 1, n=1, seg=6, den=.6); o = loft([[z(0, y, 0) + V((a, 0, b)) for a, b in ((-w, 0), (-w * .5, h), (w * .5, h), (w, 0))] for y, w, h in ((1.955, .010, .010), (1.925, .018, .034), (1.84, .013, .020), (1.76, .006, .006))], 'chrome', 'Body', 1)
    # ---- glasshouse
    ws = V_.front(dense(round_(symm([(.605, 1.045), (.505, 1.435)])[::-1], .09), .07 * k)); f1 = side_hole(V_, [(.565, 1.000), (.345, 1.345), (.250, 1.405), (-.175, 1.412), (-.175, 1.000)], .045); f2 = side_hole(V_, [(-.280, 1.000), (-.280, 1.410), (-.62, 1.385), (-.860, 1.180), (-.925, 1.010)], .060); bw = back_hole(V_, symm([(.470, 1.085), (.375, 1.360)])[::-1], .10)
    holes = sv.both(f1) + sv.both(f2) + [ws, bw]; gl = [x for l in ([(-.228, .945), (-.228, 1.440)], [(.655, .955), (.390, 1.370), (.270, 1.438), (-.64, 1.418), (-.90, 1.200), (-.985, .955)]) for x in sv.both(side_line(V_, l))]
    drape(V_, sv.outline(.925, ZT), 'paint', holes, gl, (.09, .055), sym=False, name='house', ref=(0, -.2, 1.1))
    for o in holes: window(V_, o, sym=False, seal=.0065 if o is not ws and o is not bw else .012)
    if LOD < 2: [along(V_, o, .0045, 'chrome', .011, 1, True, 6, .6, False) for o in (ws, bw)]
    l0 = B.side(np.stack([np.linspace(1.86, -1.78, q(40, 12)), np.full(q(40, 12), .840)], -1)); [band(B, [(.0, -.008), (.007, -.006), (.008, .004), (0, .008)], x, 'chrome', 1, False, .6) for x in (l0, sb.left(l0)[::-1])]      # bright strip
    if LOD == 0:
        drape(V_, sv.outline(.925, ZT), 'liner', [o.mean(0) + (o - o.mean(0)) * .99 for o in holes], (), (.16, .10), off=-.030, sym=False, inside=True, den=.35, name='trim', lod=0); c = side_hole(B, [(.70, .36), (.70, .93), (-.95, .93), (-.76, .36)], .05, .12); drape(B, c, 'card', off=-.055, inside=True, h=(.2, .12), den=.4, name='card', lod=0)
    rim = RF.at(V_(sv.row(ZT))[:, :2]); drape(RF, rim, 'paint', (), (), (.10, .10), sym=False, name='roof', ref=(0, 0, 0)); drape(RF, rim, 'liner', (), (), (.25, .25), off=-.028, sym=False, inside=True, den=.3, name='lining', lod=1, ref=(0, 0, 0))
    r = V_.side(np.stack([np.linspace(.30, -.92, q(20, 7)), np.full(q(20, 7), ZT - .006)], -1)); [band(V_, [(-.004, -.006), (.012, -.008), (.015, 0), (.012, .003), (.002, -.001), (-.004, .006)], x, 'paint', 1, False, .7) for x in (r, sv.left(r)[::-1])]      # rain gutter
    # ---- arches, chrome bumpers, floor
    for wy, a in zip(WY, AR): arch(B, wy, WZ, a)
    for fr, e in ((True, WY[0] + AR[0] + .03), (False, WY[1] - AR[1] - .03)):
        bumper(B, [(.030, .372), (.058, .376), (.072, .400), (.078, .432), (.072, .464), (.058, .488), (.030, .492)], e, .42, 'chrome', fr, 50, .5); bumper(B, [(-.03, .235), (.002, .250), (.004, .37), (-.01, .39)], e, .42, 'paint', fr, 40, 1., 1, .7)
        for s in (1, -1):                     # upright guards on the bumper
            p = B((B.front if fr else B.back)([(.30, .43)]), .074)[0]; g_ = 1 if fr else -1; o = loft([[V((p[0] * s + a, p[1] + g_ * (b - .012), z)) for a, b in rrect(w, d, .012, q(3, 1))] for z, w, d in ((.352, .030, .026), (.372, .046, .044), (.440, .050, .050), (.505, .044, .040), (.528, .024, .020))], 'chrome', 'Body', 1); o['den'] = .7
    for s in (1, -1): box_((.10, 1.78, .075), (s * .715, .045, .262), 'under', lod=2, bev=.02, den=.4)
    box_((1.00, 3.6, .05), (0, 0, .255), 'under', lod=2, bev=.01, den=.2)
    if LOD < 2: pipe([(-.40, -1.0, .26), (-.42, -1.80, .255), (-.42, -2.02, .250)], .022, 'exhaust', 1, seg=10, den=.5); pipe([(-.60, WY[1], WZ), (.60, WY[1], WZ)], .045, 'metal_dark', 1, seg=8, den=.3); box_((.24, .24, .22), (0, WY[1], WZ), 'metal_dark', lod=1, bev=.05, den=.3)
    # ---- fittings
    pf = B(B.front([(0, .43)]), .08)[0]; pr = B(B.back([(0, .52)]), .0)[0]; number((0, pf[1] + .004, .432), (0, 1, 0), .40, .100); number((0, float(B(B.back([(0, .665)]))[0][1]) - .006, .665), (0, -1, -.02), .40, .100)
    if LOD < 2:
        box_((.20, .040, .030), (0, float(B(B.back([(0, .745)]))[0][1]) - .012, .745), 'chrome', lod=1, bev=.010)
        for s in (1, -1):
            for y in (-.10, -.83): p = B(B.side([(y, .885)]), .030)[0]; pipe([(p[0] * s - s * .034, y + .055, .885), (p[0] * s, y + .045, .886), (p[0] * s, y - .06, .886)], .0085, 'chrome', 1, n=3, seg=8)
        wiper(V_, V_.front([(-.04, .985)])[0], V_.front([(.36, 1.13)])[0]); wiper(V_, V_.front([(-.46, .985)])[0], V_.front([(-.06, 1.15)])[0])
    mirror_((.835, .590, 1.060), (.700, .610, 1.010), .92, 'chrome')
    if LOD == 0: pipe([(.62, .98, 1.00), (.63, .97, 1.62)], .003, 'chrome', 0, seg=5)
    # ---- roof carrier, seen on the taxi only
    CZ = ZT + .135; hz_ = lambda x, y: float(RF.z(np.array([x]), np.array([y]))[0])
    c0 = round_([(.46, .14), (-.46, .14), (-.46, -.78), (.46, -.78)], .06, 4)
    for z, r in ((CZ, .011), (CZ + .075, .010)): pipe([(x, y, z) for x, y in c0], r, 'steel', 2, n=1, seg=8, closed=True, smooth_path=False, g='Carrier')
    for y in np.linspace(.06, -.70, 6): pipe([(-.46, y, CZ), (.46, y, CZ)], .008, 'steel', 1, seg=6, g='Carrier')
    for s in (1, -1):
        for y in (.10, -.32, -.74): pipe([(s * .46, y, CZ + .075), (s * .46, y, CZ), (s * .50, y, hz_(.50, y) - .01)], .009, 'steel', 1, n=1, seg=6, g='Carrier', smooth_path=False)
    # ---- inside
    cabin(.28, .86, .960, HIP, -1.10, (0, .30, 1.415), .64); driver(HIP, (.155, .42, .295), 'khaki'); wheel(WR, .080, .195, 'cap')
