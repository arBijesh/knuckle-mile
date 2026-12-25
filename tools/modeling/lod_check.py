"""Finds see-through places in a far vehicle model by comparing it with the full model.
  blender -b --factory-startup --python-exit-code 1 -P tools/modeling/lod_check.py -- <kind> [lod2 file]
Parallel rays from many directions meet both models the way the game draws them (back faces are skipped on
one-sided materials). A ray counts as a hole when the far model is missed, or first met far behind the full one.
"""
import bpy, sys, os, math
from mathutils import Vector
from mathutils.bvhtree import BVHTree

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
DIR = os.path.join(ROOT, "assets/models/traffic")
# Windows are solid in both passes: what is behind them does not matter.
NET = ("Mesh", "Lens")                # grille nets and clear lamp covers: solid in pass 0, left out in pass 1
STEP = 0.03
BEHIND = 0.15


def load(path):
    old = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=path)
    return [o for o in bpy.data.objects if o not in old]


def directions():
    out = []
    for up in (0.0, 18.0):
        for k in range(8):
            a = math.radians(45.0 * k)
            e = math.radians(up)
            out.append((up, k, Vector((math.sin(a) * math.cos(e), -math.cos(a) * math.cos(e), math.sin(e)))))
    return out


class Skin:
    """All triangles of a model with material, double-sidedness and where they came from."""
    def __init__(self, objs, skip_net):
        self.v, self.f, self.two, self.src = [], [], [], []
        for o in objs:
            if o.type != "MESH":
                continue
            m = o.data
            base = len(self.v)
            self.v += [o.matrix_world @ p.co for p in m.vertices]
            for p in m.polygons:
                mat = m.materials[p.material_index]
                name = mat.name.split(".")[0]
                if skip_net and name.startswith(NET):
                    continue
                self.f.append([base + i for i in p.vertices])
                self.two.append(not mat.use_backface_culling)
                self.src.append((o.name.split(".")[0], p.index, name))
        self.tree = BVHTree.FromPolygons(self.v, self.f)

    def hit(self, at, d):
        gone = 0.0
        for _ in range(60):
            p, n, i, t = self.tree.ray_cast(at, d)
            if p is None:
                return None
            gone += t
            if self.two[i] or n.dot(d) < 0.0:
                return gone, i
            at = p + d * 1e-4
            gone += 1e-4
        return None


def compare(full, far, step=STEP):
    """Yields (direction label, start, direction, full hit, far hit, hole?) for every ray that meets the full model."""
    lo = Vector([min(v[i] for v in full.v) for i in range(3)])
    hi = Vector([max(v[i] for v in full.v) for i in range(3)])
    mid = (lo + hi) / 2
    r = (hi - lo).length / 2 + 0.5
    for up, k, away in directions():
        d = -away
        side = d.cross(Vector((0, 0, 1))).normalized()
        top = side.cross(d).normalized()
        eu = sum(abs(side[i]) * (hi - lo)[i] for i in range(3)) / 2
        ev = sum(abs(top[i]) * (hi - lo)[i] for i in range(3)) / 2
        for a in range(int(eu * 2 / step) + 1):
            for b in range(int(ev * 2 / step) + 1):
                at = mid + away * r + side * (-eu + (a + .37) * step) + top * (-ev + (b + .41) * step)
                h = full.hit(at, d)
                if h is None:
                    continue
                g = far.hit(at, d)
                yield (up, k), (a, b), at, d, h, g, g is None or g[0] > h[0] + BEHIND


def solid(cells):
    """Only patches count: a hole ray with at least five of its eight neighbours also holes. Lone rays are edges."""
    s = set(cells)
    return [c for c in s if sum((c[0] + i, c[1] + j) in s for i in (-1, 0, 1) for j in (-1, 0, 1)) >= 6]


def measure(full_objs, far_objs, say=print):
    total = {}
    for net in (0, 1):
        full, far = Skin(full_objs, net), Skin(far_objs, net)
        if net and len(full.f) == len(Skin(full_objs, 0).f):
            break
        cells, info, rays = {}, {}, 0
        for view, c, at, d, h, g, bad in compare(full, far):
            rays += 1
            if bad:
                cells.setdefault(view, []).append(c)
                info[(view, c)] = (at, d, h)
        n, mats, spots = 0, {}, {}
        for view, cs in cells.items():
            for c in solid(cs):
                n += 1
                at, d, h = info[(view, c)]
                src = full.src[h[1]]
                p = at + d * h[0]
                mats[src[2]] = mats.get(src[2], 0) + 1
                key = (src[0], round(p.x * 2) / 2, round(p.y * 2) / 2, round(p.z * 2) / 2)
                spots[key] = spots.get(key, 0) + 1
        area = n * STEP * STEP
        total[net] = area
        say("  %s: %d hole rays of %d, %.3f m2 over 16 views; %s; %s" % ("nets off" if net else "as drawn", n, rays, area,
            sorted(mats.items(), key=lambda x: -x[1])[:5], sorted(spots.items(), key=lambda x: -x[1])[:6]))
    return total


if __name__ == "__main__":
    args = sys.argv[sys.argv.index("--") + 1:]
    for kind in args[0].split(","):
        bpy.ops.wm.read_factory_settings(use_empty=True)
        full = load(os.path.join(DIR, kind + ".glb"))
        for tail in ("_lod1", "_lod2"):
            path = args[1] if len(args) > 1 and tail == "_lod2" else os.path.join(DIR, kind + tail + ".glb")
            print("CHECK", kind + tail)
            measure(full, load(path))
