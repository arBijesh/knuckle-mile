class_name SliceWorld
extends Node3D
## Dresses about 600 m of Gull Coast: takes RoadTrack's geometry and gives it finished ground, sea, plants,
## rocks, rail, poles and far land. Everything is placed from one seed, so every picture matches.

const SEED := 4107
const CHUNK := 24.0

var track: RoadTrack
var s0: float = 0.0 ## slice start and end along the road
var s1: float = 640.0
var sea_y: float = -17.0
var _rng := RandomNumberGenerator.new()
var _noise := FastNoiseLite.new()
var _batches: Dictionary = {} ## "key|chunk" -> Array of [Transform3D, Color]
var _kinds: Dictionary = {} ## key -> {lods, ends, shadow}


func build(p_track: RoadTrack, from_s: float, to_s: float) -> void:
	track = p_track
	s0 = from_s
	s1 = to_s
	sea_y = float(track.venue["sea_level"])
	_rng.seed = SEED
	_noise.seed = SEED
	_noise.frequency = 1.0
	_noise.fractal_octaves = 4
	_surface()
	_sea()
	_far_land()
	_define_kinds()
	_plants()
	_rocks()
	_flush()
	_grass()
	_rail()
	_poles()


# ---------------------------------------------------------------- ground, road, water

func ground_material(cover: float = 1.0) -> ShaderMaterial:
	var g: ShaderMaterial = SliceAssets.shader("ground")
	for k: Array in [["t_dry", "drygrass"], ["t_grass", "grass"], ["t_stone", "stones"], ["t_rock", "rock"], ["t_sand", "sand"],
			["t_grv", "stones"], ["n_grass", "drygrass_n"], ["n_stone", "stones_n"], ["n_rock", "rock_n"]]:
		g.set_shader_parameter(k[0], SliceAssets.tex(k[1]))
	g.set_shader_parameter("sea_level", sea_y)
	g.set_shader_parameter("edge_x", track.half_width(0.0) + track.shoulder(0.0))
	g.set_shader_parameter("cover", cover)
	return g


func _surface() -> void:
	var road: ShaderMaterial = SliceAssets.shader("road")
	for k: Array in [["asp", "asphalt"], ["asp_n", "asphalt_n"], ["asp_r", "asphalt_r"], ["grv", "stones"], ["grv_n", "stones_n"]]:
		road.set_shader_parameter(k[0], SliceAssets.tex(k[1]))
	road.set_shader_parameter("half_w", track.half_width(0.0))
	var ground: ShaderMaterial = ground_material()
	for c: Node in track.get_node(^"Surface").get_children():
		var mi := c as MeshInstance3D
		mi.set_surface_override_material(0, road)
		mi.set_surface_override_material(1, ground)


## Polar grid: fine near the slice, coarse to the horizon. UV2.x carries water depth for breakers and foam.
func _sea() -> void:
	var old: Node = track.get_node_or_null(^"Sea")
	if old != null:
		(old as Node3D).visible = false
	var centre: Vector3 = track.ground_point((s0 + s1) * 0.5, 110.0)
	centre.y = sea_y
	var v := PackedVector3Array()
	var uv2 := PackedVector2Array()
	var idx := PackedInt32Array()
	var add_grid := func(xs: PackedFloat32Array, zs: PackedFloat32Array) -> void:
		var first: int = v.size()
		for z: float in zs:
			for x: float in xs:
				var w := Vector3(centre.x + x, sea_y, centre.z + z)
				v.append(Vector3(x, 0.0, z))
				uv2.append(Vector2(clampf(sea_y - _land_y(w), -3.0, 60.0), 0.0))
		var n: int = xs.size()
		for j: int in zs.size() - 1:
			for i: int in n - 1:
				var a: int = first + j * n + i
				idx.append_array(PackedInt32Array([a, a + 1, a + n, a + 1, a + n + 1, a + n]))
	add_grid.call(_axis(190.0, 1.9, 9000.0), _axis(430.0, 2.4, 9000.0))
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_TEX_UV2] = uv2
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	m.surface_set_material(0, SliceAssets.shader("sea"))
	var mi := MeshInstance3D.new()
	mi.name = "Water"
	mi.mesh = m
	mi.position = centre
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.extra_cull_margin = 5.0
	mi.add_to_group("slice_sea")
	add_child(mi)


## Symmetric axis: even steps out to `fine`, then growing steps to `far`.
func _axis(fine: float, step: float, far: float) -> PackedFloat32Array:
	var half := PackedFloat32Array()
	var x: float = 0.0
	while x < far:
		half.append(x)
		x += step if x < fine else step + (x - fine) * 0.12
	half.append(far)
	var out := PackedFloat32Array()
	for i: int in range(half.size() - 1, 0, -1):
		out.append(-half[i])
	out.append_array(half)
	return out


## Height of the land (road terrain near, far land beyond) at a world point.
func _land_y(w: Vector3) -> float:
	var s: float = track.nearest_s(w)
	var t: Transform3D = track.sample(s)
	var x: float = (w - t.origin).dot(t.basis.x)
	var y: float = _far_y(w.x, w.z)
	if absf(x) < 560.0 and s > track.min_s() + 5.0 and s < track.max_s() - 5.0:
		y = maxf(y, track.ground_point(s, x).y)
	return y


