# Builds the Indian roadside kit: guard stone, parapet block, kilometre stone, concrete power poles, the cloth arch of start
# and finish, the stone railway arch and the concrete water channel over the road. All shapes are made here, nothing is copied.
#   tools/heavy.sh blender -b --factory-startup -P tools/modeling/road_kit_in.py -- <out folder> [names...]
#   godot --headless --path . -s tools/modeling/road_kit_pack.gd -- <out folder>
# Written in game axes: x right, y up, z towards the oncoming rider. Each corner of a triangle is stored as 12 floats:
# place 3, normal 3, paint 3 (sRGB), edge wear 1, finish 1, trim 1. Finishes are listed in assets/shaders/road_kit.gdshader.
import bpy, bmesh, sys, math, random, array, os
from mathutils import Vector, Matrix
args = sys.argv[sys.argv.index("--") + 1:]
OUT, ONLY = args[0], args[1:]
PAINT, CONCRETE, ASHLAR, CLOTH, METAL, GLAZE, BULB = range(7)
WHITE, BLACK, GREY = (0.86, 0.85, 0.81), (0.10, 0.10, 0.105), (0.60, 0.585, 0.555)
MAGENTA, TURMERIC, TEAL = (0.72, 0.13, 0.36), (0.93, 0.69, 0.16), (0.10, 0.50, 0.52)
MARIGOLD, LEMON, LEAF = (0.95, 0.47, 0.06), (0.97, 0.76, 0.14), (0.20, 0.36, 0.13)
R = random.Random(7)
data = array.array("f")

def b2(p): return Vector((p[0], -p[2], p[1]))   # game axes to Blender's
def g2(p): return (p[0], p[2], -p[1])

def add(me, colour, finish, wear=False, smooth=40.0, trim=None):
    """colour: a tuple or a function of a face's middle (game axes). Faces with material index 1 are worn edges."""
    me.polygons.foreach_set("use_smooth", [True] * len(me.polygons))
    me.set_sharp_from_angle(angle=math.radians(smooth))
    me.calc_loop_triangles()
    for t in me.loop_triangles:
        f = me.polygons[t.polygon_index]
        mid = g2(f.center)
        c = colour(mid) if callable(colour) else colour
        e = 1.0 if wear and f.material_index == 1 else 0.0
        k = 1.0 if trim and trim(mid) else 0.0
        for l in (t.loops[0], t.loops[2], t.loops[1]): # Godot's front faces run clockwise
            data.extend((*g2(me.vertices[me.loops[l].vertex_index].co), *g2(me.corner_normals[l].vector), *c, e, finish, k))

def finish_bm(bm, colour, finish, bevel=0.0, segs=2, cuts=(), smooth=40.0, trim=None):
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    if bevel:
        bmesh.ops.bevel(bm, geom=bm.edges[:], offset=bevel, segments=segs, profile=0.6, affect="EDGES", material=1, clamp_overlap=True)
    for axis, at in cuts:
        n = b2([1.0 if i == axis else 0.0 for i in range(3)])
        bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=n * at, plane_no=n)
    me = bpy.data.meshes.new("m"); me.materials.append(None); me.materials.append(None)
    bm.to_mesh(me); bm.free()
    add(me, colour, finish, bevel > 0, smooth, trim)

def box(c, size, colour, finish=CONCRETE, bevel=0.0, top=(1.0, 1.0), turn=None, **k):
    bm = bmesh.new()
    vs = []
    for y in (-1, 1):
        for x, z in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
            s = top if y > 0 else (1.0, 1.0)
            p = Vector((x * size[0] / 2 * s[0], y * size[1] / 2, z * size[2] / 2 * s[1]))
            vs.append(bm.verts.new(b2(Vector(c) + (turn @ p if turn else p))))
    for f in ((0, 1, 2, 3), (7, 6, 5, 4), (0, 4, 5, 1), (1, 5, 6, 2), (2, 6, 7, 3), (3, 7, 4, 0)):
        bm.faces.new([vs[i] for i in f])
    finish_bm(bm, colour, finish, bevel, **k)

