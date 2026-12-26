class_name RoadTrack
extends Node3D
## Deterministic procedural road. Same venue + length + seed always gives the same road.
##
## The heading never strays past the venue limit (under 90 degrees from -Z), so the road always
## advances and can never cross itself. Terrain uses the true road normal out to NEAR metres and
## world X beyond that. Rows therefore never fold over each other, and terrain cannot cover the road.

const ROAD_LAYER := 1 << 9     ## render layer of the road and its verges, for the headlight pool of the player
const DS := 2.0                 ## spacing of the sampled centre line
const ROW_STEP := 2             ## centre-line samples per mesh row (4 m rows)
const MARGIN_BACK := 500.0      ## road that exists before s = 0
const MARGIN_FRONT := 1100.0    ## road that exists after s = length
const CHUNK := 128.0            ## metres of road per mesh chunk
const NEAR := 25.0
const MIN_RADIUS := 45.0
const CREST_FLANK := 72.0       ## metres over which the climb to a crest begins and the fall after it ends
const MAX_GRADE := 0.10
const SEA_BELOW := 3.0          ## metres of dry land the lowest point of the road keeps above the sea
const RUMBLE := 4.9             ## length of one group of white bars painted across the road
const START_LINE_S := 30.0      ## grid forms up on s = 0..26, just behind the line
const KEEP := -1.0              ## side of the road (sign of x) that the race and its traffic keep to: -1 left, 1 right. Every lane, post and board reads it
const OBSTACLE_BUCKET := 25.0
const REAL_LAMPS := 6

var length: float = 0.0
var venue: Dictionary = {}
var track_seed: int = 0
## Cross streets (s values). Only venues with "crossing_every" have any.
var crossings: PackedFloat32Array = PackedFloat32Array()
## Middle of each crest (s values). Traffic should not hide just past these.
var crests: PackedFloat32Array = PackedFloat32Array()
## Start of each group of white bars painted across the road before bends and crossings (s values). Paint only.
var rumbles: PackedFloat32Array = PackedFloat32Array()
## Middle of each fuel station (s values), on the side the riders keep to. See RoadsideStops.
var stops: PackedFloat32Array = PackedFloat32Array()
var stop_frames: Array[Transform3D] = [] ## from the world to the road's frame at each of them
var stops_kept_free: bool = true ## nothing solid is taken on the ground of a station; off only while the station itself is built
## Set to false before build() if the caller supplies its own WorldEnvironment and sun.
var create_atmosphere: bool = true
## For Graphics.apply(preset, track.world_environment, track.sun, track.venue).
var world_environment: WorldEnvironment = null
var sun: DirectionalLight3D = null
var scenery: Scenery = null
var build_ms: int = 0

var _hw: float = 6.0
var _sh: float = 2.0
var _count: int = 0
var _pos: PackedVector3Array = PackedVector3Array()
var _tan: PackedVector3Array = PackedVector3Array()
var _heading: PackedFloat32Array = PackedFloat32Array()
var _curv: PackedFloat32Array = PackedFloat32Array()
var _grade: PackedFloat32Array = PackedFloat32Array()
var _bank: PackedFloat32Array = PackedFloat32Array()

var _rows: int = 0
var _rings: PackedFloat32Array = PackedFloat32Array()
var _terrain: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array()]
var _side_wall: Array[PackedFloat32Array] = [PackedFloat32Array(), PackedFloat32Array()]

var _smooth: PackedFloat32Array = PackedFloat32Array() ## road height with the crests and dips averaged out, per sample
var _cape: float = -1.0e6       ## road position of the high headland on the coast
var _obstacles: Dictionary[int, Array] = {}
var _road_mat: ShaderMaterial = null
var _lamp_nodes: Array[OmniLight3D] = []
var _n_a: FastNoiseLite = null
var _n_b: FastNoiseLite = null


# ---------------------------------------------------------------- public API

func build(p_venue: Dictionary, length_m: float, p_seed: int) -> void:
	var t0: int = Time.get_ticks_msec()
	for c: Node in get_children():
		remove_child(c)
		c.queue_free()
	_obstacles.clear()
	_lamp_nodes.clear()
	world_environment = null
	sun = null
	venue = p_venue.duplicate()
	length = maxf(length_m, 200.0)
	track_seed = p_seed
	_sh = float(venue.get("shoulder", 2.0))
	_n_a = _make_noise(p_seed + 11)
	_n_b = _make_noise(p_seed + 23)

	_build_centre_line()
	_smooth_heights()
	if venue.has("sea_level"): # as near as the road's own hills allow: they span about 20 m, and the sea is flat
		var lowest: float = INF
		for p: Vector3 in _pos:
			lowest = minf(lowest, p.y)
		venue["sea_level"] = lowest - SEA_BELOW
	_place_crossings()
	_place_rumbles()
	stops = RoadsideStops.find(self)
	stop_frames.assign(Array(stops).map(func(at: float) -> Transform3D: return sample(at).affine_inverse()))
	_build_terrain_points()
	_build_meshes()
	if String(venue.get("terrain", "")) == "coast":
		_build_sea()
	if create_atmosphere:
		_build_atmosphere()
	scenery = Scenery.new()
	scenery.name = "Scenery"
	add_child(scenery)
	scenery.populate(self)
	_build_real_lamps()
	build_ms = Time.get_ticks_msec() - t0


## Surface point at s on the centre line: -Z along the road, Y the road normal, X to the right.
## Offset by basis.x * x to move across the road; pavement and shoulders are one flat banked plane.
func sample(s: float) -> Transform3D:
	if _count < 2:
		return Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, -s))
	var f: float = (s + MARGIN_BACK) / DS
	var i: int = clampi(int(floorf(f)), 0, _count - 2)
	var t: float = f - float(i)
	var over: float = 0.0
	if t < 0.0:
		over = t * DS
		t = 0.0
	elif t > 1.0:
		over = (t - 1.0) * DS
		t = 1.0
	var p0: Vector3 = _pos[i]
	var p1: Vector3 = _pos[i + 1]
	var p: Vector3 = p0.bezier_interpolate(p0 + _tan[i] * (DS / 3.0), p1 - _tan[i + 1] * (DS / 3.0), p1, t)
	var b: Basis = _basis_from(lerpf(_heading[i], _heading[i + 1], t),
			lerpf(_grade[i], _grade[i + 1], t), lerpf(_bank[i], _bank[i + 1], t))
	return Transform3D(b, p - b.z * over)


