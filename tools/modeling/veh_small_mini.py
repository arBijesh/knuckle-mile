# Part of veh_small.py: a tiny goods truck, 3.80 x 1.50 x 1.85 m: box cab, open bed with drop sides, four loads.
WY, WZ, WX, WR = (1.20, -1.02), .250, .632, .250
GOAL = {'Body': (22500, 5850, 1650), 'Wheel': (1250, 330, 75), 'Load': (4200, 1000, 260)}
HIP = (.330, .85, .84); HEAD = (HIP[0], HIP[1] - .035, HIP[2] + .655)
AR = .305; FZ = .700; BW = .735; Y0, Y1 = .330, -1.880; SH = .300           # bed: floor, half width, front, rear, height of the sides
B = Plan(cv([.34, .60, 1.02, 1.40, 1.76, 1.80], [.690, .722, .728, .700, .650, .640]), cv([.34, .60, .95, 1.06, 1.40, 1.80], [1.800, 1.832, 1.828, 1.800, 1.660, 1.470]), cv([.3, 1.8], [.425, .425]), .75, 4.4, 14., .8,
         lambda x, y, z: .012 * np.exp(-((np.hypot(y - WY[0], z - WZ) - AR) / .05) ** 2) * (x > .5) + .006 * np.exp(-((z - .985) / .025) ** 2) * (x > .3) * (y > .43))
