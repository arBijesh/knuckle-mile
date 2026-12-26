class_name IndiaPlants
extends RefCounted
## Coconut palms, palmyra and tea hedges (tools/modeling/palms_tea.py) in the shape Scenery._variants() wants.
## Metres where near hands over to light and light to the flat picture; which step casts the shadow (-1 none).

const DIR := "res://assets/models/plants/"
const KINDS: Dictionary[String, Dictionary] = {
	"coconut": {"ids": ["palm0", "palm1", "palm2"], "ends": [42.0, 115.0], "shadow": 1, "bend": 0.12},
	"coconut_far": {"ids": ["palm0", "palm1", "palm2"], "ends": [], "shadow": -1, "bend": 0.0},
	"palmyra": {"ids": ["palmyra"], "ends": [42.0, 115.0], "shadow": 1, "bend": 0.05},
	"palmyra_far": {"ids": ["palmyra"], "ends": [], "shadow": -1, "bend": 0.0},
	"tea0": {"ids": ["tea0"], "ends": [14.0, 45.0], "shadow": -1, "bend": 0.03}, # one kind a shape: clumps stand end to end,
	"tea1": {"ids": ["tea1"], "ends": [14.0, 45.0], "shadow": -1, "bend": 0.03}, # so a stretch must keep the length it was laid with
	"tea2": {"ids": ["tea2"], "ends": [14.0, 45.0], "shadow": -1, "bend": 0.03},
}
const FAR_GAIN := 0.84 ## the flat pictures came out paler than the crowns in the game's own light
const SHADE_END := 100.0 ## Scenery.SHADOW_REACH: beyond it a plant casts no shadow
const TEA_LONG: Array[float] = [2.5, 1.56, 3.24] ## clump lengths in metres
const TEA_ORDER: Array[int] = [0, 2, 0, 1]
const TEA_CHUNK := 32.0 ## as in Scenery._put() for kinds that change shape before 35 m


## [{lods, ends, shadow, tinted}], and every new material that needs the wind clock goes into swaying. Empty when a file is missing.
static func variants(kind: String, tint: Array, swaying: Array[ShaderMaterial]) -> Array:
	var spec: Dictionary = KINDS[kind]
	var mats: Dictionary[String, ShaderMaterial] = {}
	var out: Array = []
	for id: String in spec["ids"]:
		var steps: Array[String] = ["_l0", "_l1", "_l2" if kind.begins_with("tea") else "_flat"]
		if (spec["ends"] as Array).is_empty():
			steps = ["_flat"]
		var meshes: Array = []
		for s: String in steps:
			var path: String = DIR + id + s + ".res"
			if not ResourceLoader.exists(path):
				return []
			var m: ArrayMesh = (ResourceLoader.load(path) as ArrayMesh).duplicate() as ArrayMesh
			var flat: bool = s == "_flat"
			var key: String = "flat" if flat else s
			if not mats.has(key):
				var mat: ShaderMaterial = RoadAssets.shader_material("plant_far" if flat else "plant_card")
				var tex: String = String(m.get_meta(&"atlas")) + ("" if flat else "_atlas")
				mat.set_shader_parameter("leaf_tex", ResourceLoader.load(DIR + tex + ".res"))
				mat.set_shader_parameter("normal_tex", ResourceLoader.load(DIR + tex + "_n.res"))
				mat.set_shader_parameter("tint_a", tint[0])
				mat.set_shader_parameter("tint_b", tint[1])
				if flat:
					mat.set_shader_parameter("gain", FAR_GAIN)
				else:
					mat.set_shader_parameter("fine", 1.0 if s == "_l0" else 0.0)
					mat.set_shader_parameter("bend", spec["bend"])
					mat.set_shader_parameter("shade_end", SHADE_END if int(spec["shadow"]) >= 0 else 0.0)
					swaying.append(mat)
				mats[key] = mat
			m.surface_set_material(0, mats[key])
			meshes.append(m)
		out.append({"lods": meshes, "ends": spec["ends"], "shadow": spec["shadow"], "tinted": false})
	return out


## Tea fields as [from, to, side], the same every time for the same road. In the props entry of kind "tea":
## side (-1, 1, 0 both), run [field length min, max, gap min, max]. A road whose ground is painted with tea
## (RoadTrack.tea_amount) has its fields there instead.
static func tea_fields(track: Object, p: Dictionary) -> Array[Vector3]:
	var rng := RandomNumberGenerator.new() # its own, so the rest of the scenery stays where it is
	rng.seed = int(track.get("track_seed")) + 4177
	var run: Array = p.get("run", [140.0, 320.0, 30.0, 110.0])
	var s0: float = float(track.call("min_s")) + 30.0
	var s1: float = float(track.call("max_s")) - 40.0
	var fields: Array[Vector3] = []
	if (track.get("venue")["ground"] as Dictionary).has("tea") and track.has_method("tea_amount"): # where the ground is painted as tea
		for sg: float in ([-1.0, 1.0] if int(p.get("side", 0)) == 0 else [float(p["side"])]):
			var from: float = INF
			var at: float = s0
			while at < s1:
				var on: bool = float(track.call("tea_amount", at)) > 0.5 and at + 4.0 < s1
				if on and from == INF:
					from = at + rng.randf_range(0.0, 30.0)
				elif not on and from < INF:
					if at - from > 30.0:
						fields.append(Vector3(from, at - rng.randf_range(0.0, 30.0), sg))
					from = INF
				at += 4.0
		return fields
	for sg: float in ([-1.0, 1.0] if int(p.get("side", 0)) == 0 else [float(p["side"])]):
		var s: float = s0 + rng.randf() * float(run[3])
		while s < s1 - 20.0:
			var stop: float = minf(s + rng.randf_range(run[0], run[1]), s1)
			fields.append(Vector3(s, stop, sg))
			s = stop + rng.randf_range(run[2], run[3])
	return fields


