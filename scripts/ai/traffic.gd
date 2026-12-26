class_name Traffic
extends Node3D
## Two-way traffic, driving on the left: -x goes with the race, +x comes toward it (RoadTrack.KEEP).
## Every vehicle on the road is simulated from the start, so rivals far from the camera meet the
## same traffic as the player. Only vehicles near the camera get a visual, taken from a pool.

signal horn(vehicle: Vehicle, pos: Vector3)
signal braking_hard(vehicle: Vehicle, pos: Vector3)
## Fed to Fx.spawn(kind, pos, normal, strength).
signal impact(kind: String, pos: Vector3, normal: Vector3, strength: float)

## size = length, width, height in metres; w = how common; v = usual speed in m/s; mass in kg.
## look = the shape VehicleLook builds when the model file is missing. slow = keeps to the outer lane. horn = pitch of its horn.
const KINDS := {
	"auto_passenger": {"size": Vector3(2.68, 1.38, 1.77), "w": 2.5, "v": 14.0, "mass": 550.0, "look": "van", "slow": true, "horn": 1.28},
	"hatchback": {"size": Vector3(4.23, 1.99, 1.48), "w": 1.4, "v": 21.0, "mass": 1050.0, "look": "hatch"},
	"hatch_small": {"size": Vector3(3.60, 1.55, 1.55), "w": 2.4, "v": 20.0, "mass": 860.0, "look": "hatch", "horn": 1.12},
	"saloon": {"size": Vector3(4.30, 1.66, 1.60), "w": 0.8, "v": 18.0, "mass": 1200.0, "look": "sedan", "horn": 0.93},
	"taxi": {"size": Vector3(4.30, 1.66, 1.70), "w": 0.8, "v": 18.0, "mass": 1250.0, "look": "sedan", "horn": 0.97},
	"truck_mini": {"size": Vector3(3.80, 1.50, 1.85), "w": 1.0, "v": 15.5, "mass": 1450.0, "look": "pickup", "slow": true, "horn": 1.06},
	"suv": {"size": Vector3(5.04, 2.05, 1.90), "w": 1.8, "v": 20.0, "mass": 2250.0, "look": "suv"},
	"sedan": {"size": Vector3(4.81, 1.92, 1.52), "w": 0.4, "v": 21.0, "mass": 1550.0, "look": "sedan"},
	"van_panel": {"size": Vector3(5.67, 2.10, 2.75), "w": 2.0, "v": 18.0, "mass": 2600.0, "look": "van"},
	"truck_box": {"size": Vector3(6.65, 2.45, 3.50), "w": 0.6, "v": 16.0, "mass": 6500.0, "look": "truck"},
	"lorry": {"size": Vector3(7.64, 2.48, 3.33), "w": 1.8, "v": 16.0, "mass": 12000.0, "look": "truck"},
	"bus_town": {"size": Vector3(10.50, 2.52, 3.09), "w": 1.4, "v": 16.0, "mass": 11500.0, "look": "bus"},
	"bus_coach": {"size": Vector3(13.30, 2.60, 3.80), "w": 0.3, "v": 17.0, "mass": 15500.0, "look": "bus"},
}
const MODEL_DIR := "res://assets/models/traffic"
const VehicleDamage := preload("res://scripts/ai/vehicle_damage.gd")
const BIN := 100.0
const SHOW_AHEAD := 620.0
const SHOW_BEHIND := 90.0
const START_CLEAR := 220.0      ## no vehicles near the grid when the race starts
const FIRST_AHEAD := 110.0     ## the first vehicle going our way, already pulling away from the grid
const FIRST_ONCOMING := 430.0
const BRAKES := 11.0           ## m/s^2, the most tyres can do; HEAVY_BRAKES for trucks and buses
const HEAVY_BRAKES := 7.0
const LEAST_PER_KM := 5.5
const VENUE_TRAFFIC := {"ironside": 1.6, "saltpan": 0.9}
const WARM_KINDS: Array[String] = ["hatch_small", "hatch_small", "truck_mini", "saloon", "suv", "van_panel", "auto_passenger", "lorry", "bus_town"]
const CROSS_SPEED := 9.0
const CROSS_KINDS: Array[String] = ["auto_passenger", "hatch_small", "truck_mini", "auto_passenger", "van_panel"]
const LODS_AT: Array[float] = [0.0, 22.0, 75.0]    ## metres, the three models of a vehicle
## Half of all cars on these roads are white or silver.
const PAINTS: Array[Color] = [
	Color(0.80, 0.80, 0.78), Color(0.76, 0.76, 0.74), Color(0.72, 0.71, 0.67), Color(0.55, 0.56, 0.57), Color(0.46, 0.47, 0.49),
	Color(0.22, 0.23, 0.25), Color(0.07, 0.075, 0.085), Color(0.33, 0.045, 0.04), Color(0.05, 0.12, 0.25), Color(0.27, 0.19, 0.12),
]

class Vehicle:
	var s: float
	var x: float
	var dir: int                ## +1 with the race, -1 oncoming
	var speed: float            ## always >= 0; along-road velocity is dir * speed
	var cruise: float
	var lane: int               ## 0 inner, 1 outer
	var half_len: float
	var half_wid: float
	var height: float
	var kind: String
	var mass_kg: float
	var paint: int
	var dirt: float
	var hold: float = 0.0       ## seconds left standing after a knock
	var horn_wait: float = 0.0
	var braking: bool = false
	var blind: bool = false     ## hidden behind a crest from riders coming up to it
	var node: Node3D
	## Cross street traffic: +1 or -1 is the way it moves along x, 0 for ordinary traffic.
	## Its half_len and half_wid are swapped so that they still mean along and across the road.
	var across: int = 0
	var going: bool = false
	var damage: VehicleDamage   ## null until something hits it
	var react: float = 0.0      ## seconds until the driver brakes after a knock
	var shove: float = 0.0      ## m/s, how fast a car hit in its flank is pushed along the riders' road
	var rock := Vector2.ZERO    ## body on its springs: nose up, roll to the right, radians
	var rock_v := Vector2.ZERO
	var was_speed: float = 0.0
	var side: float = 0.0       ## m/s across the road, + to the right of the race
	var was_side: float = 0.0
	var skip: BikeBase          ## the rider this car already let pass or crossed for
	func vel() -> float:
		return speed * dir
	## Where it will be across the road after some seconds.
	func x_after(seconds: float) -> float:
		return x + across * maxf(speed, 5.0 if going else 0.0) * maxf(0.0, seconds)

var track: Node3D
var bikes: Array[BikeBase] = []
var vehicles: Array[Vehicle] = []
var focus: BikeBase             ## the visuals follow this rider
var night: bool = false
var wetness: float = 0.0
var visuals_enabled: bool = true
var _bins: Dictionary = {}
var _crests: PackedFloat32Array = []
var _pool: Dictionary = {}      # "kind:paint" -> Array[Node3D]
var _models: Dictionary = {}    # kind -> Array[PackedScene]
var _missing: Array[String] = [] # kinds without a model file
var _built: int = 0
var _rng := RandomNumberGenerator.new()
var _show_wait: float = 0.0
var _repairs: Array[Vehicle] = [] # waiting for their dents to be worked out
var _job: Dictionary = {}       # the one being worked out now
var _pieces: VehicleDamage.Pieces


## per_km is optional; by default 6 a km in tier 1, 9 in tier 2, 12 in tier 3.
func setup(new_track: Node3D, new_bikes: Array[BikeBase], tier: int, seed_value: int,
		per_km: float = -1.0, at_night: bool = false) -> void:
	track = new_track
	bikes = new_bikes.duplicate()
	night = night or at_night
	_rng.seed = seed_value
	for b: BikeBase in bikes:
		if b.is_player:
			focus = b
	if focus == null and not bikes.is_empty():
		focus = bikes[0]
	if per_km < 0.0:
		per_km = [6.0, 9.0, 12.0][clampi(tier - 1, 0, 2)]
	if per_km > 0.0:
		# Below this the road looks empty. Cities are busier, up to what a rider can still read.
		per_km = clampf(per_km, LEAST_PER_KM, 14.0)
		per_km = minf(per_km * float(VENUE_TRAFFIC.get(_venue_id(), 1.0)), 14.0)
	_find_crests()
	if visuals_enabled:
		_load_models()
	_populate(int(round(per_km * track.length / 1000.0)))
	if per_km > 0.0:
		_place_crossers(tier)
	_rebin()


func _venue_id() -> String:
	if track == null:
		return ""
	var venue: Variant = track.get("venue")
	return str((venue as Dictionary).get("id", "")) if venue is Dictionary else ""


