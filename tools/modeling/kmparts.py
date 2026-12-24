"""Motorcycle components shared by the three original Knuckle Mile bikes."""
from kmlib import *

class Geo:
    """steering geometry. fk(x, fo, al): x lateral, fo forward of the fork leg line, al up along the leg from the axle"""
    def __init__(s, yf, zf, yr, zr, rake, offset):
        s.yf, s.zf, s.yr, s.zr = yf, zf, yr, zr; r = math.radians(rake); s.r = r; s.off = offset
        s.a = V((0, -math.sin(r), math.cos(r))); s.f = V((0, math.cos(r), math.sin(r))); s.ax = V((0, yf, zf))
    def fk(s, x, fo, al): return s.ax + V((x, 0, 0)) + s.f * fo + s.a * al
    def pivot(s, al=.60): return Matrix.Translation(s.fk(0, -s.off, al)) @ Matrix.Rotation(s.r, 4, 'X')

def tyre(group, y, z, R, w, rim, crown, seg=96, rep=8):
    """R outer radius, w half width, rim bead radius, crown = drop from centre to shoulder"""
    p = [(rim - .006, w * .70), (rim + .004, w * .76), (rim + .010, w * .80), (rim + .012, w * .815), (rim + .016, w * .82)]; v = [0, .01, .02, .025, .03]
    rs = R - crown; n1 = 4
    for i in range(1, n1 + 1): t = i / n1; p.append((rim + .016 + (rs - rim - .016) * t, w * (.82 + .18 * math.sin(t * PI / 2)))); v.append(.03 + .06 * t)
    n = 11
    for i in range(1, n + 1): t = i / n * PI / 2; p.append((rs + crown * math.sin(t) ** .92, w * math.cos(t))); v.append(.09 + .41 * i / n)
    prof = p + [(r, -x) for r, x in p[-2::-1]]; vv = v + [1 - q for q in v[-2::-1]]
    return lathe(prof, (1, 0, 0), (0, y, z), seg, 'tyre', group, 2, uvrep=rep, uvv=vv, smooth=60, name='tyre')

def rim(group, y, z, rim_r, w, m='paint_secondary', seg=80, inner=None):
    d = inner or rim_r - .024; f = rim_r + .009
    half = [(f - .003, w), (f, w - .0025), (f - .001, w - .005), (rim_r - .001, w - .008), (rim_r - .004, w * .55), (rim_r - .02, w * .35)]
    out = half + [(r, -x) for r, x in half[::-1]]
    inn = [(rim_r - .004, w + .001), (rim_r - .010, w - .003), (d + .004, w * .50), (d, w * .30)]; inn = inn + [(r, -x) for r, x in inn[::-1]]
    prof = out + inn[::-1]; prof.append(prof[0]); return lathe(prof, (1, 0, 0), (0, y, z), seg, m, group, 2, smooth=32, name='rim')

def spokes(group, y, z, r0, r1, n, m='paint_secondary', style='Y', phase=0., wid=.030, dep=.030, x0=0., rake_x=.0):
    """cast spokes, lofted rounded-rectangle sections"""
    def arm(a0, a1, ra, rb, wa, wb, da, db):
        S = []
        for i in range(9):
            t = i / 8; r = ra + (rb - ra) * t; a = a0 + (a1 - a0) * (t ** 1.2); fl = 1 + .55 * max(0, (t - .72) / .28) ** 2 + .45 * max(0, (.2 - t) / .2) ** 2
            wd = (wa + (wb - wa) * t) * fl; dp = da + (db - da) * t; c, s = math.cos(a), math.sin(a); xx = x0 + rake_x * (1 - t)
            S.append([V((xx + b, y + r * c - q * s, z + r * s + q * c)) for q, b in rrect(wd, dp, min(wd, dp) * .32, 3)])
        return loft(S, m, group, 2, True, 38, 'spoke')
    for k in range(n):
        a = phase + 2 * PI * k / n
        if style == 'Y':
            h = PI / n * .52; arm(a, a, r0, r0 + (r1 - r0) * .34, wid * 1.15, wid * .95, dep * 1.35, dep * 1.1); q = r0 + (r1 - r0) * .27
            arm(a, a + h, q, r1, wid * .62, wid * .50, dep * 1.1, dep * .8); arm(a, a - h, q, r1, wid * .62, wid * .50, dep * 1.1, dep * .8)
        elif style == 'V':
            h = PI / n * .36; arm(a + h * .55, a + h * 1.7, r0, r1, wid * .55, wid * .42, dep * 1.3, dep * .85); arm(a - h * .55, a - h * 1.7, r0, r1, wid * .55, wid * .42, dep * 1.3, dep * .85)
        else: arm(a, a + .10, r0, r1, wid, wid * .7, dep * 1.3, dep * .85)

