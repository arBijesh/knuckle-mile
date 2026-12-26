class_name Scenery
extends Node3D
## Everything beside the road. Plants, rocks and buildings are scanned or modelled assets drawn as chunked
## MultiMeshes with hand-made LODs; a missing asset is skipped with a warning, never replaced by a stand-in.
## Man-made road hardware (rail, wires, gantries, signs) is built here to follow the road exactly.

const CHUNK := 128.0
const FAR := 900.0
const SHADOW_REACH := 100.0
const POST_EVERY := 15.0
const SOLID_REACH := 10.0       ## props further than this past the shoulder cannot be hit
const GRASS_STEP := 12.0
const GRASS_BEHIND := 2
const GRASS_AHEAD := 8
const GRASS_COLS := 32          ## columns of the ground map per side, one metre apart

## Original, fictional advertisers: headline, small print, background, ink.
const ADS: Array[Array] = [
	["MOXLEY'S AXLE BUTTER", "Slick where it counts.", Color(0.62, 0.20, 0.15), Color(0.93, 0.88, 0.76)],
	["DENTED MOON MOTEL", "Cold rooms. No questions.", Color(0.13, 0.19, 0.32), Color(0.93, 0.82, 0.50)],
	["LUNG DUST TYRES", "They let go eventually.", Color(0.85, 0.66, 0.20), Color(0.12, 0.11, 0.10)],
	["BRISKET & SON BAIL", "We open early for you.", Color(0.87, 0.85, 0.79), Color(0.48, 0.15, 0.13)],
	["STATIC HILL RADIO", "Mostly weather. Mostly wrong.", Color(0.13, 0.32, 0.31), Color(0.90, 0.90, 0.85)],
	["OLD GRUDGE COFFEE", "Still bitter.", Color(0.26, 0.17, 0.12), Color(0.92, 0.82, 0.64)],
	["NINE TOE BOOTS", "One toe less. Same price.", Color(0.70, 0.37, 0.18), Color(0.95, 0.92, 0.85)],
	["CALDER MUTUAL", "You will need us.", Color(0.85, 0.87, 0.88), Color(0.15, 0.23, 0.35)],
	["PUDDLE JUMP COLA", "Now with a lid.", Color(0.17, 0.42, 0.51), Color(0.95, 0.92, 0.80)],
	["HARLAN'S USED TEETH", "Ask about our gold plan.", Color(0.88, 0.81, 0.60), Color(0.30, 0.16, 0.24)],
]

## Scanned plants and rocks from the shared cache. "lods" file names use %d for the variant number.
## leaf = [texture, alpha cut, light through, gloss, sway]; solid = [texture, dust on top].
const SCANS: Dictionary[String, Dictionary] = {
	"bush": {"n": 3, "lods": ["bushA%d_l2", "bushA%d_l2_thin", "bushA%d_l3"], "ends": [8.0, 36.0], "shadow": 2, "leaf": ["shrub04", 0.0, 0.42, 0.50, 0.05]},
	"silver_bush": {"n": 2, "lods": ["bushB%d_l2", "bushB%d_l2_thin", "bushB%d_l3"], "ends": [8.0, 34.0], "shadow": 2, "leaf": ["shrub02", 0.0, 0.40, 0.62, 0.07]},
	"heath": {"n": 3, "lods": ["heath%d_l2", "heath%d_l2_thin"], "ends": [9.0], "shadow": -1, "leaf": ["heath", 0.35, 0.45, 0.75, 0.05]},
	"weed": {"n": 1, "lods": ["weedA%d_l1_thin"], "ends": [], "shadow": -1, "leaf": ["shrub03", 0.0, 0.5, 0.6, 0.05]},
	"low_weed": {"n": 1, "lods": ["weedB%d_l1"], "ends": [], "shadow": -1, "leaf": ["weed2", 0.4, 0.5, 0.55, 0.02]},
	"thicket": {"n": 3, "lods": ["bushA%d_l3"], "ends": [], "shadow": -1, "leaf": ["shrub04", 0.0, 0.18, 0.7, 0.03]},
	"tree": {"n": 1, "lods": ["tree%d_l2_thin", "tree%d_l3"], "ends": [55.0], "shadow": 1, "leaf": ["frond", 0.38, 0.45, 0.60, 0.16]},
	"rock": {"n": 2, "files": ["rockA", "rockB"], "cuts": 3, "ends": [20.0, 80.0], "shadow": 2, "solids": [["boulder1", 0.6], ["boulder2", 0.6]]},
	"cliff": {"n": 2, "files": ["cliffA", "cliffB"], "cuts": 2, "ends": [38.0], "shadow": 1, "solids": [["cliff1", 0.5], ["mountain", 0.5]]},
}
## Prepared models from assets/models/road, one list per variant; "card:" is a baked picture for the distance.
const MODELS: Dictionary[String, Dictionary] = {
	"fern": {"sets": [["fern_a"], ["fern_b"], ["fern_c"], ["fern_d"]], "ends": [], "shadow": -1},
	"shack": {"sets": [["farmhouse"]], "ends": [], "shadow": 0},
	"cabin": {"sets": [["log_cabin"]], "ends": [], "shadow": 0},
	"house": {"sets": [["bungalow"], ["family_house"], ["farmhouse"]], "ends": [], "shadow": 0},
	"windpump": {"sets": [["windmill"]], "ends": [], "shadow": 0},
	"water_tower": {"sets": [["water_tower"]], "ends": [], "shadow": 0},
	"grain_bin": {"sets": [["grain_bin"]], "ends": [], "shadow": 0},
	"dead_trunk": {"sets": [["dead_trunk"]], "ends": [], "shadow": 0},
	"barrier": {"sets": [["concrete_barrier"]], "ends": [], "shadow": 0},
	"utility_box": {"sets": [["utility_box"]], "ends": [], "shadow": 0},
}
## Firs built by tools/modeling/plants.py. Each tree melts from the near mesh to a lighter one and then to a picture on
## its own distance (metres at scale 1); "far" kinds are always pictures. Values: picks of the tree shapes 0 to 4.
const FIRS: Dictionary[String, Array] = {"conifer": [0, 1, 2, 3], "conifer_far": [0, 1, 2, 3], "young_fir": [4]}
const FIR_NEAR := Vector2(26.0, 36.0)
const FIR_MID := Vector2(92.0, 116.0)
const FIR_CELL := 96.0
const FIR_BAND := 34.0 ## metres past the shoulder where the second row of cells starts
## Growth on top of the venue's own list: same fields as Venues "props".
const UNDERGROWTH: Dictionary[String, Array] = {
	"pinehollow": [
		{"kind": "young_fir", "per_km": 900, "d": [2.6, 34.0], "scale": [0.22, 0.55], "small": 1.4, "bias": 1.3, "clump": 0.7, "sink": 0.1},
		{"kind": "conifer_far", "per_km": 1100, "d": [80.0, 260.0], "scale": [0.8, 1.4], "sink": 0.4, "max_slope": 1.2},
	],
	"gullcoast": [
		{"kind": "heath", "per_km": 1900, "d": [0.9, 34.0], "scale": [0.7, 2.1], "bias": 1.6, "clump": 0.5, "lean": 0.5, "sink": 0.03, "range": 90.0},
		{"kind": "bush", "per_km": 420, "d": [2.4, 40.0], "scale": [0.45, 1.25], "bias": 1.4, "clump": 0.8, "lean": 0.35, "sink": 0.05, "range": 300.0, "skirt": "heath"},
		{"kind": "silver_bush", "per_km": 420, "d": [2.0, 45.0], "scale": [0.45, 1.2], "bias": 1.4, "clump": 0.7, "lean": 0.4, "sink": 0.04, "range": 240.0},
		{"kind": "thicket", "per_km": 1100, "d": [34.0, 300.0], "scale": [0.8, 2.2], "bias": 1.5, "clump": 0.7, "lean": 0.4, "sink": 0.1, "range": 700.0},
	],
	"saltpan": [
		{"kind": "heath", "per_km": 2200, "d": [0.9, 34.0], "scale": [0.8, 2.2], "bias": 1.5, "clump": 0.4, "lean": 0.5, "sink": 0.03, "range": 90.0},
		{"kind": "silver_bush", "per_km": 1000, "d": [1.8, 60.0], "scale": [0.45, 1.35], "bias": 1.4, "clump": 0.6, "lean": 0.4, "sink": 0.04, "range": 260.0, "skirt": "heath"},
		{"kind": "thicket", "per_km": 1500, "d": [30.0, 320.0], "scale": [0.6, 1.7], "bias": 1.5, "clump": 0.6, "lean": 0.4, "sink": 0.1, "range": 700.0},
	],
}
const TURF: Dictionary[String, Dictionary] = { ## changes to the venue's "grass"
	"pinehollow": {"tall": 1.5}, "gullcoast": {"density": 0.72, "tall": 1.2}, "saltpan": {"density": 0.44, "tall": 1.0, "reach": 26.0},
}
const STREET: Array[Array] = [["block_a", 0.75], ["block_b", 0.75], ["block_c", 0.75], ["block_d", 0.75], ["storefronts", 1.0], ["warehouse", 0.35]]

const SHOP_SIGNS: Array[String] = ["BREAD", "FOOD", "BAR", "LAUNDRY", "BOOKS", "TYRES", "CLOTHES", "BARBER", "TO LET", "PAWN"] ## by trade, see _trades()
const SHOP_BOX := AABB(Vector3(-8.336, 0.0, -8.263), Vector3(16.672, 8.5, 16.527)) ## room a row of shops takes along the street
const TALL_SIGNS: Array[String] = ["HOTEL", "ROOMS", "POOL", "DANCE", "TOOLS"]

static var _town: Dictionary[String, Texture2DArray] = {}
var _track: RoadTrack = null
var _venue: Dictionary = {}
var _rng := RandomNumberGenerator.new()
var _edge: float = 8.0
var _prop_mat: ShaderMaterial = null
var _kinds: Dictionary[String, Array] = {}
var _batches: Dictionary[String, Dictionary] = {}
var _last_key: String = ""
var _firs: Dictionary[Vector3i, Array] = {} ## cell along the road, band, side -> [kind, transform]
var _breakables: Dictionary[String, Array] = {} ## road position -> [[MultiMesh, index, foot], ...]
var _falling: Array[Array] = [] ## [MultiMesh, index, foot, how it stood, axis, up, seconds]
var _font: Font = null
var _clump := FastNoiseLite.new()
var _grass_nodes: Array[MultiMeshInstance3D] = []
var _grass_layouts: Array = [] ## [ring][layout][lod] -> MultiMesh
var _grass_at: int = -100000
var _swaying: Array[ShaderMaterial] = [] ## plants that need the wind clock
var _clock: float = 0.0


## Which side lamp number k stands on. The road, ground and wall shaders use the same rule.
static func lamp_side(k: int) -> float:
	return 1.0 if posmod(k, 2) == 0 else -1.0


func populate(track: RoadTrack) -> void:
	_track = track
	_venue = track.venue
	_edge = track.half_width(0.0) + track.shoulder(0.0)
	_rng.seed = track.track_seed + 991
	_clump.seed = track.track_seed + 17
	_clump.frequency = 1.0
	_clump.fractal_octaves = 2
	_font = RoadAssets.font()
	_prop_mat = RoadAssets.shader_material("road_prop")

	_gantry(RoadTrack.START_LINE_S, "THE MILE", false)
	_gantry(track.length, "FINISH", true)
	_marker_posts()
	_guardrails()
	_bend_signs()
	if _venue.has("poles"):
		_utility_poles()
	if _venue.has("lamps"):
		_lamps()
	if String(_venue["terrain"]) == "city":
		_city()
	_overheads()
	_billboards()
	for prop: Dictionary in _venue["props"]:
		if prop.has("line"):
			_line_up(prop)
		else:
			_scatter(prop)
	for prop: Dictionary in UNDERGROWTH.get(String(_venue["id"]), []):
		_scatter(prop)
	_flush()
	_flush_firs()
	if _venue.has("grass"):
		_build_grass()


# ---------------------------------------------------------------- mesh building