## Build and place the vehicles around the grid now, and a few spares, so nothing is built during the
## first seconds. Call after setup() and before Fx.prewarm().
func show_now() -> void:
	if not visuals_enabled or focus == null:
		return
	_update_visuals(0.0, 1000)
	for kind: String in TrafficMix.warm_kinds(_venue_id()):
		var spare: Node3D = _new_node(kind, 0, 0.4)
		spare.visible = false
		_pool.get_or_add(kind, []).append(spare)
	# Draws both scrape materials once behind the loading screen, so the first crash does not wait for them.
	var warm := MeshInstance3D.new()
	var dot := QuadMesh.new()
	dot.size = Vector2(0.01, 0.01)
	var pair := ArrayMesh.new()
	var a: Array = dot.get_mesh_arrays()
	var white: PackedColorArray = [Color.WHITE, Color.WHITE, Color.WHITE, Color.WHITE]
	a[Mesh.ARRAY_COLOR] = white
	a[Mesh.ARRAY_TANGENT] = null
	for q: int in 2:
		pair.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		pair.surface_set_material(q, VehicleDamage.scuff_materials()[q])
	warm.mesh = pair
	warm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(warm)
	warm.global_transform = track.sample(focus.s + 8.0).translated_local(Vector3(0.0, 0.02, 0.0))
	var words := MeshInstance3D.new()           # and the plates and painted words
	words.mesh = VehicleSigns.mesh("bus_town", _venue_id(), 0)
	words.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(words)
	words.global_transform = warm.global_transform.scaled_local(Vector3.ONE * 0.002)


func add_bike(b: BikeBase) -> void:
	if not bikes.has(b):
		bikes.append(b)


func tick(dt: float) -> void:
	for v: Vehicle in vehicles:
		if v.across != 0:
			_drive_across(v, dt)
		else:
			_drive(v, dt)
	_rebin()
	if visuals_enabled:
		_update_visuals(dt)
		_update_damage(dt)


## Vehicles with any part between two road positions.
func between(from_s: float, to_s: float) -> Array[Vehicle]:
	var out: Array[Vehicle] = []
	for i: int in range(floori((from_s - 11.0) / BIN), floori((to_s + 11.0) / BIN) + 1):
		if _bins.has(i):
			for v: Vehicle in _bins[i]:
				if v.s + v.half_len >= from_s and v.s - v.half_len <= to_s:
					out.append(v)
	return out


## A rider ran into this vehicle. The knock pushes it and rocks it on its springs, a light car more than a
## truck; then it brakes, stands for a moment and drives on, dented where it was hit.
## at_s and at_x: where the bike was; closing in m/s.
func struck(v: Vehicle, strength: float, at_s: float = INF, at_x: float = 0.0, closing: float = 0.0) -> void:
	v.hold = maxf(v.hold, 3.2 + strength * 2.0)
	_sound_horn(v)
	if closing > 0.0 and is_finite(at_s):
		var push: float = closing * 265.0 / (265.0 + v.mass_kg) * 0.7
		var way: float = signf(v.s - at_s)
		if v.across != 0:
			v.shove = way * minf(push, 5.0)
			v.rock_v.y += way * v.across * clampf(push * 0.16, 0.0, 0.6)
		else:
			v.react = 0.35
			v.speed = maxf(0.0, v.speed + push * way * v.dir)
			v.rock_v.x += way * v.dir * clampf(push * 0.13, 0.0, 0.5)
			v.rock_v.y += clampf((v.x - at_x) * v.dir * push * 0.08, -0.35, 0.35)
	if is_finite(at_s):
		mark(v, at_s, at_x, closing, true)


## Dents or scrapes a vehicle. Looks only: it changes nothing about how it drives. Along the flank (end_on
## false) hard is how fast the bike moved into it.
func mark(v: Vehicle, at_s: float, at_x: float, hard: float, end_on: bool) -> void:
	if not visuals_enabled or not _models.has(v.kind) or v.node == null:
		return
	var turn: float = -PI * 0.5 * v.across if v.across != 0 else (PI if v.dir < 0 else 0.0)
	var local: Vector3 = Basis(Vector3.UP, -turn) * Vector3(at_x - v.x, 0.0, v.s - at_s)
	if v.across != 0:                  # its flank faces the riders
		end_on = not end_on
	if v.damage == null:
		v.damage = VehicleDamage.new()
	if v.damage.add(KINDS[v.kind]["size"], v.mass_kg, local, end_on, hard) != null and not _repairs.has(v):
		_repairs.append(v)


## Free roam: a fresh spread of vehicles along the road, clear of a rider who starts again at at_s.
func spread_around(at_s: float) -> void:
	var ways: Array[Array] = [[], []]
	if _pieces != null:
		_pieces.clear()
	for v: Vehicle in vehicles:
		if v.node != null:
			_give(v)
		v.damage = null
		if v.across == 0:
			ways[0 if v.dir > 0 else 1].append(v)
	for list: Array in ways:
		for j: int in list.size():
			var v: Vehicle = list[j]
			v.s = track.length * (j + _rng.randf_range(0.15, 0.85)) / list.size()
			if v.s > at_s - 60.0 and v.s < at_s + (110.0 if v.dir > 0 else 350.0):
				v.s = at_s + (130.0 if v.dir > 0 else 400.0) + 45.0 * j
			v.hold = 0.0
			v.speed = v.cruise
			v.x = _lane_x(v)
		list.sort_custom(func(a: Vehicle, b: Vehicle) -> bool: return a.s < b.s)
		for j: int in range(1, list.size()):
			list[j].s = maxf(list[j].s, list[j - 1].s + list[j - 1].half_len + list[j].half_len + 15.0)
	_rebin()
	if visuals_enabled:
		_show_wait = 0.0
		_update_visuals(0.0, 1000)


func world_pos(v: Vehicle, up: float = 0.8) -> Vector3:
	return track.sample(v.s) * Vector3(v.x, up, 0.0)


## True when the road between two points hides one from the other.
func is_blind(from_s: float, to_s: float) -> bool:
	for c: float in _crests:
		if c > from_s + 5.0 and c < to_s - 2.0:
			return true
	return false


func _find_crests() -> void:
	_crests.clear()
	var known: Variant = track.get("crests")
	if known is PackedFloat32Array:
		_crests = (known as PackedFloat32Array).duplicate()
	var s: float = 40.0
	while s < track.length - 40.0:
		# A crest hides a car when the slope falls by more than about 9% within 80 m.
		if track.grade(s - 40.0) - track.grade(s + 40.0) > 0.09:
			if not Array(_crests).any(func(c: float) -> bool: return absf(c - s) < 60.0):
				_crests.append(s)
			s += 80.0
		else:
			s += 10.0


func _populate(count: int) -> void:
	vehicles.clear()
	var often: Dictionary = TrafficMix.weights(_venue_id())
	var names: Array = often.keys()
	var total: float = 0.0
	for k: String in names:
		total += often[k]
	var ahead: int = roundi(count * 0.6)
	for i: int in count:
		var v := Vehicle.new()
		var pick: float = _rng.randf() * total
		v.kind = names[0]
		for k: String in names:
			pick -= often[k]
			if pick <= 0.0:
				v.kind = k
				break
		var size: Vector3 = KINDS[v.kind]["size"]
		v.half_len = size.x * 0.5
		v.half_wid = size.y * 0.5
		v.height = size.z
		v.mass_kg = float(KINDS[v.kind]["mass"]) * _rng.randf_range(0.95, 1.15)
		v.dir = 1 if i < ahead else -1
		v.lane = 0 if _rng.randf() < 0.42 and size.x < 6.0 and not KINDS[v.kind].has("slow") else 1
		v.cruise = float(KINDS[v.kind]["v"]) * _rng.randf_range(0.9, 1.12)
		if v.lane == 0:
			v.cruise *= 1.12
		v.speed = v.cruise
		v.paint = _rng.randi() % PAINTS.size()
		v.dirt = _rng.randf_range(0.1, 0.7)
		var n: int = ahead if v.dir > 0 else count - ahead
		var j: int = i if v.dir > 0 else i - ahead
		var span: float = track.length - START_CLEAR
		v.s = START_CLEAR + span * (j + _rng.randf_range(0.15, 0.85)) / maxf(1.0, n)
		# Even on a quiet road, riders catch one vehicle and meet another in the opening seconds.
		if j == 0:
			v.s = FIRST_AHEAD if v.dir > 0 else FIRST_ONCOMING
			v.s += _rng.randf_range(0.0, 40.0) + v.half_len
		v.x = _lane_x(v)
		vehicles.append(v)


func _lane_x(v: Vehicle) -> float:
	var hw: float = track.half_width(v.s)
	var x: float = hw * (0.26 if v.lane == 0 else 0.73)
	if v.blind:
		x = hw - v.half_wid - 0.1   # pulled over to the edge where riders cannot see it in time
	return x * v.dir * RoadTrack.KEEP


