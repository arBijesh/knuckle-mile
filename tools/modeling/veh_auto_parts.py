# ================================================================== the vehicle
def body_front():
    na = q(17, 6); aa = [KE * t for t in np.linspace(0, 1, q(5, 2))[:-1]] + [KE - .0, KE + .035] + list(np.linspace(KE + .035, PI / 2, na + 1)[1:]); aa = [-a for a in aa[:0:-1]] + aa
    ts = np.linspace(0, 1, q(15, 5) + 1); rows = []
    for t in ts:
        row = []
        for a in aa: x0 = cowl(a, .5).x; zb = cbot(x0); row.append(cowl(a, zb + (1.0 - zb) * t))
        rows.append(row)
    grid(rows, 'yellow', th=.012, bev=.003, seg=2, ref=(0, .5, .6))
    # scuttle: rolls from the cowl to the foot of the screen
    rows = []
    for k in range(q(5, 2) + 1):
        t = k / q(5, 2); row = []
        for a in aa: p = cowl(a, 1.0); x = p.x * (.578 / .606); s_ = V((x, scr(x, 1.035) + .012, 1.040)); m_ = p.lerp(s_, t); m_.z += .012 * math.sin(PI * t); row.append(m_)
        rows.append(row)
    grid(rows, 'yellow', th=.006, bev=0, ref=(0, .7, .6))
    # aluminium bead along the belt and a rubber lip round the wheel cut
    for z, r, m in ((.905, .0055, 'chrome'),): pipe([cowl(a, z, .002) for a in np.linspace(-1.50, 1.50, q(40, 10))], r, m, 1, n=1, seg=8)
    pipe([cowl(cowl_a(x, .5), cbot(x), .000) for x in np.linspace(-.44, .44, q(30, 10))], .0085, 'rubber', 1, n=1, seg=8)
    for s in (-1, 1): pipe([cowl(s * PI / 2, z) + V((0, -.004, 0)) for z in np.linspace(.31, .995, q(14, 5))], .011, 'black', 1, n=1, seg=8)
    # slotted band low on the keel
    if LOD < 2:
        for k in range(5):
            z = .665 + .021 * k; pipe([cowl(a, z, .001) for a in np.linspace(-.17, .17, 7)], .0052, 'black', 1, n=1, seg=8)
    # headlamps: own round buckets growing out of the cowl
    for s in (-1, 1):
        c = V((s * .335, 0, .770)); a = cowl_a(c.x, c.z); y = cowl(a, c.z).y; ax = V((s * .05, 1, -.02)).normalized(); c = V((c.x, y + .030, c.z)); R = .076
        turn([(R + .010, -.10), (R + .010, -.012), (R + .006, .004), (R - .004, .006)], ax, c, 'yellow', 40)
        turn([(R + .0065, .002), (R + .008, .010), (R + .005, .017), (R - .004, .018), (R - .007, .012)], ax, c, 'chrome', 40)
        turn([(R - .006, .012), (.060, -.012), (.044, -.030), (.024, -.042), (.012, -.045), (.0, -.045)], ax, c, 'chrome', 32, 2); turn([(0, .0), (.006, -.002), (.009, -.010), (.009, -.044)], ax, c, 'dial', 12, 1)
        turn([(R - .005, .012), (.056, .024), (.034, .032), (.014, .0355), (0, .036)], ax, c, 'light_head', 36)
        # indicator beside it, follows the curve
        a2 = cowl_a(s * .497, .775); n = cowl_n(a2, .775); p = cowl(a2, .775); u = V((0, 0, 1)); r = u.cross(n).normalized(); u = n.cross(r)
        def pad(w, h, d0, d1, rr, m, dome=0., lod=2):
            ol = rrect(w, h, rr, q(4, 1)); L = [[p + r * x * k + u * y_ * k + n * d for x, y_ in ol] for d, k in ((d0, 1), (d1 - .002, 1), (d1, .95)) + (((d1 + dome * .8, .6), (d1 + dome, .2)) if dome else ())]; o = loft(L, m, 'Body', lod, True, 40); o['den'] = .7
        pad(.074, .092, -.03, .012, .020, 'black'); pad(.060, .078, .005, .018, .016, 'light_signal', .006)
    # mudguard, turns with nothing: the front wheel does not steer in traffic
    a = kmparts.arch('Body', WY[0], WZ, .262, .088, -8, 172, 'yellow', drop=.030, n=q(26, 8), k=q(11, 5), lod=2, th=.004, bev=.0012 if LOD == 0 else .0008, taper=(.8, .85)); a['den'] = .8
    pipe([(sx * .084, WY[0] + .238 * math.cos(t), WZ + .238 * math.sin(t)) for sx, t in [(1, t) for t in np.linspace(-.10, 2.95, 14)]], .0045, 'black', 0, n=1, seg=6); pipe([(-.084, WY[0] + .238 * math.cos(t), WZ + .238 * math.sin(t)) for t in np.linspace(-.10, 2.95, 14)], .0045, 'black', 0, n=1, seg=6)

def hdr(x): return .953 - .10 * x * x
def screen_():
    nx, nz = q(16, 6), q(8, 3)
    if LOD < 2:
        rows = [[V((x := sedge(z) * u, scr(x, z), z)) for u in np.linspace(-1, 1, nx + 1)] for z in np.linspace(1.04, ST, nz + 1)]; o = loft(rows, 'glass', 'Body', 1, False, 60, 'screen', False, False); fin(o, solid=False, ref=(0, 0, 1.2))
    P = [V((sedge(1.04) * u, scr(sedge(1.04) * u, 1.04), 1.04)) for u in np.linspace(-1, 1, q(14, 5))]; T = [V((sedge(ST) * u, scr(sedge(ST) * u, ST), ST)) for u in np.linspace(1, -1, q(14, 5))]
    R_ = [V((sedge(z), scr(sedge(z), z), z)) for z in np.linspace(1.04, ST, q(8, 3))[1:-1]]; L_ = [V((-p.x, p.y, p.z)) for p in R_[::-1]]
    pipe(P + R_ + T + L_, .0135, 'black', 2, n=1, seg=12, closed=True)
    ins = lambda p: V((p.x * .972, p.y + .002, p.z + (.013 if p.z < 1.05 else -.013 if p.z > ST - .01 else 0)))
    pipe([ins(p) for p in P + R_ + T + L_], .0062, 'rubber', 0, n=1, seg=8, closed=True)
    # header board above the screen, up to the canvas
    rows = [[] for _ in range(4)]
    for u in np.linspace(-1, 1, (24, 12, 6)[LOD] + 1):
        x = u * .592; zt = max(ST + .008, roof(.94, math.acos(max(-1, min(1, sp(x / rW(.94), 1 / .62))))).z - (.007, 0., .014)[LOD])
        rows[0].append(V((x, scr(x, ST) + .018, ST - .012))); rows[1].append(V((x, hdr(x) - .006, ST - .004))); rows[2].append(V((x, hdr(x), ST + .004))); rows[3].append(V((x, hdr(x) + .010, zt)))
    o = grid(rows, 'yellow', th=.006, bev=0, ref=(0, .3, 1.55), solid=LOD < 2)
    if LOD: o['keep'] = tris([o])
    if LOD < 2:     # wiper with its own motor cap
        b = V((-.10, scr(-.10, 1.05) + .020, 1.052)); e = V((-.30, scr(-.30, 1.33) + .016, 1.335)); turn([(0, .016), (.011, .014), (.013, 0), (.013, -.02)], (0, 1, .27), b, 'black', 14, 1); pipe([b + V((0, .012, 0)), b.lerp(e, .5) + V((0, .010, 0)), e], .0032, 'black', 1, n=3, seg=6)
        pipe([V(((xx := e.x + .02 - d * .55), scr(xx, e.z - .03 + d) + .006, e.z - .03 + d)) for d in np.linspace(-.15, .13, 6)], .0048, 'rubber', 1, n=1, seg=6)