## Coast beyond the drivable strip: inland hills on the left and headlands stepping out into the sea.
func _far_y(x: float, z: float) -> float:
	var road_x: float = track.sample(clampf(-z, track.min_s(), track.max_s())).origin.x
	var ahead: float = -z - s1
	var out_to: float = 40.0 + _noise.get_noise_1d(z * 0.0005) * 260.0
	for h: Array in HEADS: # distance ahead of the slice, half depth, reach into the sea
		var u: float = (ahead - float(h[0])) / float(h[1])
		out_to += float(h[2]) * exp(-u * u) * (1.0 + _noise.get_noise_2d(z * 0.002, 9.0) * 0.5)
	var d: float = x - road_x - out_to + _noise.get_noise_2d(x * 0.004, z * 0.004) * 120.0 # metres seaward of the shore
	var ridge: float = 1.0 - absf(_noise.get_noise_2d(x * 0.0011, z * 0.0011)) * 2.0
	var hill: float = (34.0 + 150.0 * smoothstep(0.0, 1500.0, -d)) * (0.35 + 0.65 * ridge)
	hill += _noise.get_noise_2d(x * 0.006, z * 0.006) * 26.0 + _noise.get_noise_2d(x * 0.021, z * 0.021) * 7.0
	return sea_y - 12.0 + (hill + 14.0) * smoothstep(20.0, -150.0, d) - 10.0 * smoothstep(0.0, 90.0, d)

const HEADS: Array = [[950.0, 240.0, 430.0], [2300.0, 380.0, 760.0]]


func _far_land() -> void:
	var mat: ShaderMaterial = ground_material(1.0)
	# strips: z range, x range, step. Kept clear of the road's own terrain (640 m each side to max_s).
	var zr: float = -track.sample(track.max_s() - 40.0).origin.z
	for part: Array in [[zr, zr + 2300.0, -2200.0, 2600.0, 26.0], [zr + 2300.0, zr + 7000.0, -4500.0, 5500.0, 64.0]]:
		var st: float = part[4]
		var nx: int = int((float(part[3]) - float(part[2])) / st) + 1
		var nz: int = int((float(part[1]) - float(part[0])) / st) + 1
		var v := PackedVector3Array()
		var uv := PackedVector2Array()
		var idx := PackedInt32Array()
		var base_x: float = track.sample(track.max_s()).origin.x
		for j: int in nz:
			var z: float = -(float(part[0]) + j * st)
			for i: int in nx:
				var x: float = base_x + float(part[2]) + i * st
				v.append(Vector3(x, _far_y(x, z), z))
				uv.append(Vector2(999.0, 0.0))
		for j: int in nz - 1:
			for i: int in nx - 1:
				var a: int = j * nx + i
				idx.append_array(PackedInt32Array([a, a + nx, a + 1, a + 1, a + nx, a + nx + 1]))
		var n := PackedVector3Array()
		n.resize(v.size())
		for j: int in nz:
			for i: int in nx:
				var a: int = j * nx + i
				var l: Vector3 = v[j * nx + maxi(i - 1, 0)]
				var r: Vector3 = v[j * nx + mini(i + 1, nx - 1)]
				var b: Vector3 = v[maxi(j - 1, 0) * nx + i]
				var f: Vector3 = v[mini(j + 1, nz - 1) * nx + i]
				n[a] = (r - l).cross(f - b).normalized()
		var arr: Array = []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = v
		arr[Mesh.ARRAY_NORMAL] = n
		arr[Mesh.ARRAY_TEX_UV] = uv
		arr[Mesh.ARRAY_INDEX] = idx
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		m.surface_set_material(0, mat)
		var mi := MeshInstance3D.new()
		mi.mesh = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)


# ---------------------------------------------------------------- scatter

func _leaf(tex: String, a: Color, b: Color, cut: float, through: float, gloss: float, sway: float) -> ShaderMaterial:
	var m: ShaderMaterial = SliceAssets.shader("leaf")
	m.set_shader_parameter("albedo_tex", SliceAssets.tex(tex))
	m.set_shader_parameter("normal_tex", SliceAssets.tex(tex + "_n"))
	m.set_shader_parameter("tint", a)
	m.set_shader_parameter("tint_b", b)
	m.set_shader_parameter("cut", cut)
	m.set_shader_parameter("through", through)
	m.set_shader_parameter("gloss", gloss)
	m.set_shader_parameter("sway", sway)
	return m


func _solid(tex: String, tint: Color, keep: float, gain: float, dust: float) -> ShaderMaterial:
	var m: ShaderMaterial = SliceAssets.shader("prop")
	m.set_shader_parameter("albedo_tex", SliceAssets.tex(tex))
	m.set_shader_parameter("normal_tex", SliceAssets.tex(tex + "_n"))
	m.set_shader_parameter("arm_tex", SliceAssets.tex(tex + "_r"))
	m.set_shader_parameter("tint", tint)
	m.set_shader_parameter("keep_colour", keep)
	m.set_shader_parameter("gain", gain)
	m.set_shader_parameter("top_dust", dust)
	m.set_shader_parameter("sea_level", sea_y)
	return m