def wire_spokes(group, y, z, r0, r1, xh, n=40, m='metal'):
    for k in range(n):
        s = 1 if k % 2 else -1; a = 2 * PI * k / n; b = a + .62 * (1 if (k // 2) % 2 else -1)
        p0 = V((s * xh, y + r0 * math.cos(a), z + r0 * math.sin(a))); p1 = V((s * .008, y + r1 * math.cos(b), z + r1 * math.sin(b)))
        tube([p0, p1], .0021, m, group, 1, seg=6, smooth_path=False, name='wire'); d = (p1 - p0).normalized(); tube([p1 - d * .016, p1], .0037, m, group, 0, seg=6, smooth_path=False)

def hub(group, y, z, prof, m='paint_secondary'): return lathe(prof, (1, 0, 0), (0, y, z), 40, m, group, 2, smooth=35, name='hub')

def disc(group, y, z, x, R, r_in, wave=0, nh=8, car=True, th=.0045, carrier_m='metal_dark', n=96):
    ol = [((R - wave * (.5 + .5 * math.cos(16 * t))) * math.cos(t), (R - wave * (.5 + .5 * math.cos(16 * t))) * math.sin(t)) for t in np.linspace(0, 2 * PI, n, endpoint=False)]
    holes = [circle2(0, 0, r_in, 48)]
    for k in range(nh):
        for f, da in ((.18, 0), (.42, .16), (.66, .32), (.86, .10)): r = r_in + (R - r_in) * f; a = 2 * PI * k / nh + da * 1.6; holes.append(circle2(r * math.cos(a), r * math.sin(a), .0042, 8))
    plate(ol, th, YZ(x, y, z), holes, .0006, 0, 'metal', group, 1, 'disc'); s = 1 if x > 0 else -1
    if car:
        c = []; m = 10
        for k in range(m):
            a = 2 * PI * k / m
            for da, r in ((-.20, r_in * .74), (-.09, r_in - .004), (.09, r_in - .004), (.20, r_in * .74)): c.append((r * math.cos(a + da), r * math.sin(a + da), .008))
        plate(fillet(c, .006, 2), .006, YZ(x - s * .002, y, z), [circle2(0, 0, r_in * .50, 32)], .001, 1, carrier_m, group, 1, 'carrier')
        for k in range(m): a = 2 * PI * k / m; lathe([(0, .0050), (.0062, .0050), (.0078, .0036), (.0078, 0)], (s, 0, 0), (x, y + r_in * math.cos(a), z + r_in * math.sin(a)), 10, 'metal', group, 0)
        for k in range(5): a = 2 * PI * k / 5 + .2; bolt((x + s * .001, y + r_in * .62 * math.cos(a), z + r_in * .62 * math.sin(a)), (s, 0, 0), .006, group)

def caliper(group, y, z, x, R, ang, span=44, m='metal_dark', th=.034, hh=.062):
    """4-piston caliper straddling the disc at angle ang (degrees, 0 = +Y, 90 = up)"""
    s = 1 if x > 0 else -1; a0 = math.radians(ang); h = math.radians(span) / 2; ro, ri = R + .013, R + .013 - hh
    def seg(ro, ri, h): return [V((r_ * math.cos(a0 + t), r_ * math.sin(a0 + t))) for r_, t in [(ro - .005, -h), *[(ro, u) for u in np.linspace(-h * .92, h * .92, 9)], (ro - .005, h), (ri + .010, h * .95), *[(ri, u) for u in np.linspace(h * .74, -h * .74, 7)], (ri + .010, -h * .95)]]
    for q, w in ((1, th), (-1, th * .62)): plate(seg(ro, ri, h), w, YZ(x + q * s * (w / 2 + .0055), y, z), [], .004, 3, m, group, 1, 'caliper')
    plate(seg(ro, R + .004, h * .55), .016, YZ(x, y, z), [], .002, 1, m, group, 0, 'bridge'); rm = (ro + ri) / 2 - .002
    for t in (-h * .46, h * .46):
        c = V((x + s * (th + .0050), y + rm * math.cos(a0 + t), z + rm * math.sin(a0 + t))); lathe([(0, .0045), (.0095, .0045), (.0112, .003), (.0146, .0026), (.0158, 0)], (s, 0, 0), c, 24, m, group, 0)
    for t in (-h * .88, h * .88, 0): bolt(V((x + s * (th + .005), y + (ro - .010) * math.cos(a0 + t * .97), z + (ro - .010) * math.sin(a0 + t * .97))), (s, 0, 0), .0052, group)
    plate(seg(R - .001, ri + .012, h * .7), .009, YZ(x, y, z), [], .001, 1, 'metal_dark', group, 0, 'pads')
    return V((x + s * th * .6, y + ro * math.cos(a0 + h * .7), z + ro * math.sin(a0 + h * .7)))

def usd_fork(g, xl=.106, top=.70, outer_m='metal_dark', yokes=(.52, .675), G='Fork', inner=.0215, outer=.0275, slider=.20):
    for s in (1, -1):
        p = lambda fo, al, dx=0: g.fk(s * (xl + dx), fo, al)
        lathe([(0, .045), (inner, .045), (inner, slider + .03)], g.a, p(0, 0), 28, 'chrome', G, 2, name='stanchion')
        lathe([(inner, slider - .004), (outer - .003, slider), (outer, slider + .004), (outer, slider + .030), (outer - .0012, slider + .032), (outer - .0012, yokes[0] - .05), (outer + .001, yokes[0] - .045), (outer + .001, yokes[1] + .02)], g.a, p(0, 0), 32, outer_m, G, 2, name='outer')
        lathe([(outer - .002, yokes[1] + .015), (outer - .001, top), (outer - .004, top + .004), (.017, top + .004), (.016, top + .010), (.010, top + .010), (.010, top + .007), (0, top + .007)], g.a, p(0, 0), 28, 'metal', G, 1)
        o, A, B = p(0, 0), g.f, g.a
        plate(fillet([(-.026, .066), (-.028, -.012), (-.014, -.030), (.014, -.030), (.027, -.012), (.026, .066)], .012), .040, (o, A, B), [circle2(0, 0, .0125, 20)], .0045, 3, 'metal_dark', G, 2, 'foot')
        plate(fillet([(-.020, .012), (-.074, .038), (-.079, .070), (-.066, .124), (-.052, .128), (-.045, .080), (-.022, .062)], .008), .013, (g.fk(s * (xl - .010), 0, 0), A, B), [circle2(-.049, .060, .010, 14)], .002, 2, 'metal_dark', G, 1, 'cal bracket')
        lathe([(0, .026), (.013, .026), (.0145, .0245), (.0145, .019), (.017, .018), (.017, 0)], (s, 0, 0), p(0, 0), 6 if s < 0 else 28, 'metal', G, 1); bolt(p(-.018, -.021), (0, -g.f.y, -g.f.z), .0045, G)
    tube([g.fk(-xl - .02, 0, 0), g.fk(xl + .02, 0, 0)], .0115, 'metal', G, 1, smooth_path=False)
    for al, th in ((yokes[0], .034), (yokes[1], .024)):
        L = [(-xl - .030, -.030), (-xl - .036, .0), (-xl - .026, .030), (-xl + .02, .036), (-.045, .018), (.045, .018), (xl - .02, .036), (xl + .026, .030), (xl + .036, 0), (xl + .030, -.030), (xl - .01, -.040), (.034, -g.off - .034), (-.034, -g.off - .034), (-xl + .01, -.040)]
        plate(fillet(L, .02, 5), th, (g.fk(0, 0, al), (1, 0, 0), g.f), [], .004, 3, 'metal_dark', G, 2, 'yoke')
        for s in (1, -1):
            for q in (-.007, .007): bolt(g.fk(s * (xl - .018), .037, al + q), g.f, .0048, G)
    lathe([(0, .012), (.013, .012), (.016, .010), (.016, .004), (.020, .003), (.020, 0)], g.a, g.fk(0, -g.off, yokes[1] + .012), 6, 'metal', G, 0)
    lathe([(.030, yokes[0] + .02), (.032, yokes[0] + .025), (.030, yokes[0] + .032), (.030, yokes[1] - .025), (.033, yokes[1] - .02), (.030, yokes[1] - .013)], g.a, g.fk(0, -g.off, 0), 32, 'metal_dark', 'Body', 2, name='headstock')

def grip_set(p0, d, side, G='Fork', lever_len=.165, up=(0, 0, 1), fwd=(0, 1, 0), end=True, m_lever='metal_dark', master=True, L=.118, chrome=False):
    """p0 = inner end of the grip, d = outward direction. returns grip centre"""
    p0, d, up, fwd = V(p0), V(d).normalized(), V(up), V(fwd); f = (fwd - d * fwd.dot(d)).normalized(); u = f.cross(d); u = u if u.z > 0 else -u
    prof = [(.0165, 0), (.0195, .001), (.0205, .004), (.0165, .006)]; n = 14
    for i in range(n): h = .008 + (L - .014) * i / n; w = (L - .014) / n; prof += [(.0158, h), (.0168, h + w * .22), (.0168, h + w * .72), (.0158, h + w * .9)]
    prof += [(.0176, L - .004), (.0180, L - .001), (.0165, L)]; lathe(prof, d, p0, 18, 'rubber', G, 1, smooth=50, name='grip')
    if end: lathe([(.0145, L), (.0165, L + .002), (.0170, L + .020), (.0165, L + .030), (.012, L + .034), (0, L + .034)], d, p0, 24, 'chrome' if chrome else 'metal', G, 1, name='bar end')
    c = p0 - d * .020; R = Matrix((d, f, u)).transposed(); mm = 'chrome' if chrome else 'plastic'; dk = 'chrome' if chrome else 'metal_dark'
    box((.036, .046, .044), c, R, mm, G, 1, .009, 3, 'switch pod')
    box((.012, .005, .010), c - f * .0235 + u * .008, R, 'paint_primary' if side > 0 else 'plastic', G, 0, .0015); box((.012, .006, .006), c - f * .0238 - u * .004, R, 'plastic', G, 0, .0015); box((.008, .004, .006), c - f * .0235 - u * .013 + d * .006, R, 'light_signal', G, 0, .001)
    q = p0 - d * .054; box((.024, .040, .034), q, R, dk, G, 1, .006, 2, 'perch'); pv = q + f * .040 + d * .004 - u * .004
    box((.030, .040, .017), q + f * .026, R, dk, G, 0, .005, 2); lathe([(0, .013), (.0065, .013), (.0075, .011), (.0075, -.011), (.0065, -.013), (0, -.013)], u, pv, 16, 'metal', G, 0)
    P = catmull([pv, pv + d * .030 + f * .010, pv + d * .070 + f * .010 - u * .002, pv + d * .125 - f * .002 - u * .004, pv + d * (lever_len - .008) - f * .006 - u * .005, pv + d * lever_len + f * .003 - u * .005], 5)
    lm = 'chrome' if chrome else m_lever; sweep(P, lambda i, s: [(a * (1.25 - .55 * s), b) for a, b in rrect(.0125, .0105, .004, 3)], lm, G, 1, up=u, name='lever')
    lathe([(0, .0085), (.005, .0068), (.0078, .0035), (.0085, 0), (.0078, -.0035), (.005, -.0068), (0, -.0085)], u, P[-1], 14, lm, G, 0)
    if master:
        m0 = q + f * .012 + u * .040 - d * .012
        if chrome: box((.050, .034, .026), m0, R, 'chrome', G, 0, .005, 2)
        else: tube([q + u * .012, q + u * .028 - d * .006, m0], .004, 'rubber', G, 0); lathe([(0, 0), (.014, 0), (.0160, .002), (.0165, .022), (.0180, .0225), (.0180, .032), (.0165, .034), (0, .034)], u, m0 - u * .006, 24, 'plastic', G, 0, name='reservoir')
    return p0 + d * (L * .5)

def mirror_glass(at, face, right, w, h, G, stalk, m='plastic', shape='poly', chrome=False):
    """face = direction the glass looks towards (rearwards)"""
    at = V(at); n = V(face).normalized(); r = V(right); r = (r - n * r.dot(n)).normalized(); u = r.cross(n); u = u if u.z > 0 else -u
    if shape == 'round': ol = [V((w / 2 * math.cos(t), h / 2 * math.sin(t))) for t in np.linspace(0, 2 * PI, 40, endpoint=False)]
    else: ol = fillet([(-w * .46, -h * .34), (-w * .50, h * .22), (-w * .30, h * .50), (w * .40, h * .44), (w * .52, h * .12), (w * .36, -h * .46)], min(w, h) * .22, 6)
    S = [[at + r * p[0] * k + u * p[1] * k + n * d for p in ol] for d, k in ((0, .955), (.0, 1.0), (-.006, 1.015), (-.018, .95), (-.027, .74), (-.031, .42))]
    mm = 'chrome' if chrome else m; loft(S, mm, G, 1, True, 50, 'mirror'); loft([[at + r * p[0] * .95 + u * p[1] * .95 - n * .0005 for p in ol], [at + r * p[0] * .94 + u * p[1] * .94 + n * .0012 for p in ol]], 'chrome', G, 1, True, 30, 'mirror glass')
    tube([V(q) for q in stalk] + [at - n * .024], lambda s: .0072 - .001 * s, mm, G, 1, n=6, seg=12)

def indicator(at, out, G='Body', L=.060, m='plastic', style='pod', fwd=1):
    at, d = V(at), V(out).normalized(); f = V((0, fwd, 0))
    if style == 'round':
        tube([at, at + d * L], .0075, 'chrome', G, 1, smooth_path=False); c = at + d * (L + .012)
        lathe([(0, -.034), (.012, -.030), (.022, -.020), (.027, -.004), (.027, .004)], f, c, 24, 'chrome', G, 1); lathe([(.0255, .004), (.022, .010), (.012, .0145), (0, .016)], f, c, 24, 'light_signal', G, 1); return
    tube([at, at + d * .018], .0055, 'rubber', G, 1, smooth_path=False)
    loft([[at + d * t + V((0, a - .15 * t * fwd, b)) for a, b in rrect(w, h, .005, 2)] for t, w, h in ((.016, .014, .012), (.022, .021, .018), (.055, .019, .015), (.078, .013, .010), (.082, .011, .008))], m, G, 1, True, 45, 'indicator')
    loft([[at + d * t + V((0, fwd * (w / 2 - .003) - .15 * t * fwd + a, b)) for a, b in rrect(.008, h * .72, .002, 2)] for t, w, h in ((.026, .021, .018), (.055, .019, .015), (.074, .014, .011))], 'light_signal', G, 1, True, 45)

def number_plate(at, n, w=.18, h=.115, line1='CALDER', line2='KM 717', G='Body'):
    at, n = V(at), V(n).normalized(); r = V((0, 0, 1)).cross(n).normalized(); u = n.cross(r)
    plate(fillet([(-w / 2, -h / 2), (w / 2, -h / 2), (w / 2, h / 2), (-w / 2, h / 2)], .010), .0022, (at, r, u), [circle2(q * w * .38, h * .40, .003, 8) for q in (-1, 1)], .0006, 1, 'plate', G, 2, 'plate')
    o = at + n * .0013; text(line2, h * .46, (o - u * h * .12, r, u), 'plastic', G); text(line1, h * .19, (o + u * h * .33, r, u), 'paint_primary', G)
    for q in (-1, 1): bolt(at + r * q * w * .38 + u * h * .40, n, .0045, G)

def sprocket(G, y, z, x, R, teeth, r_in, holes=5, m='metal', th=.006):
    ol = []
    for k in range(teeth):
        for da, dr in ((-.36, -.006), (-.14, .001), (.14, .001), (.36, -.006)): a = 2 * PI * (k + da) / teeth; ol.append(((R + dr) * math.cos(a), (R + dr) * math.sin(a)))
    H = [circle2(0, 0, r_in, 24)]
    for k in range(holes): t = 2 * PI * k / holes; H.append(fillet([(R * (.70 + a) * math.cos(t + b), R * (.70 + a) * math.sin(t + b)) for a, b in ((.13, -.38), (.13, 0), (.13, .38), (-.13, .26), (-.13, -.26))], .006, 3))
    plate(ol, th, YZ(x, y, z), H, .0008, 1, m, G, 1, 'sprocket')

def chain(y0, z0, r0, y1, z1, r1, x, G='Body', pitch=.0159, sag=.010):
    """front sprocket (0), rear sprocket (1): individual link plates and rollers at LOD0, flat band below"""
    A, B = V((y0, z0)), V((y1, z1)); d = B - A; th = math.atan2(d.y, d.x); be = math.acos((r0 - r1) / d.length)
    def arcp(c, r, a0, a1, n): return [c + V((math.cos(a), math.sin(a))) * r for a in np.linspace(a0, a1, n)]
    t0 = arcp(A, r0, th + be, th + 2 * PI - be, 24); t1 = arcp(B, r1, th - be, th + be, 40)
    sg = lambda a, b, q: [a.lerp(b, k / 20) - V((0, q * math.sin(PI * k / 20))) for k in range(1, 20)]
    run1, run2 = sg(t0[-1], t1[0], 0), sg(t1[-1], t0[0], 0)
    if run1[9].y < run2[9].y: run1 = sg(t0[-1], t1[0], sag)
    else: run2 = sg(t1[-1], t0[0], sag)
    P = np.array([tuple(p) for p in t0 + run1 + t1 + run2]); Q = np.vstack([P, P[:1]]); s = np.r_[0, np.cumsum(np.hypot(*np.diff(Q, axis=0).T))]; n = int(round(s[-1] / pitch / 2) * 2); q = np.linspace(0, s[-1], n, endpoint=False)
    C = np.c_[np.interp(q, s, Q[:, 0]), np.interp(q, s, Q[:, 1])]; vs = []; fs = []
    def add(v, f): b = len(vs); vs.extend(v); fs.extend([tuple(b + i for i in ff) for ff in f])
    for k in range(n):
        a, b = V(C[k]), V(C[(k + 1) % n]); t = (b - a).normalized(); nn = V((-t.y, t.x)); m = (a + b) / 2; hl = pitch / 2; out = k % 2; R = .0068
        ol = [(hl + R * .72, R * .6), (hl + R * .72, -R * .6), (hl * .75, -R), (0, -R * .62), (-hl * .75, -R), (-hl - R * .72, -R * .6), (-hl - R * .72, R * .6), (-hl * .75, R), (0, R * .62), (hl * .75, R)]
        for sx in (-1, 1):
            xo = x + sx * (.0088 if out else .0066); v = []
            for xx in (xo, xo + sx * .0018): v += [(xx, m.x + t.x * p + nn.x * w, m.y + t.y * p + nn.y * w) for p, w in ol]
            N = len(ol); F = [tuple(range(N, 2 * N))] + [(i, (i + 1) % N, N + (i + 1) % N, N + i) for i in range(N)]
            nx = (V(v[N + 1]) - V(v[N])).cross(V(v[N + 3]) - V(v[N + 1])).x
            capf = F[0] if nx * sx > 0 else F[0][::-1]; add(v, [capf] + [f if nx * sx < 0 or True else f for f in F[1:]])
        c = circ(.0048, 6); add([(x + xx, a.x + p, a.y + w) for xx in (-.0092, .0092) for p, w in c], [(i, (i + 1) % 6, 6 + (i + 1) % 6, 6 + i) for i in range(6)])
    obj('chain', vs, fs, 'metal', G, 0, smooth=35, recalc=True)
    o = sweep([V((x, *p)) for p in C[::3]], lambda i, s: [(-.0095, -.006), (.0095, -.006), (.0095, .006), (-.0095, .006)], 'metal_dark', G, 2, closed=True, name='chainband'); o['lodmin'] = 1

def coolant_radiator(at, w, h, th, n, G='Body', fins=30, rows=26):
    at, n = V(at), V(n).normalized(); r = V((1, 0, 0)); u = n.cross(r); u = u if u.z > 0 else -u; R = Matrix((r, n, u)).transposed()
    box((w, th * .6, h), at, R, 'metal_dark', G, 2, .001, 1, 'core')
    for k in range(rows): box((w, .003, h / rows * .30), at + n * (th * .31) + u * (-h / 2 + h * (k + .5) / rows), R, 'metal_dark', G, 0, 0)
    for k in range(fins): box((.0010, .002, h), at + n * (th * .30) + r * (-w / 2 + w * (k + .5) / fins), R, 'metal_dark', G, 0, 0)
    for s in (-1, 1): box((.026, th, h + .02), at + r * s * (w / 2 + .011), R, 'metal_dark', G, 1, .007, 2); box((w + .03, th * .9, .010), at + u * s * (h / 2 + .003), R, 'metal_dark', G, 1, .003, 1)

def dash_tft(at, n, w=.135, h=.082, G='Fork'):
    """n should face the rider"""
    at, n = V(at), V(n).normalized(); r = V((1, 0, 0)); u = n.cross(r)
    ol = fillet([(-w / 2, -h / 2), (w / 2, -h / 2), (w * .54, h * .30), (w * .40, h / 2), (-w * .40, h / 2), (-w * .54, h * .30)], .010)
    plate(ol, .022, (at, r, u), [], .005, 3, 'plastic', G, 1, 'dash'); plate([p * .88 for p in ol], .001, (at + n * .0112, r, u), [], .0003, 0, 'paint_secondary', G, 0); o = at + n * .0121
    ar = [V((math.cos(a) * h * .34 - w * .10, math.sin(a) * h * .34 - h * .06)) for a in np.linspace(math.radians(215), math.radians(20), 26)]
    tube([o + r * p.x + u * p.y for p in ar], .0012, 'light_head', G, 0, smooth_path=False, seg=4); text('88', h * .34, (o + r * (-w * .10) - u * h * .06, r, u), 'light_head', G, 0, .0002); text('N', h * .24, (o + r * w * .27, r, u), 'light_brake', G, 0, .0002)

def footpeg(at, side, G='Body', L=.085, tilt=.08, m='metal_dark'):
    at = V(at); d = V((side, -.10, tilt)).normalized(); prof = [(0, 0), (.0105, 0), (.0115, .004)]; n = 8
    for i in range(n): h = .008 + (L - .016) * i / n; w = (L - .016) / n; prof += [(.0095, h), (.0122, h + w * .3), (.0122, h + w * .6), (.0095, h + w * .92)]
    prof += [(.0125, L - .004), (.0125, L), (0, L)]; lathe(prof, d, at, 14, m, G, 1, smooth=30, name='peg'); return at + d * L * .55

def heel_hanger(y, z, side, xi, G='Body', brake=True, m='metal_dark'):
    """rearset plate around the peg pivot (y,z) with pedal"""
    plate(fillet([(y - .022, z - .020), (y + .022, z - .020), (y + .045, z + .035), (y + .115, z + .100), (y + .100, z + .128), (y + .055, z + .100), (y + .005, z + .055), (y - .030, z + .135), (y - .062, z + .130), (y - .050, z + .055)], .012), .010, YZ(xi * side), [], .002, 2, m, G, 1, 'hanger')
    plate(fillet([(y - .062, z + .012), (y - .012, z + .034), (y - .036, z + .128), (y - .088, z + .118)], .018), .0022, YZ((xi + .008) * side), [circle2(y - .050, z + .052 + k * .022, .006, 8) for k in range(3)], .0006, 1, 'metal', G, 0, 'heelguard')
    P = catmull([V((side * (xi + .014), y + .002, z - .006)), V((side * (xi + .016), y + .060, z - .012)), V((side * (xi + .022), y + .118, z + .006)), V((side * (xi + .026), y + .140, z + .010))], 5)
    sweep(P, lambda i, s: rrect(.009, .013 - .004 * s, .003, 2), 'metal', G, 0, up=(0, 0, 1), name='pedal'); lathe([(0, 0), (.0062, 0), (.0062, .036), (0, .036)], (side, 0, 0), P[-1], 12, 'metal' if brake else 'rubber', G, 0)
    for a, b in ((y + .107, z + .114), (y - .046, z + .126), (y, z)): bolt((side * (xi + .005), a, b), (side, 0, 0), .006, G)

def arch(G, y, z, R, w, a0, a1, m, drop=.035, th=.003, n=30, k=15, taper=(.55, .5), lod=2, bev=.0008, name='mudguard', pw=2.2, band=None):
    """curved fender around a wheel. angles in degrees (0 = +Y, 90 = up)"""
    rows = []
    for i in range(n + 1):
        t = i / n; a = math.radians(a0 + (a1 - a0) * t); e0 = min(1, t / .16); e1 = min(1, (1 - t) / .16); f = (taper[0] + (1 - taper[0]) * math.sin(e0 * PI / 2)) * (taper[1] + (1 - taper[1]) * math.sin(e1 * PI / 2)); row = []
        for j in range(k): s = -1 + 2 * j / (k - 1); r = R - drop * f * abs(s) ** pw; row.append(V((w * f * s, y + r * math.cos(a), z + r * math.sin(a))))
        rows.append(row)
    o = loft(rows, m, G, lod, False, 0, name, False); me = o.data; c = V((0, y, z))
    if band:        # painted stripe: a material split on whole columns, so the edge is one clean line
        me.materials.append(mat(band[0]))
        for q in me.polygons: q.material_index = int(abs((q.index % (k - 1)) + .5 - (k - 1) / 2) < band[1])
    if sum((p.center - c).dot(p.normal) for p in me.polygons) < 0: me.flip_normals()
    return finish_shell(o, th, bev, False)
