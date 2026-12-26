"""Draws the letters of the number plates: narrow, even strokes, square ends, as stamped on Indian plates. Own drawings, no font.
  /Applications/Blender.app/Contents/Resources/5.3/python/bin/python3.13 tools/modeling/plate_letters.py      (any Python with numpy)
Writes assets/textures/plate_letters.png, 12 across and 3 down, 0-9 then A-Z. Red: distance to the edge of the stroke, 0.5 on it.
Green: how much of the pixel is stroke, for plates far away. assets/shaders/number_plate.gdshader reads both."""
import math, os, struct, zlib
import numpy as np
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '../../assets/textures/plate_letters.png')
W, H, S = 32., 65., 9.0                     # millimetres on a 500 x 120 plate: width, height, stroke
CW, CH, PX, REACH = 64, 96, 72 / 65., 8.    # cell, pixels per millimetre, pixels from the edge to full red
l, r, b, t, m = S / 2, W - S / 2, S / 2, H - S / 2, W / 2; R = (r - l) / 2


def arc(cx, cy, a0, a1, rx=R, ry=None):
    n = max(6, int(abs(a1 - a0) / 6)); return [(cx + rx * math.cos(math.radians(a)), cy + (ry or rx) * math.sin(math.radians(a))) for a in np.linspace(a0, a1, n)]


def L(*p, s=S): return (list(p), True, s)                       # square ends
def C(p): return (p + p[:1], False, S)                          # closed
B, T = b + R, t - R
G = {
    '0': [C(arc(m, T, 0, 180) + arc(m, B, 180, 360))],
    '1': [L((18.5, 0), (18.5, H)), L((18, 60.5), (6.5, 48.5))],
    '2': [L((l, T - 2.5), *arc(m, T, 180, -28), (l + 1.2, b + 1)), L((0, b), (W, b))],
    '3': [L((l, T - .5), *arc(m, T, 180, 0), *arc(m, 45.5, 0, -90), (12, 45.5 - R)), L((12, 34.25), *arc(m, 23, 90, 0), *arc(m, B, 0, -180), (l, B + .5))],
    '4': [L((17.5, 68), (4.2, 17)), L((0, 16.5), (W, 16.5)), L((22.5, 0), (22.5, 36))],
    '5': [L((2.2, t), (30, t)), L((l + .8, H), (l + .8, 30)), L((l + .8, 32.5), *arc(m, 27.5, 120, 0), *arc(m, B, 0, -180), (l, B + .5))],
    '6': [C(arc(m, 27.5, 0, 180) + arc(m, B, 180, 360)), L((l, 24), *arc(m, T, 180, 0), (r, T - .5))],
    '7': [L((0, t), (W, t)), L((28, 63), (11, -4))],
    '8': [C(arc(m, 49.6, 0, 180, 10.6) + arc(m, 45.4, 180, 360, 10.6)), C(arc(m, 23.2, 0, 180) + arc(m, B, 180, 360))],
    'A': [L((3.2, -4), (14.4, 69)), L((28.8, -4), (17.6, 69)), L((8, 17.5), (24, 17.5))],
    'B': [L((l, 0), (l, H)), L((l, t), (17, t), *arc(16.6, 49.6, 90, 0, 9.8, 10.9), *arc(16.6, 45.3, 0, -90, 9.8, 10.9), (l, 34.4)), L((l, 34.4), *arc(m, 23.2, 90, 0), *arc(m, B, 0, -90), (l, b))],
    'C': [L((r, 43), *arc(m, T, 0, 180), *arc(m, B, 180, 360), (r, 22))],
    'D': [L((l, 0), (l, H)), L((l, t), (15, t), *arc(15, t - 12.2, 90, 0, 12.2), *arc(15, b + 12.2, 0, -90, 12.2), (l, b))],
    'E': [L((l, 0), (l, H)), L((0, t), (30.5, t)), L((0, 33.5), (27, 33.5)), L((0, b), (30.5, b))],
    'F': [L((l, 0), (l, H)), L((0, t), (30.5, t)), L((0, 32.5), (27, 32.5))],
    'G': [L((r, 45), *arc(m, T, 0, 180), *arc(m, B, 180, 360), (r, 32)), L((17.5, 29.5), (W, 29.5))],
    'H': [L((l, 0), (l, H)), L((r, 0), (r, H)), L((l, 33), (r, 33))],
    'I': [L((m, 0), (m, H))],
    'J': [L((r, H), *arc(m, B, 0, -180), (l, B + 5))],
    'K': [L((l, 0), (l, H)), L((29, 69), (6, 25)), L((12.2, 40), (29, -4))],
    'L': [L((l, 0), (l, H)), L((0, b), (30, b))],
    'M': [L((l - .3, 0), (l - .3, H), s=8.4), L((r + .3, 0), (r + .3, H), s=8.4), L((4.6, 67), (16, 27), s=7.6), L((27.4, 67), (16, 27), s=7.6)],
    'N': [L((l, 0), (l, H)), L((r, 0), (r, H)), L((4.4, 67), (27.6, -2), s=8.6)],
    'P': [L((l, 0), (l, H)), L((l, t), (m, t), *arc(m, T, 90, 0), *arc(m, 40.5, 0, -90), (l, 40.5 - R))],
    'Q': [C(arc(m, T, 0, 180) + arc(m, B, 180, 360)), L((17, 17), (30, -1.5), s=8)],
    'R': [L((l, 0), (l, H)), L((l, t), (m, t), *arc(m, T, 90, 0), *arc(m, 41.5, 0, -90), (l, 41.5 - R)), L((15, 32), (28.6, -4))],
    'S': [L((r, T - 1), *arc(m, T, 0, 180), *arc(m, 45.5, 180, 270), *arc(m, 23, 90, 0), *arc(m, B, 0, -180), (l, B + 1))],
    'T': [L((0, t), (W, t)), L((m, 0), (m, H))],
    'U': [L((l, H), *arc(m, B, 180, 360), (r, H))],
    'V': [L((3.6, 69), (15, -4)), L((28.4, 69), (17, -4))],
    'W': [L((2.6, 69), (9.2, -4), s=7), L((9.2, -2), (16, 50), s=6.4), L((16, 50), (22.8, -2), s=6.4), L((29.4, 69), (22.8, -4), s=7)],
    'X': [L((3, 69), (29, -4)), L((29, 69), (3, -4))],
    'Y': [L((3, 69), (m, 30)), L((29, 69), (m, 30)), L((m, 0), (m, 32))],
    'Z': [L((0, t), (W, t)), L((0, b), (W, b)), L((27.6, 62), (4.4, 3))],
}
G['9'] = [([(W - x, H - y) for x, y in p], e, s) for p, e, s in G['6']]