def shell_rear():
    ns = lambda a, b: list(np.linspace(a, b, q(22, 9) + 1)); nc, nr = q(6, 2), q(7, 2); zt = .97; ts = np.linspace(0, 1, q(11, 4) + 1); half = []
    for t in ts:
        r0 = []
        ref = upath(tW(.6), YF, tR(.6), .125, ns, nc, nr)
        for i, (x, y) in enumerate(ref):
            side_ = x > .60; zb = .325 if side_ else .325 + .10 * sm(.62, .50, x)
            d = abs(y - WY[1])
            if side_ and d < .292: zb = max(zb, WZ + math.sqrt(.292 ** 2 - d * d))
            z = zb + (zt - zb) * t; px, py = upath(tW(z), YF, tR(z), .125, ns, nc, nr, .018)[i]; r0.append(V((px, py, z)))
        half.append(r0)
    rows = [r + [V((-p.x, p.y, p.z)) for p in r[-2::-1]] for r in half]; grid(rows, 'yellow', th=.012, bev=.003, seg=2, ref=(0, -.7, .7))
    top = upath(tW(zt), YF, tR(zt), .125, ns, nc, nr, .018); path = [V((x, y, zt)) for x, y in top]; path += [V((-p.x, p.y, p.z)) for p in path[-2::-1]]; pipe(path, .0135, 'black', 2, n=1, seg=10)
    bead = [V((x + .0015 if x > .5 else x, y - .0015, .925)) for x, y in upath(tW(.925), YF, tR(.925), .125, ns, nc, nr, .018)]; pipe(bead + [V((-p.x, p.y, p.z)) for p in bead[-2::-1]], .0052, 'chrome', 1, n=1, seg=8)
    for s in (-1, 1):
        arc = [V((s * (tW(.5) + .001), WY[1] + .292 * math.cos(t), WZ + .292 * math.sin(t))) for t in np.linspace(.42, PI - .42, q(18, 7))]; pipe(arc, .0095, 'black', 2, n=1, seg=8)
        # wheel house, then front edge of the tub closed by a panel facing the door opening
        rows = [[V((s * x, WY[1] + .287 * math.cos(t), WZ + .287 * math.sin(t))) for x in (.44, .54, .632)] for t in np.linspace(.12, PI - .12, q(12, 6))]; o = grid(rows, 'metal_dark', solid=False, ref=(s * .5, WY[1], 2), den=.35); o.data.flip_normals()
        plate(fillet([(s * .44, .345), (s * .634, .345), (s * .634, .965), (s * .56, .965), (s * .44, .72)], .02, q(4, 1)), .012, ((0, YF + .002, 0), (1, 0, 0), (0, 0, 1)), (), .002 if LOD < 2 else .0001, 1 if LOD == 0 else 0, 'yellow', 'Body', 1)['den'] = .7
    # engine lid: a separate panel standing in a dark gap
    f = ((0, -1.303, .59), (-1, 0, 0), (0, 0, 1)); w, h = .70, .34
    def lid(W, H, th, y, m, r=.035, lod=2, bv=.002):
        o = plate(fillet([(-W / 2, -H / 2), (W / 2, -H / 2), (W / 2, H / 2), (-W / 2, H / 2)], r, q(5, 2)), th, ((0, y, .590), (-1, 0, 0), (0, 0, 1)), (), bv if LOD < 2 else .0001, 1 if LOD == 0 else 0, m, 'Body', lod); return o
    lid(w + .014, h + .014, .010, -1.302, 'binding', .040, 1); lid(w, h, .012, -1.3085, 'yellow')
    for k in range(6 if LOD < 2 else 0):        # pressed louvres
        z = .515 + .030 * k
        for sx in (-1, 1): 
            o = loft([[V((sx * .175 + x * c, -1.3125 - y_ * c2, z + zz)) for x in (-.115, .115)] for zz, y_, c, c2 in ((-.007, .0, 1, 1), (-.0065, .010, .985, 1), (.001, .010, .985, 1), (.011, .0, 1, 1))], 'yellow', 'Body', 1, False, 30); fin(o, solid=False, ref=(0, 0, z)); box_((.226, .002, .007), (sx * .175, -1.3150, z - .0085), 'binding', lod=1, bev=0, den=.5)
    if LOD == 0:
        for sx in (-1, 1): turn([(0, .010), (.012, .009), (.015, .005), (.016, 0)], (0, -1, 0), (sx * .31, -1.3145, .725), 'chrome', 16, 0); box_((.022, .006, .005), (sx * .31, -1.326, .725), 'chrome', lod=0, bev=.0015)
        for sx in (-1, 1): pipe([(sx * .24 - .03, -1.318, .421), (sx * .24 + .03, -1.318, .421)], .007, 'black', 0, seg=8)
    # tail lamps: stacked round lenses on an own black carrier
    for s in (-1, 1):
        c = V((s * .468, -1.268, .665)); n = V((s * .10, -1, 0)).normalized(); r = V((0, 0, 1)).cross(n).normalized(); u = V((0, 0, 1))
        o = loft([[c + n * d + r * x * k + u * y_ * k for x, y_ in rrect(.098, .262, .045, q(5, 2))] for d, k in ((-.02, 1), (.040, 1), (.046, .96))], 'black', 'Body', 2); o['den'] = .7
        for zz, m, R in ((.080, 'light_signal', .036), (0, 'light_brake', .038), (-.080, 'glass' if LOD < 2 else 'silver', .032)):
            cc = c + u * zz + n * .046; turn([(R + .004, -.004), (R + .005, .004), (R + .001, .007), (R - .002, .005)], n, cc, 'chrome', 24, 1); 
            if m == 'glass': turn([(R - .001, .004), (.012, -.012), (0, -.013)], n, cc, 'chrome', 20, 1)
            turn([(R - .001, .004), (R * .72, .012), (R * .36, .016), (0, .017)], n, cc, m, 24, 2)
        box_((.055, .006, .022), (s * .40, -1.315, .445), 'light_brake', lod=2, bev=.003)
    # bumper bar and brackets
    pipe([(-.585, -1.225, .400), (-.560, -1.325, .400), (-.50, -1.352, .400), (.50, -1.352, .400), (.560, -1.325, .400), (.585, -1.225, .400)], .019, 'black', 2, n=5, seg=12)
    for s in (-1, 1): box_((.045, .11, .010), (s * .33, -1.295, .400), 'black', lod=1); 
    # mudflaps
    for s in (-1, 1): box_((.215, .007, .25), (s * .555, -1.250, .285), 'rubber', (math.radians(-4), 0, 0), 1, .002, 1, .6)

    if LOD < 2: turn([(0, .007), (.018, .006), (.020, .001), (.020, -.004)], (-1, 0, 0), (-tW(.80) - .001, -1.045, .80), 'chrome', 16, 1)