## ends: visibility end of each LOD in metres; shadow: which LOD stands in as the shadow caster (-1 none).
func _kind(key: String, meshes: Array, mats: Array, ends: Array, shadow: int, cuts: Array = []) -> void:
	var ms: Array[ArrayMesh] = []
	for m: ArrayMesh in (_cuts(meshes[0], cuts) if not cuts.is_empty() else []):
		m.surface_set_material(0, mats[0])
		ms.append(m)
	for id: String in (meshes if cuts.is_empty() else []):
		if not SliceAssets.has_mesh(id):
			push_warning("Slice: no mesh %s yet" % id)
			return
		var m: ArrayMesh = SliceAssets.mesh(id).duplicate() as ArrayMesh
		for i: int in m.get_surface_count():
			var n: String = m.surface_get_name(i)
			m.surface_set_material(i, mats[0] if mats.size() == 1 else _pick_mat(n, mats))
		ms.append(m)
	_kinds[key] = {"lods": ms, "ends": ends, "shadow": shadow}


## Copies of a solid mesh cut to about these triangle counts, from the LOD indices stored in its cache file.
## MultiMesh picks one engine LOD for a whole chunk, so boulders need separate meshes by distance.
func _cuts(id: String, tris: Array) -> Array:
	var src: ArrayMesh = SliceAssets.mesh(id)
	var arr: Array = src.surface_get_arrays(0)
	var info: Dictionary = RenderingServer.mesh_get_surface(src.get_rid(), 0)
	var small: bool = (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() <= 65536
	var sets: Array[PackedInt32Array] = [arr[Mesh.ARRAY_INDEX]]
	for l: Dictionary in info.get("lods", []):
		var raw: PackedByteArray = l["index_data"]
		var ix := PackedInt32Array()
		if small:
			ix.resize(raw.size() / 2)
			for i: int in ix.size():
				ix[i] = raw.decode_u16(i * 2)
		else:
			ix = raw.to_int32_array()
		sets.append(ix)
	var out: Array = []
	var said: Array = []
	for want: int in tris:
		var best: PackedInt32Array = sets[0]
		for ix: PackedInt32Array in sets:
			if absf(log(ix.size() / 3.0 / want)) < absf(log(best.size() / 3.0 / want)):
				best = ix
		var st := SurfaceTool.new() # drops the vertices this cut no longer uses
		var used := {}
		var a2: Array = arr.duplicate()
		var keep := PackedInt32Array()
		var ni := PackedInt32Array()
		for i: int in best:
			if not used.has(i):
				used[i] = keep.size()
				keep.append(i)
			ni.append(used[i])
		for c: int in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_COLOR]:
			if arr[c] != null:
				var from: Variant = arr[c]
				var to: Variant = from.duplicate()
				to.resize(keep.size())
				for i: int in keep.size():
					to[i] = from[keep[i]]
				a2[c] = to
		a2[Mesh.ARRAY_TANGENT] = null
		a2[Mesh.ARRAY_INDEX] = ni
		st.create_from_arrays(a2)
		st.generate_tangents()
		out.append(st.commit())
		said.append(ni.size() / 3)
	print("slice_cuts ", id, " ", said)
	return out


func _pick_mat(n: String, mats: Array) -> Material:
	for e: Variant in mats:
		if e is Array and n.contains(e[0]):
			return e[1]
	return mats[-1][1]