## 1/m, positive bends right.
func curvature(s: float) -> float:
	return _lerp_array(_curv, s)


## Rise per metre along the road.
func grade(s: float) -> float:
	return _lerp_array(_grade, s)


func half_width(_s: float) -> float:
	return _hw


func shoulder(_s: float) -> float:
	return _sh


## Solid things beside the road within r metres of s along the road.
## Each: {s, x, radius, kind, breakable}. Small posts are breakable; trunks, rocks and walls are not.
func obstacles_near(s: float, r: float) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var a: int = int(floorf((s - r) / OBSTACLE_BUCKET))
	var b: int = int(floorf((s + r) / OBSTACLE_BUCKET))
	for k: int in range(a, b + 1):
		if not _obstacles.has(k):
			continue
		for o: Dictionary in _obstacles[k]:
			if absf(float(o["s"]) - s) <= r:
				out.append(o)
	return out


## World point (track space) on the ground at road position (s, x), on or off the pavement.
func ground_point(s: float, x: float) -> Vector3:
	var edge: float = _hw + _sh
	var ax: float = absf(x)
	if ax <= edge or _rows < 2:
		var tr: Transform3D = sample(s)
		return tr.origin + tr.basis.x * x
	var side: int = 1 if x > 0.0 else 0
	var f: float = clampf((s + MARGIN_BACK) / (DS * ROW_STEP), 0.0, float(_rows) - 1.001)
	var row: int = int(f)
	var t: float = f - float(row)
	var rc: int = _rings.size()
	var r: int = 0
	while r < rc - 2 and _rings[r + 1] < ax:
		r += 1
	var u: float = clampf((ax - _rings[r]) / (_rings[r + 1] - _rings[r]), 0.0, 1.0)
	var i0: int = row * rc + r
	var i1: int = i0 + rc
	return _terrain[side][i0].lerp(_terrain[side][i0 + 1], u).lerp(_terrain[side][i1].lerp(_terrain[side][i1 + 1], u), t)


## Height of the ground at (s, x) above or below the road plane: use for tumbles past the shoulder.
func surface_offset(s: float, x: float) -> float:
	if absf(x) <= _hw + _sh:
		return 0.0
	var tr: Transform3D = sample(s)
	return (ground_point(s, x) - tr.origin).dot(tr.basis.y)


## Distance from the centre line to a guardrail on that side (-1 left, 1 right), or INF if there is none.
func barrier_x(s: float, side: int) -> float:
	return _hw + _sh + 0.35 if has_guardrail(s, side) else INF


func has_guardrail(s: float, side: int) -> bool:
	return bool(venue.get("guardrail", false)) and is_drop(s, side)


## True where the land falls away on that side.
func is_drop(s: float, side: int) -> bool:
	var k: int = 1 if side > 0 else 0
	if _side_wall[k].is_empty():
		return false
	var row: int = clampi(int((s + MARGIN_BACK) / (DS * ROW_STEP)), 0, _side_wall[k].size() - 1)
	return _side_wall[k][row] < 0.5


## 1 where the land beside the road rises or lies level on that side, 0 where it falls away. Ready before the land is built.
func wall_at(s: float, side: float) -> float:
	return _wall_amount(String(venue.get("terrain", "flats")), side, s)


## Rain amount 0..1: darkens the road, lowers roughness and fills puddles. Venues set the default.
func set_wetness(amount: float) -> void:
	if _road_mat != null:
		_road_mat.set_shader_parameter("wet", clampf(amount, 0.0, 1.0))


## Registers a solid prop. Scenery calls this while it builds.
func add_obstacle(s: float, x: float, radius: float, kind: String, breakable: bool) -> void:
	if stops_kept_free and RoadsideStops.on_ground(self, s, x, minf(radius, 1.0)):
		return
	var k: int = int(floorf(s / OBSTACLE_BUCKET))
	if not _obstacles.has(k):
		_obstacles[k] = []
	_obstacles[k].append({"s": s, "x": x, "radius": radius, "kind": kind, "breakable": breakable})


## Knocks over a breakable obstacle returned by obstacles_near() and stops reporting it.
func break_obstacle(o: Dictionary) -> void:
	if not bool(o.get("breakable", false)):
		return
	var k: int = int(floorf(float(o["s"]) / OBSTACLE_BUCKET))
	if _obstacles.has(k):
		_obstacles[k].erase(o)
	if scenery != null:
		scenery.knock_down(float(o["s"]), float(o["x"]))


func min_s() -> float:
	return -MARGIN_BACK


func max_s() -> float:
	return length + MARGIN_FRONT


## Road position closest to a world point. The road always advances in -Z, so this is a binary search.
func nearest_s(world: Vector3) -> float:
	if _count < 2:
		return 0.0
	var p: Vector3 = to_local(world) if is_inside_tree() else world
	var lo: int = 0
	var hi: int = _count - 1
	while hi - lo > 1:
		var m: int = (lo + hi) / 2
		if _pos[m].z > p.z:
			lo = m
		else:
			hi = m
	var s: float = float(lo) * DS - MARGIN_BACK
	for k: int in 6:
		var tr: Transform3D = sample(s)
		s += clampf((p - tr.origin).dot(-tr.basis.z), -60.0, 60.0) * 0.8
	return clampf(s, min_s(), max_s())


# ---------------------------------------------------------------- centre line

func _lerp_array(arr: PackedFloat32Array, s: float) -> float:
	if arr.size() < 2:
		return 0.0
	var f: float = clampf((s + MARGIN_BACK) / DS, 0.0, float(arr.size()) - 1.001)
	var i: int = int(f)
	return lerpf(arr[i], arr[i + 1], f - float(i))


func _basis_from(heading: float, g: float, bank: float) -> Basis:
	var pitch: float = atan(g)
	var cp: float = cos(pitch)
	var fwd := Vector3(sin(heading) * cp, sin(pitch), -cos(heading) * cp)
	var right := Vector3(cos(heading), 0.0, sin(heading))
	if bank != 0.0:
		right = right.rotated(fwd, bank)
	return Basis(right, right.cross(fwd), -fwd)


