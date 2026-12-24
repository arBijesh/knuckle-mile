class_name ImpactWorld
extends Node3D
## Rigid-body side of the race: the patch of road around each crash, nearby traffic, broken posts and a
## small pool of CrashRigs. Race adds one, calls setup(), and BikeBase asks it for a rig when it crashes.
## Needs Jolt Physics and 120 physics ticks a second (see warn_settings()).

## Contacts for sparks, dust, marks and sound. kind is a Fx.spawn() kind: "scrape" bike on tarmac,
## "skid" rider sliding on tarmac, "dirt" off the pavement, "bump" hard knock, "landing" first big drop,
## "debris" post snapped. velocity is the moving body's.
signal contact(kind: String, pos: Vector3, normal: Vector3, strength: float, velocity: Vector3)
signal post_broken(obstacle: Dictionary, velocity: Vector3)

const LAYER_WORLD := 1 << 19
const LAYER_BIKE := 1 << 20
const LAYER_RIDER := 1 << 21
const LAYER_VEHICLE := 1 << 22
const LAYER_DEBRIS := 1 << 23
const CHUNK := 16.0
const ROWS := 8
const KEEP_CHUNKS := 28
const VERGE := 4.0              ## a body never goes further than this past the shoulder
const MAX_RIGS := 5
const MAX_DEBRIS := 10
const DEBRIS_LIFE := 12.0
const VEHICLE_REACH := 38.0
const MAX_VEHICLES := 10

static var current: ImpactWorld  ## the race's world, so a bike can find it

var track: Node3D
var traffic: Node                ## anything with between(from_s, to_s) -> vehicles {s, x, dir, speed, half_len, half_wid, height}
var rigs: Array[CrashRig] = []
var post_mesh: Mesh              ## optional replacement for the plain post
var _ground: StaticBody3D
var _walls: StaticBody3D
var _solid: StaticBody3D
var _chunks: Dictionary = {}     # index -> {nodes: Array, used: int}
var _smashed: Dictionary = {}
var _debris: Array[Dictionary] = []
var _cars: Dictionary = {}       # vehicle -> AnimatableBody3D
var _tick: int = 0


func _init() -> void:
	process_physics_priority = -10
	_ground = _static("Ground", LAYER_WORLD, 0.85)
	_walls = _static("Containment", LAYER_WORLD, 0.05)
	_solid = _static("Solids", LAYER_WORLD, 0.35)
	_ground.set_meta(&"surface", "ground")
	_walls.set_meta(&"surface", "wall")
	_solid.set_meta(&"surface", "solid")


func _enter_tree() -> void:
	current = self


func _exit_tree() -> void:
	if current == self:
		current = null


## rig_count rigs are built now so that the first crash costs nothing to set up.
func setup(new_track: Node3D, new_traffic: Node = null, rig_count: int = 4) -> void:
	track = new_track
	traffic = new_traffic
	warn_settings()
	while rigs.size() < mini(rig_count, MAX_RIGS):
		_new_rig()


static func warn_settings() -> bool:
	var ok: bool = true
	if ProjectSettings.get_setting("physics/3d/physics_engine", "") != "Jolt Physics":
		push_warning("ImpactWorld: set physics/3d/physics_engine to \"Jolt Physics\"")
		ok = false
	if Engine.physics_ticks_per_second != 120:
		push_warning("ImpactWorld: set physics/common/physics_ticks_per_second to 120")
		ok = false
	return ok


## Throws a rider and bike. Reads BikeBase fields; result is ImpactModel.resolve()'s answer when there is
## one, else impulse alone is used. Null when every rig is busy: fall back to the simple tumble then.
func begin(bike: Node3D, impulse: Vector3, result: Dictionary = {}, pose: Dictionary = {}) -> CrashRig:
	if not bool(bike.get("is_player")) and _free_rigs() < 2:
		return null                # the last one is kept for the player
	var f: Transform3D = track.sample(float(bike.get("s")))
	var speed: float = bike.get("speed")
	var side_v: float = bike.get("lateral_v")
	var v := Vector3(side_v, maxf(float(bike.get("vh")), 0.0), -speed)
	var stats: Dictionary = bike.get("stats")
	var data: Dictionary = {"s": bike.get("s"), "x": bike.get("x"), "h": bike.get("h"),
		"velocity": v, "bike_dv": result.get("dv_a", impulse * 0.6), "rider_dv": result.get("rider_dv", impulse),
		"yaw": float(result.get("yaw_a", 0.0)), "lean": bike.get("lean"),
		"heading": -atan2(side_v, maxf(speed, 7.0)) * 0.85, "mass": float(stats.get("mass", 180.0)),
		"pose": pose, "frame": f}
	return start(data, bike)