func _define_kinds() -> void:
	var w := Color(1.0, 1.0, 1.0)
	# broad grey-green coast shrub, narrow silver shrub, heath, weeds
	var a: ShaderMaterial = _leaf("shrub04", Color(0.78, 0.86, 0.60), Color(1.0, 0.92, 0.66), 0.0, 0.42, 0.50, 0.05)
	var b: ShaderMaterial = _leaf("shrub02", Color(0.92, 0.98, 0.80), Color(1.05, 0.98, 0.78), 0.0, 0.40, 0.62, 0.07)
	for i: int in 3:
		_kind("bushA%d" % i, ["bushA%d_l0" % i, "bushA%d_l1" % i, "bushA%d_l2" % i, "bushA%d_l3" % i], [a], [9.0, 26.0, 70.0, 300.0], 3)
	for i: int in 2:
		_kind("bushB%d" % i, ["bushB%d_l0" % i, "bushB%d_l1" % i, "bushB%d_l2" % i, "bushB%d_l3" % i], [b], [9.0, 24.0, 60.0, 240.0], 3)
	var heath: ShaderMaterial = _leaf("heath", Color(0.82, 1.0, 0.66), Color(0.95, 1.05, 0.62), 0.55, 0.38, 0.75, 0.05)
	for i: int in 3:
		_kind("heath%d" % i, ["heath%d_l0" % i, "heath%d_l1" % i, "heath%d_l2" % i], [heath], [7.0, 18.0, 90.0], 2)
	_kind("weedA", ["weedA0_l0", "weedA0_l1"], [_leaf("shrub03", Color(0.80, 0.78, 0.55), Color(0.80, 0.82, 0.48), 0.5, 0.42, 0.6, 0.05)], [12.0, 60.0], -1)
	_kind("weedB", ["weedB0_l0", "weedB0_l1"], [_leaf("weed2", w, Color(1.2, 1.0, 0.7), 0.4, 0.5, 0.55, 0.02)], [12.0, 50.0], -1)
	var bark: ShaderMaterial = _solid("trunk", Color(1.0, 0.95, 0.88), 0.5, 1.5, 0.0)
	var limb: ShaderMaterial = _solid("branch", Color(1.0, 0.95, 0.88), 0.5, 1.3, 0.0)
	var frond: ShaderMaterial = _leaf("frond", Color(0.62, 0.74, 0.45), Color(0.86, 0.82, 0.50), 0.38, 0.45, 0.60, 0.16)
	_kind("tree", ["tree0_l0", "tree0_l1", "tree0_l2", "tree0_l3"], [["leaf", frond], ["trunk", bark], ["branch", limb]], [14.0, 48.0, 150.0, 1500.0], 3)
	var dark: ShaderMaterial = _leaf("shrub04", Color(0.42, 0.47, 0.30), Color(0.62, 0.56, 0.36), 0.0, 0.18, 0.7, 0.03)
	for i: int in 3:
		_kind("thicket%d" % i, ["bushA%d_l3" % i], [dark], [1100.0], -1)
	_kind("rockA", ["rockA"], [_solid("boulder1", Color(1.0, 0.95, 0.88), 0.35, 1.15, 0.6)], [14.0, 45.0, 140.0, 600.0], 3, [12000, 3000, 700, 160])
	_kind("rockB", ["rockB"], [_solid("boulder2", Color(0.98, 0.95, 0.90), 0.30, 1.15, 0.6)], [14.0, 45.0, 140.0, 600.0], 3, [12000, 3000, 700, 160])
	_kind("cliffA", ["cliffA"], [_solid("cliff1", Color(0.98, 0.95, 0.90), 0.35, 1.30, 0.7)], [2500.0], 0)
	_kind("cliffB", ["cliffB"], [_solid("mountain", Color(0.98, 0.95, 0.90), 0.30, 1.15, 0.7)], [2500.0], 0)


func _put(key: String, xf: Transform3D, chunk: int) -> void:
	if not _kinds.has(key):
		return
	var k: String = "%s|%d" % [key, chunk]
	if not _batches.has(k):
		_batches[k] = []
	(_batches[k] as Array).append([xf, Color(_rng.randf(), _rng.randf(), 0.0, 0.0)])


func _slope_at(s: float, x: float) -> Vector3:
	var a: Vector3 = track.ground_point(s, x)
	var b: Vector3 = track.ground_point(s, x + 0.8)
	var c: Vector3 = track.ground_point(s + 1.5, x)
	var n: Vector3 = (b - a).cross(c - a).normalized()
	return n if n.y > 0.0 else -n


## Stand a thing on the ground at (s, x), leaning part-way to the slope.
func _stand(s: float, x: float, scale: float, follow: float, sink: float) -> Transform3D:
	var up: Vector3 = Vector3.UP.lerp(_slope_at(s, x), follow).normalized()
	var fwd := Vector3.FORWARD.rotated(Vector3.UP, _rng.randf() * TAU)
	var b := Basis.looking_at((fwd - up * fwd.dot(up)).normalized(), up)
	b = b.scaled_local(Vector3(scale * _rng.randf_range(0.9, 1.12), scale * _rng.randf_range(0.85, 1.12), scale * _rng.randf_range(0.9, 1.12)))
	return Transform3D(b, track.ground_point(s, x) - up * sink)


