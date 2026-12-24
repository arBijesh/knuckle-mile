class_name CrashRig
extends Node3D
## One crash: a 13-part jointed rider and a sliding bike, thrown with the velocities they really had.
## Get one from ImpactWorld.begin(); read it every tick (or call write_to()); release() it on remount.
## TUNING.md limits come first: the slide is braked so that it always ends within SLIDE_LIMIT metres and
## TIME_LIMIT seconds. Nothing here models injury.

signal contact(kind: String, pos: Vector3, normal: Vector3, strength: float, velocity: Vector3)
signal settled(result: Dictionary)

enum Phase { IDLE, MOVING, SETTLED }

const GRAVITY := 14.7            ## 1.5 g: livelier than real, softer than the 22 used for jumps
const SLIDE_LIMIT := 25.0
const BIKE_SLIDE := 21.0         ## what the braking aims for
const BIKE_BACK := 11.0          ## the same when a vehicle knocks both backwards
const LEAD := 5.5                ## the bike comes to rest this far beyond the rider, less after slow crashes
const LEAD_MAX := 8.0
const HARD_BRAKE := 60.0         ## most the added braking may do, m/s^2
const TIME_LIMIT := 3.0          ## both are stopped by now, whatever happens
const EASE_AFTER := 1.9          ## extra damping from here on
const EASY_SPEED := 28.0         ## faster launches are compressed toward this
const MAX_SPIN := 13.0
const LIMB_SPEED := 16.0         ## m/s a limb may move faster than the body
const TORN := 0.16               ## a joint open this far is put back together
const REST_SPEED := 0.55
const RIDER_KG := 91.2           ## sum of PARTS, with helmet and leathers
const RUN_SPEED := 8.0

## name: mass kg, capsule radius, from, to (segment space, -Y down the limb)
const PARTS := {
	"pelvis": [14.0, 0.115, Vector3(-0.05, 0.02, 0), Vector3(0.05, 0.02, 0)],
	"chest": [26.0, 0.125, Vector3(0, 0.16, 0), Vector3(0, 0.38, 0)],
	"head": [6.0, 0.125, Vector3(0, 0.13, 0), Vector3(0, 0.15, 0)],
	"upper_arm": [3.4, 0.050, Vector3(0, -0.03, 0), Vector3(0, -0.25, 0)],
	"forearm": [2.8, 0.042, Vector3(0, -0.04, 0), Vector3(0, -0.32, 0)],
	"thigh": [9.0, 0.075, Vector3(0, -0.06, 0), Vector3(0, -0.36, 0)],
	"shin": [4.4, 0.055, Vector3(0, -0.05, 0), Vector3(0, -0.40, 0)],
	"foot": [2.0, 0.045, Vector3(0, -0.030, 0.02), Vector3(0, -0.030, -0.12)],
}
const ORDER: Array[String] = ["pelvis", "chest", "head", "upper_arm0", "forearm0", "upper_arm1", "forearm1",
	"thigh0", "shin0", "foot0", "thigh1", "shin1", "foot1"]
const PARENT := {"chest": "pelvis", "head": "chest", "upper_arm0": "chest", "upper_arm1": "chest", "forearm0": "upper_arm0",
	"forearm1": "upper_arm1", "thigh0": "pelvis", "thigh1": "pelvis", "shin0": "thigh0", "shin1": "thigh1",
	"foot0": "shin0", "foot1": "shin1"}
## Middle of each cone (pitch forward, spread out), then half angles: swing, twist. Radians.
const CONES := {
	"chest": [-0.25, 0.0, 0.62, 0.45], "head": [0.0, 0.0, 0.65, 0.80], "upper_arm": [0.85, 0.35, 1.25, 1.10],
	"thigh": [0.85, 0.12, 1.00, 0.55], "foot": [0.0, 0.0, 0.50, 0.30],
}
const KNEE := 2.30
const ELBOW := 2.35
const HINGE_SLACK := 0.03

var phase: Phase = Phase.IDLE
var world: ImpactWorld
var rider: Node3D                ## the BikeBase this belongs to, if any
var time: float = 0.0
var start_s: float = 0.0
var start_x: float = 0.0
var bike_s: float = 0.0          ## where the bike lies, road space
var bike_x: float = 0.0
var bike_h: float = 0.0
var rider_s: float = 0.0
var rider_x: float = 0.0
var rider_h: float = 0.0
var rider_travel: float = 0.0    ## metres moved over the ground
var bike_travel: float = 0.0
var side: float = 1.0            ## side the bike lies on, -1 left, 1 right
var result: Dictionary = {}      ## filled when it settles, see _finish()
var rescues: int = 0             ## times a part had to be lifted back above the road (for tests)
var mended: int = 0              ## times a torn joint was put back (for tests)
var governed: int = 0            ## ticks on which the energy guard acted (for tests)

var _bike: RigidBody3D
var _parts: Dictionary = {}      # name -> RigidBody3D
var _all: Array[RigidBody3D] = []
var _inertia: Array[Vector3] = []
var _built_pose: Dictionary = {}
var _twist: Dictionary = {}      # name -> Basis: drawn limb roll minus physical limb roll, fades out
var _arm := Vector2(0.285, 0.265)
var _leg := Vector2(0.425, 0.42)
var _shoulder := Vector3(0.185, 0.47, 0.0)
var _hip := Vector3(0.095, -0.02, 0.0)
var _neck := Vector3(0, 0.508, -0.012)
var _joints: Array[Joint3D] = []
var _way: float = 1.0            # 1 both slide up the road, -1 both are knocked back down it
var _lead: float = LEAD
var _rider_goal: float = BIKE_SLIDE - LEAD
var _bike_goal: float = BIKE_SLIDE
var _energy: float = INF
var _base_y: float = 0.0
var _apart: bool = false
var _spent: bool = false         # the vehicle that was hit has already given its knock
var _pushed: float = 0.0         # seconds since a moving vehicle last touched anything
var _calm: float = 0.0
var _tilt: float = 0.0
var _bike_calm: bool = false
var _wait: Dictionary = {}
var _probe: int = 0
var _last_rider := Vector3.ZERO
var _last_bike := Vector3.ZERO
var _top_speed: float = 50.0


## ---- building -------------------------------------------------------------------------------

