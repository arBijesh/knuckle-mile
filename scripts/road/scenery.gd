class_name Scenery
extends Node3D
## Everything beside the road. Plants, rocks and buildings are scanned or modelled assets drawn as chunked
## MultiMeshes with hand-made LODs; a missing asset is skipped with a warning, never replaced by a stand-in.
## This file places and batches; what is made for the road is built by RoadHardware, RoadBoards, RoadCrossings and Town.

const CHUNK := 128.0
const FAR := 900.0
const SHADOW_REACH := 100.0
const SOLID_REACH := 10.0       ## props further than this past the shoulder cannot be hit
const GRASS_STEP := 12.0
const GRASS_BEHIND := 2
const GRASS_AHEAD := 8
const GRASS_COLS := 32          ## columns of the ground map per side, one metre apart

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
## Prepared models from assets/models/road, one list per variant.
const MODELS: Dictionary[String, Dictionary] = {
	"fern": {"sets": [["fern_a"], ["fern_b"], ["fern_c"], ["fern_d"]], "ends": [], "shadow": -1},
	"barrier": {"sets": [["concrete_barrier"]], "ends": [], "shadow": 0},
	"utility_box": {"sets": [["utility_box"]], "ends": [], "shadow": 0},
}
## Hill pines built by tools/modeling/plants.py. Each tree melts from the near mesh to a lighter one and then to a picture on
## its own distance (metres at scale 1); "far" kinds are always pictures. Values: picks of the tree shapes 0 to 4.
const FIRS: Dictionary[String, Array] = {"conifer": [0, 1, 2, 3], "conifer_far": [0, 1, 2, 3], "young_fir": [4]}
## Things on one straight foot, and half its width in metres: they stand on the lowest ground under it.
const SEATED: Dictionary[String, float] = {"palmyra": 0.3, "palmyra_far": 0.3, "coconut": 0.3, "coconut_far": 0.3, "conifer": 0.3, "conifer_far": 0.3,
	"tree": 0.5, "boulder_stack": 0.8, "rock": 0.15, "bush": 0.0, "silver_bush": 0.0, "thicket": 0.0, "fern": 0.0, "young_fir": 0.1}
const FIR_NEAR := Vector2(26.0, 36.0)
const FIR_MID := Vector2(92.0, 116.0)
const FIR_CELL := 96.0
const FIR_BAND := 34.0 ## metres past the shoulder where the second row of cells starts

