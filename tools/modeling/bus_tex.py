"""Paints the town bus pictures (colour, normal, occlusion-roughness-metal and the blank lettering boards) with numpy.
  blender -b --factory-startup -P bus_tex.py          writes ../../cache/*.jpg / *.png"""
import bpy, os, sys, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); sys.dont_write_bytecode = True
import numpy as np
from bus_spec import *
OUT = os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..', 'cache')); os.makedirs(OUT, exist_ok=True)
rng = np.random.default_rng(7)
def nz(h, w, lo, hi, beta, seed, ax=1., ay=1.):
    """noise by wave length in pixels lo..hi, std 1"""
    r = np.random.default_rng(seed); f = np.fft.rfft2(r.standard_normal((h, w)).astype(np.float32)); fy = np.fft.fftfreq(h)[:, None] * ay; fx = np.fft.rfftfreq(w)[None] * ax
    k = np.hypot(fy, fx); k[0, 0] = 1; f *= np.where((k <= 1 / lo) & (k >= 1 / hi), k ** -beta, 0); a = np.fft.irfft2(f, s=(h, w)); return (a / (a.std() + 1e-9)).astype(np.float32)
sm = lambda a, b, x: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1))
def hx(c): return np.array([int(c[i:i+2], 16) for i in (0, 2, 4)], np.float32) / 255
TEAL, CREAM, OCHRE, DUST, DARK = hx('0f6a6b'), hx('dfd5b8'), hx('c9812a'), hx('9c8564'), hx('15181a')
C = np.zeros((PX, PX, 3), np.float32) + .1; H = np.zeros((PX, PX), np.float32); R = np.full((PX, PX), .5, np.float32); M = np.zeros((PX, PX), np.float32)
def rbox(X, Z, x0, x1, z0, z1, r):
    """signed distance to a rounded box, metres, negative inside"""
    dx = np.abs(X - (x0 + x1) / 2) - (x1 - x0) / 2 + r; dz = np.abs(Z - (z0 + z1) / 2) - (z1 - z0) / 2 + r
    return np.hypot(np.maximum(dx, 0), np.maximum(dz, 0)) + np.minimum(np.maximum(dx, dz), 0) - r
mix = lambda a, b, t: a + (b - a) * t[..., None]

def livery(q, z, S):
    """clean paint. q: way round from the middle of the front (metres), z height"""
    y = ys(q); c = np.zeros((*z.shape, 3), np.float32) + CREAM
    # the teal skirt climbs towards the tail in one long sweep, with a thin ochre and a thin cream line above it
    top = 1.36 - .27 * np.clip((1.02 - q) / 1.02, 0, 1) + 1.02 * sm(-2.6, -4.75, y)
    e = .003
    c = mix(c, OCHRE, sm(top + .070 + e, top + .070 - e, z)); c = mix(c, CREAM, sm(top + .034 + e, top + .034 - e, z)); c = mix(c, TEAL, sm(top + .018 + e, top + .018 - e, z))
    # woven border: a row of small triangles like a sari edge, below the line
    p = .085; t = np.abs(((q / p) % 1) - .5) * 2; zz = (top - .012 - z) / .062; tri = sm(.06, -.06, zz - (1 - t)) * (zz > 0)
    c = mix(c, OCHRE, tri * (z < top - .012) * .95)
    c = mix(c, CREAM * .97, sm(.0035, .0005, np.abs(z - (top - .090))) * .9)
    # roof edge band
    c = mix(c, TEAL, sm(2.655, 2.665, z)); return c