func _pick(rng: RandomNumberGenerator, v: Array) -> float:
	return rng.randf_range(float(v[0]), float(v[1]))


func _build_centre_line() -> void:
	var road: Dictionary = venue["road"]
	var rng := RandomNumberGenerator.new()
	rng.seed = track_seed
	_count = int((length + MARGIN_BACK + MARGIN_FRONT) / DS) + 1
	_curv = PackedFloat32Array()
	_curv.resize(_count)
	_heading = _curv.duplicate()
	_grade = _curv.duplicate()
	_bank = _curv.duplicate()
	_pos = PackedVector3Array()
	_pos.resize(_count)
	_tan = _pos.duplicate()

	# Curvature: straights and eased arcs. Behind the grid and for 160 m past it stays straight.
	var limit: float = deg_to_rad(float(road["heading_limit_deg"]))
	var cur: float = 160.0
	var head: float = 0.0
	var last_sign: float = 1.0 if rng.randf() < 0.5 else -1.0
	var end_s: float = length + MARGIN_FRONT
	while cur < end_s:
		var chained: bool = rng.randf() < float(road.get("s_curve_chance", 0.2))
		cur += rng.randf_range(8.0, 24.0) if chained else _pick(rng, road["straight"])
		var radius: float = maxf(_pick(rng, road["radius"]), MIN_RADIUS)
		var angle: float = deg_to_rad(_pick(rng, road["angle_deg"]))
		var sgn: float = -last_sign if chained or rng.randf() < 0.6 else last_sign
		if absf(head + sgn * angle) > limit:
			sgn = -sgn
		if absf(head + sgn * angle) > limit:
			angle = maxf(limit - absf(head), 0.12)
			sgn = -1.0 if head > 0.0 else 1.0
		last_sign = sgn
		var ease_len: float = clampf(angle * radius * 0.45, 24.0, 90.0)
		var total: float = angle * radius + ease_len
		var i0: int = maxi(int((cur + MARGIN_BACK) / DS), 0)
		var i1: int = mini(int((cur + total + MARGIN_BACK) / DS), _count - 1)
		for i: int in range(i0, i1 + 1):
			var d: float = float(i) * DS - MARGIN_BACK - cur
			_curv[i] = sgn * smoothstep(0.0, ease_len, d) * smoothstep(0.0, ease_len, total - d) / radius
		head += sgn * angle
		cur += total

	# Rolling hills, flattened around the grid and finish. All of them together fall away slower than a thrown
	# stone at 360 km/h, so only a crest can lift a bike.
	var hills: Array = road["hills"]

	# Crests: off the grid, off the finish, and only where the road is fairly straight.
	crests = PackedFloat32Array()
	var tops: Array[Vector2] = []
	var c: float = 260.0 + _pick(rng, road["crest_every"]) * 0.4
	while c < length - 260.0:
		var top: float = _pick(rng, road["crest_top"])
		var slope: float = _pick(rng, road["crest_slope"])
		var tries: int = 0
		while tries < 12 and absf(curvature(c)) > 0.0045:
			c += 25.0
			tries += 1
		if c < length - 260.0 and absf(curvature(c)) <= 0.0045:
			tops.append(Vector2(top, slope))
			crests.append(c)
		c += _pick(rng, road["crest_every"])
	var phases := PackedFloat32Array()
	for h: Array in hills:
		phases.append(rng.randf_range(0.0, TAU))
	for i: int in _count:
		var s: float = float(i) * DS - MARGIN_BACK
		var g: float = 0.0
		for j: int in hills.size():
			var k: float = TAU / float(hills[j][1])
			g += float(hills[j][0]) * k * cos(s * k + phases[j])
		_grade[i] = g * smoothstep(40.0, 260.0, s) * (1.0 - 0.85 * (1.0 - smoothstep(0.0, 160.0, absf(s - length))))
		_bank[i] = clampf(_curv[i] * 9.0, -0.10, 0.10)
	# A hollow between two crests that lie far enough apart, then the crests. The signature crest is the middle one.
	for j: int in crests.size():
		if j > 0 and crests[j] - crests[j - 1] > 390.0:
			_add_crest((crests[j] + crests[j - 1]) * 0.5, 46.0, -0.036, 0.30)
		if j == crests.size() / 2:
			_add_crest(crests[j], float(road["crest_top"][0]), 0.06, 0.74)
		else:
			_add_crest(crests[j], tops[j].x, tops[j].y, 0.54)

	# Integrate so that s = 0 is at the origin heading along -Z.
	var zero: int = int(MARGIN_BACK / DS)
	var th: float = 0.0
	for i: int in range(zero, _count - 1):
		_heading[i] = th
		th += (_curv[i] + _curv[i + 1]) * 0.5 * DS
	_heading[_count - 1] = th
	for i: int in _count:
		_tan[i] = -_basis_from(_heading[i], _grade[i], 0.0).z
	for i: int in range(zero, _count - 1):
		_pos[i + 1] = _pos[i] + (_tan[i] + _tan[i + 1]) * (0.5 * DS)
	for i: int in range(zero, 0, -1):
		_pos[i - 1] = _pos[i] - (_tan[i] + _tan[i - 1]) * (0.5 * DS)


## One crest around s = mid: climbs at `slope`, rounds over within `top` metres and falls as steeply (a negative
## slope makes a hollow). It is made gentler until a bike flies no longer than `air` seconds over it at 295 km/h,
## and stays under 0.76 s and 1.1 m even at 360 km/h.
func _add_crest(mid: float, top: float, slope: float, air: float) -> void:
	var reach: float = top * 0.5 + CREST_FLANK
	var i0: int = maxi(int((mid - reach + MARGIN_BACK) / DS), 0)
	var i1: int = mini(int((mid + reach + MARGIN_BACK) / DS) + 1, _count - 1)
	var base: PackedFloat32Array = _grade.slice(i0, i1 + 1)
	var lo: float = 0.0
	var hi: float = 2.0     # so the first try is the full slope
	for n: int in 7:
		var k: float = (lo + hi) * 0.5 if n < 6 else lo
		for i: int in range(i0, i1 + 1):
			var d: float = float(i) * DS - MARGIN_BACK - mid
			var e: float = absf(d) - top * 0.5
			var g: float = sin(PI * d / top) if e < 0.0 else signf(d) * (0.5 + 0.5 * cos(PI * minf(e / CREST_FLANK, 1.0)))
			_grade[i] = clampf(base[i - i0] - g * slope * k, -MAX_GRADE, MAX_GRADE)
		if n == 6:
			return
		var usual: Vector2 = longest_flight(mid - reach - 420.0, mid + reach, 82.0)
		var worst: Vector2 = longest_flight(mid - reach - 420.0, mid + reach, 100.0)
		if usual.x <= air and worst.x <= 0.76 and worst.y <= 1.1:
			lo = k
			if n == 0:
				return
		else:
			hi = k


