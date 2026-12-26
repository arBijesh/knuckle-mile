class_name RoadHardware
extends RoadPart
## Man-made things along every road that carry no words: posts, edge walls and rail, poles and wires,
## lamps, kilometre stones, the arch of start and finish, bridges over the road, and the extra pieces of road_kit.gd.

const POST_EVERY := 15.0
const OVER: Dictionary[String, Array] = {"stone_arch": ["viaduct", 10.4], "channel_bridge": ["channel", 11.0]}
const BLOCK := 2.42 ## metres from one parapet block to the next
## Where the wires sit on the insulators of kit_pole_a and kit_pole_b (metres).
const WIRES: Array[Vector3] = [Vector3(0.0, 9.17, 0.0), Vector3(-0.74, 8.33, 0.0), Vector3(0.74, 8.33, 0.0),
	Vector3(-0.56, 7.06, 0.0), Vector3(-0.22, 7.06, 0.0), Vector3(0.22, 7.06, 0.0), Vector3(0.56, 7.06, 0.0)]

var _kit_mat: ShaderMaterial = null
var _boards: RoadBoards = null ## puts the words on frames built here


func _init(sc: Scenery) -> void:
	super(sc)
	_boards = sc._boards
	var id: String = String(_venue["id"])
	_kit_mat = RoadAssets.shader_material("road_kit")
	_kit_mat.set_shader_parameter("splash", RoadKit.SPLASH.get(id, Color(0.46, 0.38, 0.30)))
	_kit_mat.set_shader_parameter("trim", RoadKit.STONE_HEAD.get(id, Color(0.91, 0.69, 0.11)))
	_kit_mat.set_shader_parameter("bulbs", 14.0 if bool(_venue["night"]) else 0.35)
	for kind: String in RoadKit.PIECES: # ready for _put(), LIST and "props"
		var m: Mesh = _piece(kind)
		if m != null:
			sc._kinds[kind] = [{"lods": [m], "ends": [], "shadow": 0, "tinted": true}]


## A model of the kit with its paint, or null.
func _piece(id: String) -> ArrayMesh:
	var src: ArrayMesh = RoadAssets.model("kit_" + id) as ArrayMesh
	if src == null:
		push_warning("Scenery: no model kit_%s, leaving it out" % id)
		return null
	var m: ArrayMesh = src.duplicate() as ArrayMesh
	m.surface_set_material(0, _kit_mat)
	return m


## Pieces this file can build, for Scenery._variants(). False when it does not know the kind.
func shape(sh: RoadShape, kind: String) -> bool:
	var steel := Color(0.26, 0.27, 0.28)
	match kind:
		"drums":
			var cols: Array[Color] = [Color(0.45, 0.27, 0.19), Color(0.30, 0.36, 0.41), Color(0.50, 0.35, 0.22)]
			for i: int in 5:
				var p := Vector3((i % 3) * 0.66 - 0.6, 0, floorf(i / 3.0) * 0.64)
				sh.tube(p, p + Vector3(0, 0.88, 0), 0.29, 0.29, 16, cols[i % 3], 0.4)
				for y: float in [0.02, 0.30, 0.58, 0.86]:
					sh.tube(p + Vector3(0, y - 0.015, 0), p + Vector3(0, y + 0.015, 0), 0.305, 0.305, 16, cols[i % 3].darkened(0.15), 0.4)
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
		_:
			return false
	return true