def skin(key, ppm, kind):
    x0, y0, x1, y1 = REG[key]; h, w = y1 - y0, x1 - x0; seed = {'left': 1, 'right': 2, 'front': 3, 'rear': 4}[key] * 100
    px = (np.arange(w) + .5)[None] + np.zeros((h, 1)); Z = ZTOP - (np.arange(h) + .5)[:, None] / ppm + np.zeros((1, w))
    if kind == 'side': Q = Q0 + px / ppm; X = ys(Q)                      # X: y along the bus
    else: X = (px - w / 2) / ppm * (-1 if key == 'front' else 1); Q = np.abs(X) if key == 'front' else S5 - np.abs(X)
    X, Z, Q = X.astype(np.float32), Z.astype(np.float32), Q.astype(np.float32); c = sum(livery(np.abs(Q + a / ppm), Z + b / ppm, None) for a in (-.4, 0, .4) for b in (-.4, 0, .4)) / 9; hgt = np.zeros((h, w), np.float32); rough = np.full((h, w), .30, np.float32); met = np.zeros((h, w), np.float32); dark = np.zeros((h, w), np.float32)
    f = ppm / 200
    # panel joints: a line, a lap step and rivets each side
    vs, hs = [], []
    if kind == 'side':
        W = WIN_L if key == 'left' else WIN_R; D = DOORS if key == 'left' else []
        vs = [(y, .42, 1.44) for y in ((4.66, 2.72, 1.56, .34, -1.40, -2.80, -4.0, -4.92) if key == 'left' else (4.72, 3.66, 2.70, 1.40, .24, -1.38, -2.85, -3.95, -4.92))]
        vs += [(y, 2.40, 2.66) for y in ((3.4, 1.4, -.6, -2.6, -4.3) if key == 'left' else (3.6, 1.6, -.4, -2.4, -4.3))]
        hs = [(1.445, 4.86, -5.0), (.965, 4.86, -5.0), (2.395, 4.86, -5.0)]
    elif key == 'front': vs = [(-.52, .42, 1.24), (.52, .42, 1.24)]; hs = [(1.19, -1.2, 1.2), (2.345, -1.2, 1.2)]
    else: vs = [(-.88, .42, 2.3), (.88, .42, 2.3)]; hs = [(1.44, -1.2, 1.2), (2.33, -1.2, 1.2), (.985, -1.2, 1.2)]
    def rivet(rx, rz):
        ix = np.argmin(np.abs(X[0] - rx)); iz = int((ZTOP - rz) * ppm); a = 4
        if iz < a or iz >= h - a or ix < a or ix >= w - a: return
        yy, xx = np.mgrid[-a:a+1, -a:a+1] / ppm; d = np.hypot(yy, xx); s = np.s_[iz-a:iz+a+1, ix-a:ix+a+1]; hgt[s] = np.maximum(hgt[s], .0022 * np.sqrt(np.clip(1 - (d / .0085) ** 2, 0, 1))); dark[s] = np.maximum(dark[s], .30 * np.exp(-((d - .010) / .004) ** 2))
    for y, a, b in vs:
        m = (Z > a) & (Z < b); d = np.abs(X - y); hgt -= .0016 * np.exp(-(d / .004) ** 2) * m; hgt += .0010 * ((X > y) & (X < y + .035)) * m; dark = np.maximum(dark, .75 * np.exp(-(d / .0032) ** 2) * m)
        for z in np.arange(a + .04, b, .085): rivet(y + .018, z); rivet(y - .018, z)
    for z, a, b in hs:
        lo, hi = min(a, b), max(a, b); m = (X > lo) & (X < hi); d = np.abs(Z - z); hgt -= .0014 * np.exp(-(d / .0035) ** 2) * m; dark = np.maximum(dark, .6 * np.exp(-(d / .003) ** 2) * m)
        for y in np.arange(lo + .05, hi, .10): rivet(y, z + .016)
    # small service flaps, fuel filler, emergency door outline
    seams = []
    if key == 'right': seams = [(-3.02, -3.97, .56, 2.40, .05), (4.70, 3.68, 1.17, 2.39, .05), (1.02, .78, .98 - .0, 1.0, .0)][:2]
    if key == 'left': seams = [(4.45, 4.15, .62, .90, .02)]
    for a, b, z0, z1, r in seams:
        d = np.abs(rbox(X, Z, min(a, b), max(a, b), z0, z1, r)); hgt -= .004 * np.exp(-(d / .0045) ** 2); dark = np.maximum(dark, .9 * np.exp(-(d / .004) ** 2))
    # sheet metal is never flat: slow waves pulled in between the rivet rows
    hgt += .00050 * nz(h, w, 40 * f, 260 * f, 1.4, seed + 1) + .0000020 * nz(h, w, 3, 9, .2, seed + 2) * 20
    for _ in range(9 if kind == 'side' else 4):       # knocks and shallow dents
        cx, cz = rng.uniform(X.min(), X.max()), rng.uniform(.5, 1.35); a, b = rng.uniform(.04, .14), rng.uniform(.03, .08); hgt -= rng.uniform(.002, .005) * np.exp(-((X - cx) / a) ** 2 - ((Z - cz) / b) ** 2)
    # paint fades in patches, touched-up squares
    fade = nz(h, w, 60 * f, 700 * f, 1.2, seed + 3); c *= (1 + .028 * fade)[..., None]; g = c.mean(-1, keepdims=True); c = c + (g - c) * .05
    for _ in range(3 if kind == 'side' else 1):
        cx, cz = rng.uniform(X.min(), X.max()), rng.uniform(.6, 1.2); m = sm(.006, -.006, rbox(X, Z, cx - rng.uniform(.1, .3), cx + rng.uniform(.1, .3), cz - .1, cz + .12, .02) + .008 * nz(h, w, 10, 60, 1, seed + 40)); c *= (1 - .10 * m)[..., None]; rough += .12 * m
    # scratches, chips down to primer and rust
    scr = np.zeros((h, w), np.float32); chip = np.zeros((h, w), np.float32)
    for _ in range(int(130 * w / 2040) + 45):
        z = .45 + .95 * rng.beta(1.2, 2.2); L = rng.exponential(.10) + .02; a = rng.normal(0, .12); X0 = rng.uniform(0, w); n = int(L * ppm * 2); t = np.arange(n) / 2
        ix = np.clip((X0 + t * math.cos(a)).astype(int), 0, w - 1); iz = np.clip(((ZTOP - z) * ppm + t * math.sin(a)).astype(int), 0, h - 1); scr[iz, ix] = np.maximum(scr[iz, ix], rng.uniform(.2, .75) * np.sin(np.linspace(.3, 2.9, n)))
    n1 = nz(h, w, 3, 30, 1.0, seed + 5); low = sm(1.0, .42, Z); chip = sm(2.40 - .75 * low, 3.05 - .75 * low, nz(h, w, 6, 34, 1.2, seed + 5) + .55 * nz(h, w, 40, 300, 1, seed + 6))
    c = mix(c, hx('b9b2a2'), scr * .55); c = mix(c, hx('4e2f1f') * (1 + .15 * n1)[..., None], np.clip(chip, 0, 1) * .9); hgt -= .0006 * chip + .0002 * scr; rough += .3 * chip + .15 * scr
    # dust: thick at the skirt, thrown up behind each wheel, thin film everywhere; rain has drawn it down in streaks
    blot = nz(h, w, 8, 200 * f, 1.1, seed + 7); fine = nz(h, w, 2, 7, .3, seed + 8); st = nz(h, w, 5 * f, 80 * f, .9, seed + 9, 1, 28.); st2 = nz(h, w, 3 * f, 24 * f, .5, seed + 10, 1, 45.)
    dust = .50 * sm(1.10, .38, Z) ** 1.6 + .055 + .010 * st
    if kind == 'side':
        for ay in (AX_F, AX_R): dust += .34 * np.exp(-((X - (ay - .95)) / .55) ** 2) * sm(1.25, .5, Z) + .16 * np.exp(-((X - ay) / .75) ** 2) * sm(1.35, .9, Z)
        for a, b in (W + D): m = (X < a) & (X > b); dust += m * sm(.95, SILL, Z) * (Z < SILL) * np.clip(.08 + .055 * st + .03 * st2, 0, .5)
        dust += (Z < 2.66) * sm(2.46, 2.66, Z) * np.clip(.13 + .15 * st + .08 * st2, 0, 1)
    elif key == 'rear': dust += .20 * sm(2.3, .5, Z) + .03 * st * sm(2.4, 1.2, Z) + (Z < 1.55) * sm(1.0, 1.55, Z) * np.clip(.07 + .12 * st, 0, 1)
    else: dust += (Z < 1.28) * sm(1.0, 1.28, Z) * np.clip(.05 + .09 * st, 0, 1) + .04
    dust = np.clip(dust * (1 + .13 * blot + .06 * fine), 0, .76); c = mix(c, DUST * (1 + .05 * blot)[..., None], dust); rough = np.clip(rough + .55 * dust + .02 * fine, .2, .95)
    grime = np.clip(.022 * st2 + .02, 0, .1) * sm(2.7, 1.2, Z); c *= (1 - grime)[..., None]
    c = mix(c, DARK, np.clip(dark, 0, 1) * .88)
    # flat pictures of what the far model does not model: windows, doors, screen
    def pane(a, b, z0, z1, frame, col=None, r=.05):
        d = rbox(X, Z, min(a, b), max(a, b), z0, z1, r); fr = sm(.002, -.002, d); gl = sm(.002, -.002, d + frame); c[:] = mix(c, hx('8d9294') * (.9 + .1 * st)[..., None] if frame > .02 else hx('1a1c1d'), fr)
        sky = np.clip((Z - z0) / (z1 - z0), 0, 1); g_ = hx('1c2628') * (1 + .5 * sky)[..., None]; c[:] = mix(c, g_, gl); rough[:] = rough + (.45 - rough) * fr; rough[:] = rough + (.07 - rough) * gl; hgt[:] = hgt * (1 - fr); return gl
    if kind == 'side':
        for i, (a, b) in enumerate(W):
            gl = pane(a, b, SILL, HEAD, .026); m = (a + b) / 2
            for q in (0, 1):                                                                    # heads and shoulders behind the glass
                if rng.random() < .5 and i > 0:
                    cx = m + (q - .5) * .42; v = rng.choice(['a34a3a', 'c8b489', '6d7f96', '8a3a63', '566b43']); d = np.minimum(np.hypot((X - cx) / .11, (Z - 2.08) / .15) - 1, np.hypot((X - cx + .02) / .22, (Z - 1.55) / .33) - 1); c[:] = mix(c, hx(v) * .30, gl * sm(.05, -.05, d)); c[:] = mix(c, hx('2a1b14') * .9, gl * sm(.05, -.05, np.hypot((X - cx) / .11, (Z - 2.08) / .15) - 1))
            d = np.abs(X - m); c[:] = mix(c, hx('8d9294'), gl * sm(.018, .014, d))
            for z in (1.64, 1.78, 1.92): c[:] = mix(c, hx('9aa09f'), gl * sm(.010, .006, np.abs(Z - z)))
        for a, b in D:
            pane(a, b, .47, 2.36, .012, r=.03); m = (a + b) / 2
            for p, q in ((a - .03, m + .02), (m - .02, b + .03)):
                d = rbox(X, Z, q, p, .50, 2.33, .03); k = sm(.002, -.002, d); c[:] = mix(c, mix(np.zeros((h, w, 3), np.float32) + CREAM, np.zeros((h, w, 3), np.float32) + TEAL, sm(1.40, 1.38, Z)) * (1 - .25 * sm(1.2, .5, Z))[..., None], k); rough[:] = rough + (.45 - rough) * k
                for z0, z1 in ((.66, 1.28), (1.44, 2.25)): pane(p - .07, q + .07, z0, z1, .012, r=.04)
        for ay in (AX_F, AX_R): c *= (1 - .55 * sm(.10, -.02, np.hypot(X - ay, Z - R_WHEEL) - ARCH))[..., None]
    elif key == 'front':
        for k in (1, -1): pane(k * SCREEN[0], k * 1.30, SCREEN[2], SCREEN[3], .016, r=.09)
        d = rbox(X, Z, -.90, .90, 2.365, 2.645, .03); c[:] = mix(c, DARK, sm(.002, -.002, d))
    else:
        for k in (1, -1): pane(k * REAR_WIN[0], k * REAR_WIN[1], REAR_WIN[2], REAR_WIN[3], .016, r=.06)
        d = rbox(X, Z, -.84, .36, 2.365, 2.595, .03); c[:] = mix(c, DARK, sm(.002, -.002, d))
    s = np.s_[y0:y1, x0:x1]; C[s] = c; H[s] = hgt * ppm; R[s] = rough; M[s] = met