## Longest time (x, seconds) and greatest height (y, metres) a bike at v m/s is off the road between two points.
## Same rules as BikeBase._check_launch() and _fly().
func longest_flight(from_s: float, to_s: float, v: float) -> Vector2:
	const DT := 1.0 / 60.0
	var best := Vector2.ZERO
	var vy: float = _lerp_array(_grade, from_s) * v
	var gap: float = 0.0     # below 0 = tyres down, reaching after the road
	var air: float = -1.0
	var s: float = from_s
	while s < to_s or air >= 0.0:
		s += v * DT
		var climb: float = _lerp_array(_grade, s) * v
		vy -= BikeBase.AIR_GRAVITY * DT
		gap += (vy - climb) * DT
		if air >= 0.0:
			air += DT
			best = Vector2(maxf(best.x, air), maxf(best.y, gap))
		elif gap > BikeBase.DROOP:
			gap = 0.0
			air = 0.0
		if gap <= 0.0 and air != 0.0:
			gap = 0.0
			vy = climb
			air = -1.0
	return best


func _place_crossings() -> void:
	crossings = PackedFloat32Array()
	if not venue.has("crossing_every"):
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = track_seed + 5
	var s: float = 240.0
	while s < length - 160.0:
		var ok: bool = absf(curvature(s)) < 0.0012 and absf(curvature(s - 20.0)) < 0.002 and absf(curvature(s + 20.0)) < 0.002
		for c: float in crests:
			ok = ok and absf(c - s) > 80.0
		if ok:
			crossings.append(s)
			s += _pick(rng, venue["crossing_every"])
		else:
			s += 15.0


## Three groups of bars on the way to a bend (one when bends follow close), one before each crossing of the city. Groups never stand on a crest or in a bend.
func _place_rumbles() -> void:
	rumbles = PackedFloat32Array()
	var at: Array[float] = []
	var last: float = 0.0
	var s: float = 200.0
	while s < length - 60.0:
		if absf(curvature(s)) > 1.0 / 300.0:
			if s - last > 260.0 and crossings.is_empty():
				at.append_array([s - 150.0, s - 105.0, s - 65.0])
			elif s - last > 90.0 and crossings.is_empty():
				at.append(s - 55.0)
			last = s
		s += 4.0
	for c: float in crossings:
		at.append(c - 36.0)
	at.sort()
	for a: float in at:
		var ok: bool = a > 90.0 and absf(curvature(a)) < 1.0 / 300.0 and (rumbles.is_empty() or a - rumbles[-1] > 24.0)
		for c: float in crests:
			ok = ok and absf(c - a) > 45.0
		if ok:
			rumbles.append(a)


## Share of tea at a road position, 0 to 1: long stretches of open tea slopes, pine woods and mixed land follow each other.
## The ground shader paints tea rows with the same sum, so plants can be placed to match.
func tea_amount(s: float) -> float:
	if not venue["ground"].has("tea"):
		return 0.0
	var t: Vector3 = venue["ground"]["tea"]
	var u: float = fposmod(s + t.y, t.x) / t.x
	return smoothstep(0.0, 0.06, u) * (1.0 - smoothstep(t.z - 0.06, t.z, u))


# ---------------------------------------------------------------- terrain

## The road's height averaged over about 500 m. Salt flats keep to this line, so the road runs on a low bank there and
## crests stand up from the white ground.
func _smooth_heights() -> void:
	const W := 90
	_smooth = PackedFloat32Array()
	_smooth.resize(_count)
	for i: int in _count:
		_smooth[i] = _pos[i].y
	for pass_no: int in 2:
		var sum := PackedFloat64Array([0.0])
		for i: int in _count:
			sum.append(sum[i] + _smooth[i])
		for i: int in _count:
			var a: int = maxi(i - W, 0)
			var b: int = mini(i + W + 1, _count)
			_smooth[i] = (sum[b] - sum[a]) / (b - a)
	_cape = -1.0e6
	if venue.has("sea_level"): # the headland runs out where the race road is highest
		var top: float = -INF
		for i: int in range(int((MARGIN_BACK + length * 0.3) / DS), int((MARGIN_BACK + length * 0.9) / DS)):
			if _pos[i].y > top:
				top = _pos[i].y
				_cape = i * DS - MARGIN_BACK


func _make_noise(sd: int) -> FastNoiseLite:
	var n := FastNoiseLite.new()
	n.seed = sd
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.frequency = 1.0
	n.fractal_octaves = 3
	return n


func _build_terrain_points() -> void:
	var edge: float = _hw + _sh
	_rings = PackedFloat32Array([edge, edge + 1.0, edge + 2.5, edge + 4.0, edge + 6.0, edge + 9.0, NEAR,
			28.5, 32.0, 36.5, 42.0, 49.0, 58.0, 68.0, 80.0, 96.0, 115.0, 140.0, 175.0, 230.0, 310.0, 420.0, 560.0, 720.0, 900.0, 1100.0, 1350.0, 1650.0, 2300.0])
	var rc: int = _rings.size()
	_rows = int(float(_count - 1) / ROW_STEP) + 1
	var kind: String = venue.get("terrain", "flats")
	for side_i: int in 2:
		var side: float = 1.0 if side_i == 1 else -1.0
		var pts := PackedVector3Array()
		pts.resize(_rows * rc)
		var walls := PackedFloat32Array()
		walls.resize(_rows)
		for row: int in _rows:
			var i: int = row * ROW_STEP
			var s: float = float(i) * DS - MARGIN_BACK
			var p: Vector3 = _pos[i]
			var b: Basis = _basis_from(_heading[i], _grade[i], _bank[i])
			var edge_p: Vector3 = p + b.x * (side * edge)
			var flat := Vector3(cos(_heading[i]), 0.0, sin(_heading[i])) * side
			var wall: float = _wall_amount(kind, side, s)
			walls[row] = wall
			pts[row * rc] = edge_p
			for r: int in range(1, rc):
				var d: float = _rings[r]
				var q: Vector3 = p + flat * minf(d, NEAR)
				q.x += side * maxf(d - NEAR, 0.0)
				var t: float = d - edge
				q.y = _terrain_y(kind, side, t, s, q, lerpf(edge_p.y, p.y, smoothstep(0.0, 20.0, t)), wall)
				if side == RoadTrack.KEEP and t < 40.0:
					q.y = RoadsideStops.flatten(self, s, t, p.y + b.x.y * side * d, q.y)
				pts[row * rc + r] = q
		_terrain[side_i] = pts
		_side_wall[side_i] = walls


