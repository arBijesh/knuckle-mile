"""Town bus: every measure the shape and its picture share. Metres. Blender axes: +Y ahead (Godot -Z), +X the right-hand side, Z up.
The body skin is one sheet unrolled as (s, z): s runs round the plan from the middle of the front, + to the right, to the middle of the rear."""
import math
import numpy as np
PI = math.pi
HW, YF, YR = 1.25, 5.17, -5.17            # half width, front and rear skin (bumpers reach 5.25)
RF, RR, AL = .24, .16, math.radians(9)    # front and rear corner radius, bow of the front
RB = (HW - RF * (1 - math.sin(AL))) / math.sin(AL)
S1 = RB * AL; S2 = S1 + RF * (PI / 2 - AL)
YS = YF - RB * (1 - math.cos(AL)) - RF * math.cos(AL)      # where the straight side begins
S3 = S2 + YS - (YR + RR); S4 = S3 + RR * PI / 2; S5 = S4 + HW - RR
C1, C2 = (S1 + S2) / 2, (S3 + S4) / 2     # corner middles: front, side and rear pictures meet here
Z0, ZT = .40, 2.72                        # skirt and top of the wall
def sy(y): return S2 + YS - y             # s of a place on the straight side
def ys(s): return S2 + YS - s

def plan(s):
    """point and outward normal of the plan curve, vectorised"""
    s = np.asarray(s, float); s = np.where(s > S5 + 1e-9, s - 2 * S5, s); q = np.abs(s); sg = np.where(s < 0, -1., 1.)
    a = np.clip(q, 0, S1) / RB; x = RB * np.sin(a); y = YF - RB * (1 - np.cos(a)); th = a.copy()
    b = np.clip(q - S1, 0, S2 - S1) / RF
    x += RF * (np.sin(AL + b) - math.sin(AL)); y -= RF * (math.cos(AL) - np.cos(AL + b)) ; th = th + b
    y -= np.clip(q - S2, 0, S3 - S2)
    c = np.clip(q - S3, 0, S4 - S3) / RR; x -= RR * (1 - np.cos(c)); y -= RR * np.sin(c); th = th + c
    x -= np.maximum(q - S4, 0)
    return np.stack([x * sg, y], -1), np.stack([np.sin(th) * sg, np.cos(th)], -1)

_Z = np.array([.36, .52, .80, 1.40, 1.55, 2.38, 2.56, 2.72, 2.80])
_DS = np.array([.034, .010, .0, .0, .004, .060, .076, .100, .124])      # how far the side leans in
_DF = np.array([.034, .010, .0, .0, .010, .150, .182, .212, .236])      # front: raked screen
_DR = np.array([.030, .010, .0, .0, .003, .045, .058, .082, .104])
def _herm(z, D):
    z = np.clip(z, _Z[0], _Z[-1]); i = np.clip(np.searchsorted(_Z, z, 'right') - 1, 0, len(_Z) - 2); d = np.diff(D) / np.diff(_Z)
    m = np.empty(len(_Z)); m[0] = d[0]; m[-1] = d[-1]; m[1:-1] = np.where(d[:-1] * d[1:] <= 0, 0, 2 * d[:-1] * d[1:] / (d[:-1] + d[1:] + 1e-12))
    h = _Z[i + 1] - _Z[i]; t = (z - _Z[i]) / h
    return (2*t**3-3*t**2+1)*D[i] + (t**3-2*t**2+t)*h*m[i] + (-2*t**3+3*t**2)*D[i+1] + (t**3-t**2)*h*m[i+1]
def lean(z, N):
    f = _DF * 1.; end = np.where(N[..., 1] > 0, _herm(z, f), _herm(z, _DR)); return _herm(z, _DS) * N[..., 0] ** 2 + end * N[..., 1] ** 2
def surf(s, z, off=0.):
    """body skin: position and normal, pushed out by off"""
    s = np.asarray(s, float); z = np.asarray(z, float); P, N = plan(s); d = lean(z, N); g = (lean(z + .01, N) - lean(z - .01, N)) / .02
    n = np.stack([N[..., 0], N[..., 1], g], -1); n /= np.linalg.norm(n, axis=-1, keepdims=True)
    p = np.stack([P[..., 0] - N[..., 0] * d, P[..., 1] - N[..., 1] * d, z], -1); return p + n * np.asarray(off, float)[..., None] if np.ndim(off) else p + n * off, n

# ---- openings, given as y (side) or x (ends)
R_WHEEL, W_TYRE = .515, .275
AX_F, AX_R = 3.40, -2.12
ARCH = .595
SILL, HEAD = 1.50, 2.35
DOORS = [(2.64, 1.62), (-2.86, -3.94)]                                        # left side: front edge, rear edge
def bays(a, b, n, gap=.085):
    w = (a - b + gap) / n; return [(a - i * w, a - i * w - w + gap) for i in range(n)]
