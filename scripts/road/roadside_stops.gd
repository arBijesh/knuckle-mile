class_name RoadsideStops
extends RefCounted
## The fuel stations of a road: where they stand, how far their ground reaches and what keeps off it.
## Metres in here: ds along the road from the middle of a station, d out from the edge of the verge on the riders' side
## (RoadTrack.KEEP). The same places in a race and in free roam; only free roam opens them (scripts/race/fuel.gd).
## The building comes from tools/modeling/fuel_stop.py, one mesh in the metres used here: x = d, y up, z = ds.

const BAY_HALF := 7.0          ## half the length of the marked bay
const BAY_D := Vector2(1.0, 4.4)       ## the bay across, from and to
const LANE := 4.1              ## how far out a bike can ride on the forecourt; the pumps stand behind it
const LEVEL := 13.0            ## half the length over which the lane has its full depth
const HALF := 33.0             ## half the length of the whole forecourt with its way in and way out
const DEEP := 17.0             ## metres of ground from the verge to the back of a station
const LAP := 320.0             ## what a lap of free roam leaves out of the road, start and end together
const MOST_APART := 4980.0     ## metres between two stations on that lap
const TOWN_HALF := 25.0        ## in the town houses may stand closer: half the length kept free of them
const SINK := 0.07             ## the land lies this much under the concrete
## Painted boards on the building: picture, middle, the way it faces, size, and whether it is lit from inside.
const SIGNS: Array[Array] = [
	["fuel_name", Vector3(0.425, 5.40, 0.0), Vector3.LEFT, 1.0, true],
	["fuel_name", Vector3(5.4, 5.40, -7.875), Vector3.FORWARD, 1.0, true], ["fuel_name", Vector3(5.4, 5.40, 7.875), Vector3.BACK, 1.0, true],
	["fuel_pump", Vector3(5.29, 1.86, -2.0), Vector3.LEFT, 1.0, true], ["fuel_pump", Vector3(5.29, 1.86, 2.0), Vector3.LEFT, 1.0, true],
	["fuel_pump", Vector3(5.91, 1.86, -2.0), Vector3.RIGHT, 1.0, true], ["fuel_pump", Vector3(5.91, 1.86, 2.0), Vector3.RIGHT, 1.0, true],
	["fuel_brand", Vector3(5.5, 5.05, -23.16), Vector3.FORWARD, 1.0, true], ["fuel_brand", Vector3(5.5, 5.05, -22.84), Vector3.BACK, 1.0, true],
	["fuel_prices", Vector3(5.5, 3.10, -23.13), Vector3.FORWARD, 1.0, true], ["fuel_prices", Vector3(5.5, 3.10, -22.87), Vector3.BACK, 1.0, true],
	["fuel_air", Vector3(6.8, 2.30, -14.535), Vector3.FORWARD, 1.0, false], ["fuel_air", Vector3(6.8, 2.30, -14.465), Vector3.BACK, 1.0, false],
	["fuel_office", Vector3(12.205, 3.47, 0.0), Vector3.LEFT, 1.0, false], ["fuel_nosmoke", Vector3(12.28, 1.75, 1.43), Vector3.LEFT, 1.0, false],
	["fuel_nosmoke", Vector3(5.6, 2.3, -4.585), Vector3.FORWARD, 0.68, false], ["fuel_nosmoke", Vector3(5.37, 2.3, 4.35), Vector3.LEFT, 0.68, false]]
const STALL := Vector3(8.3, 0.0, 15.0) ## the tea stall, open to the road
## What a bike or a thrown rider can hit: ds, d, radius.
const SOLID: Array[Vector3] = [Vector3(-2.0, 5.6, 0.55), Vector3(2.0, 5.6, 0.55), Vector3(-4.35, 5.6, 0.35), Vector3(4.35, 5.6, 0.35),
	Vector3(-23.0, 5.5, 1.2), Vector3(-14.5, 6.8, 0.5), Vector3(15.0, 8.0, 1.8), Vector3(11.9, 7.8, 0.7), Vector3(-2.2, 14.3, 2.1), Vector3(2.2, 14.3, 2.1)]

static var none := false ## for measuring only: a road without stations


## Middle of each station (s values), always the same for a road. Asked by RoadTrack once its line is ready.
static func find(track: RoadTrack) -> PackedFloat32Array:
	var length: float = track.length
	var out := PackedFloat32Array()
	if length < 3000.0 or none:
		return out
	var spots: Array[Vector2] = []
	var s: float = maxf(length * 0.12, 450.0)
	while s < length - 600.0:
		var cost: float = _cost(track, s)
		if cost < INF:
			spots.append(Vector2(s, cost))
		s += 5.0
	var best: float = INF
	for a: Vector2 in spots:
		for b: Vector2 in spots:
			var gap: float = b.x - a.x
			if gap < length * 0.16 or gap > MOST_APART or length - LAP - gap > MOST_APART or a.y + b.y >= best:
				continue
			best = a.y + b.y
			out = PackedFloat32Array([a.x, b.x])
	return out


