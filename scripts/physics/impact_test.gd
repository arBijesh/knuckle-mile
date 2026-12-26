extends Node3D
## Checks for ImpactModel, ImpactWorld and CrashRig. One mode per run:
##   godot --headless --fixed-fps 120 --path . res://scenes/test_impact_physics.tscn -- mode=batch n=100 seed=1 venue=cutter
##   ... mode=model | mode=cost | mode=repeat | mode=race secs=60
##   godot --fixed-fps 120 --path . res://scenes/test_impact_physics.tscn -- mode=shots only=truck

class Car extends RefCounted:
	var s: float
	var x: float
	var dir: int = 1
	var speed: float
	var half_len: float
	var half_wid: float
	var height: float
	var kind: String

class Road extends Node:       ## stands in for Traffic
	var cars: Array[Car] = []
	func between(a: float, b: float) -> Array:
		return cars.filter(func(c: Car) -> bool: return c.s + c.half_len >= a and c.s - c.half_len <= b)

const DT := 1.0 / 120.0
const SIZES := {"hatch": Vector3(4.1, 1.76, 1.5), "sedan": Vector3(4.7, 1.82, 1.45), "suv": Vector3(4.8, 1.92, 1.78),
	"van": Vector3(5.4, 2.02, 2.35), "bus": Vector3(11.0, 2.5, 3.1), "truck": Vector3(8.2, 2.4, 3.3), "semi": Vector3(16.0, 2.5, 4.0)}
const SCENES: Array[String] = ["lowside", "highside", "rear", "oncoming", "flank", "solid", "rail", "bikes", "knocked", "air"]

var args: Dictionary = {"mode": "batch", "n": "60", "seed": "1", "venue": "cutter", "only": "", "slots": "4", "verbose": "0"}
var track: RoadTrack
var road: Road
var world: ImpactWorld
var rng := RandomNumberGenerator.new()


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.contains("="):
			args[a.get_slice("=", 0)] = a.get_slice("=", 1)
	rng.seed = int(args["seed"])
	if args["mode"] == "model":
		_model()
		get_tree().quit()
		return
	Engine.physics_ticks_per_second = 120
	if args["mode"] == "shots":
		args["only"] = args["only"] if args["only"] != "" else "truck"
		args["venue"] = SHOTS[args["only"]]["venue"]
	track = RoadTrack.new()
	add_child(track)
	track.build(Venues.get_venue(args["venue"]), 5000.0, Venues.seed_for(args["venue"]))
	road = Road.new()
	add_child(road)
	world = ImpactWorld.new()
	add_child(world)
	world.setup(track, road, 4)
	await get_tree().physics_frame
	match String(args["mode"]):
		"batch": await _batch()
		"cost": await _cost()
		"repeat": await _repeat()
		"shots": await _shots()
		"race": await _race()
	get_tree().quit()


## ---- the maths alone ------------------------------------------------------------------------