## Collects triangles for painted metal, timber and board work.
class Shape:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var u2 := PackedVector2Array()

	## Counter-clockwise corners seen from outside.
	func tri(a: Vector3, b: Vector3, d: Vector3, col: Color, em: float = 0.0, metal: float = 0.0,
			na: Vector3 = Vector3.ZERO, nb: Vector3 = Vector3.ZERO, nd: Vector3 = Vector3.ZERO) -> void:
		var f: Vector3 = (b - a).cross(d - a).normalized()
		v.append_array(PackedVector3Array([a, d, b]))
		n.append_array(PackedVector3Array([na if na != Vector3.ZERO else f, nd if nd != Vector3.ZERO else f, nb if nb != Vector3.ZERO else f]))
		c.append_array(PackedColorArray([col, col, col]))
		var e := Vector2(em, metal)
		u2.append_array(PackedVector2Array([e, e, e]))

	func quad(a: Vector3, b: Vector3, d: Vector3, e: Vector3, col: Color, em: float = 0.0, metal: float = 0.0) -> void:
		tri(a, b, d, col, em, metal)
		tri(a, d, e, col, em, metal)

	func box(centre: Vector3, size: Vector3, col: Color, em: float = 0.0, metal: float = 0.0, b: Basis = Basis.IDENTITY) -> void:
		var h: Vector3 = size * 0.5
		var p: Array[Vector3] = []
		for i: int in 8:
			p.append(centre + b * Vector3(h.x if i & 1 else -h.x, h.y if i & 2 else -h.y, h.z if i & 4 else -h.z))
		quad(p[4], p[5], p[7], p[6], col, em, metal)
		quad(p[1], p[0], p[2], p[3], col, em, metal)
		quad(p[5], p[1], p[3], p[7], col, em, metal)
		quad(p[0], p[4], p[6], p[2], col, em, metal)
		quad(p[6], p[7], p[3], p[2], col, em, metal)
		quad(p[0], p[1], p[5], p[4], col, em, metal)

	## A straight square bar between two points.
	func beam(a: Vector3, b: Vector3, w: float, col: Color, metal: float = 0.0) -> void:
		var d: Vector3 = b - a
		if d.length() < 0.001:
			return
		var up: Vector3 = Vector3.UP if absf(d.normalized().y) < 0.95 else Vector3.RIGHT
		box((a + b) * 0.5, Vector3(w, w, d.length()), col, 0.0, metal, Basis.looking_at(d, up))

	func tube(a: Vector3, b: Vector3, r0: float, r1: float, sides: int, col: Color, metal: float = 0.0, em: float = 0.0, caps: bool = true) -> void:
		var d: Vector3 = (b - a).normalized()
		var s: Vector3 = d.cross(Vector3.UP if absf(d.y) < 0.95 else Vector3.RIGHT).normalized()
		var t: Vector3 = d.cross(s)
		for i: int in sides:
			var a0: float = TAU * i / sides
			var a1: float = TAU * (i + 1) / sides
			var n0: Vector3 = s * cos(a0) + t * sin(a0)
			var n1: Vector3 = s * cos(a1) + t * sin(a1)
			tri(a + n0 * r0, a + n1 * r0, b + n1 * r1, col, em, metal, n0, n1, n1)
			tri(a + n0 * r0, b + n1 * r1, b + n0 * r1, col, em, metal, n0, n1, n0)
			if caps:
				tri(b, b + n0 * r1, b + n1 * r1, col, em, metal, d, d, d)
				tri(a, a + n1 * r0, a + n0 * r0, col, em, metal, -d, -d, -d)

	## Square lattice mast: four chords with zig-zag bracing. side is any axis across it.
	func truss(a: Vector3, b: Vector3, w: float, bays: int, bar: float, col: Color, side: Vector3) -> void:
		var d: Vector3 = (b - a).normalized()
		var t: Vector3 = d.cross(side).normalized()
		var off: Array[Vector3] = [side + t, side - t, -side - t, -side + t]
		for o: Vector3 in off:
			beam(a + o * w * 0.5, b + o * w * 0.5, bar, col, 0.6)
		for i: int in bays:
			var p0: Vector3 = a.lerp(b, float(i) / bays)
			var p1: Vector3 = a.lerp(b, float(i + 1) / bays)
			for k: int in 4:
				var o0: Vector3 = off[k] * w * 0.5
				var o1: Vector3 = off[(k + 1) % 4] * w * 0.5
				beam(p0 + o0, p1 + o1, bar * 0.55, col, 0.6)
				beam(p1 + o0, p1 + o1, bar * 0.55, col, 0.6)

	func mesh(solid: Material) -> ArrayMesh:
		var m := ArrayMesh.new()
		if v.is_empty():
			return m
		var a: Array = []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = v
		a[Mesh.ARRAY_NORMAL] = n
		a[Mesh.ARRAY_COLOR] = c
		a[Mesh.ARRAY_TEX_UV2] = u2
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		m.surface_set_material(0, solid)
		return m


# ---------------------------------------------------------------- prop library

## A kind as variants: {lods: [[mesh, ...]], ends: metres where each LOD hands over, shadow: LOD that casts,
## tinted: whether the per-instance colour applies}. Empty when its files are missing.
func _variants(kind: String) -> Array:
	if not _kinds.has(kind):
		var out: Array = []
		if FIRS.has(kind):
			out = [{"lods": [], "ends": []}] if ResourceLoader.exists("res://assets/models/plants/fir0_l0.res") else []
		elif SCANS.has(kind):
			out = _scan_kind(SCANS[kind], kind)
		elif MODELS.has(kind):
			out = _model_kind(MODELS[kind])
		elif kind == "butte" or kind == "sea_stack":
			out = _butte(kind)
		else:
			var sh := Shape.new()
			_hardware(sh, kind)
			out = [{"lods": [sh.mesh(_prop_mat)], "ends": [], "shadow": 0, "tinted": true}]
		if out.is_empty():
			push_warning("Scenery: no model for '%s', leaving it out" % kind)
		_kinds[kind] = out
	return _kinds[kind]


func _scan_kind(spec: Dictionary, kind: String) -> Array:
	var out: Array = []
	var tint: Array = (_venue.get("flora", {}) as Dictionary).get(kind, [Color.WHITE, Color.WHITE])
	var leaf: ShaderMaterial = null
	if spec.has("leaf"):
		var l: Array = spec["leaf"]
		leaf = RoadAssets.shader_material("road_leaf_cut" if float(l[1]) > 0.0 else "road_leaf")
		RoadAssets.maps(leaf, l[0], ["albedo_tex", "normal_tex"])
		leaf.set_shader_parameter("tint", tint[0])
		leaf.set_shader_parameter("tint_b", tint[1])
		leaf.set_shader_parameter("cut", l[1])
		leaf.set_shader_parameter("through", l[2])
		leaf.set_shader_parameter("gloss", l[3])
		leaf.set_shader_parameter("sway", l[4])
		_swaying.append(leaf)
	for i: int in int(spec["n"]):
		var meshes: Array = []
		for f: String in (spec["lods"] if spec.has("lods") else range(int(spec["cuts"])).map(func(l: int) -> String: return "%s_l%d" % [spec["files"][i], l])):
			var src: ArrayMesh = RoadAssets.model(f % i if f.contains("%d") else f) as ArrayMesh
			if src == null:
				continue
			var m: ArrayMesh = src.duplicate() as ArrayMesh
			for k: int in m.get_surface_count():
				var n: String = m.surface_get_name(k)
				var mat: Material = leaf
				if spec.has("solids"):
					mat = _stone(spec["solids"][i][0], spec["solids"][i][1])
				elif n.contains("trunk") or n.contains("branch"):
					mat = _bark("trunk" if n.contains("trunk") else "branch")
				m.surface_set_material(k, mat)
			meshes.append(m)
		if meshes.size() == (spec["ends"] as Array).size() + 1:
			out.append({"lods": meshes, "ends": spec["ends"], "shadow": spec["shadow"], "tinted": false})
	return out


func _bark(id: String) -> ShaderMaterial:
	return RoadAssets.scan_material(id, Color(1.0, 0.95, 0.88), 0.5, 1.4, 0.0, -1000.0)


func _stone(id: String, dust: float) -> ShaderMaterial:
	var st: Dictionary = _venue.get("stone", {"tint": Color(0.98, 0.95, 0.90), "keep": 0.33, "gain": 1.15})
	return RoadAssets.scan_material(id, st["tint"], st["keep"], st["gain"], dust, float(_venue.get("sea_level", -1000.0)))


func _model_kind(spec: Dictionary) -> Array:
	var out: Array = []
	for files: Array in spec["sets"]:
		var meshes: Array = []
		for f: String in files:
			var m: Mesh = null
			m = RoadAssets.model(f)
			if m != null:
				meshes.append(m)
		if meshes.size() == (spec["ends"] as Array).size() + 1:
			out.append({"lods": meshes, "ends": spec["ends"], "shadow": spec["shadow"], "tinted": true})
	return out


## Large land forms put together from scanned cliff faces, so the horizon carries real rock detail.
func _butte(kind: String) -> Array:
	var faces: Array = _variants("cliff")
	if faces.size() < 2:
		return []
	var out: Array = []
	var rg := RandomNumberGenerator.new()
	rg.seed = 88
	for v: int in 3:
		var st: Array[SurfaceTool] = [SurfaceTool.new(), SurfaceTool.new()]
		var around: int = [5, 7, 6][v]
		for i: int in around:
			var w: int = i % 2
			var a: float = TAU * i / around + rg.randf_range(-0.2, 0.2)
			var k: float = rg.randf_range(0.85, 1.25)
			var oval: float = 1.35 if v == 1 else 1.0
			var b := Basis(Vector3.UP, -a + PI * 0.5).scaled_local(Vector3(k, k * rg.randf_range(0.8, 1.15), k))
			for tier: int in 2:
				var r: float = [4.6, 2.9][tier] * (1.0 if kind == "butte" else 0.75)
				var p := Vector3(cos(a) * r * oval, -1.0 + tier * 3.6, sin(a) * r)
				st[w].append_from(faces[w]["lods"][-1], 0, Transform3D(b.scaled_local(Vector3.ONE * [1.0, 0.8][tier]), p))
		var m := ArrayMesh.new()
		for w: int in 2:
			st[w].commit(m)
			m.surface_set_material(m.get_surface_count() - 1, _stone(["cliff1", "mountain"][w], 0.35))
		out.append({"lods": [m], "ends": [], "shadow": -1, "tinted": false})
	return out


