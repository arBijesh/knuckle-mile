// What is painted on each kind of board, before weather. c is in centimetres, w and h too.
'use strict';
const BALOO = 'Baloo', ANEK = 'Anek';
function shine(c, w, h, a = .22) { c.save(); c.globalCompositeOperation = 'soft-light'; c.fillStyle = vgrad(c, 0, h, `rgba(255,255,255,${a})`, 'rgba(255,255,255,0)', `rgba(0,0,0,${a})`); c.fillRect(0, 0, w, h); c.restore(); }
function put(c, img, x, y, w, sh) { const h = w * img.height / img.width; c.save(); const f = 'saturate(1.35) contrast(1.06)'; c.filter = f; if (sh) { c.shadowColor = sh; c.shadowBlur = 14 * c.getTransform().a; c.shadowOffsetY = 4 * c.getTransform().a; } c.imageSmoothingQuality = 'high'; c.drawImage(img, x, y, w, h); c.restore(); return h; }
function small(c, s, x, y, size, fill, max, align, o) { return word(c, s, { x, y, size, fill, max, align, font: ANEK, w: 700, stretch: 'semi-expanded', ...o }); }
function curl(c, x, y, s, sx, sy, col) { c.save(); c.translate(x, y); c.scale(s * sx, s * sy); path(c, 'M0 0 C8 0 14 5 13 11 C12 16 5 16 5 11 C5 8 9 7 10 10 M0 0 C0 8 5 14 11 13 M2 2 L22 2 M2 2 L2 22', null, col, 1.5); disc(c, 24.5, 2, 1.5, col); disc(c, 2, 24.5, 1.5, col); c.restore(); }

function lines(c, L, x, ys, size, max, maxH, o) { let k = 1; for (const q of L) { const b = ink(c, q, { ...o, size }); k = Math.min(k, max / (b.r - b.l), maxH / (b.b - b.t)); } L.forEach((q, i) => word(c, q, { ...o, x, y: ys[i], size: size * k })); } // one letter size for all lines

function soft(img) { // lets the shadow on the ground run out before the picture ends
  const w = img.width, h = img.height, o = new OffscreenCanvas(w, h), q = o.getContext('2d'); q.drawImage(img, 0, 0); q.globalCompositeOperation = 'destination-in'; q.fillStyle = vgrad(q, h * .80, h, '#000', 'rgba(0,0,0,0)'); q.fillRect(0, 0, w, h);
  q.fillStyle = hgrad(q, 0, w, ...['rgba(0,0,0,0)', ...Array(12).fill('#000'), 'rgba(0,0,0,0)']); q.fillRect(0, 0, w, h); return o; }

function firefly(c, x, y, size) { // the brand's own mark, seen from above in a box from -50 to 50: open wings, dark body, glowing tail
  c.save(); c.translate(x, y); c.scale(size / 100, size / 100); c.fillStyle = rgrad(c, 0, 26, 40, 'rgba(226,246,96,.95)', 'rgba(214,232,74,.45)', 'rgba(214,232,74,0)'); c.fillRect(-46, -16, 92, 84);
  for (const k of [-1, 1]) { c.save(); c.scale(k, 1); path(c, 'M3 -18 Q22 -46 45 -34 Q50 -14 30 2 Q16 10 4 4 Z', '#fff8e2', '#0a3d40', 2.4); path(c, 'M8 -13 Q26 -28 40 -28 M8 -8 Q24 -12 38 -16', null, '#8fb8b2', 2); path(c, 'M4 -33 Q10 -46 20 -48', null, '#fff8e2', 3); c.restore(); }
  path(c, 'M0 -20 Q11 -18 11 4 Q11 14 9 18 L-9 18 Q-11 14 -11 4 Q-11 -18 0 -20 Z', '#0a3034', '#fff8e2', 2); disc(c, 0, -27, 8.5, '#0a3034'); path(c, 'M-9.4 18 L9.4 18 Q9 40 0 45 Q-9 40 -9.4 18 Z', '#ecff6a', '#fff8e2', 1.6); path(c, 'M-8.6 27 L8.6 27 M-7 35 L7 35', null, '#9db52a', 1.8); c.restore(); }