## Where a vehicle will be across the road after some seconds, as far as a rider can tell: it goes on moving over
## the way it does now, and everybody knows that cars keep to the edge near the top of a hill (blind) and come back after.
func x_ahead(v: Vehicle, seconds: float) -> float:
	var hw: float = track.half_width(v.s)
	var home: float = hw * (0.26 if v.lane == 0 else 0.73) * v.dir * RoadTrack.KEEP
	var edge: float = (hw - v.half_wid - 0.1) * v.dir * RoadTrack.KEEP
	var from: float = 0.0              # when it starts to move over
	var to_x: float = edge if v.blind else home
	if v.speed > 3.0:
		for c: float in _crests:
			var enter: float = (c - 15.0 - v.s) / v.speed if v.dir > 0 else (v.s - c - 130.0) / v.speed
			var leave: float = enter + 145.0 / v.speed
			if v.blind and enter <= 0.0 and leave > 0.0 and leave < seconds:
				from = leave
				to_x = home
			elif not v.blind and enter > 0.0 and enter < seconds:
				from = enter
				to_x = edge
	if from <= 0.0 and v.side * (to_x - v.x) < -0.2:
		return v.x + v.side * minf(seconds, 1.0)      # round something that lies there
	return move_toward(v.x, to_x, minf(1.4, v.speed * 0.175) * maxf(0.0, seconds - from))


func _drive(v: Vehicle, dt: float) -> void:
	v.horn_wait = maxf(0.0, v.horn_wait - dt)
	var want: float = v.cruise
	var k: float = absf(track.curvature(v.s + v.dir * 25.0))
	if k > 0.0005:
		want = minf(want, sqrt(3.2 / k))
	var tyres: float = HEAVY_BRAKES if v.mass_kg > 6000.0 else BRAKES
	var firm: float = minf(8.5, tyres)
	var lying: Array[Vector3] = []     # how far ahead, x, how much it matters
	var need: float = 0.0
	v.blind = false
	for c: float in _crests:
		if v.s > c - 15.0 and v.s < c + 130.0:
			v.blind = true
	v.react = maxf(0.0, v.react - dt)
	if v.hold > 0.0:
		v.hold -= dt
		want = 0.0 if v.react <= 0.0 else v.speed
	# Follow the vehicle in front, and stop for bikes and riders on the road.
	var ahead_from: float = v.s if v.dir > 0 else v.s - 70.0
	for o: Vehicle in between(ahead_from, ahead_from + 70.0):
		if o.across != 0:
			# Give way to a car that is on the crossing.
			var to_it: float = (o.s - v.s) * v.dir - o.half_len - v.half_len
			if o.going and to_it > 0.0 and absf(o.x) < track.half_width(o.s) + o.half_wid:
				want = minf(want, _follow(to_it - 3.0, 0.0))
			continue
		if o == v or o.dir != v.dir or absf(o.x - v.x) > o.half_wid + v.half_wid:
			continue
		var gap: float = (o.s - v.s) * v.dir - o.half_len - v.half_len
		if (o.s - v.s) * v.dir > 0.0:
			want = minf(want, _follow(gap - 4.0, o.speed))
	for b: BikeBase in bikes:
		if b.is_dismounted() or b.state == BikeBase.State.BUSTED:
			# The bike and its rider may lie apart, or still be sliding. Stop short of whichever comes first.
			var spots: Array[Vector2] = b.rest_spots()
			spots.append(Vector2(b.s, b.x))
			if b.is_dismounted():
				spots.append(Vector2(b.rider_s, b.rider_x))
			for i: int in spots.size():
				var spot: Vector2 = spots[i]
				var to: float = (spot.x - v.s) * v.dir
				var past: float = absf(spot.y - v.x) - v.half_wid
				if to > -v.half_len - 1.0 and to < 60.0:
					lying.append(Vector3(to, spot.y, 10.0 if i % 2 == 1 else 3.0))
				if to < 0.0 or to > 95.0 or past > 3.2:
					continue
				want = minf(want, _follow(to - v.half_len - 6.0, 0.0))
				if to < 45.0 and v.speed > 6.0:
					_sound_horn(v)
				if past < 0.8:
					need = maxf(need, v.speed * v.speed / (2.0 * maxf(0.3, to - v.half_len - 1.5)))
			continue
		var ds: float = (b.s - v.s) * v.dir
		if ds < 0.0 or ds > 75.0 or absf(b.x - v.x) > v.half_wid + 0.5:
			continue
		var bike_v: float = b.speed * v.dir
		if bike_v < v.speed:
			want = minf(want, _follow(ds - v.half_len - 3.0, maxf(0.0, bike_v)))
		if ds < 45.0 and bike_v < v.speed - 6.0:
			_sound_horn(v)
	firm = clampf(need, firm, tyres)
	# Round him if the brakes alone will not do, and no turning back in until the tail is past him.
	var to_x: float = _lane_x(v)
	var quick: float = 1.4
	if not lying.is_empty() and v.speed > 0.5:
		to_x = _way_round(v, lying, to_x if need < tyres * 0.7 else v.x)
		if need > tyres * 0.7 or absf(to_x - _lane_x(v)) > 0.05:
			quick = 3.4
	var was: bool = v.braking
	if want < v.speed - 0.3:
		v.speed = maxf(want, v.speed - firm * dt)
		v.braking = true
		if not was and v.speed - want > 12.0:
			braking_hard.emit(v, world_pos(v, 0.1))
	else:
		v.speed = maxf(minf(want, v.speed + 2.2 * dt), v.speed - firm * dt)
		v.braking = v.hold > 0.0 or v.speed < 0.3
	v.s += v.vel() * dt
	# Across the road a car moves only as it rolls: it turns in, and straightens up again.
	quick = minf(quick, v.speed * (0.3 if quick > 2.0 else 0.175))
	var away: float = to_x - v.x
	v.side = move_toward(v.side, signf(away) * minf(quick, sqrt(2.0 * quick * 1.2 * absf(away))), (14.0 if quick > 1.4 else 3.0) * dt)
	v.x = move_toward(v.x, to_x, v.side * signf(away) * dt) if v.side * away > 0.0 else v.x + v.side * dt
	if v.s > track.length + 60.0:
		_recycle(v, 0.0)
	elif v.s < 0.0:
		_recycle(v, track.length + 40.0)


## Where to put the car so that nobody lying there is under it: near `from`, on the road or its shoulder.
func _way_round(v: Vehicle, lying: Array[Vector3], from: float) -> float:
	var room: float = track.half_width(v.s) + minf(track.shoulder(v.s), 1.5) - v.half_wid
	var best: float = from
	var least: float = INF
	var tries: Array[float] = [from]
	for l: Vector3 in lying:
		tries.append(l.y + v.half_wid + 0.75)
		tries.append(l.y - v.half_wid - 0.75)
	for to: float in tries:
		if absf(to) > room and to != from:
			continue
		var cost: float = absf(to - from) + absf(to - v.x) * 0.5
		for l: Vector3 in lying:
			cost += l.z * clampf((v.half_wid + 0.7 - absf(to - l.y)) / 0.4, 0.0, 1.0)
		if cost < least:
			least = cost
			best = to
	return best


## One car waits at each crossing, on one side or the other.
func _place_crossers(tier: int) -> void:
	var at: Variant = track.get("crossings")
	if not at is PackedFloat32Array:
		return
	var cross: Array = TrafficMix.cross_kinds(_venue_id())
	for c: float in (at as PackedFloat32Array):
		if c < START_CLEAR or c > track.length - 60.0 or _rng.randf() > 0.45 + 0.15 * tier:
			continue
		var v := Vehicle.new()
		v.kind = cross[_rng.randi() % cross.size()]
		var size: Vector3 = KINDS[v.kind]["size"]
		v.half_len = size.y * 0.5
		v.half_wid = size.x * 0.5
		v.height = size.z
		v.mass_kg = KINDS[v.kind]["mass"]
		v.paint = _rng.randi() % PAINTS.size()
		v.dirt = 0.4
		v.across = 1 if _rng.randf() < 0.5 else -1
		v.s = c - 1.7 * v.across * RoadTrack.KEEP     # on the proper side of its own street
		v.x = -v.across * _wait_x(v)
		vehicles.append(v)


func _wait_x(v: Vehicle) -> float:
	return track.half_width(v.s) + track.shoulder(v.s) + v.half_wid + 1.2