## 1 = land rises on this side, 0 = land falls away.
func _wall_amount(kind: String, side: float, s: float) -> float:
	match kind:
		"gorge":
			var a: float = _n_a.get_noise_1d(s * 0.0035)
			var v: float = a * side + 0.16 + _n_b.get_noise_1d(s * 0.006 + side * 40.0) * 0.12
			return smoothstep(-0.10, 0.08, v)
		"coast":
			return 0.0 if side > 0.0 else 1.0
	return 1.0


func _terrain_y(kind: String, side: float, t: float, s: float, q: Vector3, base: float, wall: float) -> float:
	var nx: float = _n_a.get_noise_2d(q.x * 0.011, q.z * 0.011)
	var nb: float = _n_b.get_noise_2d(q.x * 0.0028, q.z * 0.0028)
	var nf: float = _n_b.get_noise_2d(q.x * 0.06, q.z * 0.06)
	var far: float = _far_hills(kind, q) * smoothstep(420.0, 1500.0, t) if t > 420.0 else 0.0
	match kind:
		"gorge":
			var rough: float = nx * 0.5 + 0.5
			var setback: float = 2.5 + _n_b.get_noise_1d(s * 0.013 + side * 9.0) * 2.0
			var up: float = 11.0 * smoothstep(setback, setback + 6.0 + nf * 2.0, t) + 3.0 * smoothstep(9.0, 16.0, t) \
					+ (16.0 + 18.0 * rough) * smoothstep(17.0, 36.0, t) + 26.0 * smoothstep(48.0, 72.0, t) * rough \
					+ 22.0 * smoothstep(105.0, 230.0, t) * (nb + 0.7)
			up += nx * 5.0 * smoothstep(4.0, 30.0, t) + nf * 3.2 * smoothstep(2.5, 9.0, t)
			var down: float = -1.2 * smoothstep(0.6, 3.0, t) - 24.0 * smoothstep(4.0, 26.0, t) \
					- 16.0 * smoothstep(30.0, 72.0, t) + nx * 6.0 * smoothstep(8.0, 40.0, t) + nf * 2.6 * smoothstep(4.0, 12.0, t) \
					+ 74.0 * smoothstep(150.0, 330.0, t) + 30.0 * smoothstep(330.0, 460.0, t) * (nb + 0.8)
			return base + lerpf(down, up, wall) + far
		"forest":
			var ditch: float = -0.75 * smoothstep(0.4, 2.5, t) * (1.0 - smoothstep(3.0, 8.0, t))
			var bank: float = (_n_b.get_noise_1d(s * 0.0045 + side * 33.0) * 11.0 + 2.5) * smoothstep(3.0, 26.0, t)
			return base + ditch + bank + nx * 5.0 * smoothstep(10.0, 60.0, t) + nf * 0.6 * smoothstep(3.0, 10.0, t) \
					+ (nb + 0.55) * 46.0 * smoothstep(40.0, 420.0, t) + far
		"coast":
			var sea: float = float(venue.get("sea_level", -17.0))
			var high: float = base - sea
			if side > 0.0:
				# land steps down to a pale beach: at once where the road is low, over a green bank where it is high
				var cape: float = _headland(s)
				var bank: float = 9.0 + 1.5 * high + 14.0 * (_n_b.get_noise_1d(s * 0.0032) + 0.4) + cape
				var y: float = lerpf(base - 0.6 * smoothstep(0.5, 3.0, t), sea + 2.7, smoothstep(2.0, bank, t))
				y += (nx * 2.4 + nf * 0.7) * smoothstep(5.0, 24.0, t) * (1.0 - smoothstep(bank * 0.7, bank, t))
				y = lerpf(y, sea - 0.7, smoothstep(bank, bank + 30.0, t))
				y = lerpf(y, sea - 9.0, smoothstep(bank + 26.0, bank + 130.0, t))
				var far_out: float = exp(-pow((s - _cape) / 190.0, 2.0)) # the one high headland, a rocky hump with the sea on three sides
				var hump: float = far_out * smoothstep(60.0, 150.0, t) * (1.0 - smoothstep(270.0, 400.0, t + nx * 60.0))
				return y + hump * (maxf(sea + 17.0 - y, 0.0) + (nx * 0.5 + 0.5) * 12.0 + nf * 1.6)
			# flat green land with fields, reached over a long gentle slope
			var plain: float = sea + 4.0 + nb * 1.2 * smoothstep(300.0, 700.0, t)
			return lerpf(base - 0.35 * smoothstep(0.3, 2.0, t), minf(plain, base - 0.4), smoothstep(5.0, 40.0 + 11.0 * high, t)) \
					+ (nx * 0.9 + nf * 0.18) * smoothstep(4.0, 26.0, t) * (1.0 - smoothstep(60.0, 150.0, t)) + far
		"city":
			return base - 0.04 * smoothstep(0.0, 1.0, t)
	var salt: float = minf(_lerp_array(_smooth, s), base) - 2.0
	return lerpf(base, salt, smoothstep(0.3, 2.6 + 2.8 * (base - salt), t)) + nf * 0.14 * smoothstep(1.0, 4.0, t) * (1.0 - smoothstep(12.0, 24.0, t)) + far


