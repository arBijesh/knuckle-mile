"""How much of the crown is covered, and in what colour, where the light mesh hands over to the flat picture. Works out the
sums of plant_card and plant_far.gdshader with smaller picture sizes, because Cycles does not know those:
blender -b -P tools/modeling/palms_tea_match.py -- <work dir> [plant,plant] [picture out] [match] [fresh]
match  first colours palm_far.png to fit (fresh: after a new 'trees' run)."""
import numpy as np, json, math, os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import palms_tea as K
A = sys.argv[sys.argv.index('--') + 1:]; W = A[0]; IDS = A[1].split(',') if len(A) > 1 else ['palm0', 'palm1', 'palm2', 'palmyra']
D = json.load(open(f'{W}/palms.json')); PI = math.pi
def pyramid(a):
    out = [a.astype(np.float32)]
    while min(out[-1].shape[:2]) > 1: b = out[-1]; b = b[:b.shape[0] // 2 * 2, :b.shape[1] // 2 * 2]; out.append((b[::2, ::2] + b[1::2, ::2] + b[::2, 1::2] + b[1::2, 1::2]) / 4)
    return out
TEX = {}
def tex(n):
    if n not in TEX:
        import bpy; im = bpy.data.images.load(f'{W}/{n}.png'); im.colorspace_settings.name = 'Non-Color'; a = np.empty(im.size[0] * im.size[1] * 4, np.float32); im.pixels.foreach_get(a); a = a.reshape(im.size[1], im.size[0], 4)[::-1].copy()
        if not n.endswith('_n'): a[..., :3] = K.lin(a[..., :3] * 255)
        TEX[n] = pyramid(a)
    return TEX[n]
def bil(a, u, v):
    h, w = a.shape[:2]; x = np.clip(u * w - .5, 0, w - 1.001); y = np.clip(v * h - .5, 0, h - 1.001); i, j = x.astype(int), y.astype(int); f, g = (x - i)[:, None], (y - j)[:, None]; i2, j2 = np.minimum(i + 1, w - 1), np.minimum(j + 1, h - 1)
    return (a[j, i] * (1 - f) + a[j, i2] * f) * (1 - g) + (a[j2, i] * (1 - f) + a[j2, i2] * f) * g
def sample(p, u, v, du, dv, bias):
    """du, dv: change of (u, v) per dot across and up; up to four looks along the longer one. Returns colour and the shader's own lod"""
    h, w = p[0].shape[:2]; s = np.array([w, h]); la, lb = np.linalg.norm(du * s), np.linalg.norm(dv * s); big, small, ax = max(la, lb), min(la, lb), du if la > lb else dv; n = int(np.clip(math.ceil(big / max(small, 1e-6)), 1, 4)); lod = np.clip(math.log2(max(big / n, small, 1e-6)) + bias, 0, len(p) - 2); i = int(lod); f = lod - i; out = 0
    for k in range(n): o = ax * ((k + .5) / n - .5); out = out + bil(p[i], u + o[0], v + o[1]) * (1 - f) + bil(p[i + 1], u + o[0], v + o[1]) * f
    return out / n, max(0., math.log2(max(big, 1e-6)))
SUN = [K.unit(np.array(q, float)) for q in ((.5, .8, .6), (-.7, .7, .3), (.1, .7, -.7))]
def lit(col, n): return sum(col * (.45 + 1.5 * np.maximum(n @ s, 0)[:, None] + 1.5 * np.array([.75, .8, .3]) * (1 - np.maximum(n @ s, 0))[:, None]) for s in SUN) / 3
def draw(P, U, T, atlas, ppm, w, h, jit, C=None, N=None, nmap=None, frame=None):
    """P in view space (right, up, towards the eye); returns covered dots, light and height"""
    Z = np.full((h, w), -1e9); O = np.zeros((h, w, 3)); hit = np.zeros((h, w), bool); X = P[:, 0] * ppm + w / 2 + jit[0]; Y = P[:, 1] * ppm + jit[1]
    for t in T:
        x, y = X[t], Y[t]; x0, x1, y0, y1 = max(0, int(x.min())), min(w, int(x.max()) + 2), max(0, int(y.min())), min(h, int(y.max()) + 2); d = (x[1] - x[0]) * (y[2] - y[0]) - (x[2] - x[0]) * (y[1] - y[0])
        if x1 <= x0 or y1 <= y0 or abs(d) < 1e-9: continue
        gx, gy = np.meshgrid(np.arange(x0, x1), np.arange(y0, y1)); px, py = gx.ravel() + .5, gy.ravel() + .5; b = ((px - x[0]) * (y[2] - y[0]) - (x[2] - x[0]) * (py - y[0])) / d; c = ((x[1] - x[0]) * (py - y[0]) - (px - x[0]) * (y[1] - y[0])) / d; ok = (b >= 0) & (c >= 0) & (b + c <= 1)
        if not ok.any(): continue
        B = np.stack([1 - b - c, b, c], 1)[ok]; gx, gy = gx.ravel()[ok], gy.ravel()[ok]; z = B @ P[t, 2]; uv = B @ U[t]; e1, e2 = U[t[1]] - U[t[0]], U[t[2]] - U[t[0]]; du = (e1 * (y[2] - y[0]) - e2 * (y[1] - y[0])) / d; dv = (e2 * (x[1] - x[0]) - e1 * (x[2] - x[0])) / d
        s, lod = sample(tex(atlas), uv[:, 0], uv[:, 1], du, dv, -.5 if C is not None else 0.); on = (s[:, 3] * (1 + lod * .22) >= .4) & (z > Z[gy, gx])
        if not on.any(): continue
        if C is not None: k = B @ C[t]; col = s[:, :3] * ((.78 + .44 * k[:, 1]) * k[:, 0])[:, None]; n = B @ N[t]; n /= np.linalg.norm(n, axis=1, keepdims=True)
        else: q, _ = sample(tex(nmap), uv[:, 0], uv[:, 1], du, dv, 0.); q = q[:, :2] * 2 - 1; col = s[:, :3]; n = np.stack([q[:, 0], q[:, 1], np.sqrt(np.maximum(1 - (q ** 2).sum(1), 0))], 1) @ frame
        gx, gy = gx[on], gy[on]; Z[gy, gx] = z[on]; hit[gy, gx] = True; O[gy, gx] = lit(col, n)[on]
    return hit, O
def both(k, ppm, views=8, jits=2, lods=(1,), keep=False):
    top = D['plants'][k]['lods'][1]; p = np.array(top['v']).reshape(-1, 3); H = p[:, 1].max(); wide = np.hypot(p[:, 0], p[:, 2]).max() + .4; w, h = int(wide * 2 * ppm) + 4, int((H + .5) * ppm) + 2; cut = int(H * (.80 if k == 'palmyra' else .55) * ppm); res = {}; pics = []
    name = next(f for f, v in D['far'].items() if any(e['id'] == k for e in v)); rows = D['far'][name]; i = next(j for j, e in enumerate(rows) if e['id'] == k); e = rows[i]
    for l in [*lods, 'flat']:
        A = B = 0; S = np.zeros(3); Q = np.zeros(3)
        for v in range(views):
            a = 2 * PI * v / views + .1; f = np.array([math.sin(a), 0, math.cos(a)]); r = np.array([f[2], 0, -f[0]]); R = np.stack([r, [0, 1, 0], f]); q = round(a / (PI / 4)) % 8; m = q % 4; t = -1 if q > 3 else 1
            for j in range(jits):
                jit = (.5 * j + .13, .37 * j)
                if l == 'flat':
                    s = e['size']; x = np.array([-.5, -.5, .5, .5]) * s; y = np.array([0, 1, 1, 0]) * s; P = np.stack([(x + e['mid'][m]) * t, y, x * 0], 1); u = np.array([0, 0, 1, 1.]); vv = np.array([1, 0, 0, 1.]); U = np.stack([(m + .5 + (u - .5) * .99) / 4, (i + .005 + vv * .995) / len(rows)], 1); hit, O = draw(P, U, np.array([[0, 1, 2], [0, 2, 3]]), name, ppm, w, h, jit, nmap=name + '_n', frame=np.stack([r * t, [0, 1, 0], f]))
                else: L = D['plants'][k]['lods'][l]; P, N = (np.array(L[c]).reshape(-1, 3) for c in 'vn'); hit, O = draw(P @ R.T, np.array(L['u']).reshape(-1, 2), np.array(L['i']).reshape(-1, 3), D['plants'][k]['atlas'] + '_atlas', ppm, w, h, jit, np.array(L['c']).reshape(-1, 4), N)
                A += hit[cut:].sum(); S += O[cut:][hit[cut:]].sum(0); low = int(cut * .8); B += hit[:low].sum(); Q += O[:low][hit[:low]].sum(0)
                if v in (0, 3) and j == 0: g = np.where(hit[..., None], O, [.35, .5, .7]); pics.append(g[::-1])
        res[l] = (A / views / jits / ppm ** 2, S / max(A, 1), Q / max(B, 1))
    return res, pics
def bleed(a):
    """leaf colour into every empty dot, or the small sizes mix in black"""
    m = (a[..., 3:] > .5).astype(np.float32); lv = [np.concatenate([a[..., :3] * m, m], -1)]
    while min(lv[-1].shape[:2]) > 3: b = lv[-1]; lv.append((b[::2, ::2] + b[1::2, ::2] + b[::2, 1::2] + b[1::2, 1::2]) / 4)
    f = lv[-1][..., :3] / np.maximum(lv[-1][..., 3:], 1e-6)
    for b in lv[-2::-1]: f = np.repeat(np.repeat(f, 2, 0), 2, 1); f = np.where(b[..., 3:] > .002, b[..., :3] / np.maximum(b[..., 3:], 1e-6), f)
    return np.concatenate([np.where(m > 0, a[..., :3], f), a[..., 3:]], -1)
def match(ids, want=.96):
    """colours each row of the flat picture until its crown is as bright as the light mesh at the hand-over (115 m, no shadow
    falls there: SHADOW_REACH is 100 m). Works on palm_far_raw.png, so it can run again and again"""
    raw = f'{W}/palm_far_raw.png'; far = f'{W}/palm_far.png'
    if not os.path.exists(raw) or 'fresh' in A: os.replace(far, raw)
    a = K.load(raw); rows = D['far']['palm_far']; h = a.shape[0] // len(rows); g = lambda x: np.where(x <= .0031308, x * 12.92, 1.055 * np.clip(x, 0, 1) ** (1 / 2.4) - .055)
    for i in range(len(rows)): a[i * h:(i + 1) * h] = bleed(a[i * h:(i + 1) * h])
    lin = K.lin(a[..., :3] * 255); leaf = (a[..., 1] > a[..., 0] * 1.05)[..., None]; mul = np.ones((len(rows), 2, 3)); K.store(far, a)   # leaves and trunk apart
    for turn in range(3):
        TEX.pop('palm_far', None)
        for i, e in enumerate(rows):
            if e['id'] in ids: r = both(e['id'], 9.5, jits=1)[0]; mul[i] *= np.stack([r[1][c] / r['flat'][c] * want for c in (1, 2)])
        m = np.repeat(mul, h, 0)[:, None]; a[..., :3] = g(lin * np.where(leaf, m[:, :, 0], m[:, :, 1])); K.store(far, a); print('COLOUR', mul.round(3).tolist(), flush=True)
    TEX.pop('palm_far', None)
if __name__ == '__main__':
    allp = []
    if 'match' in A: match(IDS)
    for k in IDS:
        for ppm in ((9.5, 7., 5.) if 'close' not in A else (30.,)):
            res, pics = both(k, ppm); a, b = res[1], res['flat']; lum = lambda c: c @ [.2126, .7152, .0722]
            print(f'MATCH {k} {ppm} dots/m  crown m2 light {a[0]:.1f} flat {b[0]:.1f} ({b[0] / a[0] - 1:+.0%})  light {lum(a[1]):.4f} flat {lum(b[1]):.4f} ({lum(b[1]) / lum(a[1]) - 1:+.0%})  rgb x{np.round(a[1] / b[1], 3)}  trunk x{np.round(a[2] / b[2], 2)}', flush=True)
            if ppm in (9.5, 30.): allp += pics
    if len(A) > 2 and A[2] != 'match':
        import bpy; h = max(p.shape[0] for p in allp); row = np.concatenate([np.pad(p, ((h - p.shape[0], 0), (0, 4), (0, 0)), constant_values=.3) for p in allp], 1); n = len(allp) // 2; row = np.repeat(np.repeat(row, 2, 0), 2, 1)
        im = bpy.data.images.new('m', row.shape[1], row.shape[0]); o = np.ones((*row.shape[:2], 4), np.float32); o[..., :3] = np.clip(row[::-1], 0, 1) ** (1 / 2.2); im.pixels.foreach_set(o.ravel()); im.filepath_raw = A[2]; im.file_format = 'PNG'; im.save()