def canopy():
    ys = [.968] + list(np.linspace(.945, -1.10, q(44, 13) + 1 if LOD < 2 else 6)); nb = q(26, 10) if LOD < 2 else 8; nk = (7, 4, 2)[LOD]; bb = np.linspace(0, PI, nb + 1); rows = []
    for y in ys:
        r = [roof(y, b) for b in bb]; d = .036; rows.append([V((r[0].x + .003, y, r[0].z - d))] + ([V((r[0].x + .003, y, r[0].z - d * .5))] if LOD < 2 else []) + r + ([V((r[-1].x - .003, y, r[-1].z - d * .5))] if LOD < 2 else []) + [V((r[-1].x - .003, y, r[-1].z - d))])
    y0 = ys[-1]; base = rows[-1]
    for k in range(1, nk + 1):
        t = PI / 2 * k / nk; row = []
        for p in base: zz = rE(y0) - .036; w = .125 * math.sin(t); kx = 1 - .055 * (1 - math.cos(t)); row.append(V((p.x * kx, y0 - w * (1 - .12 * (p.x / .63) ** 2), zz + (p.z - zz) * (max(math.cos(t), 0) ** .8))))
        rows.append(row)
    o = grid(rows, 'canvas', th=.006, bev=0, ref=(0, -.05, 1.0), solid=LOD == 2)
    if LOD == 2: o['keep'] = tris([o])
    # inner lining follows .012 below
    if LOD < 2:
        g_ = .010 if LOD == 0 else .024; lin = []
        for y in np.linspace(.965, -1.10, 10 if LOD == 0 else 7):       # each row also hangs down inside the hem
            r = [roof(y, b, -g_) for b in np.linspace(0, PI, 13 if LOD == 0 else 11)]; lin.append([V((r[0].x - .004, y, rE(y) - .040))] + r + [V((r[-1].x + .004, y, rE(y) - .040))])
        base = lin[-1]; zz = rE(y0) - .040
        for k in range(1, nk + 1):                                      # and carries on through the rounded back, down behind the curtain top
            t = PI / 2 * k / nk; lin.append([V((p.x * (1 - .055 * (1 - math.cos(t))), y0 - (.125 - g_) * math.sin(t) * (1 - .12 * (p.x / .63) ** 2), zz + (p.z - zz) * max(math.cos(t), 0) ** .8)) for p in base])
        o = grid(lin, 'liner', 1, solid=False, ref=(0, 0, 9), den=.35); me = o.data; o['keep'] = tris([o]) * .9
        if sum((p.center - V((0, -.1, 1.45))).dot(p.normal) * p.area for p in me.polygons) > 0: me.flip_normals()
    # piping at the hem, seams over the bows, bows inside
    hem = [roof(y, 0) + V((.004 if LOD == 0 else .009, 0, -.036)) for y in np.linspace(.965, -1.10, q(20, 5))]; back = [p + V((0, -.003, 0)) for p in rows[-1][3:-3:3]]; pipe(hem + back + [V((-p.x, p.y, p.z)) for p in hem[::-1]], .0055, 'piping', 1, n=1, seg=6)
    pipe([roof(.968, b) + V((0, .002, -.002)) for b in np.linspace(0, PI, q(22, 9))], .0095, 'binding', 1, n=1, seg=8)['keep'] = 120 if LOD else 0
    for y in BOWS[1:]:
        pipe([roof(y, b, .0015) for b in np.linspace(0, PI, q(22, 9))], .0045, 'binding', 0, n=1, seg=6); pipe([V((p.x * .965, p.y, p.z - .024)) for p in (roof(y, b) for b in np.linspace(0, PI, 15))], .0105, 'black', 1, n=1, seg=8, den=.5)
    # wrap round the passengers: quarters and back in one cloth, standing inside the tub rail
    z0, z1 = .975, 1.535; nt, nf, nc, nr = (q(17, 5), q(16, 5), q(6, 2), q(15, 4)) if LOD < 2 else (2, 2, 2, 1); half = []
    for t in np.linspace(0, 1, nt + 1):
        z = z0 + (z1 - z0) * t; W = .628 + (.622 - .628) * t; yr = -1.238 + (.020) * t; yf = -.60 - .12 * sm(.15, 1, t) + .12 * (1 - sm(0, .35, t)) ; ns = lambda a, b: list(np.linspace(a, b, nf + 1)); P = upath(W, yf, yr, .115, ns, nc, nr, .008); row = []
        for x, y in P: w = .0055 * math.sin(y * 31 + z * 9 + 1.3) * math.sin(PI * t) + .004 * math.sin(z * 24 - y * 12) * math.sin(PI * t); row.append(V((x - w if x > .55 else x, y + w * .7 * (x <= .55), z)))
        half.append(row)
    rows = [r + [V((-p.x, p.y, p.z)) for p in r[-2::-1]] for r in half]; o = loft(rows, 'canvas', 'Body', 2, False, 50, 'wrap', False, False)
    wx, wz0, wz1 = .335, 1.13, 1.385; bm = bmesh.new(); bm.from_mesh(o.data)
    if LOD < 2: bmesh.ops.delete(bm, geom=[f for f in bm.faces if abs((c := f.calc_center_median()).x) < wx and wz0 < c.z < wz1 and c.y < -1.1], context='FACES')
    bm.to_mesh(o.data); bm.free(); fin(o, .005, 0, (0, -.6, 1.2)); o['keep'] = tris([o]) if LOD == 2 else 0; yb = lambda z, x=0: -1.238 + .02 * (z - z0) / (z1 - z0) - .008 * (1 - (x / .62) ** 2)
    if LOD < 2:     # clear window with a sewn frame
        fr = fillet([(-wx - .045, wz0 - .045), (wx + .045, wz0 - .045), (wx + .045, wz1 + .045), (-wx - .045, wz1 + .045)], .07, 5); ho = fillet([(-wx + .015, wz0 + .015), (wx - .015, wz0 + .015), (wx - .015, wz1 - .015), (-wx + .015, wz1 - .015)], .05, 5)
        for dy, m in ((-.009, 'binding'), (.012, 'binding')): plate([(-x, z) for x, z in fr], .005, ((0, yb(1.26) + dy, 0), (-1, 0, 0), (0, 0, 1)), [[(-x, z) for x, z in ho]], .0015, 1 if LOD == 0 else 0, m, 'Body', 1)
        rows = [[V((x, yb(1.26) - .003 + .004 * math.sin(x * 14 + z * 20), z)) for x in np.linspace(-wx, wx, q(10))] for z in np.linspace(wz0, wz1, q(5))]; o = loft(rows, 'glass', 'Body', 1, False, 60, 'rear window', False, False); fin(o, solid=False, ref=(0, 0, 1.2))
    else: box_((.60, .006, .19), (0, yb(1.26) - .008, 1.26), 'binding', bev=0)
    if LOD == 0:    # turn-buttons round the foot of the cloth
        for s in (-1, 1):
            for y in (-.62, -.82, -1.02): turn([(0, .008), (.006, .007), (.008, .002), (.008, -.002)], (s, 0, 0), (s * .6295, y, 1.006), 'chrome', 10, 0)
        for x in np.linspace(-.42, .42, 5): turn([(0, .008), (.006, .007), (.008, .002), (.008, -.002)], (0, -1, 0), (x, yb(1.0, x) - .002, 1.006), 'chrome', 10, 0)
    # rolled rain curtains tied under the hem on both sides
    for s in (-1, 1):
        pts = [V((s * .592, y, 1.532 - .010 * math.sin((y + .5) * 5.5) ** 2)) for y in np.linspace(.66, -.62, q(18, 5))]; o = tube(pts, lambda t: .021 + .003 * math.sin(t * 41) , 'canvas', 'Body', 1, n=1, seg=q(12, 6)); o['den'] = .7
        for y in (.42, .02, -.36): 
            if LOD == 0: tube([V((s * .592, y, 1.527)) + V((0, .010 * math.sin(2 * t), 0)) + V((math.cos(t), 0, math.sin(t))) * .026 for t in np.linspace(0, 2 * PI, 13)], .004, 'piping', 'Body', 0, n=1, seg=6); 
    # posts
    for s in (-1, 1):
        pipe([(s * .600, -.010, .36), (s * .604, -.010, .9), (s * .606, -.010, 1.565)], .0145, 'black', 2, n=3, seg=12)
        pipe([(s * .612, YF - .03, .95), (s * .612, YF - .045, 1.3), (s * .612, YF - .06, 1.56)], .0125, 'black', 2, n=3, seg=10)
        pipe([(s * .575, .80, 1.578), (s * .606, .4, 1.560), (s * .612, -.4, 1.555), (s * .604, -1.12, 1.535)], .0115, 'black', 1, n=4, seg=8, den=.5)
    for z in (.60, .77): pipe([(.604, -.010, z), (.612, YF, z)], .011, 'black', 2, seg=10)          # the traffic side stays barred
    pipe([(-.604, -.010, 1.02), (0, .005, 1.045), (.604, -.010, 1.02)], .0135, 'chrome', 2, n=6, seg=10); pipe([(-.604, -.010, .80), (.604, -.010, .80)], .010, 'black', 1, seg=8)