func _plants() -> void:
	var edge: float = track.half_width(0.0) + track.shoulder(0.0)
	var s_from: float = s0 - 40.0
	var s_to: float = s1 + 420.0
	var s: float = s_from
	while s < s_to:
		var chunk: int = int(floorf(s / CHUNK))
		for side: float in [-1.0, 1.0]:
			# clumps follow noise, so thickets and gaps form instead of an even sprinkle
			for i: int in 15:
				var ds: float = _rng.randf() * 6.0
				var d: float = edge + 1.5 + pow(_rng.randf(), 1.7) * (75.0 if side < 0.0 else 58.0)
				var g: Vector3 = track.ground_point(s + ds, side * d)
				var thick: float = _noise.get_noise_2d(g.x * 0.035, g.z * 0.035) + _noise.get_noise_2d(g.x * 0.15, g.z * 0.15) * 0.4
				if g.y < sea_y + 2.6 or thick < _rng.randf_range(-0.28, 0.16):
					continue
				var roll: float = _rng.randf() + thick * 0.3
				var near: float = smoothstep(edge + 1.0, edge + 7.0, d)
				if roll > 0.62 and near > 0.35:
					var big: float = lerpf(0.55, 1.75, _rng.randf() * near)
					_put("bushA%d" % _rng.randi_range(0, 2), _stand(s + ds, side * d, big, 0.35, 0.05), chunk)
					if big > 1.0: # skirt of smaller growth so big shrubs sit in the ground
						for k: int in 2:
							_put("heath%d" % _rng.randi_range(0, 2), _stand(s + ds + _rng.randf_range(-1.6, 1.6), side * (d + _rng.randf_range(-1.6, 1.6)), _rng.randf_range(0.9, 1.6), 0.5, 0.03), chunk)
				elif roll > 0.36:
					_put("bushB%d" % _rng.randi_range(0, 1), _stand(s + ds, side * d, _rng.randf_range(0.5, 1.3) * lerpf(0.7, 1.0, near), 0.4, 0.04), chunk)
				else:
					_put("heath%d" % _rng.randi_range(0, 2), _stand(s + ds, side * d, _rng.randf_range(0.8, 1.9), 0.5, 0.03), chunk)
			for i: int in 7:
				var d2: float = edge + 0.35 + pow(_rng.randf(), 1.5) * 7.0
				var small: bool = _rng.randf() < 0.45 # broad leaves stay hand-sized
				_put("weedB" if small else "weedA", _stand(s + _rng.randf() * 6.0, side * d2, _rng.randf_range(0.6, 1.35) * (0.32 if small else 1.0), 0.6, 0.01), chunk)
		# trees: inland groups, a few survivors on the seaward slope
		for i: int in 16:
			var df: float = _rng.randf_range(60.0, 560.0)
			var gf: Vector3 = track.ground_point(s, -df)
			var gully: float = _noise.get_noise_2d(gf.x * 0.012, gf.z * 0.012)
			if gully > _rng.randf_range(-0.15, 0.25):
				_put("thicket%d" % (i % 3), _stand(s + _rng.randf() * 6.0, -df, _rng.randf_range(1.6, 4.2), 0.4, 0.2), int(floorf(s / 96.0)) + 5000)
			elif gully > 0.0 and _rng.randf() < 0.12:
				_put("tree", _stand(s, -df, _rng.randf_range(0.24, 0.45), 0.1, 0.15), int(floorf(s / 48.0)) + 9000)
		if _rng.randf() < 0.55:
			var dt: float = _rng.randf_range(15.0, 95.0)
			_put("tree", _stand(s, -dt, _rng.randf_range(0.26, 0.48), 0.1, 0.12), chunk)
		for i: int in 14: # low scrub down the seaward slope to the tide line
			var dx: float = _rng.randf_range(24.0, 210.0)
			var gx: Vector3 = track.ground_point(s, dx)
			if gx.y > sea_y + 1.8 and _noise.get_noise_2d(gx.x * 0.016, gx.z * 0.016) > _rng.randf_range(-0.30, 0.18):
				_put("thicket%d" % (i % 3), _stand(s + _rng.randf() * 6.0, dx, _rng.randf_range(0.9, 2.4), 0.5, 0.15), int(floorf(s / 96.0)) + 7000)
		if _rng.randf() < 0.07:
			_put("tree", _stand(s, _rng.randf_range(16.0, 30.0), _rng.randf_range(0.20, 0.30), 0.1, 0.12), chunk)
		s += 6.0


func _rocks() -> void:
	var s: float = s0 - 40.0
	while s < s1 + 900.0:
		var chunk: int = int(floorf(s / CHUNK))
		var near: bool = s < s1 + 200.0
		# cut bank and outcrops inland
		for i: int in (3 if near else 0):
			var d: float = _rng.randf_range(11.5, 60.0)
			var side: float = -1.0 if _rng.randf() < 0.6 else 1.0
			var key: String = "rockA" if _rng.randf() < 0.55 else "rockB"
			var sc: float = lerpf(0.3, 2.3, pow(_rng.randf(), 2.5))
			_put(key, _stand(s + _rng.randf() * 8.0, side * d, sc, 0.7, 0.28 * sc), chunk)
		# shore: find where the slope meets the water, then break it up with outcrops and boulders
		var x: float = 20.0
		while x < 260.0 and track.ground_point(s, x).y > sea_y + 0.6:
			x += 2.0
		if x < 260.0:
			for i: int in 2:
				if _rng.randf() < 0.62:
					var sc: float = _rng.randf_range(0.8, 2.0)
					_put("rockB" if _rng.randf() < 0.6 else "rockA", _stand(s + _rng.randf() * 8.0, x + _rng.randf_range(-9.0, 6.0), sc * 3.4, 0.35, 0.55 * sc), chunk)
			for i: int in 9:
				var sc2: float = lerpf(0.5, 3.4, pow(_rng.randf(), 2.0))
				_put("rockA" if _rng.randf() < 0.5 else "rockB", _stand(s + _rng.randf() * 8.0, x + _rng.randf_range(-14.0, 14.0), sc2, 0.5, 0.25 * sc2), chunk)
			if _rng.randf() < 0.10: # offshore stacks
				for k: int in 4:
					_put("rockB" if k % 2 == 0 else "rockA", _stand(s + _rng.randf_range(-6.0, 6.0), x + _rng.randf_range(16.0, 34.0), _rng.randf_range(2.5, 7.0), 0.0, -3.2), chunk)
		s += 8.0