## Hills towards the horizon, so no venue ends in an empty line.
func _far_hills(kind: String, q: Vector3) -> float:
	var n: float = _n_a.get_noise_2d(q.x * 0.0008, q.z * 0.0008) * 2.6
	var ridge: float = exp(-n * n)
	var rough: float = _n_b.get_noise_2d(q.x * 0.006, q.z * 0.006)
	match kind:
		"gorge": return 60.0 + 190.0 * ridge + rough * 40.0
		"forest": return 40.0 + 260.0 * ridge + rough * 34.0
		"coast": return 5.0 * ridge + rough * 2.0
		"flats": return 0.0
	return 0.0


## Extra land on the seaward side, so the shore steps out into points and back into bays.
func _headland(s: float) -> float:
	return 90.0 * smoothstep(0.12, 0.5, _n_a.get_noise_1d(s * 0.0011 + 70.0))


# ---------------------------------------------------------------- meshes and materials

func _build_meshes() -> void:
	_road_mat = _road_material()
	var ground_mat: ShaderMaterial = _ground_material()
	var rows_per_chunk: int = int(CHUNK / (DS * ROW_STEP))
	var normals: Array[PackedVector3Array] = [_terrain_normals(0), _terrain_normals(1)]
	var holder := Node3D.new()
	holder.name = "Surface"
	add_child(holder)
	# Flat or overcast land gains nothing from casting shadows; canyon walls and coast hills do.
	var flat_land: bool = String(venue["terrain"]) in ["city", "flats", "forest"]
	var row: int = 0
	while row < _rows - 1:
		var last: int = mini(row + rows_per_chunk, _rows - 1)
		var origin: Vector3 = _pos[((row + last) / 2) * ROW_STEP]
		var mesh := ArrayMesh.new()
		_add_road_surface(mesh, row, last, origin)
		_add_ground_surface(mesh, row, last, origin, ground_mat, normals)
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.position = origin
		mi.layers |= ROAD_LAYER
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if flat_land else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		holder.add_child(mi)
		row = last
	_build_far_end(ground_mat)


func _commit(mesh: ArrayMesh, v: PackedVector3Array, n: PackedVector3Array, tangents: PackedFloat32Array,
		uv: PackedVector2Array, idx: PackedInt32Array, mat: Material, uv2: PackedVector2Array = PackedVector2Array()) -> void:
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_NORMAL] = n
	if not tangents.is_empty():
		arrays[Mesh.ARRAY_TANGENT] = tangents
	arrays[Mesh.ARRAY_TEX_UV] = uv
	if not uv2.is_empty():
		arrays[Mesh.ARRAY_TEX_UV2] = uv2
	arrays[Mesh.ARRAY_INDEX] = idx
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(mesh.get_surface_count() - 1, mat)


func _add_road_surface(mesh: ArrayMesh, row0: int, row1: int, origin: Vector3) -> void:
	var edge: float = _hw + _sh
	var xs := PackedFloat32Array([-edge, -_hw, 0.0, _hw, edge])
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var tg := PackedFloat32Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array() # metres past the start of a group of bars, and 1 on the rows around one
	var idx := PackedInt32Array()
	for row: int in range(row0, row1 + 1):
		var i: int = row * ROW_STEP
		var b: Basis = _basis_from(_heading[i], _grade[i], _bank[i])
		var bars := Vector2.ZERO
		for a: float in rumbles:
			var d: float = float(i) * DS - MARGIN_BACK - a
			if d > -4.01 and d < RUMBLE + 4.01:
				bars = Vector2(d, 1.0)
		for x: float in xs:
			v.append(_pos[i] + b.x * x - origin)
			n.append(b.y)
			tg.append_array(PackedFloat32Array([b.x.x, b.x.y, b.x.z, 1.0]))
			uv.append(Vector2(x, float(i) * DS - MARGIN_BACK))
			uv2.append(bars)
	var w: int = xs.size()
	for r: int in row1 - row0:
		for c: int in w - 1:
			var a: int = r * w + c
			idx.append_array(PackedInt32Array([a, a + w, a + 1, a + 1, a + w, a + w + 1]))
	_commit(mesh, v, n, tg, uv, idx, _road_mat, uv2)


func _terrain_normals(side_i: int) -> PackedVector3Array:
	var pts: PackedVector3Array = _terrain[side_i]
	var rc: int = _rings.size()
	var out := PackedVector3Array()
	out.resize(pts.size())
	var flip: float = 1.0 if side_i == 1 else -1.0
	for row: int in _rows:
		var up: int = mini(row + 1, _rows - 1) * rc
		var dn: int = maxi(row - 1, 0) * rc
		for r: int in rc:
			var along: Vector3 = pts[up + r] - pts[dn + r]
			var across: Vector3 = pts[row * rc + mini(r + 1, rc - 1)] - pts[row * rc + maxi(r - 1, 0)]
			out[row * rc + r] = (across.cross(along) * flip).normalized()
	return out


func _add_ground_surface(mesh: ArrayMesh, row0: int, row1: int, origin: Vector3, mat: Material,
		normals: Array[PackedVector3Array]) -> void:
	var rc: int = _rings.size()
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	for side_i: int in 2:
		var side: float = 1.0 if side_i == 1 else -1.0
		var first: int = v.size()
		for row: int in range(row0, row1 + 1):
			var s: float = float(row * ROW_STEP) * DS - MARGIN_BACK
			for r: int in rc:
				v.append(_terrain[side_i][row * rc + r] - origin)
				n.append(normals[side_i][row * rc + r])
				uv.append(Vector2(side * _rings[r], s))
		for r: int in row1 - row0:
			for c: int in rc - 1:
				var a: int = first + r * rc + c
				if side_i == 1:
					idx.append_array(PackedInt32Array([a, a + rc, a + 1, a + 1, a + rc, a + rc + 1]))
				else:
					idx.append_array(PackedInt32Array([a, a + 1, a + rc, a + 1, a + rc + 1, a + rc]))
	_commit(mesh, v, n, PackedFloat32Array(), uv, idx, mat)


func _apply_lamp_uniforms(m: ShaderMaterial) -> void:
	if venue.has("lamps"):
		var l: Dictionary = venue["lamps"]
		m.set_shader_parameter("lamp_every", float(l["every"]))
		m.set_shader_parameter("lamp_x", _hw + _sh)
		m.set_shader_parameter("lamp_col", l["color"])
		m.set_shader_parameter("lamp_energy", float(l["energy"]))


