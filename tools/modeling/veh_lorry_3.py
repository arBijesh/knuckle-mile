"""Stage 3: paints the texture sheets (wear, dust, rust) from the baked maps. blender -b -P veh_lorry_3.py -- livery|frame|small"""
import sys, os, time, math; D = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, D)
import bpy, numpy as np, json; import kmlib as K; from veh_lorry_art import RECT, SPAN, N
C = os.path.join(D, 'cache'); T = os.path.join(C, 'tex'); os.makedirs(T, exist_ok=True); step = sys.argv[-1]; t0 = time.time()
def log(*a): print(f'[{time.time()-t0:.1f}]', *a, flush=True)
def load(p, ch=3):
    im = bpy.data.images.load(p, check_existing=False); im.colorspace_settings.name = 'Non-Color'; a = np.empty(im.size[0] * im.size[1] * 4, np.float32); im.pixels.foreach_get(a); return a.reshape(im.size[1], im.size[0], 4)[..., :ch]
def save(name, a, q=88, png=False):
    a = np.clip(a, 0, 1).astype(np.float32); a = np.repeat(a[..., None], 3, 2) if a.ndim == 2 else a; h, w = a.shape[:2]; im = bpy.data.images.new(name, w, h, alpha=False); im.colorspace_settings.name = 'Non-Color'; b = np.ones((h, w, 4), np.float32); b[..., :3] = a; im.pixels.foreach_set(b.ravel()); im.file_format = 'PNG' if png else 'JPEG'
    p = os.path.join(T, name + ('.png' if png else '.jpg')); im.save(filepath=p, quality=q); log(name, a.shape, os.path.getsize(p) // 1024, 'KB')
def half(a): return (a[::2, ::2] + a[1::2, ::2] + a[::2, 1::2] + a[1::2, 1::2]) / 4
def lerp(a, b, t): t = t[..., None] if np.ndim(a) == 3 or np.ndim(b) == 1 else t; return a * (1 - t) + np.asarray(b) * t
def s01(x, a, b): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
def orm(r, m): return np.stack([np.ones_like(r), r, m], -1)
DUST = (.62, .50, .37); MUD = (.42, .30, .20)
def blur(a, n):
    for _ in range(n): a = (a * 2 + np.roll(a, 1, 0) + np.roll(a, -1, 0) + np.roll(a, 1, 1) + np.roll(a, -1, 1)) / 6
    return a
if step == 'livery':
    n1 = np.tile(K.noise(1024, 1.0, 51, 3), (2, 2)); n2 = np.tile(K.noise(1024, .5, 52, 40), (2, 2)); n3 = np.tile(K.noise(1024, 1.3, 53, 1), (2, 2)); st = np.tile(K.noise(1024, .75, 54, 5, 400, (1, 26)), (2, 2))   # last: long vertical runs
    H = load(os.path.join(C, 'lorry_h.png'), 1)[..., 0]; ao = np.load(os.path.join(C, 'AOL.npy')).astype(np.float32); ao = np.clip(blur(ao, 2), 0, 1); ao = np.repeat(np.repeat(ao, 2, 0), 2, 1); ao = blur(ao, 2)
    Z = np.full((N, N), 1.6, np.float32); near = np.zeros((N, N), np.float32); yy, xx = np.mgrid[0:N, 0:N].astype(np.float32); yt = N - 1 - yy      # yt from the top
    for k, (a0, b0, a1, b1) in SPAN.items():
        x, y, w, h = RECT[k]; m = (xx >= x - 12) & (xx < x + w + 12) & (yt >= y - 10) & (yt < y + h + 10); Z[m] = (b1 - (yt - y) / h * (b1 - b0))[m]
        if k in ('side', 'tail'):       # dirt gathers under the rails and in the bottom corners
            q = yt - y; near[m] += (np.exp(-np.clip(q - 46, 0, 999) / 16) * (q > 44) * .55 + np.exp(-np.clip(q - 364, 0, 999) / 14) * (q > 362) * .55 + np.exp(-np.clip(540 - q, 0, 999) / 22) * (q < 541) * .75)[m]
    far = np.zeros((N, N), bool); x, y, w, h = RECT['far']; far[(xx >= x - 12) & (yt >= y - 14)] = True
    seam = np.clip((.45 - H) * 5, 0, 1); lowdust = s01(1.55 - Z, 0, .95)
    run = np.clip(st * .5 + .1, 0, 1) * np.clip(.55 + .3 * n1, 0, 1)
    dust = np.clip(.10 + .10 * n3 + .05 * n1 + .32 * lowdust * (1 + .35 * n1) + .22 * near * (1 + .4 * n1) + .10 * run, 0, .72)
    mud = np.clip(s01(1.0 - Z, 0, .45) * (.35 + .45 * n1 + .25 * n2), 0, .75)
    edge = np.clip((H - .60) * 5, 0, 1); chip = s01(n2 * .7 + n1 * .5 + edge * .8 + lowdust * .55, 1.95, 2.25); bare = s01(n2 * .7 + n1 * .5 + edge * .8 + lowdust * .55, 2.25, 2.45)
    craze = np.clip(np.abs(K.voronoi(1024, 90, 55)[1] - K.voronoi(1024, 90, 55)[0]), 0, 1); craze = np.tile(craze, (2, 2))
    for q in 'ab':
        A = load(os.path.join(C, f'lorry_{q}.png')); g = A.mean(-1, keepdims=True); B = A * .90 + g * .06 + .025                   # sun-faded enamel
        B = B * (1 + .030 * n3 + .022 * n2 + .02 * st)[..., None]; B = lerp(B, B * .62 + .02, seam * .8); B = lerp(B, B * .72, run * .38)
        B = lerp(B, (.44, .25, .18), chip * .85); B = lerp(B, (.30, .24, .21), bare * .9); B = lerp(B, B * .45 + np.array(DUST) * .55, dust); B = lerp(B, MUD, mud * .7); B = B * (1 - .62 * (1 - ao) ** 1.0)[..., None]
        B[far] = (A * (1 + .04 * n1 + .03 * n2)[..., None])[far]
        save(f'paint_{q}', B, 90); B1 = half(B); save(f'paint_{q}_lod1', B1, 88); save(f'paint_{q}_lod2', half(B1), 88)
    R = np.clip(.36 + .035 * n1 + .30 * dust + .4 * mud + .18 * seam + .15 * bare + .06 * run, .22, .95); R[far] = .78; M = bare * .5; x0 = RECT['far'][0] + 480
    R[(xx >= x0) & (xx < x0 + 118) & far] = .12; o = half(orm(R, M)); save('livery_orm', o, 85); save('livery_orm_lod1', half(o), 85)
    h = (H - .5) * 1.0 + n1 * .010 + st * .004 - chip * .10 - bare * .06 + n2 * .004; nm = K.normal_from(h, 1.6); save('livery_n', nm, 90); save('livery_n_lod1', half(nm), 88)
CL = {  # colour (display values), roughness, metal, rust, dust
 'F_steel': ((.115, .112, .108), .62, .3, .30, 1), 'F_axle': ((.10, .092, .082), .70, .3, .25, 1.2), 'F_rust': ((.30, .17, .10), .85, .3, .6, .7), 'F_galv': ((.50, .50, .48), .45, .85, .35, .6), 'F_guard': ((.80, .78, .70), .5, 0, .30, .8),
 'F_wood': ((.42, .30, .20), .85, 0, 0, .6), 'F_black': ((.075, .075, .078), .55, 0, 0, .6), 'F_dash': ((.20, .19, .175), .7, 0, 0, .3), 'F_lining': ((.45, .41, .34), .85, 0, 0, .2), 'F_seat': ((.36, .10, .10), .6, 0, 0, .3), 'F_shirt': ((.55, .66, .76), .88, 0, 0, .05),
 'F_skin': ((.42, .27, .19), .55, 0, 0, 0), 'F_hair': ((.055, .045, .042), .6, 0, 0, 0), 'F_trouser': ((.22, .21, .22), .9, 0, 0, .1), 'F_flap': ((.075, .073, .070), .82, 0, 0, 1.3), 'F_tyre': ((.085, .082, .080), .88, 0, 0, 1.2), 'F_tank': ((.33, .36, .37), .42, .3, .22, .9),
 'F_rim': ((.60, .59, .55), .5, .25, .38, 1.0), 'F_hub': ((.60, .13, .09), .45, 0, .15, .9), 'F_hubring': ((.88, .70, .20), .45, 0, .1, .7), 'F_stud': ((.42, .40, .37), .45, .8, .4, .6), 'F_drum': ((.13, .115, .10), .8, .3, .5, 1), 'F_void': ((.022, .022, .022), .95, 0, 0, .1),
 'F_rope': ((.70, .60, .42), .95, 0, 0, .3), 'F_marigold': ((.93, .52, .06), .85, 0, 0, .1), 'F_white': ((.92, .90, .82), .85, 0, 0, .1), 'F_tassel_black': ((.05, .045, .045), .9, 0, 0, .3), 'F_tassel_red': ((.70, .09, .10), .9, 0, 0, .2),
 'F_chrome': ((.74, .74, .73), .16, 1, .05, .3), 'F_amber': ((.85, .38, .04), .2, 0, 0, .1), 'F_tarp': ((.24, .35, .30), .8, 0, 0, .5)}
if step == 'frame':
    names = json.load(open(os.path.join(C, 'classes.json'))); L = lambda n: np.load(os.path.join(C, n + '.npy')).astype(np.float32)
    ID = np.clip(np.round(L('EMIT')[..., 0] * 64 - .5), 0, len(names) - 1).astype(int); P = L('POSITION'); Nn = L('NORMAL') * 2 - 1; ao = np.clip(blur(L('AO'), 1), 0, 1); tab = np.array([[*CL[n][0], *CL[n][1:]] for n in names], np.float32); V = tab[ID]; log('loaded', names)
    nz = {s: K.noise(256, b, s, 2) for s, b in ((61, 1.0), (62, .5))}
    def n3(f, s):
        q = (P * f * 256).astype(int) % 256; a = nz[s]; return (a[q[..., 0], q[..., 1]] + a[q[..., 1], q[..., 2]] + a[q[..., 2], q[..., 0]]) / 1.73
    a = n3(.9, 61); b = n3(3.1, 62); wh = P[..., 0] > 10; z = np.where(wh, .45, P[..., 2]); up = np.where(wh, .15, np.clip(Nn[..., 2], 0, 1))
    rust = s01(a * .55 + b * .45 + (1 - ao) * .5, 2.3 - 3.6 * V[..., 5], 3.0 - 3.6 * V[..., 5]) * (V[..., 5] > .02)
    dust = np.clip(V[..., 6] * (.10 + .50 * s01(1.25 - z, 0, 1.0) + .22 * up) * (1 + .35 * a + .2 * b), 0, .85)
    col = V[..., :3] * (1 + .05 * a + .05 * b)[..., None]; r1 = np.array((.36, .19, .10)) * (1 + .15 * b)[..., None]; col = col * (1 - rust[..., None] * .85) + r1 * rust[..., None] * .85
    grease = (V[..., 1:2] * 0)[..., 0]; col = lerp(col, np.array(DUST) * .80, dust * .85); col = col * (.30 + .70 * ao)[..., None]
    R = np.clip(V[..., 3] + .25 * rust + .30 * dust + .03 * b, .1, 1); M = V[..., 4] * (1 - .8 * rust) * (1 - .8 * dust); save('frame', col, 88); save('frame_orm', half(orm(R, M)), 82)
if step == 'small':
    n = 1024; a = K.noise(n, 1.0, 71, 2); f = K.noise(n, .4, 72, 60); w1 = K.noise(n, 2.2, 73, 3, 90, (1, 2)); w2 = K.noise(n, 2.4, 74, 3, 80, (1.5, 1)); v, u = np.mgrid[0:n, 0:n] / n; bay = ((u - .01) / .98) * 7
    val = np.exp(-(np.abs(bay - np.round(bay)) / .06) ** 2); fold = np.abs(w1) ** .7 * np.sign(w1); wr = blur(np.sin(u * 150 + 2.2 * w2 + 5 * np.cos(v * 9)) * np.clip(1 - np.abs(bay - np.round(bay)) / .30, 0, 1) * np.clip(np.abs(v - .5) * 2.4 - .1, 0, 1), 2); h = fold * .10 + w2 * .16 - val * .35 + wr * .055 + f * .002
    for k in range(1, 5): h += .10 * (np.abs(v - k / 5) < .004)
    c = np.array(CL['F_tarp'][0]) * (1 + .05 * a + .02 * f)[..., None]; cr = blur(np.clip(-(np.roll(h, -6, 1) + np.roll(h, 6, 1) + np.roll(h, 6, 0) + np.roll(h, -6, 0) - 4 * h) * -2.2, -1, 1), 2); c = c * (1 + .16 * np.clip(cr, -1, .5))[..., None]
    for px, py, sx, sy, cc in ((.33, .36, .035, .07, (.20, .33, .42)), (.70, .58, .05, .06, (.34, .36, .27)), (.52, .22, .025, .05, (.42, .27, .20))):
        m = (np.abs(u - px) < sx) & (np.abs(v - py) < sy); c[m] = np.array(cc) * (1 + .08 * a[m] + .05 * f[m])[:, None]; e = m & ~((np.abs(u - px) < sx - .003) & (np.abs(v - py) < sy - .005)); c[e] *= .6; h[m] += .06
    c = lerp(c, DUST, np.clip(.20 + .13 * a + .25 * np.exp(-((v - .5) / .16) ** 2), 0, .6)) * (1 - .35 * val)[..., None]; c *= (1 - .3 * np.clip(np.abs(v - .5) * 2 - .82, 0, .18) / .18)[..., None]
    save('tarp', c, 88); save('tarp_n', K.normal_from(h + f * .006, 5.0), 88); TP = half(half(c))
    # tyre: u four times round, v over the section
    W, Hh = 1024, 512; v, u = np.mgrid[0:Hh, 0:W].astype(float); u /= W; v = (v + .5) / Hh * 2 - 1; av = np.abs(v); g = np.tile(K.noise(512, .8, 75, 6), (1, 2)); X = np.ones((Hh, W)); tr = .235
    zig = lambda p, amp: amp * (np.abs(((u * 12 + p) % 1) * 2 - 1) * 2 - 1)
    for c0, wd in ((0, .010), (.085, .012), (-.085, .012)): X = np.minimum(X, np.clip((np.abs(v - c0 - zig(0 if c0 >= 0 else .5, .014)) - wd) / .006, 0, 1))
    lug = np.clip((np.abs(((u * 12) % 1) - .5) - .11) / .04, 0, 1); X = np.where((av > .140) & (av < tr + .02), np.minimum(X, lug), X); X = np.where(av > tr, .55 + .10 * np.clip(np.sin(av * 95), .4, 1) + .06 * ((av > .60) & (av < .63)), X); X = np.where((av > .33) & (av < .50), X + .05 * (np.abs(((u * 6) % 1) - .5) < .35) * 0, X)
    col = .075 + .055 * (X > .8) * (av < tr) + .012 * g; du = np.clip(.18 + .10 * g + .25 * (X < .5) * (av < tr) + .16 * (av > tr) * np.clip(1.4 - av, 0, 1), 0, .7); B = lerp(np.repeat(col[..., None], 3, 2), np.array(DUST) * .72, du); save('tyre', B, 88); save('tyre_n', K.normal_from(X * .9 + g * .012, 2.6), 88)
    S = load(os.path.join(C, 'lorry_sign.png')); g = K.noise(1024, 1.0, 76, 3); s2 = K.noise(1024, .75, 77, 5, 400, (1, 20)); save('sign', lerp(S * .93 + .02, DUST, np.clip(.10 + .07 * g + .05 * s2, 0, .4)), 92)
    # middle distance: one small sheet. left half: a row for every class, u = height above the road; right: tarpaulin and tyre
    n = sorted(CL); P = np.zeros((512, 1024, 3)); O = np.zeros((512, 1024, 3)); O[..., 0] = 1; O[..., 1] = .85; z = np.linspace(0, 3.3, 512)
    for i, k in enumerate(n):
        q = CL[k]; d = np.clip(q[4] * (.14 + .50 * s01(1.25 - z, 0, 1)), 0, .8)[:, None]; c = np.array(q[0]) * (1 - q[3] * .5) + np.array((.36, .19, .10)) * q[3] * .5; c = c * (1 - d) + np.array(DUST) * .8 * d; c = c * (.55 + .45 * s01(z, .5, 1.3))[:, None] if k in ('F_steel', 'F_axle', 'F_rust', 'F_drum', 'F_flap', 'F_wood') else c; P[i * 16:i * 16 + 16, :512] = c[None]; O[i * 16:i * 16 + 16, :512, 1] = min(1, q[1 + 0] + .15); O[i * 16:i * 16 + 16, :512, 2] = q[2 + 0] * .8
    P[256:, 512:] = np.repeat(TP, 2, 1); P[:256, 512:] = half(B); save('mid', P, 90); save('mid_orm', half(O), 85); json.dump(n, open(os.path.join(C, 'classes1.json'), 'w'))