## How badly a station fits at s: 0 is level, straight and seen from afar, 1 is about the most of each fault that still
## looks right. INF where it must not stand: on a crossing, just past a crest, where the land falls away.
static func _cost(track: RoadTrack, s: float) -> float:
	for c: float in track.crossings:
		if absf(c - s) < HALF + 22.0:
			return INF
	var cost: float = 0.0
	for c: float in track.crests:          # seen in good time by those who come over the top
		if s - c > -60.0 and s - c < 110.0:
			return INF
		if s >= c:
			cost += pow(maxf(0.0, 260.0 - (s - c)) / 80.0, 2.0)
	var bend: float = 0.0
	var slope: float = 0.0
	for q: int in 16:
		var at: float = s - 100.0 + q * 10.0
		var here: bool = absf(at - s) < HALF + 8.0
		var k: float = track.curvature(at)
		# A bend that carries bikes toward the pumps counts four times, one on the way in less.
		bend = maxf(bend, absf(k) * 450.0 * (4.0 if k * RoadTrack.KEEP < 0.0 else 1.0) * (1.0 if here else 0.4))
		if here:
			slope = maxf(slope, absf(track.grade(at)) / 0.026)
			if track.wall_at(at, RoadTrack.KEEP) < 0.75:
				return INF
	return cost + bend * bend + slope * slope


## Metres of forecourt a bike can ride on past the verge, at ds from the middle: a long way in and a long way out.
static func lane(ds: float) -> float:
	return LANE * (1.0 - smoothstep(LEVEL, HALF - 1.0, absf(ds)))


## How far the ground of a station reaches at ds from its middle: full depth beside the pumps, narrow at both ends.
static func depth(ds: float) -> float:
	return lerpf(DEEP + 0.2, 0.8, clampf((absf(ds) - 19.6) / (HALF - 19.6), 0.0, 1.0))


## Height of the land at d metres past the verge: laid flat just under the concrete, and left as it was a little further on.
## plane: height of the road's own plane there, land: height without a station.
static func flatten(track: RoadTrack, s: float, d: float, plane: float, land: float) -> float:
	for at: float in track.stops:
		var ds: float = absf(s - at)
		if ds < HALF + 20.0:
			land = lerpf(land, plane - SINK, (1.0 - smoothstep(HALF + 3.0, HALF + 20.0, ds)) * (1.0 - smoothstep(DEEP + 1.5, DEEP + 13.0, d)))
	return land


## True where (s, x) lies on the ground of a station or within grow metres of it. Nothing else may stand there.
static func on_ground(track: RoadTrack, s: float, x: float, grow: float = 0.0) -> bool:
	for at: float in track.stops:
		if absf(s - at) < HALF + 3.0 + grow and _inside(s - at, x * RoadTrack.KEEP - track.half_width(s) - track.shoulder(s), grow):
			return true
	return false


static func _inside(ds: float, d: float, grow: float) -> bool:
	return absf(ds) < HALF + 3.0 + grow and d > -0.3 and d < depth(maxf(absf(ds) - 3.0 - grow, 0.0)) + 1.0 + grow


## The same for a point in the world.
static func blocked(track: RoadTrack, p: Vector3, grow: float = 0.0) -> bool:
	for f: Transform3D in track.stop_frames:
		var q: Vector3 = f * p
		if _inside(-q.z, q.x * RoadTrack.KEEP - track.half_width(0.0) - track.shoulder(0.0), grow):
			return true
	return false


## True when a house, or something hung between houses, would reach over a station. box is in the space of xf.
static func meets(track: RoadTrack, xf: Transform3D, box: AABB) -> bool:
	for f: Transform3D in track.stop_frames:
		if (f * xf.origin).length() > 90.0:
			continue
		var b: AABB = (f * xf) * box
		var out := Vector2(b.position.x, b.end.x) * RoadTrack.KEEP
		var edge: float = track.half_width(0.0) + track.shoulder(0.0)
		if b.position.z < TOWN_HALF and b.end.z > -TOWN_HALF and maxf(out.x, out.y) > edge and minf(out.x, out.y) < edge + DEEP + 1.0:
			return true
	return false


## Where a station stands: x out from the verge, y up, z along the road with the race. The slope of the road is in the
## x and z axes only, so posts and walls stay upright.
static func place(track: RoadTrack, at: float) -> Transform3D:
	var t: Transform3D = track.sample(at)
	var out: Vector3 = t.basis.x * RoadTrack.KEEP
	var on: Vector3 = -t.basis.z if RoadTrack.KEEP < 0.0 else t.basis.z
	var o: Vector3 = t.origin + out * (track.half_width(at) + track.shoulder(at))
	out /= Vector2(out.x, out.z).length()
	on /= Vector2(on.x, on.z).length()
	return Transform3D(Basis(out, Vector3.UP, on), o)


static func _facing(at: Vector3, to: Vector3, size: float = 1.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP.cross(to), Vector3.UP, to).scaled(Vector3.ONE * size), at)