## Sounds the horn, then pulls out while the first rider is still far enough off to steer or brake.
func _drive_across(v: Vehicle, dt: float) -> void:
	v.horn_wait = maxf(0.0, v.horn_wait - dt)
	v.hold = maxf(0.0, v.hold - dt)
	var clear: bool = true
	for b: BikeBase in bikes:
		if absf(b.s - v.s) < 7.0 and (b.is_dismounted() or b.speed < 6.0) and absf(b.x) < 14.0:
			clear = false
	for o: Vehicle in between(v.s - 48.0, v.s + 48.0):
		if o.across == 0 and (v.s - o.s) * o.dir > -o.half_len and not v.going:
			clear = false
	if not v.going:
		v.speed = 0.0
		var nearest: float = INF
		var first: BikeBase = null
		for b: BikeBase in bikes:
			var gap: float = v.s - b.s
			if b.is_riding() and gap > 0.0 and gap < nearest and b.speed > 12.0:
				nearest = gap
				first = b
		if first == null or first == v.skip:
			return
		var due: float = nearest / first.speed
		if due < 4.6 and due > 3.4:
			v.skip = first
			if clear:
				v.going = true
				_sound_horn(v)
		return
	var stop: bool = v.hold > 0.0 or not clear
	v.braking = stop
	v.speed = move_toward(v.speed, 0.0 if stop else CROSS_SPEED, (9.0 if stop else 4.5) * dt)
	var left: float = sqrt(12.0 * maxf(0.0, _wait_x(v) - v.x * v.across) + 0.01)      # draws up at the far kerb
	if v.speed > left:
		v.speed = left
		v.braking = true
	v.x += v.across * v.speed * dt
	if v.shove != 0.0:                 # pushed sideways, tyres scrubbing
		v.s += v.shove * dt
		v.shove = move_toward(v.shove, 0.0, 7.0 * dt)
	if v.x * v.across > _wait_x(v):
		v.speed = 0.0
		# Turns round out of sight, ready for the next group.
		if focus == null or absf(focus.s - v.s) > SHOW_AHEAD or focus.s > v.s + SHOW_BEHIND:
			v.across = -v.across
			v.going = false


func _follow(gap: float, lead_speed: float) -> float:
	return 0.0 if gap <= 0.0 else sqrt(lead_speed * lead_speed + 2.0 * 6.0 * gap)


## Send a vehicle back to the other end, but only where no rider can see it arrive.
func _recycle(v: Vehicle, to_s: float) -> void:
	for b: BikeBase in bikes:
		if absf(b.s - to_s) < 480.0 and (b == focus or b.state != BikeBase.State.FINISHED):
			v.speed = 0.0       # parked past the end of the course until it is clear
			v.s = track.length + 60.1 if v.dir > 0 else -0.1
			return
	for o: Vehicle in vehicles:
		if o != v and o.across == 0 and o.dir == v.dir and absf(o.s - to_s) < 20.0 + o.half_len + v.half_len:
			return
	v.s = to_s
	v.speed = v.cruise
	v.x = _lane_x(v)
	if v.damage != null:        # comes back as another vehicle
		v.damage = null
		if v.node != null:
			_show_damage(v.node, null)


func _sound_horn(v: Vehicle) -> void:
	if v.horn_wait <= 0.0:
		v.horn_wait = 3.5
		horn.emit(v, world_pos(v))


func _rebin() -> void:
	_bins.clear()
	for v: Vehicle in vehicles:
		var i: int = floori(v.s / BIN)
		if not _bins.has(i):
			_bins[i] = []
		_bins[i].append(v)


# --- Visuals -----------------------------------------------------------------------------------

## At most `budget` new vehicles are built per pass, so that traffic coming into view cannot stutter.
func _update_visuals(dt: float, budget: int = 1) -> void:
	_show_wait -= dt
	if _show_wait <= 0.0 and focus != null:
		_show_wait = 0.2
		for v: Vehicle in vehicles:
			var d: float = v.s - focus.s
			var show: bool = d > -SHOW_BEHIND and d < SHOW_AHEAD and v.s > 0.0 and v.s < track.length + 60.0
			if show and v.node == null:
				var spare: bool = not (_pool.get(v.kind, []) as Array).is_empty()
				if spare or budget > 0 or absf(d) < 250.0:
					v.node = _take(v)
					NumberPlates.dress(v.node, v.kind, NumberPlates.of_vehicle(_rng.seed, vehicles.find(v), v.kind))
					if v.damage != null:
						_show_damage(v.node, v.damage)
					if not spare:
						budget -= 1
			elif not show and v.node != null:
				_give(v)
	for v: Vehicle in vehicles:
		if v.node == null:
			continue
		var f: Transform3D
		if v.across == 0 and v.node.has_meta("axles"):
			f = _on_axles(v)
		else:
			f = track.sample(v.s).translated_local(Vector3(v.x, 0.0, 0.0))
		if v.across != 0:
			f.origin = track.ground_point(v.s, v.x) if track.has_method("ground_point") else f.origin
			f = f.rotated_local(Vector3.UP, -PI * 0.5 * v.across)
		elif not v.node.has_meta("axles"):
			f = f.rotated_local(Vector3.UP, (PI if v.dir < 0 else 0.0) - v.dir * _slant(v))
		v.node.global_transform = _rocked(v, f, dt)
		VehicleLook.animate(v.node, v.speed * dt, v.braking)


## The way its nose points when it changes lanes, radians from the road.
func _slant(v: Vehicle) -> float:
	return clampf(v.side / maxf(v.speed, 5.0), -0.3, 0.3)


## A long vehicle stands on its front and rear axles, so it rides over crests and round bends as one of its
## length does. A trailer hangs on its hitch and follows with its own axles.
func _on_axles(v: Vehicle) -> Transform3D:
	var a: Vector4 = v.node.get_meta("axles")       # front, rear, hitch, trailer: metres behind the middle
	var f: Transform3D = _between_axles(v, _road_at(v, a.x), _road_at(v, a.y), a.y)
	if v.node.has_meta("trailer"):
		var hang: Transform3D = f.affine_inverse() * _between_axles(v, f * Vector3(0.0, 0.0, a.z), _road_at(v, a.w), a.w)
		v.node.set_meta("hang", hang)
		for part: Array in v.node.get_meta("trailer"):
			(part[0] as Node3D).transform = hang * (part[1] as Transform3D)
	return f


func _road_at(v: Vehicle, back: float) -> Vector3:
	return track.sample(v.s - v.dir * back) * Vector3(v.x - _slant(v) * back, 0.0, 0.0)


func _between_axles(v: Vehicle, front: Vector3, rear: Vector3, rear_z: float) -> Transform3D:
	var z: Vector3 = (rear - front).normalized()
	var x: Vector3 = track.sample(v.s - v.dir * rear_z).basis.y.cross(z).normalized()
	return Transform3D(Basis(x, z.cross(x), z), rear - z * rear_z)


## The body on its springs: it dives under the brakes, squats when it pulls away, leans out of a bend and
## rocks after a knock. The wheels stay on the road.
func _rocked(v: Vehicle, f: Transform3D, dt: float) -> Transform3D:
	var push: float = clampf((v.speed - v.was_speed) / dt, -11.0, 4.0) if dt > 0.0 else 0.0
	var bend: float = 0.0
	if v.across == 0:
		bend = track.curvature(v.s) * v.speed * v.speed + (clampf((v.side - v.was_side) / dt, -6.0, 6.0) if dt > 0.0 else 0.0)
	v.was_speed = v.speed
	v.was_side = v.side
	var soft: float = clampf(2000.0 / v.mass_kg, 0.35, 1.2)
	var to := Vector2(push * 0.0028 * soft, clampf(bend * v.dir * -0.006, -0.05, 0.05))
	if v.rock.length_squared() + v.rock_v.length_squared() < 0.000001 and absf(push) < 1.0 and absf(to.y) < 0.001:
		if v.rock == Vector2.ZERO:
			return f
		v.rock = Vector2.ZERO
		v.rock_v = Vector2.ZERO
	else:
		var slow: float = 1.0 if v.mass_kg < 6000.0 else 0.66
		v.rock_v += ((to - v.rock) * 95.0 * slow * slow - v.rock_v * 5.0 * slow) * dt
		v.rock += v.rock_v * dt
	var turn := Basis(Vector3.RIGHT, v.rock.x) * Basis(Vector3.BACK, -v.rock.y)
	if v.node.has_meta("wheels"):
		var back: Basis = turn.inverse()
		for w: Node3D in v.node.get_meta("wheels"):
			if not w.has_meta("rest"):
				w.set_meta("rest", w.position)
			var at: Vector3 = w.get_meta("rest")
			if w.has_meta("towed") and v.node.has_meta("hang"):
				at = (v.node.get_meta("hang") as Transform3D) * at
			w.position = back * at
	return Transform3D(f.basis * turn, f.origin)


## Vehicles are pooled by kind and repainted when they are used again.
func _take(v: Vehicle) -> Node3D:
	var spares: Array = _pool.get(v.kind, [])
	if spares.is_empty():
		return _new_node(v.kind, v.paint, v.dirt)
	var old: Node3D = spares.pop_back()
	if v.kind == "lorry":
		LorryLook.dress(old, v.paint % 2)
	SmallCars.dress(old, v.kind, v.paint)
	var paint: Material = VehicleLook._paint(PAINTS[v.paint], v.dirt)
	for part: Array in old.get_meta("painted", []):
		if part[1] < 0:
			(part[0] as MeshInstance3D).material_override = paint
		else:
			(part[0] as MeshInstance3D).set_surface_override_material(part[1], paint)
	old.visible = true
	return old