def bar(a, b, w, colour, finish=METAL):
    d = Vector(b) - Vector(a)
    m = d.normalized().to_track_quat("Y", "Z").to_matrix()
    box((Vector(a) + Vector(b)) / 2, (w, d.length, w), colour, finish, turn=m)

def prism(outline, z0, z1, colour, finish, bevel=0.0, **k): # outline in (x, y), drawn from z0 to z1
    bm = bmesh.new()
    back, front = [bm.verts.new(b2((x, y, z0))) for x, y in outline], [bm.verts.new(b2((x, y, z1))) for x, y in outline]
    bm.faces.new(back); bm.faces.new(front[::-1])
    n = len(outline)
    for i in range(n): bm.faces.new((back[i], back[(i + 1) % n], front[(i + 1) % n], front[i]))
    finish_bm(bm, colour, finish, bevel, **k)

def lathe(at, prof, colour, finish, seg=12, smooth=50.0):
    bm = bmesh.new()
    rings = [[bm.verts.new(b2((at[0] + r * math.cos(i * math.tau / seg), at[1] + y, at[2] + r * math.sin(i * math.tau / seg)))) for i in range(seg)] for r, y in prof]
    for a, b in zip(rings, rings[1:]):
        for i in range(seg): bm.faces.new((a[i], a[(i + 1) % seg], b[(i + 1) % seg], b[i]))
    bm.faces.new(rings[0]); bm.faces.new(rings[-1])
    finish_bm(bm, colour, finish, smooth=smooth)

def flower(p, r, colour): # a marigold head: a squashed ball
    bm = bmesh.new()
    turn = Matrix.Rotation(R.random() * 6.28, 4, "Z") @ Matrix.Rotation(R.uniform(-0.5, 0.5), 4, "X")
    bmesh.ops.create_icosphere(bm, subdivisions=1, radius=r, matrix=Matrix.Translation(b2(p)) @ turn @ Matrix.Diagonal((1, 1, 0.8, 1)))
    k = R.uniform(0.82, 1.08)
    finish_bm(bm, tuple(min(c * k, 1.0) for c in colour), CLOTH, smooth=20.0)