skin('left', PPM, 'side'); skin('right', PPM, 'side'); skin('front', PPE, 'end'); skin('rear', PPE, 'end')
# roof: u = along the bus, v = across
x0, y0, x1, y1 = REG['roof']; h, w = y1 - y0, x1 - x0; b = nz(h, w, 6, 300, 1.2, 501); st = nz(h, w, 4, 90, .8, 502, 25., 1.); f = nz(h, w, 2, 6, .2, 503); d = np.clip(.42 + .13 * b + .10 * st + .05 * f, 0, .85)
v = np.abs((np.arange(h) + .5) / h - .5)[:, None] * 2 + np.zeros((1, w)); c = np.zeros((h, w, 3), np.float32) + CREAM * .96; c = mix(c, DUST * .95, d); xx = np.arange(w)[None] / w * 10.4
j = np.exp(-((((xx / 1.3) % 1) - .5) * 1.3 / .010) ** 2) + np.zeros((h, 1)); c = mix(c, DARK, j * .55); C[y0:y1, x0:x1] = c; R[y0:y1, x0:x1] = .45 + .45 * d; H[y0:y1, x0:x1] = -.12 * j + .02 * b
# plain materials
PAL = {'frame': ('1b1d1e', .55, .2), 'rubber': ('17181a', .8, 0), 'alu': ('a3a6a4', .42, .85), 'rim': ('a9aba4', .50, .35), 'chrome': ('d4d8da', .10, 1), 'hole': ('050607', .95, 0), 'plastic': ('26282a', .55, 0), 'glassdark': ('0d1315', .06, 0),
       'rail': ('a7aaa8', .28, .9), 'rexine': ('27506b', .55, 0), 'inner': ('b9b196', .6, 0), 'floor': ('3b3a38', .8, 0), 'skin': ('6e4630', .6, 0), 'hair': ('0f0d0d', .5, 0), 'shirtA': ('c9c3b2', .9, 0), 'shirtB': ('4c6a8c', .9, 0), 'sareeA': ('7a2c48', .8, 0), 'sareeB': ('2c5840', .8, 0),
       'red': ('8d1c16', .4, 0), 'teal': ('0f6a6b', .32, 0), 'cream': ('dfd5b8', .34, 0), 'ochre': ('c9812a', .4, 0), 'amber': ('c06a10', .25, 0), 'steel': ('6b6d6c', .45, .8), 'flap': ('101112', .85, 0), 'hub': ('4a4642', .7, .3), 'white': ('d9dad6', .2, 0), 'khaki': ('9a8458', .9, 0), 'dash': ('2b2c2b', .7, 0), 'brown': ('5b4430', .7, 0), 'mirror': ('c5ced2', .03, 1), 'oil': ('1c1814', .5, .3)}
