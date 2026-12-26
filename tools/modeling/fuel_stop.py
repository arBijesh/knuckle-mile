# Builds the fuel station of the roads as one piece of the roadside kit: canopy, two pumps on their island, office with water
# tank, compound wall, price tower, free-air post, fire buckets, a bench and strings of pennants. All shapes are made here.
#   tools/heavy.sh blender -b --factory-startup -P tools/modeling/fuel_stop.py -- <out folder>
#   godot --headless --path . -s tools/modeling/road_kit_pack.gd -- <out folder>
# x = metres out from the edge of the verge, y up, z = metres along the road from the middle of the station, with the race.
# RoadsideStops turns it to the side the riders keep to and lays the painted boards on it: SIGNS there repeats the places here.
import os
src = open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "road_kit_in.py")).read()
exec(src.split("# ---------------------------------------------------------------- pieces")[0]) # its helpers and finishes

FRESH = 7 # paint of this year
TEAL, CREAM, FIREFLY = (0.05, 0.40, 0.42), (0.90, 0.86, 0.73), (0.80, 0.86, 0.22)
STEEL, RUBBER, RED, YELLOW = (0.62, 0.63, 0.62), (0.055, 0.055, 0.06), (0.66, 0.11, 0.08), (0.93, 0.72, 0.10)
ROOM, TUBE = (0.25, 0.20, 0.13), (0.98, 0.98, 0.94) # finish BULB: glass by day, a lit room or lamp by night

def pipe(pts, r, colour, finish, seg=7):
    pts = [Vector(p) for p in pts]
    bm = bmesh.new(); rings = []
    for i, p in enumerate(pts):
        d = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
        a = d.cross(Vector((0, 1, 0)) if abs(d.y) < 0.9 else Vector((1, 0, 0))).normalized(); b = d.cross(a)
        rings.append([bm.verts.new(b2(p + (a * math.cos(k * math.tau / seg) + b * math.sin(k * math.tau / seg)) * r)) for k in range(seg)])
    for a, b in zip(rings, rings[1:]):
        for k in range(seg): bm.faces.new((a[k], a[(k + 1) % seg], b[(k + 1) % seg], b[k]))
    bm.faces.new(rings[0]); bm.faces.new(rings[-1])
    finish_bm(bm, colour, finish, smooth=60.0)

def hang(a, b, drop, n=10):
    a, b = Vector(a), Vector(b)
    return [a.lerp(b, i / n) - Vector((0, drop * 4 * (i / n) * (1 - i / n), 0)) for i in range(n + 1)]

def canopy():
    X0, X1, Z = 0.50, 10.3, 7.8
    mid = (X0 + X1) / 2
    box((mid, 5.42, 0), (X1 - X0 - 0.2, 0.60, Z * 2 - 0.2), CREAM, FRESH) # body; its foot is the ceiling
    for x in (X0, X1):
        box((x, 5.40, 0), (0.12, 0.92, Z * 2 + 0.12), CREAM, GLAZE, 0.012, segs=1)
        box((x, 4.99, 0), (0.17, 0.14, Z * 2 + 0.17), TEAL, GLAZE, 0.01, segs=1)
        box((x, 5.83, 0), (0.17, 0.09, Z * 2 + 0.17), TEAL, GLAZE, 0.01, segs=1)
    for sg in (-1, 1):
        box((mid, 5.40, sg * Z), (X1 - X0, 0.92, 0.12), CREAM, GLAZE, 0.012, segs=1)
        box((mid, 4.99, sg * Z), (X1 - X0, 0.14, 0.17), TEAL, GLAZE, 0.01, segs=1)
        box((mid, 5.83, sg * Z), (X1 - X0, 0.09, 0.17), TEAL, GLAZE, 0.01, segs=1)
        box((mid, 4.905, sg * Z), (X1 - X0, 0.03, 0.05), FIREFLY, BULB)
    box((X0, 4.905, 0), (0.05, 0.03, Z * 2), FIREFLY, BULB) # thin line of light along the lower edge
    for i in range(1, 8): box((mid, 5.105, -Z + i * Z / 4), (X1 - X0 - 0.3, 0.03, 0.05), STEEL, METAL)
    for x in (2.9, 8.1):
        for z in (-5.2, 0.0, 5.2):
            box((x, 5.085, z), (0.42, 0.07, 1.5), STEEL, METAL)
            box((x, 5.045, z), (0.30, 0.03, 1.38), TUBE, BULB)
    for sg in (-1, 1): # columns
        z = sg * 4.35
        box((5.6, 2.62, z), (0.44, 5.0, 0.44), CREAM, GLAZE, 0.03, cuts=())
        box((5.6, 0.78, z), (0.50, 1.20, 0.50), TEAL, GLAZE, 0.03)
        box((5.6, 1.41, z), (0.51, 0.06, 0.51), FIREFLY, GLAZE)
        box((5.6, 4.95, z), (1.5, 0.24, 0.30), CREAM, GLAZE, 0.02, segs=1)
        box((6.0, 2.3, z), (0.05, 3.9, 0.07), STEEL, METAL) # rain pipe