def away(X, Y, a, c, h, free0, free1):
    """distance to one straight piece of stroke; a free end is cut square, the other one is round"""
    d = np.array(c) - np.array(a); n = math.hypot(*d); d = d / n; u = (X - a[0]) * d[0] + (Y - a[1]) * d[1]; v = np.abs((Y - a[1]) * d[0] - (X - a[0]) * d[1]) - h
    out = np.where(u < 0, np.hypot(u, v + h) - h, np.where(u > n, np.hypot(u - n, v + h) - h, v))
    for free, e in ((free0, -u), (free1, u - n)):
        if free: out = np.where(e > -h, np.minimum(np.maximum(e, v), 0) + np.hypot(np.maximum(e, 0), np.maximum(v, 0)), out)
    return out


def glyph(ch, k):
    """distance in millimetres, k samples a pixel each way"""
    x = ((np.arange(CW * k) + .5) / k - CW / 2) / PX + W / 2; y = H / 2 - ((np.arange(CH * k) + .5) / k - CH / 2) / PX; X, Y = np.meshgrid(x, y); D = np.full(X.shape, 99.)
    for p, ends, s in G[ch]:
        p = [q for i, q in enumerate(p) if i == 0 or math.dist(q, p[i - 1]) > .01]
        for i in range(len(p) - 1): D = np.minimum(D, away(X, Y, p[i], p[i + 1], s / 2, ends and i == 0, ends and i == len(p) - 2))
    return np.maximum(D, np.maximum(-Y, Y - H))


if __name__ == '__main__':
    sheet = np.zeros((3 * CH, 12 * CW, 3), np.uint8); K = 6
    for i, ch in enumerate('0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ'):
        if ch not in G: continue                 # O is never used
        y, x = i // 12 * CH, i % 12 * CW; red = np.clip(.5 - glyph(ch, 1) * PX / REACH * .5, 0, 1)
        green = np.clip(.5 - glyph(ch, K) * PX * K, 0, 1).reshape(CH, K, CW, K).mean((1, 3))
        sheet[y:y + CH, x:x + CW, 0] = np.round(red * 255); sheet[y:y + CH, x:x + CW, 1] = np.round(green * 255)
    h, w = sheet.shape[:2]; rows = b''.join(b'\0' + sheet[q].tobytes() for q in range(h)); part = lambda n, d: struct.pack('>I', len(d)) + n + d + struct.pack('>I', zlib.crc32(n + d))
    open(OUT, 'wb').write(b'\x89PNG\r\n\x1a\n' + part(b'IHDR', struct.pack('>IIBBBBB', w, h, 8, 2, 0, 0, 0)) + part(b'IDAT', zlib.compress(rows, 9)) + part(b'IEND', b''))
    print('%s: %d x %d, %d letters' % (os.path.relpath(OUT), w, h, len(G)))