func _model() -> void:
	var bad: int = 0
	var worst_p: float = 0.0
	var n: int = 40000
	var kinds: Array = ImpactModel.MASS.keys()
	var posts: Array = ImpactModel.POSTS.keys()
	var t0: int = Time.get_ticks_usec()
	for i: int in n:
		var a: Dictionary = ImpactModel.bike(rng.randf_range(0, 80), rng.randf_range(-9, 9), rng.randf_range(-6, 6), rng.randf_range(140, 260), rng.randf_range(0.7, 1.4), rng.randf())
		var b: Dictionary
		match i % 5:
			0: b = ImpactModel.bike(rng.randf_range(0, 80), rng.randf_range(-9, 9))
			1, 2: b = ImpactModel.vehicle(kinds[rng.randi() % kinds.size()], rng.randf_range(-30, 30))
			3: b = ImpactModel.prop({"kind": posts[rng.randi() % posts.size()], "breakable": rng.randf() < 0.7})
			4: b = ImpactModel.rail()
		var ang: float = rng.randf() * TAU
		var r: Dictionary = ImpactModel.resolve(a, b, {"normal": Vector3(cos(ang), 0, sin(ang)), "arm_a": rng.randf_range(-0.4, 0.4)})
		var ja: Vector3 = r["impulse_a"]
		worst_p = maxf(worst_p, (ja + (r["impulse_b"] as Vector3)).length())
		# Energy from scratch, in the frame of b so that fixed bodies count as zero.
		var va: Vector3 = (a["vel"] as Vector3) - (b["vel"] as Vector3)
		var mb: float = b["mass"]
		var before: float = 0.5 * float(a["mass"]) * va.length_squared()
		var after: float = 0.5 * float(a["mass"]) * (va + (r["dv_a"] as Vector3)).length_squared() + 0.5 * float(a["inertia"]) * float(r["yaw_a"]) ** 2
		if not is_inf(mb):
			after += 0.5 * mb * (r["dv_b"] as Vector3).length_squared()
		if after > before * 1.0001 + 0.01 or not ja.is_finite() or float(r["severity"]) < 0.0 or float(r["severity"]) > 1.0:
			bad += 1
	print("MODEL %d random contacts: %d bad (energy gain, NaN, range), worst momentum error %.6f N s, %.1f us each" % [
		n, bad, worst_p, float(Time.get_ticks_usec() - t0) / n])
	print("  what it takes to crash (dead centre, closing m/s):")
	for k: String in ["hatch", "sedan", "truck", "semi"]:
		print("    rear of %-6s %.1f" % [k, _threshold(func(v: float) -> Dictionary:
			return ImpactModel.resolve(ImpactModel.bike(v + 20, 0), ImpactModel.vehicle(k, 20), {"normal": Vector3.BACK}))])
	print("    rear of a bike %.1f | fixed pole %.1f | into a flank or rail, sideways %.1f / %.1f" % [
		_threshold(func(v: float) -> Dictionary: return ImpactModel.resolve(ImpactModel.bike(v + 20, 0), ImpactModel.bike(20, 0), {"normal": Vector3.BACK})),
		_threshold(func(v: float) -> Dictionary: return ImpactModel.resolve(ImpactModel.bike(v, 0), ImpactModel.prop({}), {"normal": Vector3.BACK})),
		_threshold(func(v: float) -> Dictionary: return ImpactModel.resolve(ImpactModel.bike(30, v), ImpactModel.vehicle("sedan", 30), {"normal": Vector3.LEFT})),
		_threshold(func(v: float) -> Dictionary: return ImpactModel.resolve(ImpactModel.bike(30, v), ImpactModel.rail(), {"normal": Vector3.LEFT}))])
	for k: String in ImpactModel.POSTS:
		var line: String = "    %-12s" % k
		for v: float in [4.0, 10.0, 25.0, 50.0, 75.0]:
			var r: Dictionary = ImpactModel.resolve(ImpactModel.bike(v, 0), ImpactModel.prop({"kind": k, "breakable": true}), {"normal": Vector3.BACK})
			line += "  %2.0f m/s: -%.1f %s%s" % [v, (r["dv_a"] as Vector3).z, r["outcome"], "" if r["broken"] else " (holds)"]
		print(line)
	print("  corner clip on a sedan at 25 m/s closing, by overlap:")
	for lap: float in [0.03, 0.08, 0.14, 0.20, 0.30, 0.60]:
		var c: Dictionary = ImpactModel.box_contact({"s": 0.0, "x": 0.91 + 0.32 - lap, "half_len": 0.95, "half_wid": 0.32},
			{"s": 3.2, "x": 0.0, "half_len": 2.35, "half_wid": 0.91}, Vector3(0, 0, -25))
		var r: Dictionary = ImpactModel.resolve(ImpactModel.bike(45, 0), ImpactModel.vehicle("sedan", 20), c)
		print("    %.2f m: %s, load %.2f, sideways %+.1f, along %+.1f m/s" % [lap, r["outcome"], r["load"], (r["dv_a"] as Vector3).x, -(r["dv_a"] as Vector3).z])
	for k: String in ImpactModel.HITS:
		var h: Dictionary = ImpactModel.hit_push(k, 1.0, 180, 180)
		var g: Dictionary = ImpactModel.hit_push(k, 1.0, 180, 240, 0.4)
		print("    %-6s push %.2f recoil %.2f wobble %.2f | heavy victim, poor contact: push %.2f" % [k, h["push"], h["recoil"], h["wobble"], g["push"]])


func _threshold(f: Callable) -> float:
	var v: float = 0.0
	while v < 80.0 and (f.call(v) as Dictionary)["outcome"] != "crash":
		v += 0.1
	return v


## ---- hundreds of crashes --------------------------------------------------------------------