func build(new_world: ImpactWorld) -> void:
	process_physics_priority = -5      # before the race, which then reads this tick's places
	world = new_world
	_bike = _body(180.0, ImpactWorld.LAYER_BIKE, 0.50)
	_box(_bike, Vector3(0.30, 0.42, 1.05), Vector3(0, 0.62, 0.02))
	_wheel(_bike, Vector3(0, 0.305, -0.72))
	_wheel(_bike, Vector3(0, 0.315, 0.69))
	_rod(_bike, 0.045, Vector3(-0.34, 0.98, -0.36), Vector3(0.34, 0.98, -0.36))
	_rod(_bike, 0.05, Vector3(-0.27, 0.36, 0.12), Vector3(0.27, 0.36, 0.12))
	_bike.center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	_bike.center_of_mass = Vector3(0, 0.50, 0)
	_bike.inertia = Vector3(38, 40, 16)
	_bike.set_meta(&"surface", "bike")
	for n: String in ORDER:
		var spec: Array = PARTS[_kind(n)]
		var b: RigidBody3D = _body(spec[0], ImpactWorld.LAYER_RIDER, 0.62)
		_rod(b, spec[1], spec[2], spec[3])
		if n == "chest":
			_rod(b, 0.085, Vector3(-0.12, 0.42, 0), Vector3(0.12, 0.42, 0))
		b.name = n
		var l: float = (spec[2] as Vector3).distance_to(spec[3]) + 2.0 * float(spec[1])
		var i: float = maxf(0.02, float(spec[0]) * l * l / 9.0)   # a little above real: steadier joints
		b.inertia = Vector3(i, maxf(0.02, i * 0.5), i)
		b.angular_damp = 1.2
		_parts[n] = b
	_make_joints()
	_all = [_bike]
	for n: String in ORDER:
		_all.append(_parts[n])
	for b: RigidBody3D in _all:
		_inertia.append(b.inertia)
	_sleep()


## Body measurements of a skinned rider: arm and leg (upper, lower lengths), shoulder, hip and neck
## offsets from the pelvis. Rebuilds the joints, so call it while loading, not during a race.
func set_proportions(arm: Vector2, leg: Vector2, shoulder: Vector3, hip: Vector3, neck: Vector3) -> void:
	if arm.is_equal_approx(_arm) and leg.is_equal_approx(_leg) and shoulder.is_equal_approx(_shoulder) \
			and hip.is_equal_approx(_hip) and neck.is_equal_approx(_neck):
		return
	_arm = arm; _leg = leg; _shoulder = shoulder; _hip = hip; _neck = neck
	_make_joints()


func _body(m: float, layer: int, rub: float) -> RigidBody3D:
	var b := RigidBody3D.new()
	b.mass = m
	b.collision_layer = 0
	b.collision_mask = 0
	b.set_meta(&"layer", layer)
	b.continuous_cd = true
	b.gravity_scale = GRAVITY / ImpactWorld._gravity()
	b.linear_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	b.angular_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	b.angular_damp = 0.5
	b.can_sleep = false
	b.freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
	b.max_contacts_reported = 6 if layer == ImpactWorld.LAYER_BIKE else 2
	b.physics_material_override = PhysicsMaterial.new()
	b.physics_material_override.friction = rub
	b.physics_material_override.bounce = 0.05
	b.set_meta(&"surface", "rider")
	add_child(b)
	return b


func _add_shape(b: RigidBody3D, shape: Shape3D, at: Transform3D) -> void:
	var c := CollisionShape3D.new()
	c.shape = shape
	c.transform = at
	b.add_child(c)


func _box(b: RigidBody3D, size: Vector3, at: Vector3) -> void:
	var s := BoxShape3D.new()
	s.size = size
	_add_shape(b, s, Transform3D(Basis.IDENTITY, at))


func _wheel(b: RigidBody3D, at: Vector3) -> void:
	var s := CylinderShape3D.new()
	s.radius = 0.30
	s.height = 0.13
	_add_shape(b, s, Transform3D(Basis(Vector3.BACK, PI * 0.5), at))


func _rod(b: RigidBody3D, r: float, from: Vector3, to: Vector3) -> void:
	var s := CapsuleShape3D.new()
	s.radius = r
	s.height = from.distance_to(to) + 2.0 * r
	var y: Vector3 = (to - from).normalized()
	var x: Vector3 = y.cross(Vector3.BACK if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
	_add_shape(b, s, Transform3D(Basis(x, y, x.cross(y)), (from + to) * 0.5))


static func _kind(n: String) -> String:
	return n.trim_suffix("0").trim_suffix("1")


static func _out(n: String) -> float:
	return -1.0 if n.ends_with("0") else 1.0


## Where a segment hangs from its parent, in the parent's space.
func _anchor(n: String) -> Vector3:
	match _kind(n):
		"head": return _neck
		"upper_arm": return _shoulder * Vector3(_out(n), 1, 1)
		"thigh": return _hip * Vector3(_out(n), 1, 1)
		"forearm": return Vector3(0, -_arm.x, 0)
		"shin": return Vector3(0, -_leg.x, 0)
		"foot": return Vector3(0, -_leg.y, 0)
	return Vector3.ZERO


## Joint limits are measured from the pose the joints are made in, so that pose is the middle of every
## cone, with straight elbows and knees.
static func _cone_middle(n: String) -> Basis:
	var k: String = _kind(n)
	if not CONES.has(k):
		return Basis.IDENTITY
	return Basis(Vector3.BACK, float(CONES[k][1]) * (_out(n) if k in ["thigh", "upper_arm"] else 0.0)) \
			* Basis(Vector3.RIGHT, float(CONES[k][0]))


func _make_joints() -> void:
	for j: Joint3D in _joints:
		remove_child(j)
		j.free()
	_joints.clear()
	_built_pose = {"pelvis": Transform3D.IDENTITY}
	(_parts["pelvis"] as RigidBody3D).transform = Transform3D.IDENTITY
	for n: String in ORDER.slice(1):
		var p: String = PARENT[n]
		var at: Transform3D = _built_pose[p] * Transform3D(_cone_middle(n), _anchor(n))
		_built_pose[n] = at
		(_parts[n] as RigidBody3D).transform = at
	for n: String in ORDER.slice(1):
		var k: String = _kind(n)
		var j: Joint3D
		if k == "forearm" or k == "shin":
			var h := HingeJoint3D.new()
			h.set_flag(HingeJoint3D.FLAG_USE_LIMIT, true)
			# Turning is measured the other way round from a right-handed rotation about the hinge.
			h.set_param(HingeJoint3D.PARAM_LIMIT_LOWER, -ELBOW if k == "forearm" else -HINGE_SLACK)
			h.set_param(HingeJoint3D.PARAM_LIMIT_UPPER, HINGE_SLACK if k == "forearm" else KNEE)
			h.transform = (_built_pose[n] as Transform3D) * Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3.ZERO)
			j = h
		else:
			var c := ConeTwistJoint3D.new()
			c.set_param(ConeTwistJoint3D.PARAM_SWING_SPAN, CONES[k][2])
			c.set_param(ConeTwistJoint3D.PARAM_TWIST_SPAN, CONES[k][3])
			c.transform = (_built_pose[n] as Transform3D) * Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3.ZERO)
			j = c
		j.node_a = NodePath("../" + String(PARENT[n]))
		j.node_b = NodePath("../" + n)
		add_child(j)
		_joints.append(j)


