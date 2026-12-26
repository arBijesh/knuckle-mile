"""Turns left-hand-drive traffic models into right-hand drive: mirrored left to right, number plates still readable.
  python3 tools/modeling/mirror_vehicle.py      then godot --import, then scripts/ai/bake_dent_data.gd
Works on the files in assets/models/traffic in place. A file it has done carries a note and is left alone.
The pictures of the plates get numbers of Tamil Nadu, but the game draws its own over them, another for each vehicle
(scripts/data/number_plates.gd). With "plates" as argument only these pictures are made anew, in all finished models. Needs Pillow."""
import io, json, os, random, re, struct, sys
from array import array
from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "../.."))
DIR = ROOT + "/assets/models/traffic/"
KINDS = {"sedan": 0, "hatchback": 0, "suv": 0, "van_panel": 1, "truck_box": 1, "bus_coach": 1}      # 1: yellow plates
FORM = {5123: "H", 5125: "I", 5126: "f"}
WIDE = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}


def number(rng):
    return "TN %02d %s%s %04d" % (rng.randint(1, 99), rng.choice("ABCDEFGHJKLMNPQRSTUVWXYZ"), rng.choice("ABCDEFGHJKLMNPQRSTUVWXYZ"), rng.randint(100, 9999))


def plates(seed, hired, cols=2, rows=8, size=(512, 512)):
    """One picture with the same grid as the old plates."""
    rng = random.Random(seed)
    big = Image.new("RGB", (size[0] * 2, size[1] * 2))
    d = ImageDraw.Draw(big)
    font = ImageFont.truetype(ROOT + "/assets/fonts/Barlow-Bold.ttf", 70)
    w, h = big.size[0] // cols, big.size[1] // rows
    for r in range(rows):
        for c in range(cols):
            x, y = c * w, r * h
            d.rectangle((x, y, x + w, y + h), fill=(240, 186, 32) if hired else (238, 238, 232))
            d.rounded_rectangle((x + 6, y + 6, x + w - 7, y + h - 7), 12, outline=(22, 22, 24), width=4)
            d.text((x + w / 2, y + h / 2), number(rng), font=font, fill=(16, 16, 18), anchor="mm")
    return big.resize(size, Image.LANCZOS)


def replate(path, hired, seed):
    """New plate pictures in a model that is otherwise finished, and in the copy Godot took out of it."""
    raw = open(path, "rb").read()
    n = struct.unpack("<I", raw[12:16])[0]
    j = json.loads(raw[20:20 + n])
    old = raw[28 + n:]
    data = bytearray()
    new = {}
    for im in j["images"]:
        if "plates" in im.get("name", ""):
            out = io.BytesIO()
            plates(seed, hired).save(out, "JPEG" if "jpeg" in im["mimeType"] else "PNG", quality=92)
            new[im["bufferView"]] = out.getvalue()
            copy = "%s_%s.%s" % (path[:-4], im["name"], "jpg" if "jpeg" in im["mimeType"] else "png")
            assert os.path.exists(copy), copy
            open(copy, "wb").write(out.getvalue())
    for i, v in enumerate(j["bufferViews"]):
        at = v.get("byteOffset", 0)
        b = new.get(i, old[at:at + v["byteLength"]])
        data += b"\0" * (-len(data) % 4)
        v["byteOffset"], v["byteLength"] = len(data), len(b)
        data += b
    data += b"\0" * (-len(data) % 4)
    j["buffers"][0]["byteLength"] = len(data)
    head = json.dumps(j, separators=(",", ":")).encode()
    head += b" " * (-len(head) % 4)
    with open(path, "wb") as f:
        f.write(struct.pack("<4sII", b"glTF", 2, 28 + len(head) + len(data)))
        f.write(struct.pack("<I4s", len(head), b"JSON") + head + struct.pack("<I4s", len(data), b"BIN\0") + data)
    print(os.path.basename(path), len(new), "pictures")