## A crash as the game would start it: {data, name, cars}.
func _scenario(kind: String, s: float) -> Dictionary:
	var v: float = rng.randf_range(9.0, 78.0)
	var x: float = rng.randf_range(-5.5, 5.5)
	var lat: float = rng.randf_range(-3.0, 3.0)
	var h: float = 0.0
	var vh: float = 0.0
	var hit: Dictionary = {}
	var impulse := Vector3(rng.randf_range(-3, 3), 1.5, 0)
	var car: Car = null
	match kind:
		"highside":
			impulse = Vector3(rng.randf_range(-4, 4), 5.0, 2.0)
			lat = rng.randf_range(-7, 7)
		"rear", "oncoming", "flank":
			car = Car.new()
			car.kind = SIZES.keys()[rng.randi() % SIZES.size()]
			var z: Vector3 = SIZES[car.kind]
			car.half_len = z.x * 0.5; car.half_wid = z.y * 0.5; car.height = z.z
			car.dir = -1 if kind == "oncoming" else 1
			car.speed = rng.randf_range(0.0, 26.0)
			car.x = x
			var off: float = rng.randf_range(-1.1, 1.1) * car.half_wid
			if kind == "flank":
				var sg: float = 1.0 if rng.randf() < 0.5 else -1.0
				x = car.x + sg * (car.half_wid + 0.28)
				lat = -sg * rng.randf_range(5.5, 11.0)
				car.s = s + rng.randf_range(-1.5, 1.5)
			else:
				x = car.x + off
				car.s = s + car.half_len + 0.9
				if kind == "rear":
					v = maxf(v, car.speed + 9.0)
			var c: Dictionary = ImpactModel.box_contact({"s": s, "x": x, "half_len": 0.95, "half_wid": 0.32},
				{"s": car.s, "x": car.x, "half_len": car.half_len, "half_wid": car.half_wid}, Vector3(lat, 0, -v + car.speed * car.dir))
			if not c.is_empty():
				hit = ImpactModel.resolve(ImpactModel.bike(v, lat), ImpactModel.vehicle(car.kind, car.speed * car.dir), c)
			road.cars.append(car)
		"solid":
			for o: Dictionary in track.obstacles_near(s, 180.0):
				if not bool(o["breakable"]) and absf(float(o["x"])) < world.edge(s) + 1.0:
					s = float(o["s"]) - 0.6
					x = float(o["x"])
					break
			hit = ImpactModel.resolve(ImpactModel.bike(v, lat), ImpactModel.prop({}), {"normal": Vector3(0.25, 0, 1).normalized()})
		"rail":
			var sg: float = signf(x)
			x = sg * (world.edge(s) - 0.35)
			lat = sg * rng.randf_range(5.5, 14.0)
			hit = ImpactModel.resolve(ImpactModel.bike(v, lat), ImpactModel.rail(), {"normal": Vector3(-sg, 0, 0)})
		"bikes":
			hit = ImpactModel.resolve(ImpactModel.bike(v + 18, lat), ImpactModel.bike(v, 0), {"normal": Vector3(0.3, 0, 1).normalized()})
			v += 18
		"knocked":
			impulse = Vector3(3.0 * signf(lat), 2.0, 0)
		"air":
			h = rng.randf_range(0.5, 4.0)
			vh = rng.randf_range(-8.0, 6.0)
			impulse = Vector3(lat, 1.0, 0)
	return {"name": kind, "car": car, "data": {"s": s, "x": x, "h": h, "velocity": Vector3(lat, vh, -v),
		"bike_dv": hit.get("dv_a", impulse * 0.6), "rider_dv": hit.get("rider_dv", impulse), "yaw": hit.get("yaw_a", 0.0),
		"lean": rng.randf_range(-0.75, 0.75), "heading": rng.randf_range(-0.3, 0.3), "mass": rng.randf_range(150, 250)}}


## Same braking rule as Traffic._drive() for a rider or bike lying ahead.
func _drive(c: Car, r: CrashRig) -> void:
	var firm: float = 8.5
	for at: Vector2 in [Vector2(r.bike_s, r.bike_x), Vector2(r.rider_s, r.rider_x)]:
		var ds: float = (at.x - c.s) * c.dir
		if ds > 0.0 and absf(at.y - c.x) < c.half_wid + 3.2:
			var gap: float = maxf(0.3, ds - c.half_len - 2.0)
			firm = maxf(firm, minf(c.speed * c.speed / (2.0 * gap), c.speed * 30.0))
	c.speed = maxf(0.0, c.speed - firm * DT)
	c.s += c.speed * c.dir * DT


func _batch() -> void:
	var todo: int = int(args["n"])
	var slots: int = int(args["slots"])
	var live: Array[Dictionary] = []
	var done: Array[Dictionary] = []
	var started: int = 0
	var wall: int = Time.get_ticks_msec()
	var kinds: Dictionary = {}
	world.contact.connect(func(k: String, p: Vector3, _n: Vector3, st: float, _v: Vector3) -> void:
		kinds[k] = int(kinds.get(k, 0)) + 1
		if not p.is_finite() or st < 0.0 or st > 1.0:
			kinds["BAD"] = int(kinds.get("BAD", 0)) + 1)
	while done.size() < todo:
		while live.size() < slots and started < todo:
			var kind: String = args["only"] if args["only"] != "" else SCENES[started % SCENES.size()]
			var sc: Dictionary = _scenario(kind, 150.0 + live.size() * 0.0 + (started % 4) * 1150.0 + rng.randf_range(0.0, 900.0))
			var r: CrashRig = world.start(sc["data"])
			if r == null:
				push_error("no rig")
				return
			started += 1
			live.append({"from": Vector2(r.start_s, r.start_x), "rig": r, "sc": sc, "e0": 0.0, "gain": 0.0, "gap": 0.0, "low": 0.0, "bend": 0.0, "fast": 0.0, "far": 0.0, "out": 0.0})
		await get_tree().physics_frame
		for i: int in range(live.size() - 1, -1, -1):
			var l: Dictionary = live[i]
			var r: CrashRig = l["rig"]
			var car: Car = l["sc"]["car"]
			if car != null:
				_drive(car, r)
			_watch(l, r)
			if r.phase == CrashRig.Phase.SETTLED:
				l["res"] = r.result.duplicate()
				l["rescues"] = r.rescues
				l["governed"] = r.governed
				l["mended"] = r.mended
				l["rest_low"] = _lowest(r)
				if car != null:
					road.cars.erase(car)
				l["valid"] = _valid(r)
				l["drift"] = _drift(r)
				r.release()
				done.append(l)
				live.remove_at(i)
	_report(done, kinds, (Time.get_ticks_msec() - wall) / 1000.0)