func _sleep() -> void:
	for b: RigidBody3D in _all:
		b.freeze = true
		b.collision_layer = 0
		b.collision_mask = 0


## ---- starting -------------------------------------------------------------------------------

## data: s, x, h, velocity, bike_dv, rider_dv (road frame m/s), yaw (rad/s), lean, heading, mass, and
## optionally pose: Dictionary of BikeVisual joint names to world transforms.
func start(data: Dictionary, who: Node3D = null) -> void:
	rider = who
	start_s = data["s"]
	start_x = data["x"]
	var f: Transform3D = data.get("frame", world.track.sample(start_s))
	var v: Vector3 = ImpactModel._finite(data["velocity"])
	var bike_dv: Vector3 = ImpactModel._finite(data.get("bike_dv", Vector3.ZERO))
	var rider_dv: Vector3 = ImpactModel._finite(data.get("rider_dv", Vector3.ZERO))
	var lean: float = clampf(data.get("lean", 0.0), -1.2, 1.2)
	var sideways: float = v.x + bike_dv.x
	side = signf(sideways) if absf(sideways) > 0.5 else (signf(lean) if absf(lean) > 0.05 else 1.0)

	var place := Vector3(start_x, float(data.get("h", 0.0)) + 0.03, 0.0)
	place += _clear_of_vehicles(place)
	var e: float = world.edge(start_s) - 0.35
	place.x = clampf(place.x, -e, e)
	var here: Transform3D = world.track.sample(start_s - place.z)
	here = here.translated_local(Vector3(place.x, place.y, 0.0))
	start_s -= place.z
	start_x = place.x
	here = here.rotated_local(Vector3.UP, data.get("heading", 0.0))
	here = here.rotated_local(Vector3.BACK, -lean)

	var vb: Vector3 = _ease(v + bike_dv)
	var vr: Vector3 = _ease(v + rider_dv + Vector3(side * 0.8, 1.2, 0.0))
	# Stopped by something ahead: both come off it backwards, clear of it, instead of dropping in a heap.
	# Behind a vehicle that keeps moving they only fall back, since it is about to brake.
	if bike_dv.z > 4.0 and vb.z <= 0.0:
		if vb.z > -6.0:
			vb.z = minf(4.5 + bike_dv.z * 0.10, 8.5)
			vb.x += side * 1.2
		else:
			vb.z *= 0.55
	elif vb.z > 0.0 and vb.z < 8.5:
		vb.z = maxf(vb.z, minf(4.5 + bike_dv.z * 0.10, 8.5))
	# Clipped by something still coming: both are knocked out of its path, or it would sweep up one of them.
	for c: Dictionary in world.vehicle_boxes(start_s, 16.0):
		var dx: float = start_x - float(c["x"])
		var coming: bool = float(c["vel"]) < -0.5 and vb.z <= -6.0 and float(c["s"]) > start_s and absf(dx) < float(c["half_wid"]) + 0.8
		var alongside: bool = absf(start_s - float(c["s"])) < float(c["half_len"]) and absf(dx) < float(c["half_wid"]) + 0.8
		if coming or alongside:
			var out: float = signf(dx) if dx != 0.0 else side
			vb.x = out * maxf(vb.x * out, 3.5)
	# Rider and bike always leave the same way, the bike a little faster: it slides better than leathers.
	_way = -1.0 if vb.z > 0.5 else 1.0
	vr.z = -_way * clampf(-vr.z * _way, absf(vb.z) * 0.7, absf(vb.z) * 0.95)
	if absf(vb.x) > 1.0:
		vr.x = signf(vb.x) * clampf(vr.x * signf(vb.x), absf(vb.x) * 0.6, absf(vb.x) * 1.1)
	else:
		vr.x = clampf(vr.x, -1.5, 1.5)
	vb.y = clampf(vb.y, -8.0, 3.5)
	vr.y = clampf(vr.y, -8.0, 5.0)
	_bike.mass = float(data.get("mass", 180.0))
	_wake(_bike, here, f.basis * vb,
		f.basis * Vector3(0.0, clampf(float(data.get("yaw", 0.0)) - side * minf(vb.length() * 0.09, 2.5), -5.0, 5.0), -side * 3.4))

	var source: Dictionary = data.get("pose", {})
	if source.is_empty() or not source.has("foot1"):
		source = riding_pose(here)
	elif place.z != 0.0 or place.x != float(data["x"]):
		var move: Vector3 = here.origin - f * Vector3(data["x"], data.get("h", 0.0), 0.0)
		source = source.duplicate()
		for n: String in source:
			source[n] = (source[n] as Transform3D).translated(move)
	var pose: Dictionary = _fit_pose(source)
	# Leaning bikes and riders can reach over a guardrail: bring the whole group back inside it.
	for sg: int in [-1, 1]:
		if absf(world.limit(start_s, sg) - world.edge(start_s)) > 1.0:
			continue
		var past: float = 0.0
		var at_points: Array[Vector3] = [here * Vector3(0, 0.62, 0), here * Vector3(0.34, 0.98, -0.36), here * Vector3(-0.34, 0.98, -0.36)]
		for n: String in ORDER:
			at_points.append((pose[n] as Transform3D) * _centre(n))
		for q: Vector3 in at_points:
			past = maxf(past, (q - f.origin).dot(f.basis.x) * sg - (world.limit(start_s, sg) - 0.32))
		if past > 0.0:
			var back: Vector3 = f.basis.x * -past * sg
			here.origin += back
			_bike.global_position += back
			for n: String in ORDER:
				pose[n] = (pose[n] as Transform3D).translated(back)
	var thrown: float = absf(rider_dv.z) + absf(bike_dv.z) * 0.5
	var spin: Vector3 = f.basis * Vector3(-clampf(0.8 + thrown * 0.16, 0.8, 5.5), 0.0, clampf(-(vr.x) * 0.45, -3.5, 3.5))
	var middle: Vector3 = (pose["chest"] as Transform3D).origin
	var vr_world: Vector3 = f.basis * vr
	for n: String in ORDER:
		var at: Transform3D = pose[n]
		var b: RigidBody3D = _parts[n]
		_wake(b, at, vr_world + spin.cross(at.origin + at.basis * _centre(n) - middle), spin)
		_twist[n] = (at.basis.inverse() * (source[n] as Transform3D).basis.orthonormalized()).orthonormalized()

	# The bike's likely slide decides where the rider stops, so the walk to it stays short.
	var flat: float = Vector2(vb.x, vb.z).length()
	_bike_goal = BIKE_SLIDE if _way > 0.0 else BIKE_BACK
	var reach: float = minf(_bike_goal, flat * flat / 13.0)
	_lead = clampf(reach * 0.62, 1.5, LEAD)
	_rider_goal = maxf(1.2, reach - _lead)
	phase = Phase.MOVING
	time = 0.0
	result = {}
	rescues = 0
	governed = 0
	mended = 0
	rider_travel = 0.0
	bike_travel = 0.0
	_energy = INF
	_base_y = here.origin.y
	_apart = false
	# Its knock is in bike_dv and rider_dv. Without this the overlap at the start would count it twice.
	_spent = bike_dv.length() > 4.0 and not world.vehicle_boxes(start_s, 10.0).is_empty()
	if _spent:
		for b: RigidBody3D in _all:
			b.collision_mask &= ~ImpactWorld.LAYER_VEHICLE
	_pushed = 1.0
	_calm = 0.0
	_bike_calm = false
	_wait.clear()
	_last_rider = _centre_of_rider()
	_last_bike = _bike.global_position
	_top_speed = maxf(vr.length(), vb.length()) + 8.0
	bike_s = start_s
	rider_s = start_s
	_track_places()