## Same with plain numbers; see begin() for the keys. Velocities are in the road frame.
func start(data: Dictionary, who: Node3D = null) -> CrashRig:
	var rig: CrashRig = null
	for r: CrashRig in rigs:
		if r.phase == CrashRig.Phase.IDLE:
			rig = r
			break
	if rig == null and rigs.size() < MAX_RIGS:
		rig = _new_rig()
	if rig == null:
		return null
	var s: float = data["s"]
	need_ground(s - 12.0, s + 26.0)
	_sync_cars(s)
	rig.start(data, who)
	return rig


func _free_rigs() -> int:
	var n: int = MAX_RIGS - rigs.size()
	for r: CrashRig in rigs:
		if r.phase == CrashRig.Phase.IDLE:
			n += 1
	return n


func active_count() -> int:
	var n: int = 0
	for r: CrashRig in rigs:
		if r.phase == CrashRig.Phase.MOVING:
			n += 1
	return n


func post_key(o: Dictionary) -> String:
	return "%.1f/%.1f" % [o["s"], o["x"]]


func is_smashed(o: Dictionary) -> bool:
	return _smashed.has(post_key(o))


## Snaps a roadside post off and sends it tumbling. False if it was already broken.
func smash(o: Dictionary, velocity: Vector3) -> bool:
	if is_smashed(o):
		return false
	_smashed[post_key(o)] = true
	var f: Transform3D = track.sample(o["s"])
	var at: Vector3 = f * Vector3(o["x"], 0.0, 0.0)
	if track.has_method("ground_point"):
		at = track.ground_point(o["s"], o["x"])
	need_ground(float(o["s"]) - 4.0, float(o["s"]) + 20.0)
	if track.has_method("break_obstacle"):
		track.break_obstacle(o)     # lays the drawn post down; harmless if the caller does it again
	else:
		_throw_post(Transform3D(f.basis, at + f.basis.y * 0.55), velocity)
	contact.emit("debris", at + f.basis.y * 0.6, -velocity.normalized() if velocity.length() > 0.1 else f.basis.y,
		clampf(velocity.length() / 40.0, 0.15, 0.7), velocity)
	post_broken.emit(o, velocity)
	return true


## ---- the patch of road ----------------------------------------------------------------------

func need_ground(from_s: float, to_s: float) -> void:
	for i: int in range(floori(from_s / CHUNK), floori(to_s / CHUNK) + 1):
		if not _chunks.has(i):
			_chunks[i] = {"nodes": _build_chunk(i), "used": 0}
		_chunks[i]["used"] = _tick


func surface_point(s: float, x: float) -> Vector3:
	var f: Transform3D = track.sample(s)
	return _surface(f, s, x)


func _surface(f: Transform3D, s: float, x: float) -> Vector3:
	var over: float = absf(x) - edge(s)
	if over > 0.0:
		if track.has_method("ground_point"):
			return track.ground_point(s, x)
		return f * Vector3(x, -0.08 * over, 0.0)
	return f * Vector3(x, 0.0, 0.0)


func edge(s: float) -> float:
	return float(track.half_width(s)) + float(track.shoulder(s))


## Furthest a body may slide on that side: the guardrail, or a few metres of verge.
func limit(s: float, side: int) -> float:
	var rail: float = track.barrier_x(s, side) if track.has_method("barrier_x") else INF
	return minf(rail, edge(s) + VERGE)