## Tea estate: rows of clumps along the road that follow the ground both along and across the row.
## p: d [min, max] metres past the shoulder edge; optional row (metres between rows, 1.36; rows far from the road are
## wider), most (clumps on the whole road, 50000: a deep field gets fewer rows instead), range (metres it is drawn to,
## 420), above_sea, max_slope (rise per metre across a row, 1.1). The colour is "tea" in flora. fields come from tea_fields(),
## put is Scenery._put, near_crossing is Scenery._near_crossing. Returns the number of clumps.
static func tea_rows(track: Object, edge: float, p: Dictionary, fields: Array, put: Callable, near_crossing: Callable) -> int:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(track.get("track_seed")) + 4178
	var d: Array = p["d"]
	var row: float = float(p.get("row", 1.36))
	var most: int = int(p.get("most", 50000))
	var reach: float = float(p.get("range", 420.0))
	var sea: float = float((track.get("venue") as Dictionary).get("sea_level", -1.0e6)) + float(p.get("above_sea", 2.6))
	var s0: float = float(track.call("min_s")) + 30.0
	var s1: float = float(track.call("max_s")) - 40.0
	var total: float = 0.0
	for f: Vector3 in fields:
		total += f.y - f.x
	var road: Dictionary[Vector2i, float] = {} # ground taken by the road, so that a hairpin's other leg stays free
	var q: float = s0 - 40.0
	while q < s1 + 40.0:
		var tr: Transform3D = track.call("sample", q)
		var side: Vector3 = Vector3(tr.basis.x.x, 0.0, tr.basis.x.z).normalized()
		var x: float = -edge - 2.0
		while x <= edge + 2.0:
			road[_cell(tr.origin + side * x)] = q
			x += 2.0
		q += 2.0
	var lines := PackedFloat32Array() # metres past the shoulder of each row
	var mean: float = (TEA_LONG[0] * 2.0 + TEA_LONG[1] + TEA_LONG[2]) * 0.25
	var at: float = float(d[0])
	var sum: float = 0.0
	while at <= float(d[1]):
		sum += total / (mean * 0.97 * _tea_stretch(at))
		if sum > most and not lines.is_empty():
			break
		lines.append(at)
		at += row * _tea_wide(at)
	var n: int = 0
	for f: Vector3 in fields:
		for r: int in lines.size():
			var out: float = lines[r]
			var long: float = _tea_stretch(out)
			var broad: float = _tea_wide(out)
			var s: float = f.x + rng.randf() * 1.5 + absf(sin(f.x + r * 0.35)) * 3.0 # ragged field ends
			while s < f.y:
				var k: int = TEA_ORDER[posmod(int(floorf(s / TEA_CHUNK)), TEA_ORDER.size())]
				var x: float = f.z * (edge + out + 0.35 * sin(s * 0.05 + f.z)) + rng.randf_range(-0.06, 0.06)
				var bend: float = 1.0 - float(track.call("curvature", s)) * x # ground metres for each metre of road, one side
				var other: float = 1.0 + float(track.call("curvature", s)) * x
				var gp: Vector3 = track.call("ground_point", s, x)
				var a: Vector3 = track.call("ground_point", s + 0.8, x) - track.call("ground_point", s - 0.8, x)
				var wide: float = a.length() / 1.6
				if wide < 0.25 or minf(bend, other) < 0.2 and wide < 0.6: # inside a tight bend the rows fold up
					s += 2.0
					continue
				var step: float = TEA_LONG[k] * long * 0.97 / wide
				s += step * (1.0 if rng.randf() > 0.04 else 1.4) # now and then a gap to walk through
				var taken: float = road.get(_cell(gp), s)
				if gp.y < sea or absf(taken - s) > 40.0 or bool(near_crossing.call(s, 12.0)):
					continue
				var c: Vector3 = track.call("ground_point", s - step, x + 0.6) - track.call("ground_point", s - step, x - 0.6)
				if absf(c.y) > float(p.get("max_slope", 1.1)) * Vector2(c.x, c.z).length():
					continue
				var along: Vector3 = a.normalized() * (1.0 if rng.randf() < 0.5 else -1.0) # either end first
				var up: Vector3 = along.cross(c).normalized()
				if up.y < 0.0:
					up = -up
				var b := Basis(along, up, along.cross(up).normalized())
				var h: float = rng.randf_range(0.92, 1.06)
				put.call("tea%d" % k, s - step, Transform3D(b * Basis.from_scale(Vector3(h * long, h * (0.65 + 0.35 * broad), h * broad)), gp - up * 0.05),
						Color.WHITE, reach)
				n += 1
	return n


## Rows that never come near the rider use longer clumps, so a deep field costs less.
static func _tea_stretch(out: float) -> float:
	return 1.0 if out < 10.0 else (1.6 if out < 22.0 else 2.6)


static func _tea_wide(out: float) -> float:
	return 1.0 if out < 10.0 else (1.25 if out < 22.0 else 1.7)


static func _cell(p: Vector3) -> Vector2i:
	return Vector2i(int(floorf(p.x / 3.0)), int(floorf(p.z / 3.0)))
