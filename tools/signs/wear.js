// Turns a freshly painted board into one that has hung outside for years.
// Every look gives colour (with alpha) plus a second picture: slope x, slope y, roughness, glow.
'use strict';
const LOOK = {
  //      fade grain dirt  drip  dust chip rust  wob  rough
  flex:  { fade: .22, grain: .012, dirt: .30, drip: .30, dust: .30, chip: 0, wob: 0, rough: .42 },
  tin:   { fade: .26, grain: .045, dirt: .34, drip: .42, dust: .38, chip: 1, wob: .055, rough: .50 },
  wood:  { fade: .30, grain: .06, dirt: .36, drip: .35, dust: .36, chip: 1.1, wob: .06, rough: .72 },
  wall:  { fade: .34, grain: .07, dirt: .40, drip: .50, dust: .34, chip: 1.2, wob: .13, rough: .88 },
  road:  { fade: .12, grain: .012, dirt: .22, drip: .30, dust: .34, chip: .55, wob: 0, rough: .36 },
  stone: { fade: .22, grain: .06, dirt: .40, drip: .42, dust: .40, chip: 1.0, wob: .09, rough: .86 },
  lit:   { fade: .10, grain: .008, dirt: .16, drip: .16, dust: .20, chip: 0, wob: 0, rough: .24 },
  chalk: { fade: .05, grain: .05, dirt: .20, drip: .10, dust: .30, chip: .3, wob: .05, rough: .85 },
  led:   { fade: 0, grain: 0, dirt: .10, drip: .10, dust: .18, chip: 0, wob: 0, rough: .22 },
  ink:   { fade: .05, grain: .05, dirt: .10, drip: 0, dust: .05, chip: .5, wob: .04, rough: .80 },
};
function screws(s, w, h) { // centimetres
  const o = [], r = rng(hash(s.id) + 5), row = (y, n, x0) => { for (let i = 0; i < n; i++) o.push([mix(x0, w - x0, n > 1 ? i / (n - 1) : .5) + (r() - .5) * .6, y + (r() - .5) * .5]); };
  switch (s.kind) {
    case 'ad': if (s.look === 'tin') for (const y of [4, 100, 200, 296]) row(y, 8, 5); break;
    case 'fascia': if (s.look !== 'lit') { row(2.0, 6, 5); row(h - 2.0, 6, 5); } break;
    case 'gantry': row(5, 4, 60); row(h - 5, 4, 60); row(h / 2, 2, 4); break;
    case 'tail': row(2.6, 5, 3); row(h - 2.6, 5, 3); break;
    case 'tea': row(2, 4, 3); row(h - 2, 4, 3); break;
    case 'wayside': case 'bend': case 'busside': row(5, 2, 5); row(h - 5, 2, 5); break;
    case 'arrow': o.push([w / 2, 6], [w / 2, h - 6]); break;
    case 'caution': if (s.shape === 'plate') { row(7, 2, 9); row(h - 7, 2, 9); } else o.push([w / 2, 13], [w / 2, 74.5], [w / 2, 91.5], [w / 2, h - 2.4]); break;
    case 'prices': case 'note': o.push([w / 2, 1.8]); break;
    case 'label': if (!s.id.startsWith('auto')) row(h / 2, 2, 1.6); break; }
  return o;
}
const HEAD = { ad: 1.1, fascia: .8, gantry: 2.0, tail: .8, tea: .8, wayside: .7, bend: 1.1, arrow: 1.2, caution: 1.2, busside: .5, prices: .6, note: .5, label: .4 };
const RUSTC = [[96, 44, 20], [142, 74, 32], [62, 30, 18]];