func _build_chunk(i: int) -> Array[Node]:
	var out: Array[Node] = []
	var s0: float = i * CHUNK
	var e: float = edge(s0 + CHUNK * 0.5)
	var xs := PackedFloat32Array([-e - 7.0, -e - 4.0, -e - 2.0, -e - 0.7, -e, 0.0, e, e + 0.7, e + 2.0, e + 4.0, e + 7.0])
	var pts := PackedVector3Array()
	for r: int in ROWS + 1:
		var s: float = s0 + CHUNK * r / ROWS
		var f: Transform3D = track.sample(s)
		for x: float in xs:
			pts.append(_surface(f, s, x))
	var faces := PackedVector3Array()
	var n: int = xs.size()
	for r: int in ROWS:
		for c: int in n - 1:
			var a: int = r * n + c
			faces.append_array([pts[a], pts[a + n], pts[a + n + 1], pts[a], pts[a + n + 1], pts[a + 1]])
	var mesh := ConcavePolygonShape3D.new()
	mesh.backface_collision = true
	mesh.set_faces(faces)
	out.append(_shape(_ground, mesh, Transform3D.IDENTITY))
	for side: int in [-1, 1]:
		for half: int in 2:
			var s: float = s0 + CHUNK * (0.25 + half * 0.5)
			var f: Transform3D = track.sample(s)
			var railed: bool = track.has_method("has_guardrail") and track.has_guardrail(s, side)
			var box := BoxShape3D.new()
			box.size = Vector3(1.4, 1.1, CHUNK * 0.5 + 0.7) if railed else Vector3(1.0, 9.0, CHUNK * 0.5 + 1.5)
			var x: float = side * (limit(s, side) + box.size.x * 0.5)
			out.append(_shape(_solid if railed else _walls, box, f.translated_local(Vector3(x, 0.45, 0.0))))
	for o: Dictionary in track.obstacles_near(s0 + CHUNK * 0.5, CHUNK * 0.5):
		if bool(o.get("breakable", false)) or absf(float(o["x"])) > e + VERGE + 1.0:
			continue
		var c := CylinderShape3D.new()
		c.radius = maxf(0.08, float(o["radius"]))
		c.height = 5.0
		var f: Transform3D = track.sample(o["s"])
		out.append(_shape(_solid, c, Transform3D(f.basis, _surface(f, o["s"], o["x"]) + f.basis.y * 1.5)))
	return out


func _trim_chunks() -> void:
	if _chunks.size() <= KEEP_CHUNKS:
		return
	var keys: Array = _chunks.keys()
	keys.sort_custom(func(a: int, b: int) -> bool: return _chunks[a]["used"] < _chunks[b]["used"])
	for k: int in keys.slice(0, _chunks.size() - KEEP_CHUNKS):
		if _tick - int(_chunks[k]["used"]) > 600:
			for n: Node in _chunks[k]["nodes"]:
				n.queue_free()
			_chunks.erase(k)


func _static(n: String, layer: int, rub: float) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.name = n
	b.collision_layer = layer
	b.collision_mask = 0
	b.physics_material_override = PhysicsMaterial.new()
	b.physics_material_override.friction = rub
	add_child(b)
	return b


func _shape(body: CollisionObject3D, shape: Shape3D, at: Transform3D) -> CollisionShape3D:
	var c := CollisionShape3D.new()
	c.shape = shape
	c.transform = at
	body.add_child(c)
	return c


## ---- traffic around the crash ---------------------------------------------------------------

func _physics_process(dt: float) -> void:
	_tick += 1
	var busy: bool = false
	for r: CrashRig in rigs:
		if r.phase == CrashRig.Phase.MOVING:
			busy = true
			need_ground(r.rider_s - 6.0, r.rider_s + 10.0)
			need_ground(r.bike_s - 6.0, r.bike_s + 10.0)
			for o: Dictionary in track.obstacles_near(r.bike_s, 3.0):
				if bool(o.get("breakable", false)) and r.touches(o) and not is_smashed(o):
					r.lose_to_post(o)
					smash(o, r.bike_velocity() * 0.8)
	if busy:
		_sync_cars()
	elif not _cars.is_empty():
		_drop_cars({})
	_age_debris(dt)
	if _tick % 240 == 0:
		_trim_chunks()


## extra_s is a crash about to start, whose rig is not moving yet.
func _sync_cars(extra_s: float = NAN) -> void:
	if traffic == null:
		return
	var spots: Array[float] = []
	if not is_nan(extra_s):
		spots.append(extra_s)
	for r: CrashRig in rigs:
		if r.phase == CrashRig.Phase.MOVING:
			spots.append(r.bike_s)
	var near: Dictionary = {}
	for at: float in spots:
		for v: Object in traffic.between(at - VEHICLE_REACH, at + VEHICLE_REACH):
			if near.size() < MAX_VEHICLES:
				near[v] = true
	_drop_cars(near)
	for v: Object in near:
		var at: Transform3D = _car_frame(v)
		if not _cars.has(v):
			# Always a new body: moving an old one here would sweep it across the road at huge speed.
			var c: AnimatableBody3D = _new_car()
			_fit_car(c, v)
			c.transform = at
			add_child(c)
			_cars[v] = c
			continue
		(_cars[v] as AnimatableBody3D).global_transform = at


func _car_frame(v: Object) -> Transform3D:
	return (track.sample(v.get("s")) as Transform3D).translated_local(Vector3(v.get("x"), 0.0, 0.0))


func _drop_cars(keep: Dictionary) -> void:
	for v: Object in _cars.keys():
		if not keep.has(v):
			(_cars[v] as AnimatableBody3D).queue_free()
			_cars.erase(v)