def garland(pts, r=0.05, colours=(MARIGOLD, LEMON), every=9):
    walk, i = 0.0, 0
    for a, b in zip(pts, pts[1:]):
        a, b = Vector(a), Vector(b)
        d = (b - a).length
        while walk <= d:
            flower(a.lerp(b, walk / d), r * R.uniform(0.9, 1.12), colours[(i // every) % len(colours)])
            walk += r * 1.75; i += 1
        walk -= d

def sheet(rows, colour, finish=CLOTH, smooth=70.0): # rows of points, both faces drawn
    bm = bmesh.new()
    vs = [[bm.verts.new(b2(p)) for p in row] for row in rows]
    for a, b in zip(vs, vs[1:]):
        for i in range(len(a) - 1): bm.faces.new((a[i], a[i + 1], b[i + 1], b[i]))
    me = bpy.data.meshes.new("s"); bm.to_mesh(me); add(me, colour, finish, smooth=smooth)
    for f in bm.faces: f.normal_flip()
    bm.to_mesh(me); bm.free(); add(me, colour, finish, smooth=smooth)

def bands(*edges): # white from the foot, colour changes at each height
    return lambda p: WHITE if sum(p[1] > e for e in edges) % 2 == 0 else BLACK

# ---------------------------------------------------------------- pieces

def guard_stone(): # stands where the marker posts stood
    h = 0.74
    box((0, h / 2 - 0.15, 0), (0.31, h + 0.30, 0.23), bands(0.24, 0.48), PAINT, 0.028, top=(0.82, 0.80), segs=3, cuts=((1, 0.24), (1, 0.48)))

def parapet(): # block of a hill road's edge wall, along z, front face at x = -0.19
    paint = lambda p: WHITE if math.floor(p[2] / 0.5) % 2 == 0 else BLACK
    box((0, 0.20, 0), (0.38, 1.10, 2.0), paint, PAINT, 0.022, top=(0.9, 0.985), cuts=((2, -0.5), (2, 0.0), (2, 0.5)))
    box((0, 0.785, 0), (0.44, 0.09, 2.06), GREY, CONCRETE, 0.02)

def km_stone(): # rounded head in the road's own colour; the words lie in front at z = 0.115
    arc = [(0.25 * math.cos(a * math.pi / 12), 0.71 + 0.25 * math.sin(a * math.pi / 12)) for a in range(13)]
    prism([(0.25, -0.35)] + arc + [(-0.25, -0.35)], -0.11, 0.11, WHITE, PAINT, 0.016, cuts=((1, 0.665),), trim=lambda p: p[1] > 0.665)
    box((0, -0.02, 0), (0.74, 0.22, 0.46), GREY, CONCRETE, 0.03, top=(0.94, 0.9))

def pin(x, y, r=0.055, h=0.15, colour=(0.24, 0.12, 0.08)):
    lathe((x, y, 0), [(0.012, -0.10), (0.012, 0.0), (r, 0.0), (r * 0.95, h * 0.28), (r * 0.62, h * 0.33), (r * 0.80, h * 0.45), (r * 0.74, h * 0.62), (r * 0.45, h * 0.68), (r * 0.50, h * 0.9), (r * 0.25, h)], colour, GLAZE, 9)

ZINC = (0.55, 0.56, 0.56)
def pole(second=False): # wire points are repeated in RoadHardware.WIRES
    paint = lambda p: (WHITE if math.floor((p[1] - 0.35) / 0.35) % 2 == 0 else BLACK)
    a = lambda y: 1.0 - 0.42 * (y + 1.2) / 10.0
    def part(y0, y1, colour, finish, cuts=()):
        w, d, k = 0.31 * a(y0), 0.20 * (0.4 + 0.6 * a(y0)), a(y1) / a(y0)
        box((0, (y0 + y1) / 2, 0), (w, y1 - y0, d), colour, finish, 0.012, top=(k, (0.4 + 0.6 * a(y1)) / (0.4 + 0.6 * a(y0))), segs=1, cuts=cuts)
    part(-1.2, 0.35, GREY, CONCRETE)
    part(0.35, 1.75, paint, PAINT, [(1, 0.35 * i) for i in range(2, 5)])
    part(1.75, 8.8, GREY, CONCRETE)
    for z in (-0.095, 0.095):
        box((0, 8.05, z), (1.62, 0.075, 0.02), ZINC, METAL)
    for sg in (-1, 1):
        bar((sg * 0.62, 8.02, 0.10), (0, 7.45, 0.10), 0.032, ZINC)
        pin(sg * 0.74, 8.20)
        for x in (0.22, 0.56): pin(sg * x, 6.98, 0.036, 0.09, (0.78, 0.77, 0.73))
    box((0, 8.86, 0), (0.09, 0.16, 0.10), ZINC, METAL)
    pin(0, 9.04)
    box((0, 6.84, 0.10), (1.34, 0.06, 0.05), ZINC, METAL)
    for y in (7.45, 6.84, 8.05): box((0, y, 0), (0.27, 0.05, 0.235), ZINC, METAL)
    if second: # fuse box, its cable and a spare coil
        box((0, 1.0 + 1.35, 0.20), (0.46, 0.62, 0.24), (0.45, 0.50, 0.50), METAL, 0.012)
        bar((0.05, 2.6, 0.12), (0.05, 6.8, 0.10), 0.035, BLACK, CLOTH)
        ring = [(0.24 * math.cos(i * math.tau / 14), 3.55 + 0.27 * math.sin(i * math.tau / 14), 0.13 + 0.02 * (i % 2)) for i in range(15)]
        for p, q in zip(ring, ring[1:]): bar(p, q, 0.05, BLACK, CLOTH)

def leaves(x, y, z, n, length): # mango leaves hanging from a string
    for i in range(n):
        a = i * math.tau / n + R.uniform(-0.2, 0.2)
        d, s = Vector((math.cos(a), 0, math.sin(a))), Vector((-math.sin(a), 0, math.cos(a)))
        p = Vector((x, y, z))
        rows = [[p + d * o + Vector((0, -v, 0)) + s * w * e for e in (-1, 1)] for o, v, w in ((0.02, 0.0, 0.005), (0.10, length * 0.35, 0.035), (0.16, length * 0.7, 0.03), (0.17, length, 0.004))]
        sheet(rows, tuple(c * R.uniform(0.8, 1.2) for c in LEAF))

def arch_leg(): # cloth gathered round the scaffold tower, bound with flowers
    n, step = 56, 0.21
    ties = [0.35, 2.35, 4.35, 6.35, 8.15]
    rows, cols = [], [MAGENTA, TURMERIC, TEAL, MAGENTA, TURMERIC]
    def ring(y):
        near = min(abs(y - t) for t in ties)
        r = 0.47 - 0.07 * math.exp(-(near / 0.16) ** 2)
        out = []
        for i in range(n + 1):
            a = (i % n) * math.tau / n
            sq = 1.0 / max(abs(math.cos(a)), abs(math.sin(a))) ** 0.72 # nearly square
            fold = 0.030 * math.cos(a * 14) * (0.35 + 0.65 * min(near / 0.5, 1.0)) + 0.012 * math.sin(a * 5 + y * 1.3)
            out.append((math.cos(a) * (r * sq + fold), y, math.sin(a) * (r * sq + fold)))
        return out
    for k in range(5):
        lo, hi = ([-0.7] + ties)[k], ties[k]
        m = max(int((hi - lo) / step), 2)
        rows = [ring(lo + (hi - lo) * i / m) for i in range(m + 1)]
        bm = bmesh.new(); vs = [[bm.verts.new(b2(p)) for p in row[:-1]] for row in rows]
        for a, b in zip(vs, vs[1:]):
            for i in range(n): bm.faces.new((a[i], b[i], b[(i + 1) % n], a[(i + 1) % n]))
        me = bpy.data.meshes.new("c"); bm.to_mesh(me); bm.free(); add(me, cols[k], CLOTH, smooth=80.0)
    for t in ties[1:]:
        garland([(math.cos(a * math.tau / 20) * 0.50, t, math.sin(a * math.tau / 20) * 0.50) for a in range(21)], 0.055)
        for a in range(4):
            x, z = 0.5 * math.cos(a * math.pi / 2), 0.5 * math.sin(a * math.pi / 2)
            garland([(x, t - 0.05, z), (x * 1.04, t - 0.75, z * 1.04)], 0.042, (LEMON, MARIGOLD), 5)
    lathe((0, 8.15, 0), [(0.40, 0.0), (0.40, 0.06), (0.16, 0.10), (0.24, 0.20), (0.29, 0.33), (0.25, 0.46), (0.14, 0.54), (0.19, 0.60)], (0.72, 0.50, 0.20), METAL, 16)
    leaves(0, 8.98, 0, 9, 0.26)
    lathe((0, 8.70, 0), [(0.10, 0.0), (0.13, 0.12), (0.10, 0.24), (0.03, 0.34)], (0.42, 0.30, 0.16), CLOTH, 10)

def arch_top(): # drawn for legs 20 m apart and stretched to fit; the board hangs in front at z = 0.44
    L = 9.7
    n = 260
    fold = lambda x: 0.028 * math.sin(x * 21.0) + 0.014 * math.sin(x * 8.3 + 1.0)
    for sg in (-1, 1):
        for y0, y1, c in ((5.95, 6.25, TURMERIC), (6.25, 7.62, MAGENTA), (7.62, 7.92, TURMERIC)):
            rows = [[(x, y, sg * (0.36 + fold(x) * (0.4 if c is TURMERIC else 1.0))) for x in [(-L + 2 * L * i / n) for i in range(n + 1)]] for y in (y0, y1)]
            bm = bmesh.new(); vs = [[bm.verts.new(b2(p)) for p in row] for row in rows]
            for i in range(n): bm.faces.new((vs[0][i], vs[1][i], vs[1][i + 1], vs[0][i + 1]) if sg > 0 else (vs[0][i], vs[0][i + 1], vs[1][i + 1], vs[1][i]))
            me = bpy.data.meshes.new("t"); bm.to_mesh(me); bm.free(); add(me, c, CLOTH, smooth=80.0)
        # scalloped edge below, a swag of flowers over each scallop and a drop between them
        m = 16; w = 2 * L / m
        for k in range(m):
            x0 = -L + k * w
            top = [(x0 + w * i / 8, 5.97, sg * 0.37) for i in range(9)]
            low = [(x0 + w * i / 8, 5.93 - 0.30 * math.sin(math.pi * i / 8), sg * (0.385 + 0.015 * math.sin(i * 2.6))) for i in range(9)]
            sheet([top, low], TEAL)
            garland([(x0 + w * i / 8, 5.97 - 0.42 * math.sin(math.pi * i / 8), sg * 0.43) for i in range(9)], 0.05, (MARIGOLD, LEMON), 7)
            if k: garland([(x0, 5.99, sg * 0.43), (x0, 5.40, sg * 0.43)], 0.045, (LEMON,)); leaves(x0, 5.42, sg * 0.43, 4, 0.20)
        for i in range(39): box((-L + 0.25 + i * 0.5, 7.99, sg * 0.36), (0.05, 0.08, 0.05), (1.0, 0.83, 0.55), BULB)
    box((0, 7.94, 0), (2 * L, 0.05, 0.74), TURMERIC, CLOTH)
    box((0, 5.96, 0), (2 * L, 0.04, 0.72), MAGENTA, CLOTH)

STONE = (0.56, 0.47, 0.40)
def viaduct(): # legs 10.4 m out, as the timber bridge had them; runs on into the rock on both sides
    Z = 1.6; TOP = 7.7
    spans = [(0.0, 10.0, 2.1, 4.3), (16.0, 4.4, 2.1, 3.7), (-16.0, 4.4, 2.1, 3.7)] # middle, half width, spring, rise
    END = 24.0; FOOT = -6.0
    under = lambda x: next((s[2] + s[3] * math.sqrt(max(1.0 - ((x - s[0]) / s[1]) ** 2, 0.0)) for s in spans if abs(x - s[0]) < s[1] - 1e-6), FOOT)
    for mid, a, spring, rise in spans:
        m = 40 if a > 9 else 20
        pts = [(mid - a * math.cos(math.pi * i / m), spring + rise * math.sin(math.pi * i / m)) for i in range(m + 1)]
        bm = bmesh.new() # soffit and the inner faces of the piers
        line = [(mid - a, FOOT)] + pts + [(mid + a, FOOT)]
        vs = [[bm.verts.new(b2((x, y, z))) for x, y in line] for z in (-Z, Z)]
        for i in range(len(line) - 1): bm.faces.new((vs[0][i], vs[0][i + 1], vs[1][i + 1], vs[1][i]))
        for f in bm.faces:
            f.normal_update()
            if f.normal.dot(b2((mid, spring - 1.0, 0)) - f.calc_center_median()) < 0: f.normal_flip()
        me = bpy.data.meshes.new("u"); bm.to_mesh(me); bm.free(); add(me, tuple(c * 0.85 for c in STONE), ASHLAR, smooth=30.0)
        for sg in (-1, 1):
            bm = bmesh.new() # wall above the arch
            lo, hi = [bm.verts.new(b2((x, y, sg * Z))) for x, y in pts], [bm.verts.new(b2((x, TOP, sg * Z))) for x, y in pts]
            for i in range(m): bm.faces.new((lo[i], lo[i + 1], hi[i + 1], hi[i]) if sg > 0 else (lo[i], hi[i], hi[i + 1], lo[i + 1]))
            me = bpy.data.meshes.new("w"); bm.to_mesh(me); bm.free(); add(me, STONE, ASHLAR)
            k = int(a * 3.6) | 1 # ring of wedge stones, the key stone longer
            for i in range(k):
                p = []
                deep = 0.78 if i == k // 2 else 0.60 + 0.05 * (i % 2)
                for u, d in ((i + 0.02, 0), (i + 0.98, 0), (i + 0.98, deep), (i + 0.02, deep)):
                    t = math.pi * u / k
                    q = Vector((mid - a * math.cos(t), spring + rise * math.sin(t))); nrm = Vector((-math.cos(t) / a, math.sin(t) / rise)).normalized()
                    p.append(tuple(q + nrm * d))
                tone = R.uniform(0.86, 1.14)
                prism(p, sg * Z if sg > 0 else -Z - 0.07, Z + 0.07 if sg > 0 else -Z, tuple(c * tone for c in STONE), CONCRETE, 0.018, segs=1)
    for x0, x1 in ((10.0, 11.6), (-11.6, -10.0), (20.4, END), (-END, -20.4)): # fronts of the piers
        for sg in (-1, 1): box(((x0 + x1) / 2, (TOP + FOOT) / 2, sg * (Z - 0.05)), (x1 - x0, TOP - FOOT, 0.10), STONE, ASHLAR)
        if x1 - x0 < 2: box(((x0 + x1) / 2, 2.0, 0), (x1 - x0 + 0.24, 0.26, Z * 2 + 0.24), STONE, CONCRETE, 0.03) # stone the arch springs from
    for sg in (-1, 1): # painted foot of the two legs at the road
        paint = lambda p: WHITE if math.floor(p[1] / 0.5) % 2 == 0 else BLACK
        box((sg * 10.8, 0.6, 0), (1.66, 1.8, Z * 2 + 0.06), paint, PAINT, 0.01, segs=1, cuts=((1, 0.0), (1, 0.5), (1, 1.0)))
        box((0, TOP + 0.10, sg * (Z + 0.06)), (END * 2, 0.24, 0.34), STONE, CONCRETE, 0.03, segs=1)
        box((0, TOP + 0.62, sg * (Z - 0.02)), (END * 2, 0.84, 0.36), STONE, ASHLAR)
        box((0, TOP + 1.09, sg * (Z - 0.02)), (END * 2, 0.14, 0.50), STONE, CONCRETE, 0.03, segs=1)
    box((0, TOP + 0.15, 0), (END * 2, 0.1, Z * 2), GREY, CONCRETE)

def channel(): # water for the tea fields crosses in an open concrete trough; legs 11 m out
    END = 21.0
    paint = lambda p: WHITE if math.floor(p[1] / 0.5) % 2 == 0 else BLACK
    for x in (-11.0, 11.0):
        box((x, -1.75, 0), (0.70, 4.5, 1.0), GREY, CONCRETE, 0.03, segs=1)
        box((x, 1.25, 0), (0.70, 1.5, 1.0), paint, PAINT, 0.03, segs=1, cuts=((1, 1.0), (1, 1.5)))
        box((x, 3.95, 0), (0.70, 3.9, 1.0), GREY, CONCRETE, 0.03, segs=1)
    for x in (-20.0, 20.0): box((x, 0.0, 0), (0.7, 11.8, 1.0), GREY, CONCRETE, 0.03, segs=1)
    for x in (-20.0, -11.0, 11.0, 20.0): box((x, 6.1, 0), (0.8, 0.5, 2.5), GREY, CONCRETE, 0.03, segs=1)
    box((0, 6.45, 0), (END * 2, 0.22, 2.3), GREY, CONCRETE, 0.02, segs=1)
    for sg in (-1, 1):
        box((0, 7.12, sg * 1.06), (END * 2, 1.14, 0.18), GREY, CONCRETE, 0.02, segs=1)
        box((0, 7.70, sg * 1.09), (END * 2, 0.12, 0.34), GREY, CONCRETE, 0.02, segs=1)
        for i in range(19): box((-END + 1.0 + i * (END * 2 - 2.0) / 18, 7.10, sg * 1.20), (0.20, 1.06, 0.12), GREY, CONCRETE)
    for i in range(10): box((-END + 2.0 + i * (END * 2 - 4.0) / 9, 7.70, 0), (0.18, 0.16, 2.1), GREY, CONCRETE)

PIECES = {"guard_stone": guard_stone, "parapet": parapet, "km_stone": km_stone, "pole_a": pole, "pole_b": lambda: pole(True),
          "arch_leg": arch_leg, "arch_top": arch_top, "viaduct": viaduct, "channel": channel}
os.makedirs(OUT, exist_ok=True)
for name, make in PIECES.items():
    if ONLY and name not in ONLY: continue
    data = array.array("f")
    make()
    with open(os.path.join(OUT, "kit_%s.tri" % name), "wb") as f: data.tofile(f)
    print("KIT", name, len(data) // 36, "triangles")