var _track: RoadTrack = null
var _venue: Dictionary = {}
var _boards: RoadBoards = null
var _hardware: RoadHardware = null
var _town: Town = null
var _crossings: RoadCrossings = null
var _rng := RandomNumberGenerator.new()
var _edge: float = 8.0
var _prop_mat: ShaderMaterial = null
var _kinds: Dictionary[String, Array] = {}
var _batches: Dictionary[String, Dictionary] = {}
var _last_key: String = ""
var _left_out: bool = false ## the piece asked for last would stand on the ground of a fuel station
var _firs: Dictionary[Vector3i, Array] = {} ## cell along the road, band, side -> [kind, transform]
var _breakables: Dictionary[String, Array] = {} ## road position -> [[MultiMesh, index, foot], ...]
var _falling: Array[Array] = [] ## [MultiMesh, index, foot, how it stood, axis, up, seconds]
var _clump := FastNoiseLite.new()
var _grass_nodes: Array[MultiMeshInstance3D] = []
var _grass_layouts: Array = [] ## [ring][layout][lod] -> MultiMesh
var _grass_at: int = -100000
var _swaying: Array[ShaderMaterial] = [] ## plants that need the wind clock
var _clock: float = 0.0
var _tea: Array = [] ## tea fields: [from, to, side] as Vector3
var _tea_at: Array[PackedByteArray] = [PackedByteArray(), PackedByteArray()] ## left and right, one entry every 4 m: 1 in a field
var _clear: Dictionary[int, Array] = {} ## ground kept free for a stall: s in steps of 16 m -> [s, x, radius] as Vector3
var _rooms: Dictionary[String, float] = {}
var _count: Dictionary[String, int] = {} ## pieces placed of each kind, for test_road load=1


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
	_prop_mat = RoadAssets.shader_material("road_prop")

	_boards = RoadBoards.new(self)
	_hardware = RoadHardware.new(self)
	_town = Town.new(self)
	_crossings = RoadCrossings.new(self)

	# one stream of random numbers runs through all of this: a change of order moves everything after it
	_hardware._gantry(RoadTrack.START_LINE_S, false)
	_hardware._gantry(track.length, true)
	_hardware._marker_posts()
	_hardware._guardrails()
	_boards._bend_signs()
	if _venue.has("poles"):
		_hardware._utility_poles()
	if _venue.has("lamps"):
		_hardware._lamps()
	if String(_venue["terrain"]) == "city":
		_town._city()
		_crossings._cross_streets()
	_hardware._overheads()
	_boards._billboards()
	_boards._name_boards()
	_mark_tea()
	for prop: Dictionary in _venue["props"]:
		if prop["kind"] == "tea":
			IndiaPlants.tea_rows(track, _edge, prop, _tea, _put, _near_crossing)
		elif prop.has("shore"):
			_beach(prop)
		elif prop.has("line"):
			_line_up(prop)
		else:
			_scatter(prop)
	for prop: Dictionary in _venue.get("undergrowth", []):
		_scatter(prop)
	_boards._small_boards() # last, so that they find a free place; no shared random numbers
	_hardware._kit()
	track.stops_kept_free = false
	RoadsideStops.build(self, _hardware._piece("fuel_station") if not track.stops.is_empty() else null)
	_flush()
	_flush_firs()
	if _venue.has("grass"):
		_build_grass()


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
		elif RoadKit.MODELS.has(kind):
			out = _model_kind(RoadKit.MODELS[kind])
		elif (_venue.get("models", {}) as Dictionary).has(kind):
			out = _model_kind(_venue["models"][kind])
		elif IndiaPlants.KINDS.has(kind):
			out = IndiaPlants.variants(kind, (_venue.get("flora", {}) as Dictionary).get("tea" if kind.begins_with("tea") else kind.trim_suffix("_far"), [Color.WHITE, Color.WHITE]), _swaying)
		elif IndiaProps.KINDS.has(kind):
			out = IndiaProps.variants(kind, self, _prop_mat)
		else:
			var sh := RoadShape.new()
			if not (_hardware.shape(sh, kind) or _boards.shape(sh, kind) or _crossings.shape(sh, kind) or _town.shape(sh, kind)):
				push_warning("Scenery: unknown prop '%s'" % kind)
			out = [{"lods": [_boards.face(sh.mesh(_prop_mat), kind)], "ends": [], "shadow": 0, "tinted": true}]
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


# ---------------------------------------------------------------- batching

## Queues one instance. Batches become MultiMeshes in _flush(). Chunk length follows how early LODs change.
## Leaves out what would stand on the ground of a fuel station; the shared random numbers run on as if it stood there.
func _put(kind: String, s: float, xf: Transform3D, tint: Color = Color.WHITE, reach: float = FAR) -> void:
	_left_out = _track.stops.size() > 0 and minf(absf(s - _track.stops[0]), absf(s - _track.stops[-1])) < 60.0 and RoadsideStops.blocked(_track, xf.origin, _room(kind) * xf.basis.x.length())
	if _left_out:
		return
	if FIRS.has(kind):
		_count[kind] = int(_count.get(kind, 0)) + 1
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
			size = 32.0 if float(ends[0]) < 35.0 or IndiaPlants.KINDS.has(kind) else 64.0
	var key: String = "%s|%d|%d" % [kind, int(floorf(s / size)), int(reach)]
	if not _batches.has(key):
		var fresh_xf: Array[Transform3D] = []
		var fresh_col: Array[Color] = []
		_batches[key] = {"kind": kind, "reach": reach, "xf": fresh_xf, "col": fresh_col, "tags": {}}
	_count[kind] = int(_count.get(kind, 0)) + 1
	(_batches[key]["xf"] as Array).append(xf)
	(_batches[key]["col"] as Array).append(tint)
	_last_key = key