def cabin():
    box_((1.12, 1.42, .022), (0, -.15, .345), 'black', lod=2, den=.4); box_((.90, .26, .018), (0, .685, .345), 'black', lod=1, den=.4); box_((1.08, .94, .006), (0, .06, .360), 'mat', lod=1, bev=.002, den=.6)
    for s in (-1, 1):        # sills with a rubber tread
        ol = fillet([(.0, .0), (.062, .0), (.070, .02), (.070, .075), (.055, .092), (0, .092)], .010, q(3, 1)); P = [V((s * x_, y, .283)) for x_, y in ((.500, .615), (.545, .50), (.566, .36), (.566, YF - .02))]; o = loft([[p + V((s * a, 0, b)) for a, b in ol] for p in P], 'yellow', 'Body', 2); 
        box_((.050, .80, .006), (s * .602, -.03, .3765), 'rubber', lod=1, bev=.002, den=.7)
    # driver seat
    box_((.50, .30, .220), (0, .165, .470), 'black', lod=2, bev=.010, den=.5); cushion(.54, .37, .085, (0, .165, .580), Rx(3), 5); cushion(.46, .24, .060, (0, -.005, .875), Rx(83), 5)
    for s in (-1, 1): pipe([(s * .17, -.015, .62), (s * .17, -.030, .90)], .010, 'black', 1, seg=8)
    # passenger bench and back
    box_((1.16, .42, .30), (0, -.735, .50), 'black', lod=2, bev=.010, den=.45); cushion(1.17, .49, .110, (0, -.715, .650), Rx(4), 9); cushion(1.17, .44, .090, (0, -.985, .935), Rx(80), 9)
    pipe([(-.57, -.475, .755), (.57, -.475, .755)], .006, 'piping', 0, seg=6)
    # dash with a tray, round clock and a fare meter with a dark window
    if LOD < 2:
        rows = [[V((x, scr(x, 1.04) - d + .06 * (x / .55) ** 2 * (d > .1), z)) for x in np.linspace(-.555, .555, q(14, 6))] for d, z in ((.018, 1.035), (.10, 1.030), (.155, 1.012), (.165, .985), (.150, .90), (.10, .86))]; grid(rows, 'plastic', 1, th=.004, bev=0, ref=(0, 1.2, .8), den=.7)
        c = V((0, .845, 1.045)); ax = V((0, -1, .55)).normalized(); turn([(.040, -.06), (.058, -.03), (.063, .008), (.057, .012), (.054, .004)], ax, c, 'plastic', 28, 1); turn([(.055, .003), (0, .003)], ax, c, 'dial', 24, 1); u, w, a = basis(ax); pipe([c + a * .006, c + a * .006 + (u * .6 + w * .7).normalized() * .042], .0014, 'light_signal' if LOD < 2 else 'plastic', 0, seg=5)
        box_((.135, .075, .085), (-.335, .835, 1.055), 'metal_dark', (math.radians(-14), 0, math.radians(-10)), 1, .008); box_((.095, .004, .034), (-.341, .795, 1.070), 'mirror', (math.radians(-14), 0, math.radians(-10)), 0, .001); 
        for k in range(3): turn([(0, .009), (.007, .008), (.008, 0)], (0, -1, .1), (.20 + .035 * k, .817, .985), ('black', 'chrome', 'black')[k], 10, 0)
        box_((.90, .012, .34), (0, .90, .70), 'black', lod=1, den=.4)       # inner bulkhead behind the cowl
    # column and handlebar: twist throttle and brake lever on the right, clutch and gears on the left
    pipe([(0, .990, .43), (0, .850, .78), (0, .745, 1.0)], .024, 'black', 1, n=3, seg=14); turn([(.030, -.05), (.036, -.03), (.036, .03), (.024, .05)], (0, -.23, 1), (0, .760, .965), 'plastic', 20, 1)
    pipe([(-.150, .700, 1.000), (-.09, .735, 1.012), (0, .745, 1.016), (.09, .735, 1.012), (.150, .700, 1.000)], .011, 'chrome', 1, n=5, seg=10)
    for s in (-1, 1):
        d = V((s, -.30, -.04)).normalized(); p0 = V((s * .150, .700, 1.000))
        if LOD == 0:
            n0 = len(parts); kmparts.grip_set(p0, d, s, 'Body', .15, end=False, master=False, L=.125)
            for o in parts[n0:]:
                o['den'] = .6
                if tris([o]) > 260: decimate([o], 260)
        else: pipe([p0 - d * .03, p0 + d * .12], .017, 'rubber', 2, seg=8)
    # pedal on the right, door handle rail, mirrors
    pipe([(.20, .80, .37), (.20, .765, .46)], .008, 'black', 1, seg=8); box_((.065, .012, .050), (.20, .757, .470), 'rubber', (math.radians(30), 0, 0), 1, .004)
    for s in (-1, 1):
        at = V((s * .705, .880, 1.235)); base = V((s * sedge(1.16), scr(sedge(1.16), 1.16), 1.16)); n = V((-s * .30, -1, .04)).normalized(); r = V((1, 0, 0)); r = (r - n * r.dot(n)).normalized(); u = r.cross(n); u = u if u.z > 0 else -u; ol = rrect(.100, .150, .030, q(4, 1))
        o = loft([[at + r * x * k + u * y_ * k + n * d for x, y_ in ol] for d, k in ((0, 1), (-.010, 1.02), (-.024, .92), (-.033, .60))], 'black', 'Body', 1); o = loft([[at + r * x * .93 + u * y_ * .93 + n * d for x, y_ in ol] for d in (-.001, .0015)], 'mirror', 'Body', 1)
        pipe([base, base + V((s * .06, .02, .03)), at - n * .028], .0062, 'black', 1, n=4, seg=8)
    pipe([(-.06, .905, 1.575), (0, .86, 1.560)], .004, 'black', 0, seg=6) if LOD == 0 else None
    if LOD == 0: box_((.15, .012, .045), (0, .850, 1.545), 'black', None, 0, .005); box_((.136, .003, .034), (0, .843, 1.545), 'mirror', None, 0, .001)