DIRTY = {'frame': .22, 'rubber': .22, 'rim': .34, 'flap': .4, 'hub': .45, 'steel': .25, 'alu': .16, 'teal': .18, 'cream': .16, 'hole': 0, 'mirror': 0, 'chrome': .02, 'oil': .35, 'glassdark': .03}
for i, n in enumerate(SW):
    x0, y0, x1, y1 = swbox(n); h, w = y1 - y0, x1 - x0; a = .55 * nz(h, w, 12, 90, 1.3, 600 + i); f = nz(h, w, 2, 8, .3, 700 + i); k, r, m = PAL[n]; q = np.clip(DIRTY.get(n, .06) * (1 + .7 * a), 0, .8); c = np.zeros((h, w, 3), np.float32) + hx(k); c *= (1 + .035 * a + .02 * f)[..., None]
    if n in ('shirtA', 'shirtB', 'sareeA', 'sareeB', 'rexine'): c *= (1 + .10 * nz(h, w, 10, 60, .8, 800 + i))[..., None]
    c = mix(c, DUST * .8, q); C[y0:y1, x0:x1] = c; R[y0:y1, x0:x1] = np.clip(r + .35 * q + .03 * f * (r > .1), .02, .95); M[y0:y1, x0:x1] = m * (1 - q); H[y0:y1, x0:x1] = (.05 * f + .05 * a) * (r > .15)