/** src: painted ImageData of the board; returns colour and the second picture at the same size. */
function weather(s, src, W, H, ppc) {
  const K = LOOK[s.look], d = src.data, R = hash(s.id), r0 = (R % 997) / 997, r1 = (R % 613) / 613, w = W / ppc, h = H / ppc, out = new Uint8ClampedArray(W * H * 4), hgt = new Float32Array(W * H), rough = new Float32Array(W * H), glow = new Uint8Array(W * H);
  const tinny = s.look === 'tin', wall = s.look === 'wall', flex = s.look === 'flex', lit = s.look === 'lit', stone = s.look === 'stone', wood = s.look === 'wood', road = s.look === 'road', led = s.look === 'led', inkL = s.look === 'ink';
  // rust under each screw and the screw heads, drawn once: red = stain, green = head, blue = pressed-in metal round it
  const hd = (HEAD[s.kind] || 1), L = screws(s, w, h), cv = new OffscreenCanvas(W, H), c = cv.getContext('2d', { willReadFrequently: true }); c.fillStyle = '#000'; c.fillRect(0, 0, W, H); c.scale(ppc, ppc); c.globalCompositeOperation = 'lighter'; const q = rng(R + 9);
  for (const [x, y] of L) { const len = (road ? 10 : 16) * hd * (.4 + q() * 1.2), wd = hd * (.7 + q() * .7), g = c.createLinearGradient(0, y, 0, y + len); g.addColorStop(0, `rgba(${190 * (.45 + q() * .55) | 0},0,0,1)`); g.addColorStop(1, 'rgba(0,0,0,1)'); c.fillStyle = g; c.filter = `blur(${.28 * hd * ppc}px)`; poly(c, [[x - wd * .55, y], [x + wd * .55, y], [x + wd * .22, y + len], [x - wd * .22, y + len]]); c.fill(); c.filter = 'none'; disc(c, x, y, hd * 2.3, rgrad(c, x, y, hd * 2.3, 'rgba(150,0,200,1)', 'rgba(60,0,90,1)', 'rgba(0,0,0,1)')); disc(c, x, y, hd * .62, '#00ff00'); }
  const aux = c.getImageData(0, 0, W, H).data, dust = s.venue === 'saltpan' ? [214, 205, 188] : s.venue === 'cutter' ? [176, 122, 86] : s.venue === 'pinehollow' ? [126, 124, 100] : [176, 154, 122];
  const seam = tinny && w > 130 ? 122 : wood ? h / Math.max(2, Math.round(h / 20)) : flex && w > 300 ? w / 2.5 : 0, wob = K.wob * ppc; // wobble of a hand-held brush, in dots
  for (let y = 0; y < H; y++) { const v = y / ppc, vn = v / h; for (let x = 0; x < W; x++) { const u = x / ppc, i = y * W + x, p = i * 4, nu = u / 100 + r0, nv = v / 100 + r1;
    const soft = S(N.soft, nu * .31, nv * .31), mid = S(N.b, nu * 1.1, nv * 1.1), rg = S(N.rough, nu * 2.1, nv * 2.1), fine = S(N.fine, nu * 3.3, nv * 3.3);
    let sx = x, sy = y; if (wob) { sx += (S(N.b, nu * 2.6, nv * 2.6) - .5) * wob * 5; sy += (S(N.b, nu * 2.6 + .37, nv * 2.6 + .61) - .5) * wob * 5; }
    sx = clamp(sx, 0, W - 1.001); sy = clamp(sy, 0, H - 1.001); const X = sx | 0, Y = sy | 0, fx = sx - X, fy = sy - Y, a = (Y * W + X) * 4, b = a + 4, e = a + W * 4, f = e + 4, wa = (1 - fx) * (1 - fy), wb = fx * (1 - fy), we = (1 - fx) * fy, wf = fx * fy;
    let r, g, bl, al; if (d[a + 3] + d[b + 3] + d[e + 3] + d[f + 3] === 1020) { r = d[a] * wa + d[b] * wb + d[e] * we + d[f] * wf; g = d[a + 1] * wa + d[b + 1] * wb + d[e + 1] * we + d[f + 1] * wf; bl = d[a + 2] * wa + d[b + 2] * wb + d[e + 2] * we + d[f + 2] * wf; al = 1; }
    else { const A = d[a + 3] * wa, B = d[b + 3] * wb, E = d[e + 3] * we, F = d[f + 3] * wf, T = A + B + E + F; al = T / 255; if (T > .5) { r = (d[a] * A + d[b] * B + d[e] * E + d[f] * F) / T; g = (d[a + 1] * A + d[b + 1] * B + d[e + 1] * E + d[f + 1] * F) / T; bl = (d[a + 2] * A + d[b + 2] * B + d[e + 2] * E + d[f + 2] * F) / T; } else { r = d[p]; g = d[p + 1]; bl = d[p + 2]; } }
    let hh = 0, ro = K.rough, gl = 0; const lum = r * .3 + g * .59 + bl * .11;
    if (lit) gl = 1; if (led) gl = r > 120 ? 1 : 0;
    // sun: colours go pale and grey, more at the top
    const fd = K.fade * (.35 + soft * .9) * (1.15 - vn * .4); r = mix(r, lum * .55 + 98, fd); g = mix(g, lum * .55 + 98, fd); bl = mix(bl, lum * .55 + 95, fd);
    // brush marks or print grain
    if (K.grain) { const br = tinny || wood || stone || wall ? S(N.fine, nu * .55, nv * 7.3) * .6 + S(N.rough, nu * .5, nv * 5.1) * .4 - .5 : fine - .5, m = 1 + br * K.grain * 2.6 + (soft - .5) * .10; r *= m; g *= m; bl *= m; hh += br * (tinny || wall || stone || wood ? .016 : .003); ro += br * .12; }
    // wood planks, joins between sheets, welded cloth strips
    if (seam) { const t = wood ? v : u, k = Math.abs(((t + seam / 2) % seam) - seam / 2), near = Math.exp(-((k / (flex ? .5 : .22)) ** 2)); if (t > seam * .4 && t < (wood ? h : w) - seam * .4) { const m = 1 - near * (flex ? .10 : .55); r *= m; g *= m; bl *= m; hh -= near * (flex ? -.03 : .10); } if (wood) { const gr = S(N.rough, nu * .35, nv * 4.2); hh += gr * .04; const m = .90 + gr * .2; r *= m; g *= m; bl *= m; } }
    // cloth: soft pulls from its lashings and slack folds
    if (flex) { const sl = S(N.soft, nu * .13 + nv * .05, nv * .09), dx = Math.min(u, w - u), dy = Math.min(v, h - v), ed = Math.min(dx, dy), cr = Math.sin((u * .8 + v * 1.1 * (u < w / 2 ? 1 : -1)) * .16 + sl * 9) * Math.exp(-Math.min(dx, 160) / 42) * Math.exp(-Math.min(dy, 160) / 60); hh += sl * 5.2 + cr * .34; const m = 1 + cr * .06 + (sl - .5) * .08; r *= m; g *= m; bl *= m;
      const eu = Math.abs(((u + 25) % 50) - 25), ev = Math.abs(((v + 25) % 50) - 25), er = Math.min(Math.hypot(eu, dy - 2.6), Math.hypot(ev, dx - 2.6)); if (w > 300) { if (er < 1.0) { const q = er < .55 ? 22 : 150 + (rg - .5) * 60; r = q; g = q * .97; bl = q * .92; hh -= er < .55 ? .2 : -.08; } else if (er < 2.6) { const m = .86 + er * .05; r *= m; g *= m; bl *= m; } if (ed < 5.4 && ed > 5.0) { r *= .9; g *= .9; bl *= .9; } } }
    if (tinny && w > 70) hh += S(N.soft, nu * .55, nv * .75) * 1.1; if (road) hh += soft * .5; // sheet metal is never flat
    // chips: paint lets go near edges, joins and screws; under it primer, then rust or plaster
    const A = p, st = aux[A] / 255, head = aux[A + 1] / 255, press = aux[A + 2] / 255; if (K.chip && al > .02) {
      const ed = Math.min(u, w - u, v, h - v), edge = Math.exp(-ed / (w > 200 ? 3.2 : 1.6)) * (w > 130 ? .16 : .11), low = stone || wall ? step(.55, 1, vn) * .10 : 0, seamy = seam && tinny ? Math.exp(-Math.abs(((u + seam / 2) % seam) - seam / 2) / 1.4) * .10 : 0;
      let n = rg * .52 + mid * .30 + fine * .18 + (edge + low + seamy + press * .16) * Math.min(1, K.chip) + (K.chip - 1) * .03 - (road ? .035 : 0); const T = .735, e1 = step(T, T + .012, n), e0 = step(T - .055, T, n);
      if (wall || stone) { const ck = S(N.crack, nu * .8, nv * .8), line = step(.028, .006, ck) * step(.55, .72, mid); r *= 1 - line * .5; g *= 1 - line * .5; bl *= 1 - line * .5; hh -= line * .08; }
      if (wall) { al *= 1 - e1; al *= 1 - step(.60, .74, S(N.fine, nu * 6, nv * 6)) * .55 * step(.42, .62, soft); hh += .02 * al; r *= 1 + e0 * .05; }
      else if (stone) { const q = 150 + fine * 46; r = mix(r, q, e1); g = mix(g, q * .96, e1); bl = mix(bl, q * .88, e1); hh -= e1 * .16; }
      else if (inkL) al *= 1 - e1;
      else { const e2 = step(T + .010, T + .03, n), rc = S(N.rough, nu * 5, nv * 5), q0 = RUSTC[rc > .5 ? 1 : 0], q1 = RUSTC[rc > .5 ? 0 : 2], t = Math.abs(rc - .5) * 2, base = wood ? [118 + fine * 50, 92 + fine * 40, 66 + fine * 28] : [mix(q0[0], q1[0], t), mix(q0[1], q1[1], t), mix(q0[2], q1[2], t)], prim = wood ? base : road ? [150, 154, 156] : [150, 136, 122];
        if (road) { base[0] = mix(base[0], 128, .45); base[1] = mix(base[1], 128, .45); base[2] = mix(base[2], 126, .45); }
        const halo = e0 * (1 - e1) * (wood ? .12 : .34); r = mix(r, r * .55 + 66, halo); g = mix(g, g * .5 + 26, halo); bl = mix(bl, bl * .45 + 10, halo); r = mix(mix(r, prim[0], e1), base[0], e2); g = mix(mix(g, prim[1], e1), base[1], e2); bl = mix(mix(bl, prim[2], e1), base[2], e2); hh -= e1 * .05 - e2 * rc * .05; ro = mix(ro, .92, e1); } }
    if (st > .01 && !wall) { const k = clamp(st * (.55 + rg * .9)) * .85; r = mix(r, r * .42 + 62, k); g = mix(g, g * .36 + 26, k); bl = mix(bl, bl * .30 + 9, k); ro = mix(ro, .8, k); }
    hh -= press * .10; if (head > .3) { const q = 92 + rg * 70; r = q * 1.06; g = q * .82; bl = q * .66; hh += .28; ro = .7; }
    // water carries dirt down from the top edge and from the letters' own ledges
    const nw = u / (55 + w * .09) + r1, dr = S(N.b, nw * 3.1, nv * .12), dr2 = S(N.fine, nw * .8, nv * .03 + .3), where = S(N.soft, nw * .7, .3 + nv * .05), run = step(.50, .95, dr * .62 + dr2 * .38 + (where - .5) * .7) * K.drip * (1.1 - vn * .8) * (.35 + where); r *= 1 - run * .62; g *= 1 - run * .66; bl *= 1 - run * .72; ro += run * .12;
    const gr = step(.45, .85, mid * .5 + soft * .5) * K.dirt * .5; r *= 1 - gr * .55; g *= 1 - gr * .60; bl *= 1 - gr * .68;
    // dust settles low, in the rim and wherever it is rough
    const ed2 = Math.min(u, w - u, v, h - v), rim = Math.exp(-ed2 / 2.2) * .35, du = clamp(K.dust * (.16 + soft * .38 + step(.55, 1, vn) * .75 * (.4 + mid) + rim) * (.65 + fine * .7)) * (gl && !led ? .8 : 1); r = mix(r, dust[0], du * .72); g = mix(g, dust[1], du * .72); bl = mix(bl, dust[2], du * .72); ro = mix(ro, .93, du * .9);
    if (stone && s.kind === 'stone') { const soil = step(.80 + (mid - .5) * .16, .99, vn) * .8; r = mix(r, dust[0] * .62, soil); g = mix(g, dust[1] * .58, soil); bl = mix(bl, dust[2] * .52, soil); }
    out[p] = r; out[p + 1] = g; out[p + 2] = bl; out[p + 3] = al * 255; hgt[i] = hh; if (led && gl) { out[p] = 255; out[p + 1] = g + 14; out[p + 2] = bl * .7; } rough[i] = clamp(ro, .12, .97); glow[i] = gl * 255 * (1 - du * .5); } }
  return { out, hgt, rough, glow };
}
/** Slopes of the height picture (centimetres) at half size, plus roughness and glow. */
function second(q, W, H, ppc) {
  const w = W >> 1, h = H >> 1, o = new Uint8ClampedArray(w * h * 4), G = q.hgt, at = (x, y) => G[clamp(y, 0, H - 1) * W + clamp(x, 0, W - 1)];
  for (let y = 0; y < h; y++) for (let x = 0; x < w; x++) { const X = x * 2, Y = y * 2, i = Y * W + X, p = (y * w + x) * 4; const nx = -(at(X + 2, Y) + at(X + 2, Y + 1) - at(X - 1, Y) - at(X - 1, Y + 1)) / 6 * ppc, ny = (at(X, Y + 2) + at(X + 1, Y + 2) - at(X, Y - 1) - at(X + 1, Y - 1)) / 6 * ppc, l = 1 / Math.sqrt(nx * nx + ny * ny + 1);
    o[p] = 128 + nx * l * 127; o[p + 1] = 128 + ny * l * 127; o[p + 2] = (q.rough[i] + q.rough[i + 1] + q.rough[i + W] + q.rough[i + W + 1]) * 63.75; o[p + 3] = (q.glow[i] + q.glow[i + 1] + q.glow[i + W] + q.glow[i + W + 1]) / 4; }
  return { o, w, h };
}