func _flush() -> void:
	for k: String in _batches:
		var kind: Dictionary = _kinds[k.get_slice("|", 0)]
		var list: Array = _batches[k]
		var mid := Vector3.ZERO
		for e: Array in list:
			mid += (e[0] as Transform3D).origin / list.size()
		var start: float = 0.0
		var stand_in: int = int(kind["shadow"])
		var count: int = (kind["lods"] as Array).size()
		for n: int in count + (1 if stand_in >= 0 else 0):
			var l: int = n if n < count else stand_in
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_custom_data = true
			mm.mesh = kind["lods"][l]
			mm.instance_count = list.size()
			for i: int in list.size():
				var xf: Transform3D = list[i][0]
				xf.origin -= mid
				mm.set_instance_transform(i, xf)
				mm.set_instance_custom_data(i, list[i][1])
			var mi := MultiMeshInstance3D.new()
			mi.multimesh = mm
			mi.position = mid
			if n < count:
				mi.visibility_range_begin = start
				mi.visibility_range_end = float(kind["ends"][l])
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				start = float(kind["ends"][l])
			else: # one cheap mesh casts for every LOD
				mi.visibility_range_end = 45.0 if k.begins_with("heath") else 100.0
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
			mi.add_to_group("slice_" + k.get_slice("|", 0).rstrip("0123456789") + ("" if n < count else "_shadow"))
			add_child(mi)
	_batches.clear()


# ---------------------------------------------------------------- grass

## A tuft of curved blades. Fewer, wider blades for the far version keep the same cover.
func _tuft(blades: int, width: float, segs: int, sd: int) -> ArrayMesh:
	var r := RandomNumberGenerator.new()
	r.seed = sd
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n: int = 0
	for b: int in blades:
		var a: float = r.randf() * TAU
		var root := Vector3(cos(a), 0.0, sin(a)) * sqrt(r.randf()) * 0.17
		var dir := Vector3(cos(a + r.randf_range(-0.9, 0.9)), 0.0, sin(a + r.randf_range(-0.9, 0.9))).normalized()
		var side := Vector3(-dir.z, 0.0, dir.x).rotated(Vector3.UP, r.randf_range(-0.7, 0.7))
		var hgt: float = lerpf(0.12, 0.46, pow(r.randf(), 1.4))
		var arc: float = r.randf_range(0.25, 1.05) * hgt
		var g: float = r.randf()
		var dead: float = r.randf()
		var wd: float = width * r.randf_range(0.7, 1.3)
		for i: int in segs + 1:
			var u: float = float(i) / segs
			var p: Vector3 = root + Vector3.UP * hgt * (u - 0.25 * u * u * arc / hgt) + dir * arc * u * u
			var nn: Vector3 = (dir * -1.0 + Vector3.UP * (0.3 + u)).normalized()
			st.set_normal(nn)
			st.set_color(Color(u, g, dead))
			st.add_vertex(p - side * wd * 0.5 * (1.0 - u * 0.92))
			st.set_normal(nn)
			st.set_color(Color(u, g, dead))
			st.add_vertex(p + side * wd * 0.5 * (1.0 - u * 0.92))
			if i > 0:
				for q: int in [-2, -1, 0, -1, 1, 0]:
					st.add_index(n + i * 2 + q)
		n += (segs + 1) * 2
	return st.commit()