func _new_node(kind: String, paint: int, dirt: float) -> Node3D:
	_load_kind(kind)
	var n: Node3D = _wrap_model(kind, paint, dirt) if _models.has(kind) else null
	if n != null:
		if kind == "lorry":
			LorryLook.dress(n, paint % 2)
		SmallCars.dress(n, kind, paint)
		VehicleSigns.add(n, kind, _venue_id(), _built)
		_built += 1
	if n == null:
		n = VehicleLook.build(KINDS[kind]["look"], KINDS[kind]["size"], PAINTS[paint], dirt, night)
	add_child(n)
	return n


func _give(v: Vehicle) -> void:
	v.node.visible = false
	_show_damage(v.node, null)
	_pool.get_or_add(v.kind, []).append(v.node)
	v.node = null


# --- Damage ------------------------------------------------------------------------------------

## One vehicle at a time is worked out on another thread, then shown.
func _update_damage(dt: float) -> void:
	if _pieces != null:
		_pieces.step(dt)
	if not _job.is_empty() and WorkerThreadPool.is_task_completed(_job["task"]):
		_finish_job()
	if _job.is_empty() and not _repairs.is_empty():
		var v: Vehicle = _repairs.pop_front()
		if v.damage != null:
			_start_job(v)


func _start_job(v: Vehicle) -> void:
	var names: Dictionary = {}
	if v.node != null:
		var hulls: Dictionary = v.node.get_meta("hulls", {})
		for key: String in hulls:
			var list: Array[String] = []
			var base: Mesh = hulls[key][1]
			for q: int in base.get_surface_count():
				var m: Material = base.surface_get_material(q)
				list.append(m.resource_name if m != null else "")
			names[key] = list
	if names.is_empty():
		return
	for t: String in VehicleDamage.TAILS:        # load() on a worker thread leaks a small engine object each time
		var path: String = "%s/%s%s.res" % [VehicleDamage.DATA_DIR, SmallCars.model(v.kind), t]
		if ResourceLoader.exists(path):
			ResourceLoader.load_threaded_request(path)
	var out: Dictionary = {"names": names}
	var hits: Array[VehicleDamage.Dent] = v.damage.dents.duplicate()
	_job = {"v": v, "damage": v.damage, "version": v.damage.version, "out": out,
			"task": WorkerThreadPool.add_task(VehicleDamage.work.bind(SmallCars.model(v.kind), hits, out), false, "vehicle dents")}


func _finish_job() -> void:
	WorkerThreadPool.wait_for_task_completion(_job["task"])
	var v: Vehicle = _job["v"]
	var damage: VehicleDamage = _job["damage"]
	var out: Dictionary = _job["out"]
	var newest: bool = damage.version == _job["version"]
	_job = {}
	if v.damage != damage or not newest:   # gone, or hit again meanwhile and already waiting
		return
	damage.meshes = out["meshes"]
	if v.node != null:
		_show_damage(v.node, damage)
		if not damage.dents.is_empty() and damage.dents[-1].found and damage.dents[-1].depth > 0.03:
			_scatter(v, damage.dents[-1], bool(out["lamp"]) and not damage.lamp_broken)
	damage.lamp_broken = damage.lamp_broken or bool(out["lamp"])


func _scatter(v: Vehicle, d: VehicleDamage.Dent, lamp: bool) -> void:
	if _pieces == null:
		_pieces = VehicleDamage.Pieces.new()
		_pieces.track = track
		add_child(_pieces)
	var at: Vector3 = v.node.global_transform * (d.at - d.dir * 0.08)
	var out_dir: Vector3 = -(v.node.global_basis * d.dir)
	var vel: Vector3 = -track.sample(v.s).basis.z * v.vel() + out_dir * 2.5
	var mats: Array[Material] = [VehicleLook._plain("trim", Color(0.035, 0.035, 0.038), 0.0, 0.62)]
	if not (v.node.get_meta("painted", []) as Array).is_empty():
		mats.append(VehicleLook._paint(PAINTS[v.paint], v.dirt))
	elif v.node.has_meta("coat"):
		mats.append(VehicleLook._paint(v.node.get_meta("coat"), v.dirt))
	_pieces.throw(at, vel, mats, clampi(roundi(d.depth * 28.0), 1, 4))
	if lamp:
		Fx.spawn(&"glass", at, out_dir, 0.8, vel)


## Puts the dented meshes on a vehicle, or with null the shared ones back.
func _show_damage(n: Node3D, damage: VehicleDamage) -> void:
	if not n.has_meta("hulls") or (damage == null and not n.has_meta("scuffs")):
		return
	for old: MeshInstance3D in n.get_meta("scuffs", []):
		old.get_parent().remove_child(old)
		old.queue_free()
	n.remove_meta("scuffs")
	VehicleSigns.bend(n, damage.dents if damage != null else [])
	var hulls: Dictionary = n.get_meta("hulls")
	var scuffs: Array[MeshInstance3D] = []
	for key: String in hulls:
		var m: MeshInstance3D = hulls[key][0]
		var base: Mesh = hulls[key][1]
		var made: Array = damage.meshes.get(key, []) if damage != null else []
		if made.is_empty() or (made[0] as Mesh).get_surface_count() != base.get_surface_count():
			_swap_mesh(m, base)
			continue
		for q: int in base.get_surface_count():
			(made[0] as ArrayMesh).surface_set_material(q, base.surface_get_material(q))
		_swap_mesh(m, made[0])
		if made[1] != null:
			var s := MeshInstance3D.new()
			s.mesh = made[1]
			var mats: Array[Material] = VehicleDamage.scuff_materials()
			for q: int in 2:
				s.set_surface_override_material(q, mats[q])
			s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			s.visibility_range_begin = m.visibility_range_begin
			s.visibility_range_end = m.visibility_range_end
			m.add_child(s)
			scuffs.append(s)
	if damage != null:
		n.set_meta("scuffs", scuffs)


## Paint and lamp colours are set per vehicle and must survive the change of mesh.
func _swap_mesh(m: MeshInstance3D, to: Mesh) -> void:
	if m.mesh == to:
		return
	var own: Array[Material] = []
	for q: int in m.get_surface_override_material_count():
		own.append(m.get_surface_override_material(q))
	m.mesh = to
	for q: int in mini(own.size(), m.get_surface_override_material_count()):
		m.set_surface_override_material(q, own[q])


func _exit_tree() -> void:
	if not _job.is_empty():
		WorkerThreadPool.wait_for_task_completion(_job["task"])
		_job = {}


## Only the vehicles that can come on this road are loaded.
func _load_models() -> void:
	_models.clear()
	for k: String in kinds_here():
		_load_kind(k)


func kinds_here() -> Array[String]:
	var venue: String = _venue_id()
	var out: Array[String] = []
	for list: Array in [TrafficMix.weights(venue).keys(), TrafficMix.cross_kinds(venue), TrafficMix.warm_kinds(venue)]:
		for k: String in list:
			if not out.has(k):
				out.append(k)
	return out


## kind.glb, kind_lod1.glb and kind_lod2.glb. The far versions are optional.
func _load_kind(k: String) -> void:
	if _models.has(k) or _missing.has(k):
		return
	var list: Array[PackedScene] = []
	for tail: String in ["", "_lod1", "_lod2"]:
		var path: String = "%s/%s%s.glb" % [MODEL_DIR, SmallCars.model(k), tail]
		if ResourceLoader.exists(path):
			var scene: PackedScene = load(path) as PackedScene
			if scene != null:
				list.append(scene)
	if list.is_empty():
		_missing.append(k)
		push_warning("Traffic: no model for %s, building a simple one" % k)
		return
	_models[k] = list
	if k == "lorry":           # its second paint, so that no picture is loaded while racing
		for scene: PackedScene in list:
			var one: Node3D = scene.instantiate() as Node3D
			LorryLook.dress(one, 1)
			one.free()


## Models are full scale, face -Z and stand on y = 0. Wheels are separate nodes named Wheel*.
func _wrap_model(kind: String, colour: int, dirt: float) -> Node3D:
	var list: Array = _models[kind]
	var painted: Array = []
	var root := Node3D.new()
	var wheels: Array[Node3D] = []
	var hulls: Dictionary = {}   # "lod/node" -> [mesh instance, shared mesh]
	var paint: Material = VehicleLook._paint(PAINTS[colour], dirt)
	for i: int in list.size():
		var part: Node3D = (list[i] as PackedScene).instantiate() as Node3D
		if part == null:
			continue
		root.add_child(part)
		for m: MeshInstance3D in part.find_children("*", "MeshInstance3D", true, false):
			if String(m.name) in VehicleDamage.HULLS:
				hulls["%d/%s" % [i, m.name]] = [m, m.mesh]
			m.visibility_range_begin = LODS_AT[i]
			m.visibility_range_end = LODS_AT[i + 1] if i + 1 < list.size() else 0.0
			if i == 0:
				m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			for q: int in m.mesh.get_surface_count():
				var own: Material = m.mesh.surface_get_material(q)
				if own != null and own.resource_name.begins_with("Paint") and not own.resource_name in ["Paint_Black", "Paint_Red"]:
					m.set_surface_override_material(q, paint)
					painted.append([m, q])
		if i < 2:
			for w: Node in part.find_children("*Wheel*", "Node3D", true, false):
				wheels.append(w as Node3D)
	if root.get_child_count() == 0:
		root.free()
		return null
	root.set_meta("painted", painted)
	root.set_meta("hulls", hulls)
	root.set_meta("wheels", wheels)
	root.set_meta("radius", maxf(0.18, wheels[0].position.y) if not wheels.is_empty() else 0.34)
	_find_lenses(root)
	VehicleLook.add_beam(root, KINDS[kind]["size"], night)
	_find_axles(root, KINDS[kind]["size"])
	return root