## Puts both stations on the road. Called by Scenery when everything else has its place.
static func build(sc: Scenery, house: ArrayMesh) -> void:
	var track: RoadTrack = sc._track
	var night: bool = bool(track.venue["night"])
	var ground: ShaderMaterial = _ground(track, night)
	var boards := RoadSigns.Batch.new()
	for e: Array in SIGNS:
		boards.add(e[0], _facing(e[1], e[2], e[3]), (1.3 if e[4] else 0.0) if night else 0.0, Color.WHITE, 0.0 if e[4] or not night else 0.5)
	var painted: ArrayMesh = boards.mesh()
	var words := RoadSigns.Batch.new()
	words.add("tea_board", Transform3D(Basis.IDENTITY, Vector3(0, 3.08, 1.80)), 0.0, Color.WHITE, 0.6 if night else 0.0)
	words.add("tea_prices", Transform3D(Basis.IDENTITY, Vector3(-0.95, 0.50, 0.975)), 0.0, Color.WHITE, 0.4 if night else 0.0)
	var tea: ArrayMesh = words.mesh()
	for at: float in track.stops:
		var f: Transform3D = place(track, at)
		sc._single(_slab(track, at, ground), Transform3D(Basis.IDENTITY, f.origin), 900.0, false).add_to_group("fuel_station")
		if house != null:
			sc._single(house, f, 1200.0).add_to_group("fuel_station")
		sc._single(painted, f, 600.0, false).add_to_group("fuel_station")
		var stall: Transform3D = f * _facing(STALL, Vector3.LEFT)
		if not sc._variants("tea_stall").is_empty():
			sc._single(sc._variants("tea_stall")[0]["lods"][0], stall, 500.0).add_to_group("fuel_station")
			sc._single(tea, stall, 200.0, false).add_to_group("fuel_station")
		for o: Vector3 in SOLID:
			track.add_obstacle(at + o.x, RoadTrack.KEEP * (track.half_width(at) + track.shoulder(at) + o.y), o.z, "billboard", false)
		if night: # two lamps only: the ground has the light painted on, and the boards and tubes shine by themselves
			_lamp(sc, f * Vector3(3.6, 4.5, 0.0), Color(1.0, 0.98, 0.90), 2.3, 13.0)
			_lamp(sc, f * (STALL + Vector3(-1.5, 2.3, 0.0)), Color(1.0, 0.74, 0.42), 2.0, 6.0)


static func _lamp(sc: Scenery, at: Vector3, col: Color, energy: float, reach: float) -> void:
	var o := OmniLight3D.new()
	o.position = at
	o.light_color = col
	o.light_energy = energy
	o.omni_range = reach
	o.omni_attenuation = 1.2
	o.shadow_enabled = false
	o.distance_fade_enabled = true
	o.distance_fade_begin = 70.0
	o.distance_fade_length = 25.0
	o.add_to_group("fuel_station")
	sc._track.add_child(o)


static func _ground(track: RoadTrack, night: bool) -> ShaderMaterial:
	var m: ShaderMaterial = RoadAssets.shader_material("road_forecourt")
	RoadAssets.layer(m, "asphalt", "asp", "", "asp_n")
	m.set_shader_parameter("dust", track.venue["surface"]["shoulder"])
	m.set_shader_parameter("wet", float(track.venue["surface"]["wet"]))
	m.set_shader_parameter("canopy", 0.8 if night else 0.0)
	m.set_shader_parameter("bay", Vector4(BAY_D.x, BAY_D.y, BAY_HALF, 0.0))
	track._apply_lamp_uniforms(m)
	return m


## The concrete, along the bend and slope of the road: from beside the edge line over the verge to the back wall.
static func _slab(track: RoadTrack, at: float, mat: Material) -> ArrayMesh:
	var origin: Vector3 = place(track, at).origin
	var edge: float = track.half_width(at) + track.shoulder(at)
	var a: Array = []
	a.resize(Mesh.ARRAY_MAX)
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var tg := PackedFloat32Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var idx := PackedInt32Array()
	const COLS := 7 # the last one hangs down as the edge of the concrete
	var rows: int = int(HALF)
	for r: int in rows + 1:
		var ds: float = -HALF + 2.0 * HALF * r / rows
		var t: Transform3D = track.sample(at + ds)
		for q: int in COLS:
			var d: float = 0.22 - track.shoulder(at) if q == 0 else depth(ds) * [0.0, 0.0, 0.25, 0.5, 0.75, 1.0, 1.0][q]
			var x: float = RoadTrack.KEEP * (edge + d)
			v.append(t.origin + t.basis.x * x + t.basis.y * (-0.4 if q == COLS - 1 else 0.012) - origin)
			n.append(t.basis.y)
			tg.append_array(PackedFloat32Array([t.basis.x.x, t.basis.x.y, t.basis.x.z, 1.0]))
			uv.append(Vector2(x, at + ds))
			uv2.append(Vector2(d, ds))
			if r > 0 and q > 0:
				var i: int = r * COLS + q
				var face := PackedInt32Array([i - 1 - COLS, i - 1, i - COLS, i - COLS, i - 1, i])
				if RoadTrack.KEEP < 0.0:
					face.reverse()
				idx.append_array(face)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = n
	a[Mesh.ARRAY_TANGENT] = tg
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_TEX_UV2] = uv2
	a[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	m.surface_set_material(0, mat)
	return m
