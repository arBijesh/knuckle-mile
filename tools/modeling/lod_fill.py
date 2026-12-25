"""Closes see-through places in the far vehicle models with the missing triangles of the full model.
  blender -b --factory-startup --python-exit-code 1 -P tools/modeling/lod_fill.py -- <kind,kind> [out_dir [in_dir]]
Everything already in the file stays byte for byte (nodes, materials, pictures, UVs, triangles); triangles are only
added to the material that already draws them. At most BUDGET more triangles than before. Files with less than
WORTH square metres of holes are left alone. Afterwards: godot --import, then scripts/ai/bake_dent_data.gd.
"""
import bpy, sys, os, math, json, struct
from mathutils import Vector
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import lod_check as check

BUDGET = 0.14
WORTH = 0.05
STAND_IN = {"Lamp_Black": "Lamp_Wall", "LED": "Lamp_Wall", "Lamp_RedDark": "Lens_Red"}     # near black insides of a lamp, when the far model has no slot
WIDTH = {5120: 1, 5121: 1, 5122: 2, 5123: 2, 5125: 4, 5126: 4}


def looks():
    return [(up, k, Vector((math.sin(a) * math.cos(e), -math.cos(a) * math.cos(e), math.sin(e))))
        for up in (1.0, 10.0, 28.0) for k in range(16) for a in [math.radians(22.5 * k)] for e in [math.radians(up)]]


def choose(full_objs, far_objs, room):
    """Triangles of the full model that a hole ray meets, most seen first."""
    meshes = {o.name.split(".")[0]: o for o in full_objs if o.type == "MESH"}
    seen = {}
    for net in (0, 1):
        full, far = check.Skin(full_objs, net), check.Skin(far_objs, net)
        cells, info = {}, {}
        for view, c, at, d, h, g, bad in check.compare(full, far, 0.025):
            if bad:
                cells.setdefault(view, []).append(c)
                info[(view, c)] = full.src[h[1]]
        for view, cs in cells.items():
            for c in check.solid(cs):
                s = info[(view, c)]
                seen[s] = seen.get(s, 0) + 1
    # Small triangles slip between the rays: take the flat neighbours of every small one that was met.
    if seen:
        around = {}
        for n in {s[0] for s in seen}:
            m = meshes[n].data
            key = [tuple(round(c * 20000) for c in v.co) for v in m.vertices]
            for p in m.polygons:
                for i in p.vertices:
                    around.setdefault((n, key[i]), []).append(p.index)
            meshes[n + "/key"] = key
        for s, hits in list(seen.items()):
            m = meshes[s[0]].data
            p = m.polygons[s[1]]
            if p.area > 0.0006 or hits < 2:
                continue
            for i in p.vertices:
                for j in around[(s[0], meshes[s[0] + "/key"][i])]:
                    q = m.polygons[j]
                    if q.area < 0.0006 and q.normal.dot(p.normal) > 0.9:
                        name = m.materials[q.material_index].name.split(".")[0]
                        seen.setdefault((s[0], j, name), 0.5)
    # Rays also slip through hair cracks. A triangle the far skin already lies flat against would only show as a speck.
    whole = check.Skin(far_objs, 0)
    for s in [s for s in seen if seen[s] < 4]:
        p = meshes[s[0]].data.polygons[s[1]]
        place = meshes[s[0]].matrix_world
        at, n = place @ p.center, (place.to_3x3() @ p.normal).normalized()
        q, m, i, d = whole.tree.find_nearest(at)
        if q is not None and d < 0.05 and (d < 0.002 or abs((at - q).normalized().dot(n)) > 0.9) and m.dot(n) > 0.8 \
                and not whole.src[i][2].startswith(check.NET):
            del seen[s]
    order = sorted(seen, key=lambda s: -seen[s])
    print("  wanted %d triangles, room for %d" % (len(order), room))
    return order[:room], meshes


def own(g, views, prim):
    """Equal data is stored once and shared, so a part that grows first gets its own copy."""
    used = [i for m in g["meshes"] for q in m["primitives"] for i in list(q["attributes"].values()) + [q["indices"]]]

    def copy(i):
        if used.count(i) < 2:
            return i
        a = dict(g["accessors"][i])
        v = dict(g["bufferViews"][a["bufferView"]])
        views.append(bytearray(views[a["bufferView"]]))
        g["bufferViews"].append(v)
        a["bufferView"] = len(views) - 1
        g["accessors"].append(a)
        return len(g["accessors"]) - 1
    for k in prim["attributes"]:
        prim["attributes"][k] = copy(prim["attributes"][k])
    prim["indices"] = copy(prim["indices"])