def running():
    # trailing link, spring and damper of the front wheel (left side), stub axle
    pipe([(0, .985, .44), (-.055, .960, .40), (-.105, .930, .30), (-.105, .935, .235)], .020, 'metal_dark', 1, n=4, seg=10, den=.6); o = loft([[V((-.098 + a, y, z + b)) for a, b in rrect(.028, h, .008, q(2, 1))] for y, z, h in ((.900, .225, .060), (.96, .212, .044), (1.05, .205, .058))], 'metal_dark', 'Body', 1)
    if LOD == 0: spring((-.105, 1.010, .235), (-.085, .985, .430), .026, .0055, 5, 'metal_dark', 'Body', 0, 5, 10); pipe([(-.105, 1.010, .225), (-.085, .985, .44)], .013, 'metal', 0, seg=8)
    pipe([(-.11, WY[0], WZ), (.055, WY[0], WZ)], .011, 'metal', 1, seg=8)
    # chassis rails, axle carriers, engine with fins, silencer
    for s in (-1, 1): box_((.045, 1.75, .055), (s * .27, -.32, .305), 'black', lod=1, bev=.004, den=.35); o = loft([[V((s * x, y, z + b)) + V((a, 0, 0)) for a, b in rrect(w, h, .01, q(2, 1))] for x, y, z, w, h in ((.36, -.55, .30, .09, .05), (.42, -.80, .235, .075, .06), (.46, WY[1], WZ, .06, .09))], 'metal_dark', 'Body', 1); o['den'] = .35; pipe([(s * .12, WY[1] - .02, .23), (s * .52, WY[1], WZ)], .015, 'metal_dark', 1, seg=8, den=.4)
    for s in (-1, 1): turn([(0, -.02), (.085, -.018), (.090, -.012), (.090, .008), (0, .01)], (s, 0, 0), (s * .508, WY[1], WZ), 'metal_dark', 24, 1, .4)
    box_((.40, .30, .20), (-.02, -1.06, .300), 'metal_dark', lod=1, bev=.018, den=.45)
    if LOD == 0:
        for k in range(7): box_((.17, .19, .005), (-.08, -1.075, .395 + .014 * k), 'metal_dark', lod=0, bev=0, den=.3)
        for k in range(6): turn([(0, 0), (.007, .0), (.007, .006), (0, .006)], (0, -1, 0), (-.18 + .065 * k, -1.2095, .245 + .02 * (k % 2)), 'metal', 6, 0)
    turn([(0, -.17), (.050, -.165), (.062, -.15), (.064, 0), (.062, .15), (.050, .165), (0, .17)], (1, 0, 0), (.20, -1.200, .275), 'exhaust', 24, 1); pipe([(.33, -1.205, .262), (.375, -1.235, .255), (.385, -1.330, .243)], .016, 'exhaust', 1, n=4, seg=12); pipe([(.06, -1.10, .28), (.02, -1.19, .275), (.05, -1.20, .275)], .015, 'exhaust', 1, n=3, seg=8)
    if LOD == 0: turn([(.0155, 0), (.0125, 0), (.0125, -.05)], (0, -1, -.12), (.385, -1.331, .243), 'binding', 12, 0)

def signs():
    panel_('Sign_Front', lambda u, v: V((x := .42 - .84 * u, hdr(x) + .0035 + .010 * v, ST + .008 + .092 * v)), 16, 1)
    panel_('Sign_Rear', lambda u, v: V((-.34 + .68 * u, tub_rear(-.34 + .68 * u, .795 + .105 * v) - .003, .795 + .105 * v)), 12, 2)
    for s, n in ((1, 'R'), (-1, 'L')):
        y0, y1 = -.470, -.90; g = lambda u: (y1 + (y0 - y1) * u) if s > 0 else (y0 + (y1 - y0) * u); panel_('Sign_Side_' + n, lambda u, v: V((s * (tW(z := .735 + .158 * v) + .0025), y_ := g(u) , z)), 6, 3)
        a0, a1 = 1.02, 1.36; g2 = lambda u: s * (a0 + (a1 - a0) * (u if s < 0 else u)) if s > 0 else -(a1 + (a0 - a1) * u)
        panel_('Sign_Cowl_' + n, (lambda u, v: cowl(a1 + (a0 - a1) * (1 - u) if False else (a1 - (a1 - a0) * u), .465 + .165 * v, .0025)) if s > 0 else (lambda u, v: cowl(-(a0 + (a1 - a0) * u), .465 + .165 * v, .0025)), 5, 3)
        panel_('Sign_Flap_' + n, lambda u, v: V((s * .555 - .085 + .17 * u, -1.2560 + .0105 * (v - .5) * -1 * -1, .215 + .132 * v)), 1, 1)
    for nm, (c, n, w, h) in {'Plate_Rear': (V((0, -1.374, .452)), V((0, -1, .10)), .24, .12), 'Plate_Front': (V((0, 1.249, .600)), V((0, 1, .02)), .20, .10)}.items():
        n = n.normalized(); r = V((0, 0, 1)).cross(n).normalized(); u = n.cross(r); o = plate(fillet([(-w / 2, -h / 2), (w / 2, -h / 2), (w / 2, h / 2), (-w / 2, h / 2)], .010, q(3, 1)), .004, (c, r, u), (), .001 if LOD < 2 else .0001, 0, 'black', 'Body', 1); panel_(nm, lambda a, b: c + n * .0026 + r * w * (a - .5) * .965 + u * h * (b - .5) * .94, 1, 1)
        if LOD == 0:
            for k in (-1, 1): bolt(c + n * .0026 + r * k * w * .40 + u * h * .36, n, .004, 'Body', 'metal')
    if LOD < 2: box_((.09, .030, .022), (0, -1.352, .528), 'black', None, 1, .006); 

def wheel():
    y, z = WY[0], WZ; n = q(64, 14); w = .052; rim = .104
    p = [(rim - .002, w * .72), (rim + .010, w * .80), (rim + .035, w * .98), (rim + .062, w), (.180, w * .93), (.194, w * .82), (.2015, w * .60), (.2045, w * .30), (R0, 0)]
    if LOD: p = [p[0], p[2], p[4], p[6], p[8]] if LOD == 1 else [p[0], p[3], p[6]]
    prof = p + [(r, -x) for r, x in (p[-2::-1] if LOD < 2 else p[::-1])]; o = lathe(prof, (1, 0, 0), (0, y, z), n, 'tyre', 'Wheel_F', 2, smooth=60); o['den'] = 1.
    # pressed steel rim, dished to the right, four oval holes painted dark, hub cap and nuts
    rm = [(rim - .001, .041), (rim + .006, .045), (rim + .004, .041), (rim - .010, .036), (.080, .030), (.074, .010), (.062, .002), (.050, .006), (.036, .018), (.034, .018)]; rl = [(rim - .001, -.041), (rim + .006, -.045), (rim + .004, -.041), (rim - .010, -.036), (.080, -.030), (.074, .002), (.062, -.006), (.0, -.006)]
    if LOD == 2: rm = [rm[0], rm[4], rm[6], rm[8]]; rl = [rl[0], rl[4], rl[7]]
    for pr, sgn in ((rm, 1), (rl, -1)):
        o = lathe(pr, (1, 0, 0), (0, y, z), q(36, 10), 'silver', 'Wheel_F', 2); m_ = o.data; o['den'] = .8
        if sum(k.normal.x * k.area for k in m_.polygons) * sgn < 0: m_.flip_normals()
    if LOD < 2:
        turn([(.036, .010), (.036, .034), (.030, .040), (.012, .043), (0, .043)], (1, 0, 0), (0, y, z), 'metal_dark', 24, 1, 1., 'Wheel_F')
        for k in range(8 if LOD == 0 else 4): a = 2 * PI * k / (8 if LOD == 0 else 4) + .2; c = V((.0085, y + .0635 * math.cos(a), z + .0635 * math.sin(a))); turn([(.0095, -.004), (.0095, .0015), (0, .0015)], (1, 0, 0), c + V((-.0045, 0, 0)), 'binding', 12, 1, .8, 'Wheel_F')
    if LOD == 0:
        for k in range(4): a = PI / 2 * k; turn([(.0075, -.004), (.0075, .007), (.005, .010), (.0045, .016), (0, .016)], (1, 0, 0), (.012, y + .046 * math.cos(a), z + .046 * math.sin(a)), 'metal', 6, 0, .8, 'Wheel_F')
        pipe_ = tube([(.036, y + .092, z), (.052, y + .082, z)], .0035, 'rubber', 'Wheel_F', 0, n=1, seg=6)

# ================================================================== driver: blended volumes turned into one skin per garment
def capsule(P, a, b, ra, rb):
    a, b = np.array(a, float), np.array(b, float); ab = b - a; t = np.clip(((P - a) @ ab) / (ab @ ab), 0, 1); return np.linalg.norm(P - a - t[..., None] * ab, axis=-1) - (ra + (rb - ra) * t)