func _hardware(sh: Shape, kind: String) -> void:
	var steel := Color(0.26, 0.27, 0.28)
	match kind:
		"chevron", "chevron_left":
			_chevron(sh, -1.0 if kind == "chevron_left" else 1.0)
		"drums":
			var cols: Array[Color] = [Color(0.45, 0.27, 0.19), Color(0.30, 0.36, 0.41), Color(0.50, 0.35, 0.22)]
			for i: int in 5:
				var p := Vector3((i % 3) * 0.66 - 0.6, 0, floorf(i / 3.0) * 0.64)
				sh.tube(p, p + Vector3(0, 0.88, 0), 0.29, 0.29, 16, cols[i % 3], 0.4)
				for y: float in [0.02, 0.30, 0.58, 0.86]:
					sh.tube(p + Vector3(0, y - 0.015, 0), p + Vector3(0, y + 0.015, 0), 0.305, 0.305, 16, cols[i % 3].darkened(0.15), 0.4)
		"logpile":
			for row: int in 3:
				for i: int in 4 - row:
					var p := Vector3((i - (3 - row) * 0.5) * 0.62, 0.3 + row * 0.53, 0)
					sh.tube(p + Vector3(0, 0, -2.4), p + Vector3(0, 0, 2.4), 0.30, 0.27, 11, Color(0.36, 0.28, 0.22))
					sh.tube(p + Vector3(0, 0, 2.38), p + Vector3(0, 0, 2.42), 0.24, 0.24, 11, Color(0.66, 0.54, 0.40))
		"bin":
			sh.tube(Vector3.ZERO, Vector3(0, 0.95, 0), 0.28, 0.32, 14, Color(0.22, 0.27, 0.25), 0.2)
			sh.tube(Vector3(0, 0.95, 0), Vector3(0, 1.10, 0), 0.34, 0.16, 14, Color(0.13, 0.14, 0.14), 0.2)
		"crate_stack":
			for o: Vector3 in [Vector3(-0.55, 0.45, 0), Vector3(0.5, 0.45, 0.1), Vector3(0.0, 1.35, 0.05)]:
				sh.box(o, Vector3(0.82, 0.82, 0.82), Color(0.44, 0.35, 0.25))
				for y: float in [-0.36, 0.0, 0.36]:
					sh.box(o + Vector3(0, y, 0), Vector3(0.88, 0.13, 0.88), Color(0.52, 0.42, 0.30))
		"hydrant":
			var hc := Color(0.58, 0.49, 0.18)
			sh.tube(Vector3.ZERO, Vector3(0, 0.62, 0), 0.12, 0.11, 12, hc)
			sh.tube(Vector3(0, 0.62, 0), Vector3(0, 0.78, 0), 0.14, 0.05, 12, hc)
			sh.tube(Vector3(-0.2, 0.45, 0), Vector3(0.2, 0.45, 0), 0.07, 0.07, 10, hc)
		"chimney":
			sh.tube(Vector3(0, -1, 0), Vector3(0, 46, 0), 2.6, 1.7, 20, Color(0.38, 0.32, 0.29))
			for y: float in [36.0, 40.0, 44.0]:
				sh.tube(Vector3(0, y, 0), Vector3(0, y + 1.6, 0), 1.98, 1.93, 20, Color(0.55, 0.53, 0.51))
			for a: int in 4:
				sh.box(Vector3(cos(a * PI / 2.0) * 1.8, 45.7, sin(a * PI / 2.0) * 1.8), Vector3(0.35, 0.35, 0.35), Color(1.0, 0.10, 0.05), 5.0)
		"crane":
			var yc := Color(0.60, 0.48, 0.20)
			sh.truss(Vector3(0, -0.5, 0), Vector3(0, 42, 0), 1.7, 18, 0.16, yc, Vector3.RIGHT)
			sh.truss(Vector3(-13, 42.8, 0), Vector3(38, 42.8, 0), 1.3, 24, 0.13, yc, Vector3.UP)
			sh.beam(Vector3(0, 50, 0), Vector3(30, 43.5, 0), 0.08, yc)
			sh.beam(Vector3(0, 50, 0), Vector3(-12, 43.5, 0), 0.08, yc)
			sh.beam(Vector3(0, 42, 0), Vector3(0, 50, 0), 0.4, yc)
			sh.box(Vector3(-11.5, 41.2, 0), Vector3(2.8, 2.6, 1.6), Color(0.45, 0.45, 0.45))
			for p: Vector3 in [Vector3(38, 43.7, 0), Vector3(0, 50.2, 0), Vector3(-13, 43.7, 0)]:
				sh.box(p, Vector3(0.4, 0.4, 0.4), Color(1.0, 0.10, 0.05), 5.0)
		"marker_post":
			sh.box(Vector3(0, 0.46, 0), Vector3(0.11, 0.96, 0.05), Color(0.82, 0.81, 0.79))
			sh.box(Vector3(0, 0.82, 0), Vector3(0.114, 0.10, 0.054), Color(0.12, 0.12, 0.12))
			sh.box(Vector3(0, 0.70, 0.027), Vector3(0.07, 0.09, 0.01), Color(0.92, 0.46, 0.16), 0.5)
		"bollard":
			sh.tube(Vector3.ZERO, Vector3(0, 0.95, 0), 0.055, 0.05, 10, Color(0.23, 0.24, 0.26), 0.3)
			sh.tube(Vector3(0, 0.74, 0), Vector3(0, 0.84, 0), 0.058, 0.058, 10, Color(0.95, 0.78, 0.45), 0.0, 0.8)
		"lamp":
			sh.tube(Vector3(0, -0.1, 0), Vector3(0, 0.5, 0), 0.14, 0.12, 12, steel, 0.5)
			sh.tube(Vector3(0, 0.4, 0), Vector3(0, 7.6, 0), 0.095, 0.06, 10, steel, 0.5)
			sh.tube(Vector3(0, 7.6, 0), Vector3(-0.9, 8.15, 0), 0.055, 0.05, 8, steel, 0.5)
			sh.tube(Vector3(-0.9, 8.15, 0), Vector3(-2.0, 8.2, 0), 0.05, 0.05, 8, steel, 0.5)
			sh.box(Vector3(-2.2, 8.18, 0), Vector3(0.85, 0.13, 0.30), steel, 0.0, 0.5)
			sh.box(Vector3(-2.25, 8.10, 0), Vector3(0.62, 0.04, 0.22), Color(1.0, 0.83, 0.62), 9.0)
		"signal":
			sh.tube(Vector3(0, -0.1, 0), Vector3(0, 6.0, 0), 0.11, 0.08, 10, steel, 0.4)
			sh.tube(Vector3(0, 5.8, 0), Vector3(-4.2, 6.1, 0), 0.06, 0.05, 8, steel, 0.4)
			for x: float in [-4.0, -0.35]:
				var y: float = 5.9 if x < -1.0 else 3.4
				sh.box(Vector3(x, y, 0), Vector3(0.36, 1.05, 0.28), Color(0.10, 0.10, 0.10))
				sh.box(Vector3(x, y - 0.33, 0.15), Vector3(0.2, 0.2, 0.02), Color(0.15, 1.0, 0.55), 4.0)
				sh.box(Vector3(x, y, 0.15), Vector3(0.2, 0.2, 0.02), Color(0.20, 0.13, 0.04))
				sh.box(Vector3(x, y + 0.33, 0.15), Vector3(0.2, 0.2, 0.02), Color(0.20, 0.05, 0.04))
		_:
			push_warning("Scenery: unknown prop '%s'" % kind)


func _chevron(sh: Shape, flip: float) -> void:
	sh.box(Vector3(0, 0.75, -0.05), Vector3(0.07, 1.6, 0.07), Color(0.50, 0.50, 0.49), 0.0, 0.6)
	sh.box(Vector3(0, 1.35, 0), Vector3(0.75, 0.75, 0.03), Color(0.09, 0.09, 0.09))
	for sg: float in [1.0, -1.0]:
		var q: Array[Vector3] = [Vector3(0.05, 1.35, 0.02), Vector3(0.29, 1.35, 0.02), Vector3(0.02, 1.35 + sg * 0.33, 0.02), Vector3(-0.22, 1.35 + sg * 0.33, 0.02)]
		for j: int in 4:
			q[j].x *= flip
		if sg * flip < 0.0:
			q.reverse()
		sh.quad(q[0], q[1], q[2], q[3], Color(0.88, 0.67, 0.16), 0.15)


# ---------------------------------------------------------------- batching

## Queues one instance. Batches become MultiMeshes in _flush(). Chunk length follows how early LODs change.
func _put(kind: String, s: float, xf: Transform3D, tint: Color = Color.WHITE, reach: float = FAR) -> void:
	if FIRS.has(kind):
		var gone: float = (xf.origin - _track.sample(s).origin).length() - _edge
		var far: bool = kind == "conifer_far"
		var cell := Vector3i(int(floorf(s / FIR_CELL)), int(gone > (160.0 if far else FIR_BAND)) + (2 if far else 0),
				int((xf.origin - _track.sample(s).origin).dot(_track.sample(s).basis.x) > 0.0))
		if not _firs.has(cell):
			_firs[cell] = [] as Array[Array]
		_firs[cell].append([kind, xf])
		return
	var size: float = 64.0 if reach < 300.0 else CHUNK
	if not _variants(kind).is_empty():
		var ends: Array = _variants(kind)[0]["ends"]
		if not ends.is_empty():
			size = 32.0 if float(ends[0]) < 35.0 else 64.0
	var key: String = "%s|%d|%d" % [kind, int(floorf(s / size)), int(reach)]
	if not _batches.has(key):
		var fresh_xf: Array[Transform3D] = []
		var fresh_col: Array[Color] = []
		_batches[key] = {"kind": kind, "reach": reach, "xf": fresh_xf, "col": fresh_col, "tags": {}}
	(_batches[key]["xf"] as Array).append(xf)
	(_batches[key]["col"] as Array).append(tint)
	_last_key = key


## Marks the instance queued last as breakable, so knock_down() can find it.
func _tag_last(s: float, x: float) -> void:
	_batches[_last_key]["tags"][(_batches[_last_key]["xf"] as Array).size() - 1] = _tag(s, x)


func _tag(s: float, x: float) -> String:
	return "%.2f/%.2f" % [s, x]


## Topples the breakable prop at road position (s, x), away from oncoming riders. True if there was one.
func knock_down(s: float, x: float) -> bool:
	var tag: String = _tag(s, x)
	if not _breakables.has(tag):
		return false
	var t: Transform3D = _track.sample(s)
	var yaw: float = fposmod(x * 7.3 + s, 1.2) - 0.6 # each falls its own way
	var axis: Vector3 = t.basis.x.rotated(t.basis.y, yaw).normalized()
	for e: Array in _breakables[tag]:
		_falling.append([e[0], e[1], e[2], (e[0] as MultiMesh).get_instance_transform(e[1]), axis, t.basis.y, 0.0])
	_breakables.erase(tag)
	set_process(true)
	return true


## The blow tips a post over in about 0.3 s; it springs up a little once and lies still.
func _topple(dt: float) -> void:
	for i: int in range(_falling.size() - 1, -1, -1):
		var f: Array = _falling[i]
		f[6] += dt
		var u: float = minf(f[6] / 0.32, 1.0)
		var turn: float = 1.5 * u * (0.6 + 0.4 * u) - 0.12 * sin(PI * clampf((f[6] - 0.32) / 0.22, 0.0, 1.0))
		var over := Basis(f[4], -turn)
		var was: Transform3D = f[3]
		(f[0] as MultiMesh).set_instance_transform(f[1], Transform3D(over * was.basis, f[2] + over * (was.origin - f[2]) + f[5] * 0.07 * u))
		if f[6] > 0.54:
			_falling.remove_at(i)


func _flush() -> void:
	for key: String in _batches:
		var b: Dictionary = _batches[key]
		var xfs: Array[Transform3D] = b["xf"]
		var cols: Array[Color] = b["col"]
		var variants: Array = _variants(b["kind"])
		var swaps: Array = variants[0]["ends"]
		if not swaps.is_empty() and float(swaps[0]) < 35.0: # short chunks take one variant each, to save draw calls
			variants = [variants[absi(hash(key)) % variants.size()]]
		var nv: int = variants.size()
		for vi: int in nv:
			if vi >= xfs.size():
				break
			var v: Dictionary = variants[vi]
			var origin := Vector3.ZERO
			var n: int = 0
			for i: int in range(vi, xfs.size(), nv):
				origin += xfs[i].origin
				n += 1
			origin /= n
			var buf := PackedFloat32Array()
			buf.resize(n * 20)
			var o: int = 0
			for i: int in range(vi, xfs.size(), nv):
				var t: Transform3D = xfs[i]
				var p: Vector3 = t.origin - origin
				var c: Color = cols[i] if v["tinted"] else Color.WHITE
				var row: Array[float] = [t.basis.x.x, t.basis.y.x, t.basis.z.x, p.x, t.basis.x.y, t.basis.y.y, t.basis.z.y, p.y,
						t.basis.x.z, t.basis.y.z, t.basis.z.z, p.z, c.r, c.g, c.b, 1.0, _rng.randf(), _rng.randf(), 0.0, 0.0]
				for q: int in 20:
					buf[o + q] = row[q]
				o += 20
			var lods: Array = v["lods"]
			var ends: Array = v["ends"]
			var cast: int = int(v["shadow"])
			var start: float = 0.0
			for l: int in lods.size():
				var stop: float = float(ends[l]) if l < ends.size() else float(b["reach"])
				var mi: MultiMeshInstance3D = _multimesh(lods[l], buf, n, origin)
				for i: int in b["tags"]:
					if i % nv == vi:
						_breakables.get_or_add(b["tags"][i], []).append([mi.multimesh, i / nv, xfs[i].origin - origin])
				mi.visibility_range_begin = start
				mi.visibility_range_end = stop
				start = stop
				if lods.size() > 1 or cast < 0:
					mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if lods.size() > 1 and cast >= 0: # one cheap mesh casts for every LOD
				var sh: MultiMeshInstance3D = _multimesh(lods[cast], buf, n, origin)
				sh.visibility_range_end = SHADOW_REACH
				sh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	_batches.clear()