const ADS = {
  ad_tyre(c, s, A) {
    c.fillStyle = rgrad(c, 500, 135, 480, '#3f8f9e', '#1b5468', '#0d2c3d'); c.fillRect(0, 0, 700, 300); const r = rng(4);
    for (let k = 0; k < 9; k++) for (let i = 0; i < 90; i++) { const t = i / 90, a = k * TAU / 9 + t * 3.4, q = 105 + t * t * 330, x = 512 + Math.cos(a) * q, y = 140 + Math.sin(a) * q * .62; c.globalAlpha = .13 * (1 - t); disc(c, x + r() * 16, y + r() * 12, 16 + t * 44 * r() + 8, i % 3 ? '#d5eef0' : '#7fb4bd', 9 + t * 22); } c.globalAlpha = 1;
    c.strokeStyle = 'rgba(210,240,250,.32)'; for (let i = 0; i < 230; i++) { const x = r() * 760 - 10, y = r() * 300, l = 8 + r() * 22; c.lineWidth = .5 + r() * .8; c.beginPath(); c.moveTo(x, y); c.lineTo(x - l * .42, y + l); c.stroke(); }
    c.save(); c.shadowColor = '#fff6b0'; c.shadowBlur = 40; poly(c, [[412, -4], [372, 62], [394, 66], [352, 128], [430, 52], [406, 50], [446, -4]]); c.fillStyle = '#ffe34d'; c.fill(); c.restore();
    put(c, A.tyre, 392, 6, 296, 'rgba(0,10,20,.6)');
    word(c, 'புயல்', { x: 26, y: 66, size: 112, max: 330, w: 800, font: BALOO, align: 'left', fill: '#fff3a6', fill2: '#ffc21f', line: '#0a2230', lineW: 7, deep: [5, 6, '#0a2230'], skew: -.12 });
    word(c, 'டயர்ஸ்', { x: 34, y: 163, size: 86, max: 360, w: 800, font: BALOO, align: 'left', fill: '#ffffff', fill2: '#cfe6ea', line: '#0a2230', lineW: 6, deep: [4, 5, '#0a2230'], skew: -.12 });
    c.fillStyle = '#e5482a'; poly(c, [[0, 222], [452, 222], [430, 262], [0, 262]]); c.fill(); word(c, s.tag_ta, { x: 24, y: 242, size: 24, max: 390, w: 700, font: ANEK, align: 'left', fill: '#ffffff' });
    small(c, `${s.en}  ·  ${s.tag_en}`, 24, 280, 15, '#d8eef0', 380, 'left');
  },
  ad_coffee(c, s, A) {
    c.fillStyle = rgrad(c, 520, 170, 520, '#fff2cf', '#f3d59a', '#d9a25a'); c.fillRect(0, 0, 700, 300); const r = rng(9); c.filter = 'blur(9px)';
    for (let i = 0; i < 46; i++) { const x = 330 + r() * 340, y = -14 + r() * 78 * (1 - Math.abs(x - 520) / 260); c.globalAlpha = .55; disc(c, x, y, 22 + r() * 24, rgrad(c, x, y, 40, '#8a5a3c', '#5b3220'), 16 + r() * 12); } c.globalAlpha = 1;
    for (let i = 0; i < 30; i++) { const x = 350 + r() * 330, y = -20 + r() * 40; disc(c, x, y, 20 + r() * 18, 'rgba(255,240,214,.28)', 12); } c.filter = 'none';
    c.save(); c.shadowColor = '#fff'; c.shadowBlur = 40; poly(c, [[560, 18], [520, 72], [543, 74], [505, 128], [585, 62], [560, 60], [592, 18]]); c.fillStyle = '#fff6c4'; c.fill(); c.restore();
    put(c, soft(A.coffee), 368, 44, 300); c.fillStyle = vgrad(c, 0, 300, 'rgba(90,36,19,0)', 'rgba(90,36,19,.0)', 'rgba(90,36,19,.30)'); c.fillRect(0, 0, 700, 300);
    word(c, s.ta, { x: 26, y: 88, size: 130, max: 390, w: 800, font: BALOO, align: 'left', fill: '#7a2f14', fill2: '#4d1c0d', line: '#fff6e0', lineW: 8, deep: [4, 5, '#c4551d'] });
    word(c, s.tag_ta, { x: 28, y: 178, size: 42, max: 340, w: 700, font: ANEK, align: 'left', fill: '#c43d16' });
    c.fillStyle = '#5a2413'; c.fillRect(28, 212, 150, 3); small(c, s.en, 28, 238, 24, '#5a2413', 300, 'left', { w: 800 }); small(c, s.tag_en, 28, 268, 16, '#7a4526', 300, 'left', { w: 600 });
  },
  ad_paint(c, s, A) {
    c.fillStyle = vgrad(c, 0, 300, '#48aee0', '#a9dcf0', '#eaf7ef'); c.fillRect(0, 0, 700, 300); const r = rng(5);
    c.filter = 'blur(7px)'; for (const [x, y, k] of [[380, 36, 1], [640, 48, .8], [240, 24, .6]]) for (let i = 0; i < 14; i++) disc(c, x + (r() - .5) * 90 * k, y + (r() - .5) * 14 * k, 18 * k * (.6 + r() * .6), 'rgba(255,255,255,.62)', 11 * k); c.filter = 'none';
    c.fillStyle = '#6fae52'; c.fillRect(0, 244, 700, 56);
    put(c, A.paint, 290, 20, 420);
    c.fillStyle = '#a3195b'; c.beginPath(); c.moveTo(0, 212); c.bezierCurveTo(90, 204, 190, 214, 292, 206); c.bezierCurveTo(330, 206, 318, 222, 306, 228); c.bezierCurveTo(340, 232, 326, 252, 302, 256); c.bezierCurveTo(322, 266, 312, 288, 290, 300); c.lineTo(0, 300); c.fill();
    for (const [x, l] of []) { rr(c, x, 200, 9, 20 + l, 4.5); c.fill(); }
    word(c, 'மொட்டை மாடி', { x: 24, y: 62, size: 78, max: 330, w: 800, font: BALOO, align: 'left', fill: '#d81e6c', fill2: '#a3195b', line: '#ffffff', lineW: 8, deep: [3, 4, 'rgba(20,60,90,.55)'] });
    word(c, 'பெயிண்ட்ஸ்', { x: 26, y: 144, size: 62, max: 300, w: 800, font: BALOO, align: 'left', fill: '#ffffff', line: '#1c5f8e', lineW: 7, deep: [3, 4, '#123c5c'] });
    word(c, 'பக்கத்து வீட்டுக்காரர்', { x: 22, y: 229, size: 22, max: 264, w: 700, font: ANEK, align: 'left', fill: '#ffffff' }); word(c, 'ஏற்கனவே பார்த்துட்டார்!', { x: 22, y: 257, size: 22, max: 264, w: 700, font: ANEK, align: 'left', fill: '#ffe27a' });
    small(c, `${s.en}  ·  ${s.tag_en}`, 22, 284, 10.5, '#ffffff', 258, 'left');
  },
  ad_oil(c, s, A) {
    c.fillStyle = '#0d5a49'; c.fillRect(0, 0, 700, 300); for (let i = 9; i > 0; i--) disc(c, 556, 110, i * 38, i % 2 ? '#0f6a55' : '#0b4f40');
    put(c, A.oilP, 418, 6, 258); c.fillStyle = '#ffe08a'; c.fillRect(0, 252, 700, 48); c.fillStyle = '#c8461f'; c.fillRect(0, 246, 700, 6);
    word(c, 'ஒரு சொட்டு', { x: 28, y: 66, size: 104, max: 400, w: 800, font: BALOO, align: 'left', fill: '#ffe08a', line: '#06332a', lineW: 5, deep: [5, 6, '#06332a'] });
    word(c, 'செயின் ஆயில்', { x: 30, y: 154, size: 70, max: 390, w: 800, font: BALOO, align: 'left', fill: '#f8f3e2', line: '#06332a', lineW: 4, deep: [4, 5, '#06332a'] });
    small(c, s.en, 32, 212, 26, '#ffe08a', 380, 'left', { w: 800 });
    word(c, s.tag_ta, { x: 28, y: 276, size: 27, max: 400, w: 800, font: ANEK, align: 'left', fill: '#0b4034' }); small(c, s.tag_en, 672, 276, 15, '#0b4034', 220, 'right');
  },
  ad_soda(c, s, A) { const bottle = soft(A.sodaP);
    c.fillStyle = '#1573a8'; c.fillRect(0, 0, 700, 300); const r = rng(21); c.fillStyle = '#0f5f90'; c.beginPath(); c.moveTo(0, 230); for (let x = 0; x <= 700; x += 10) c.lineTo(x, 226 + Math.sin(x / 55) * 13 + Math.sin(x / 23) * 4); c.lineTo(700, 300); c.lineTo(0, 300); c.fill();
    for (let i = 0; i < 90; i++) { const x = 340 + r() * 360, y = r() * 300, q = 2 + r() * 11; c.strokeStyle = 'rgba(255,255,255,.55)'; c.lineWidth = 1.1; c.beginPath(); c.arc(x, y, q, 0, TAU); c.stroke(); c.lineWidth = 1.6; c.beginPath(); c.arc(x, y, q * .62, 3.6, 4.7); c.stroke(); }
    disc(c, 565, 158, 132, '#ffc928'); disc(c, 565, 158, 120, '#ffd95e'); put(c, bottle, 454, 4, 224);
    word(c, 'குளுகுளு', { x: 26, y: 74, size: 118, max: 410, w: 800, font: BALOO, align: 'left', fill: '#ffffff', fill2: '#cdeefa', line: '#0a3553', lineW: 6, deep: [5, 6, '#0a3553'] });
    word(c, 'சோடா', { x: 32, y: 178, size: 96, max: 260, w: 800, font: BALOO, align: 'left', fill: '#ffc928', line: '#0a3553', lineW: 6, deep: [5, 6, '#0a3553'] });
    c.save(); c.translate(372, 190); c.rotate(-.16); c.beginPath(); for (let i = 0; i < 32; i++) { const a = i * TAU / 32, q = i % 2 ? 51 : 44; c.lineTo(Math.cos(a) * q * 1.18, Math.sin(a) * q); } c.closePath(); c.fillStyle = '#d6421c'; c.fill(); word(c, 'மூடி', { x: 0, y: -14, size: 27, max: 80, w: 800, fill: '#fff' }); word(c, 'இலவசம்!', { x: 0, y: 14, size: 24, max: 84, w: 800, fill: '#ffe27a' }); c.restore();
    small(c, s.en, 30, 262, 24, '#ffffff', 300, 'left', { w: 800 }); small(c, s.tag_en, 30, 285, 14, '#cdeefa', 260, 'left');
  },
  ad_cement(c, s, A) {
    c.fillStyle = '#efe3c8'; c.fillRect(0, 0, 700, 300); c.fillStyle = '#e2cfa4'; poly(c, [[300, 300], [440, 70], [500, 130], [590, 20], [700, 140], [700, 300]]); c.fill(); c.fillStyle = '#d3bb8a'; poly(c, [[520, 300], [590, 20], [640, 70], [612, 130], [660, 210], [650, 300]]); c.fill();
    c.fillStyle = '#c8551f'; c.fillRect(0, 238, 700, 62); c.fillStyle = '#1f3f6e'; c.fillRect(0, 231, 700, 7);
    put(c, soft(A.cementP), 372, 0, 322);
    c.save(); c.translate(532, 128); c.scale(.80, .86); rr(c, -37, -52, 74, 88, 4); c.fillStyle = '#1f3f6e'; c.fill(); word(c, 'பாறை', { x: 0, y: -30, size: 30, max: 64, w: 800, fill: '#ffd23a' }); c.fillStyle = '#efe3c8'; poly(c, [[-24, 14], [-8, -10], [2, 2], [12, -12], [26, 14]]); c.fill(); word(c, 'சிமெண்ட்', { x: 0, y: 25, size: 16, max: 64, w: 800, fill: '#fff' }); c.restore();
    word(c, 'பாறை', { x: 28, y: 66, size: 120, max: 318, w: 800, font: BALOO, align: 'left', fill: '#1f3f6e', deep: [5, 6, '#e7a13a'], line: '#1f3f6e', lineW: 2 });
    word(c, 'சிமெண்ட்', { x: 32, y: 160, size: 82, max: 318, w: 800, font: BALOO, align: 'left', fill: '#c8551f', deep: [4, 5, '#1f3f6e'] });
    small(c, s.en, 34, 214, 20, '#1f3f6e', 300, 'left', { w: 800 });
    word(c, s.tag_ta, { x: 28, y: 262, size: 33, max: 380, w: 800, font: ANEK, align: 'left', fill: '#fff6e0' }); small(c, s.tag_en, 28, 288, 14, '#ffe9c8', 330, 'left');
  },
  ad_radio(c, s, A) {
    c.fillStyle = rgrad(c, 500, 130, 560, '#a24bc0', '#5a2a7a', '#2a1546'); c.fillRect(0, 0, 700, 300); c.lineWidth = 7; for (let i = 1; i < 11; i++) { c.strokeStyle = `rgba(127,224,208,${.34 - i * .028})`; c.beginPath(); c.arc(480, 140, 60 + i * 38, 0, TAU); c.stroke(); }
    put(c, A.radio, 380, -4, 320, 'rgba(10,0,30,.55)');
    word(c, 'நாலு வழி', { x: 24, y: 66, size: 96, max: 370, w: 800, font: BALOO, align: 'left', fill: '#fff4b5', fill2: '#ffd63a', line: '#25103f', lineW: 7, deep: [5, 6, '#25103f'] });
    word(c, 'ரேடியோ', { x: 28, y: 158, size: 84, max: 340, w: 800, font: BALOO, align: 'left', fill: '#ffffff', fill2: '#bff3ea', line: '#25103f', lineW: 6, deep: [4, 5, '#25103f'] });
    rr(c, 22, 206, 340, 40, 20); c.fillStyle = '#e0432e'; c.fill(); word(c, s.tag_ta, { x: 192, y: 226, size: 27, max: 306, w: 700, font: ANEK, fill: '#ffffff' });
    small(c, `${s.en}  ·  ${s.tag_en}`, 26, 272, 17, '#d9c9ef', 350, 'left');
  },
  ad_space(c, s, A) {
    c.fillStyle = '#e8e4d8'; c.fillRect(0, 0, 700, 300); const r = rng(77); // rags of what hung here before
    const rag = (x, y, w, h, col) => { c.save(); c.beginPath(); const n = 26; for (let i = 0; i <= n; i++) c.lineTo(x + w * i / n, y + (r() - .5) * h * .22); for (let i = 0; i <= n; i++) c.lineTo(x + w + (r() - .5) * 12, y + h * i / n); for (let i = n; i >= 0; i--) c.lineTo(x + w * i / n, y + h + (r() - .5) * h * .5); for (let i = n; i >= 0; i--) c.lineTo(x + (r() - .5) * 12, y + h * i / n); c.closePath(); c.shadowColor = 'rgba(0,0,0,.4)'; c.shadowBlur = 5; c.shadowOffsetY = 3; c.fillStyle = col; c.fill(); c.restore(); };
    rag(0, 0, 150, 34, '#5f9fb0'); rag(585, 236, 115, 64, '#c98d9e'); rag(640, 0, 60, 90, '#d9b45c'); rag(0, 262, 90, 38, '#6d8f5e');
    c.strokeStyle = '#b5391f'; c.lineWidth = 5; c.strokeRect(58, 40, 584, 206);
    word(c, 'இந்த இடம்', { x: 350, y: 84, size: 60, max: 480, w: 800, font: ANEK, fill: '#1d3b78' }); word(c, 'விளம்பரத்திற்கு', { x: 350, y: 156, size: 82, max: 530, w: 800, font: ANEK, fill: '#b5391f' });
    small(c, s.en, 350, 212, 22, '#1d3b78', 500); word(c, s.tag_ta, { x: 350, y: 274, size: 28, max: 300, w: 700, font: ANEK, fill: '#33363c' });
  },
};