## Metres a kind reaches out from its foot, for keeping it off the stations.
func _room(kind: String) -> float:
	if not _rooms.has(kind):
		var r: float = 2.0
		if not FIRS.has(kind) and not _variants(kind).is_empty():
			var m: Variant = _variants(kind)[0]["lods"][0]
			var box: AABB = ((m[0] if m is Array else m) as Mesh).get_aabb()
			r = clampf(minf(box.size.x, box.size.z) * 0.4, 0.0, 4.0)
		_rooms[kind] = r
	return _rooms[kind]


## Marks the instance queued last as breakable, so knock_down() can find it.
func _tag_last(s: float, x: float) -> void:
	if _left_out:
		return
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
		if not swaps.is_empty() and (float(swaps[0]) < 35.0 or IndiaPlants.KINDS.has(b["kind"])): # short chunks take one variant each, to save draw calls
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
			for i: int in range(vi, xfs.size(), nv):
				var t: Transform3D = xfs[i]
				var p: Vector3 = t.origin - origin
				var c: Color = cols[i] if v["tinted"] else Color.WHITE
				buf.append_array(PackedFloat32Array([t.basis.x.x, t.basis.y.x, t.basis.z.x, p.x, t.basis.x.y, t.basis.y.y, t.basis.z.y, p.y,
						t.basis.x.z, t.basis.y.z, t.basis.z.z, p.z, c.r, c.g, c.b, 1.0, _rng.randf(), _rng.randf(), 0.0, 0.0]))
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
	var tint: Array = [Color(0.76, 0.86, 0.70), Color(1.04, 1.00, 0.80)]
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


func _group(mesh: Mesh, list: Array) -> MultiMeshInstance3D:
	if not _track.stops.is_empty() or list.is_empty():
		var box: AABB = mesh.get_aabb()
		var free: Array = list.filter(func(e: Array) -> bool: return not RoadsideStops.meets(_track, e[0], box))
		if free.is_empty():
			var none := MultiMeshInstance3D.new()
			none.multimesh = MultiMesh.new()
			none.multimesh.mesh = mesh
			add_child(none)
			return none
		list = free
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


## Lowest ground under a foot of r metres at (s, x). ground_point() curves evenly between the points of the land, but the
## drawn land is two flat triangles there: on a steep, twisted slope that differs by more than half a metre.
func _seat(s: float, x: float, r: float) -> float:
	var low: float = _drawn_y(s, x)
	for o: Vector2 in [] if r <= 0.0 else [Vector2(r, 0.0), Vector2(-r, 0.0), Vector2(0.0, r), Vector2(0.0, -r)]:
		low = minf(low, _drawn_y(s + o.y, x + o.x))
	return low


