// Shared drawing help. All sizes inside a board are centimetres; ctx is already scaled.
'use strict';
window.onerror = (m, f, l) => { fetch('/save/say', { method: 'POST', body: `ERROR ${m} ${f}:${l}` }).then(() => fetch('/save/done', { method: 'POST', body: '' })); };
const TAU = Math.PI * 2;
function rng(seed) { let a = seed >>> 0; return () => { a = (a + 0x6D2B79F5) >>> 0; let t = a; t = Math.imul(t ^ t >>> 15, t | 1); t ^= t + Math.imul(t ^ t >>> 7, t | 61); return ((t ^ t >>> 14) >>> 0) / 4294967296; }; }
function hash(s) { let h = 2166136261; for (const c of s) h = Math.imul(h ^ c.codePointAt(0), 16777619); return h >>> 0; }
const clamp = (x, a = 0, b = 1) => x < a ? a : x > b ? b : x, mix = (a, b, t) => a + (b - a) * t, step = (a, b, x) => { x = clamp((x - a) / (b - a)); return x * x * (3 - 2 * x); };
function hex(c) { const n = parseInt(c.slice(1), 16); return [n >> 16, n >> 8 & 255, n & 255]; }
function tone(c, k) { const [r, g, b] = hex(c), f = x => Math.round(clamp(k < 0 ? x * (1 + k) : x + (255 - x) * k, 0, 255)); return `rgb(${f(r)},${f(g)},${f(b)})`; }

// ---- noise pictures that repeat, sampled everywhere below
const NT = 1024;
function fbm(seed, first, oct, gain) {
  const out = new Float32Array(NT * NT); let amp = 1, sum = 0;
  for (let o = 0; o < oct; o++) {
    const n = first << o; if (n > NT) break; const r = rng(seed + o * 101), L = new Float32Array(n * n); for (let i = 0; i < L.length; i++) L[i] = r();
    const k = n / NT;
    for (let y = 0; y < NT; y++) { const fy = y * k, y0 = fy | 0, y1 = (y0 + 1) % n; let ty = fy - y0; ty = ty * ty * (3 - 2 * ty);
      for (let x = 0; x < NT; x++) { const fx = x * k, x0 = fx | 0, x1 = (x0 + 1) % n; let tx = fx - x0; tx = tx * tx * (3 - 2 * tx);
        const a = L[y0 * n + x0], b = L[y0 * n + x1], c = L[y1 * n + x0], d = L[y1 * n + x1]; out[y * NT + x] += amp * (a + (b - a) * tx + (c + (d - c) * tx - a - (b - a) * tx) * ty); } }
    sum += amp; amp *= gain; }
  let lo = 9, hi = -9; for (const v of out) { if (v < lo) lo = v; if (v > hi) hi = v; } for (let i = 0; i < out.length; i++) out[i] = (out[i] - lo) / (hi - lo); return out;
}
function cracks(seed, n) { // distance to the border between cells
  const r = rng(seed), px = new Float32Array(n * n), py = new Float32Array(n * n), out = new Float32Array(NT * NT); for (let i = 0; i < n * n; i++) { px[i] = r(); py[i] = r(); }
  for (let y = 0; y < NT; y++) for (let x = 0; x < NT; x++) { const fx = x / NT * n, fy = y / NT * n, cx = fx | 0, cy = fy | 0; let a = 9, b = 9;
    for (let j = -1; j < 2; j++) for (let i = -1; i < 2; i++) { const k = ((cy + j + n) % n) * n + (cx + i + n) % n, dx = cx + i + px[k] - fx, dy = cy + j + py[k] - fy, d = Math.sqrt(dx * dx + dy * dy); if (d < a) { b = a; a = d; } else if (d < b) b = d; }
    out[y * NT + x] = b - a; } return out;
}
const N = {}; function makeNoise() { N.soft = fbm(11, 4, 8, .55); N.rough = fbm(23, 16, 7, .72); N.b = fbm(37, 8, 8, .6); N.fine = fbm(51, 128, 4, .8); N.crack = cracks(5, 22); }
function S(t, u, v) { u = u - Math.floor(u); v = v - Math.floor(v); const x = u * NT, y = v * NT, x0 = x | 0, y0 = y | 0, tx = x - x0, ty = y - y0, x1 = (x0 + 1) & 1023, y1 = (y0 + 1) & 1023, X = x0 & 1023, Y = (y0 & 1023) * NT, Z = y1 * NT;
  const a = t[Y + X], b = t[Y + x1], c = t[Z + X], d = t[Z + x1]; return a + (b - a) * tx + (c + (d - c) * tx - a - (b - a) * tx) * ty; }