## Every cell of the forest: up to three tree shapes in two detail steps, one set of pictures and one set of shadows.
func _flush_firs() -> void:
	if _firs.is_empty():
		return
	var tint: Array = [Color(0.66, 0.80, 0.78), Color(0.98, 0.95, 0.88)]
	var mats: Array[ShaderMaterial] = []
	for i: int in 5: # near, middle, picture, picture without a near version, shadow
		var m: ShaderMaterial = RoadAssets.shader_material("road_fir" if i < 2 else "road_foliage")
		var id: String = "res://assets/models/plants/" + ("fir_atlas" if i < 2 else "fir_far")
		m.set_shader_parameter("leaf_tex", ResourceLoader.load(id + ".res"))
		m.set_shader_parameter("normal_tex", ResourceLoader.load(id + "_n.res"))
		m.set_shader_parameter("tint_a", tint[0])
		m.set_shader_parameter("tint_b", tint[1])
		mats.append(m)
		if i < 2:
			m.set_shader_parameter("fine", 1.0 - i)
			m.set_shader_parameter("fade_in", FIR_NEAR if i == 1 else Vector2(-2.0, -1.0))
			m.set_shader_parameter("fade_out", FIR_MID if i == 1 else FIR_NEAR)
			_swaying.append(m)
		else:
			m.set_shader_parameter("fade_in", FIR_MID if i == 2 else Vector2(-2.0, -1.0))
			m.set_shader_parameter("upright", float(i < 4))
	var near: Array[Mesh] = []
	var size: Array[float] = []
	for i: int in 10:
		var m: ArrayMesh = ResourceLoader.load("res://assets/models/plants/fir%d_l%d.res" % [i / 2, i % 2]).duplicate() as ArrayMesh
		m.surface_set_material(0, mats[i % 2])
		near.append(m)
		size.append(float(m.get_meta(&"size")))
	var cards: Array[ArrayMesh] = []
	for i: int in 3:
		var sh := SurfaceTool.new()
		sh.begin(Mesh.PRIMITIVE_TRIANGLES)
		for q: int in (2 if i == 2 else 1):
			for c: Vector2 in [Vector2(0, 1), Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 0), Vector2(1, 1)]:
				sh.set_uv(c)
				sh.set_normal(Vector3.UP)
				sh.add_vertex(Vector3(c.x - 0.5, 0.0, 0.0).rotated(Vector3.UP, q * PI * 0.5) * 0.5 + Vector3(0.0, 1.0 - c.y, 0.0))
		sh.set_material(mats[2 + i])
		cards.append(sh.commit())
		cards[i].custom_aabb = AABB(Vector3(-0.3, 0.0, -0.3), Vector3(0.6, 1.0, 0.6))
	for cell: Vector3i in _firs:
		var list: Array = _firs[cell]
		var picks: Array = [absi(hash(cell)) % 4, (absi(hash(cell)) + 1 + absi(hash(cell) / 7) % 3) % 4]
		var far: bool = cell.y > 1
		var origin := Vector3.ZERO
		for e: Array in list:
			origin += (e[1] as Transform3D).origin / list.size()
		var groups: Dictionary[int, PackedFloat32Array] = {}
		var all := PackedFloat32Array()
		var reach: float = 0.0
		var small: float = 9.0
		for i: int in list.size():
			var t: Transform3D = list[i][1]
			var pick: int = 4 if list[i][0] == "young_fir" else int(picks[i % 2])
			if far:
				pick = i % 4
			var k: float = t.basis.y.length()
			var p: Vector3 = t.origin - origin
			reach = maxf(reach, p.length())
			small = minf(small, k)
			var tail: Array[float] = [_rng.randf(), _rng.randf(), pick, k]
			var b: Basis = t.basis
			if not far:
				groups.get_or_add(pick, PackedFloat32Array()).append_array(PackedFloat32Array([b.x.x, b.y.x, b.z.x, p.x, b.x.y, b.y.y, b.z.y, p.y, b.x.z, b.y.z, b.z.z, p.z] + tail))
			b = b * Basis.from_scale(Vector3.ONE * size[pick * 2])
			all.append_array(PackedFloat32Array([b.x.x, b.y.x, b.z.x, p.x, b.x.y, b.y.y, b.z.y, p.y, b.x.z, b.y.z, b.z.z, p.z] + tail))
		for pick: int in groups:
			for l: int in 2:
				var mi: MultiMeshInstance3D = _fir_batch(near[pick * 2 + l], groups[pick], origin)
				mi.visibility_range_begin = maxf(FIR_NEAR.x * clampf(small, 0.4, 1.2) - reach, 0.0) if l == 1 else 0.0
				mi.visibility_range_end = (FIR_NEAR.y if l == 0 else FIR_MID.y) * 1.2 + reach + 4.0
		var pic: MultiMeshInstance3D = _fir_batch(cards[1 if far else 0], all, origin)
		if not far:
			pic.visibility_range_begin = maxf(FIR_MID.x * clampf(small, 0.4, 1.2) - reach - 4.0, 0.0)
			var shade: MultiMeshInstance3D = _fir_batch(cards[2], all, origin)
			shade.visibility_range_end = SHADOW_REACH + reach * 0.5
			shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	_firs.clear()


func _fir_batch(mesh: Mesh, buf: PackedFloat32Array, origin: Vector3) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = buf.size() / 16
	mm.buffer = buf
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.position = origin
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


func _multimesh(mesh: Mesh, buf: PackedFloat32Array, n: int, origin: Vector3) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = n
	mm.buffer = buf
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.position = origin
	add_child(mi)
	return mi


func _single(mesh: Mesh, xf: Transform3D, reach: float = FAR, shadow: bool = true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.transform = xf
	mi.visibility_range_end = reach
	if not shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


## Upright transform at road position (s, x); yaw 0 faces oncoming riders (+Z back down the road).
func _stand(s: float, x: float, yaw: float = 0.0) -> Transform3D:
	var back: Vector3 = _track.sample(s).basis.z
	return Transform3D(Basis(Vector3.UP, atan2(back.x, back.z) + yaw), _track.ground_point(s, x))


func _near_crossing(s: float, r: float) -> bool:
	for c: float in _track.crossings:
		if absf(c - s) < r:
			return true
	return false


# ---------------------------------------------------------------- scattered props

## Places a prop kind along the road. "clump" gathers it into thickets and leaves gaps.
func _scatter(p: Dictionary) -> void:
	var kind: String = p["kind"]
	if _variants(kind).is_empty():
		return
	var d: Array = p["d"]
	var sc: Array = p["scale"]
	var tint: Array = p.get("tint", [Color.WHITE, Color.WHITE])
	var reach: float = float(p.get("range", FAR))
	var clump: float = float(p.get("clump", 0.0))
	var max_slope: float = float(p.get("max_slope", 0.9))
	var sink: float = float(p.get("sink", 0.0))
	var radius: float = float(p.get("radius", 0.0))
	var side: int = int(p.get("side", 0))
	var lean: float = float(p.get("lean", 0.0))
	var faces_road: bool = bool(p.get("faces_road", false))
	var bias: float = float(p.get("bias", 1.0)) # above 1 gathers props towards the road
	var skirt: String = p.get("skirt", "")
	var sea: float = float(_venue.get("sea_level", -1.0e6))
	var low: float = float(p.get("above_sea", 2.6))
	var s0: float = _track.min_s() + 20.0
	var s1: float = _track.max_s() - 20.0
	for i: int in int((s1 - s0) * float(p["per_km"]) / 1000.0):
		var s: float = _rng.randf_range(s0, s1)
		var dd: float = lerpf(float(d[0]), float(d[1]), pow(_rng.randf(), bias))
		var sg: float = float(side) if side != 0 else (1.0 if _rng.randf() < 0.5 else -1.0)
		if dd < 60.0 and _near_crossing(s, 12.0):
			continue
		if dd < 1.0 and _track.has_guardrail(s, int(sg)):
			continue
		var x: float = sg * (_edge + dd)
		var gp: Vector3 = _track.ground_point(s, x)
		if gp.y < sea + low:
			continue
		var thick: float = 0.0
		if clump > 0.0:
			thick = _clump.get_noise_2d(gp.x * 0.035, gp.z * 0.035) + _clump.get_noise_2d(gp.x * 0.15, gp.z * 0.15) * 0.4
			if thick * clump < _rng.randf_range(-0.28, 0.16):
				continue
		var up: Vector3 = (_track.ground_point(s, x + 1.0) - gp).cross(_track.ground_point(s + 2.0, x) - gp).normalized()
		if up.y < 0.0:
			up = -up
		if 1.0 - up.y > max_slope * 0.5:
			continue
		var k: float = lerpf(float(sc[0]), float(sc[1]), pow(_rng.randf(), float(p.get("small", 1.0))))
		var b := Basis(Vector3.UP, _rng.randf() * TAU)
		if faces_road:
			b = _stand(s, x, -sg * PI * 0.5 + _rng.randf_range(-0.2, 0.2)).basis
		b = b * Basis.from_scale(Vector3(k * _rng.randf_range(0.92, 1.1), k * _rng.randf_range(0.86, 1.14), k * _rng.randf_range(0.92, 1.1)))
		if lean > 0.0:
			b = Basis(Quaternion(Vector3.UP, Vector3.UP.lerp(up, lean).normalized())) * b
		_put(kind, s, Transform3D(b, gp - Vector3.UP * sink * k), (tint[0] as Color).lerp(tint[1] as Color, _rng.randf()), reach)
		if radius > 0.0 and bool(p.get("breakable", false)):
			_tag_last(s, x)
		if skirt != "" and k > (float(sc[0]) + float(sc[1])) * 0.5: # smaller growth seats big shrubs in the ground
			for q: int in 2:
				var ss: float = s + _rng.randf_range(-1.6, 1.6)
				var sx: float = sg * (_edge + maxf(dd + _rng.randf_range(-1.6, 1.6), 0.9))
				_put(skirt, ss, Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * _rng.randf_range(0.9, 1.6)), _track.ground_point(ss, sx)), Color.WHITE, 150.0)
		# stones a wheel can roll over are not obstacles
		if radius > 0.0 and dd - radius * k < SOLID_REACH and (kind != "rock" or k > 0.35):
			_track.add_obstacle(s, x, radius * k, kind, bool(p.get("breakable", false)))


## Runs of pieces end to end (fences, barriers, cliff faces): "line" = [piece length, run length min, max, gap min, max].
func _line_up(p: Dictionary) -> void:
	var kind: String = p["kind"]
	if _variants(kind).is_empty():
		return
	var l: Array = p["line"]
	var d: Array = p["d"]
	var sc: Array = p["scale"]
	var tint: Array = p.get("tint", [Color.WHITE, Color.WHITE])
	var walls_only: bool = bool(p.get("walls_only", false))
	for sg: float in ([-1.0, 1.0] if int(p.get("side", 0)) == 0 else [float(p["side"])]):
		var s: float = _track.min_s() + 30.0 + _rng.randf() * float(l[4])
		while s < _track.max_s() - 40.0:
			var stop: float = s + _rng.randf_range(l[1], l[2])
			var dd: float = _rng.randf_range(d[0], d[1])
			while s < minf(stop, _track.max_s() - 40.0):
				var k: float = _rng.randf_range(sc[0], sc[1])
				var step: float = float(l[0]) * k
				var at: float = dd + _rng.randf_range(-1.0, 1.0) * float(p.get("wander", 0.0))
				var x: float = sg * (_edge + at)
				if not _near_crossing(s, 14.0) and (not walls_only or not _track.is_drop(s, int(sg))):
					var a: Vector3 = _track.ground_point(s - step * 0.5, x)
					var b: Vector3 = _track.ground_point(s + step * 0.5, x)
					var xf: Transform3D = _stand(s, x, -sg * PI * 0.5 + _rng.randf_range(-1.0, 1.0) * float(p.get("twist", 0.0)))
					if walls_only:
						xf.origin.y = _track.ground_point(s, sg * (_edge + 1.0)).y - float(p.get("sink", 0.0)) * k
					else: # follow the grade between posts
						var along: Vector3 = (b - a).normalized() * signf((b - a).dot(xf.basis.x))
						xf.basis = Basis(along, Vector3.UP, along.cross(Vector3.UP).normalized())
						xf.origin.y -= float(p.get("sink", 0.0))
					var hgt: float = _rng.randf_range(0.8, 1.25) if walls_only else 1.0
					xf.basis = xf.basis * Basis.from_scale(Vector3(k, k * hgt, k))
					_put(kind, s, xf, (tint[0] as Color).lerp(tint[1] as Color, _rng.randf()), float(p.get("range", FAR)))
					if p.has("radius") and at - float(p["radius"]) < SOLID_REACH:
						_track.add_obstacle(s, x, float(p["radius"]) * k, kind, bool(p.get("breakable", false)))
				s += step
			s += _rng.randf_range(l[3], l[4])