def ell(P, c, r): r = np.array(r, float); k = np.linalg.norm((P - np.array(c)) / r, axis=-1); return (k - 1) * r.min() * (.6 + .4 * np.minimum(k, 1))
def blend(ds, k):
    d = ds[0]
    for e in ds[1:]: h = np.clip(.5 + .5 * (e - d) / k, 0, 1); d = e * (1 - h) + d * h - k * h * (1 - h)
    return d
def surf(f, lo, hi, vox, m, target, den=.8, cut=None):
    import openvdb as vdb
    n = np.ceil((np.array(hi) - np.array(lo)) / vox).astype(int) + 1; ax = [lo[i] + vox * np.arange(n[i]) for i in range(3)]; P = np.stack(np.meshgrid(*ax, indexing='ij'), -1); d = f(P)
    gr = vdb.FloatGrid(1.0); gr.copyFromArray(d.astype(np.float32)); pts, tri, quad = gr.convertToPolygons(0., 0.); pts = pts * vox + np.array(lo); fs = [tuple(t) for t in tri] + [tuple(t) for t in quad]
    o = obj('driver', pts, fs, m, 'Body', 2, None, 60); o['den'] = den; o['keep'] = target * (.95 if den > 1 else .6) * (1, .12, .02)[LOD]; decimate([o], int(target * (1, .30, .085)[LOD])); o.data.shade_smooth(); return o
def driver():
    DZ = .050; BR = lambda s: dict(sh=(s * .180, .145, 1.205), el=(s * .300, .330, 1.015))
    BO = lambda s: dict(sh=(s * .180, .145, 1.205 - DZ), el=(s * .300, .330, 1.015 - DZ), wr=(s * .243, .585, 1.022), hi=(s * .085, .185, .785 - DZ), kn=(s * .165, .575, .775), an=(s * (.17 if s > 0 else .15), .645, .455))
    v = .010 if LOD < 2 else .016
    def shirt(P):
        P = P + np.array((0, 0, DZ)); BO = BR
        d = [ell(P, (0, .165, .845), (.170, .140, .115)), ell(P, (0, .176, .955), (.152, .122, .130)), ell(P, (0, .155, 1.10), (.172, .122, .165)), capsule(P, (-.135, .145, 1.205), (.135, .145, 1.205), .062, .062), capsule(P, (0, .15, 1.22), (0, .157, 1.283), .062, .054)]
        for s in (-1, 1): b = BO(s); e = np.array(b['sh']) + (np.array(b['el']) - np.array(b['sh'])) * .80; d.append(capsule(P, b['sh'], e, .064, .056))
        d = blend(d, .035); cut = -np.inf
        for s in (-1, 1): b = BO(s); a = np.array(b['sh']); ax = np.array(b['el']) - a; L = np.linalg.norm(ax); ax /= L; pl = (P - a) @ ax - L * .78; near = np.linalg.norm(P - np.array(b['el']), axis=-1) < .12; d = np.where(near, np.maximum(d, pl), d)
        return np.maximum(d, P[..., 2] - 1.292) + .003 * np.sin(P[..., 2] * 70 + 9 * P[..., 0]) * np.clip((1.05 - P[..., 2]) / .1, 0, 1)
    def pants(P):
        d = [ell(P, (0, .165, .805 - DZ), (.172, .145, .098))]
        for s in (-1, 1): b = BO(s); a2 = np.array(b['an']); d += [capsule(P, b['hi'], b['kn'], .088, .066), capsule(P, b['kn'], a2, .066, .062)]
        d = blend(d, .03); return np.maximum(d, .462 - P[..., 2])
    def limbs(P):
        d = []
        for s in (-1, 1):
            b = BO(s); g = np.array((s * .232, .668, .997)); d += [capsule(P, np.array(b['sh']) * .4 + np.array(b['el']) * .6, b['el'], .046, .041), capsule(P, b['el'], b['wr'], .041, .027), ell(P, g, (.047, .036, .034)), capsule(P, b['wr'], g, .027, .030)]
            for k in range(4): x = s * (.200 + .021 * k); y = .693 - .0062 * k; d.append(capsule(P, (x, y, 1.022), (x, y + .004, .985), .0115, .0105))
            d.append(capsule(P, (s * .205, .655, .985), (s * .190, .690, .975), .012, .010))
        r = d[0]
        for s in (0, 1): pass
        A_ = blend(d[:4], .018); 
        n = len(d) // 2; L_ = np.minimum(np.minimum.reduce([blend(d[:4], .018)] + d[4:n]), np.minimum.reduce([blend(d[n:n + 4], .018)] + d[n + 4:])); return L_
    H = np.array((0, .172, 1.470))
    def head(P):
        P = P + np.array((0, 0, DZ + .030))
        X = np.abs(P[..., 0]); Q_ = np.stack([X, P[..., 1], P[..., 2]], -1); h = lambda x, y, z: (x, .172 + y, 1.470 + z)
        d = blend([ell(P, h(0, -.012, .022), (.076, .094, .092)), ell(P, h(0, .034, -.030), (.060, .062, .074)), ell(P, h(0, .062, -.080), (.034, .030, .026)), ell(Q_, h(.040, .056, -.022), (.026, .024, .024))], .028)
        d = blend([d, ell(P, h(0, .083, .034), (.054, .012, .011))], .014); d = blend([d, capsule(P, h(0, .092, .020), h(0, .112, -.016), .0085, .0125), ell(Q_, h(.012, .099, -.022), (.010, .010, .008))], .010)
        eye = ell(Q_, h(.031, .098, .018), (.020, .016, .011)); d = -blend([-d, eye + .0], .008); d = blend([d, ell(Q_, h(.031, .076, .018), (.0165, .0145, .012))], .003)
        d = blend([d, ell(P, h(0, .092, -.051), (.024, .009, .0065)), ell(P, h(0, .090, -.061), (.020, .010, .007))], .006); d = blend([d, ell(Q_, h(.078, -.008, .002), (.010, .020, .032))], .006); return blend([d, capsule(P, (0, .146, 1.24), (0, .160, 1.40), .049, .046)], .022)
    def hair(P):
        P = P + np.array((0, 0, DZ + .030))
        X = np.abs(P[..., 0]); d = blend([ell(P, (0, .160, 1.497), (.086, .103, .094)), ell(P, (0, .215, 1.553), (.062, .050, .034))], .02); fr = (P[..., 1] - .232) + (1.520 - P[..., 2]) * 1.1; lo = 1.440 - P[..., 2] + np.clip(P[..., 1] - .10, 0, 1) * .45
        ed = np.maximum(fr, lo); cap = np.maximum(d + .0065 * np.clip(1 + ed / .030, 0, 1), ed) + .0016 * np.sin(P[..., 0] * 260 + 40 * P[..., 2]); Q_ = np.stack([X, P[..., 1], P[..., 2]], -1); mo = capsule(Q_, (.002, .277, 1.434), (.030, .262, 1.426), .0078, .0045); br = capsule(Q_, (.016, .268, 1.508), (.046, .253, 1.508), .0036, .0028); return np.minimum(np.minimum(cap, mo), br)
    surf(shirt, (-.42, -.02, .64), (.42, .45, 1.30), v, 'khaki', 2600); surf(pants, (-.30, -.02, .44), (.30, .74, .90), v, 'trouser', 1900); surf(limbs, (-.38, .16, .88), (.38, .74, 1.18), .0055 if LOD < 2 else .012, 'skin', 2600); surf(head, (-.11, .05, 1.17), (.11, .31, 1.56), .0045 if LOD < 2 else .010, 'skin', 3200, 1.5)
    surf(hair, (-.11, .03, 1.32), (.11, .31, 1.58), .004 if LOD < 2 else .010, 'hair', 1500, 1.2)
    for s in (-1, 1):
        b = BO(s); x = b['an'][0]; surf(lambda P: blend([ell(P, (x, .715, .392), (.040, .098, .026)), capsule(P, b['an'], (x, .660, .395), .034, .034)], .02), (x - .07, .56, .35), (x + .07, .84, .50), .008, 'skin', 420, .6); box_((.088, .235, .018), (x, .712, .372), 'sandal', lod=1, bev=.006, den=.6)
        if LOD == 0: pipe([(x - .042, .70, .380), (x - .02, .715, .425), (x + .02, .715, .425), (x + .042, .70, .380)], .010, 'sandal', 0, seg=8)
    if LOD == 0:    # collar, pocket flap, shirt front, button line
        for s in (-1, 1): o = loft([[V((s * (a + .004), y_ + .003, z_ - DZ + .002)) for a, y_, z_ in r] for r in (((.052, .115, 1.300), (.052, .118, 1.268)), ((.056, .165, 1.300), (.066, .170, 1.262)), ((.036, .205, 1.288), (.054, .222, 1.246)), ((.008, .222, 1.268), (.026, .247, 1.226)))], 'khaki', 'Body', 0, False, 60, 'collar', False, False); fin(o, .004, 0, (0, .12, 1.12))