## Extra pieces from RoadKit.LIST, evenly spaced. No shared random numbers, so nothing else on the road changes place.
func _kit() -> void:
	_km_stones()
	for p: Dictionary in RoadKit.LIST.get(String(_venue["id"]), []):
		var kind: String = p["kind"]
		if _sc._variants(kind).is_empty():
			continue
		var s: float = float(p.get("from", p["every"]))
		while s < _track.length:
			for sg: float in ([-1.0, 1.0] if int(p.get("side", 0)) == 0 else [float(p["side"])]):
				var x: float = sg * (_edge + float(p["d"]))
				if _near_crossing(s, 12.0) or (float(p["d"]) < 1.0 and _track.has_guardrail(s, int(sg))):
					continue
				_put(kind, s, _stand(s, x, sg * float(p.get("yaw", 0.0))), Color.WHITE, float(p.get("range", 420.0)))
				if p.has("radius"):
					var breaks: bool = bool(p.get("breakable", false))
					_track.add_obstacle(s, x, float(p["radius"]), kind, breaks)
					if breaks:
						_tag_last(s, x)
			s += float(p["every"])


func _marker_posts() -> void:
	var kind: String = "bollard" if String(_venue["terrain"]) == "city" else "marker_post"
	var drawn: String = RoadKit.POST.get(String(_venue["id"]), "guard_stone") # a new coat only: in a crash it is still a thin post
	var s: float = -300.0
	while s < _track.length + 600.0:
		for sg: float in [-1.0, 1.0]:
			if _near_crossing(s, 11.0) or _track.has_guardrail(s, int(sg)):
				continue
			var x: float = sg * (_edge + 0.3)
			_put(drawn, s, _stand(s, x, _rng.randf_range(-0.12, 0.12)), Color.WHITE, 420.0)
			_track.add_obstacle(s, x, 0.08, kind, true)
			_tag_last(s, x)
		s += POST_EVERY


## Black and white blocks along the drop, as on old hill roads. Solid all the way: the gaps are too narrow for a wheel.
func _parapets() -> void:
	if _piece("parapet") == null:
		return
	var own := RandomNumberGenerator.new()
	own.seed = _track.track_seed + 311
	for sg: float in [-1.0, 1.0]:
		var s: float = _track.min_s() + 8.0
		while s < _track.max_s() - 6.0:
			if _track.has_guardrail(s - BLOCK * 0.5, int(sg)) and _track.has_guardrail(s + BLOCK * 0.5, int(sg)):
				var x: float = sg * (_edge + 0.35 + 0.19)
				var z: Vector3 = _track.sample(s).basis.z.rotated(Vector3.UP, own.randf_range(-0.012, 0.012)) # lies along the slope
				var side: Vector3 = Vector3.UP.cross(z).normalized()
				var b := Basis(side, z.cross(side), z)
				_put("parapet", s, Transform3D(b, _track.ground_point(s, x) + Vector3.UP * own.randf_range(-0.03, 0.02)), Color.WHITE, 620.0)
			s += BLOCK


## W-beam rail: pressed section with laps every 4 m on steel posts with block-outs, slightly out of true.
func _guardrails() -> void:
	if not bool(_venue.get("guardrail", false)):
		return
	if RoadKit.EDGE.get(String(_venue["id"]), "rail") == "parapet":
		_parapets()
		return
	var steel: ShaderMaterial = RoadAssets.shader_material("road_steel")
	var post: Mesh = _post_mesh()
	var x0: float = _edge + 0.42
	for sg: float in [-1.0, 1.0]:
		var s: float = _track.min_s() + 8.0
		while s < _track.max_s() - 70.0:
			var o: Vector3 = _track.sample(s + 32.0).origin
			var sh := RoadShape.new()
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
	_sc.add_child(mi)


## Galvanised channel post with a short spacer behind the rail. Local +X points away from the road.
func _post_mesh() -> Mesh:
	var sh := RoadShape.new()
	var zinc := Color(0.56, 0.57, 0.57)
	for z: float in [-0.07, 0.07]:
		sh.box(Vector3(0.0, 0.27, z), Vector3(0.075, 1.06, 0.008), zinc)
	sh.box(Vector3(-0.036, 0.27, 0.0), Vector3(0.008, 1.06, 0.14), zinc)
	sh.box(Vector3(-0.13, 0.59, 0.0), Vector3(0.18, 0.32, 0.10), zinc.darkened(0.12))
	for i: int in sh.u2.size():
		sh.u2[i] = Vector2(4.0, 0.0) # finish of road_kit.gdshader
	return sh.mesh(_kit_mat)