## Largest distance between the hand-over and what is drawn now, and what was there one tick earlier
## carried on by its own speed.
func _drift(r: CrashRig) -> float:
	var worst: float = 0.0
	var now: Dictionary = r.rider_pose()
	for n: String in CrashRig.ORDER:
		worst = maxf(worst, ((r.result["pose"][n] as Transform3D).origin).distance_to((now[n] as Transform3D).origin))
	return maxf(worst, (r.result["bike_transform"] as Transform3D).origin.distance_to(r.bike_transform().origin))


## Energy measured here, apart from the rig's own guard.
func _energy_of(r: CrashRig) -> float:
	var e: float = 0.0
	for n: String in ["bike"] + CrashRig.ORDER:
		var b: RigidBody3D = r.get_part(n)
		var c: Vector3 = b.global_transform * (b.center_of_mass if n == "bike" else CrashRig._centre(n))
		var w: Vector3 = b.angular_velocity * b.global_basis
		var v: Vector3 = b.linear_velocity
		e += 0.5 * b.mass * v.length_squared() + 0.5 * (b.inertia * w).dot(w) + b.mass * CrashRig.GRAVITY * c.y
	return e


func _lowest(r: CrashRig) -> float:
	var low: float = INF
	for n: String in ["bike"] + CrashRig.ORDER:
		var local: Vector3 = Vector3(0, 0.5, 0) if n == "bike" else CrashRig._centre(n)
		low = minf(low, r._road_place(r.get_part(n).global_transform * local, r.bike_s if n == "bike" else r.rider_s).y)
	return low


func _watch(l: Dictionary, r: CrashRig) -> void:
	if r.phase != CrashRig.Phase.MOVING or r.time < DT * 0.5:
		return
	# Movement that the speeds do not explain is a jump.
	var at: Array[Vector3] = [r._centre_of_rider(), r.bike_transform() * Vector3(0, 0.5, 0)]
	var bv: Vector3 = r.bike_velocity()
	var speeds: Array[float] = [r._rider_velocity().length(), bv.length()]
	if l.has("at"):
		for i: int in 2:
			var hop: float = at[i].distance_to(l["at"][i]) - maxf(speeds[i], l["speeds"][i]) * DT
			l["hop"] = maxf(l.get("hop", 0.0), hop)
			if r.time > 1.0:
				l["late_hop"] = maxf(l.get("late_hop", 0.0), hop)
	l["at"] = at
	l["speeds"] = speeds
	if int(args.get("follow", -1)) == int(roundf(l["sc"]["data"]["s"])) and int(r.time * 120.0) % 6 == 1:
		print("    t %.2f bike %.2f,%.2f h %.2f v %.1v | rider %.2f,%.2f h %.2f v %.1v | car %s" % [r.time, r.bike_s - r.start_s, r.bike_x, r.bike_h,
			r.bike_velocity(), r.rider_s - r.start_s, r.rider_x, r.rider_h, r._rider_velocity(), "%.2f %.1f" % [l["sc"]["car"].s - l["sc"]["car"].half_len - r.start_s, l["sc"]["car"].speed] if l["sc"]["car"] != null else ""])
	var e: float = _energy_of(r)
	var y0: float = r._base_y * CrashRig.GRAVITY * (r.get_part("bike").mass + 91.2)
	if float(l["e0"]) == 0.0:
		l["e0"] = e
		l["least"] = e
	# Biggest rise above the lowest total so far, as a share of the starting energy above the road.
	var rise: float = (e - float(l["least"])) / maxf(2000.0, float(l["e0"]) - y0)
	if args.has("trace"):
		var now: Array[String] = []
		for n: String in ["bike"] + CrashRig.ORDER:
			var b: RigidBody3D = r.get_part(n)
			var st := PhysicsServer3D.body_get_direct_state(b.get_rid())
			var hits: Array[String] = []
			for i: int in st.get_contact_count():
				hits.append("%s n%.2v j%.0f" % [(st.get_contact_collider_object(i) as Node).name, st.get_contact_local_normal(i), st.get_contact_impulse(i).length()])
			now.append("    %-10s v %.1v |%.0f| w |%.1f| p %.2v ang %.2f %s" % [n, b.linear_velocity, b.linear_velocity.length(), b.angular_velocity.length(), b.global_position - r.get_part("chest").global_position,
				r.hinge_angle(n) if n.begins_with("shin") or n.begins_with("forearm") else 0.0, hits])
		if rise > 0.3 and not l.has("traced"):
			l["traced"] = true
			print("SPIKE t %.3f rise %.2f\n  tick before that:\n%s\n  before:\n%s\n  after:\n%s" % [r.time, rise, l.get("t2"), l.get("t1"), "\n".join(now)])
		l["t2"] = l.get("t1", "")
		l["t1"] = "\n".join(now)
	if r._pushed <= 0.12:
		l["least"] = e      # a moving vehicle is allowed to push
	else:
		l["gain"] = maxf(l["gain"], rise)
		l["least"] = minf(l["least"], e)
	var gap: float = r.worst_joint_gap()
	l["gap"] = maxf(l["gap"], gap)
	l["open"] = float(l.get("open", 0.0)) + (DT if gap > 0.08 else 0.0)
	l["low"] = minf(l["low"], _lowest(r))
	var bent: bool = false
	for n: String in ["forearm0", "forearm1", "shin0", "shin1"]:
		var a: float = r.hinge_angle(n)
		l["bend"] = minf(l["bend"], a)
		bent = bent or a < -0.25
	l["wrong"] = float(l.get("wrong", 0.0)) + (DT if bent else 0.0)
	for n: String in CrashRig.ORDER:
		l["fast"] = maxf(l["fast"], r.get_part(n).linear_velocity.length())
	l["far"] = maxf(l["far"], maxf(Vector2(r.rider_s - r.start_s, r.rider_x - r.start_x).length(), Vector2(r.bike_s - r.start_s, r.bike_x - r.start_x).length()))
	l["out"] = maxf(l["out"], maxf(absf(r.rider_x) - world.limit(r.rider_s, int(signf(r.rider_x))), absf(r.bike_x) - world.limit(r.bike_s, int(signf(r.bike_x)))))