def island():
    kerb = lambda p: (YELLOW if math.floor(p[2] / 0.6) % 2 == 0 else BLACK) if p[1] < 0.17 else GREY
    box((5.6, -0.10, 0), (1.70, 0.56, 10.8), kerb, FRESH, 0.02, segs=1, cuts=[(2, -4.8 + 0.6 * i) for i in range(17)])
    for sg in (-1, 1): # steel hoops that keep wheels off the pumps
        for x in (4.93, 6.27):
            pipe([(x, 0.1, sg * 3.35 - 0.34), (x, 0.62, sg * 3.35 - 0.34), (x, 0.74, sg * 3.35 - 0.24), (x, 0.74, sg * 3.35 + 0.24), (x, 0.62, sg * 3.35 + 0.34), (x, 0.1, sg * 3.35 + 0.34)], 0.035, YELLOW, GLAZE)

def pump(z):
    x = 5.6
    box((x, 0.27, z), (0.62, 0.14, 1.04), RUBBER, GLAZE, 0.01, segs=1)
    box((x, 0.80, z), (0.56, 0.96, 0.98), TEAL, GLAZE, 0.03)
    box((x, 1.42, z), (0.52, 0.34, 0.94), CREAM, GLAZE, 0.02)
    box((x, 1.86, z), (0.60, 0.66, 1.00), (0.10, 0.11, 0.12), GLAZE, 0.03) # head; its two faces carry the painted display
    box((x, 2.24, z), (0.66, 0.12, 1.06), TEAL, GLAZE, 0.02)
    box((x, 2.315, z), (0.50, 0.04, 0.90), FIREFLY, BULB)
    for face in (-1, 1):
        box((x + face * 0.285, 0.84, z), (0.02, 0.62, 0.70), CREAM, GLAZE, 0.008, segs=1)
        box((x + face * 0.30, 0.52, z), (0.03, 0.05, 0.60), STEEL, METAL)
        for sz in (-1, 1): # holster, handle and hose at either end
            zz = z + sz * 0.53
            px = x + face * 0.14
            box((px, 1.40, zz), (0.17, 0.34, 0.10), RUBBER, GLAZE, 0.02, segs=1)
            col = (0.10, 0.36, 0.16) if sz > 0 else RED
            box((px, 1.44, zz + sz * 0.09), (0.055, 0.26, 0.09), col, GLAZE, 0.02, segs=1)
            pipe([(px, 1.34, zz + sz * 0.09), (px - face * 0.02, 1.26, zz + sz * 0.10), (px + face * 0.07, 1.17, zz + sz * 0.08)], 0.016, STEEL, METAL, 6)
            pipe([(px, 1.58, zz + sz * 0.09), (px, 1.63, zz + sz * 0.13), (px, 1.40, zz + sz * 0.23), (px, 0.95, zz + sz * 0.25), (px, 0.62, zz + sz * 0.21), (px, 0.52, zz + sz * 0.13), (px, 0.62, zz + sz * 0.07), (px, 1.1, zz + sz * 0.03), (px, 2.10, zz + sz * 0.02)], 0.021, RUBBER, GLAZE, 7)

def bucket(p, r=0.13):
    lathe(p, [(r * 0.72, 0.0), (r, 0.26), (r * 1.06, 0.27), (r * 0.90, 0.262)], RED, GLAZE, 12)