## Speeds above EASY_SPEED are squeezed: a 75 m/s crash cannot stop within 25 m and still look right.
static func _ease(v: Vector3) -> Vector3:
	var flat := Vector2(v.x, v.z)
	var l: float = flat.length()
	if l > EASY_SPEED:
		flat *= (EASY_SPEED + (l - EASY_SPEED) * 0.35) / l
	return Vector3(flat.x, v.y, flat.y)


func _wake(b: RigidBody3D, at: Transform3D, v: Vector3, spin: Vector3) -> void:
	b.global_transform = at
	b.freeze = false
	b.reset_physics_interpolation()
	b.linear_velocity = v
	b.angular_velocity = spin.limit_length(MAX_SPIN)
	b.linear_damp = 0.02
	b.collision_layer = b.get_meta(&"layer")
	b.collision_mask = ImpactWorld.LAYER_WORLD | ImpactWorld.LAYER_VEHICLE
	if b == _bike:
		b.collision_mask |= ImpactWorld.LAYER_BIKE


## Moves the start out of any vehicle it overlaps. Returns a road-frame offset.
func _clear_of_vehicles(p: Vector3) -> Vector3:
	var move := Vector3.ZERO
	for c: Dictionary in world.vehicle_boxes(start_s, 16.0):
		if p.y > float(c["height"]):
			continue
		var ds: float = start_s - float(c["s"])
		var dx: float = p.x + move.x - float(c["x"])
		var over_s: float = float(c["half_len"]) + 1.10 - absf(ds)
		var over_x: float = float(c["half_wid"]) + 0.42 - absf(dx)
		if over_s > 0.0 and over_x > 0.0:
			if over_x < over_s:
				move.x += over_x * (signf(dx) if dx != 0.0 else 1.0)
			else:
				move.z -= over_s * (signf(ds) if ds != 0.0 else -1.0)
	return move


## A plain riding pose on a bike standing at `at`, for crashes without a drawn rider.
func riding_pose(at: Transform3D) -> Dictionary:
	var turn := {"chest": Basis(Vector3.RIGHT, -0.40), "head": Basis(Vector3.RIGHT, 0.45), "upper_arm": Basis(Vector3.RIGHT, 1.35),
		"forearm": Basis(Vector3.RIGHT, 0.55), "thigh": Basis(Vector3.RIGHT, 1.35), "shin": Basis(Vector3.RIGHT, -1.55)}
	var out: Dictionary = {"pelvis": at * Transform3D(Basis(Vector3.RIGHT, -0.20), Vector3(0, 0.90, 0.20))}
	for n: String in ORDER.slice(1):
		var k: String = _kind(n)
		var b: Basis = turn.get(k, Basis.IDENTITY)
		if k == "thigh" or k == "upper_arm":
			b = Basis(Vector3.BACK, _out(n) * 0.22) * b
		out[n] = (out[PARENT[n]] as Transform3D) * Transform3D(b, _anchor(n))
	return out


## Turns a drawn pose into one the joints accept: own limb lengths, hinges that bend one way, cones
## kept inside their limits.
func _fit_pose(source: Dictionary) -> Dictionary:
	var out: Dictionary = {"pelvis": (source["pelvis"] as Transform3D).orthonormalized()}
	for n: String in ["chest", "head"]:
		out[n] = _inside_cone(n, out, (source[n] as Transform3D).basis.orthonormalized())
	for i: int in 2:
		for limb: Array in [["upper_arm", "forearm", 1.0, ELBOW], ["thigh", "shin", -1.0, KNEE]]:
			var up: String = String(limb[0]) + str(i)
			var low: String = String(limb[1]) + str(i)
			var bend: float = limb[2]
			var y0: Vector3 = (source[up] as Transform3D).basis.y.normalized()
			var y1: Vector3 = (source[low] as Transform3D).basis.y.normalized()
			var axis: Vector3 = y0.cross(y1) * bend
			if axis.length() < 0.12:
				axis = (out[PARENT[up]] as Transform3D).basis.x
			axis = (axis - y0 * axis.dot(y0)).normalized()
			out[up] = _inside_cone(up, out, Basis(axis, y0, axis.cross(y0)).orthonormalized())
			var angle: float = clampf(y0.angle_to(y1), 0.03, float(limb[3]) - 0.03) * bend
			out[low] = (out[up] as Transform3D) * Transform3D(Basis(Vector3.RIGHT, angle), _anchor(low))
		var foot: String = "foot%d" % i
		out[foot] = _inside_cone(foot, out, (source[foot] as Transform3D).basis.orthonormalized())
	return out


func _inside_cone(n: String, done: Dictionary, want: Basis) -> Transform3D:
	var parent: Transform3D = done[PARENT[n]]
	var mid: Basis = _cone_middle(n)
	var lim: Array = CONES[_kind(n)]
	var q: Quaternion = (mid.inverse() * parent.basis.inverse() * want).get_rotation_quaternion()
	if q.w < 0.0:
		q = -q
	# Split into a roll about the limb (Y) and a swing.
	var roll := Quaternion(0.0, q.y, 0.0, q.w)
	roll = roll.normalized() if roll.length_squared() > 1e-6 else Quaternion.IDENTITY
	var swing: Quaternion = q * roll.inverse()
	roll = Quaternion(Vector3.UP, clampf(2.0 * atan2(roll.y, roll.w), -float(lim[3]) * 0.95, float(lim[3]) * 0.95))
	var a: float = swing.get_angle()
	if a > PI:
		a = TAU - a
	if a > float(lim[2]) * 0.95:
		swing = Quaternion.IDENTITY.slerp(swing, float(lim[2]) * 0.95 / a)
	return parent * Transform3D(mid * Basis(swing * roll), _anchor(n))


static func _centre(n: String) -> Vector3:
	var spec: Array = PARTS[_kind(n)]
	return ((spec[2] as Vector3) + (spec[3] as Vector3)) * 0.5