func _road_material() -> ShaderMaterial:
	var m: ShaderMaterial = RoadAssets.shader_material("road_surface")
	var sf: Dictionary = venue["surface"]
	m.set_shader_parameter("half_w", _hw)
	m.set_shader_parameter("asphalt", sf["asphalt"])
	m.set_shader_parameter("shoulder_col", sf["shoulder"])
	m.set_shader_parameter("centre_col", sf["centre"])
	m.set_shader_parameter("edge_col", sf["edge"])
	m.set_shader_parameter("wear", sf["wear"])
	m.set_shader_parameter("wet", sf["wet"])
	m.set_shader_parameter("creep", float(sf.get("creep", 0.0)))
	m.set_shader_parameter("shop_glow", float(sf.get("shop_glow", 0.0)))
	m.set_shader_parameter("town", 1.0 if String(venue["terrain"]) == "city" else 0.0)
	m.set_shader_parameter("start_s", START_LINE_S)
	m.set_shader_parameter("finish_s", length)
	m.set_shader_parameter("wear_offset", 1000.0 + float(posmod(track_seed * 37, 4000)))
	_apply_lamp_uniforms(m)
	RoadAssets.layer(m, "asphalt", "asp", "", "asp_n")
	RoadAssets.layer(m, "stones", "grv", "grv_mean", "grv_n")
	return m


func _ground_material() -> ShaderMaterial:
	var m: ShaderMaterial = RoadAssets.shader_material("road_ground")
	var g: Dictionary = venue["ground"]
	for key: String in ["a", "b", "stone", "rock", "edge", "beach", "scrub", "crop"]:
		if g.has(key):
			m.set_shader_parameter("col_" + key, g[key])
	for key: String in ["mix_b", "stones", "strata", "cover", "salt", "fields", "tea"]:
		if g.has(key):
			m.set_shader_parameter(key, g[key])
	m.set_shader_parameter("town", 1.0 if String(venue["terrain"]) == "city" else 0.0)
	m.set_shader_parameter("edge_x", _hw + _sh)
	if venue.has("sea_level"):
		m.set_shader_parameter("sea_level", float(venue["sea_level"]))
	_apply_lamp_uniforms(m)
	RoadAssets.layer(m, g["tex_a"], "t_dry", "m_dry", "n_grass")
	RoadAssets.layer(m, g["tex_b"], "t_grass", "m_grass")
	RoadAssets.layer(m, "stones", "t_stone", "m_stone", "n_stone")
	RoadAssets.layer(m, "stones", "t_grv")
	RoadAssets.layer(m, "rock", "t_rock", "m_rock", "n_rock")
	RoadAssets.layer(m, "sand", "t_sand", "m_sand")
	return m


## Water as a grid that follows the shore. UV2.x carries the depth, which drives breakers and foam.
func _build_sea() -> void:
	var sea: float = float(venue.get("sea_level", -17.0))
	var mat: ShaderMaterial = RoadAssets.shader_material("road_sea")
	var cols := PackedFloat32Array()
	var x: float = 26.0
	while x < _rings[-1]:
		cols.append(x)
		x += 4.0 if x < 260.0 else 4.0 + (x - 260.0) * 0.14
	cols.append(_rings[-1])
	var w: int = cols.size() + 1
	var ring_at := PackedInt32Array()
	var ring_t := PackedFloat32Array()
	for c: float in cols:
		var r: int = 0
		while r < _rings.size() - 2 and _rings[r + 1] < c:
			r += 1
		ring_at.append(r)
		ring_t.append((c - _rings[r]) / (_rings[r + 1] - _rings[r]))
	var rc: int = _rings.size()
	var land: PackedVector3Array = _terrain[1]
	var holder := Node3D.new()
	holder.name = "Sea"
	add_child(holder)
	var row: int = 0
	while row < _rows - 1:
		var last: int = mini(row + int(CHUNK / (DS * ROW_STEP)), _rows - 1)
		var o := Vector3(_pos[row * ROW_STEP].x, sea, _pos[row * ROW_STEP].z)
		var v := PackedVector3Array()
		var uv2 := PackedVector2Array()
		for r: int in range(row, last + 1):
			for c: int in cols.size():
				var i: int = r * rc + ring_at[c]
				var p: Vector3 = land[i].lerp(land[i + 1], ring_t[c])
				v.append(Vector3(p.x - o.x, 0.0, p.z - o.z))
				uv2.append(Vector2(clampf(sea - p.y, -3.0, 60.0), 0.0))
			v.append(v[-1] + Vector3(9000.0, 0.0, 0.0))
			uv2.append(Vector2(60.0, 0.0))
		_sea_piece(holder, mat, v, uv2, w, o)
		row = last
	# open water past the end of the road
	var e: Vector3 = _pos[_count - 1]
	var far_v := PackedVector3Array()
	var far_uv := PackedVector2Array()
	for z: float in [0.0, -9000.0]:
		for fx: float in [-6000.0, 9000.0 + _rings[-1]]:
			far_v.append(Vector3(fx, 0.0, z))
			far_uv.append(Vector2(60.0, 0.0))
	_sea_piece(holder, mat, far_v, far_uv, 2, Vector3(e.x, sea, e.z))


func _sea_piece(holder: Node3D, mat: Material, v: PackedVector3Array, uv2: PackedVector2Array, w: int, o: Vector3) -> void:
	var idx := PackedInt32Array()
	for r: int in v.size() / w - 1:
		for c: int in w - 1:
			var a: int = r * w + c
			if uv2[a].x <= -3.0 and uv2[a + 1].x <= -3.0 and uv2[a + w].x <= -3.0 and uv2[a + w + 1].x <= -3.0:
				continue # dry land
			idx.append_array(PackedInt32Array([a, a + w, a + 1, a + 1, a + w, a + w + 1]))
	if idx.is_empty():
		return
	var n := PackedVector3Array()
	n.resize(v.size())
	n.fill(Vector3.UP)
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_TEX_UV2] = uv2
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	m.surface_set_material(0, mat)
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.position = o
	mi.extra_cull_margin = 3.0
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(mi)