WIN_L = bays(4.66, 2.76, 2) + bays(1.50, -2.74, 5) + bays(-4.06, -4.88, 1)
CAB = (4.66, 3.72)                                                            # driver's door window
WIN_R = [CAB] + bays(3.60, -4.88, 9)
OPEN_L, OPEN_R = {3, 5, 6}, {2, 4, 5, 8}                                       # windows slid half open
SCREEN = (.035, 1.255, 1.30, 2.28)                                            # one half: s from, s to, z from, z to
REAR_WIN = (.04, .84, 1.58, 2.26)
LAMP_F = (.56, 1.17, .775, 1.005)                                             # recess in the front
GRILLE = (0, .47, .74, 1.05)
SKIRT_R = [(1.15, .30, .50, .92), (.18, -1.30, .50, .92), (-3.05, -3.85, .52, .95)]    # hatches y0,y1,z0,z1
SKIRT_L = [(1.28, .40, .50, .92), (.28, -1.30, .50, .92)]
# ---- blank lettering panels: name: (kind, centre along, z0, z1, half width, pixel box in the 1024 board picture)
BOARDS = {
    'Board_Front': ('front', 0., 2.385, 2.625, .82, (16, 16, 1008, 161)),
    'Board_Rear': ('rear', -.24, 2.385, 2.575, .58, (16, 177, 652, 281)),
    'Board_Slogan': ('rear', -.30, 1.10, 1.34, .46, (16, 297, 636, 459)),
    'Board_Name_Left': ('left', .0, 1.03, 1.31, 1.28, (16, 705, 1008, 813)),
    'Board_Name_Right': ('right', -.0, 1.03, 1.31, 1.28, (16, 829, 1008, 937)),
    'Board_Route_Left': ('left', .56, 2.425, 2.585, .80, (16, 475, 1008, 574)),
    'Board_Route_Right': ('right', .56, 2.425, 2.585, .80, (16, 590, 1008, 689)),
}
def board_s(b):
    """s of the panel's left and right edge as a reader standing outside sees them (rear: s runs on past S5)"""
    k, c, z0, z1, h, _ = b
    if k == 'front': return c + h, c - h
    if k == 'rear': return S5 - (c - h), S5 - (c + h)
    if k == 'left': return -sy(c + h), -sy(c - h)
    return sy(c - h), sy(c + h)

# ---- atlas 2048: name: (x0, y0, x1, y1) from the top left
PX = 2048; PPM = 200.; PPE = 280.
Q0 = C1
REG = {'left': (4, 0, 2044, 480), 'right': (4, 480, 2044, 960), 'front': (0, 960, 690, 1632), 'rear': (690, 960, 1380, 1632), 'roof': (0, 1640, 1200, 1944)}
ZTOP = 2.76
SW = ['frame', 'rubber', 'alu', 'rim', 'chrome', 'hole', 'plastic', 'glassdark', 'rail', 'rexine', 'inner', 'floor', 'skin', 'hair', 'shirtA', 'shirtB', 'sareeA', 'sareeB', 'red', 'teal',
      'cream', 'ochre', 'amber', 'steel', 'flap', 'hub', 'white', 'khaki', 'dash', 'brown', 'mirror', 'oil']
def swbox(n):
    i = SW.index(n); return 1388 + (i % 6) * 110, 964 + (i // 6) * 110, 1388 + (i % 6) * 110 + 106, 964 + (i // 6) * 110 + 106
REG['tread'] = (1216, 1660, 1472, 1788); REG['wall'] = (1488, 1660, 1744, 1788); REG['rimface'] = (1760, 1652, 2040, 1932)
def uv_px(x, y): return np.stack([np.asarray(x, float) / PX, 1 - np.asarray(y, float) / PX], -1)
def uv_skin(s, z, mid):
    """mid: s of the face's middle, decides which picture the face uses"""
    v = np.asarray(z, float); a = abs(mid)
    if a <= C1: x0, y0, x1, y1 = REG['front']; return uv_px((x0 + x1) / 2 - np.asarray(s) * PPE, y0 + (ZTOP - v) * PPE)
    if a >= C2:
        x0, y0, x1, y1 = REG['rear']; q = np.where(np.asarray(s) > 0, S5 - np.asarray(s), -(S5 + np.asarray(s))); return uv_px((x0 + x1) / 2 + q * PPE, y0 + (ZTOP - v) * PPE)
    x0, y0, x1, y1 = REG['right' if mid > 0 else 'left']; return uv_px(x0 + (np.abs(s) - Q0) * PPM, y0 + (ZTOP - v) * PPM)