## ---- every physics tick ---------------------------------------------------------------------

func _physics_process(dt: float) -> void:
	if phase != Phase.MOVING:
		if phase == Phase.SETTLED and rider != null and (not is_instance_valid(rider) or not _rider_is_off()):
			release()
		return
	time += dt
	_pushed += dt
	for k: String in _wait:
		_wait[k] -= dt
	if not _finite_everywhere():
		push_warning("CrashRig: bad numbers, stopping this crash")
		_finish()
		return
	_track_places()
	_read_contacts()
	_tame_limbs()
	_mend()
	for c: Dictionary in world.vehicle_boxes(bike_s, 14.0) + world.vehicle_boxes(rider_s, 14.0):
		if absf(float(c["vel"])) > 0.3 and _beside(c):
			_pushed = 0.0
	if _spent and time > 0.1 and (time > 0.5 or not _over_a_vehicle()):
		_spent = false
		for b: RigidBody3D in _all:
			b.collision_mask |= ImpactWorld.LAYER_VEHICLE
	_guard_energy()
	_brake_rider(dt)
	_brake_bike(dt)
	_keep_above_road()
	if not _apart and _centre_of_rider().distance_to(_bike.global_transform * Vector3(0, 0.5, 0)) > 1.9:
		_apart = true
		_bike.collision_mask |= ImpactWorld.LAYER_RIDER
		for n: String in ORDER:
			(_parts[n] as RigidBody3D).collision_mask |= ImpactWorld.LAYER_BIKE
	var slow: bool = _rider_velocity().length() < REST_SPEED and _bike.linear_velocity.length() < REST_SPEED \
			and rider_h < 0.5 and bike_h < 0.6 and _tilt > 0.9
	_calm = _calm + dt if slow else 0.0
	if (_calm > 0.12 and time > 0.7) or time >= TIME_LIMIT:
		_finish()


func _rider_is_off() -> bool:
	return rider.rider_is_off() if rider.has_method("rider_is_off") else rider.is_dismounted()


func _track_places() -> void:
	var c: Vector3 = _centre_of_rider()
	var b: Vector3 = _bike.global_transform * Vector3(0, 0.5, 0)
	var p: Vector3 = _road_place(c, rider_s)
	rider_s = p.z
	rider_x = p.x
	rider_h = maxf(0.0, p.y - 0.12)
	p = _road_place(b, bike_s)
	bike_s = p.z
	bike_x = p.x
	bike_h = maxf(0.0, p.y - 0.2)
	rider_travel += Vector2(c.x - _last_rider.x, c.z - _last_rider.z).length()
	bike_travel += Vector2(b.x - _last_bike.x, b.z - _last_bike.z).length()
	_last_rider = c
	_last_bike = b


## (x, height above the surface, s) of a world point; near_s is a guess from the last tick.
func _road_place(p: Vector3, near_s: float) -> Vector3:
	var s: float = near_s
	var f: Transform3D
	for i: int in 2:
		f = world.track.sample(s)
		var step: float = -(p - f.origin).dot(f.basis.z)
		s += step
		if absf(step) < 0.05:
			break
	var d: Vector3 = p - f.origin
	var x: float = d.dot(f.basis.x)
	var up: float = d.dot(f.basis.y)
	if absf(x) > world.edge(s):
		up = (p - world.surface_point(s, x)).dot(f.basis.y)
	return Vector3(x, up, s)


func _centre_of_rider() -> Vector3:
	return ((_parts["pelvis"] as RigidBody3D).global_position + (_parts["chest"] as RigidBody3D).global_transform * Vector3(0, 0.27, 0)) * 0.5


func _rider_velocity() -> Vector3:
	return (_parts["pelvis"] as RigidBody3D).linear_velocity * 0.35 + (_parts["chest"] as RigidBody3D).linear_velocity * 0.65


## Friction does the ordinary stopping. This adds whatever is missing to stop inside the goal, evenly on
## every part so that the joints feel nothing.
func _brake_rider(dt: float) -> void:
	var v: Vector3 = _rider_velocity()
	# Whatever the bike has met on the way, stop behind the place where it will.
	var vb: Vector3 = _bike.linear_velocity
	var bike_left: float = minf(maxf(_bike_goal - bike_travel, 0.0), (vb.x * vb.x + vb.z * vb.z) / 13.0)
	var left: float = minf(_rider_goal - rider_travel, (bike_s - rider_s) * _way + bike_left - _lead)
	# Never come to rest on a bonnet or on top of the bike: slide off to the side.
	if rider_h > 0.42 and time > 0.6 and Vector2(v.x, v.z).length() < 2.6:
		var f: Transform3D = world.track.sample(rider_s)
		var kick: Vector3 = f.basis.x * _way_off() * 26.0 * dt
		for n: String in ORDER:
			(_parts[n] as RigidBody3D).linear_velocity += kick
		_energy += RIDER_KG * kick.length() * (v.length() + 1.0)
	var cut: Vector3 = _missing_brake(v, left, 6.0 if rider_h < 0.5 else 0.0, rider_s, rider_x, dt)
	var late: float = exp(-5.0 * dt) if time > EASE_AFTER else 1.0
	# Loose limbs lose their spin once the body is down and slowing.
	var calm: float = exp(-dt * (6.0 if time > EASE_AFTER else (2.5 if rider_h < 0.35 else 0.0)))
	for n: String in ORDER:
		var b: RigidBody3D = _parts[n]
		b.linear_velocity = (b.linear_velocity + cut) * Vector3(late, 1.0, late)
		b.angular_velocity = (b.angular_velocity * calm).limit_length(MAX_SPIN)


## Side of the road on which the rider can get down from whatever is underneath.
func _way_off() -> float:
	var best: float = INF
	var to: float = signf(rider_x) if absf(rider_x) > 0.3 else side
	for c: Dictionary in world.vehicle_boxes(rider_s, 12.0):
		var dx: float = rider_x - float(c["x"])
		if absf(dx) < best and absf(dx) < 2.5:
			best = absf(dx)
			to = signf(dx) if dx != 0.0 else side
	return to


## A solver hiccup shows up as one limb whipping round: stop it before it reaches the rest.
func _tame_limbs() -> void:
	var v: Vector3 = _rider_velocity().limit_length(_top_speed)
	for n: String in ORDER:
		var b: RigidBody3D = _parts[n]
		var off: Vector3 = b.linear_velocity - v
		if off.length_squared() > LIMB_SPEED * LIMB_SPEED:
			b.linear_velocity = v + off.limit_length(LIMB_SPEED)
		if b.angular_velocity.length_squared() > MAX_SPIN * MAX_SPIN * 4.0:
			b.angular_velocity = b.angular_velocity.limit_length(MAX_SPIN)