# tyre: tread (u round, v across, one tile = 1/12 turn) and wall (u round 1/6, v bead to shoulder)
x0, y0, x1, y1 = REG['tread']; h, w = y1 - y0, x1 - x0; v, u = np.mgrid[0:h, 0:w].astype(np.float32); u = (u + .5) / w; v = (v + .5) / h * 2 - 1; g = np.ones((h, w), np.float32)
tri = lambda t: np.abs((t % 1) - .5) * 4 - 1
for c0 in (-.52, -.18, .18, .52): g = np.minimum(g, sm(.045, .075, np.abs(v - c0 - .035 * tri(u * 3))))
for k in range(3): g = np.minimum(g, 1 - (1 - sm(.012, .026, np.abs(((u - k / 3 + .5) % 1) - .5))) * (np.abs(v) > .62))
b = nz(h, w, 3, 60, 1, 901); c = np.stack([.050 + .085 * g + .012 * b] * 3, -1) * np.array([1.06, 1., .92]); C[y0:y1, x0:x1] = c; R[y0:y1, x0:x1] = .88; H[y0:y1, x0:x1] = g * 2.6 + .05 * b
x0, y0, x1, y1 = REG['wall']; h, w = y1 - y0, x1 - x0; v, u = np.mgrid[0:h, 0:w].astype(np.float32); u = (u + .5) / w; v = (v + .5) / h; g = np.zeros((h, w), np.float32)
for c0, a in ((.12, .9), (.18, .5), (.70, .8), (.76, .8), (.82, .5)): g += a * np.exp(-((v - c0) / .012) ** 2)
g += .8 * (np.abs(tri(u * 12)) < .35) * (v > .86); g += .7 * sm(.02, .0, rbox(u, v, .22, .52, .36, .50, .03)) + .5 * sm(.02, .0, rbox(u, v, .66, .86, .38, .48, .03)); b = nz(h, w, 4, 90, 1, 902); d = np.clip(.22 + .22 * v + .10 * b, 0, .7)
c = np.zeros((h, w, 3), np.float32) + hx('1d1d1e'); c *= (1 + .25 * np.clip(g, 0, 1))[..., None]; C[y0:y1, x0:x1] = mix(c, DUST * .72, d * .75); R[y0:y1, x0:x1] = .84; H[y0:y1, x0:x1] = g * 1.1
# far wheel: the whole face seen square on
x0, y0, x1, y1 = REG['rimface']; h, w = y1 - y0, x1 - x0; v, u = np.mgrid[0:h, 0:w].astype(np.float32); u = (u + .5) / w * 2 - 1; v = (v + .5) / h * 2 - 1; r = np.hypot(u, v); a = np.arctan2(v, u); c = np.zeros((h, w, 3), np.float32) + hx('201f1f'); b = nz(h, w, 4, 120, 1, 903)
c = mix(c, hx('9c9d96'), sm(.545, .535, r)); c = mix(c, hx('2a2a29'), sm(.47, .455, r) * sm(.33, .36, r) * .8); c = mix(c, hx('0a0a0a'), sm(.055, .045, np.hypot(r - .385, .385 * np.abs(((a / (PI / 4)) % 1) - .5) * PI / 4))); c = mix(c, hx('55514c'), sm(.20, .19, r)); c = mix(c, hx('2c2622'), sm(.022, .016, np.hypot(r - .265, .265 * np.abs(((a / (PI / 5)) % 1) - .5) * PI / 5)))
C[y0:y1, x0:x1] = mix(c, DUST * .72, np.clip(.24 + .12 * b, 0, .6)); R[y0:y1, x0:x1] = .78