## Hills closing the view past the last metre of road.
func _build_far_end(mat: Material) -> void:
	var kind: String = venue.get("terrain", "flats")
	const NX := 77
	const NZ := 44
	var e: Vector3 = _pos[_count - 1]
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	for j: int in NZ:
		for i: int in NX:
			var x: float = (i - NX / 2) * 60.0
			var p := Vector3(e.x + x, 0.0, e.z - j * 60.0 + 12.0)
			var side: float = 1.0 if x > 0.0 else -1.0
			var near: float = ground_point(max_s() - 6.0, side * clampf(absf(x), _hw + _sh + 1.0, 2290.0)).y - 0.4
			var y: float = e.y + (0.0 if kind == "city" else 20.0 + _far_hills(kind, p))
			if kind == "flats":
				y = _smooth[_count - 1] - 2.0
			elif kind == "coast":
				y = float(venue["sea_level"]) + 3.0 + _far_hills(kind, p)
			if kind == "coast" and x > 0.0:
				y = lerpf(y, float(venue["sea_level"]) - 12.0, smoothstep(300.0, 900.0, x + _n_b.get_noise_1d(p.z * 0.002) * 500.0))
			p.y = lerpf(near, y, smoothstep(0.0, 900.0, j * 60.0))
			v.append(p - e)
			uv.append(Vector2(999.0, 0.0))
	var n := PackedVector3Array()
	var idx := PackedInt32Array()
	for j: int in NZ:
		for i: int in NX:
			var a: int = j * NX + i
			n.append((v[j * NX + mini(i + 1, NX - 1)] - v[j * NX + maxi(i - 1, 0)]).cross(v[mini(j + 1, NZ - 1) * NX + i] - v[maxi(j - 1, 0) * NX + i]).normalized())
			if i < NX - 1 and j < NZ - 1:
				idx.append_array(PackedInt32Array([a, a + NX, a + 1, a + 1, a + NX, a + NX + 1]))
	var m := ArrayMesh.new()
	_commit(m, v, n, PackedFloat32Array(), uv, idx, mat)
	var mi := MeshInstance3D.new()
	mi.name = "FarLand"
	mi.mesh = m
	mi.position = e
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


# ---------------------------------------------------------------- light and air

## A plain, working default. Graphics.apply() is free to replace any of it.
func _build_atmosphere() -> void:
	var sd: Dictionary = venue["sun"]
	var az: float = deg_to_rad(float(sd["azimuth"]))
	var el: float = deg_to_rad(float(sd["elevation"]))
	var to_sun := Vector3(sin(az) * cos(el), sin(el), -cos(az) * cos(el))

	sun = DirectionalLight3D.new()
	sun.name = "Sun"
	sun.light_color = sd["color"]
	sun.light_energy = float(sd["energy"])
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = 170.0
	sun.directional_shadow_blend_splits = true
	sun.shadow_bias = 0.05
	sun.shadow_normal_bias = 1.5
	add_child(sun)
	sun.basis = Basis.looking_at(-to_sun, Vector3.UP)

	var sk: Dictionary = venue["sky"]
	var night: bool = bool(venue.get("night", false))
	var sm: ShaderMaterial = RoadAssets.shader_material("road_sky")
	for key: String in ["top", "mid", "horizon", "cloud_cover", "ridge_height", "ridge_mesa", "stars"]:
		sm.set_shader_parameter(key, sk[key])
	sm.set_shader_parameter("cloud_col", sk["cloud"])
	sm.set_shader_parameter("ridge_col", sk["ridge"])
	sm.set_shader_parameter("glow_col", sk["glow"])
	sm.set_shader_parameter("sun_dir", to_sun)
	sm.set_shader_parameter("night", 1.0 if night else 0.0)
	var sky := Sky.new()
	sky.sky_material = sm
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	sky.process_mode = Sky.PROCESS_MODE_QUALITY

	var e := Environment.new()
	e.background_mode = Environment.BG_SKY
	e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.ambient_light_energy = float(venue.get("ambient", 1.0))
	e.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	e.tonemap_mode = Environment.TONE_MAPPER_AGX
	e.tonemap_exposure = float(venue.get("exposure", 1.0))
	var fg: Dictionary = venue["fog"]
	e.fog_enabled = true
	e.fog_light_color = fg["color"]
	e.fog_density = float(fg["density"])
	e.fog_sun_scatter = float(fg["sun_scatter"])
	e.fog_aerial_perspective = float(fg["aerial"])
	e.fog_sky_affect = 0.0
	e.ssao_enabled = true
	e.ssr_enabled = float(venue["surface"]["wet"]) > 0.5
	e.glow_enabled = true
	e.glow_intensity = 0.5 if night else 0.25
	world_environment = WorldEnvironment.new()
	world_environment.name = "Atmosphere"
	world_environment.environment = e
	add_child(world_environment)


## The road shader paints every lamp's pool. A handful of real lights follow the camera so that
## bikes and cars passing underneath are lit too.
func _build_real_lamps() -> void:
	if not venue.has("lamps"):
		return
	for i: int in REAL_LAMPS:
		var o := OmniLight3D.new()
		o.light_color = venue["lamps"]["color"]
		o.light_energy = 3.0
		o.omni_range = 16.0
		o.omni_attenuation = 1.3
		o.shadow_enabled = false
		add_child(o)
		_lamp_nodes.append(o)


func _process(_dt: float) -> void:
	# grazing sunlight stripes flat ground unless shadows get more bias than the graphics presets give
	if sun != null and sun.shadow_enabled and sun.basis.z.y < 0.26 and sun.shadow_bias < 0.09:
		sun.shadow_bias = 0.09
		sun.shadow_normal_bias = 3.2
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null or _lamp_nodes.is_empty():
		return
	var every: float = float(venue["lamps"]["every"])
	var s: float = nearest_s(cam.global_position - cam.global_basis.z * 30.0)
	var n0: int = int(roundf(s / every)) - REAL_LAMPS / 2 + 1
	for i: int in _lamp_nodes.size():
		var k: int = n0 + i
		var tr: Transform3D = sample(float(k) * every)
		_lamp_nodes[posmod(k, REAL_LAMPS)].position = tr.origin + tr.basis.y * 7.6 \
				+ tr.basis.x * (Scenery.lamp_side(k) * (_hw + _sh - 2.2))