## Puts a torn rider back together about the chest, all moving as one.
func _mend() -> void:
	var bent: Array[String] = []
	for n: String in ["forearm0", "forearm1", "shin0", "shin1"]:
		if hinge_angle(n) < -0.35:
			bent.append(n)
	if bent.is_empty() and worst_joint_gap() < TORN:
		return
	var v := Vector3.ZERO
	var pose: Dictionary = {}
	for n: String in ORDER:
		pose[n] = (_parts[n] as RigidBody3D).global_transform
		v += (_parts[n] as RigidBody3D).linear_velocity * (_parts[n] as RigidBody3D).mass / RIDER_KG
	for n: String in bent:
		pose[n] = Transform3D((pose[PARENT[n]] as Transform3D).basis, (pose[n] as Transform3D).origin)
	pose = _fit_pose(pose)
	var move: Vector3 = (_parts["chest"] as RigidBody3D).global_position - (pose["chest"] as Transform3D).origin
	for n: String in ORDER:
		var b: RigidBody3D = _parts[n]
		b.global_transform = (pose[n] as Transform3D).translated(move)
		b.linear_velocity = v
		b.angular_velocity = Vector3.ZERO
	mended += 1


func _brake_bike(dt: float) -> void:
	var v: Vector3 = _bike.linear_velocity
	var vr: Vector3 = _rider_velocity()
	var rider_left: float = minf(maxf(_rider_goal - rider_travel, 0.0), (vr.x * vr.x + vr.z * vr.z) / 13.0)
	var left: float = minf(_bike_goal - bike_travel, (rider_s - bike_s) * _way + rider_left + LEAD_MAX - 1.0)
	var cut: Vector3 = _missing_brake(v, left, 6.0 if bike_h < 0.6 else 0.0, bike_s, bike_x, dt)
	var late: float = exp(-5.0 * dt) if time > EASE_AFTER else 1.0
	v = (v + cut) * Vector3(late, 1.0, late)
	# Curl gently toward the nearer shoulder, so that it does not come to rest in a lane.
	var hw: float = world.track.half_width(bike_s)
	var flat: float = Vector2(v.x, v.z).length()
	if flat > 3.0 and absf(bike_x) < hw + 0.6:
		var f: Transform3D = world.track.sample(bike_s)
		var to: float = signf(bike_x) if absf(bike_x) > 1.0 else side
		var out: float = v.dot(f.basis.x) * to
		if out < flat * 0.45:
			v = v.rotated(f.basis.y, -to * signf(v.dot(-f.basis.z)) * 0.55 * dt)
	_bike.linear_velocity = v
	_topple()
	_bike.angular_velocity = (_bike.angular_velocity * exp(-dt * (5.0 if time > EASE_AFTER else 0.6))).limit_length(MAX_SPIN)


## A bike never balances by itself: keep it falling to its side until it lies down.
func _topple() -> void:
	var up: Vector3 = _road_up()
	_tilt = _bike.global_basis.y.angle_to(up)
	if _tilt > 1.0 or time < 0.15:
		return
	var along: Vector3 = -_bike.global_basis.z
	var to: float = signf(_bike.global_basis.y.dot(along.cross(up))) if _tilt > 0.12 else side
	var rate: float = _bike.angular_velocity.dot(along)
	# In one go: a slow shove would be cancelled each tick by the tyres standing flat on the road.
	var add: float = to * 1.8 - rate
	if add * to > 0.0:
		_bike.angular_velocity += along * add
		_energy += 16.0 * absf(add * (rate + add))


func _road_up() -> Vector3:
	return (world.track.sample(bike_s) as Transform3D).basis.y


## Horizontal speed change for this tick. rubbing is the braking friction already gives.
func _missing_brake(v: Vector3, left: float, rubbing: float, s: float, x: float, dt: float) -> Vector3:
	var flat := Vector3(v.x, 0.0, v.z)
	var speed: float = flat.length()
	if speed < 0.05:
		return Vector3.ZERO
	var need: float = speed * speed / (2.0 * maxf(left, 0.25)) - rubbing
	if absf(x) > float(world.track.half_width(s)) + 0.2:
		need = maxf(need, 3.0)     # dirt and grass drag more
	return -flat / speed * minf(clampf(need, 0.0, HARD_BRAKE) * dt, speed)


## Collisions, joints and rounding must never add energy. Moving vehicles may.
func _guard_energy() -> void:
	var move: float = 0.0
	var high: float = 0.0
	for i: int in _all.size():
		var b: RigidBody3D = _all[i]
		var at: Transform3D = b.global_transform
		var c: Vector3 = at * b.center_of_mass if i == 0 else at.origin
		high += b.mass * GRAVITY * (c.y - _base_y)
		var w: Vector3 = b.angular_velocity * at.basis
		move += 0.5 * b.mass * b.linear_velocity.length_squared() + 0.5 * (_inertia[i] * w).dot(w)
	var total: float = move + high
	if _pushed > 0.1 and total > _energy + 4.0 + absf(_energy) * 0.004 and move > 1.0:
		var k: float = sqrt(clampf((_energy - high) / move, 0.0, 1.0))
		for b: RigidBody3D in _all:
			b.linear_velocity *= k
			b.angular_velocity *= k
		governed += 1
		total = minf(total, _energy)
	_energy = total


func _over_a_vehicle() -> bool:
	for c: Dictionary in world.vehicle_boxes(bike_s, 14.0):
		for at: Vector2 in [Vector2(bike_s, bike_x), Vector2(rider_s, rider_x)]:
			if absf(at.x - float(c["s"])) < float(c["half_len"]) + 0.9 and absf(at.y - float(c["x"])) < float(c["half_wid"]) + 0.4:
				return true
	return false


func _beside(c: Dictionary) -> bool:
	for at: Vector2 in [Vector2(bike_s, bike_x), Vector2(rider_s, rider_x)]:
		if absf(at.x - float(c["s"])) < float(c["half_len"]) + 1.6 and absf(at.y - float(c["x"])) < float(c["half_wid"]) + 1.6:
			return true
	return false


## The road is a thin surface: check the big parts every tick and the limbs in turn.
func _keep_above_road() -> void:
	_probe = (_probe + 1) % ORDER.size()
	_lift(_bike, Vector3(0, 0.5, 0), bike_s)
	_lift(_parts["chest"], Vector3(0, 0.27, 0), rider_s)
	_lift(_parts[ORDER[_probe]], _centre(ORDER[_probe]), rider_s)