func _grass() -> void:
	var mat: ShaderMaterial = SliceAssets.shader("blade")
	var meshes: Array = [[], [], []]
	for v: int in 3:
		for l: int in 3:
			var m: ArrayMesh = _tuft([26, 11, 5][l], [0.0092, 0.019, 0.042][l], [3, 2, 1][l], 70 + v)
			m.surface_set_material(0, mat)
			(meshes[l] as Array).append(m)
	var edge: float = track.half_width(0.0) + track.shoulder(0.0)
	var step: float = 12.0
	var s: float = s0 - 24.0
	while s < s1 + 220.0:
		for side: float in [-1.0, 1.0]:
			# two rings of density: thick by the road, thinner and larger further out
			for ring: Array in [[0.05, 3.6, 1700], [3.6, 11.0, 1900], [11.0, 28.0, 1100]]:
				var lists: Array = [[], [], []]
				var mid: Vector3 = track.ground_point(s + step * 0.5, side * (edge + (float(ring[0]) + float(ring[1])) * 0.5))
				for i: int in int(ring[2]):
					var ss: float = s + _rng.randf() * step
					var d: float = edge + _rng.randf_range(ring[0], ring[1])
					var g: Vector3 = track.ground_point(ss, side * d)
					var cover: float = 0.62 + _noise.get_noise_2d(g.x * 0.09, g.z * 0.09) * 0.9 + _noise.get_noise_2d(g.x * 0.5, g.z * 0.5) * 0.35
					cover *= smoothstep(edge - 0.1, edge + 1.5, d + _noise.get_noise_1d(ss * 0.12 + side * 7.0) * 1.3)
					if _rng.randf() > cover:
						continue
					var sc: float = _rng.randf_range(0.55, 1.25) * lerpf(0.62, 1.25, smoothstep(edge, edge + 5.0, d)) * (0.75 + cover * 0.4)
					var b := Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(sc, sc * _rng.randf_range(0.8, 1.3), sc))
					(lists[i % 3] as Array).append(Transform3D(b, g - mid - Vector3.UP * 0.015))
				for v: int in 3:
					var list: Array = lists[v]
					if list.is_empty():
						continue
					var start: float = 0.0
					for l: int in 3:
						var mm := MultiMesh.new()
						mm.transform_format = MultiMesh.TRANSFORM_3D
						mm.use_custom_data = true
						mm.mesh = meshes[l][v]
						mm.instance_count = list.size()
						for i: int in list.size():
							mm.set_instance_transform(i, list[i])
							mm.set_instance_custom_data(i, Color(fposmod(i * 0.618034, 1.0), fposmod(i * 0.754878, 1.0), 0.0, 0.0))
						var mi := MultiMeshInstance3D.new()
						mi.multimesh = mm
						mi.position = mid
						mi.visibility_range_begin = start
						mi.visibility_range_end = [11.0, 32.0, 125.0][l]
						start = mi.visibility_range_end
						mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
						mi.add_to_group("slice_grass%d" % l)
						add_child(mi)
		s += step


# ---------------------------------------------------------------- rail, poles, wires

## W-beam guard rail on the seaward side: pressed section, laps every 4 m, timber posts with block-outs.
func _rail() -> void:
	var prof := PackedVector2Array() # depth toward the road, height
	for i: int in 25:
		var u: float = i / 24.0
		prof.append(Vector2(0.041 - 0.041 * cos(u * TAU * 2.0) - (0.012 if i == 0 or i == 24 else 0.0), 0.312 * u))
	var x0: float = track.half_width(0.0) + track.shoulder(0.0) + 0.42
	var steel: ShaderMaterial = SliceAssets.shader("steel")
	var post: StandardMaterial3D = StandardMaterial3D.new()
	post.albedo_texture = SliceAssets.tex("branch")
	post.albedo_color = Color(1.35, 1.25, 1.12)
	post.normal_enabled = true
	post.normal_texture = SliceAssets.tex("branch_n")
	post.roughness = 0.95
	post.uv1_triplanar = true
	post.uv1_scale = Vector3(1.6, 0.5, 1.6)
	var s: float = s0 - 60.0
	while s < s1 + 500.0:
		var o: Vector3 = track.sample(s + 32.0).origin
		var v := PackedVector3Array()
		var n := PackedVector3Array()
		var uv := PackedVector2Array()
		var col := PackedColorArray()
		var idx := PackedInt32Array()
		var rows: int = 32
		for r: int in rows + 1:
			var ss: float = s + r * 2.0
			var t: Transform3D = track.sample(ss)
			var g: Vector3 = track.ground_point(ss, x0)
			var sag: float = _noise.get_noise_1d(ss * 0.35) * 0.035
			var push: float = _noise.get_noise_1d(ss * 0.21 + 50.0) * 0.05
			for i: int in prof.size():
				var a: Vector2 = prof[maxi(i - 1, 0)]
				var b: Vector2 = prof[mini(i + 1, prof.size() - 1)]
				var tn := Vector2(b.y - a.y, a.x - b.x).normalized()
				v.append(g - t.basis.x * (prof[i].x + 0.12 + push) + Vector3.UP * (0.43 + sag + prof[i].y) - o)
				n.append((t.basis.x * -tn.x + Vector3.UP * tn.y).normalized())
				uv.append(Vector2(ss, prof[i].y))
				col.append(Color(0.0, lerpf(0.55, 1.0, prof[i].x / 0.082), 0.0))
		var w: int = prof.size()
		for r: int in rows:
			for i: int in w - 1:
				var a: int = r * w + i
				idx.append_array(PackedInt32Array([a, a + w, a + 1, a + 1, a + w, a + w + 1]))
		var arr: Array = []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = v
		arr[Mesh.ARRAY_NORMAL] = n
		arr[Mesh.ARRAY_TEX_UV] = uv
		arr[Mesh.ARRAY_COLOR] = col
		arr[Mesh.ARRAY_INDEX] = idx
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		m.surface_set_material(0, steel)
		var mi := MeshInstance3D.new()
		mi.mesh = m
		mi.position = o
		add_child(mi)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = _post_mesh(post)
		mm.instance_count = rows
		for r: int in rows:
			var ss: float = s + r * 2.0 + 1.0
			var t: Transform3D = track.sample(ss)
			var bs := Basis(Vector3.UP, atan2(-t.basis.z.x, -t.basis.z.z) + PI).rotated(t.basis.z.normalized(), _rng.randf_range(-0.03, 0.03))
			mm.set_instance_transform(r, Transform3D(bs, track.ground_point(ss, x0 + 0.13) - o + Vector3.UP * _rng.randf_range(-0.04, 0.03)))
		var pi := MultiMeshInstance3D.new()
		pi.multimesh = mm
		pi.position = o
		add_child(pi)
		s += rows * 2.0