# ---- normal, OpenGL style
gx = (np.roll(H, -1, 1) - np.roll(H, 1, 1)) / 2; gy = (np.roll(H, 1, 0) - np.roll(H, -1, 0)) / 2
N = np.stack([-gx, -gy, np.ones_like(H)], -1); N /= np.linalg.norm(N, axis=-1, keepdims=True)
def save(name, a, nc, fmt='JPEG', q=90):
    h, w = a.shape[:2]; im = bpy.data.images.new(name, w, h, alpha=False); px = np.ones((h, w, 4), np.float32); px[..., :3] = np.clip(a, 0, 1)[::-1]
    im.pixels.foreach_set(px.ravel()); s = bpy.context.scene; s.render.image_settings.file_format = fmt; s.render.image_settings.color_mode = 'RGB'; im.filepath_raw = os.path.join(OUT, name + ('.jpg' if fmt == 'JPEG' else '.png')); im.file_format = fmt; im.save(quality=q) if fmt == 'JPEG' else im.save(); bpy.data.images.remove(im)
half = lambda a, k: a.reshape(a.shape[0] // k, k, a.shape[1] // k, k, -1).mean((1, 3))
orm = np.stack([np.ones_like(R), R, M], -1); n8 = N * .5 + .5
for t, k, q in (('', 1, 90), ('_lod1', 2, 88), ('_lod2', 4, 88)):
    save('bus_town_col' + t, half(C, k), False, q=q); save('bus_town_orm' + t, half(orm, k), True, q=q)
    if k < 4: save('bus_town_nrm' + t, half(n8, k), True, q=93)
# ---- boards: blank, each panel its own box, ready for lettering
B = np.zeros((1024, 1024, 3), np.float32) + .05
for i, (n, (kind, cc, z0, z1, hw, (a, b, c_, d))) in enumerate(BOARDS.items()):
    h, w = d - b, c_ - a; e = nz(h, w, 3, 120, 1.1, 950 + i); blk = 'Name' not in n and 'Slogan' not in n; base = hx('121414') if blk else CREAM; y, x = np.mgrid[0:h, 0:w]; m = np.minimum(np.minimum(x, w - 1 - x), np.minimum(y, h - 1 - y))
    col = np.zeros((h, w, 3), np.float32) + base; edge = (m > 5) & (m < 11) if not blk else (m < 6); col[edge] = OCHRE if not blk else hx('8f9391'); col = mix(col, DUST * (.5 if blk else .9), np.clip((.05 if blk else .10) * (1 + e), 0, .5)); B[b:d, a:c_] = col
save('bus_town_boards', B, False, 'PNG')
Pl = np.zeros((128, 512, 3), np.float32) + hx('d9a51c'); y, x = np.mgrid[0:128, 0:512]; m = np.minimum(np.minimum(x, 511 - x), np.minimum(y, 127 - y)); Pl[(m > 4) & (m < 9)] = .05; save('bus_town_plate', Pl, False, 'PNG')
prev = half(C, 2); save('preview_atlas', prev, False)
print('TEX OK', {f: os.path.getsize(os.path.join(OUT, f)) for f in sorted(os.listdir(OUT)) if f.startswith('bus')})