func _lift(b: RigidBody3D, local: Vector3, near_s: float) -> void:
	var p: Vector3 = _road_place(b.global_transform * local, near_s)
	var e: float = world.limit(p.z, 1 if p.x > 0.0 else -1) + 0.4
	var low: bool = p.y < -0.12
	if not low and absf(p.x) < e:
		return
	rescues += 1
	var f: Transform3D = world.track.sample(p.z)
	var x: float = clampf(p.x, -e, e)
	var move: Vector3 = world.surface_point(p.z, x) + f.basis.y * maxf(p.y, 0.05) - b.global_transform * local
	if move.length() < 0.8:
		move = move.limit_length(0.05)      # over a few ticks, so that nothing is seen to jump
	# The rider moves as one, or the joints would be torn.
	var group: Array[RigidBody3D] = [_bike]
	if b != _bike:
		group.assign(_parts.values())
	for q: RigidBody3D in group:
		q.global_position += move
		q.linear_velocity = q.linear_velocity.slide(f.basis.y) * 0.6
		_energy += q.mass * GRAVITY * maxf(0.0, move.y)


func _finite_everywhere() -> bool:
	for b: RigidBody3D in _all:
		if not b.global_position.is_finite() or not b.linear_velocity.is_finite() or not b.angular_velocity.is_finite():
			return false
	return true


## ---- contacts -------------------------------------------------------------------------------

func _read_contacts() -> void:
	_scan(_bike, true)
	_scan(_parts["chest"], false)
	_scan(_parts["pelvis"], false)
	_scan(_parts["thigh0"], false)
	_scan(_parts["thigh1"], false)


func _scan(b: RigidBody3D, is_bike: bool) -> void:
	var st: PhysicsDirectBodyState3D = PhysicsServer3D.body_get_direct_state(b.get_rid())
	if st == null:
		return
	for i: int in st.get_contact_count():
		var other: Object = st.get_contact_collider_object(i)
		if other == null:
			continue
		var what: String = other.get_meta(&"surface", "")
		if what == "wall" or what == "rider":
			continue
		var pos: Vector3 = st.get_contact_local_position(i)
		var n: Vector3 = st.get_contact_local_normal(i)
		var v: Vector3 = st.get_velocity_at_local_position(pos - st.transform.origin)
		if what == "vehicle":
			v -= st.get_contact_collider_velocity_at_position(i)
		var push: float = st.get_contact_impulse(i).length() / b.mass
		var along: float = v.slide(n).length()
		if what == "ground":
			if is_bike and push > 1.6 and not _wait.has("landing"):
				_say("landing", pos, n, clampf(push / 6.0, 0.2, 1.0), v, 99.0)
			if along > 1.5:
				var on_road: bool = absf(bike_x if is_bike else rider_x) < float(world.track.half_width(bike_s if is_bike else rider_s))
				var kind: String = ("scrape" if is_bike else "skid") if on_road else "dirt"
				_say(kind, pos, n, clampf(along / 26.0, 0.08, 1.0) * (1.0 if is_bike else 0.45), v, 0.045 if is_bike else 0.11)
		elif push > 0.6 or along > 2.0:
			_say("bump" if push > 0.6 else "scrape", pos, n, clampf(push / 8.0 + along / 40.0, 0.1, 1.0), v, 0.09)


func _say(kind: String, pos: Vector3, n: Vector3, strength: float, v: Vector3, gap: float) -> void:
	if float(_wait.get(kind, 0.0)) > 0.0:
		return
	_wait[kind] = gap
	contact.emit(kind, pos, n, strength, v)


func touches(o: Dictionary) -> bool:
	return bike_h < 1.0 and absf(float(o["s"]) - bike_s) < 0.8 + float(o["radius"]) \
			and absf(float(o["x"]) - bike_x) < 0.75 + float(o["radius"]) and _bike.linear_velocity.length() > 3.0


func lose_to_post(o: Dictionary) -> void:
	var v: Vector3 = _bike.linear_velocity
	var hit: Dictionary = ImpactModel.resolve({"kind": "bike", "mass": _bike.mass, "vel": v}, ImpactModel.prop(o),
		{"normal": -v.normalized()})
	_bike.linear_velocity += hit["dv_a"]


## ---- finishing ------------------------------------------------------------------------------

func _finish() -> void:
	_track_places()
	var up: Vector3 = _bike.global_basis.y
	var f: Transform3D = world.track.sample(bike_s)
	var lying: float = up.dot(f.basis.x)
	if absf(lying) > 0.15:
		side = signf(lying)
	var fwd: Vector3 = -_bike.global_basis.z
	var run: float = Vector2(rider_s - bike_s, rider_x - bike_x).length()
	result = {
		"bike_s": bike_s, "bike_x": bike_x, "rider_s": rider_s, "rider_x": rider_x,
		"side": side, "spin": atan2(-fwd.dot(f.basis.x), fwd.dot(-f.basis.z)), "tilt": up.angle_to(f.basis.y),
		"time": time, "rider_travel": rider_travel, "bike_travel": bike_travel,
		"slide": Vector2(rider_s - start_s, rider_x - start_x).length(),
		"lost": time + 0.7 + run / RUN_SPEED + 0.8, "forced": time >= TIME_LIMIT,
		"s": bike_s, "x": bike_x,                  # it is picked up where it lies
		"way": _way, "gap": run, "ahead": (bike_s - rider_s) * _way,
	}
	result.merge(handover())       # before _sleep(), which would zero the velocities
	# The bike's place is now where its tyres meet its centre line, which is where BikeBase puts it.
	var foot: Vector3 = _road_place(_bike.global_position, bike_s)
	bike_s = foot.z
	bike_x = foot.x
	rider_h = 0.0                  # gets up on the road, see rise_pose()
	result["bike_s"] = bike_s
	result["bike_x"] = bike_x
	result["s"] = bike_s
	result["x"] = bike_x
	phase = Phase.SETTLED
	_sleep()
	settled.emit(result)


## Exactly how rider and bike are at this moment, for getting up without a jump. Also part of `result`,
## where it is the last moving tick; the bodies do not move after that.
## pose: world transforms by joint name. lie: "front", "back" or "side" (lie_side -1 on the left side,
## 1 on the right). rider_yaw: direction from hips to head about the road's up axis, 0 up the road, positive left.
func handover() -> Dictionary:
	var pose: Dictionary = rider_pose()
	var chest: Transform3D = pose["chest"]
	var f: Transform3D = world.track.sample(rider_s)
	var face: float = -chest.basis.z.dot(f.basis.y)
	var right: float = chest.basis.x.dot(f.basis.y)
	var lie: String = "side"
	if absf(face) >= absf(right):
		lie = "back" if face > 0.0 else "front"
	var to_head: Vector3 = (pose["head"] as Transform3D).origin - (pose["pelvis"] as Transform3D).origin
	return {
		"pose": pose, "lie": lie, "lie_side": -1.0 if right > 0.0 else 1.0,
		"rider_yaw": atan2(-to_head.dot(f.basis.x), -to_head.dot(f.basis.z)),
		"rider_point": _centre_of_rider(), "rider_velocity": _rider_velocity(),
		"rider_spin": (_parts["chest"] as RigidBody3D).angular_velocity,
		"bike_transform": _bike.global_transform, "bike_velocity": _bike.linear_velocity, "bike_spin": _bike.angular_velocity,
	}