# ================================================================== joining, unwrapping, baking, export
def join(L, name):
    bpy.ops.object.select_all(action='DESELECT')
    for o in L: o.select_set(True)
    bpy.context.view_layer.objects.active = L[0]
    if len(L) > 1: bpy.ops.object.join()
    L[0].name = name; L[0].data.name = name; return L[0]
def uvs(o): a = np.empty(len(o.data.loops) * 2, np.float32); o.data.uv_layers[0].data.foreach_get('uv', a); return a.reshape(-1, 2)
def edit(o, f): bpy.ops.object.select_all(action='DESELECT'); o.select_set(True); bpy.context.view_layer.objects.active = o; bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT'); bpy.ops.uv.select_all(action='SELECT'); f(); bpy.ops.object.mode_set(mode='OBJECT')
def slim(L, goal):
    """share the triangle budget: small parts keep theirs, large ones are collapsed by one common factor"""
    t = np.array([tris([o]) for o in L]); base = np.array([(1e9 if 'uvd' in o and o['uvd'] else 1.) for o in L]) * (150, 44, 14)[LOD]; base = np.maximum(base, [float(o.get('keep', 0)) for o in L]); lo, hi = 0., 1.
    if t.sum() <= goal: return
    want = lambda k: np.minimum(t, base + np.maximum(0, t - base) * k)
    for _ in range(30): m = (lo + hi) / 2; lo, hi = (m, hi) if want(m).sum() < goal else (lo, m)
    for o, a, b in zip(L, t, want(lo)):
        if b < a * .97: decimate([o], b); o.data.shade_smooth(); o.data.set_sharp_from_angle(angle=math.radians(44))
    log('slim', t.sum(), '->', tris(L), 'factor', round(lo, 2))
def build():
    reset(); MATS.clear(); body_front(); screen_(); shell_rear(); canopy(); cabin(); running(); signs(); driver(); wheel(); L = []
    for o in list(parts):
        if o['lod'] < LOD: bpy.data.objects.remove(o)
        else: L.append(o)
    parts.clear(); slim([o for o in L if o['group'] == 'Body'], (37600, 10100, 2420)[LOD]); slim([o for o in L if o['group'] != 'Body'], (2400, 600, 180)[LOD]); log('parts', len(L), 'triangles', tris(L)); [log('   ', o.name, o.data.materials[0].name, tris([o])) for o in sorted(L, key=lambda o: -tris([o]))[:30]] if os.environ.get('BIG') else None; cls = {}
    for o in L:
        baked = o.data.materials[0].name in S and 'base' in o.data.materials[0]; o['bk'] = baked
        if 'AO' in o.data.color_attributes: o.data.color_attributes.remove(o.data.color_attributes['AO'])
        if not baked:
            if not o.get('uvd'): o['uvd'] = False; box_uv(o, 4.)
            cls.setdefault(('flat', 'Body'), []).append(o)
        else:
            while o.data.uv_layers: o.data.uv_layers.remove(o.data.uv_layers[0])
            o.data.uv_layers.new(name='UVMap'); cls.setdefault((round(float(o.get('den', 1.)), 2), o['group']), []).append(o)
    J = []
    for (d, g_), Lx in cls.items():
        for o in Lx: o.data.uv_layers[0].name = 'UVMap'
        o = join(Lx, f'chunk{len(J)}')
        if d != 'flat':
            edit(o, lambda: bpy.ops.uv.smart_project(angle_limit=math.radians(58), island_margin=0., area_weight=.3, scale_to_bounds=False))
            u = uvs(o); me = o.data; me.calc_loop_triangles(); t = np.array([x.loops[:] for x in me.loop_triangles]); a = u[t[:, 1]] - u[t[:, 0]]; b = u[t[:, 2]] - u[t[:, 0]]; au = np.abs(a[:, 0] * b[:, 1] - a[:, 1] * b[:, 0]).sum() / 2; a3 = sum(p.area for p in me.polygons); u *= math.sqrt(a3 / au) * d * .2; me.uv_layers[0].data.foreach_set('uv', u.ravel())
        J.append((o, g_, d)); log('chunk', d, g_, len(Lx), tris([o]))
    bk = [o for o, g_, d in J if d != 'flat']
    for o in bk: a = o.data.attributes.new('grp', 'INT', 'FACE'); a.data.foreach_set('value', [int(next(g for x, g, _ in J if x is o) != 'Body')] * len(o.data.polygons))
    o = join(bk, 'baked'); edit(o, lambda: bpy.ops.uv.pack_islands(rotate=True, margin_method='FRACTION', margin=(2.5 / RES), shape_method='CONCAVE' if LOD else 'AABB')); u = uvs(o); log('packed', u.min(0), u.max(0))
    flat = next((x for x, _, d in J if d == 'flat'), None)
    if flat: flat.name = 'flat'
    json.dump(SIZES, open(f'{WORK}/auto_signs.json', 'w'), indent=1) if LOD == 0 else None; bpy.ops.wm.save_as_mainfile(filepath=BLEND); log('saved', tris([o for o in bpy.data.objects if o.type == 'MESH']))

def bake(kind):
    bpy.ops.wm.open_mainfile(filepath=BLEND); s = SC(); s.render.engine = 'CYCLES'; s.cycles.device = 'CPU'; s.render.threads_mode = 'FIXED'; s.render.threads = 4; s.cycles.samples = {'color': 7, 'orm': 4, 'normal': 3}[kind]; s.cycles.use_denoising = False; s.cycles.max_bounces = 0
    o = bpy.data.objects['baked']; im = bpy.data.images.new('b', RES, RES, alpha=False); im.colorspace_settings.name = 'sRGB' if kind == 'color' else 'Non-Color'
    for m in o.data.materials:
        nt = m.node_tree; t = nt.nodes.new('ShaderNodeTexImage'); t.image = im; nt.nodes.active = t; out = next(x for x in nt.nodes if x.type == 'OUTPUT_MATERIAL')
        if kind != 'normal': nt.links.new(nt.nodes['COL' if kind == 'color' else 'ORM'].outputs[0], nt.nodes['EM'].inputs[0]); nt.links.new(nt.nodes['EM'].outputs[0], out.inputs[0])
    if not s.world: s.world = bpy.data.worlds.new('w')
    bpy.ops.object.select_all(action='DESELECT'); o.select_set(True); bpy.context.view_layer.objects.active = o; s.render.bake.margin = 6; s.render.bake.use_selected_to_active = False
    bpy.ops.object.bake(type='NORMAL' if kind == 'normal' else 'EMIT'); im.filepath_raw = f'{WORK}/lod{LOD}_{kind}.png'; im.file_format = 'PNG'; im.save(); log('baked', kind)