func _drawn_y(s: float, x: float) -> float:
	var rings: PackedFloat32Array = _track._rings
	var ax: float = absf(x)
	if ax <= _edge:
		return _track.ground_point(s, x).y
	var step: float = RoadTrack.DS * RoadTrack.ROW_STEP
	var f: float = clampf((s + RoadTrack.MARGIN_BACK) / step, 0.0, float(_track._rows) - 1.001)
	var r: int = 0
	while r < rings.size() - 2 and rings[r + 1] < ax:
		r += 1
	var u: float = clampf((ax - rings[r]) / (rings[r + 1] - rings[r]), 0.0, 1.0)
	var t: float = f - floorf(f)
	var land: PackedVector3Array = _track._terrain[1 if x > 0.0 else 0]
	var a: int = int(f) * rings.size() + r
	var c: int = a + rings.size()
	if u + t < 1.0: # the two triangles meet along a + 1 .. c, as in RoadTrack._add_ground_surface()
		return land[a].y + (land[a + 1].y - land[a].y) * u + (land[c].y - land[a].y) * t
	return land[c + 1].y + (land[c].y - land[c + 1].y) * (1.0 - u) + (land[a + 1].y - land[c + 1].y) * (1.0 - t)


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
	var in_tea: float = float(p.get("in_tea", 1.0))
	var sea: float = float(_venue.get("sea_level", -1.0e6))
	var low: float = float(p.get("above_sea", 2.6))
	var apart: float = float(p.get("apart", 0.0)) # metres along the road between two of this entry
	var placed: Array[float] = []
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
		if apart > 0.0 and placed.any(func(o: float) -> bool: return absf(o - s) < apart):
			continue
		if in_tea < 1.0 and _tea_field(s, sg) and _rng.randf() >= in_tea:
			continue
		var x: float = sg * (_edge + dd)
		if not _clear.is_empty() and dd < 40.0 and _is_taken(s, x):
			continue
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
		if SEATED.has(kind):
			gp.y = minf(gp.y, _seat(s, x, SEATED[kind] * k))
		if lean > 0.0:
			b = Basis(Quaternion(Vector3.UP, Vector3.UP.lerp(up, lean).normalized())) * b
		_put(kind, s, Transform3D(b, gp - Vector3.UP * sink * k), (tint[0] as Color).lerp(tint[1] as Color, _rng.randf()), reach)
		var there: bool = not _left_out
		placed.append(s)
		if p.has("board") and RoadSigns.has(p["board"]["sign"]) and there:
			var words := RoadSigns.Batch.new()
			words.add(p["board"]["sign"], Transform3D(Basis.IDENTITY, p["board"]["at"]))
			_single(words.mesh(), Transform3D(b, gp - Vector3.UP * sink * k), 220.0, false)
		if p.has("clear"):
			(_clear.get_or_add(int(floorf(s / 16.0)), []) as Array).append(Vector3(s, x, float(p["clear"])))
		if there and radius > 0.0 and bool(p.get("breakable", false)):
			_tag_last(s, x)
		if skirt != "" and k > (float(sc[0]) + float(sc[1])) * 0.5: # smaller growth seats big shrubs in the ground
			for q: int in 2:
				var ss: float = s + _rng.randf_range(-1.6, 1.6)
				var sx: float = sg * (_edge + maxf(dd + _rng.randf_range(-1.6, 1.6), 0.9))
				_put(skirt, ss, Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * _rng.randf_range(0.9, 1.6)), _track.ground_point(ss, sx)), Color.WHITE, 150.0)
		# stones a wheel can roll over are not obstacles
		if there and radius > 0.0 and dd - radius * k < SOLID_REACH and (kind != "rock" or k > 0.35):
			_track.add_obstacle(s, x, radius * k, kind, bool(p.get("breakable", false)))


## Lays out the tea fields of the road before anything is placed, so that other plants can keep out of them.
func _mark_tea() -> void:
	for prop: Dictionary in _venue["props"]:
		if prop["kind"] == "tea":
			_tea = IndiaPlants.tea_fields(_track, prop)
	for e: int in 2:
		_tea_at[e].resize(0 if _tea.is_empty() else int((_track.max_s() - _track.min_s()) / 4.0) + 2)
	for f: Vector3 in _tea:
		for i: int in range(int((f.x - _track.min_s()) / 4.0), int((f.y - _track.min_s()) / 4.0) + 1):
			_tea_at[int(f.z > 0.0)][i] = 1


func _tea_field(s: float, side: float) -> bool:
	var row: PackedByteArray = _tea_at[int(side > 0.0)]
	return not row.is_empty() and row[clampi(int((s - _track.min_s()) / 4.0), 0, row.size() - 1)] == 1


func _is_taken(s: float, x: float) -> bool:
	for k: int in 3:
		for c: Vector3 in _clear.get(int(floorf(s / 16.0)) - 1 + k, []):
			if Vector2(c.x - s, c.y - x).length() < c.z:
				return true
	return false