## Both lie where a person on foot can go: inside the walls, not in a solid prop, not on or under a vehicle,
## at ground level.
func _valid(r: CrashRig) -> bool:
	for p: Vector2 in [Vector2(r.result["rider_s"], r.result["rider_x"]), Vector2(r.result["bike_s"], r.result["bike_x"])]:
		if not p.is_finite() or absf(p.y) > world.limit(p.x, 1 if p.y > 0.0 else -1) + 0.3:
			return false
		for o: Dictionary in track.obstacles_near(p.x, 2.0):
			if not bool(o["breakable"]) and Vector2(float(o["s"]) - p.x, float(o["x"]) - p.y).length() < float(o["radius"]):
				return false
		for c: Dictionary in world.vehicle_boxes(p.x, 14.0):
			if absf(float(c["s"]) - p.x) < float(c["half_len"]) and absf(float(c["x"]) - p.y) < float(c["half_wid"]):
				return false
	return r._road_place(r.result["rider_point"], r.rider_s).y < 0.8


func _report(done: Array[Dictionary], kinds: Dictionary, secs: float) -> void:
	var fails: Dictionary = {}
	for l: Dictionary in done:
		var why: Array[String] = []
		if float(l["low"]) < -0.25 or float(l["rest_low"]) < -0.15: why.append("below road")
		if float(l["gain"]) > 0.03: why.append("energy")
		if float(l["gap"]) > 0.6 or float(l["open"]) > 0.1: why.append("joint")
		if float(l["bend"]) < -0.9 or float(l["wrong"]) > 0.08: why.append("bent back")
		if float(l["far"]) > 25.0: why.append("too far")
		if float(l["res"]["time"]) > 3.05 or float(l["res"]["lost"]) > 5.0: why.append("too long")
		if not l["valid"]: why.append("unreachable")
		if float(l["res"]["gap"]) > 10.0: why.append("apart")
		if float(l["res"]["ahead"]) < -0.5: why.append("rider ahead")
		if _opposed(l): why.append("opposite ways")
		if float(l["drift"]) > 0.001: why.append("hand-over")
		if float(l.get("late_hop", 0.0)) > 0.05: why.append("late jump")
		if float(l["out"]) > 1.0: why.append("left the verge")
		if float(l["res"]["tilt"]) < 0.7: why.append("standing")
		for w: String in why:
			fails[w] = int(fails.get(w, 0)) + 1
		if (not why.is_empty() and args["verbose"] != "0") or args["verbose"] == "2":
			var d: Dictionary = l["sc"]["data"]
			var c: Car = l["sc"]["car"]
			print("  %-9s s=%.0f x=%.1f v=%.0f lat=%.1f h=%.1f %s | gain %.3f gap %.2f low %.2f/%.2f bend %.2f far %.1f out %.1f t %.2f lost %.1f way %.0f dv %.0v tilt %.2f resc %d gov %d mend %d run %.1f valid %s %s" % [
				l["sc"]["name"], d["s"], d["x"], -(d["velocity"] as Vector3).z, (d["velocity"] as Vector3).x, d["h"], "%s %.0f" % [c.kind, c.speed * c.dir] if c != null else "",
				l["gain"], l["gap"], l["low"], l["rest_low"], l["bend"], l["far"], l["out"], l["res"]["time"], l["res"]["lost"], l["res"]["way"], d["bike_dv"], l["res"]["tilt"], l["rescues"], l["governed"], l["mended"],
				l["res"]["ahead"], l["valid"], why])
	print("BATCH %s seed %s: %d crashes in %.1f s, failures %s" % [args["venue"], args["seed"], done.size(), secs, fails])
	_spread("rider slide m", done.map(func(l: Dictionary) -> float: return l["res"]["slide"]))
	_spread("bike beyond rider m", done.map(func(l: Dictionary) -> float: return l["res"]["ahead"]))
	_spread("rider to bike m", done.map(func(l: Dictionary) -> float: return l["res"]["gap"]))
	_spread("largest jump m", done.map(func(l: Dictionary) -> float: return l.get("hop", 0.0)))
	_spread("jump after 1 s m", done.map(func(l: Dictionary) -> float: return l.get("late_hop", 0.0)))
	_spread("rider speed at end", done.map(func(l: Dictionary) -> float: return (l["res"]["rider_velocity"] as Vector3).length()))
	_spread("bike speed at end", done.map(func(l: Dictionary) -> float: return (l["res"]["bike_velocity"] as Vector3).length()))
	var lies: Dictionary = {}
	var near: Dictionary = {}
	for l: Dictionary in done:
		lies[l["res"]["lie"]] = int(lies.get(l["res"]["lie"], 0)) + 1
		var who: String = l["sc"]["name"]
		near[who] = (near.get(who, [0, 0]) as Array).duplicate()
		near[who][1] += 1
		if float(l["res"]["ahead"]) >= 3.0 and float(l["res"]["gap"]) <= 8.0:
			near[who][0] += 1
	print("  bike 3-8 m beyond the rider, by crash [yes, of] ", near)
	print("  lying ", lies)
	_spread("bike travel m", done.map(func(l: Dictionary) -> float: return l["res"]["bike_travel"]))
	_spread("time to settle s", done.map(func(l: Dictionary) -> float: return l["res"]["time"]))
	_spread("total time lost s", done.map(func(l: Dictionary) -> float: return l["res"]["lost"]))
	_spread("energy rise share", done.map(func(l: Dictionary) -> float: return l["gain"]))
	_spread("joint gap m", done.map(func(l: Dictionary) -> float: return l["gap"]))
	_spread("joint open >8 cm s", done.map(func(l: Dictionary) -> float: return l["open"]))
	_spread("limb >14 deg back s", done.map(func(l: Dictionary) -> float: return l["wrong"]))
	_spread("top part speed", done.map(func(l: Dictionary) -> float: return l["fast"]))
	print("  mended in %d" % done.filter(func(l: Dictionary) -> bool: return l["mended"] > 0).size())
	print("  rescues in %d crashes, energy guard in %d, stopped by the clock %d, off the lanes %d" % [
		done.filter(func(l: Dictionary) -> bool: return l["rescues"] > 0).size(), done.filter(func(l: Dictionary) -> bool: return l["governed"] > 0).size(),
		done.filter(func(l: Dictionary) -> bool: return l["res"]["forced"]).size(), done.filter(func(l: Dictionary) -> bool: return absf(l["res"]["bike_x"]) > 6.0).size()])
	print("  contact events ", kinds)
	print("CSV " + ",".join(done.map(func(l: Dictionary) -> String: return "%.1f/%.2f/%.1f" % [l["res"]["slide"], l["res"]["time"], l["res"]["lost"]])))