# ---------------------------------------------------------------- grass

## Grass is a pool of patches around the camera. Each looks up the terrain on the GPU (see road_grass.gdshader).
func _build_grass() -> void:
	var g: Dictionary = (_venue["grass"] as Dictionary).merged(TURF.get(String(_venue["id"]), {}), true)
	var mat: ShaderMaterial = RoadAssets.shader_material("road_grass")
	_swaying.append(mat)
	for key: String in g:
		mat.set_shader_parameter(key, g[key])
	var rows: int = int((_track.max_s() - _track.min_s()) / 4.0)
	var data := PackedFloat32Array()
	data.resize(rows * GRASS_COLS * 2 * 4)
	var o: int = 0
	for r: int in rows:
		var s: float = _track.min_s() + r * 4.0
		for side: float in [-1.0, 1.0]:
			for c: int in GRASS_COLS:
				var p: Vector3 = _track.ground_point(s, side * (_edge + c))
				data[o] = p.x
				data[o + 1] = p.y
				data[o + 2] = p.z
				o += 4
	var img := Image.create_from_data(GRASS_COLS * 2, rows, false, Image.FORMAT_RGBAF, data.to_byte_array())
	mat.set_shader_parameter("ground_map", ImageTexture.create_from_image(img))
	mat.set_shader_parameter("map_s0", _track.min_s())
	mat.set_shader_parameter("sea_level", float(_venue.get("sea_level", -10000.0)))
	var tufts: Array[ArrayMesh] = []
	for l: int in 3:
		var m: ArrayMesh = _tuft([14, 8, 5][l], [0.0100, 0.0170, 0.032][l], [2, 1, 1][l], 70)
		m.surface_set_material(0, mat)
		tufts.append(m)
	var reach: float = float(g.get("reach", 26.0))
	for ring: Array in [[-0.9, minf(9.0, reach), 1100], [9.0, reach, 560]]:
		var layouts: Array = []
		if float(ring[1]) > float(ring[0]) + 1.0:
			for v: int in 3:
				var buf := PackedFloat32Array()
				var rg := RandomNumberGenerator.new()
				rg.seed = 500 + v
				for i: int in int(ring[2]):
					var a: float = rg.randf() * TAU
					var k: float = rg.randf_range(0.6, 1.25)
					var h: float = k * rg.randf_range(0.8, 1.3)
					buf.append_array(PackedFloat32Array([cos(a) * k, 0.0, sin(a) * k, 0.0, 0.0, h, 0.0, 0.0, -sin(a) * k, 0.0, cos(a) * k, 0.0,
							rg.randf_range(ring[0], ring[1]), rg.randf() * GRASS_STEP, rg.randf(), rg.randf()]))
				var set: Array[MultiMesh] = []
				for l: int in 3:
					var mm := MultiMesh.new()
					mm.transform_format = MultiMesh.TRANSFORM_3D
					mm.use_custom_data = true
					mm.mesh = tufts[l]
					mm.instance_count = int(ring[2])
					mm.buffer = buf
					set.append(mm)
				layouts.append(set)
			_grass_layouts.append(layouts)
	for i: int in (GRASS_BEHIND + GRASS_AHEAD + 1) * 2 * _grass_layouts.size():
		var mi := MultiMeshInstance3D.new()
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.custom_aabb = AABB(Vector3(-34, -14, -34), Vector3(68, 32, 68))
		add_child(mi)
		_grass_nodes.append(mi)
	set_process(true)


## A tuft of curved blades. Fewer, wider blades for the far versions keep the same cover.
func _tuft(blades: int, width: float, segs: int, sd: int) -> ArrayMesh:
	var r := RandomNumberGenerator.new()
	r.seed = sd
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n: int = 0
	for b: int in blades:
		var a: float = r.randf() * TAU
		var root: Vector3 = Vector3(cos(a), 0.0, sin(a)) * sqrt(r.randf()) * 0.19
		var dir: Vector3 = Vector3(cos(a + r.randf_range(-0.9, 0.9)), 0.0, sin(a + r.randf_range(-0.9, 0.9))).normalized()
		var side: Vector3 = Vector3(-dir.z, 0.0, dir.x).rotated(Vector3.UP, r.randf_range(-0.7, 0.7))
		var hgt: float = r.randf_range(0.14, 0.42)
		var arc: float = r.randf_range(0.10, 0.75) * hgt
		var g: float = r.randf()
		var dead: float = r.randf()
		var wd: float = width * r.randf_range(0.7, 1.3)
		for i: int in segs + 1:
			var u: float = float(i) / segs
			var p: Vector3 = root + Vector3.UP * hgt * (u - 0.25 * u * u * arc / hgt) + dir * arc * u * u
			for e: float in [-1.0, 1.0]:
				st.set_normal((dir * -1.0 + Vector3.UP * (0.3 + u)).normalized())
				st.set_color(Color(u, g, dead))
				st.add_vertex(p + side * wd * 0.5 * e * (1.0 - u * 0.92))
			if i > 0:
				for q: int in [-2, -1, 0, -1, 1, 0]:
					st.add_index(n + i * 2 + q)
		n += (segs + 1) * 2
	return st.commit()


func _process(dt: float) -> void:
	_clock = fposmod(_clock + dt, 3600.0)
	for m: ShaderMaterial in _swaying:
		m.set_shader_parameter(&"clock", _clock)
	if not _falling.is_empty():
		_topple(dt)
	if _grass_nodes.is_empty():
		set_process(not _swaying.is_empty() or not _falling.is_empty())
		return
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null:
		return
	var here: int = int(floorf(_track.nearest_s(cam.global_position) / GRASS_STEP))
	if here == _grass_at:
		return
	_grass_at = here
	var span: int = GRASS_BEHIND + GRASS_AHEAD + 1
	for k: int in range(here - GRASS_BEHIND, here + GRASS_AHEAD + 1):
		var lod: int = 0 if k >= here and k <= here + 1 else (1 if k <= here + 3 else 2)
		var s: float = k * GRASS_STEP
		for ring: int in _grass_layouts.size():
			for e: int in 2:
				var side: float = -1.0 if e == 0 else 1.0
				var mi: MultiMeshInstance3D = _grass_nodes[(posmod(k, span) * 2 + e) * _grass_layouts.size() + ring]
				mi.multimesh = _grass_layouts[ring][posmod(k * 7 + e * 5, 3)][mini(lod + ring, 2)]
				mi.position = _track.ground_point(s + GRASS_STEP * 0.5, side * (_edge + 12.0))
				mi.set_instance_shader_parameter(&"place", Vector2(s, side))
				mi.visible = s > _track.min_s() + 4.0 and s < _track.max_s() - 20.0


# ---------------------------------------------------------------- road furniture

func _marker_posts() -> void:
	var kind: String = "bollard" if String(_venue["terrain"]) == "city" else "marker_post"
	var s: float = -300.0
	while s < _track.length + 600.0:
		for sg: float in [-1.0, 1.0]:
			if _near_crossing(s, 11.0) or _track.has_guardrail(s, int(sg)):
				continue
			var x: float = sg * (_edge + 0.3)
			_put(kind, s, _stand(s, x, _rng.randf_range(-0.12, 0.12)), Color.WHITE, 420.0)
			_track.add_obstacle(s, x, 0.08, kind, true)
			_tag_last(s, x)
		s += POST_EVERY


## W-beam rail: pressed section with laps every 4 m on timber posts with block-outs, slightly out of true.
func _guardrails() -> void:
	if not bool(_venue.get("guardrail", false)):
		return
	var steel: ShaderMaterial = RoadAssets.shader_material("road_steel")
	var post: Mesh = _post_mesh()
	var x0: float = _edge + 0.42
	for sg: float in [-1.0, 1.0]:
		var s: float = _track.min_s() + 8.0
		while s < _track.max_s() - 70.0:
			var o: Vector3 = _track.sample(s + 32.0).origin
			var sh := Shape.new()
			var uv := PackedVector2Array()
			var posts: Array[Transform3D] = []
			var last: Array[Vector3] = []
			var ln: Array[Vector3] = []
			for r: int in 33:
				var ss: float = s + r * 2.0
				if not (_track.has_guardrail(ss, int(sg)) and _track.has_guardrail(ss + 2.0, int(sg))):
					last = []
					continue
				var t: Transform3D = _track.sample(ss)
				var g: Vector3 = _track.ground_point(ss, sg * x0)
				var right: Vector3 = t.basis.x * sg
				var sag: float = _clump.get_noise_1d(ss * 0.35) * 0.035
				var push: float = _clump.get_noise_1d(ss * 0.21 + 50.0) * 0.05
				var pts: Array[Vector3] = []
				var ns: Array[Vector3] = []
				for i: int in 13:
					var u: float = i / 12.0
					var depth: float = 0.041 - 0.041 * cos(u * TAU * 2.0)
					var slope: float = 0.041 * TAU * 2.0 / 0.312 * sin(u * TAU * 2.0)
					pts.append(g - right * (depth + 0.12 + push) + Vector3.UP * (0.43 + sag + 0.312 * u) - o)
					ns.append((-right - Vector3.UP * slope).normalized())
				if not last.is_empty():
					for i: int in 12:
						for q: Array in [[last[i], ln[i], ss - 2.0, i], [pts[i + 1], ns[i + 1], ss, i + 1], [last[i + 1], ln[i + 1], ss - 2.0, i + 1],
								[last[i], ln[i], ss - 2.0, i], [pts[i], ns[i], ss, i], [pts[i + 1], ns[i + 1], ss, i + 1]]:
							sh.v.append(q[0])
							sh.n.append(q[1])
							sh.c.append(Color(0.0, lerpf(1.0, 0.55, 0.5 - 0.5 * cos(int(q[3]) / 12.0 * TAU * 2.0)), 0.0))
							uv.append(Vector2(q[2], 0.312 * int(q[3]) / 12.0))
				last = pts
				ln = ns
				if r < 32:
					var b := Basis(Vector3.UP, atan2(t.basis.z.x, t.basis.z.z) + (PI if sg < 0.0 else 0.0)).rotated(t.basis.z.normalized(), _rng.randf_range(-0.03, 0.03))
					posts.append(Transform3D(b, _track.ground_point(ss, sg * (x0 + 0.13)) + Vector3.UP * _rng.randf_range(-0.04, 0.03)))
			if not sh.v.is_empty():
				var a: Array = []
				a.resize(Mesh.ARRAY_MAX)
				a[Mesh.ARRAY_VERTEX] = sh.v
				a[Mesh.ARRAY_NORMAL] = sh.n
				a[Mesh.ARRAY_COLOR] = sh.c
				a[Mesh.ARRAY_TEX_UV] = uv
				var m := ArrayMesh.new()
				m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
				m.surface_set_material(0, steel)
				_single(m, Transform3D(Basis.IDENTITY, o), 900.0)
			_posts(post, posts, 420.0)
			s += 64.0


func _posts(mesh: Mesh, xfs: Array[Transform3D], reach: float) -> void:
	if xfs.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xfs.size()
	var o: Vector3 = xfs[0].origin
	for i: int in xfs.size():
		mm.set_instance_transform(i, Transform3D(xfs[i].basis, xfs[i].origin - o))
	if RoadFingerprint.on:
		mm.set_meta(&"placed", xfs)
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.position = o
	mi.visibility_range_end = reach
	add_child(mi)