## Concrete power line: three high conductors on a cross-arm, four low ones below, poles painted at the foot.
func _utility_poles() -> void:
	var p: Dictionary = _venue["poles"]
	var meshes: Array[Mesh] = [_piece("pole_a"), _piece("pole_b")]
	if meshes[0] == null or meshes[1] == null:
		return
	var wire: ShaderMaterial = RoadAssets.shader_material("road_wire")
	var x: float = float(p["side"]) * (_edge + float(p["d"]))
	var s: float = _track.min_s() + 20.0
	var last := Transform3D.IDENTITY
	var i: int = 0
	while s < _track.max_s() - 20.0:
		var t: Transform3D = _track.sample(s)
		var b := Basis(Vector3.UP, atan2(t.basis.z.x, t.basis.z.z))
		b = b.rotated(b.z, _rng.randf_range(-0.035, 0.035)).rotated(b.x, _rng.randf_range(-0.025, 0.025))
		var behind: float = x # the line goes round the back of a fuel station
		if signf(x) == RoadTrack.KEEP and _stop_near(s) >= 0.0:
			behind = signf(x) * (_edge + RoadsideStops.DEEP + 2.0)
		var xf := Transform3D(b, _track.ground_point(s, behind))
		_single(meshes[1 if i % 5 == 2 else 0], xf, Scenery.FAR)
		_track.add_obstacle(s, behind, 0.2, "utility_pole", false)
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
	for a: Vector3 in WIRES:
		var p0: Vector3 = from * a - from.origin
		var p1: Vector3 = to * a - from.origin
		var sag: float = 0.75 + (9.2 - a.y) * 0.20 + _rng.randf() * 0.22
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
		var sg: float = Scenery.lamp_side(k)
		var x: float = sg * (_edge + 0.25)
		_put("lamp", s, _stand(s, x, 0.0 if sg > 0.0 else PI), Color.WHITE, 1100.0)
		_track.add_obstacle(s, x, 0.14, "lamp", false)
		k += 1


## Arch of start and finish: two scaffold towers wrapped in bright cloth, a cloth beam and garlands. The towers are solid.
func _gantry(s: float, finish: bool) -> void:
	var half: float = _edge + 1.3
	var at: Transform3D = _track.sample(s)
	for sg: float in [-1.0, 1.0]:
		_track.add_obstacle(s, sg * half, 0.6, "gantry", false)
		var leg: Mesh = _piece("arch_leg")
		if leg != null:
			_single(leg, at.translated_local(Vector3(sg * half, 0.0, 0.0)), 1200.0)
	var top: Mesh = _piece("arch_top")
	if top != null: # drawn for towers 20 m apart
		_single(top, at * Transform3D(Basis.from_scale(Vector3(half / 10.0, 1.0, 1.0)), Vector3.ZERO), 1200.0)
	var sh := RoadShape.new()
	_boards._line_panel(sh, finish)
	var mi: MeshInstance3D = _single(sh.mesh(_prop_mat), at, 1200.0)
	_boards._line_text(mi, finish)


## Kilometre stones on the left, with the distance that is really left to the finish.
func _km_stones() -> void:
	var face: String = "km_" + String(_venue["id"])
	for km: int in range(1, int(_track.length / 1000.0) + 1):
		var s: float = _track.length - km * 1000.0
		if s < 60.0 or _track.has_guardrail(s, -1):
			continue
		var x: float = RoadTrack.KEEP * (_edge + 1.3)
		while s > 60.0 and (_near_crossing(s, 14.0) or _taken(s, x) or RoadsideStops.on_ground(_track, s, x, 1.0)):
			s -= 4.0
		var xf: Transform3D = _stand(s, x, 0.10)
		_put("km_stone", s, xf, Color.WHITE, 420.0)
		_track.add_obstacle(s, x, 0.24, "km_stone", false)
		var words := RoadSigns.Batch.new() # the painted picture with the Tamil name of the road, the number laid over it
		words.add(face, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.50, 0.116)))
		words.number(str(km), Transform3D(Basis.IDENTITY, Vector3(0.0, 0.36, 0.120)), 0.20)
		_single(words.mesh(), xf, 120.0, false)