func _opposed(l: Dictionary) -> bool:
	var d: Dictionary = l["res"]
	var r := Vector2(float(d["rider_s"]) - float(l["from"].x), float(d["rider_x"]) - float(l["from"].y))
	var b := Vector2(float(d["bike_s"]) - float(l["from"].x), float(d["bike_x"]) - float(l["from"].y))
	return r.length() > 1.5 and b.length() > 1.5 and r.dot(b) < 0.0


func _spread(what: String, a: Array) -> void:
	a.sort()
	var n: int = a.size()
	print("  %-18s min %.2f  25%% %.2f  median %.2f  75%% %.2f  95%% %.2f  max %.2f" % [what, a[0], a[n / 4], a[n / 2], a[n * 3 / 4], a[int(n * 0.95)], a[-1]])


## ---- cost with several at once --------------------------------------------------------------

func _cost() -> void:
	for count: int in [0, 1, 4]:
		var total: Array[float] = []        # wall time of whole headless frames, one tick each
		var starts: Array[float] = []
		for round_no: int in 6:
			road.cars.clear()
			var rigs: Array[CrashRig] = []
			for i: int in count:
				var kind: String = ["lowside", "rear", "oncoming", "flank"][i]
				var sc: Dictionary = _scenario(kind, 400.0 + round_no * 600.0 + i * 9.0)
				var t0: int = Time.get_ticks_usec()
				rigs.append(world.start(sc["data"]))
				starts.append((Time.get_ticks_usec() - t0) / 1000.0)
			await get_tree().physics_frame
			for t: int in 100:
				var t0: int = Time.get_ticks_usec()
				await get_tree().physics_frame
				total.append((Time.get_ticks_usec() - t0) / 1000.0)
			for r: CrashRig in rigs:
				r.release()
			for t: int in 10:
				await get_tree().physics_frame
		var by_time: Array[float] = total.duplicate()
		by_time.sort()
		starts.sort()
		print("COST %d at once: whole tick median %.3f ms, 95%% %.3f, worst %.3f%s" % [count, by_time[by_time.size() / 2],
			by_time[int(by_time.size() * 0.95)], by_time[-1], "" if starts.is_empty() else " | starting one: median %.2f ms, worst %.2f ms" % [starts[starts.size() / 2], starts[-1]]])