## Weathered timber post and block-out with chamfered edges. Local +X points away from the road.
func _post_mesh() -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for b: Array in [[Vector3(0.075, 0.55, 0.095), Vector3(0.0, 0.29, 0.0)], [Vector3(0.075, 0.18, 0.075), Vector3(-0.15, 0.59, 0.0)]]:
		var h: Vector3 = b[0]
		var ring: Array[Vector2] = []
		const R := 0.012
		for q: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(-1, -1), Vector2(1, -1)]:
			var e0 := Vector2(q.x * h.x, q.y * (h.z - R))
			var e1 := Vector2(q.x * (h.x - R), q.y * h.z)
			ring.append_array([e0, e1] if q.x * q.y > 0.0 else [e1, e0])
		for i: int in 8:
			var p: Vector2 = ring[i]
			var q: Vector2 = ring[(i + 1) % 8]
			var nrm := Vector3(q.y - p.y, 0.0, p.x - q.x).normalized()
			var c: Vector3 = b[1]
			for v: Array in [[p, -1.0], [q, 1.0], [q, -1.0], [p, -1.0], [p, 1.0], [q, 1.0]]:
				st.set_normal(nrm)
				st.set_uv(Vector2((v[0] as Vector2).x + (v[0] as Vector2).y, float(v[1]) * h.y))
				st.add_vertex(c + Vector3((v[0] as Vector2).x, float(v[1]) * h.y, (v[0] as Vector2).y))
			for v: Vector2 in [Vector2.ZERO, q, p]:
				st.set_normal(Vector3.UP)
				st.set_uv(v * 2.0)
				st.add_vertex(c + Vector3(v.x, h.y, v.y))
	st.generate_tangents()
	var m := StandardMaterial3D.new()
	m.albedo_texture = RoadAssets.cached("branch")
	m.albedo_color = Color(1.35, 1.25, 1.12) if m.albedo_texture != null else Color(0.34, 0.28, 0.22)
	m.normal_texture = RoadAssets.cached("branch_n")
	m.normal_enabled = m.normal_texture != null
	m.roughness = 0.95
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.uv1_triplanar = true
	m.uv1_scale = Vector3(1.6, 0.5, 1.6)
	st.set_material(m)
	return st.commit()


## Chevron boards on the outside of bends.
func _bend_signs() -> void:
	var s: float = 100.0
	while s < _track.length + 300.0:
		var k: float = _track.curvature(s)
		if absf(k) > 1.0 / 190.0 and not _near_crossing(s, 14.0):
			var sg: float = -signf(k)
			var x: float = sg * (_edge + 1.1)
			_put("chevron" if k > 0.0 else "chevron_left", s, _stand(s, x, sg * -0.35), Color.WHITE, 420.0)
			_track.add_obstacle(s, x, 0.1, "chevron", true)
			_tag_last(s, x)
			s += 16.0
		else:
			s += 4.0


## Timber power line with cross-arms, transformers and sagging conductors.
func _utility_poles() -> void:
	var p: Dictionary = _venue["poles"]
	var wood: ShaderMaterial = RoadAssets.scan_material("pole", Color(1.0, 0.96, 0.9), 0.6, 1.0, 0.0, -1000.0)
	var bits: ShaderMaterial = RoadAssets.scan_material("polebits", Color.WHITE, 0.8, 1.0, 0.0, -1000.0)
	var meshes: Array[Mesh] = []
	for id: String in ["pole2", "pole3", "pole1"]:
		var src: ArrayMesh = RoadAssets.model(id) as ArrayMesh
		if src == null:
			push_warning("Scenery: no power pole model, leaving the line out")
			return
		var m: ArrayMesh = src.duplicate() as ArrayMesh
		for q: int in m.get_surface_count():
			m.surface_set_material(q, bits if m.surface_get_name(q).contains("pieces") else wood)
		meshes.append(m)
	var wire: ShaderMaterial = RoadAssets.shader_material("road_wire")
	var x: float = float(p["side"]) * (_edge + float(p["d"]))
	var s: float = _track.min_s() + 20.0
	var last := Transform3D.IDENTITY
	var i: int = 0
	while s < _track.max_s() - 20.0:
		var t: Transform3D = _track.sample(s)
		var b := Basis(Vector3.UP, atan2(t.basis.z.x, t.basis.z.z))
		b = b.rotated(b.z, _rng.randf_range(-0.035, 0.035)).rotated(b.x, _rng.randf_range(-0.025, 0.025))
		var xf := Transform3D(b.scaled_local(Vector3.ONE * 1.42), _track.ground_point(s, x) - Vector3.UP * 0.5)
		_single(meshes[[0, 0, 1, 0, 2][i % 5]], xf, FAR)
		_track.add_obstacle(s, x, 0.2, "utility_pole", false)
		if i > 0:
			_single(_wires(last, xf, wire), Transform3D(Basis.IDENTITY, last.origin), 480.0, false)
		last = xf
		i += 1
		s += float(p["every"])


func _wires(from: Transform3D, to: Transform3D, mat: Material) -> ArrayMesh:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	for a: Vector3 in [Vector3(-0.48, 6.0, 0.0), Vector3(-0.16, 6.0, 0.0), Vector3(0.16, 6.0, 0.0), Vector3(0.48, 6.0, 0.0),
			Vector3(-0.24, 4.95, 0.0), Vector3(0.24, 4.95, 0.0), Vector3(0.07, 3.95, 0.0)]:
		var p0: Vector3 = from * a - from.origin
		var p1: Vector3 = to * a - from.origin
		var sag: float = 0.75 + (6.0 - a.y) * 0.18 + _rng.randf() * 0.22
		var first: int = v.size()
		for q: int in 13:
			var u: float = q / 12.0
			for e: float in [-1.0, 1.0]:
				v.append(p0.lerp(p1, u) - Vector3.UP * sag * 4.0 * u * (1.0 - u))
				n.append((p1 - p0).normalized())
				uv.append(Vector2(e, u))
			if q > 0:
				var c: int = first + q * 2
				idx.append_array(PackedInt32Array([c - 2, c - 1, c, c - 1, c + 1, c]))
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	m.surface_set_material(0, mat)
	return m


func _lamps() -> void:
	var every: float = float(_venue["lamps"]["every"])
	var k: int = int(ceilf((_track.min_s() + 5.0) / every))
	while k * every < _track.max_s() - 5.0:
		var s: float = k * every
		var sg: float = lamp_side(k)
		var x: float = sg * (_edge + 0.25)
		_put("lamp", s, _stand(s, x, 0.0 if sg > 0.0 else PI), Color.WHITE, 1100.0)
		_track.add_obstacle(s, x, 0.14, "lamp", false)
		k += 1


func _label(parent: Node3D, text: String, pos: Vector3, height: float, max_w: float, ink: Color, reach: float) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font = _font
	l.font_size = 128
	l.outline_size = 0
	var w: float = _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 128).x
	l.pixel_size = minf(height / 128.0, max_w / maxf(w, 1.0))
	l.modulate = ink
	l.shaded = not bool(_venue["night"])
	l.double_sided = false
	l.alpha_cut = Label3D.ALPHA_CUT_OPAQUE_PREPASS
	l.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	l.position = pos
	l.visibility_range_end = reach
	l.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(l)
	return l


## Lattice gantry over the road with a sign board. Legs are solid.
func _gantry(s: float, text: String, finish: bool) -> void:
	var sh := Shape.new()
	var steel := Color(0.42, 0.43, 0.44)
	var half: float = _edge + 1.3
	for sg: float in [-1.0, 1.0]:
		sh.truss(Vector3(sg * half, -0.6, 0), Vector3(sg * half, 7.4, 0), 0.6, 8, 0.07, steel, Vector3.RIGHT)
		sh.box(Vector3(sg * half, -0.1, 0), Vector3(1.3, 0.6, 1.3), Color(0.50, 0.49, 0.47))
		_track.add_obstacle(s, sg * half, 0.6, "gantry", false)
	sh.truss(Vector3(-half, 7.0, 0), Vector3(half, 7.0, 0), 0.7, 20, 0.07, steel, Vector3.UP)
	var bw: float = 9.6
	var lit: float = 0.4 if bool(_venue["night"]) else 0.0
	sh.box(Vector3(0, 6.9, 0.48), Vector3(bw, 1.9, 0.08), Color(0.13, 0.13, 0.14), lit)
	if finish:
		for r: int in 2:
			for i: int in 24:
				if (i + r) % 2 == 0:
					for y: float in [7.65, 6.05]:
						sh.box(Vector3(-bw * 0.5 + (i + 0.5) * bw / 24.0, y + r * 0.2 - 0.1, 0.53), Vector3(bw / 24.0, 0.2, 0.02), Color(0.86, 0.85, 0.82), lit)
	else:
		for y: float in [7.70, 6.10]:
			sh.box(Vector3(0, y, 0.53), Vector3(bw, 0.10, 0.02), Color(0.72, 0.44, 0.20), lit)
	var mi: MeshInstance3D = _single(sh.mesh(_prop_mat), _track.sample(s), 1200.0)
	_label(mi, text, Vector3(0, 6.88, 0.56), 1.05, bw - 1.0, Color(0.90, 0.88, 0.82), 700.0)


# ---------------------------------------------------------------- structures over the road

func _overheads() -> void:
	var s: float = 420.0
	var i: int = 0
	while s < _track.length - 200.0:
		var tries: int = 0
		while tries < 20 and (_near_crossing(s, 45.0) or absf(_track.curvature(s)) > 0.004):
			s += 15.0
			tries += 1
		_overhead(_venue["overhead"], s, i)
		i += 1
		s += _rng.randf_range(float(_venue["overhead_every"][0]), float(_venue["overhead_every"][1]))


func _overhead(kind: String, s: float, i: int) -> void:
	var sh := Shape.new()
	var half: float = _edge + 2.6
	var frame: Transform3D = _track.sample(s)
	var steel := Color(0.43, 0.44, 0.45)
	var label: String = ""
	match kind:
		"sign_gantry":
			for sg: float in [-1.0, 1.0]:
				sh.tube(Vector3(sg * half, -1.0, 0), Vector3(sg * half, 7.6, 0), 0.20, 0.16, 12, steel, 0.6)
			for y: float in [6.6, 7.5]:
				sh.tube(Vector3(-half, y, 0), Vector3(half, y, 0), 0.09, 0.09, 10, steel, 0.6)
			for k: int in 13:
				var x: float = lerpf(-half, half, k / 12.0)
				sh.beam(Vector3(x, 6.6, 0), Vector3(x, 7.5, 0), 0.06, steel, 0.6)
			sh.box(Vector3(2.6, 6.95, 0.2), Vector3(5.4, 1.9, 0.06), Color(0.72, 0.72, 0.70))
			sh.box(Vector3(2.6, 6.95, 0.235), Vector3(5.2, 1.7, 0.02), Color(0.20, 0.31, 0.38))
			label = String(_venue["signs"][i % (_venue["signs"] as Array).size()])
		"timber_bridge":
			_timber_bridge(sh, half)
		"pipe_bridge":
			var rust := Color(0.40, 0.33, 0.29)
			for sg: float in [-1.0, 1.0]:
				sh.truss(Vector3(sg * half, -0.3, 0), Vector3(sg * half, 6.8, 0), 1.0, 6, 0.10, steel, Vector3.RIGHT)
			sh.truss(Vector3(-half - 9.0, 7.4, 0), Vector3(half + 9.0, 7.4, 0), 1.5, 22, 0.10, steel, Vector3.UP)
			var paint: Array[Color] = [rust, Color(0.46, 0.47, 0.46), rust.darkened(0.2)]
			for k: int in 3:
				sh.tube(Vector3(-half - 9.0, 8.4, -0.6 + k * 0.6), Vector3(half + 9.0, 8.4, -0.6 + k * 0.6), 0.24, 0.24, 12, paint[k], 0.2)
			for x: float in [-4.5, 0.0, 4.5]:
				sh.box(Vector3(x, 6.45, 0.85), Vector3(0.5, 0.10, 0.16), Color(1.0, 0.30, 0.14), 4.0)
	for sg: float in [-1.0, 1.0]:
		_track.add_obstacle(s, sg * half, 0.4, kind, false)
	var mi: MeshInstance3D = _single(sh.mesh(_prop_mat), frame, 1000.0)
	if label != "":
		_label(mi, label, Vector3(2.6, 6.95, 0.26), 0.62, 4.6, Color(0.88, 0.89, 0.88), 450.0)