def sign_sheet():
    """neutral painted boards, ready to be written over"""
    n = 1024; a = np.zeros((n, n, 3)); a[:] = .03; col = {'Sign_Front': (.028, .030, .033), 'Sign_Rear': (.028, .030, .033), 'Sign_Side': (.80, .77, .68), 'Sign_Cowl': (.80, .77, .68), 'Sign_Flap': (.030, .029, .028), 'Plate': (.88, .60, .03)}
    w1 = noise(n, 1.1, 5, 2); w2 = noise(n, .5, 6, 20)
    for k, (X, Y, W, H) in SIGNS.items():
        c = np.array(next(v for p, v in col.items() if k.startswith(p))); a[Y - 6:Y + H + 6, X - 6:X + W + 6] = c; bd = np.array((.62, .42, .05)) if c.max() < .1 else np.array((.05, .05, .055)); e, t = (9, 4)
        if 'Flap' not in k:
            for y0, y1, x0, x1 in ((Y + e, Y + e + t, X + e, X + W - e), (Y + H - e - t, Y + H - e, X + e, X + W - e), (Y + e, Y + H - e, X + e, X + e + t), (Y + e, Y + H - e, X + W - e - t, X + W - e)): a[y0:y1, x0:x1] = bd
    d = np.clip(w1 * .10 + w2 * .05 + .10, 0, .5)[..., None]; a = a * (1 - d) + np.array((.33, .24, .15)) * d; a *= (1 + .05 * w2)[..., None]; a = np.clip(a, 0, 1); a = np.where(a < .0031308, a * 12.92, 1.055 * a ** (1 / 2.4) - .055); return kmlib._img('auto_signs', a[::-1].astype(np.float32), False)

def export_():
    bpy.ops.wm.open_mainfile(filepath=BLEND); s = SC(); im = {}
    for k in ('color', 'orm', 'normal'):
        i = bpy.data.images.load(f'{WORK}/lod{LOD}_{k}.png'); i.name = f'auto_{k}'; i.colorspace_settings.name = 'sRGB' if k == 'color' else 'Non-Color'; i.pack(); im[k] = i
    F = {}
    def final(n, old):
        if n in F: return F[n]
        m = bpy.data.materials.new(n + '_'); F[n] = m; m.use_nodes = True; nt = m.node_tree; b = next(x for x in nt.nodes if x.type == 'BSDF_PRINCIPLED'); L = nt.links
        if n in ('Auto_Body', 'Auto_Trim'):
            t = {k: nt.nodes.new('ShaderNodeTexImage') for k in im}
            for k in t: t[k].image = im[k]
            L.new(t['color'].outputs[0], b.inputs['Base Color']); sp_ = nt.nodes.new('ShaderNodeSeparateColor'); L.new(t['orm'].outputs[0], sp_.inputs[0]); L.new(sp_.outputs[1], b.inputs['Roughness']); L.new(sp_.outputs[2], b.inputs['Metallic'])
            nm = nt.nodes.new('ShaderNodeNormalMap'); L.new(t['normal'].outputs[0], nm.inputs['Color']); L.new(nm.outputs[0], b.inputs['Normal']); m.use_backface_culling = True
            if n == 'Auto_Body' and LOD == 0: b.inputs['Coat Weight'].default_value = .55; b.inputs['Coat Roughness'].default_value = .09
        else:
            nm, c, me, ro, al = next(v for v in FLAT.values() if v[0] == n); b.inputs['Base Color'].default_value = (*c, 1); b.inputs['Metallic'].default_value = me; b.inputs['Roughness'].default_value = ro; b.inputs['Alpha'].default_value = al; m.use_backface_culling = n != 'Glass'
            if al < 1: m.surface_render_method = 'BLENDED'
            if n == 'Sign_Panels': t = nt.nodes.new('ShaderNodeTexImage'); t.image = sign_sheet(); L.new(t.outputs[0], b.inputs['Base Color'])
            if n in ('Lens_Red', 'Lamp_Amber'): b.inputs['Emission Color'].default_value = (*c, 1); b.inputs['Emission Strength'].default_value = .10
        return m
    objs = [o for o in bpy.data.objects if o.type == 'MESH']
    for o in objs:
        me = o.data; names = [m['final'] for m in me.materials]; idx = np.empty(len(me.polygons), int); me.polygons.foreach_get('material_index', idx); u = list(dict.fromkeys(names)); mp = np.array([u.index(n) for n in names]); new = [final(n, None) for n in u]; me.materials.clear(); [me.materials.append(m) for m in new]; me.polygons.foreach_set('material_index', mp[idx]); me.update()
    ba = bpy.data.objects['baked']; me = ba.data; g = np.empty(len(me.polygons), int); me.attributes['grp'].data.foreach_get('value', g)
    bpy.ops.object.select_all(action='DESELECT'); ba.select_set(True); bpy.context.view_layer.objects.active = ba; me.polygons.foreach_set('select', g.astype(bool)); me.vertices.foreach_set('select', np.zeros(len(me.vertices), bool)); me.edges.foreach_set('select', np.zeros(len(me.edges), bool)); bpy.ops.object.mode_set(mode='EDIT'); bpy.context.tool_settings.mesh_select_mode = (False, False, True); bpy.ops.object.mode_set(mode='OBJECT'); me.polygons.foreach_set('select', g.astype(bool)); bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.separate(type='SELECTED'); bpy.ops.object.mode_set(mode='OBJECT')
    wh = next(o for o in bpy.data.objects if o.type == 'MESH' and o.name not in ('baked', 'flat')); body = join([o for o in (ba, bpy.data.objects.get('flat')) if o], 'Body')
    def tidy(o):
        used = {p.material_index for p in o.data.polygons}
        for i in reversed(range(len(o.data.materials))):
            if i not in used: o.data.materials.pop(index=i)
        for a in list(o.data.attributes):
            if a.name in ('grp',): o.data.attributes.remove(a)
    tidy(body); tidy(wh); wh.data.transform(Matrix.Translation((0, -WY[0], -WZ))); wh.name = 'Wheel_F'; wh.data.name = 'Auto_Wheel'; wh.location = (0, WY[0], WZ)
    r = bpy.data.objects.new('Wheel_RR', wh.data); r.location = (.575, WY[1], WZ); s.collection.objects.link(r); ml = wh.data.copy(); ml.name = 'Auto_Wheel_L'; ml.transform(Matrix.Scale(-1, 4, (1, 0, 0))); ml.flip_normals(); l = bpy.data.objects.new('Wheel_RL', ml); l.location = (-.575, WY[1], WZ); s.collection.objects.link(l)
    for n, m in F.items(): m.name = n
    root = bpy.data.objects.new(NAME, None); s.collection.objects.link(root); O = [body, wh, r, l]
    for o in O: o.parent = root
    bpy.context.view_layer.update(); bpy.ops.object.select_all(action='DESELECT'); [o.select_set(True) for o in O + [root]]; out = f'{ROOT}/assets/models/traffic/{NAME}.glb'
    bpy.ops.export_scene.gltf(filepath=out, export_format='GLB', use_selection=True, export_yup=True, export_vertex_color='NONE', export_image_format='JPEG', export_image_quality=92, export_tangents=False, export_animations=False, export_extras=False)
    log('EXPORT', os.path.getsize(out), 'triangles', tris(O), 'body', tris([body]), 'materials', len(F), [m.name for m in F.values()])

{'build': build, 'color': lambda: bake('color'), 'orm': lambda: bake('orm'), 'normal': lambda: bake('normal'), 'export': export_}.get(STEP, lambda: None)()
