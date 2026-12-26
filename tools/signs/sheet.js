// Lays the boards out on sheets, paints them, ages them and sends the dots back to run_sheets.py.
'use strict';
const PPM = { ad: 290, line: 211, wall: 200, fascia: 417, blade: 360, tall: 220, tea: 420, prices: 460, note: 420, gantry: 194, bend: 315, caution: 384, arrow: 320, wayside: 416, welcome: 330, stone: 560, digit: 700, bus: 526, busside: 560, label: 640, tail: 456, fuel: 330 };
const SHEETS = { ads: { w: 4096, h: 4096, kinds: ['ad', 'line'] }, shops: { w: 4096, h: 4096, kinds: ['fascia', 'blade', 'tall', 'tea', 'prices', 'note'] }, road: { w: 4096, h: 4096, kinds: ['gantry', 'bend', 'caution', 'arrow', 'wayside', 'welcome', 'stone', 'digit'] }, walls: { w: 2048, h: 1280, kinds: ['wall'] }, vehicles: { w: 2048, h: 1440, kinds: ['bus', 'busside', 'label', 'tail'] }, fuel: { w: 2048, h: 1536, kinds: ['fuel'] } };
const GAP = 8; // dots kept free round each board and filled with its own edge, so far-away sizes do not mix neighbours
const post = (n, b) => fetch('/save/' + n, { method: 'POST', body: b }), say = s => post('say', String(s));
function pack(list, sh) { // rows, tallest first; always on even dots
  const L = list.map(s => { const k = PPM[s.kind]; return { s, w: Math.round(s.size[0] * k / 2) * 2, h: Math.round(s.size[1] * k / 2) * 2 }; }).sort((a, b) => b.h - a.h || b.w - a.w), rows = []; let y = 0;
  for (const b of L) { let r = rows.find(r => r.x + b.w + GAP * 2 <= sh.w && b.h + GAP * 2 <= r.h); if (!r) { r = { y, x: 0, h: b.h + GAP * 2 }; y += r.h; rows.push(r); } // second row of small boards inside a tall row
    b.x = r.x + GAP; b.y = r.y + GAP; if (r.h - (b.h + GAP * 2) >= b.h + GAP * 2) { r.stack = r.stack || {}; } r.x += b.w + GAP * 2; }
  if (y > sh.h) say(`TOO TALL ${y} > ${sh.h}`); return { L, used: y };
}
async function go() {
  const q = new URLSearchParams(location.search), words = await (await fetch('/build/words.json')).json(); await Promise.all(['400 40px Baloo', '800 40px Baloo', '400 40px Anek', '800 40px Anek'].map(f => document.fonts.load(f, 'அஆA1'))); if (q.get('page') === 'proof') return proof(q);
  makeNoise(); const A = {}; for (const n of ['tyre', 'coffee', 'paint', 'oil', 'soda', 'cement', 'radio']) { const im = new Image(); im.src = `/build/art/${n}.png?${Math.random()}`; try { await im.decode(); A[n] = im; } catch (e) { say('no picture ' + n); const cv = new OffscreenCanvas(90, 90); cv.getContext('2d').fillRect(0, 0, 90, 90); A[n] = cv; } }
  const only = q.get('only') ? q.get('only').split(',') : null, half = +(q.get('k') || 1); if (!only || only.some(n => /oil|soda|cement/.test(n))) for (const n of ['oil', 'soda', 'cement']) A[n + 'P'] = A[n].width > 200 ? brushed(A[n], 820, 4, 9) : A[n]; else for (const n of ['oil', 'soda', 'cement']) A[n + 'P'] = A[n];
  const sheets = q.get('sheet') ? q.get('sheet').split(',') : Object.keys(SHEETS), rects = {};
  for (const name of sheets) { const sh = SHEETS[name], P = pack(words.filter(s => sh.kinds.includes(s.kind) && (!only || only.includes(s.id))), only ? { w: 4096, h: 99999 } : sh); const HH = only ? Math.ceil(P.used / 4) * 4 : sh.h, col = new Uint8ClampedArray(sh.w * HH * 4), sec = new Uint8ClampedArray((sh.w >> 1) * (HH >> 1) * 4); for (let i = 0; i < sec.length; i += 4) { sec[i] = sec[i + 1] = 128; sec[i + 2] = 200; } const holes = P.L.some(b => ['wall', 'stone', 'digit', 'caution'].includes(b.s.kind)); if (!holes) for (let i = 0; i < col.length; i += 4) { col[i] = col[i + 1] = col[i + 2] = 110; col[i + 3] = 255; }
    say(`${name}: ${P.L.length} boards, ${P.used} of ${HH} rows used`);
    for (const b of P.L) { const s = b.s, ppc = PPM[s.kind] / 100, cv = new OffscreenCanvas(b.w, b.h), c = cv.getContext('2d', { willReadFrequently: true }); c.scale(b.w / (s.size[0] * 100), b.h / (s.size[1] * 100)); c.save(); KINDS[s.kind === 'stone' ? 'stone' : s.kind](c, s.size[0] * 100, s.size[1] * 100, s, A); c.restore();
      const src = c.getImageData(0, 0, b.w, b.h), z = q.get('clean') ? { out: src.data, hgt: new Float32Array(b.w * b.h), rough: new Float32Array(b.w * b.h).fill(.5), glow: new Uint8Array(b.w * b.h) } : weather(s, src, b.w, b.h, ppc), t = second(z, b.w, b.h, ppc); let clear = false; for (let i = 3; i < z.out.length; i += 4) if (z.out[i] < 250) { clear = true; break; }
      if (clear) bleed(z.out, b.w, b.h, s); lay(col, sh.w, HH, z.out, b.x, b.y, b.w, b.h, GAP, clear); lay(sec, sh.w >> 1, HH >> 1, t.o, b.x >> 1, b.y >> 1, t.w, t.h, GAP >> 1, false);
      rects[s.id] = { sheet: name, px: [b.x, b.y, b.w, b.h], size: s.size, kind: s.kind, look: s.look, cut: clear, lit: s.look === 'lit' || s.look === 'led', venue: s.venue || '', ta: s.ta, en: s.en }; }
    await post(`${name}_${sh.w}x${HH}_color`, col); await post(`${name}_${sh.w >> 1}x${HH >> 1}_surf`, sec); }
  await post('rects', JSON.stringify(rects)); await post('done', '');
}
function bleed(d, w, h, s) { // give see-through dots the paint colour beside them, so no dark rim shows
  const v = hex(s.kind === 'wall' && s.ground ? s.ground : s.kind === 'stone' ? s.ground : s.kind === 'caution' ? '#b8a898' : s.ink), m = s.kind === 'caution' ? null : v; for (let p = 0; p < d.length; p += 4) if (d[p + 3] < 8 && m) { d[p] = m[0]; d[p + 1] = m[1]; d[p + 2] = m[2]; }
  if (!m) for (let y = 0; y < h; y++) { let l = [130, 40, 35]; for (let x = 0; x < w; x++) { const p = (y * w + x) * 4; if (d[p + 3] > 200) l = [d[p], d[p + 1], d[p + 2]]; else if (d[p + 3] < 40) { d[p] = l[0]; d[p + 1] = l[1]; d[p + 2] = l[2]; } } }
}
function lay(D, W, H, s, x0, y0, w, h, g, clear) { for (let y = -g; y < h + g; y++) for (let x = -g; x < w + g; x++) { const X = x0 + x, Y = y0 + y; if (X < 0 || Y < 0 || X >= W || Y >= H) continue; const p = (Y * W + X) * 4, q = (clamp(y, 0, h - 1) * w + clamp(x, 0, w - 1)) * 4; D[p] = s[q]; D[p + 1] = s[q + 1]; D[p + 2] = s[q + 2]; D[p + 3] = clear && (x < 0 || y < 0 || x >= w || y >= h) ? 0 : s[q + 3]; } }
async function proof(q) { // every word alone, black on white, to compare with Godot's own letters
  const L = await (await fetch('/build/proof_words.json')).json(), W = 640, H = 120, cv = new OffscreenCanvas(W, H), c = cv.getContext('2d', { willReadFrequently: true }), all = new Uint8Array(W * H * L.length), info = [];
  L.forEach((o, i) => { c.fillStyle = '#fff'; c.fillRect(0, 0, W, H); c.fillStyle = '#000'; face(c, { size: o.size, w: o.w, font: o.font === 'baloo' ? BALOO : ANEK }); c.textBaseline = 'alphabetic'; c.fillText(o.ta, 20, 80); info.push(c.measureText(o.ta).width); const d = c.getImageData(0, 0, W, H).data; for (let k = 0; k < W * H; k++) all[i * W * H + k] = 255 - d[k * 4]; });
  await post('proof_chrome', all); await post('proof_widths', JSON.stringify(info)); await post('done', '');
}
window.onunhandledrejection = e => { say('ERROR ' + (e.reason && e.reason.stack || e.reason)); post('done', ''); }; go();