ZT = 1.762
RF = Deck(float(B.W(ZT)), float(B.F(ZT)), .425, .75, 4.4, 14., cv([-1, 3], [ZT, ZT]), cv([.4, .9, 1.5], [.055, .075, .050]), 2.6)
def vehicle():
    s_ = Shell(B, .75, .8); k = (1, 1.8, 3.6)[LOD]
    # ---- cab
    ws = B.front(dense(round_(symm([(.605, 1.090), (.540, 1.630)])[::-1], .06), .07 * k)); w1 = side_hole(B, [(1.545, 1.075), (1.340, 1.600), (.560, 1.612), (.560, 1.075)], .045); bw = back_hole(B, symm([(.42, 1.20), (.42, 1.52)])[::-1], .05)
    head = front_hole(B, [(.395, .655), (.640, .660), (.665, .690), (.665, .795), (.630, .830), (.395, .820)], .028, .05); mouth = front_hole(B, symm([(-.340, .690), (-.340, .790)]), .02)
    ln = [x for x in s_.both(side_line(B, [(1.600, 1.045), (1.590, .70), (1.545, .625), (.930, .600), (.850, .500), (.810, .385), (.500, .385), (.500, 1.670), (1.310, 1.660), (1.600, 1.045)]))]
    ln.append(B.front(dense([(-.600, .900), (.600, .900)], .06, False)))
    drape(B, s_.outline(.340, ZT, [(WY[0], WZ, AR)]), 'paint', s_.both(w1) + s_.both(head) + [ws, bw, mouth], ln, (.10, .06), sym=False, name='cab', ref=(0, 1.1, 1.))
    for o in s_.both(w1) + [ws, bw]: window(B, o, sym=False, seal=.0075 if o is not ws else .011)
    for s, o in zip((1, -1), s_.both(head)):
        lamp(B, o, 'light_head', .05, sym=False, seal='black'); p = B(B.front([(.500, .742)]), -.012)[0]; at = V((p[0] * s, p[1], p[2])); turn([(.062, .006), (.056, .010), (.040, -.020), (.010, -.032), (0, -.032)], (s * .08, 1, 0), at, 'bowl', 28, 1)
        if LOD < 2: drape(B, s_.both(front_hole(B, [(.595, .672), (.655, .690), (.655, .800), (.595, .815)], .012, .04))[0 if s > 0 else 1], 'light_signal', off=-.004, sym=False, h=(.05, .05), lod=1)
    if LOD < 2:
        grid([[V(p) for p in B(mouth[:1] * 0 + B.front([(x, z) for x in np.linspace(-.35, .35, 9)]), -.04)] for z in (.68, .80)], 'hole', 1, (0, 1, .7), .4)
        for z in (.715, .740, .765): band(B, [(-.025, -.006), (-.003, -.007), (.001, 0), (-.003, .007), (-.025, .006)], B.front([(x, z) for x in np.linspace(-.335, .335, q(13, 6))]), 'bumper', 1, False, .5)
        for x in (-.30, .30): box_((.02, .02, .10), (x, float(B(B.front([(x, .74)]))[0][1]) - .012, .74), 'bumper', lod=1, bev=0)
    else: drape(B, mouth, 'hole', off=-.004, sym=False, h=(.12, .06))
    rim = RF.at(B(s_.row(ZT))[:, :2]); drape(RF, rim, 'paint', (), (), (.10, .10), sym=False, name='roof', ref=(0, 1, 0)); drape(RF, rim, 'liner', (), (), (.25, .25), off=-.025, sym=False, inside=True, den=.3, name='lining', lod=1, ref=(0, 1, 0))
    if LOD == 0: drape(B, s_.outline(.62, ZT), 'liner', [o.mean(0) + (o - o.mean(0)) * .99 for o in s_.both(w1) + [ws, bw]], (), (.18, .10), off=-.030, sym=False, inside=True, den=.35, name='trim', lod=0, ref=(0, 1.1, 1.))
    r = B.side(np.stack([np.linspace(1.36, .50, q(12, 5)), np.full(q(12, 5), ZT - .035)], -1)); [band(B, [(-.004, -.006), (.012, -.008), (.015, 0), (.002, .003), (-.004, .008)], x, 'paint', 1, False, .7) for x in (r, s_.left(r)[::-1])]
    arch(B, WY[0], WZ, AR, .30); bumper(B, [(-.01, .335), (.022, .338), (.036, .360), (.040, .450), (.036, .545), (.022, .570), (-.004, .574)], WY[0] + AR + .012, .45, 'bumper', True, 40)
    p = float(B(B.front([(0, .455)]), .040)[0][1]); number((0, p + .004, .455), (0, 1, 0), .34, .085)
    if LOD < 2:
        for s in (1, -1): p = B(B.side([(.60, .925)]), .012)[0]; box_((.022, .15, .026), (p[0] * s, .61, .925), 'black', lod=1, bev=.008, seg=2)
        wiper(B, B.front([(-.05, 1.045)])[0], B.front([(.42, 1.19)])[0]); wiper(B, B.front([(-.50, 1.045)])[0], B.front([(-.06, 1.21)])[0])
    mirror_((.875, 1.535, 1.290), (.705, 1.545, 1.130), 1.15)
    # ---- frame, axle, springs, tank, spare wheel
    for s in (1, -1):
        box_((.060, 3.0, .11), (s * .36, -.42, .50), 'under', lod=2, bev=.006, den=.35); 
        if LOD < 2: pipe([(s * .46, -.55, .44), (s * .46, -.80, .33), (s * .46, WY[1], .30), (s * .46, -1.24, .33), (s * .46, -1.48, .44)], .022, 'metal_dark', 1, n=3, seg=6, den=.4)
        box_((.24, .010, .26), (s * .600, -1.375, .345), 'rubber', lod=1, bev=.002, den=.5); grid([[V((s * x, WY[1] + .31 * math.cos(t), WZ + .05 + .31 * math.sin(t))) for x in (.46, .60, .735)] for t in np.linspace(.25, PI - .25, q(14, 6))], 'under', 1, (0, WY[1], 2.), .4) if LOD < 2 else None
    if LOD < 2: pipe([(-.55, WY[1], WZ), (.55, WY[1], WZ)], .040, 'metal_dark', 1, seg=8, den=.3); box_((.22, .22, .20), (0, WY[1], WZ), 'metal_dark', lod=1, bev=.05, den=.3); box_((.26, .46, .20), (.50, -.28, .46), 'metal_dark', lod=1, bev=.03, den=.4); box_((.24, .30, .22), (-.50, -.10, .46), 'under', lod=1, bev=.02, den=.4); turn([(0, -.05), (.13, -.05), (.20, -.055), (.235, -.03), (.235, .03), (.20, .055), (0, .05)], (0, 0, 1), (0, -1.58, .42), 'rubber', 24, 1, .4); pipe([(.20, -.4, .40), (.20, -1.3, .36), (.24, -1.82, .36)], .019, 'exhaust', 1, n=2, seg=8, den=.4)
    if LOD: box_((.95, 2.1, .06), (0, -.78, .60), 'under', lod=2, bev=0, den=.2)
    # ---- bed: floor, cross members, three drop sides pressed with a rib, posts, rack behind the cab
    L_ = Y0 - Y1; ym = (Y0 + Y1) / 2; box_((BW * 2, L_, .035), (0, ym, FZ - .018), 'bed', lod=2, bev=.003, den=.8)
    if LOD < 2: [box_((BW * 2 - .04, .05, .06), (0, y, FZ - .066), 'under', lod=1, bev=.004, den=.35) for y in np.linspace(Y0 - .1, Y1 + .12, 6)]
    def board(c, along_, out, w, ribs):       # sheet with rolled rims; both faces shaped
        c, a, o = V(c), V(along_), V(out); u = V((0, 0, 1)); t = .014
        pr = [(0, 0), (.012, .004), (.013, .030), (0, .040), (0, .075), (.012, .085), (.012, SH - .085), (0, SH - .075), (0, SH - .040), (.013, SH - .030), (.013, SH - .004), (0, SH), (-t * 2, SH), (-t * 2, SH - .02), (-t, SH - .03), (-t, 0)] if LOD < 2 else [(.012, 0), (.012, SH), (-t * 2, SH), (-t, 0)]
        x = loft([[c + a * d + o * p + u * z for p, z in pr] for d in ((-w / 2, w / 2) if LOD else np.linspace(-w / 2, w / 2, 4))], 'paint', 'Body', 2, True, 30, 'board'); x['keep'] = 1e9
        if LOD < 2:
            for d in ribs: r = loft([[c + a * (d + dx) + o * .012 + u * z, c + a * (d + dx * .6) + o * .026 + u * z, c + a * (d - dx * .6) + o * .026 + u * z, c + a * (d - dx) + o * .012 + u * z] for z, dx in ((.012, .020), (SH - .012, .020))], 'paint', 'Body', 1, True, 30, 'rib')
            for d in np.linspace(-w * .38, w * .38, 4 if w > 1.6 else 3): h = pipe([c + a * (d - .045) + o * .014 + u * -.012, c + a * (d + .045) + o * .014 + u * -.012], .011, 'black', 1, seg=8, den=.6); box_((.030 if abs(a.x) > .5 else .010, .010 if abs(a.x) > .5 else .030, .075), c + a * d + o * .017 + u * .030, 'black', lod=0, bev=.002)
    for s in (1, -1): board((s * (BW - .002), ym, FZ), (0, 1, 0), (s, 0, 0), L_ - .06, np.linspace(-.92, .92, 7))
    board((0, Y1 + .002, FZ), (1, 0, 0), (0, -1, 0), BW * 2 - .06, (-.66, .66)); box_((BW * 2 - .06, .026, SH), (0, Y0 - .013, FZ + SH / 2), 'paint', lod=2, bev=.004)
    for s in (1, -1):
        for y in (Y0 - .02, Y1 + .01): box_((.040, .040, SH + .015), (s * (BW - .006), y, FZ + SH / 2), 'paint', lod=2, bev=.006)
        if LOD == 0: pipe([(s * (BW + .010), Y1 + .06, FZ + SH - .06), (s * (BW + .022), Y1 + .02, FZ + SH - .06), (s * (BW - .03), Y1 - .025, FZ + SH - .06)], .007, 'chrome', 0, n=3, seg=6); 
        pipe([(s * (BW - .05), Y0 - .03, FZ), (s * (BW - .05), Y0 - .03, 1.50), (s * (BW - .13), Y0 - .03, 1.565), (0, Y0 - .03, 1.565)], .017, 'paint', 2, n=1, seg=8, smooth_path=False)
    if LOD < 2: [pipe([(x, Y0 - .03, FZ + SH), (x, Y0 - .03, 1.56)], .011, 'paint', 1, seg=6) for x in np.linspace(-.48, .48, 5)]; pipe([(-BW + .05, Y0 - .03, 1.28), (BW - .05, Y0 - .03, 1.28)], .011, 'paint', 1, seg=6)
    # ---- tail: cross bar with lamps and plate
    box_((1.44, .050, .105), (0, Y1 + .035, .585), 'bumper', lod=2, bev=.008); number((0, Y1 + .006, .470), (0, -1, 0), .34, .085); box_((.36, .012, .10), (0, Y1 + .016, .475), 'bumper', lod=1, bev=.002)
    for s in (1, -1):
        for x, w, m in ((.600, .090, 'light_brake'), (.510, .070, 'light_signal'), (.445, .050, 'mirror')): box_((w, .024, .072), (s * x, Y1 + .002, .585), m, lod=2 if m == 'light_brake' else 1, bev=.008, seg=2)
        if LOD == 0: box_((.30, .030, .095), (s * .545, Y1 + .010, .585), 'black', lod=0, bev=.006)
    place('line0', (0, Y1 - .011, FZ + SH / 2), (0, -1, 0), 1.16, .195)
    # ---- inside
    cabin(.42, 1.66, 1.075, HIP, 0, (0, 1.42, 1.60), .62, False, 1.05, 84); driver(HIP, (.150, .42, .295), 'shirt'); wheel(WR, .072, .150, 'truck')
    loads()