## The same crash twice must end in the same place.
func _repeat() -> void:
	var worst: float = 0.0
	for i: int in 12:
		var ends: Array[Vector3] = []
		var sc: Dictionary = _scenario(["lowside", "highside", "air", "knocked"][i % 4], 300.0 + i * 350.0)
		for go: int in 2:
			var r: CrashRig = world.start(sc["data"].duplicate())
			while r.phase == CrashRig.Phase.MOVING:
				await get_tree().physics_frame
			ends.append(Vector3(r.rider_s, r.rider_x, r.bike_s))
			r.release()
			await get_tree().physics_frame
		worst = maxf(worst, ends[0].distance_to(ends[1]))
	print("REPEAT 12 crashes run twice: worst difference %.4f m" % worst)


## ---- the real game pieces -------------------------------------------------------------------

## Pictures of whole crashes with the real bike, rider, traffic and effects. Needs the BikeBase, BikeVisual
## and CrashSystem changes; without them the old tumble is what you will see.
const SHOTS := {
	"truck": {"venue": "saltpan", "kind": "truck_box", "v": 42.0, "car_v": 14.0, "dir": 1, "gap": 5.0, "dx": 0.5},
	"oncoming": {"venue": "gullcoast", "kind": "sedan", "v": 34.0, "car_v": 14.0, "dir": -1, "gap": 8.0, "dx": 0.45},
	"lowside": {"venue": "pinehollow", "v": 46.0, "push": Vector3(2.5, 1.0, 0.0), "lat": 3.0},
	"rail": {"venue": "cutter", "v": 38.0, "lat": 8.0, "x": 6.0, "push": Vector3(-2.0, 1.5, 3.0), "s": 0.0},
	"post": {"venue": "saltpan", "v": 40.0, "post": true},
}
const TIMES: Array[float] = [0.03, 0.18, 0.40, 0.75, 1.20, 1.9, 2.6, 3.6, 4.6]


func _shots() -> void:
	var what: String = args["only"]
	var spec: Dictionary = SHOTS[what]
	Graphics.apply("high", track.world_environment, track.sun, track.venue)
	Fx.attach(self)
	world.contact.connect(func(k: String, p: Vector3, n: Vector3, st: float, v: Vector3) -> void:
		Fx.spawn(StringName(k), p, n, st, v)
		if k == "scrape" and st > 0.25:
			Fx.scrape_mark(p, n, v, 0.6, st))
	var s: float = float(args.get("s", "700"))
	var x: float = spec["x"] if spec.has("x") else 1.7 * RoadTrack.KEEP
	var post: Dictionary = {}
	if spec.has("post"):
		for o: Dictionary in track.obstacles_near(s, 200.0):
			if bool(o["breakable"]) and float(o["x"]) * RoadTrack.KEEP > 0.0:
				post = o
		s = float(post["s"]) - 12.0
		x = float(post["x"]) - 0.1
	if what == "rail":
		while not track.has_guardrail(s, 1):
			s += 10.0
	var bike := BikeBase.new()
	add_child(bike)
	bike.setup(track, Bikes.by_id("ditchdog"), "Soda Kathir", s, x)
	bike.speed = spec["v"]
	var bikes: Array[BikeBase] = [bike]
	var traffic := Traffic.new()
	add_child(traffic)
	traffic.setup(track, bikes, 1, 3, 0.0)
	traffic.vehicles.clear()
	if spec.has("kind"):
		var v := Traffic.Vehicle.new()
		v.kind = spec["kind"]
		var z: Vector3 = Traffic.KINDS[v.kind]["size"]
		v.half_len = z.x * 0.5; v.half_wid = z.y * 0.5; v.height = z.z
		v.mass_kg = Traffic.KINDS[v.kind]["mass"]
		v.dir = spec["dir"]
		v.lane = 0
		v.x = x - float(spec["dx"]) * RoadTrack.KEEP
		v.s = s + v.half_len + float(spec["gap"]) + 1.0
		v.speed = spec["car_v"]
		v.cruise = v.speed
		v.paint = 4
		traffic.vehicles.append(v)
	traffic._rebin()
	world.traffic = traffic
	var combat := Combat.new()
	add_child(combat)
	combat.setup(bikes, track)
	var crashes := CrashSystem.new()
	add_child(crashes)
	crashes.setup(track, bikes, traffic, combat)
	crashes.impact.connect(func(k: String, p: Vector3, n: Vector3, st: float) -> void:
		Fx.spawn(StringName(k), p, n, st, track.sample(bike.s).basis.z * -bike.speed))
	var cam := Camera3D.new()
	add_child(cam)
	cam.fov = 48.0
	cam.make_current()
	var began: Array[float] = [-1.0]
	var clock: float = 0.0
	bike.crashed.connect(func(c: String) -> void:
		began[0] = clock
		print("crashed: ", c))
	var warm: int = 40
	var frames: Array[Image] = []
	var look := Vector3.ZERO
	var angle: float = float(args.get("side", "-1"))
	while frames.size() < TIMES.size():
		await get_tree().physics_frame
		if warm > 0:                 # let shaders and models load with everything held still
			warm -= 1
			bike.place()
			traffic._update_visuals(DT)
		else:
			clock += DT
			if spec.has("lat") and bike.is_riding() and clock > 0.05 and began[0] < 0.0:
				bike.lateral_v = spec["lat"]
				bike.lean = 0.5 * signf(spec["lat"])
				bike.crash(spec["push"], "test")
			bike.throttle = 0.6
			bike.step(DT)
			traffic.tick(DT)
			crashes.tick(DT)
		if post.is_empty() == false and began[0] < 0.0 and world.is_smashed(post):
			began[0] = clock
		var mid: Vector3 = (bike.global_position + bike.rider_position()) * 0.5 if bike.is_dismounted() else bike.global_position
		look = mid if warm > 38 or look == Vector3.ZERO else look.lerp(mid, 0.25)
		var f: Transform3D = track.sample(bike.s if not bike.is_dismounted() else (bike.s + bike.rider_s) * 0.5)
		var apart: float = bike.global_position.distance_to(bike.rider_position())
		cam.global_position = look + f.basis * Vector3(angle * (5.5 + apart * 0.35), 1.9 + apart * 0.05, 4.5 + apart * 0.45)
		cam.look_at(look + f.basis.y * 0.5, f.basis.y)
		await get_tree().process_frame
		if began[0] >= 0.0 and clock - began[0] >= TIMES[frames.size()]:
			await RenderingServer.frame_post_draw
			var img: Image = get_viewport().get_texture().get_image()
			img.convert(Image.FORMAT_RGB8)
			img.resize(640, 360, Image.INTERPOLATE_LANCZOS)
			frames.append(img)
			print("  %.2f s state %d bike %.1f,%.1f rider %.1f,%.1f %s" % [clock - began[0], bike.state, bike.s - s, bike.x, bike.rider_s - s, bike.rider_x, bike.get("rig") != null])
		if clock > 12.0:
			break
	var sheet := Image.create(1920, 360 * ceili(frames.size() / 3.0), false, Image.FORMAT_RGB8)
	for i: int in frames.size():
		sheet.blit_rect(frames[i], Rect2i(0, 0, 640, 360), Vector2i(640 * (i % 3), 360 * (i / 3)))
	var path: String = ProjectSettings.globalize_path("res://previews/physics/crash_%s.png" % what)
	sheet.save_png(path)
	print("saved ", path)