func _timber_bridge(sh: Shape, half: float) -> void:
	var wood := Color(0.42, 0.35, 0.29)
	var end: float = half + 6.0
	for sg: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			sh.tube(Vector3(sg * (half + 0.7), -2.0, z * 1.2), Vector3(sg * half, 6.2, z), 0.22, 0.19, 9, wood)
			sh.beam(Vector3(sg * half, 3.8, z), Vector3(sg * (half - 2.0), 6.1, z), 0.18, wood)
		sh.beam(Vector3(sg * (half + 0.5), 1.0, -1.1), Vector3(sg * half, 5.6, 1.0), 0.16, wood)
		sh.beam(Vector3(sg * (half + 0.5), 1.0, 1.1), Vector3(sg * half, 5.6, -1.0), 0.16, wood)
	for z: float in [-0.9, 0.9]:
		sh.tube(Vector3(-end, 6.3, z), Vector3(end, 6.3, z), 0.25, 0.25, 9, wood)
	for k: int in int(end * 2.0 / 0.32):
		sh.box(Vector3(-end + 0.16 + k * 0.32, 6.62, 0), Vector3(0.28, 0.09, 2.5), wood.lightened(_rng.randf_range(0.0, 0.12)))
	for z: float in [-1.15, 1.15]:
		sh.beam(Vector3(-end, 7.7, z), Vector3(end, 7.7, z), 0.12, wood)
		sh.beam(Vector3(-end, 7.2, z), Vector3(end, 7.2, z), 0.08, wood)
		for k: int in 12:
			var x: float = lerpf(-end, end, k / 11.0)
			sh.beam(Vector3(x, 6.5, z), Vector3(x, 7.75, z), 0.12, wood)


func _billboards() -> void:
	var n: int = int(_track.length * float(_venue["billboards_per_km"]) / 1000.0)
	var night: bool = bool(_venue["night"])
	var gorge: bool = String(_venue["terrain"]) == "gorge"
	var first: int = _rng.randi_range(0, ADS.size() - 1)
	for i: int in n:
		var s: float = lerpf(170.0, _track.length - 120.0, (i + _rng.randf_range(0.25, 0.75)) / n)
		var sg: float = 1.0 if i % 2 == 0 else -1.0
		var tries: int = 0
		while tries < 12 and ((gorge and not _track.is_drop(s, int(sg))) or _near_crossing(s, 16.0)):
			sg = -sg
			s += 9.0
			tries += 1
		var ad: Array = ADS[(first + i) % ADS.size()]
		var x: float = sg * (_edge + (2.0 if night else (4.2 if gorge else 6.5)))
		var sh := Shape.new()
		var bg: Color = ad[2]
		var ink: Color = ad[3]
		var frame := Color(0.36, 0.34, 0.32)
		var glow: float = 0.3 if night else 0.0
		var base: float = 5.4 if night else (3.6 if gorge else 2.6)
		for px: float in ([0.0] if night else [-2.6, 0.0, 2.6]):
			sh.box(Vector3(px, base * 0.5 - 0.5, -0.2), Vector3(0.22, base + 7.0, 0.22), frame)
		sh.box(Vector3(0, base + 1.55, 0), Vector3(7.3, 3.3, 0.14), frame)
		sh.box(Vector3(0, base + 1.55, 0.08), Vector3(7.0, 3.0, 0.04), bg, glow)
		sh.box(Vector3(0, base + 0.42, 0.105), Vector3(6.7, 0.07, 0.01), ink, glow)
		sh.box(Vector3(0, base - 0.18, 0.45), Vector3(7.2, 0.05, 0.6), frame)
		if night:
			for px: float in [-2.2, 0.0, 2.2]:
				sh.beam(Vector3(px, base - 0.15, 0.2), Vector3(px, base - 0.05, 1.0), 0.05, frame)
				sh.box(Vector3(px, base, 1.0), Vector3(0.45, 0.12, 0.16), Color(1.0, 0.94, 0.80), 3.0)
		var mi: MeshInstance3D = _single(sh.mesh(_prop_mat), _stand(s, x, -sg * 0.28), FAR)
		_label(mi, String(ad[0]), Vector3(0, base + 1.95, 0.12), 1.05, 6.4, ink.darkened(0.25) if night else ink, 500.0)
		_label(mi, String(ad[1]), Vector3(0, base + 0.88, 0.12), 0.46, 6.2, ink.darkened(0.25) if night else ink, 260.0)
		_track.add_obstacle(s, x, 0.4, "billboard", false)


# ---------------------------------------------------------------- the city

func _facade(id: String, src: BaseMaterial3D, surface: String, front: float, gap: float) -> ShaderMaterial:
	var m: ShaderMaterial = RoadAssets.shader_material("road_facade")
	if src.albedo_texture != null:
		m.set_shader_parameter("albedo_tex", src.albedo_texture)
	if src.normal_texture != null:
		m.set_shader_parameter("normal_tex", src.normal_texture)
	if src.roughness_texture != null:
		m.set_shader_parameter("rough_tex", src.roughness_texture)
	m.set_shader_parameter("base", src.albedo_color)
	m.set_shader_parameter("tinted", 1.0 if surface.contains("plaster") else (0.7 if surface.contains("trim_01") else (0.6 if id == "warehouse" else 0.0)))
	m.set_shader_parameter("flat_tex", _town_tex("shop_flats"))
	m.set_shader_parameter("glass", 1.0 if surface.contains("glass") else 0.0)
	m.set_shader_parameter("front", front)
	m.set_shader_parameter("noise_tex", RoadAssets.noise_rgb())
	return _lamp_lit(m, gap)


func _lamp_lit(m: ShaderMaterial, gap: float) -> ShaderMaterial:
	var l: Dictionary = _venue["lamps"]
	m.set_shader_parameter("gap", gap)
	m.set_shader_parameter("lamp_every", float(l["every"]))
	m.set_shader_parameter("lamp_x", _edge)
	m.set_shader_parameter("lamp_col", l["color"])
	m.set_shader_parameter("lamp_energy", float(l["energy"]))
	return m


## Pictures made by tools/modeling/shop_rooms.py; the rooms are stacks with one layer per trade.
func _town_tex(id: String) -> Texture:
	var r: Resource = load("res://assets/textures/road/%s.res" % id)
	if r is Texture:
		return r
	if not _town.has(id):
		var layers: Array[Image] = []
		layers.assign(r.get_meta("layers"))
		var t := Texture2DArray.new()
		t.create_from_images(layers)
		_town[id] = t
	return _town[id]


## The rows of shops of shopfront.gd, one mesh per layout, with their materials.
func _shop_rows(gap: float) -> Array[ArrayMesh]:
	var solid: ShaderMaterial = _lamp_lit(RoadAssets.shader_material("road_shop"), gap)
	var glass: ShaderMaterial = _lamp_lit(RoadAssets.shader_material("road_shop_glass"), gap)
	for m: ShaderMaterial in [solid, glass]:
		m.set_shader_parameter("noise_tex", RoadAssets.noise_rgb())
	solid.set_shader_parameter("sign_tex", _town_tex("shop_signs"))
	for t: String in ["room", "show", "flat"]:
		glass.set_shader_parameter(t + "_tex", _town_tex("shop_%ss" % t))
	var rows: Array[ArrayMesh] = []
	for i: int in Shopfront.ROWS.size():
		rows.append(Shopfront.row(i, solid, glass))
	for kind: String in Shopfront.THINGS:
		rows.append(Shopfront.thing(kind, solid))
	return rows


## Who trades in the three shops of a row, as one digit each: 0 to 7 open, 8 shuttered, 9 dark for the night.
func _trades(rg: RandomNumberGenerator, last: Array[int]) -> int:
	var out: int = 0
	for i: int in 3:
		var t: int = rg.randi() % 8
		while t in last:
			t = (t + 1) % 8
		last.append(t)
		if last.size() > 5: # no trade twice within sight
			last.pop_front()
		var r: float = rg.randf()
		out += [1, 10, 100][i] * (8 if r < 0.17 else (9 if r < 0.30 else t))
	return out