## Something solid already stands within 0.6 m of a thing at (s, x).
func _taken(s: float, x: float) -> bool:
	return _track.obstacles_near(s, 3.0).any(func(o: Dictionary) -> bool:
			return Vector2(float(o["s"]) - s, float(o["x"]) - x).length() < float(o["radius"]) + 0.6)


## A pole of the wire line stands within r metres of s.
func _near_pole(s: float, r: float) -> bool:
	if not _venue.has("poles"):
		return false
	var every: float = float(_venue["poles"]["every"])
	return absf(fposmod(s - _track.min_s() - 20.0 + every * 0.5, every) - every * 0.5) < r


## The fuel station whose ground, with some room before and after it, takes in s, or -1.
func _stop_near(s: float, room: float = 12.0) -> float:
	for at: float in _track.stops:
		if absf(s - at) < RoadsideStops.HALF + room:
			return at
	return -1.0


func _overheads() -> void:
	var s: float = 420.0
	var i: int = 0
	while s < _track.length - 200.0:
		var tries: int = 0
		var needs_rock: bool = _venue["overhead"] == "stone_arch"
		var trough: bool = _venue["overhead"] == "channel_bridge" # wide enough to swallow a pole
		while tries < (60 if needs_rock else 20) and (_near_crossing(s, 45.0) or _stop_near(s) >= 0.0 or _sc._is_taken(s, _edge + 2.6) or _sc._is_taken(s, -_edge - 2.6) or (trough and _near_pole(s, 4.0)) or absf(_track.curvature(s)) > 0.004
				or (needs_rock and (_track.is_drop(s, -1) or _track.is_drop(s, 1)))):
			s += 15.0
			tries += 1
		if needs_rock and tries == 60:
			return
		_overhead(_venue["overhead"], s, i)
		i += 1
		s += _rng.randf_range(float(_venue["overhead_every"][0]), float(_venue["overhead_every"][1]))


func _overhead(kind: String, s: float, i: int) -> void:
	var sh := RoadShape.new()
	var half: float = _edge + 2.6
	var frame: Transform3D = _track.sample(s)
	if OVER.has(kind): # a finished model: old railway arch (legs 10.4 m out) or water channel (11 m)
		for sg: float in [-1.0, 1.0]:
			_track.add_obstacle(s, sg * half, 0.4, kind, false)
		var m: Mesh = _piece(OVER[kind][0])
		if m != null:
			var up := Transform3D(Basis(Vector3.UP, atan2(frame.basis.z.x, frame.basis.z.z)), frame.origin)
			_single(m, up * Transform3D(Basis.from_scale(Vector3(half / float(OVER[kind][1]), 1.0, 1.0)), Vector3.ZERO), 1000.0)
		return
	var steel := Color(0.43, 0.44, 0.45)
	match kind:
		"sign_gantry":
			for sg: float in [-1.0, 1.0]:
				sh.tube(Vector3(sg * half, -1.0, 0), Vector3(sg * half, 7.6, 0), 0.20, 0.16, 12, steel, 0.6)
			for y: float in [6.6, 7.5]:
				sh.tube(Vector3(-half, y, 0), Vector3(half, y, 0), 0.09, 0.09, 10, steel, 0.6)
			for k: int in 13:
				var x: float = lerpf(-half, half, k / 12.0)
				sh.beam(Vector3(x, 6.6, 0), Vector3(x, 7.5, 0), 0.06, steel, 0.6)
			_boards._overhead_panel(sh)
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
	if kind == "sign_gantry":
		_boards._overhead_text(mi, i)