const KINDS = {
  ad(c, w, h, s, A) { ADS[s.id](c, s, A); if (s.look === 'flex') shine(c, w, h, .10); },
  wall(c, w, h, s) { // alpha is where paint is
    if (s.id === 'wall_nobills') { word(c, s.ta, { x: w / 2, y: h * .38, size: 40, max: w * .9, w: 700, font: ANEK, fill: s.ink }); small(c, s.en, w / 2, h * .80, 16, s.ink, w * .7); return; }
    c.fillStyle = s.ground; c.fillRect(4, 4, w - 8, h - 8); c.strokeStyle = s.trim; c.lineWidth = 4; c.strokeRect(13, 13, w - 26, h - 26);
    const deep = tone(s.ground, -.55), light = hex(s.ground)[1] > 180;
    if (s.id === 'wall_tyre') { c.save(); c.translate(408, 100); c.scale(1.38, 1.38); ICONS.tyre(c, '#17181a'); c.restore(); word(c, s.ta, { x: 28, y: 78, size: 78, max: 306, w: 800, align: 'left', fill: s.ink, deep: [4, 4, deep] }); word(c, s.tag_ta, { x: 30, y: 146, size: 32, max: 300, w: 700, font: ANEK, align: 'left', fill: '#fff' }); }
    else if (s.id === 'wall_cement') { c.fillStyle = s.ink; poly(c, [[340, 170], [390, 70], [412, 100], [438, 52], [478, 170]]); c.fill(); c.fillStyle = '#6f87ab'; poly(c, [[438, 52], [478, 170], [446, 170], [430, 110]]); c.fill(); word(c, 'பாறை', { x: 30, y: 58, size: 74, max: 290, maxH: 62, w: 800, align: 'left', fill: s.ink }); word(c, 'சிமெண்ட்', { x: 30, y: 117, size: 52, max: 290, maxH: 44, w: 800, align: 'left', fill: '#b83c1a' }); word(c, s.tag_ta, { x: 30, y: 161, size: 24, max: 250, maxH: 27, w: 700, font: ANEK, align: 'left', fill: s.ink }); }
    else if (s.id === 'wall_oil') { path(c, 'M430 34 C448 74 476 96 476 128 A46 46 0 0 1 384 128 C384 96 412 74 430 34 Z', s.trim, '#0a3f2e', 4); path(c, 'M404 128 a28 28 0 0 0 20 26', null, '#fff8d8', 7); word(c, 'ஒரு சொட்டு', { x: 30, y: 74, size: 80, max: 330, w: 800, align: 'left', fill: s.ink, deep: [4, 4, deep] }); word(c, 'செயின் ஆயில்', { x: 30, y: 140, size: 52, max: 310, w: 800, align: 'left', fill: s.trim, deep: [3, 3, deep] }); }
    else if (s.id === 'wall_soda') { c.save(); c.translate(430, 100); c.scale(1.5, 1.5); path(c, 'M-9 -52 L9 -52 L9 -40 L14 -30 L10 -20 L20 -8 L20 48 Q20 52 15 52 L-15 52 Q-20 52 -20 48 L-20 -8 L-10 -20 L-14 -30 L-9 -40 Z', '#bfe6e6', '#0b4a68', 2.6); path(c, 'M-17 0 L17 0 L17 48 L-17 48 Z', '#4fb6c4'); disc(c, 0, -31, 6, '#1f58a8'); for (let i = 0; i < 9; i++) disc(c, -11 + (i * 9) % 23, 42 - i * 4.6, 1.8, '#e8fbff'); c.restore(); word(c, 'குளுகுளு', { x: 30, y: 74, size: 82, max: 318, w: 800, align: 'left', fill: s.ink, deep: [3, 3, '#9fc4cf'] }); word(c, 'சோடா', { x: 30, y: 142, size: 60, max: 165, w: 800, align: 'left', fill: s.trim }); word(c, s.tag_ta, { x: 354, y: 148, size: 26, max: 135, w: 700, font: ANEK, align: 'right', fill: '#0b4a68' }); }
    else { ['#d63a6e', '#f0a92a', '#1c86a8', '#4d9a4a'].forEach((f, i) => { c.fillStyle = f; c.beginPath(); c.moveTo(356 + i * 32, 13); c.lineTo(388 + i * 32, 13); c.lineTo(388 + i * 32, 120 + (i * 37) % 60); c.arc(372 + i * 32, 120 + (i * 37) % 60, 16, 0, Math.PI); c.fill(); }); word(c, 'மொட்டை மாடி', { x: 30, y: 74, size: 68, max: 310, w: 800, align: 'left', fill: s.ink }); word(c, 'பெயிண்ட்ஸ்', { x: 30, y: 138, size: 56, max: 300, w: 800, align: 'left', fill: s.trim }); }
    if (s.tag_ta === 'பாறை போல் உறுதி') return; small(c, s.en, s.id === 'wall_tyre' ? 30 : 32, 176, 10.5, s.id === 'wall_soda' || s.id === 'wall_paint' ? '#33414a' : '#f4f0e0', 200, 'left');
  },
  fascia(c, w, h, s) {
    const g = s.ground, pale = hex(g)[0] * .3 + hex(g)[1] * .6 + hex(g)[2] * .1 > 150, sh = pale ? tone(g, -.28) : tone(g, -.6), v = hash(s.id) % 3;
    c.fillStyle = s.look === 'lit' ? vgrad(c, 0, h, tone(g, .10), g, tone(g, -.12)) : g; c.fillRect(0, 0, w, h);
    if (v === 0) { c.fillStyle = tone(g, pale ? -.14 : .13); poly(c, [[0, 0], [104, 0], [70, h], [0, h]]); c.fill(); c.fillStyle = s.trim; poly(c, [[104, 0], [109, 0], [75, h], [70, h]]); c.fill(); }
    else if (v === 1) { c.fillStyle = tone(g, pale ? -.12 : .12); c.beginPath(); c.arc(44, h / 2, 58, 0, TAU); c.fill(); c.lineWidth = 2.4; c.strokeStyle = s.trim; c.stroke(); }
    else { c.fillStyle = s.trim; c.fillRect(0, h - 7, w, 3); c.fillRect(0, h - 3, w, 1.4); }
    if (s.look !== 'lit') { c.strokeStyle = s.trim; c.lineWidth = 1.3; rr(c, 2.6, 2.6, w - 5.2, h - 5.2, 3); c.stroke(); }
    const K = pale ? '#2a1c18' : '#1a1416'; icon(c, s.icon, 44, h / 2 - (v === 2 ? 2 : 0), 48, s.icon === 'pharmacy' ? '' : K);
    const m = word(c, s.ta, { x: 113, y: h * .47, size: 54, max: 205, maxH: 45, w: 800, font: BALOO, align: 'left', fill: s.ink, deep: s.look === 'lit' ? null : [1.7, 1.9, sh], line: s.look === 'lit' ? null : sh, lineW: 1.2 });
    const x0 = Math.max(m.x + m.w + 16, 320); word(c, s.tag_ta, { x: (x0 + w - 12) / 2, y: h * .36, size: 19, max: w - 12 - x0, maxH: 20, w: 700, font: ANEK, fill: s.trim === g ? s.ink : (pale ? s.ink : '#ffffff') });
    c.fillStyle = s.trim; c.fillRect(x0 + 4, h * .60, w - 20 - x0, .9); small(c, s.tag_en ? `${s.en}  ·  ${s.tag_en}` : s.en, (x0 + w - 12) / 2, h * .77, 11, s.ink, w - 20 - x0);
  },
  blade(c, w, h, s) {
    c.fillStyle = vgrad(c, 0, h, tone(s.ground, .08), s.ground, tone(s.ground, -.14)); c.fillRect(0, 0, w, h); c.strokeStyle = s.trim; c.lineWidth = 1.6; rr(c, 3.4, 3.4, w - 6.8, h - 6.8, 5); c.stroke();
    icon(c, s.icon, 31, h / 2, 44, s.icon === 'pharmacy' ? '#ffffff' : '#1a1416'); word(c, s.ta, { x: 109, y: h * .42, size: 44, max: 98, maxH: 35, w: 800, fill: s.ink }); small(c, s.en, 109, h * .84, 9.5, s.ink, 96);
  },
  tall(c, w, h, s) {
    c.fillStyle = hgrad(c, 0, w, tone(s.ground, -.12), tone(s.ground, .06), tone(s.ground, -.12)); c.fillRect(0, 0, w, h); c.strokeStyle = s.trim; c.lineWidth = 2.2; rr(c, 4.5, 4.5, w - 9, h - 9, 8); c.stroke();
    const L = letters(s.ta), foot = 26, cell = (h - foot - 16) / L.length; let size = 80, k = 1; for (const q of L) { const b = ink(c, q, { size, w: 800 }); k = Math.min(k, (w - 20) / (b.r - b.l), cell * .90 / (b.b - b.t)); } size *= k;
    L.forEach((q, i) => word(c, q, { x: w / 2, y: 10 + cell * (i + .5), size, w: 800, fill: s.ink })); small(c, s.en, w / 2, h - foot / 2 - 3, 13, s.trim, w - 20);
  },
  gantry(c, w, h, s) {
    c.fillStyle = '#0b5f3c'; c.fillRect(0, 0, w, h); c.strokeStyle = '#eef3ec'; c.lineWidth = 3.2; rr(c, 6, 6, w - 12, h - 12, 10); c.stroke(); const W = '#eef3ec';
    c.save(); c.translate(55, h / 2); c.scale(.84, .84); c.rotate(s.arrow === 'left' ? -Math.PI / 2 : s.arrow === 'right' ? Math.PI / 2 : 0); path(c, 'M-8 46 L-8 -8 L-26 10 L-26 -12 L0 -44 L26 -12 L26 10 L8 -8 L8 46 Z', W); c.restore();
    const x1 = s.km ? w - 128 : w - 22, x0 = 110; const P2 = s.ta.split(' '), o1 = { size: 76, w: 700, font: ANEK }, b1 = ink(c, s.ta, o1), two = P2.length === 2 && (x1 - x0 - 8) / (b1.r - b1.l) < .66;
    if (two) lines(c, P2, (x0 + x1) / 2, [h * .225, h * .555], 76, x1 - x0 - 8, 42, { w: 700, font: ANEK, fill: W }); else word(c, s.ta, { x: (x0 + x1) / 2, y: h * .39, max: x1 - x0 - 8, maxH: 70, ...o1, fill: W }); small(c, s.en, (x0 + x1) / 2, h * (two ? .835 : .79), two ? 22 : 27, W, x1 - x0 - 10, 'center', { w: 600 });
    if (s.km) { c.fillStyle = W; c.fillRect(w - 118, 26, 2.4, h - 52); word(c, String(s.km), { x: w - 63, y: h * .40, size: 74, max: 90, w: 700, font: ANEK, fill: W }); word(c, 'கி.மீ', { x: w - 63, y: h * .79, size: 24, max: 80, w: 600, font: ANEK, fill: W }); }
  },
  line(c, w, h, s) {
    c.fillStyle = vgrad(c, 0, h, tone(s.ground, .12), s.ground, tone(s.ground, -.18)); c.fillRect(0, 0, w, h); const fin = s.id === 'line_finish';
    if (fin) for (let r = 0; r < 2; r++) for (let i = 0; i < 48; i++) for (const y of [4, h - 32]) { c.fillStyle = (i + r) % 2 ? '#15161a' : '#f6f3ea'; c.fillRect(i * w / 48, y + r * 14, w / 48 + .3, 14.2); }
    else for (let i = 0; i < 40; i++) for (const y of [0, h]) { c.fillStyle = ['#ffb52e', '#fff4dc', '#e2467b', '#fff4dc'][i % 4]; poly(c, [[i * 24, y], [i * 24 + 24, y], [i * 24 + 12, y ? h - 24 : 24]]); c.fill(); }
    for (const x of [96, w - 96]) { c.save(); c.translate(x, h / 2); for (let k = 3; k > 0; k--) for (let i = 0; i < 16; i++) { const a = i * TAU / 16 + k * .2; disc(c, Math.cos(a) * k * 13, Math.sin(a) * k * 13, 8.6, [, '#fff0b8', '#ffd23a', '#f08a1c'][k]); } disc(c, 0, 0, 9, '#8a2b14'); c.restore(); }
    word(c, s.ta, { x: w * .39, y: h * .5, size: 112, max: 400, maxH: 100, w: 800, fill: '#ffffff', line: tone(s.ground, -.6), lineW: 6, deep: [4, 5, tone(s.ground, -.6)] }); word(c, s.en, { x: w * .745, y: h * .5, size: 64, max: 230, w: 800, font: ANEK, stretch: 'semi-condensed', fill: '#fff4dc', line: tone(s.ground, -.6), lineW: 4 });
  },
  bend(c, w, h, s) { // the number is laid over it by RoadSigns.Batch.bend(), so any count of bends works
    c.fillStyle = s.ground; c.fillRect(0, 0, w, h); c.strokeStyle = s.ink; c.lineWidth = 2.2; rr(c, 3.4, 3.4, w - 6.8, h - 6.8, 4); c.stroke(); word(c, 'வளைவு', { x: w / 2, y: 17, size: 22, max: 70, maxH: 18, w: 700, font: ANEK, fill: s.ink }); },
  arrow(c, w, h, s) { c.fillStyle = s.ground; c.fillRect(0, 0, w, h); c.save(); if (s.id.endsWith('left')) { c.translate(w, 0); c.scale(-1, 1); } c.fillStyle = s.ink; for (const x of [6, 38]) { poly(c, [[x, 5], [x + 15, 5], [x + 32, h / 2], [x + 15, h - 5], [x, h - 5], [x + 17, h / 2]]); c.fill(); } c.restore(); },
  caution(c, w, h, s) {
    if (s.shape === 'plate') { c.fillStyle = s.ground; c.fillRect(0, 0, w, h); c.strokeStyle = s.ink; c.lineWidth = 2.6; rr(c, 4.5, 4.5, w - 9, h - 9, 6); c.stroke(); const p = s.ta.split(' '), two = p.length > 2 || (s.id === 'caution_slow'), k = 1;
      if (two) { lines(c, [p.slice(0, k).join(' '), p.slice(k).join(' ')], w / 2, [20, 45], 27, w - 24, 23, { w: 800, font: ANEK, fill: s.ink }); } else word(c, s.ta, { x: w / 2, y: 31, size: 34, max: w - 20, maxH: 34, w: 800, font: ANEK, fill: s.ink });
      small(c, s.en, w / 2, h - 11.5, 9.5, s.ink, w - 34); return; }
    const T = 78; c.lineJoin = 'round'; c.fillStyle = c.strokeStyle = '#b8211c'; c.lineWidth = 7; poly(c, [[w / 2, 6], [w - 5, T], [5, T]]); c.fill(); c.stroke(); c.fillStyle = c.strokeStyle = '#f4f2ea'; c.lineWidth = 3; poly(c, [[w / 2, 20], [w - 19, T - 6], [19, T - 6]]); c.fill(); c.stroke(); c.save(); c.translate(w / 2, 54); c.scale(.56, .56); c.fillStyle = '#141414'; PICTO[s.icon](c); c.restore();
    rr(c, 1.5, 88, w - 3, h - 89.5, 3); c.fillStyle = s.ground; c.fill(); c.strokeStyle = s.ink; c.lineWidth = 1.5; rr(c, 3.4, 90, w - 6.8, h - 93.5, 2); c.stroke(); const p = s.ta.split(' '); const a = p.length > 1 && s.ta.length > 14 ? [p[0], p.slice(1).join(' ')] : [s.ta];
    lines(c, a, w / 2, a.length > 1 ? [98.5, 112] : [104], 16, w - 12, 13, { w: 700, font: ANEK, fill: s.ink }); small(c, s.en, w / 2, h - 7, 6, s.ink, w - 16);
  },
  wayside(c, w, h, s) {
    c.fillStyle = s.ground; c.fillRect(0, 0, w, h); c.strokeStyle = s.trim; c.lineWidth = 2; rr(c, 3, 3, w - 6, h - 6, 3); c.stroke(); icon(c, s.icon, 26, h / 2, 40, '#20181a');
    const L = s.ta.length > 9 ? s.ta.split(' ') : [s.ta], x = 80; lines(c, L, x, L.length > 1 ? [14.5, 33.5] : [23], L.length > 1 ? 23 : 34, 61, L.length > 1 ? 17.5 : 30, { w: 800, fill: s.ink, deep: [1, 1.1, tone(s.ground, -.35)] }); small(c, s.en, x, h - 9, 6.6, s.ink, 62);
  },
  welcome(c, w, h, s) {
    c.fillStyle = s.ground; c.fillRect(0, 0, w, h); c.strokeStyle = s.trim; c.lineWidth = 5; c.strokeRect(6, 6, w - 12, h - 12); c.lineWidth = 1.4; c.strokeRect(12, 12, w - 24, h - 24); for (const [x, y, a, b] of [[15, 15, 1, 1], [w - 15, 15, -1, 1], [15, h - 15, 1, -1], [w - 15, h - 15, -1, -1]]) curl(c, x, y, .95, a, b, s.trim);
    word(c, s.ta, { x: w / 2, y: 40, size: 50, max: w - 80, maxH: 42, w: 800, fill: s.ink }); word(c, s.tag_ta, { x: w / 2, y: 78, size: 22, max: w - 44, w: 700, font: ANEK, fill: '#8a2417' }); small(c, s.en, w / 2, 101, 10, s.ink, w - 104);
  },
  stone(c, w, h, s) { // rounded head; the see-through corners are cut away
    c.beginPath(); c.moveTo(0, h); c.lineTo(0, 24); c.bezierCurveTo(0, 8, 10, 0, w / 2, 0); c.bezierCurveTo(w - 10, 0, w, 8, w, 24); c.lineTo(w, h); c.closePath(); c.save(); c.clip(); c.fillStyle = s.ground; c.fillRect(0, 0, w, h); c.fillStyle = s.trim; c.fillRect(0, 0, w, 27);
    path(c, `M${w / 2 - 7} 19 L${w / 2} 7 L${w / 2 + 7} 19 Z`, '#f4f2ea'); c.restore(); const n = s.ta.split(' '); n.forEach((q, i) => word(c, q, { x: w / 2, y: n.length > 1 ? 34.5 + i * 11 : 39, size: 15, max: w - 5, maxH: n.length > 1 ? 9.6 : 14, w: 800, font: ANEK, fill: s.ink })); word(c, s.tag_ta, { x: w / 2, y: 82, size: 9.5, max: 26, w: 700, font: ANEK, fill: s.ink });
  },
  digit(c, w, h, s) { word(c, s.ta, { x: w / 2, y: h / 2, size: 19.5, max: w - 1.6, maxH: h - 2, w: 800, font: ANEK, fill: s.ink }); },
  tea(c, w, h, s) {
    c.fillStyle = s.ground; c.fillRect(0, 0, w, h); c.fillStyle = tone(s.ground, .16); poly(c, [[0, 0], [66, 0], [48, h], [0, h]]); c.fill(); c.fillStyle = s.trim; c.fillRect(0, h - 18, w, 18); c.strokeStyle = '#f4f2ea'; c.lineWidth = 1.4; rr(c, 3, 3, w - 6, h - 6, 3); c.stroke();
    icon(c, 'tea', 31, 28, 42, '#1a1416'); icon(c, 'vadai', w - 28, 28, 40, '#1a1416'); word(c, s.ta, { x: 126, y: 27, size: 44, max: 122, maxH: 38, w: 800, fill: s.ink, line: tone(s.ground, -.6), lineW: 1.4, deep: [1.8, 2, tone(s.ground, -.6)] }); word(c, s.tag_ta, { x: 86, y: h - 11, size: 10, max: 134, maxH: 9.6, w: 700, font: ANEK, fill: '#1a2a3a' }); small(c, s.en, w - 40, h - 11, 7.6, '#1a2a3a', 56);
  },
  prices(c, w, h, s) {
    c.fillStyle = '#7a5230'; c.fillRect(0, 0, w, h); c.fillStyle = s.ground; c.fillRect(4, 4, w - 8, h - 8); word(c, s.ta, { x: w / 2, y: 14, size: 14, max: w - 16, w: 700, fill: s.trim }); c.strokeStyle = s.trim; c.lineWidth = .7; c.beginPath(); c.moveTo(12, 23.5); c.quadraticCurveTo(w / 2, 25, w - 12, 23); c.stroke();
    s.rows.forEach(([a, p], i) => { const y = 34 + i * 12.6; const m = word(c, a, { x: 10, y, size: 11.5, max: 34, w: 600, align: 'left', fill: s.ink }), q = word(c, '₹' + p, { x: w - 10, y, size: 11.5, w: 600, align: 'right', fill: s.ink }); c.fillStyle = 'rgba(240,239,230,.6)'; for (let x = m.x + m.w + 3; x < q.x - 2; x += 2.6) c.fillRect(x, y + 2.4, .8, .8); });
  },
  note(c, w, h, s) { c.fillStyle = s.ground; c.fillRect(0, 0, w, h); c.strokeStyle = s.trim; c.lineWidth = 1.4; rr(c, 2.4, 2.4, w - 4.8, h - 4.8, 2); c.stroke(); word(c, 'இன்று ரொக்கம்,', { x: w / 2, y: 12, size: 15, max: w - 14, w: 800, fill: s.ink }); word(c, 'நாளை கடன்', { x: w / 2, y: 27, size: 15, max: w - 14, w: 800, fill: s.trim }); small(c, s.en, w / 2, h - 6, 4.6, '#3a3430', w - 14); },
  bus(c, w, h, s) { // small amber lamps in rows
    const P = 1.0, nx = Math.floor(w / P), ny = Math.floor(h / P), k = 4, o = new OffscreenCanvas(nx * k, ny * k), q = o.getContext('2d', { willReadFrequently: true }); q.scale(k, k); word(q, s.route, { x: 5, y: ny / 2, size: 30, max: 34, w: 700, font: ANEK, align: 'left', fill: '#fff' }); word(q, s.ta, { x: 42 + (nx - 46) / 2, y: ny * .37, size: 23, max: nx - 50, maxH: 19, w: 600, font: ANEK, stretch: 'semi-expanded', fill: '#fff' }); word(q, s.en, { x: 42 + (nx - 46) / 2, y: ny * .83, size: 9.5, max: nx - 50, maxH: 7.4, w: 600, font: ANEK, stretch: 'expanded', fill: '#fff' });
    const d = q.getImageData(0, 0, nx * k, ny * k).data; c.fillStyle = '#0b0b0c'; c.fillRect(0, 0, w, h); const r = rng(hash(s.id));
    for (let y = 0; y < ny; y++) for (let x = 0; x < nx; x++) { let a = 0; for (let j = 0; j < k; j++) for (let i = 0; i < k; i++) a += d[((y * k + j) * nx * k + x * k + i) * 4 + 3]; a /= k * k * 255; const on = a > .42 && r() > .006; disc(c, (x + .5) * P, (y + .5) * P, .40, on ? `rgb(255,${150 + r() * 22 | 0},${30 + r() * 20 | 0})` : '#211a14'); }
  },
  busside(c, w, h, s) { c.fillStyle = s.ground; c.fillRect(0, 0, w, h); c.fillStyle = s.trim; c.fillRect(0, 0, 25, h); word(c, s.route, { x: 12.5, y: h / 2, size: 20, max: 20, w: 800, font: ANEK, fill: '#fff' }); word(c, s.ta, { x: 87, y: 9.4, size: 14, max: 110, maxH: 13, w: 800, font: ANEK, fill: s.ink }); word(c, s.tag_ta, { x: 87, y: h - 6.2, size: 6.4, max: 116, w: 600, font: ANEK, fill: s.trim }); },
  label(c, w, h, s) { c.fillStyle = s.ground; c.fillRect(0, 0, w, h); if (!s.id.startsWith('auto')) { c.strokeStyle = s.trim; c.lineWidth = .5; rr(c, .9, .9, w - 1.8, h - 1.8, 1); c.stroke(); } const e = !!s.en; word(c, s.ta, { x: e ? w * .39 : w / 2, y: h / 2, size: 11, max: e ? w * .62 : w - 6, maxH: h * .72, w: 800, font: e ? ANEK : BALOO, fill: s.ink }); if (e) small(c, s.en, w * .86, h / 2, 5.4, s.ink, w * .2); },
  tail(c, w, h, s) { // flowers and a scalloped edge, as on hand-painted lorries
    const D = tone(s.ground, -.45), pale = hex(s.ground)[1] > 150; c.fillStyle = s.ground; c.fillRect(0, 0, w, h); for (let i = 0; i < 44; i++) for (const y of [0, h]) { disc(c, (i + .5) * 5, y, 2.5, i % 2 ? s.trim : '#f7f2e2'); }
    c.strokeStyle = pale ? D : '#f7f2e2'; c.lineWidth = .7; c.strokeRect(4, 4.6, w - 8, h - 9.2);
    for (const sx of [-1, 1]) { c.save(); c.translate(w / 2 + sx * (w / 2 - 21), h / 2); c.scale(sx, 1); for (const [a, r] of [[2.5, 15], [3.75, 15], [.2, 15], [-.6, 14], [.95, 14]]) { c.save(); c.rotate(a); path(c, `M0 0 Q${r * .6} -5 ${r} 0 Q${r * .6} 5 0 0`, '#3f9a4c', '#1d5a2c', .5); path(c, `M2 0 L${r - 2} 0`, null, '#bfe39a', .5); c.restore(); }
      for (let i = 0; i < 9; i++) { const a = i * TAU / 9; disc(c, Math.cos(a) * 6.6, Math.sin(a) * 6.6, 4.3, '#ffffff'); disc(c, Math.cos(a) * 6.3, Math.sin(a) * 6.3, 3.7, s.trim); } for (let i = 0; i < 7; i++) { const a = i * TAU / 7; disc(c, Math.cos(a) * 3.2, Math.sin(a) * 3.2, 2.2, tone(s.trim, .45)); } disc(c, 0, 0, 2.2, '#f6c31c'); c.restore(); }
    word(c, s.ta, { x: w / 2, y: h * .43, size: 25, max: w - 84, maxH: 20, w: 800, fill: s.ink, line: pale ? '#fff' : D, lineW: 1.1, deep: [1.1, 1.2, D] }); small(c, s.en, w / 2, h * .80, 7.4, s.ink, w - 96, 'center', { w: 800 });
  },
  fuel(c, w, h, s) { // the invented brand Minmini: teal and cream, a firefly with a green-yellow lamp
    const id = s.id; c.fillStyle = s.ground; c.fillRect(0, 0, w, h);
    if (id === 'fuel_name') {
      c.fillStyle = '#0b5f63'; poly(c, [[0, 0], [96, 0], [76, h], [0, h]]); c.fill(); c.fillStyle = s.trim; poly(c, [[96, 0], [106, 0], [86, h], [76, h]]); c.fill(); firefly(c, 43, h / 2 + 1, 58);
      word(c, s.ta, { x: 118, y: h * .52, size: 60, max: 210, maxH: 48, w: 800, align: 'left', fill: s.ink }); word(c, s.en, { x: 346, y: h * .52, size: 30, max: 104, w: 800, font: ANEK, stretch: 'expanded', align: 'left', fill: s.ink });
      c.fillStyle = '#0b5f63'; c.fillRect(462, 12, 1.6, h - 24); word(c, s.tag_ta, { x: 530, y: h * .37, size: 24, max: 122, maxH: 20, w: 700, font: ANEK, fill: s.ink }); small(c, s.tag_en, 530, h * .74, 12, s.ink, 116);
    } else if (id === 'fuel_brand') {
      c.strokeStyle = s.trim; c.lineWidth = 2.4; rr(c, 5, 5, w - 10, h - 10, 7); c.stroke(); firefly(c, w / 2, 45, 74); word(c, s.ta, { x: w / 2, y: 97, size: 46, max: w - 34, maxH: 31, w: 800, fill: s.ink }); small(c, s.en, w / 2, 124, 13, s.trim, w - 60, 'center', { stretch: 'expanded' });
    } else if (id === 'fuel_prices') {
      c.fillStyle = s.ink; c.fillRect(0, 0, w, 47); word(c, s.ta, { x: w / 2, y: 19, size: 25, max: w - 20, maxH: 21, w: 800, fill: '#fff8e2' }); small(c, s.en, w / 2, 39, 8, '#d6e84a', w - 50);
      s.rows.forEach(([a, p], i) => { const y = 52 + i * 52.5; c.fillStyle = i % 2 ? '#e6dfc6' : '#f8f3e2'; c.fillRect(5, y, w - 10, 48); word(c, a, { x: 13, y: y + 24, size: 24, max: 74, maxH: 21, w: 800, font: ANEK, align: 'left', fill: s.ink });
        rr(c, 95, y + 6, 97, 36, 3); c.fillStyle = '#12100e'; c.fill(); const f = i < 2; word(c, (f ? '₹' : '') + p, { x: 143.5, y: y + 24, size: 26, max: 86, maxH: f ? 23 : 19, w: 700, font: ANEK, fill: f ? '#ff8a2a' : '#b9ee4a' }); });
    } else if (id === 'fuel_pump') {
      c.fillStyle = '#0b5f63'; c.fillRect(0, 0, w, 13); firefly(c, 7.5, 6.8, 12); word(c, s.ta, { x: w / 2 + 3, y: 6.8, size: 10, max: 46, maxH: 9, w: 800, font: ANEK, fill: '#fff8e2' });
      [['₹', '510.00'], ['லிட்டர்', '5.00'], ['விலை', '102.00']].forEach(([a, p], i) => { const y = 15.5 + i * 12.6; rr(c, 27, y, 55, 10.8, 1); c.fillStyle = '#a9b795'; c.fill(); word(c, a, { x: 14.5, y: y + 5.4, size: 6.6, max: 20, maxH: 7, w: 700, font: ANEK, fill: s.ink }); word(c, p, { x: 79, y: y + 5.4, size: 9.6, w: 700, font: ANEK, stretch: 'expanded', align: 'right', fill: '#1b2314' }); });
    } else if (id === 'fuel_air') {
      c.strokeStyle = s.trim; c.lineWidth = 1.5; rr(c, 3, 3, w - 6, h - 6, 3); c.stroke(); lines(c, s.ta.split(' '), w / 2, [17, 36], 21, w - 16, 16.5, { w: 800, fill: s.ink }); small(c, s.en, w / 2, h - 9.5, 7.4, s.trim, w - 20);
    } else if (id === 'fuel_office') {
      c.fillStyle = s.trim; c.fillRect(0, h - 5, w, 2.6); word(c, s.ta, { x: 14, y: h * .45, size: 34, max: 318, maxH: 29, w: 800, align: 'left', fill: s.ink }); small(c, s.en, 416, h * .47, 12, s.trim, 146);
    } else if (id === 'fuel_nosmoke') {
      const x = w / 2, y = 26; disc(c, x, y, 21, s.trim); disc(c, x, y, 16.6, '#f8f6ee'); c.fillStyle = s.ink; c.fillRect(x - 12, y + 1.4, 17, 4.6); c.fillStyle = '#d9641e'; c.fillRect(x + 5.6, y + 1.4, 4.4, 4.6); path(c, `M${x + 8} ${y - 1} q-3 -3 0 -5.5 q3 -2.5 0 -5`, null, s.ink, 1.5); c.save(); c.translate(x, y); c.rotate(.78); c.fillStyle = s.trim; c.fillRect(-18, -2.1, 36, 4.2); c.restore();
      lines(c, s.ta.split(' '), w / 2, [52.4, 60.6], 9, w - 7, 7.6, { w: 800, font: ANEK, fill: s.ink }); small(c, s.en, w / 2, h - 3.7, 4, s.trim, w - 12);
    } else { // on the road before a station
      c.strokeStyle = s.trim; c.lineWidth = 2.4; rr(c, 4, 4, w - 8, h - 8, 6); c.stroke(); rr(c, 12, 14, 48, 72, 4); c.fillStyle = '#f4f6f4'; c.fill(); c.save(); c.translate(36, 50); c.scale(.62, .62); c.fillStyle = '#14181c';
      rr(c, -27, -40, 38, 78, 4); c.fill(); c.fillRect(-31, 36, 46, 7); c.fillStyle = '#f4f6f4'; rr(c, -21, -33, 26, 22, 2); c.fill(); path(c, 'M11 -4 L18 -4 Q23 -4 23 2 L23 22 Q23 29 28 29 Q33 29 33 22 L33 -14 L22 -28', null, '#14181c', 5); c.restore();
      word(c, s.ta, { x: 108, y: 26, size: 26, max: 86, maxH: 19, w: 800, font: ANEK, fill: s.ink }); word(c, s.tag_ta, { x: 108, y: 56, size: 34, max: 84, maxH: 27, w: 800, font: ANEK, fill: s.ink }); small(c, s.en, 108, 84, 10, s.ink, 60); }
  },
};