## Light on the pavement before open shops, and what the trade puts outside.
func _shop_life(shops: Array, meshes: Array[ArrayMesh], rg: RandomNumberGenerator) -> void:
	var spill: ShaderMaterial = RoadAssets.shader_material("road_spill")
	spill.set_shader_parameter("noise_tex", RoadAssets.noise())
	var card := PlaneMesh.new()
	card.size = Vector2(6.6, 4.0)
	card.center_offset = Vector3(0, 0, 2.0)
	card.material = spill
	var cool: Array[int] = [1, 3, 5]
	var usual: Array[Array] = [[0, 0, 2], [1, 1, 3], [0, 2, 3], [6, 3], [2, 6, 7], [4, 4, 7], [2, 3], [6, 2, 7]]
	var lots: Dictionary[String, Array] = {}
	for e: Array in shops:
		for i: int in 3:
			var digit: int = int(int((e[2] as Color).a) / [1, 10, 100][i]) % 10
			var at: Transform3D = (e[0] as Transform3D).translated_local(Vector3((i - 1) * Shopfront.UNIT, 0.0, 0.0))
			var sg: float = (e[2] as Color).g
			var here: float = float(e[3]) - sg * (i - 1) * Shopfront.UNIT
			var foot: float = _track.ground_point(here, sg * (_edge + 4.2)).y
			var kerb: float = _track.ground_point(here, sg * (_edge + 0.7)).y
			at.origin.y = foot # tables and light lie on the pavement, which falls towards the road
			at.basis.z += Vector3(0.0, (kerb - foot) / 3.5, 0.0)
			var data: Color = e[2]
			data.r = fposmod(data.r - data.g * (i - 1) * Shopfront.UNIT, float(_venue["lamps"]["every"]) * 2.0)
			data.a = digit * 111.0 # its own mesh counts as shop 0
			var cell: int = int(float(e[3]) / 64.0)
			var put: Array[Array] = []
			if digit < 8:
				put.append(["spill|%d" % cell, at.translated_local(Vector3(0, 0.075, 0.02)), Color(0.18, 0.22, 0.24) if digit in cool else Color(0.36, 0.23, 0.12)])
				if rg.randf() < 0.8:
					put.append(["%d|%d" % [usual[digit][rg.randi() % usual[digit].size()], cell], at, Color.WHITE])
			elif rg.randf() < 0.6:
				put.append(["%d|%d" % [5 if rg.randf() < 0.7 else 7, cell], at, Color.WHITE])
			for p: Array in put:
				if not lots.has(p[0]):
					lots[p[0]] = []
				lots[p[0]].append([p[1], p[2], data])
	for key: String in lots:
		var lit: bool = key.begins_with("spill")
		var mi: MultiMeshInstance3D = _group(card if lit else meshes[Shopfront.ROWS.size() + int(key.get_slice("|", 0))], lots[key])
		mi.visibility_range_end = 220.0 if lit else 130.0
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Street front from scanned facade blocks, then two rows of plain towers whose windows make the skyline.
func _city() -> void:
	const GAP := 4.2
	var every: float = float(_venue["lamps"]["every"])
	var rows: Array[ArrayMesh] = _shop_rows(GAP)
	var own := RandomNumberGenerator.new() # a stream of its own, so the other buildings and props stay where they were
	own.seed = _track.track_seed + 77
	var shops: Array = []
	var last: Array[int] = []
	var style: int = 0
	var paints: Array[Color] = [Color(0.50, 0.30, 0.25), Color(0.64, 0.61, 0.56), Color(0.40, 0.46, 0.52), Color(0.60, 0.52, 0.40), Color(0.32, 0.31, 0.32), Color(0.44, 0.49, 0.45), Color(0.55, 0.40, 0.33)]
	var stock: Array = []
	for e: Array in STREET:
		if e[0] == "storefronts":
			stock.append([[], SHOP_BOX, e[1], e[0]])
			continue
		var src: ArrayMesh = RoadAssets.model(e[0]) as ArrayMesh
		if src == null:
			push_warning("Scenery: no building '%s', leaving it out" % e[0])
			continue
		var box: AABB = src.get_aabb()
		var cuts: Array[ArrayMesh] = []
		for id: String in [e[0], String(e[0]) + "_far"]:
			var cut: ArrayMesh = RoadAssets.model(id) as ArrayMesh
			if cut == null:
				continue
			var m: ArrayMesh = cut.duplicate() as ArrayMesh
			for i: int in m.get_surface_count():
				m.surface_set_material(i, _facade(e[0], cut.surface_get_material(i) as BaseMaterial3D, cut.surface_get_name(i), box.end.z, GAP))
			cuts.append(m)
		stock.append([cuts, box, e[1], e[0]])
	var groups: Dictionary[String, Array] = {}
	for sg: float in [-1.0, 1.0]:
		var s: float = _track.min_s() + 30.0
		while s < _track.max_s() - 40.0 and not stock.is_empty():
			var id: int = _rng.randi() % stock.size()
			if _rng.randf() > float(stock[id][2]):
				continue
			var box: AABB = stock[id][1]
			var mid: float = s + box.size.x * 0.5
			if _near_crossing(mid, box.size.x * 0.5 + 8.0):
				s += 6.0
				continue
			var stand: Transform3D = _stand(mid, 0.0, -sg * PI * 0.5)
			var right: Vector3 = _track.sample(mid).basis.x
			right.y = 0.0
			var p: Vector3 = stand.origin + right.normalized() * sg * (_edge + GAP + box.end.z)
			p.y -= absf(_track.grade(mid)) * box.size.x * 0.5 + 0.05
			var is_shop: bool = stock[id][3] == "storefronts"
			var key: String = "%d|%d" % [id, int(floorf(mid / 64.0))]
			if is_shop:
				p -= right.normalized() * sg * box.end.z # its front wall is at zero, and its foot follows the pavement
				var ends: Array[float] = []
				for e: float in [-1.0, 1.0]:
					ends.append(_track.ground_point(mid - sg * e * Shopfront.HALF, sg * (_edge + GAP - 0.3)).y)
				var tilt: float = clampf((ends[1] - ends[0]) / (2.0 * Shopfront.HALF), -0.06, 0.06)
				p.y = minf(ends[0] + tilt * Shopfront.HALF, ends[1] - tilt * Shopfront.HALF) - 0.03
				stand.basis.x += Vector3(0.0, tilt, 0.0)
				style = (style + 1 + own.randi() % (Shopfront.ROWS.size() - 1)) % Shopfront.ROWS.size()
				key += "|%d" % style
			if not groups.has(key):
				groups[key] = []
			groups[key].append([Transform3D(stand.basis, p), Color(paints[_rng.randi() % paints.size()].darkened(_rng.randf_range(0.0, 0.25)), 1.0),
					Color(fposmod(mid, every * 2.0), sg, _rng.randf(), _trades(own, last) if is_shop else 0)])
			if is_shop:
				shops.append(groups[key][-1] + [mid])
			else: # blocks of one kind differ a little in height and width
				groups[key][-1][0].basis = stand.basis * Basis.from_scale(Vector3(own.randf_range(0.97, 1.0), own.randf_range(0.93, 1.12), 1.0))
			s += box.size.x + (_rng.randf_range(0.0, 0.3) if _rng.randf() < 0.7 else _rng.randf_range(3.0, 9.0))
	_street_signs(groups, stock)
	for key: String in groups:
		var cuts: Array = stock[int(key.get_slice("|", 0))][0]
		if cuts.is_empty():
			cuts = [rows[int(key.get_slice("|", 2))]]
		for l: int in cuts.size(): # full window frames near by, simpler ones down the street
			var mi: MultiMeshInstance3D = _group(cuts[l], groups[key])
			mi.visibility_range_begin = 0.0 if l == 0 else 50.0
			mi.visibility_range_end = 420.0 if l == cuts.size() - 1 else 50.0 # the skyline closes the street beyond
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_shop_life(shops, rows, own)
	_skyline()
	_cross_streets()


## Backlit signs standing out from the walls: small ones over shops, tall ones on a few apartment blocks.
func _street_signs(groups: Dictionary[String, Array], stock: Array) -> void:
	var rg := RandomNumberGenerator.new() # a stream of its own, so nothing else in the town moves
	rg.seed = _track.track_seed + 5
	var glows: Array[Color] = [Color(0.72, 0.10, 0.08), Color(0.08, 0.34, 0.62), Color(0.05, 0.45, 0.33), Color(0.80, 0.46, 0.10), Color(0.62, 0.12, 0.38)]
	var last: Dictionary[String, String] = {}
	for key: String in groups:
		var box: AABB = stock[int(key.get_slice("|", 0))][1]
		var shops: bool = stock[int(key.get_slice("|", 0))][3] == "storefronts"
		if box.size.y < 10.0 and not shops:
			continue
		for b: Array in groups[key]:
			if rg.randf() > (0.8 if shops else 0.16):
				continue
			var words: Array[String] = SHOP_SIGNS if shops else TALL_SIGNS
			var word: String = words[rg.randi() % words.size()]
			var place: int = rg.randi() % 3
			if shops:
				word = words[int((b[2] as Color).a / [1, 10, 100][place]) % 10]
			elif last.get(str(shops), "") == word:
				word = words[(words.find(word) + 1) % words.size()]
			last[str(shops)] = word
			var tall: float = 0.62 if shops else word.length() * 0.62 + 0.4
			var wide: float = 1.7 if shops else 0.85
			var col: Color = glows[rg.randi() % glows.size()]
			var sh := Shape.new()
			var mid := Vector3(0.0, 0.0, wide * 0.5 + 0.18)
			sh.box(mid, Vector3(0.20, tall + 0.10, wide + 0.10), Color(0.10, 0.10, 0.11))
			for sg: float in [-1.0, 1.0]:
				sh.box(mid + Vector3(sg * 0.10, 0, 0), Vector3(0.02, tall, wide), col, 0.9)
				sh.box(Vector3(0, sg * tall * 0.36, 0.1), Vector3(0.05, 0.05, 0.4), Color(0.10, 0.10, 0.11))
			var at := Vector3(rg.randf_range(-0.3, 0.3) * box.size.x, 0, 0)
			if shops:
				at.x = (place - 1) * Shopfront.UNIT + Shopfront.UNIT * 0.5 - 0.35
			at += Vector3(0, 4.45 if shops else 4.6 + tall * 0.5, 0.0 if shops else box.end.z - 0.35)
			var mi: MeshInstance3D = _single(sh.mesh(_prop_mat), (b[0] as Transform3D) * Transform3D(Basis.IDENTITY, at), 320.0, false)
			for sg: float in [-1.0, 1.0]:
				var l: Label3D = _label(mi, word, mid + Vector3(sg * 0.13, 0, 0), 0.52, wide - 0.2 if shops else 9.0, Color(1.0, 0.96, 0.86), 220.0)
				l.rotation.y = sg * PI * 0.5
				if not shops:
					l.text = "\n".join(word.split(""))
					l.line_spacing = -34.0


func _group(mesh: Mesh, list: Array) -> MultiMeshInstance3D:
	var origin: Vector3 = (list[0][0] as Transform3D).origin
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = list.size()
	for i: int in list.size():
		var xf: Transform3D = list[i][0]
		mm.set_instance_transform(i, Transform3D(xf.basis, xf.origin - origin))
		mm.set_instance_color(i, list[i][1])
		mm.set_instance_custom_data(i, list[i][2])
	if RoadFingerprint.on:
		mm.set_meta(&"placed", list)
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.position = origin
	add_child(mi)
	return mi


func _skyline() -> void:
	var box := BoxMesh.new()
	box.size = Vector3.ONE
	box.material = RoadAssets.shader_material("road_building")
	var tones: Array[Color] = [Color(0.45, 0.38, 0.34), Color(0.42, 0.41, 0.40), Color(0.50, 0.46, 0.42), Color(0.33, 0.35, 0.37)]
	var groups: Dictionary[int, Array] = {}
	for layer: int in 2:
		for sg: float in [-1.0, 1.0]:
			var s: float = _track.min_s() + 30.0
			while s < _track.max_s() - 40.0:
				var w: float = _rng.randf_range(18.0, 34.0) * (1.0 + layer * 0.5)
				var dep: float = _rng.randf_range(16.0, 26.0) * (1.0 + layer * 0.4)
				var h: float = _rng.randf_range(22.0, 48.0) if layer == 0 else _rng.randf_range(40.0, 125.0)
				var mid: float = s + w * 0.5
				var stand: Transform3D = _stand(mid, 0.0)
				var p: Vector3 = stand.origin + stand.basis.x * sg * (_edge + ([44.0, 165.0][layer] as float) + _rng.randf() * 34.0)
				p.y -= absf(_track.grade(mid)) * w * 0.5 + 0.3
				var g: int = int(floorf(mid / (CHUNK * 2.0))) * 2 + layer
				if not groups.has(g):
					groups[g] = []
				var tone: Color = tones[_rng.randi() % tones.size()].darkened(_rng.randf_range(0.0, 0.3))
				for part: Array in [[Vector3(w, h, dep), 0.0], [Vector3(w * 0.4, 4.0, dep * 0.4), h]]:
					var sz: Vector3 = part[0]
					groups[g].append([Transform3D(stand.basis * Basis.from_scale(sz), p + Vector3(0, float(part[1]) + sz.y * 0.5, 0)), tone, Color(sz.x, sz.y, sz.z, _rng.randf())])
				s += w + _rng.randf_range(8.0, 40.0) * (1.0 + layer)
	for g: int in groups:
		var mi: MultiMeshInstance3D = _group(box, groups[g])
		mi.visibility_range_end = [1300.0, 2400.0][posmod(g, 2)]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _cross_streets() -> void:
	var tar: ShaderMaterial = RoadAssets.shader_material("road_prop")
	tar.set_shader_parameter("grime", 0.3)
	var col := Color(0.25, 0.255, 0.265)
	var paint := Color(0.70, 0.70, 0.68)
	for c: float in _track.crossings:
		var sh := Shape.new()
		var origin: Vector3 = _track.sample(c).origin
		var lift: Vector3 = Vector3(0, 0.025, 0) - origin
		for sg: float in [-1.0, 1.0]:
			var ds: Array[float] = [_track.half_width(c), _edge, _edge + 3.0, 25.0, 60.0, 130.0]
			for i: int in ds.size() - 1:
				var q: Array[Vector3] = [_track.ground_point(c - 5.5, sg * ds[i]) + lift, _track.ground_point(c - 5.5, sg * ds[i + 1]) + lift,
						_track.ground_point(c + 5.5, sg * ds[i + 1]) + lift, _track.ground_point(c + 5.5, sg * ds[i]) + lift]
				if sg < 0.0:
					q.reverse()
				sh.quad(q[0], q[1], q[2], q[3], col)
			# signals on the far-right corner for each direction of travel
			var x: float = sg * (_edge + 0.2)
			var ss: float = c + sg * 7.0
			_put("signal", ss, _stand(ss, x, 0.0 if sg > 0.0 else PI), Color.WHITE, 700.0)
			_track.add_obstacle(ss, x, 0.15, "signal", false)
			# pedestrian bars across the main road
			for k: int in 12:
				var px: float = -5.4 + k * 0.98
				var bar: Array[Vector3] = []
				for o: Vector2 in [Vector2(px - 0.24, -1.4), Vector2(px + 0.24, -1.4), Vector2(px + 0.24, 1.4), Vector2(px - 0.24, 1.4)]:
					bar.append(_track.sample(c + sg * 8.0 + o.y) * Vector3(o.x, 0.012, 0) - origin)
				sh.quad(bar[0], bar[1], bar[2], bar[3], paint)
		_single(sh.mesh(tar), Transform3D(Basis.IDENTITY, origin), 600.0, false).layers |= RoadTrack.ROAD_LAYER