## A whole field racing through the real systems, crashes and all.
func _race() -> void:
	var bikes: Array[BikeBase] = []
	var traffic := Traffic.new()
	traffic.visuals_enabled = false
	var combat := Combat.new()
	var crashes := CrashSystem.new()
	for n: Node in [traffic, combat, crashes]:
		add_child(n)
	for i: int in 8:
		var r := Rival.new()
		r.make_visual = false
		add_child(r)
		r.setup(track, Rival.bike_for(i % 7, 2), Rival.ROSTER[i % 7]["name"] + ("" if i < 7 else " 2"), 34.0 - floorf(i / 2.0) * 6.0, (1.6 if i % 2 == 0 else 4.4) * RoadTrack.KEEP)
		r.setup_ai(Rival.ROSTER[i % 7], 2, 0.4, 50 + i)
		bikes.append(r)
	traffic.setup(track, bikes, 2, int(args["seed"]))
	combat.setup(bikes, track)
	crashes.setup(track, bikes, traffic, combat)
	world.traffic = traffic
	for b: BikeBase in bikes:
		(b as Rival).set_world(bikes, traffic, combat, bikes[7])
	var lost: Array[float] = []
	var rigged: Array[int] = [0, 0, 0]
	var down: Dictionary = {}
	var bad: Array[int] = [0]
	for b: BikeBase in bikes:
		b.crashed.connect(func(_c: String) -> void: rigged[0 if b.get("rig") != null else 1] += 1)
		b.remounted.connect(func() -> void:
			lost.append(b.down_time)
			if absf(b.x) < track.half_width(b.s) - 0.1:
				rigged[2] += 1)
	var most: int = 0
	for t: int in int(float(args.get("secs", "60")) * 120.0):
		await get_tree().physics_frame
		for b: BikeBase in bikes:
			(b as Rival).think(DT)
			b.step(DT)
			if not is_finite(b.s + b.x + b.speed) or b.h < -0.01 or absf(b.x) > world.edge(b.s) + ImpactWorld.VERGE + 1.5:
				bad[0] += 1
			down[b] = maxf(down.get(b, 0.0), b.down_time if b.is_dismounted() else 0.0)
			if t > 600 and t % 960 == int(bikes.find(b)) * 120 and b.is_riding():
				b.crash(Vector3(rng.randf_range(-3, 3), 1.5, 2.0), "test")   # keep the rigs busy
		traffic.tick(DT)
		crashes.tick(DT)
		combat.tick(DT)
		most = maxi(most, world.active_count())
	lost.sort()
	print("RACE %s: %d crashes on rigs, %d on the simple tumble, most rigs moving %d, remounted %d (in a lane %d), bad steps %d, longest down %.1f s, causes %s" % [
		args["venue"], rigged[0], rigged[1], most, lost.size(), rigged[2], bad[0], down.values().max(), crashes.stats["causes"]])
	if not lost.is_empty():
		_spread("crash to remount s", lost)