func _post_mesh(mat: Material) -> ArrayMesh:
	var st := SurfaceTool.new()
	for b: Array in [[Vector3(0.15, 1.05, 0.19), Vector3(0.0, 0.29, 0.0)], [Vector3(0.15, 0.36, 0.15), Vector3(-0.15, 0.59, 0.0)]]:
		var bm := BoxMesh.new()
		bm.size = b[0]
		st.append_from(_bevel(b[0] as Vector3, 0.012), 0, Transform3D(Basis.IDENTITY, b[1] as Vector3))
	st.generate_tangents()
	var m: ArrayMesh = st.commit()
	m.surface_set_material(0, mat)
	return m


## Box with chamfered edges, so corners catch light.
func _bevel(size: Vector3, r: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hull := PackedVector3Array()
	var h: Vector3 = size * 0.5
	for sx: float in [-1.0, 1.0]:
		for sy: float in [-1.0, 1.0]:
			for sz: float in [-1.0, 1.0]:
				hull.append(Vector3(sx * (h.x - r), sy * (h.y - r), sz * h.z))
				hull.append(Vector3(sx * (h.x - r), sy * h.y, sz * (h.z - r)))
				hull.append(Vector3(sx * h.x, sy * (h.y - r), sz * (h.z - r)))
	var shape := ConvexPolygonShape3D.new()
	shape.points = hull
	var tri: PackedVector3Array = shape.get_debug_mesh().get_faces() # may be lines only; handled below
	if tri.is_empty():
		var bm := BoxMesh.new()
		bm.size = size
		st.append_from(bm, 0, Transform3D.IDENTITY)
		return st.commit()
	for i: int in range(0, tri.size(), 3):
		var nn: Vector3 = (tri[i + 2] - tri[i]).cross(tri[i + 1] - tri[i]).normalized()
		for k: int in 3:
			st.set_normal(nn)
			st.set_uv(Vector2(tri[i + k].z + tri[i + k].x, tri[i + k].y))
			st.add_vertex(tri[i + k])
	return st.commit()


## Utility line on the inland side with sagging conductors.
func _poles() -> void:
	var wood: ShaderMaterial = _solid("pole", Color(1.0, 0.96, 0.9), 0.6, 1.0, 0.0)
	var bits: ShaderMaterial = _solid("polebits", Color.WHITE, 0.8, 1.0, 0.0)
	var k: float = 1.42
	var x: float = -(track.half_width(0.0) + track.shoulder(0.0) + 4.6)
	var tops: Array[Transform3D] = []
	var s: float = s0 - 90.0
	var i: int = 0
	while s < s1 + 700.0:
		var g: Vector3 = track.ground_point(s, x)
		var t: Transform3D = track.sample(s)
		var b := Basis(Vector3.UP, atan2(-t.basis.z.x, -t.basis.z.z) + PI)
		b = b.rotated(b.z, _rng.randf_range(-0.035, 0.035)).rotated(b.x, _rng.randf_range(-0.025, 0.025))
		var xf := Transform3D(b.scaled_local(Vector3.ONE * k), g - Vector3.UP * 0.5)
		var id: String = "pole%d" % [2, 2, 3, 2, 1][i % 5]
		if SliceAssets.has_mesh(id):
			var m: ArrayMesh = SliceAssets.mesh(id).duplicate() as ArrayMesh
			for q: int in m.get_surface_count():
				m.surface_set_material(q, bits if m.surface_get_name(q).contains("pieces") else wood)
			var mi := MeshInstance3D.new()
			mi.mesh = m
			mi.transform = xf
			add_child(mi)
		tops.append(xf)
		s += 46.0
		i += 1
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	for p: int in tops.size() - 1:
		for a: Vector3 in [Vector3(-0.48, 6.0, 0.0), Vector3(-0.16, 6.0, 0.0), Vector3(0.16, 6.0, 0.0), Vector3(0.48, 6.0, 0.0), Vector3(-0.24, 4.95, 0.0), Vector3(0.24, 4.95, 0.0), Vector3(0.07, 3.95, 0.0)]:
			var p0: Vector3 = tops[p] * a
			var p1: Vector3 = tops[p + 1] * a
			var sag: float = 0.75 + (6.0 - a.y) * 0.18 + _rng.randf() * 0.22
			var first: int = v.size()
			for q: int in 13:
				var u: float = q / 12.0
				var w: Vector3 = p0.lerp(p1, u) - Vector3.UP * sag * 4.0 * u * (1.0 - u)
				for e: float in [-1.0, 1.0]:
					v.append(w)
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
	var wm := ArrayMesh.new()
	wm.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	wm.surface_set_material(0, SliceAssets.shader("wire"))
	var wi := MeshInstance3D.new()
	wi.name = "Wires"
	wi.mesh = wm
	wi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(wi)