def office():
    X0, X1, Z, H = 12.3, 16.2, 4.2, 3.05
    wall = lambda p: TEAL if p[1] < 0.9 else CREAM
    box(((X0 + X1) / 2, H / 2 - 0.4, 0), (X1 - X0, H + 0.8, Z * 2), wall, FRESH, 0.02, segs=1, cuts=((1, 0.9),))
    box(((X0 + X1) / 2 - 0.10, -0.15, 0), (X1 - X0 + 0.9, 0.60, Z * 2 + 0.3), GREY, CONCRETE, 0.02, segs=1) # plinth
    box(((X0 + X1) / 2, H + 0.42, 0), (X1 - X0 + 0.16, 0.84, Z * 2 + 0.16), CREAM, FRESH, 0.02, segs=1) # parapet
    box(((X0 + X1) / 2, H + 0.86, 0), (X1 - X0 + 0.26, 0.08, Z * 2 + 0.26), TEAL, FRESH, 0.01, segs=1)
    box((X0 - 0.45, 2.55, 0), (1.0, 0.10, Z * 2 + 0.2), GREY, CONCRETE, 0.01, segs=1) # sun shade
    f = X0 - 0.02
    for z, w, y0, y1 in ((-2.55, 2.3, 0.95, 2.30), (0.55, 1.05, 0.16, 2.30), (2.75, 1.9, 0.95, 2.30)): # window, door, window
        box((f, (y0 + y1) / 2, z), (0.03, y1 - y0, w), ROOM, BULB)
        for yy in (y0, y1): box((f - 0.02, yy, z), (0.07, 0.07, w + 0.07), STEEL, GLAZE)
        for zz in ([-w / 2, 0.0, w / 2] if w > 1.2 else [-w / 2, w / 2]): box((f - 0.02, (y0 + y1) / 2, z + zz), (0.07, y1 - y0, 0.055), STEEL, GLAZE)
        if y0 > 0.5:
            box((f - 0.09, y0 - 0.05, z), (0.18, 0.07, w + 0.2), GREY, CONCRETE)
            for k in range(1, 6): box((f - 0.035, y0 + (y1 - y0) * k / 6, z), (0.018, 0.018, w), STEEL, METAL) # window bars
    box((f - 0.05, 1.2, 0.55 - 0.36), (0.04, 0.22, 0.03), STEEL, METAL)
    # shelf of oil cans under the shade
    for y in (0.62, 1.02): box((X0 - 0.34, y, -2.55), (0.34, 0.03, 1.9), STEEL, METAL)
    for sz in (-1, 1): box((X0 - 0.34, 0.62, -2.55 + sz * 0.95), (0.34, 0.95, 0.03), STEEL, METAL)
    for k in range(11):
        c = (TEAL, FIREFLY, RED, (0.85, 0.83, 0.78))[(k * 7) % 4]
        for y in (0.635, 1.035): box((X0 - 0.36, y + 0.13, -3.40 + k * 0.17), (0.09, 0.26, 0.13), c, GLAZE, 0.012, segs=1)
    # black water tank on the roof
    for zz in (-0.45, 0.45): box((14.9, H + 1.10, 2.4 + zz), (1.2, 0.45, 0.16), GREY, CONCRETE)
    prof = [(0.62, 0.0)]
    for i in range(5): prof += [(0.66, 0.06 + i * 0.24), (0.66, 0.18 + i * 0.24), (0.62, 0.21 + i * 0.24), (0.62, 0.27 + i * 0.24)]
    lathe((14.9, H + 1.32, 2.4), prof + [(0.60, 1.30), (0.30, 1.50), (0.27, 1.60)], RUBBER, CLOTH, 18)
    pipe([(14.2, H + 1.5, 2.4), (14.0, H + 1.45, 2.4), (14.0, H + 0.9, 2.4)], 0.03, STEEL, METAL)
    # sand buckets on their stand
    for zz in (4.75, 6.25): box((12.7, 0.70, zz), (0.05, 1.40, 0.05), RED, GLAZE)
    box((12.7, 1.40, 5.5), (0.06, 0.06, 1.6), RED, GLAZE)
    for k in range(4):
        pipe([(12.7, 1.37, 4.98 + k * 0.35), (12.62, 1.16, 4.98 + k * 0.35 - 0.12)], 0.006, STEEL, METAL, 4)
        bucket((12.62, 0.92, 4.98 + k * 0.35))

def compound():
    paint = lambda p: TEAL if p[1] < 0.55 else CREAM
    box((16.75, 0.70, 0), (0.18, 2.6, 38.0), paint, FRESH, 0.0, cuts=[(1, 0.55)] + [(2, -15.2 + 3.8 * i) for i in range(9)])
    box((16.75, 2.03, 0), (0.28, 0.08, 38.1), GREY, CONCRETE, 0.01, segs=1)
    for i in range(11): box((16.72, 0.80, -19.0 + 3.8 * i), (0.32, 2.8, 0.32), CREAM, FRESH, 0.015, segs=1)
    for sg in (-1, 1):
        box((13.9, 0.70, sg * 19.0), (5.6, 2.6, 0.18), paint, FRESH, 0.0, cuts=((1, 0.55),))
        box((13.9, 2.03, sg * 19.0), (5.6, 0.08, 0.28), GREY, CONCRETE, 0.01, segs=1)
        box((11.1, 0.85, sg * 19.0), (0.36, 2.9, 0.36), CREAM, FRESH, 0.02, segs=1)