## Where a long vehicle stands on the road, and which parts belong to its trailer. Also the dark patch under it.
func _find_axles(root: Node3D, size: Vector3) -> void:    # length, width, height
	var own: Array[float] = []
	var towed: Array[float] = []
	var parts: Array[Array] = []
	for m: Node3D in root.find_children("*", "Node3D", true, false):
		var wheel: bool = String(m.name).contains("Wheel")
		if String(m.name).begins_with("Trailer"):
			if wheel:
				towed.append(m.position.z)
				m.set_meta("towed", true)
				m.set_meta("rest", m.position)
			parts.append([m, m.transform])
		elif wheel:
			own.append(m.position.z)
	if size.x < 6.0 or own.is_empty():
		root.add_child(Fx.contact_shadow(Vector2(size.y, size.x)))
		return
	var front: float = own.min()
	var rears: Array[float] = own.filter(func(z: float) -> bool: return z > front + 1.0)
	var rear: float = rears.reduce(func(sum: float, z: float) -> float: return sum + z, 0.0) / rears.size()
	if towed.is_empty():
		root.set_meta("axles", Vector4(front, rear, 0.0, 0.0))
		root.add_child(Fx.contact_shadow(Vector2(size.y, size.x)))
		return
	var last: float = towed.reduce(func(sum: float, z: float) -> float: return sum + z, 0.0) / towed.size()
	root.set_meta("axles", Vector4(front, rear, rear, last))
	for span: Vector2 in [Vector2(-size.x * 0.5, rear + 1.2), Vector2(rear + 1.2, size.x * 0.5)]:
		var shade: Node3D = Fx.contact_shadow(Vector2(size.y, span.y - span.x))
		shade.position.z = (span.x + span.y) * 0.5
		root.add_child(shade)
		if span.y > rear + 2.0:
			parts.append([shade, shade.transform])
	root.set_meta("trailer", parts)


## The models carry their own lamps: light the headlamps at night and the red lenses when braking.
func _find_lenses(root: Node3D) -> void:
	var tails: Array = []
	for m: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		for q: int in m.mesh.get_surface_count():
			var own: Material = m.mesh.surface_get_material(q)
			if own == null:
				continue
			if own.resource_name in ["Lens_Red", "Lamp_RedDark", "LED_Red", "Lamp_Red"]:
				tails.append([m, q])
			elif night and own.resource_name in ["Lamp_Glass", "LED", "Lens"]:
				m.set_surface_override_material(q, VehicleLook._lamp("head_night"))
	var idle: String = "tail_night" if night else "tail_day"
	for a: Array in tails:
		(a[0] as MeshInstance3D).set_surface_override_material(a[1], VehicleLook._lamp(idle))
	root.set_meta("lenses", tails)
	root.set_meta("idle", idle)
	root.set_meta("lit", false)


