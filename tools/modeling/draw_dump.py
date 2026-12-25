"""Side view strip from the triangle dumps of scenes/test_suspension.tscn: draw_dump.py out.png a.bin b.bin ... (Blender's python, no window)"""
import struct, sys, zlib
import numpy as np
W, H, Y0, Z0, M = 470, 470, -.08, -1.12, 1 / .00485      # pixels, lowest height, front edge, pixels per metre
sun = np.array([.75, .6, -.3]); sun /= np.linalg.norm(sun)
def draw(path):
    a = np.fromfile(path, '<f4').reshape(-1, 12); T = a[:, :9].reshape(-1, 3, 3).astype(float); col = a[:, 9:]
    n = np.cross(T[:, 1] - T[:, 0], T[:, 2] - T[:, 0]); area = np.linalg.norm(n, axis=1) / 2; ok = area > 1e-10; T, col, n, area = T[ok], col[ok], n[ok], area[ok]
    n /= 2 * area[:, None]; n *= np.sign(n[:, :1] + 1e-9)                    # seen from the right, +x
    light = .35 + .65 * np.clip(n @ sun, 0, 1); k = np.maximum(1, np.ceil(area * M * M * 3).astype(int)); i = np.repeat(np.arange(len(T)), k); r = np.random.default_rng(1).random((len(i), 2)); f = r.sum(1) > 1; r[f] = 1 - r[f]
    P = T[i, 0] + (T[i, 1] - T[i, 0]) * r[:, :1] + (T[i, 2] - T[i, 0]) * r[:, 1:]
    X = ((P[:, 2] - Z0) * M).astype(int); Y = (H - (P[:, 1] - Y0) * M).astype(int); ok = (X >= 0) & (X < W) & (Y >= 0) & (Y < H); q = np.argsort(P[ok, 0], kind='stable')
    im = np.full((H, W, 3), .82); im[int(H + Y0 * M):] = .45; im[::int(.1 * M), :, :] *= .96
    im[Y[ok][q], X[ok][q]] = np.clip(col[i[ok]] * light[i[ok], None], 0, 1)[q]
    return im
im = (np.concatenate([draw(p) for p in sys.argv[2:]], 1) * 255).astype('u1'); h, w, _ = im.shape
raw = b''.join(b'\0' + im[y].tobytes() for y in range(h)); chunk = lambda t, d: struct.pack('>I', len(d)) + t + d + struct.pack('>I', zlib.crc32(t + d))
open(sys.argv[1], 'wb').write(b'\x89PNG\r\n\x1a\n' + chunk(b'IHDR', struct.pack('>IIBBBBB', w, h, 8, 2, 0, 0, 0)) + chunk(b'IDAT', zlib.compress(raw)) + chunk(b'IEND', b''))