func _new_car() -> AnimatableBody3D:
	var c := AnimatableBody3D.new()
	c.sync_to_physics = false
	c.collision_layer = LAYER_VEHICLE
	c.collision_mask = 0
	c.physics_material_override = PhysicsMaterial.new()
	c.physics_material_override.friction = 0.25
	c.set_meta(&"surface", "vehicle")
	for i: int in 2:
		_shape(c, BoxShape3D.new(), Transform3D.IDENTITY)
	return c


## A bonnet-high box and a narrower cabin for cars, one tall box for everything else. Both reach the
## road, so nothing can end up underneath.
func _fit_car(c: AnimatableBody3D, v: Object) -> void:
	var l: float = float(v.get("half_len")) * 2.0
	var w: float = float(v.get("half_wid")) * 2.0
	var tall: float = v.get("height")
	var low: float = tall * 0.62 if tall < 1.7 else tall
	var a: CollisionShape3D = c.get_child(0)
	var b: CollisionShape3D = c.get_child(1)
	(a.shape as BoxShape3D).size = Vector3(w, low + 0.3, l)
	a.position = Vector3(0.0, (low - 0.3) * 0.5, 0.0)
	b.disabled = tall >= 1.7
	(b.shape as BoxShape3D).size = Vector3(w * 0.8, tall, l * 0.45)
	b.position = Vector3(0.0, tall * 0.5, 0.0)


## Boxes near a road position, in road space: used to start clear of them and to park clear of them.
func vehicle_boxes(s: float, reach: float) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if traffic != null:
		for v: Object in traffic.between(s - reach, s + reach):
			out.append({"s": v.get("s"), "x": v.get("x"), "half_len": v.get("half_len"), "half_wid": v.get("half_wid"),
				"height": v.get("height"), "vel": float(v.get("speed")) * float(v.get("dir"))})
	return out


## ---- broken posts ---------------------------------------------------------------------------

func _throw_post(at: Transform3D, velocity: Vector3) -> void:
	var b: RigidBody3D
	if _debris.size() < MAX_DEBRIS:
		b = _new_post()
	else:
		b = _debris.pop_front()["body"]
	(b.get_child(1) as MeshInstance3D).mesh = post_mesh if post_mesh != null else _plain_post()
	b.freeze = false
	b.visible = true
	b.global_transform = at
	b.reset_physics_interpolation()
	b.linear_velocity = velocity.limit_length(26.0) * 0.55 + at.basis.y * 2.4
	b.angular_velocity = at.basis.y.cross(velocity).limit_length(9.0) + at.basis.y * 1.5
	_debris.append({"body": b, "age": 0.0})


func _new_post() -> RigidBody3D:
	var b := RigidBody3D.new()
	b.mass = 5.0
	b.collision_layer = LAYER_DEBRIS
	b.collision_mask = LAYER_WORLD
	b.gravity_scale = CrashRig.GRAVITY / _gravity()
	b.continuous_cd = true
	b.physics_material_override = PhysicsMaterial.new()
	b.physics_material_override.friction = 0.6
	b.physics_material_override.bounce = 0.2
	b.linear_damp = 0.3
	b.angular_damp = 0.8
	var c := CapsuleShape3D.new()
	c.radius = 0.05
	c.height = 1.0
	_shape(b, c, Transform3D.IDENTITY)
	b.add_child(MeshInstance3D.new())
	add_child(b)
	return b


func _plain_post() -> Mesh:
	var m := CylinderMesh.new()
	m.top_radius = 0.045
	m.bottom_radius = 0.05
	m.height = 1.0
	m.radial_segments = 12
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.86, 0.85, 0.80)
	mat.roughness = 0.55
	m.material = mat
	post_mesh = m
	return m


func _age_debris(dt: float) -> void:
	for i: int in range(_debris.size() - 1, -1, -1):
		var d: Dictionary = _debris[i]
		var b: RigidBody3D = d["body"]
		d["age"] += dt
		if b.freeze:
			continue
		if float(d["age"]) > DEBRIS_LIFE or b.sleeping or b.global_position.y < -400.0:
			b.freeze = true        # stays where it fell until the slot is needed again


static func _gravity() -> float:
	return maxf(0.1, float(ProjectSettings.get_setting("physics/3d/default_gravity", 9.8)))


func _new_rig() -> CrashRig:
	var r := CrashRig.new()
	r.name = "Rig%d" % rigs.size()
	add_child(r)
	r.build(self)
	r.contact.connect(func(k: String, p: Vector3, n: Vector3, st: float, v: Vector3) -> void: contact.emit(k, p, n, st, v))
	rigs.append(r)
	return r
