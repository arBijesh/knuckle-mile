class_name RoadHardware
extends RoadPart
## Man-made things along every road that carry no words: posts, rail, poles and wires, lamps, the start and finish frame,
## structures over the road, and the extra roadside pieces listed in scripts/data/road_kit.gd.

const POST_EVERY := 15.0

var _boards: RoadBoards = null ## puts the words on frames built here


func _init(sc: Scenery) -> void:
	super(sc)
	_boards = sc._boards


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
		"logpile":
			for row: int in 3:
				for i: int in 4 - row:
					var p := Vector3((i - (3 - row) * 0.5) * 0.62, 0.3 + row * 0.53, 0)
					sh.tube(p + Vector3(0, 0, -2.4), p + Vector3(0, 0, 2.4), 0.30, 0.27, 11, Color(0.36, 0.28, 0.22))
					sh.tube(p + Vector3(0, 0, 2.38), p + Vector3(0, 0, 2.42), 0.24, 0.24, 11, Color(0.66, 0.54, 0.40))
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
		_:
			return false
	return true


## Extra pieces from RoadKit.LIST, evenly spaced. No shared random numbers, so nothing else on the road changes place.
func _kit() -> void:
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
		_single(meshes[[0, 0, 1, 0, 2][i % 5]], xf, Scenery.FAR)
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
		var sg: float = Scenery.lamp_side(k)
		var x: float = sg * (_edge + 0.25)
		_put("lamp", s, _stand(s, x, 0.0 if sg > 0.0 else PI), Color.WHITE, 1100.0)
		_track.add_obstacle(s, x, 0.14, "lamp", false)
		k += 1


## Lattice gantry over the road with a sign board. Legs are solid.
func _gantry(s: float, finish: bool) -> void:
	var sh := RoadShape.new()
	var steel := Color(0.42, 0.43, 0.44)
	var half: float = _edge + 1.3
	for sg: float in [-1.0, 1.0]:
		sh.truss(Vector3(sg * half, -0.6, 0), Vector3(sg * half, 7.4, 0), 0.6, 8, 0.07, steel, Vector3.RIGHT)
		sh.box(Vector3(sg * half, -0.1, 0), Vector3(1.3, 0.6, 1.3), Color(0.50, 0.49, 0.47))
		_track.add_obstacle(s, sg * half, 0.6, "gantry", false)
	sh.truss(Vector3(-half, 7.0, 0), Vector3(half, 7.0, 0), 0.7, 20, 0.07, steel, Vector3.UP)
	_boards._line_panel(sh, finish)
	var mi: MeshInstance3D = _single(sh.mesh(_prop_mat), _track.sample(s), 1200.0)
	_boards._line_text(mi, finish)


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
	var sh := RoadShape.new()
	var half: float = _edge + 2.6
	var frame: Transform3D = _track.sample(s)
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
		"timber_bridge":
			_timber_bridge(sh, half)
		"stone_arch", "channel_bridge": # built in india_props.gd; the legs stand where every structure has its obstacles
			var level: Transform3D = frame.affine_inverse()
			var ground := func(x: float) -> float: return (level * _track.ground_point(s, x)).y
			if kind == "stone_arch":
				IndiaProps.stone_arch(sh, half, ground)
			else:
				IndiaProps.channel_bridge(sh, half, ground)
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


func _timber_bridge(sh: RoadShape, half: float) -> void:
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