def loads():
    rnd = np.random.default_rng(7); z0 = FZ + .002
    # 0: sacks of vegetables, two layers and a few on top, tied with a rope
    def sack(c, yaw, size, m, tilt=0.):
        n, k = q(12, 5), q(12, 6); R = Matrix.Rotation(yaw, 3, 'Z') @ Matrix.Rotation(tilt, 3, 'X'); L, W, H = size; ph = rnd.random(4) * 6; rows = []
        for i in range(n + 1):
            u = -1 + 2 * i / n; e = max(.10, (1 - abs(u) ** 4) ** .5); rows.append([V(c) + R @ V((u * L / 2, W / 2 * e * math.copysign(abs(math.cos(t)) ** .8, math.cos(t)) * (1 + .05 * math.sin(3 * u + ph[0])), H / 2 + H / 2 * e * math.copysign(abs(math.sin(t)) ** .75, math.sin(t)) * (1 + .07 * math.sin(5 * u + 2 * t + ph[1])))) for t in np.linspace(0, 2 * PI, k + 1)[:-1]])
        o = loft(rows, m, 'Load_0', 2, True, 60, 'sack'); o['den'] = .6; o['keep'] = (110, 40, 14)[LOD]
    for lay, (nx, ny) in enumerate(((2, 5), (2, 4), (1, 3))):
        for i in range(nx):
            for j in range(ny): sack(((i - (nx - 1) / 2) * .68 + rnd.normal() * .012, ym_ := (Y0 - .24 - j * .42 - lay * .18), z0 + .205 * lay), rnd.normal() * .07, (.66, .43, .225), ('jute', 'net', 'jute', 'mesh_g', 'jute')[(i * 2 + j + lay) % 5] if lay else 'jute')
    for y in (-.25, -1.05): pipe([(-BW + .02, y, FZ + SH), (-.60, y, FZ + .43), (-.22, y, FZ + .66), (.22, y, FZ + .66), (.60, y, FZ + .43), (BW - .02, y, FZ + SH)], .008, 'rope', 1, n=3, seg=5, g='Load_0')
    # 1: plastic crates with fruit and greens
    def crate(c, m, fill):
        X_, Y_, Z_ = .335, .235, .270; x, y, z = c; t = .02; ring = lambda a, b, zz: [V((x + sx * a, y + sy * b, zz)) for sx, sy in ((1, 1), (-1, 1), (-1, -1), (1, -1))]
        rs = [ring(X_ * .95, Y_ * .94, z), ring(X_ * .98, Y_ * .97, z + Z_ - .03), ring(X_, Y_, z + Z_ - .028), ring(X_, Y_, z + Z_), ring(X_ - t, Y_ - t, z + Z_), ring(X_ - t, Y_ - t, z + Z_ - .06)]; rs = rs if LOD == 0 else [rs[0], rs[3], rs[4]] if LOD == 1 else [rs[0], rs[3]]
        o = loft(rs, m, 'Load_1', 2, LOD == 2, 30, 'crate'); o['den'] = .7; o['keep'] = 1e9
        if fill:
            n = q(8, 3); rows = [[V((x + (X_ - t) * a, y + (Y_ - t) * b, z + Z_ - .035 + (.055 * (1 - a * a) * (1 - b * b) + rnd.normal() * .012) * (abs(a) < 1 and abs(b) < 1))) for a in np.linspace(-1, 1, n + 1)] for b in np.linspace(-1, 1, n + 1)]; o = grid(rows, fill, 2, (x, y, z - 1), .8, 'Load_1', 60); o['keep'] = 80 * Q
    tops = {}
    for i in (-1, 1):
        for j in range(4):
            h = (2, 3, 2, 1)[j] if i > 0 else (3, 2, 2, 2)[j]
            for l in range(h): crate((i * .350, Y0 - .29 - j * .50 + rnd.normal() * .008, z0 + l * .272), ('crate_b', 'crate_r', 'crate_g')[(i + j + l * 2) % 3], ('tomato', 'green', 'tomato', 'jute')[(j + i) % 4] if l == h - 1 else None)
    # 2: twenty litre water cans
    cn = [(0, .0), (.120, .0), (.135, .018), (.135, .105), (.128, .120), (.135, .135), (.135, .235), (.128, .250), (.135, .265), (.133, .345), (.095, .400), (.040, .425), (.034, .430), (.034, .470), (0, .470)]; cn = [cn[k] for k in (1, 2, 3, 4, 5, 9, 10, 11, 13, 14)] if LOD == 0 else [cn[1], cn[3], cn[9], cn[11], cn[13], cn[14]] if LOD == 1 else [cn[2], cn[9], cn[12], cn[14]]
    seg = (9, 6, 5)[LOD]
    def can(c, ax=(0, 0, 1)):
        o = lathe(cn, ax, c, seg, 'can', 'Load_2', 2, smooth=50); o['den'] = .45; o['keep'] = 1e9; a = V(ax); lathe([(.040, 0), (.040, .042), (0, .044)], ax, V(c) + a * .432, 6, 'cap', 'Load_2', 0)['keep'] = 1e9
    for i in range(5 if LOD < 2 else 5):
        for j in range(7 if LOD < 2 else 4): can((-.56 + .28 * i, Y0 - .19 - (.295 if LOD < 2 else .56) * j, z0)) if LOD < 2 or i in (0, 2, 4) else None
    # 3: long pipes on the front rail, tied down, a red cloth at the end
    pr = [(x, l) for l in range(3) for x in np.linspace(-.42 + .05 * l, .42 - .05 * l, 8 - l)]
    for x, l in pr:
        r = .052; a, b = V((x, Y0 - .10 + rnd.normal() * .015, FZ + .14 + l * .090)), V((x + rnd.normal() * .01, Y1 - .16 - rnd.random() * .05, FZ + SH + .060 + l * .090)); 
        o = tube([a, b], r, 'pvc', 'Load_3', 2, n=1, seg=(12, 7, 5)[LOD], caps=LOD > 0); o['keep'] = 1e9; o['den'] = .5
        if LOD == 0: d = (b - a).normalized(); [lathe([(r, 0), (r - .006, .001), (r - .006, -.12), (0, -.12)], d * e, c, 12, 'hole' if e < 0 else 'pvc', 'Load_3', 0) for c, e in ((a, -1), (b, 1))]
    box_((1.30, .09, .10), (0, Y0 - .16, FZ + .035), 'bed', lod=1, bev=.004, g='Load_3'); box_((.0 + 1.36, .06, .07), (0, Y1 + .05, FZ + SH - .03), 'bed', lod=1, bev=.004, g='Load_3')
    for y, z in ((-.30, .0), (-1.35, .0)):
        t = (Y0 - y) / (Y0 - Y1); zz = FZ + .14 + t * (SH - .08); pipe([(-BW + .03, y, FZ + SH), (-.50, y, zz + .10), (-.37, y, zz + .245), (.37, y, zz + .245), (.50, y, zz + .10), (BW - .03, y, FZ + SH)], .008, 'rope', 1, n=2, seg=5, g='Load_3')
    rows = [[V((.18 + .20 * a + .012 * math.sin(b * 6), Y1 - .20 - .01 * math.sin(a * 9 + b * 3), FZ + SH + .235 - .20 * b)) for a in np.linspace(0, 1, q(6, 2))] for b in np.linspace(0, 1, q(6, 2))]
    for d in (0, .004): o = grid([[p + V((0, d, 0)) for p in r] for r in rows], 'flag', 1, (0, 0 if d == 0 else -9, 1), .8, 'Load_3')