## Nearest spot on the hard shoulder that is clear of traffic lanes, solid props and vehicles.
## Returns (s, x).
func safe_place(s: float, x: float) -> Vector2:
	var to: float = signf(x) if absf(x) > 1.0 else side
	for step: int in 16:
		for sides: float in [to, -to]:
			for dir: float in ([1.0] if step == 0 else [1.0, -1.0]):
				var at := Vector2(s + dir * step * 1.5, 0.0)
				at.y = _shoulder_x(at.x, x, sides)
				if _spot_is_clear(at):
					return at
	return Vector2(s, _shoulder_x(s, x, to))


func _shoulder_x(s: float, x: float, to: float) -> float:
	var inner: float = float(world.track.half_width(s)) + 0.45
	var outer: float = world.edge(s) - 0.40
	if inner > outer:
		inner = (inner + outer) * 0.5
		outer = inner
	return to * clampf(x * to, inner, outer)


func _spot_is_clear(at: Vector2) -> bool:
	var length: float = float(world.track.get("length")) if world.track.get("length") != null else INF
	if at.x < 0.0 or at.x > length + 40.0:
		return false
	for o: Dictionary in world.track.obstacles_near(at.x, 3.0):
		var r: float = float(o["radius"]) + 0.55
		if bool(o.get("breakable", false)):
			continue       # a flimsy post can stand next to a parked bike
		if absf(float(o["s"]) - at.x) < r + 0.8 and absf(float(o["x"]) - at.y) < r:
			return false
	for c: Dictionary in world.vehicle_boxes(at.x, 12.0):
		if absf(float(c["s"]) - at.x) < float(c["half_len"]) + 1.2 and absf(float(c["x"]) - at.y) < float(c["half_wid"]) + 0.5:
			return false
	return true


func release() -> void:
	phase = Phase.IDLE
	rider = null
	_sleep()


## ---- reading it -----------------------------------------------------------------------------

## Bike origin (tyre contact line when upright), exactly as BikeBase places it. Hang the bodywork, the
## flag pole and its cloth from this.
func bike_transform() -> Transform3D:
	return _bike.global_transform


func bike_velocity() -> Vector3:
	return _bike.linear_velocity if phase == Phase.MOVING else Vector3.ZERO


## World velocity of a point fixed to the bike, for the wind on a flag.
func bike_point_velocity(point: Vector3) -> Vector3:
	if phase != Phase.MOVING:
		return Vector3.ZERO
	return _bike.linear_velocity + _bike.angular_velocity.cross(point - _bike.global_transform * _bike.center_of_mass)


## How far (m) a point in bike space, such as the top of a flag pole, has dipped below the road:
## bend the pole by this much. 0 when clear.
func point_below_road(local: Vector3) -> float:
	return maxf(0.0, -_road_place(_bike.global_transform * local, bike_s).y)


## World transforms under BikeVisual's joint names (pelvis, chest, head, upper_arm0 .. foot1).
func rider_pose() -> Dictionary:
	var out: Dictionary = {}
	var fade: float = 1.0 - smoothstep(0.0, 0.25, time)
	for n: String in ORDER:
		var t: Transform3D = (_parts[n] as RigidBody3D).global_transform
		if PARENT.has(n):          # a hard knock can open a joint for a few milliseconds: never show it
			var p: String = PARENT[n]
			t.origin = (out[p] as Transform3D).origin + (_parts[p] as RigidBody3D).global_basis * _anchor(n)
			var k: String = _kind(n)
			if (k == "forearm" or k == "shin") and hinge_angle(n) < 0.0:
				t.basis = (_parts[p] as RigidBody3D).global_basis   # nor an elbow or knee past straight
		if fade > 0.0 and _twist.has(n):
			t.basis = t.basis.orthonormalized() * Basis.IDENTITY.slerp(_twist[n], fade)
		out[n] = t
	return out


## Pose between the fallen body and target (same names, world space) for standing up: w 0..1.
func rise_pose(target: Dictionary, w: float) -> Dictionary:
	var from: Dictionary = rider_pose()
	if w <= 0.0:
		return from
	var out: Dictionary = {}
	for n: String in ORDER:
		var a: Transform3D = from[n]
		var b: Transform3D = (target[n] as Transform3D).orthonormalized()
		var t: Transform3D = a.orthonormalized().interpolate_with(b, w)
		if PARENT.has(n):       # keep limb lengths while everything turns
			var p: String = PARENT[n]
			var ha: Vector3 = (from[p] as Transform3D).affine_inverse() * a.origin
			var hb: Vector3 = (target[p] as Transform3D).affine_inverse() * b.origin
			t.origin = (out[p] as Transform3D) * ha.lerp(hb, w)
		out[n] = t
	return out


func get_part(n: String) -> RigidBody3D:
	return _bike if n == "bike" else _parts.get(n)


## Biggest gap in metres between two parts that should be joined (for tests).
func worst_joint_gap() -> float:
	var worst: float = 0.0
	for n: String in ORDER.slice(1):
		var p: RigidBody3D = _parts[PARENT[n]]
		worst = maxf(worst, (p.global_transform * _anchor(n)).distance_to((_parts[n] as RigidBody3D).global_position))
	return worst


## Bend of an elbow or knee in radians, negative when it goes the wrong way (for tests).
func hinge_angle(n: String) -> float:
	var rel: Basis = (_parts[PARENT[n]] as RigidBody3D).global_basis.inverse() * (_parts[n] as RigidBody3D).global_basis
	return atan2(rel.y.z, rel.y.y) * (1.0 if n.begins_with("forearm") else -1.0)


func total_energy() -> float:
	return _energy


## Copies the crash into the BikeBase fields that the race, camera, AI and police read.
func write_to(b: Node3D) -> void:
	var f: Transform3D = world.track.sample(bike_s)
	var v: Vector3 = bike_velocity()
	var fwd: Vector3 = -_bike.global_basis.z
	b.set("s", bike_s)
	b.set("x", bike_x)
	b.set("h", bike_h)
	b.set("speed", maxf(0.0, -v.dot(f.basis.z)))
	b.set("lateral_v", v.dot(f.basis.x))
	b.set("vh", 0.0)
	b.set("bike_spin", atan2(-fwd.dot(f.basis.x), fwd.dot(-f.basis.z)))
	b.set("lean", clampf(_bike.global_basis.y.angle_to(f.basis.y), 0.0, 1.42) * side)
	b.set("crash_side", side)
	b.set("rider_s", rider_s)
	b.set("rider_x", rider_x)
	b.set("rider_h", rider_h)
	b.set("rider_speed", _rider_velocity().length() if phase == Phase.MOVING else 0.0)
	b.set("slip", clampf(v.length() / 20.0, 0.0, 1.0))