def tower(): # brand above, prices below, the same on both sides
    z = -23.0
    box((5.5, -0.05, z), (2.7, 0.60, 0.8), GREY, CONCRETE, 0.03, segs=1)
    for sg in (-1, 1): box((5.5 + sg * 1.12, 2.9, z), (0.14, 5.9, 0.22), STEEL, GLAZE, 0.015, segs=1)
    box((5.5, 5.05, z), (2.12, 1.50, 0.30), TEAL, GLAZE, 0.03)
    box((5.5, 3.10, z), (2.12, 2.22, 0.24), TEAL, GLAZE, 0.02, segs=1)
    box((5.5, 5.88, z), (2.44, 0.08, 0.36), CREAM, GLAZE, 0.01, segs=1)
    box((5.5, 1.60, z), (2.12, 0.62, 0.06), CREAM, GLAZE, 0.01, segs=1)

def air_post():
    x, z = 6.8, -14.5
    box((x, 0.0, z), (1.0, 0.34, 1.0), GREY, CONCRETE, 0.03, segs=1)
    box((x, 0.78, z), (0.42, 1.25, 0.42), CREAM, GLAZE, 0.03)
    box((x, 0.55, z), (0.44, 0.45, 0.44), TEAL, GLAZE, 0.03, segs=1)
    pipe([(x, 1.35, z), (x, 2.55, z)], 0.035, STEEL, METAL)
    box((x, 2.30, z), (0.96, 0.66, 0.05), STEEL, METAL)
    for face in (-1, 1): # gauges to both sides of the lane
        pipe([(x, 1.18, z + face * 0.20), (x, 1.18, z + face * 0.235)], 0.12, (0.86, 0.86, 0.82), GLAZE, 16)
        pipe([(x, 1.18, z + face * 0.20), (x, 1.18, z + face * 0.228)], 0.14, RUBBER, GLAZE, 16)
    for k in range(4): # hose in loops on its hook, the loose end on the ground
        pipe([(x - 0.25 - 0.02 * k, 0.86 + 0.23 * math.cos(a * math.tau / 14), z + (0.20 + 0.01 * k) * math.sin(a * math.tau / 14)) for a in range(15)], 0.014, (0.55, 0.09, 0.07), GLAZE, 5)
    pipe([(x - 0.27, 0.64, z), (x - 0.42, 0.25, z + 0.1), (x - 0.75, 0.19, z + 0.35), (x - 0.62, 0.05, z + 0.75), (x - 0.95, 0.03, z + 0.95)], 0.014, (0.55, 0.09, 0.07), GLAZE, 5)
    bucket((x + 0.05, 0.16, z + 0.75), 0.15)

def bench(): # cement bench beside the tea stall
    for zz in (11.3, 12.5): box((7.7, 0.12, zz), (0.42, 0.62, 0.12), GREY, CONCRETE, 0.01, segs=1)
    box((7.7, 0.45, 11.9), (0.50, 0.08, 1.8), CREAM, FRESH, 0.012, segs=1)
    box((7.98, 0.80, 11.9), (0.07, 0.42, 1.8), CREAM, FRESH, 0.012, segs=1)
    for zz in (11.3, 12.5): box((7.98, 0.50, zz), (0.07, 0.6, 0.10), GREY, CONCRETE)

def pennants():
    cols = (TEAL, (0.93, 0.90, 0.80), (0.95, 0.62, 0.08), (0.74, 0.12, 0.22))
    for a, b, drop in (((0.6, 5.85, -7.9), (4.4, 5.80, -22.9), 0.75), ((10.2, 5.85, -7.9), (6.6, 5.80, -22.9), 0.8), ((0.6, 5.85, 7.9), (11.1, 2.3, 19.0), 0.35), ((10.2, 5.85, 7.9), (16.6, 2.2, 19.0), 0.3)):
        pts = hang(a, b, drop, 40)
        pipe(pts[::4], 0.008, RUBBER, CLOTH, 3)
        for i in range(0, 40):
            p, q = pts[i], pts[i + 1]
            m = (p + q) / 2 + Vector((R.uniform(-0.05, 0.05), -0.30, R.uniform(-0.05, 0.05)))
            p2 = q.lerp(p, 0.18)
            sheet([[p, p2], [m, m + Vector((0.004, 0, 0.004))]], cols[i % 4])

def fuel_station():
    canopy(); island(); pump(-2.0); pump(2.0); office(); compound(); tower(); air_post(); bench(); pennants()

os.makedirs(OUT, exist_ok=True)
data = array.array("f")
fuel_station()
with open(os.path.join(OUT, "kit_fuel_station.tri"), "wb") as f: data.tofile(f)
print("KIT fuel_station", len(data) // 36, "triangles")