def mirror(path, hired, seed):
    raw = open(path, "rb").read()
    n = struct.unpack("<I", raw[12:16])[0]
    j = json.loads(raw[20:20 + n])
    if j["asset"].get("extras", {}).get("mirrored"):
        return print(os.path.basename(path), "already done")
    data = bytearray(raw[28 + n:28 + n + struct.unpack("<I", raw[20 + n:24 + n])[0]])
    views = [bytearray(data[v.get("byteOffset", 0):v.get("byteOffset", 0) + v["byteLength"]]) for v in j["bufferViews"]]

    def get(i):
        a = j["accessors"][i]
        v = j["bufferViews"][a["bufferView"]]
        k = WIDE[a["type"]]
        out = array(FORM[a["componentType"]])
        assert v.get("byteStride", out.itemsize * k) == out.itemsize * k, "interleaved"
        at = a.get("byteOffset", 0)
        out.frombytes(bytes(views[a["bufferView"]][at:at + out.itemsize * k * a["count"]]))
        return a, at, out

    def put(a, at, values):
        b = values.tobytes()
        views[a["bufferView"]][at:at + len(b)] = b

    done = set()
    for mesh in j["meshes"]:
        for q in mesh["primitives"]:
            at = q["attributes"]
            assert set(at) <= {"POSITION", "NORMAL", "TEXCOORD_0"}, at
            for key in ("POSITION", "NORMAL"):
                if at[key] in done:
                    continue
                done.add(at[key])
                a, off, v = get(at[key])
                for i in range(0, len(v), 3):
                    v[i] = -v[i]
                put(a, off, v)
                if "min" in a:
                    a["min"][0], a["max"][0] = -a["max"][0], -a["min"][0]
            a, off, idx = get(q["indices"])
            if q["indices"] not in done:
                done.add(q["indices"])
                for i in range(0, len(idx), 3):
                    idx[i + 1], idx[i + 2] = idx[i + 2], idx[i + 1]
                put(a, off, idx)
            if j["materials"][q["material"]]["name"] == "Plate" and at["TEXCOORD_0"] not in done:
                done.add(at["TEXCOORD_0"])
                a, off, uv = get(at["TEXCOORD_0"])
                new = array("f", uv)
                for i in range(0, len(idx), 3):
                    t = idx[i:i + 3]
                    mid = sum(uv[k * 2] for k in t) / 3.0
                    left = 0.0 if mid % 1.0 < 0.5 else 0.5
                    base = mid // 1.0
                    for k in t:                       # turned round inside its own plate
                        new[k * 2] = base * 2 + left * 2 + 0.5 - uv[k * 2]
                if "min" in a:
                    a["min"], a["max"] = [min(new[0::2]), min(new[1::2])], [max(new[0::2]), max(new[1::2])]
                put(a, off, new)
    for node in j["nodes"]:
        assert "matrix" not in node
        if "translation" in node:
            node["translation"][0] = -node["translation"][0]
        if "rotation" in node:
            node["rotation"][1], node["rotation"][2] = -node["rotation"][1], -node["rotation"][2]
        m = re.match(r"(Wheel_.*?)(Left|Right|L|R)$", node.get("name", ""))
        if m and m.group(2) in ("Left", "Right"):
            node["name"] = m.group(1) + {"Left": "Right", "Right": "Left"}[m.group(2)]
        elif m:
            node["name"] = m.group(1) + {"L": "R", "R": "L"}[m.group(2)]
    for im in j["images"]:
        if "plates" in im.get("name", ""):
            out = io.BytesIO()
            plates(seed, hired).save(out, "JPEG" if "jpeg" in im["mimeType"] else "PNG", quality=92)
            views[im["bufferView"]] = bytearray(out.getvalue())
    j["asset"].setdefault("extras", {})["mirrored"] = 1
    data = bytearray()
    for v, b in zip(j["bufferViews"], views):
        data += b"\0" * (-len(data) % 4)
        v["byteOffset"], v["byteLength"] = len(data), len(b)
        data += b
    data += b"\0" * (-len(data) % 4)
    j["buffers"][0]["byteLength"] = len(data)
    head = json.dumps(j, separators=(",", ":")).encode()
    head += b" " * (-len(head) % 4)
    with open(path, "wb") as f:
        f.write(struct.pack("<4sII", b"glTF", 2, 28 + len(head) + len(data)))
        f.write(struct.pack("<I4s", len(head), b"JSON") + head + struct.pack("<I4s", len(data), b"BIN\0") + data)
    print(os.path.basename(path), "mirrored,", len(done), "lists")


if __name__ == "__main__":
    kinds = dict(KINDS, police_car=0, police_interceptor=0) if "plates" in sys.argv else KINDS
    for s, (kind, hired) in enumerate(kinds.items()):
        for tail in ("", "_lod1", "_lod2"):
            (replate if "plates" in sys.argv else mirror)(DIR + kind + tail + ".glb", hired, 40 + s)