def fill(src_path, out_path, picks, meshes):
    raw = open(src_path, "rb").read()
    n = struct.unpack("<I", raw[12:16])[0]
    g = json.loads(raw[20:20 + n])
    blob = raw[28 + n:]
    views = [bytearray(blob[v.get("byteOffset", 0):v.get("byteOffset", 0) + v["byteLength"]]) for v in g["bufferViews"]]
    users = [a["bufferView"] for a in g["accessors"]]
    assert len(users) == len(set(users)), "shared buffer views"
    mats = [m["name"].split(".")[0] for m in g["materials"]]
    where = {node["name"].split(".")[0]: node["mesh"] for node in g["nodes"] if "mesh" in node}
    new, lost = {}, {}
    for node, face, mat in picks:
        prim = None
        if node in where:
            slots = [mats[p["material"]] for p in g["meshes"][where[node]]["primitives"]]
            prim = next((slots.index(k) for k in (mat, STAND_IN.get(mat)) if k in slots), None)
        if prim is None:
            lost[(node, mat)] = lost.get((node, mat), 0) + 1
            continue
        new.setdefault((where[node], prim, node), []).append(face)
    if lost:
        print("  no such material in the far model, skipped:", lost)
    done = 0
    for (mesh, prim, node), faces in new.items():
        p = g["meshes"][mesh]["primitives"][prim]
        o = meshes[node]
        m = o.data
        own(g, views, p)
        ap, an, at = (g["accessors"][p["attributes"][k]] for k in ("POSITION", "NORMAL", "TEXCOORD_0"))
        ai = g["accessors"][p["indices"]]
        assert ap["componentType"] == an["componentType"] == at["componentType"] == 5126
        assert all("byteStride" not in g["bufferViews"][a["bufferView"]] for a in (ap, an, at, ai))
        fmt = {1: "B", 2: "H", 4: "I"}[WIDTH[ai["componentType"]]]
        idx = list(struct.unpack("<%d%s" % (ai["count"], fmt), views[ai["bufferView"]][:ai["count"] * struct.calcsize(fmt)]))
        have = {}
        uv = m.uv_layers[0].data
        for f in faces:
            poly = m.polygons[f]
            assert len(poly.loop_indices) == 3
            for li in poly.loop_indices:
                c = m.vertices[m.loops[li].vertex_index].co
                nn = m.corner_normals[li].vector
                t = uv[li].uv
                row = struct.pack("<8f", c.x, c.z, -c.y, nn.x, nn.z, -nn.y, t.x, 1.0 - t.y)
                if row not in have:
                    have[row] = ap["count"]
                    views[ap["bufferView"]] += row[:12]
                    views[an["bufferView"]] += row[12:24]
                    views[at["bufferView"]] += row[24:]
                    for a in (ap, an, at):
                        a["count"] += 1
                    xyz = struct.unpack("<3f", row[:12])
                    ap["min"] = [min(a, b) for a, b in zip(ap["min"], xyz)]
                    ap["max"] = [max(a, b) for a, b in zip(ap["max"], xyz)]
                idx.append(have[row])
            done += 1
        ai["count"] = len(idx)
        ai["componentType"] = 5123 if ap["count"] < 65535 else 5125
        views[ai["bufferView"]] = bytearray(struct.pack("<%d%s" % (len(idx), "H" if ap["count"] < 65535 else "I"), *idx))
    data = bytearray()
    for v, b in zip(g["bufferViews"], views):
        data += b"\0" * (-len(data) % 4)
        v["byteOffset"], v["byteLength"] = len(data), len(b)
        data += b
    data += b"\0" * (-len(data) % 4)
    g["buffers"][0]["byteLength"] = len(data)
    text = json.dumps(g, separators=(",", ":")).encode()
    text += b" " * (-len(text) % 4)
    with open(out_path, "wb") as f:
        f.write(struct.pack("<4sII", b"glTF", 2, 28 + len(text) + len(data)))
        f.write(struct.pack("<I4s", len(text), b"JSON") + text + struct.pack("<I4s", len(data), b"BIN\0") + data)
    return done


def triangles(objs):
    return sum(len(o.data.polygons) for o in objs if o.type == "MESH")


if __name__ == "__main__":
    args = sys.argv[sys.argv.index("--") + 1:]
    test_views = check.directions
    for kind in args[0].split(","):
        bpy.ops.wm.read_factory_settings(use_empty=True)
        full = check.load(os.path.join(check.DIR, kind + ".glb"))
        for tail in ("_lod1", "_lod2"):
            path = os.path.join(args[2] if len(args) > 2 else check.DIR, kind + tail + ".glb")
            out = os.path.join(args[1] if len(args) > 1 else check.DIR, kind + tail + ".glb")
            far = check.load(path)
            print("FILL", kind + tail)
            before = check.measure(full, far)
            if max(before.values()) < WORTH:
                print("RESULT %s%s left alone, holes %s" % (kind, tail, before))
                continue
            count = triangles(far)
            left = int(count * BUDGET)
            check.directions = looks
            for turn in range(2):
                picks, meshes = choose(full, far, left)
                left -= fill(path, out, picks, meshes)
                path = out
                for o in far:
                    bpy.data.objects.remove(o)
                far = check.load(out)
            check.directions = test_views
            after = check.measure(full, far)
            print("RESULT %s%s holes %s -> %s, triangles %d -> %d" % (kind, tail, before, after, count, triangles(far)))