## Unbranded vehicles built in code: lofted bodies with clearcoat paint, glass, lamps and wheels.
class VehicleLook:
	## Side profiles as x = distance from the nose (0..1), y = height (0..1).
	const BODY := {
		"sedan": [0.0, 0.42, 0.04, 0.50, 0.27, 0.60, 0.72, 0.64, 0.97, 0.60, 1.0, 0.50],
		"hatch": [0.0, 0.42, 0.04, 0.50, 0.24, 0.60, 0.80, 0.64, 0.98, 0.62, 1.0, 0.50],
		"wagon": [0.0, 0.42, 0.04, 0.50, 0.26, 0.59, 0.80, 0.62, 0.98, 0.61, 1.0, 0.48],
		"suv": [0.0, 0.44, 0.03, 0.54, 0.25, 0.61, 0.80, 0.63, 0.98, 0.62, 1.0, 0.48],
		"pickup": [0.0, 0.42, 0.03, 0.55, 0.27, 0.60, 0.60, 0.60, 0.99, 0.60, 1.0, 0.52],
		"van": [0.0, 0.34, 0.03, 0.42, 0.16, 0.52, 0.50, 0.55, 0.99, 0.55, 1.0, 0.45],
		"truck": [0.0, 0.32, 0.01, 0.42, 0.12, 0.44, 0.24, 0.44, 0.255, 0.27, 1.0, 0.27],
		"bus": [0.0, 0.40, 0.01, 0.43, 0.30, 0.44, 0.70, 0.44, 0.99, 0.44, 1.0, 0.42],
	}
	## Cabin: base front, roof front, roof rear, base rear (0..1 from the nose), glass all round.
	const CABIN := {
		"sedan": [0.25, 0.41, 0.68, 0.86], "hatch": [0.22, 0.38, 0.82, 0.97],
		"wagon": [0.24, 0.39, 0.87, 0.975], "suv": [0.24, 0.36, 0.86, 0.97],
		"pickup": [0.25, 0.35, 0.55, 0.60], "van": [0.10, 0.25, 0.97, 0.99],
		"truck": [0.01, 0.045, 0.225, 0.245], "bus": [0.005, 0.025, 0.985, 0.995],
	}
	static var _cache: Dictionary = {}
	static var _mats: Dictionary = {}

	static func build(kind: String, size: Vector3, paint: Color, dirt: float, night_on: bool) -> Node3D:
		var root := Node3D.new()
		var body := MeshInstance3D.new()
		body.mesh = _body_mesh(kind, size)
		body.material_override = _paint(paint, dirt)
		root.add_child(body)
		var cab: Array = CABIN[kind]
		var belt: float = size.z * (0.60 if size.z < 2.0 else (0.53 if kind == "van" else 0.42))
		var glass := MeshInstance3D.new()
		glass.mesh = _cached("glass" + kind, func() -> Mesh: return _cabin_mesh(size, cab, belt, size.z * 0.955, 0.0))
		glass.material_override = _glass()
		root.add_child(glass)
		var frame := MeshInstance3D.new()
		frame.mesh = _cached("frame" + kind, func() -> Mesh: return _frame_mesh(kind, size, cab, belt))
		frame.material_override = body.material_override
		root.add_child(frame)
		root.set_meta("painted", [[body, -1], [frame, -1]])
		if kind == "truck":
			var cargo := MeshInstance3D.new()
			cargo.mesh = _cached("cargo", func() -> Mesh: return _loft(size, [0.262, 0.30 * size.z, size.z, 0.995, 0.30 * size.z, size.z], 0.05))
			cargo.material_override = _paint(Color(0.66, 0.66, 0.63), 0.8)
			root.add_child(cargo)
		if kind == "pickup":
			var bed := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(size.y * 0.80, 0.04, size.x * 0.34)
			bed.mesh = bm
			bed.position = Vector3(0.0, size.z * 0.603, size.x * 0.30)
			bed.material_override = _plain("bedliner", Color(0.03, 0.03, 0.032), 0.0, 0.85)
			root.add_child(bed)
		_trim(root, size)
		_wheels(root, kind, size)
		add_lights(root, size, night_on)
		return root

	static func animate(n: Node3D, travelled: float, braking: bool) -> void:
		if n.has_meta("wheels"):
			var r: float = n.get_meta("radius")
			var turn: float = fposmod(float(n.get_meta("turn", 0.0)) - travelled / r, TAU)
			n.set_meta("turn", turn)
			var hang: Transform3D = n.get_meta("hang", Transform3D.IDENTITY)
			for w: Node3D in n.get_meta("wheels"):
				w.basis = (hang.basis if w.has_meta("towed") else Basis.IDENTITY) * Basis(Vector3.RIGHT, turn)
		if n.has_meta("lit") and bool(n.get_meta("lit")) != braking:
			n.set_meta("lit", braking)
			for a: Array in n.get_meta("lenses", []):
				(a[0] as MeshInstance3D).set_surface_override_material(a[1], _lamp("brake" if braking else str(n.get_meta("idle"))))
			for t: MeshInstance3D in n.get_meta("tail", []):
				t.material_override = _lamp("brake" if braking else str(n.get_meta("idle")))

	static func add_lights(root: Node3D, size: Vector3, night_on: bool) -> void:
		var tails: Array[MeshInstance3D] = []
		var idle: String = "tail_night" if night_on else "tail_day"
		var y: float = minf(size.z * 0.47, 0.95)
		for side: int in [-1, 1]:
			for front: bool in [true, false]:
				var m := MeshInstance3D.new()
				var b := CapsuleMesh.new()
				b.radius = 0.065
				b.height = 0.36
				b.radial_segments = 12
				b.rings = 4
				m.mesh = b
				m.rotation.z = PI * 0.5
				m.scale = Vector3(1.0, 1.0, 0.45)
				m.position = Vector3(side * (size.y * 0.5 - 0.32), y, (-1.0 if front else 1.0) * (size.x * 0.5 - 0.02))
				m.material_override = _lamp(("head_night" if night_on else "head_day") if front else idle)
				m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				root.add_child(m)
				if not front:
					tails.append(m)
		add_beam(root, size, night_on)
		root.set_meta("tail", tails)
		root.set_meta("idle", idle)
		root.set_meta("lit", false)

	static func add_beam(root: Node3D, size: Vector3, night_on: bool) -> void:
		var y: float = minf(size.z * 0.47, 0.95)
		if night_on:
			var spot := SpotLight3D.new()
			spot.position = Vector3(0.0, y, -size.x * 0.5 - 0.1)
			spot.rotation.x = -0.06
			spot.spot_range = 32.0
			spot.spot_angle = 30.0
			spot.light_energy = 5.0
			spot.light_color = Color(1.0, 0.93, 0.82)
			spot.distance_fade_enabled = true
			spot.distance_fade_begin = 90.0
			spot.distance_fade_length = 30.0
			root.add_child(spot)

	static func _cached(key: String, make: Callable) -> Mesh:
		if not _cache.has(key):
			_cache[key] = make.call()
		return _cache[key]

	static func _body_mesh(kind: String, size: Vector3) -> Mesh:
		return _cached("body" + kind, func() -> Mesh:
			var pts: Array = BODY[kind]
			var rows: Array = []
			var low: float = 0.20 if size.z < 2.0 else 0.32
			for i: int in range(0, pts.size(), 2):
				rows.append_array([pts[i], low + (0.10 if i == 0 or i == pts.size() - 2 else 0.0), pts[i + 1] * size.z])
			return _loft(size, rows, 0.16))

	## rows: [z01, bottom, top] triples. Rounded sections joined nose to tail.
	static func _loft(size: Vector3, rows: Array, corner: float) -> Mesh:
		# Extra stations between the given ones, eased, so the shape is not faceted.
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var stations: Array[Vector3] = []
		var n: int = rows.size() / 3
		for i: int in n - 1:
			for j: int in 4:
				var t: float = j / 4.0
				stations.append(Vector3(rows[i * 3], rows[i * 3 + 1], rows[i * 3 + 2]).lerp(
						Vector3(rows[i * 3 + 3], rows[i * 3 + 4], rows[i * 3 + 5]), t))
		stations.append(Vector3(rows[n * 3 - 3], rows[n * 3 - 2], rows[n * 3 - 1]))
		var rings: Array[PackedVector3Array] = []
		for p: Vector3 in stations:
			var end: float = minf(p.x - stations[0].x, stations[-1].x - p.x) * size.x
			var taper: float = 1.0 if corner < 0.1 else 1.0 - 0.13 * pow(1.0 - clampf(end / 0.7, 0.0, 1.0), 2.0)
			rings.append(_section(size.y * 0.5 * taper, p.y, p.z, corner, (p.x - 0.5) * size.x))
		var m: int = rings[0].size()
		st.set_smooth_group(0)
		for i: int in rings.size() - 1:
			for j: int in m:
				var k: int = (j + 1) % m
				for v: Vector3 in [rings[i][j], rings[i + 1][j], rings[i][k], rings[i][k], rings[i + 1][j], rings[i + 1][k]]:
					st.add_vertex(v)
		st.set_smooth_group(-1)
		for cap: int in 2:
			var ring: PackedVector3Array = rings[0] if cap == 0 else rings[-1]
			var mid := Vector3.ZERO
			for v: Vector3 in ring:
				mid += v / m
			for j: int in m:
				var a: Vector3 = ring[j]
				var b: Vector3 = ring[(j + 1) % m]
				for v: Vector3 in ([mid, a, b] if cap == 0 else [mid, b, a]):
					st.add_vertex(v)
		st.generate_normals()
		return st.commit()

	static func _section(half: float, low: float, high: float, corner: float, z: float) -> PackedVector3Array:
		var out: PackedVector3Array = []
		var r: float = minf(corner, minf(half, (high - low) * 0.5) * 0.9)
		for q: int in 4:
			var cx: float = (half - r) * (1.0 if q == 0 or q == 3 else -1.0)
			var cy: float = (high - r) if q < 2 else (low + r)
			for i: int in 5:
				var a: float = (q + i / 4.0) * PI * 0.5
				out.append(Vector3(cx + cos(a) * r, cy + sin(a) * r, z))
		return out

	## Cabin as a tapered solid. grow pushes it outward a little for the painted frame.
	static func _cabin_mesh(size: Vector3, c: Array, y0: float, y1: float, grow: float) -> Mesh:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.set_smooth_group(-1)
		var tumble: float = 0.80 if size.z < 2.0 else 0.95
		var b: float = size.y * 0.5 * 0.955 + grow
		var t: float = size.y * 0.5 * tumble + grow
		var z: Array[float] = []
		for f: float in c:
			z.append((f - 0.5) * size.x)
		_solid(st, [Vector3(-b, y0, z[0]), Vector3(b, y0, z[0]), Vector3(b, y0, z[3]), Vector3(-b, y0, z[3]),
				Vector3(-t, y1, z[1]), Vector3(t, y1, z[1]), Vector3(t, y1, z[2]), Vector3(-t, y1, z[2])])
		st.generate_normals()
		return st.commit()

	static func _solid(st: SurfaceTool, p: Array) -> void:
		for f: Array in [[0, 1, 5, 4], [1, 2, 6, 5], [2, 3, 7, 6], [3, 0, 4, 7], [4, 5, 6, 7], [3, 2, 1, 0]]:
			for i: int in [0, 2, 1, 0, 3, 2]:
				st.add_vertex(p[f[i]])

	## Roof skin and pillars.
	static func _frame_mesh(kind: String, size: Vector3, c: Array, y0: float) -> Mesh:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.set_smooth_group(-1)
		var tumble: float = 0.80 if size.z < 2.0 else 0.95
		var y1: float = size.z * 0.955
		var b: float = size.y * 0.5 * 0.955
		var t: float = size.y * 0.5 * tumble
		var z0: float = (c[0] - 0.5) * size.x
		var z1: float = (c[1] - 0.5) * size.x
		var z2: float = (c[2] - 0.5) * size.x
		var z3: float = (c[3] - 0.5) * size.x
		var o: float = 0.02
		_solid(st, [Vector3(-t - o, y1 - 0.03, z1 - o), Vector3(t + o, y1 - 0.03, z1 - o),
				Vector3(t + o, y1 - 0.03, z2 + o), Vector3(-t - o, y1 - 0.03, z2 + o),
				Vector3(-t * 0.92, size.z, z1 + 0.12), Vector3(t * 0.92, size.z, z1 + 0.12),
				Vector3(t * 0.92, size.z, z2 - 0.12), Vector3(-t * 0.92, size.z, z2 - 0.12)])
		var posts: Array = [[0.0, 0.0, 0.07], [1.0, 1.0, 0.09], [0.45, 0.42, 0.06]]
		if kind in ["wagon", "suv"]:
			posts.append([0.74, 0.70, 0.06])
		if kind == "bus":
			posts = [[0.0, 0.0, 0.1], [0.17, 0.17, 0.06], [0.34, 0.34, 0.06], [0.5, 0.5, 0.06], [0.67, 0.67, 0.06], [0.84, 0.84, 0.06], [1.0, 1.0, 0.1]]
		for q: Array in posts:
			var zb: float = lerpf(z0, z3, q[0])
			var zt: float = lerpf(z1, z2, q[1])
			for side: int in [-1, 1]:
				var bo: float = side * (b + 0.012)
				var bi: float = side * (b - 0.05)
				var to: float = side * (t + 0.012)
				var ti: float = side * (t - 0.05)
				_solid(st, [Vector3(minf(bo, bi), y0, zb - q[2]), Vector3(maxf(bo, bi), y0, zb - q[2]),
						Vector3(maxf(bo, bi), y0, zb + q[2]), Vector3(minf(bo, bi), y0, zb + q[2]),
						Vector3(minf(to, ti), y1, zt - q[2]), Vector3(maxf(to, ti), y1, zt - q[2]),
						Vector3(maxf(to, ti), y1, zt + q[2]), Vector3(minf(to, ti), y1, zt + q[2])])
		if kind == "van":
			# Solid cargo sides behind the front doors.
			var w: float = b + 0.014
			_solid(st, [Vector3(-w, y0, lerpf(z0, z3, 0.33)), Vector3(w, y0, lerpf(z0, z3, 0.33)), Vector3(w, y0, z3 - 0.1), Vector3(-w, y0, z3 - 0.1),
					Vector3(-t - 0.014, y1, lerpf(z0, z3, 0.33)), Vector3(t + 0.014, y1, lerpf(z0, z3, 0.33)), Vector3(t + 0.014, y1, z3 - 0.1), Vector3(-t - 0.014, y1, z3 - 0.1)])
		st.generate_normals()
		return st.commit()

	static func _trim(root: Node3D, size: Vector3) -> void:
		var dark: Material = _plain("trim", Color(0.035, 0.035, 0.038), 0.0, 0.62)
		var low: float = 0.36 if size.z < 2.0 else 0.50
		var parts: Array = [
			[Vector3(size.y * 0.90, 0.17, 0.12), Vector3(0.0, low, -size.x * 0.5 + 0.02)],
			[Vector3(size.y * 0.90, 0.17, 0.12), Vector3(0.0, low, size.x * 0.5 - 0.02)],
			[Vector3(size.y * 0.52, 0.10, 0.06), Vector3(0.0, low + 0.22, -size.x * 0.5 + 0.01)],
			[Vector3(size.y * 0.86, 0.12, size.x * 0.90), Vector3(0.0, 0.24, 0.0)],
			[Vector3(0.10, 0.13, 0.17), Vector3(-size.y * 0.5 - 0.06, minf(size.z * 0.66, 1.75), -size.x * 0.5 + minf(size.x * 0.29, 1.4))],
			[Vector3(0.10, 0.13, 0.17), Vector3(size.y * 0.5 + 0.06, minf(size.z * 0.66, 1.75), -size.x * 0.5 + minf(size.x * 0.29, 1.4))],
		]
		var mesh: Mesh = _cached("trim%.1f" % size.x, func() -> Mesh:
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			for p: Array in parts:
				var b := BoxMesh.new()
				b.size = p[0]
				st.append_from(b, 0, Transform3D(Basis.IDENTITY, p[1]))
			return st.commit())
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = dark
		root.add_child(mi)

	static func _wheels(root: Node3D, kind: String, size: Vector3) -> void:
		var r: float = 0.33 if size.z < 1.6 else (0.37 if size.z < 2.6 else 0.48)
		var mesh: Mesh = _cached("wheel%.2f" % r, func() -> Mesh: return _wheel_mesh(r))
		var list: Array[Node3D] = []
		var axles: Array[float] = [-size.x * 0.5 + minf(size.x * 0.19, 1.3), size.x * 0.5 - size.x * 0.20]
		for z: float in axles:
			for side: int in [-1, 1]:
				var w := MeshInstance3D.new()
				w.mesh = mesh
				w.position = Vector3(side * (size.y * 0.5 - 0.095), r, z)
				if side < 0:
					w.rotation.y = PI
				root.add_child(w)
				if side > 0:
					list.append(w)
		root.set_meta("wheels", list)
		root.set_meta("radius", r)

	static func _wheel_mesh(r: float) -> Mesh:
		var tyre := SurfaceTool.new()
		tyre.begin(Mesh.PRIMITIVE_TRIANGLES)
		var turn := Basis(Vector3.FORWARD, PI * 0.5)
		var c := CylinderMesh.new()
		c.height = 0.17
		c.top_radius = r * 0.97
		c.bottom_radius = r * 0.97
		c.radial_segments = 28
		tyre.append_from(c, 0, Transform3D(turn, Vector3.ZERO))
		var torus := TorusMesh.new()
		torus.outer_radius = r
		torus.inner_radius = r * 0.66
		torus.rings = 28
		torus.ring_segments = 10
		tyre.append_from(torus, 0, Transform3D(turn, Vector3(0.03, 0.0, 0.0)))
		var mesh: ArrayMesh = tyre.commit()
		mesh.surface_set_material(0, _plain("tyre", Color(0.022, 0.022, 0.024), 0.0, 0.88))
		var rim := SurfaceTool.new()
		rim.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i: int in 7:
			var spoke := BoxMesh.new()
			spoke.size = Vector3(0.03, r * 0.60, r * 0.17)
			var b := Basis(Vector3.RIGHT, TAU * i / 7.0)
			rim.append_from(spoke, 0, Transform3D(b, Vector3(0.095, 0.0, 0.0) + b * Vector3(0.0, r * 0.33, 0.0)))
		var hub := CylinderMesh.new()
		hub.height = 0.05
		hub.top_radius = r * 0.17
		hub.bottom_radius = r * 0.17
		rim.append_from(hub, 0, Transform3D(turn, Vector3(0.10, 0.0, 0.0)))
		rim.commit(mesh)
		mesh.surface_set_material(1, _plain("rim", Color(0.52, 0.53, 0.55), 0.95, 0.32))
		return mesh

	static func _plain(key: String, colour: Color, metal: float, rough: float) -> StandardMaterial3D:
		if not _mats.has(key):
			var m := StandardMaterial3D.new()
			m.albedo_color = colour
			m.metallic = metal
			m.roughness = rough
			_mats[key] = m
		return _mats[key]

	static func _glass() -> StandardMaterial3D:
		if not _mats.has("glass"):
			var m := StandardMaterial3D.new()
			m.albedo_color = Color(0.018, 0.024, 0.026)
			m.metallic = 0.25
			m.metallic_specular = 0.9
			m.roughness = 0.05
			m.clearcoat_enabled = true
			m.clearcoat_roughness = 0.02
			_mats["glass"] = m
		return _mats["glass"]

	static func _lamp(key: String) -> StandardMaterial3D:
		var name_key: String = "lamp_" + key
		if not _mats.has(name_key):
			var m := StandardMaterial3D.new()
			var red: bool = not key.begins_with("head")
			m.albedo_color = Color(0.45, 0.02, 0.015) if red else Color(0.85, 0.87, 0.88)
			m.roughness = 0.08
			m.clearcoat_enabled = true
			m.emission_enabled = true
			m.emission = Color(1.0, 0.05, 0.02) if red else Color(1.0, 0.95, 0.86)
			m.emission_energy_multiplier = {"head_day": 0.6, "head_night": 9.0, "tail_day": 0.15, "tail_night": 1.6, "brake": 6.0}[key]
			_mats[name_key] = m
		return _mats[name_key]

	## Clearcoat paint with metallic flake and road dirt that thickens toward the sills.
	static func _paint(colour: Color, dirt: float) -> ShaderMaterial:
		var key: String = "paint%s%.1f" % [colour.to_html(), dirt]
		if not _mats.has(key):
			if not _mats.has("paint_shader"):
				var sh := Shader.new()
				sh.code = PAINT_CODE
				_mats["paint_shader"] = sh
			var m := ShaderMaterial.new()
			m.shader = _mats["paint_shader"]
			m.set_shader_parameter("paint", colour)
			m.set_shader_parameter("dirt", dirt)
			_mats[key] = m
		return _mats[key]

	const PAINT_CODE := """
shader_type spatial;
uniform vec3 paint : source_color;
uniform float dirt = 0.3;
varying vec3 lp;
varying vec3 ln;
float hash(vec3 p) { p = fract(p * 0.3183 + 0.1); p *= 17.0; return fract(p.x * p.y * p.z * (p.x + p.y + p.z)); }
float noise(vec3 x) {
	vec3 i = floor(x); vec3 f = fract(x); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1,0,0)), f.x), mix(hash(i + vec3(0,1,0)), hash(i + vec3(1,1,0)), f.x), f.y),
		mix(mix(hash(i + vec3(0,0,1)), hash(i + vec3(1,0,1)), f.x), mix(hash(i + vec3(0,1,1)), hash(i + vec3(1,1,1)), f.x), f.y), f.z);
}
void vertex() { lp = VERTEX; ln = NORMAL; }
void fragment() {
	float n = noise(lp * 5.0) * 0.6 + noise(lp * 21.0) * 0.4;
	float grime = clamp(dirt * (1.25 - lp.y * 1.1) + (n - 0.5) * 0.5 * dirt, 0.0, 0.85);
	// Door gaps, drawn as thin dark seams on the sides.
	float side = smoothstep(0.75, 0.95, abs(ln.x));
	float seam = 0.0;
	for (int i = 0; i < 3; i++) {
		float d = abs(lp.z - (-0.75 + float(i) * 1.02));
		seam = max(seam, 1.0 - smoothstep(0.004, 0.004 + fwidth(lp.z) * 1.5, d));
	}
	seam *= side * step(0.3, lp.y);
	ALBEDO = mix(mix(paint, vec3(0.21, 0.17, 0.125), grime), vec3(0.01), seam * 0.85);
	METALLIC = 0.35 * (1.0 - grime);
	ROUGHNESS = mix(0.34 + n * 0.05, 0.92, grime);
	CLEARCOAT = 1.0 - grime;
	CLEARCOAT_ROUGHNESS = 0.05 + grime * 0.5;
}
"""