// ---- words. Chrome shapes whole words with HarfBuzz; nothing here ever splits a word except stackLetters().
function face(c, o) { c.fontStretch = o.stretch || 'normal'; c.font = `${o.w || 700} ${o.size}px ${o.font || 'Baloo'}`; c.fontStretch = o.stretch || 'normal'; c.fontKerning = 'normal'; }
function width(c, s, o) { c.save(); face(c, o); const w = c.measureText(s).width; c.restore(); return w; }
function ink(c, s, o) { c.save(); face(c, o); c.textAlign = 'left'; c.textBaseline = 'alphabetic'; const m = c.measureText(s); c.restore(); return { l: -m.actualBoundingBoxLeft, r: m.actualBoundingBoxRight, t: -m.actualBoundingBoxAscent, b: m.actualBoundingBoxDescent }; }
/** o: x, y (centre of the inked box unless base), size, max, maxH, w, font, stretch, fill, line, lineW, deep:[dx,dy,colour], align, glow */
function word(c, s, o) {
  o = { ...o }; let b = ink(c, s, o); let k = 1; if (o.max && b.r - b.l > o.max) k = o.max / (b.r - b.l); if (o.maxH && (b.b - b.t) * k > o.maxH) k = o.maxH / (b.b - b.t);
  if (k !== 1) { o.size *= k; b = ink(c, s, o); }
  const W = b.r - b.l, H = b.b - b.t; let x = o.x - (o.align === 'left' ? 0 : o.align === 'right' ? W : W / 2) - b.l, y = o.base ? o.y : o.y - (b.t + b.b) / 2;
  c.save(); face(c, o); c.textAlign = 'left'; c.textBaseline = 'alphabetic'; c.lineJoin = 'round'; c.miterLimit = 2;
  if (o.skew) { c.transform(1, 0, o.skew, 1, -o.skew * y, 0); }
  if (o.deep) { const [dx, dy, col] = o.deep, n = Math.ceil(Math.hypot(dx, dy) * 4); c.fillStyle = c.strokeStyle = col; c.lineWidth = o.lineW || 0; for (let i = n; i > 0; i--) { if (o.lineW) c.strokeText(s, x + dx * i / n, y + dy * i / n); c.fillText(s, x + dx * i / n, y + dy * i / n); } }
  if (o.glow) { c.shadowColor = o.glow; c.shadowBlur = o.glowR * c.getTransform().a; c.fillStyle = o.fill; c.fillText(s, x, y); c.shadowBlur = 0; }
  if (o.line) { c.strokeStyle = o.line; c.lineWidth = o.lineW; c.strokeText(s, x, y); }
  if (o.fill2) { const g = c.createLinearGradient(0, y + b.t, 0, y + b.b); g.addColorStop(0, o.fill); g.addColorStop(.48, o.fill); g.addColorStop(.52, o.fill2); g.addColorStop(1, o.fill2); c.fillStyle = g; } else c.fillStyle = o.fill;
  c.fillText(s, x, y); c.restore(); return { x: x + b.l, y: y + b.t, w: W, h: H, size: o.size };
}
const letters = s => [...new Intl.Segmenter('ta', { granularity: 'grapheme' }).segment(s)].map(q => q.segment); // a letter with its vowel sign is one piece
function rr(c, x, y, w, h, r) { c.beginPath(); c.roundRect(x, y, w, h, r); }
function poly(c, p) { c.beginPath(); p.forEach((q, i) => i ? c.lineTo(q[0], q[1]) : c.moveTo(q[0], q[1])); c.closePath(); }
function path(c, d, fill, line, lw) { const p = new Path2D(d); if (fill) { c.fillStyle = fill; c.fill(p); } if (line) { c.strokeStyle = line; c.lineWidth = lw; c.lineJoin = c.lineCap = 'round'; c.stroke(p); } }
function disc(c, x, y, r, f, ry) { c.beginPath(); c.ellipse(x, y, r, ry || r, 0, 0, TAU); c.fillStyle = f; c.fill(); }
function vgrad(c, y0, y1, ...cols) { const g = c.createLinearGradient(0, y0, 0, y1); cols.forEach((q, i) => g.addColorStop(i / (cols.length - 1), q)); return g; }
function hgrad(c, x0, x1, ...cols) { const g = c.createLinearGradient(x0, 0, x1, 0); cols.forEach((q, i) => g.addColorStop(i / (cols.length - 1), q)); return g; }
function rgrad(c, x, y, r, ...cols) { const g = c.createRadialGradient(x, y, 0, x, y, r); cols.forEach((q, i) => g.addColorStop(i / (cols.length - 1), q)); return g; }

// ---- a photo turned into brushwork: each spot takes the calmest of its four corners, then the tones are cut into steps
function brushed(img, w, r, steps) {
  const h = Math.round(w * img.height / img.width), cv = new OffscreenCanvas(w, h), c = cv.getContext('2d', { willReadFrequently: true }); c.drawImage(img, 0, 0, w, h); const I = c.getImageData(0, 0, w, h), d = I.data, o = new Uint8ClampedArray(d.length);
  for (let y = 0; y < h; y++) for (let x = 0; x < w; x++) { const q = (y * w + x) * 4; if (!d[q + 3]) continue; let best = 1e9, R = 0, G = 0, B = 0;
    for (let k = 0; k < 4; k++) { const x0 = k & 1 ? x : x - r, y0 = k & 2 ? y : y - r; let n = 0, a = 0, b = 0, e = 0, l = 0, l2 = 0;
      for (let j = y0; j <= y0 + r; j += 1) { if (j < 0 || j >= h) continue; for (let i = x0; i <= x0 + r; i += 1) { if (i < 0 || i >= w) continue; const p = (j * w + i) * 4; if (d[p + 3] < 128) continue; const L = d[p] * .3 + d[p + 1] * .6 + d[p + 2] * .1; n++; a += d[p]; b += d[p + 1]; e += d[p + 2]; l += L; l2 += L * L; } }
      if (n > 2) { const v = l2 / n - (l / n) ** 2; if (v < best) { best = v; R = a / n; G = b / n; B = e / n; } } }
    if (best > 1e8) { R = d[q]; G = d[q + 1]; B = d[q + 2]; }
    const L = Math.max(1, R * .3 + G * .6 + B * .1), s = 255 / steps, Q = Math.floor(L / s), f = (Q + step(.35, .65, L / s - Q) + .25) * s / L; o[q] = R * f; o[q + 1] = G * f; o[q + 2] = B * f; o[q + 3] = d[q + 3]; }
  I.data.set(o); c.putImageData(I, 0, 0); return cv;
}