## Boats drawn up on the sand, prow to the sea: "shore" = [lowest, highest] metres above the water,
## "every" = [metres between groups min, max], "group" = [boats min, max], "gap" = metres from boat to boat.
func _beach(p: Dictionary) -> void:
	var rng := RandomNumberGenerator.new() # its own, so the rest stays where it is
	rng.seed = _track.track_seed + 6121
	var sg: float = float(p["side"])
	var sea: float = float(_venue["sea_level"])
	var s: float = _track.min_s() + 60.0
	while s < _track.max_s() - 80.0:
		for i: int in rng.randi_range(p["group"][0], p["group"][1]):
			s += float(p["gap"]) * rng.randf_range(0.85, 1.5)
			var want: float = sea + rng.randf_range(p["shore"][0], p["shore"][1])
			var d: float = float(p["d"][0])
			while d < float(p["d"][1]) and _track.ground_point(s, sg * (_edge + d)).y > want:
				d += 1.5
			var x: float = sg * (_edge + d)
			var gp: Vector3 = _track.ground_point(s, x)
			if d >= float(p["d"][1]) or gp.y < sea + 0.3:
				continue
			var out: Vector3 = _track.ground_point(s, x + sg * 3.0) - _track.ground_point(s, x - sg * 3.0)
			var z: Vector3 = out.rotated(Vector3.UP, rng.randf_range(-0.35, 0.35)).normalized()
			var b := Basis(Vector3.UP.cross(z).normalized(), z.cross(Vector3.UP.cross(z)).normalized(), z)
			b = b * Basis(Vector3.BACK, rng.randf_range(-0.16, 0.16)) * Basis.from_scale(Vector3.ONE * rng.randf_range(p["scale"][0], p["scale"][1]))
			_put(p["kind"], s, Transform3D(b, gp - Vector3.UP * 0.12), Color.WHITE.darkened(rng.randf() * 0.25), float(p.get("range", FAR)))
		s += rng.randf_range(p["every"][0], p["every"][1])


## Metres by which the open ends of a scanned cliff face stand out of the land behind it (see "cliff" in SCANS).
func _bare_ends(s: float, xf: Transform3D) -> float:
	var road: Transform3D = _track.sample(s)
	var bare: float = -INF
	for e: float in [-4.1, 4.1]:
		for q: Vector2 in [Vector2(-1.4, 1.9), Vector2(0.0, 1.0), Vector2(1.5, 0.0)]: # height and reach of the end's edge
			var at: Vector3 = xf * Vector3(e, q.x, q.y)
			var off: Vector3 = at - road.origin
			bare = maxf(bare, at.y - _drawn_y(s - off.dot(road.basis.z), off.dot(road.basis.x)))
	return bare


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
				if not _near_crossing(s, 14.0) and not _is_taken(s, x) and (not walls_only or not _track.is_drop(s, int(sg))):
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
					var shade: Color = (tint[0] as Color).lerp(tint[1] as Color, _rng.randf())
					if walls_only: # a scanned face is an open shell: let it down until the wall covers its ends, or leave it out
						var bare: float = _bare_ends(s, xf)
						xf.origin.y -= clampf(bare, 0.0, 2.4 * k)
						if bare > 2.4 * k:
							s += step
							continue
					_put(kind, s, xf, shade, float(p.get("range", FAR)))
					if not _left_out and p.has("radius") and at - float(p["radius"]) < SOLID_REACH:
						_track.add_obstacle(s, x, float(p["radius"]) * k, kind, bool(p.get("breakable", false)))
				s += step
			s += _rng.randf_range(l[3], l[4])


# ---------------------------------------------------------------- grass

## Grass is a pool of patches around the camera. Each looks up the terrain on the GPU (see road_grass.gdshader).
func _build_grass() -> void:
	var g: Dictionary = _venue["grass"]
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
				if side == RoadTrack.KEEP and RoadsideStops.on_ground(_track, s, side * (_edge + c)):
					p.y -= 3.0 # no grass through the concrete of a fuel station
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
