extends Node3D
## Test bench for scripts/bike.
##   godot --headless --path . scenes/test_bike.tscn -- --sim       numbers
##   godot --headless --path . scenes/test_bike.tscn -- --jumps     air time and landings on every venue
##   godot --path . scenes/test_bike.tscn -- --shots [--tag v1]     PNGs in previews/bike
##   godot --headless --path . scenes/test_bike.tscn -- --continuity [venue=x] [n=40] [seed=1] [rider=male|female|fallback]
##   godot --path . scenes/test_bike.tscn                            ride it

const DT := 1.0 / 120.0


## Straight, crest, sweeping right-hander, straight.
class StubTrack:
	extends Node3D
	var length := 6000.0
	var flat := false
	var bend_from := 1600.0
	var bend_to := 2400.0
	var bend_k := 1.0 / 260.0
	var _pts: Array[Vector3] = []
	var _yaw: Array[float] = []

	func build() -> void:
		_pts.clear()
		_yaw.clear()
		var p := Vector3.ZERO
		var yaw := 0.0
		for i in int(length) + 2:
			_pts.append(p)
			_yaw.append(yaw)
			yaw -= curvature(i)
			p += Vector3(-sin(yaw), 0, -cos(yaw))

	func curvature(s: float) -> float:
		return bend_k * smoothstep(bend_from, bend_from + 80.0, s) * (1.0 - smoothstep(bend_to - 80.0, bend_to, s))

	func _height(s: float) -> float:
		return 0.0 if flat else 3.2 * exp(-pow((s - 900.0) / 38.0, 2.0))

	func grade(s: float) -> float:
		return _height(s + 0.5) - _height(s - 0.5)

	func half_width(_s: float) -> float:
		return 6.0

	func shoulder(_s: float) -> float:
		return 4.0

	func sample(s: float) -> Transform3D:
		var i := clampi(int(s), 0, _pts.size() - 2)
		var f := clampf(s - i, 0.0, 1.0)
		var b := Basis(Vector3.UP, lerpf(_yaw[i], _yaw[i + 1], f)) * Basis(Vector3.RIGHT, atan(grade(s)))
		return Transform3D(b, _pts[i].lerp(_pts[i + 1], f) + Vector3.UP * _height(s))

	func strip(from: float, to: float, x0: float, x1: float, y: float, mat: Material, step := 4.0) -> void:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var s := from
		while s < to:
			var a := sample(s)
			var b := sample(minf(s + step, to))
			var q := [a * Vector3(x0, y, 0), a * Vector3(x1, y, 0), b * Vector3(x1, y, 0), b * Vector3(x0, y, 0)]
			for k in [0, 2, 1, 0, 3, 2]:
				st.set_normal(a.basis.y)
				st.set_uv(Vector2((q[k] as Vector3).x, (q[k] as Vector3).z) * 0.25)
				st.add_vertex(q[k])
			s += step
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		mi.material_override = mat
		add_child(mi)

	func dress() -> void:
		strip(-0.0, 3600.0, -6.0, 6.0, 0.0, _mat(Color(0.075, 0.075, 0.08), 0.88))
		strip(-0.0, 3600.0, 6.0, 90.0, -0.02, _mat(Color(0.23, 0.20, 0.13), 1.0))
		strip(-0.0, 3600.0, -90.0, -6.0, -0.02, _mat(Color(0.23, 0.20, 0.13), 1.0))
		strip(-0.0, 3600.0, 5.55, 5.70, 0.008, _mat(Color(0.75, 0.75, 0.72), 0.7))
		strip(-0.0, 3600.0, -5.70, -5.55, 0.008, _mat(Color(0.75, 0.75, 0.72), 0.7))
		var dash := _mat(Color(0.72, 0.58, 0.16), 0.7)
		for i in 300:
			strip(i * 12.0, i * 12.0 + 4.0, -0.07, 0.07, 0.008, dash, 2.0)
		var post := BoxMesh.new()
		post.size = Vector3(0.12, 1.0, 0.05)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = post
		mm.instance_count = 400
		for i in 400:
			mm.set_instance_transform(i, sample(i / 2 * 18.0) * Transform3D(Basis.IDENTITY, Vector3(6.9 if i % 2 else -6.9, 0.5, 0)))
		var node := MultiMeshInstance3D.new()
		node.multimesh = mm
		node.material_override = _mat(Color(0.8, 0.78, 0.72), 0.6)
		add_child(node)

	func _mat(c: Color, r: float) -> StandardMaterial3D:
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.roughness = r
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		return m


var track: StubTrack
var player: PlayerBike
var cam: ChaseCamera
var tag := "v1"
var out_dir := "res://previews/bike/"
var _live := false


func _ready() -> void:
	InputSetup.register()
	var args := OS.get_cmdline_user_args()
	if args.has("--tag"):
		tag = args[args.find("--tag") + 1]
	if args.has("--real"):
		_real_road()
		get_tree().quit()
		return
	if args.has("--jumps"):
		_jumps()
		get_tree().quit(1 if _flight_limits() > 0 else 0)
		return
	if args.has("--damage"):
		_damage()
		get_tree().quit()
		return
	if args.has("--faults"):
		_faults()
		get_tree().quit()
		return
	if args.has("--sequence"):
		_sequence(args)
		return
	if args.has("--continuity"):
		_continuity(args)
		get_tree().quit()
		return
	if args.has("--sim"):
		_simulate()
		get_tree().quit()
		return
	_world()
	if args.has("--shots"):
		await _shots()
		get_tree().quit()
		return
	_live = true
	Engine.physics_ticks_per_second = 120


func _physics_process(dt: float) -> void:
	if _live:
		player.step(dt)
		if Input.is_action_just_pressed("pause"):
			player.crash(Vector3(2, 1, 0), "test")


func _new_bike(stats: Dictionary, at := 0.0, visual := false) -> BikeBase:
	var b := BikeBase.new()
	b.make_visual = visual
	b.setup(track, stats, "")
	b.s = at
	add_child(b)
	return b


## ---- numbers ------------------------------------------------------------------------------

func _simulate() -> void:
	track = StubTrack.new()
	add_child(track)
	track.flat = true
	track.build()
	for id: String in ["ditchdog", "hairpin", "nightjar"]:
		_sim_speed(Bikes.by_id(id))
	for id: String in ["ditchdog", "nightjar"]:
		_sim_bend(Bikes.by_id(id), 1.0 / 260.0)
		_sim_bend(Bikes.by_id(id), 1.0 / 130.0)
	track.flat = false
	track.bend_k = 1.0 / 260.0
	track.build()
	for v: float in [30.0, 45.0, 60.0, 78.0]:
		_sim_jump(v)
	for v: float in [12.0, 30.0, 50.0, 78.0]:
		_sim_crash(v, false)
	_sim_crash(50.0, true)
	_sim_hits()
	_sim_offroad()
	_sim_skeleton(1.0)
	_sim_skeleton(-1.0)


func _sim_speed(st: Dictionary) -> void:
	track.bend_k = 0.0
	track.build()
	var b := _new_bike(st)
	b.throttle = 1.0
	var t := 0.0
	var t100 := -1.0
	var t160 := -1.0
	var shifts := [0]
	b.gear_changed.connect(func(_g: int) -> void: shifts[0] += 1)
	while t < 60.0:
		b.step(DT)
		if b.s > 5800.0:
			b.s = 10.0
		t += DT
		if t100 < 0.0 and b.speed >= 27.78:
			t100 = t
		if t160 < 0.0 and b.speed >= 44.44:
			t160 = t
	var top := b.speed
	b.throttle = 0.0
	b.brake = 1.0
	b.speed = 27.78
	var s0 := b.s
	while b.speed > 0.1:
		b.step(DT)
	print("SPEED %s: 0-100 %.2f s, 0-160 %.2f s, top %.1f km/h, 100-0 %.1f m, shifts %d" % [st["name"], t100, t160, top * 3.6, b.s - s0, shifts[0]])
	b.queue_free()


func _sim_bend(st: Dictionary, k: float) -> void:
	track.bend_k = k
	track.build()
	for frac: float in [0.5, 0.75, 1.0]:
		for steer: float in [0.0, 1.0]:
			var b := _new_bike(st, 1690.0)
			b.speed = float(st["top_speed"]) * frac
			var peak_slip := 0.0
			var max_lean := 0.0
			for i in 180:
				b.throttle = 1.0 if b.speed < float(st["top_speed"]) * frac else 0.0
				b.steer = steer
				b.step(DT)
				peak_slip = maxf(peak_slip, b.slip)
				max_lean = maxf(max_lean, b.lean)
			print("BEND R%d %s %3.0f km/h steer %.0f: x after 1.5 s %+.1f m, lean %.0f deg, slip %.2f" % [roundi(1.0 / k), st["id"], b.speed * 3.6, steer, b.x, rad_to_deg(max_lean), peak_slip])
			b.queue_free()


func _sim_jump(v: float) -> void:
	var b := _new_bike({"top_speed": 80.0}, 820.0)
	b.speed = v
	b.throttle = 0.6
	var impact := [0.0]
	b.landed.connect(func(i: float) -> void: impact[0] = i)
	var air := 0.0
	var peak := 0.0
	var s0 := 0.0
	var dist := 0.0
	for i in 600:
		b.step(DT)
		if b.state == BikeBase.State.AIRBORNE:
			if air == 0.0:
				s0 = b.s
			air += DT
			peak = maxf(peak, b.h)
			dist = b.s - s0
	print("JUMP at %.0f km/h: air %.2f s, height %.2f m, distance %.0f m, impact %.1f, wobble left %.2f, state %d" % [v * 3.6, air, peak, dist, impact[0], b.wobble, b.state])
	b.queue_free()


func _sim_crash(v: float, hold: bool) -> void:
	var b := _new_bike({"top_speed": 80.0}, 100.0)
	b.speed = v
	b.auto_remount = not hold
	b.crash(Vector3(2, 1, 0), "test")
	var clock := [0.0]
	var marks := {}
	var gap := 0.0
	var slide := 0.0
	b.state_changed.connect(func(n: int) -> void: marks[n] = clock[0])
	b.state = BikeBase.State.CRASHED
	while b.state != BikeBase.State.RIDING and clock[0] < 15.0:
		if hold:
			b.throttle = 1.0 if b.down_time > 3.0 else 0.0
			b.steer = 1.0          # running off to the side, never reaches the bike
		b.step(DT)
		clock[0] += DT
		if b.state == BikeBase.State.CRASHED:
			gap = absf(b.s - b.rider_s)
			slide = b.rider_s - 100.0
	print("CRASH at %.0f km/h%s: slide %.1f m, gap %.1f m, on foot %.2f s, remount %.2f s, riding %.2f s, protected %s, bike %.0f" % [v * 3.6, " (hold to respawn)" if hold else "", slide, gap,
		marks.get(BikeBase.State.ON_FOOT, -1.0), marks.get(BikeBase.State.REMOUNTING, -1.0), clock[0], b.protected, b.bike_health])
	b.queue_free()


func _sim_hits() -> void:
	var b := _new_bike({}, 100.0)
	b.speed = 40.0
	b.throttle = 1.0
	var x0 := b.x
	b.hit(6.0, 3.0, null, "kick")
	var w := b.wobble
	for i in 120:
		b.step(DT)
	print("HIT kick +3 m/s: moved %.2f m in 1 s, wobble %.2f, health %.0f" % [b.x - x0, w, b.health])
	var n := 0
	while b.is_riding():
		b.hit(16.0, 1.5, null, "pipe")
		n += 1
	print("HIT pipe: %d more hits to knock off, cause %s" % [n, b.crash_cause])
	b.queue_free()
	for c: Array in [[BikeBase.new(), 60.0, 10.0], [PlayerBike.new(), 160.0, 40.0], [Rival.new(), 60.0, 10.0], [Rival.new(), 160.0, 40.0]]:
		var r: BikeBase = c[0]
		r.make_visual = false
		add_child(r)
		r.setup(b.track, {}, "Test", 100.0)
		r.speed = c[1] / 3.6
		r.crash(Vector3(2.0, 1.0, 0.0), "obstacle")
		var lost := 100.0 - r.health
		var t := 0.0
		var jump := 0.0
		r.auto_remount = true
		while r.state != BikeBase.State.RIDING and t < 15.0:
			var was := r.health
			r.step(DT)
			jump = maxf(jump, absf(r.health - was))
			t += DT
		_verdict(absf(lost - c[2]) < 0.5 and r.health >= 60.0 and jump < 1.0, "fall at %.0f km/h costs %s %.1f health, %.0f when riding again" % [c[1], r.get_script().get_global_name(), lost, r.health])
		r.queue_free()


func _sim_offroad() -> void:
	var b := _new_bike({}, 100.0)
	b.speed = 50.0
	b.throttle = 1.0
	b.x = 9.0
	var t := 0.0
	while b.speed > 52.8 * 0.5 and t < 10.0:
		b.step(DT)
		b.x = 9.0
		t += DT
	for i in 600:
		b.step(DT)
		b.x = 9.0
	print("OFFROAD: 180 km/h to half top speed in %.1f s, settles at %.0f%% of top speed" % [t, b.speed / 52.8 * 100.0])
	b.queue_free()


## Rides every venue on the real road with a simple autopilot.
func _real_road() -> void:
	for venue: Dictionary in Venues.all():
		var road := RoadTrack.new()
		add_child(road)
		road.build(venue, 3000.0, 7)
		var b := BikeBase.new()
		b.make_visual = false
		b.setup(road, Bikes.by_id("hairpin"), "", 5.0, 2.0)
		add_child(b)
		var jumps := [0, 0.0]
		var air := 0.0
		b.landed.connect(func(i: float) -> void:
			jumps[0] += 1
			jumps[1] = maxf(jumps[1], i))
		var t := 0.0
		var top := 0.0
		var off := 0.0
		var slid := 0.0
		var bad := false
		while b.s < 2950.0 and t < 200.0:
			var k: float = road.curvature(b.s + b.speed * 0.6)
			b.steer = clampf((2.0 - b.x) * 0.35 - b.lateral_v * 0.08 + k * b.speed * b.speed * 0.028, -1.0, 1.0)
			b.throttle = 1.0
			b.step(DT)
			t += DT
			top = maxf(top, b.speed)
			air = maxf(air, b.air_time)
			off += DT if b.off_road > 0.1 else 0.0
			slid += DT if b.slip > 0.2 else 0.0
			bad = bad or not b.global_position.is_finite() or b.global_position.distance_to(road.sample(b.s).origin) > 25.0
		print("ROAD %s: 3 km in %.0f s, average %.0f km/h, top %.0f, jumps %d, longest air %.2f s, hardest landing %.1f, off road %.1f s, sliding %.1f s, bad positions %s" % [venue.get("id"), t, 2.95 / t * 3600.0, top * 3.6, jumps[0], air, jumps[1], off, slid, bad])
		b.free()
		road.free()


## Every crest of the tier 1 roads at three speeds. "attitude" is the pitch to the road at touchdown
## (+ = rear tyre first); "blips" are flights shorter than 0.1 s.
func _jumps() -> void:
	for venue: Dictionary in Venues.all():
		var road := RoadTrack.new()
		road.create_atmosphere = false
		add_child(road)
		road.build(venue, Venues.length_for_tier(0), Venues.seed_for(venue["id"], 0))
		for ride: Array in [["ditchdog", 42.0], ["hairpin", 54.0], ["nightjar", 68.0]]:
			var b := BikeBase.new()
			b.make_visual = false
			b.setup(road, Bikes.by_id(ride[0]), "", 5.0, 2.0)
			add_child(b)
			var airs: Array[float] = []
			var tops: Array[float] = []
			var falls: Array[float] = []
			var m := {"lo": 9.0, "hi": -9.0, "top": 0.0}
			b.landed.connect(func(f: float) -> void:
				airs.append(b.air_time)
				tops.append(m["top"])
				falls.append(f)
				m["lo"] = minf(m["lo"], b.pitch)
				m["hi"] = maxf(m["hi"], b.pitch)
				m["top"] = 0.0)
			var t := 0.0
			var off := 0.0
			while b.s < road.length and t < 400.0:
				var k: float = road.curvature(b.s + b.speed * 0.6)
				b.steer = clampf((2.0 - b.x) * 0.35 - b.lateral_v * 0.08 + k * b.speed * b.speed * 0.028, -1.0, 1.0)
				b.throttle = 1.0 if b.speed < float(ride[1]) else 0.3
				b.step(DT)
				t += DT
				m["top"] = maxf(m["top"], b.h)
				off += DT if b.off_road > 0.1 else 0.0
			for a: Array in [airs, tops, falls]:
				a.sort()
			var n := airs.size()
			var head := "JUMPS %s %s %.0f km/h: %d on %d crests" % [venue["id"], ride[0], float(ride[1]) * 3.6, n, road.crests.size()]
			if n > 0:
				var blips := airs.filter(func(a: float) -> bool: return a < 0.1).size()
				head += " (%d blips), air %.2f max %.2f s, height %.2f max %.2f m, landing %.1f max %.1f m/s, attitude %+.2f..%+.2f" % [
					blips, airs[n / 2], airs[-1], tops[n / 2], tops[-1], falls[n / 2], falls[-1], m["lo"], m["hi"]]
			print(head, ", off road %.1f s" % off)
			b.free()
		road.free()


## The limits every road has to keep, on every venue and tier: up to 162 km/h the wheels leave the road for less
## than 0.35 s and 0.3 m; at 295 km/h at most two crests go past 0.6 s or 0.8 m; nothing ever past 0.8 s or 1.2 m,
## up to 360 km/h, also on the verge and after being hit, slowed or knocked off in the air. Returns the failures.
func _flight_limits() -> int:
	var fails: Array[String] = []
	var dice := RandomNumberGenerator.new()
	dice.seed = 5
	for venue: Dictionary in Venues.all():
		for tier in 3:
			var road := RoadTrack.new()
			add_child(road)
			road.venue = venue
			road.length = Venues.length_for_tier(tier)
			road.track_seed = Venues.seed_for(venue["id"], tier)
			road._sh = float(venue["shoulder"])
			road._build_centre_line()
			var name_ := "%s tier %d" % [venue["id"], tier + 1]
			var steep := 0.0
			var hops := 0
			var low := INF
			var high := -INF
			for i in range(0, int(road.length), 5):
				steep = maxf(steep, absf(road.grade(i)))
				var y := road.sample(i).origin.y
				low = minf(low, y)
				high = maxf(high, y)
			if steep > 0.101 or steep < 0.05:
				fails.append("%s: steepest grade %.1f%%" % [name_, steep * 100.0])
			var rises: Array[float] = []       # how high each crest stands over the road 100 m before and after it
			for c in road.crests:
				rises.append(road.sample(c).origin.y - 0.5 * (road.sample(c - 100.0).origin.y + road.sample(c + 100.0).origin.y))
			rises.sort()
			var line := "LIMITS %s: %d crests standing %.1f to %.1f m, height range %.0f m, steepest %.1f%%;" % [name_, road.crests.size(), rises[0], rises[-1], high - low, steep * 100.0]
			for v: float in [45.0, 56.0, 68.0, 82.0, 100.0]:
				var f := _fly_road(road, v, 0.0, null, road.length + 300.0)
				line += " %.0f km/h %d x, typical %.2f s %.2f m, most %.2f s %.2f m, landing %.1f;" % [v * 3.6, f["n"], f["air"], f["high"], f["air_max"], f["high_max"], f["fall"]]
				hops += f["hops"] if v <= 82.0 else 0
				if f["hops"] > 0:
					line += " (%d hops)" % f["hops"]
				if f["air_max"] > (0.35 if v <= 45.0 else 0.8) or f["high_max"] > (0.3 if v <= 45.0 else 1.2) or (v == 82.0 and f["big"] > 2):
					fails.append("%s at %.0f km/h: %.2f s, %.2f m, %d big ones" % [name_, v * 3.6, f["air_max"], f["high_max"], f["big"]])
			for v in range(35, 101, 5):      # the speeds in between
				var w := road.longest_flight(0.0, road.length + 300.0, v)
				if w.x > (0.35 if v <= 45 else 0.8) or w.y > (0.3 if v <= 45 else 1.2):
					fails.append("%s at %d km/h: %.2f s, %.2f m" % [name_, v * 3.6, w.x, w.y])
			var edge: float = road.half_width(0.0) + road.shoulder(0.0)
			var rough := _fly_road(road, 80.0, edge, dice, road.length)
			line += " hit, slowed and on the verge: most %.2f s %.2f m, bike of a fallen rider %.2f m" % [rough["air_max"], rough["high_max"], rough["wreck"]]
			if rough["air_max"] > 0.8 or rough["high_max"] > 1.2 or rough["wreck"] > 1.2:
				fails.append("%s after hits: %.2f s, %.2f m, wreck %.2f m" % [name_, rough["air_max"], rough["high_max"], rough["wreck"]])
			if hops > 0:
				fails.append("%s: %d hops" % [name_, hops])
			print(line)
			road.free()
	for f in fails:
		print("FAIL ", f)
	print("JUMP LIMITS ", "OK" if fails.is_empty() else "BROKEN: %d" % fails.size())
	return fails.size()


## Rides to `to_s` at a fixed speed. With dice: weaves over the verge, is hit on the ground and in the air, loses
## speed at once, and now and then is knocked off while flying.
func _fly_road(road: RoadTrack, v: float, edge: float, dice: RandomNumberGenerator, to_s: float) -> Dictionary:
	var b := BikeBase.new()
	b.make_visual = false
	b.setup(road, Bikes.by_id("nightjar"), "", 5.0, 0.0)
	add_child(b)
	var out := {"n": 0, "air": 0.0, "high": 0.0, "air_max": 0.0, "high_max": 0.0, "fall": 0.0, "big": 0, "hops": 0, "wreck": 0.0}
	var airs: Array[float] = []
	var tops: Array[float] = []
	var m := {"top": 0.0, "at": -1000.0}
	b.landed.connect(func(f: float) -> void:
		airs.append(b.air_time)
		tops.append(m["top"])
		out["fall"] = maxf(out["fall"], f)
		out["big"] += 1 if b.air_time > 0.6 or m["top"] > 0.8 else 0
		out["hops"] += 1 if b.air_time < 0.05 or b.s - m["at"] < v * 0.8 else 0
		m["at"] = b.s
		m["top"] = 0.0)
	b.speed = v
	var spare := 2.0
	while b.s < to_s:
		b.throttle = 1.0
		b.health = 100.0
		b.bike_health = 100.0
		b.steer = clampf((edge * sin(b.s * 0.01) * 1.2 - b.x) * 0.4 - b.lateral_v * 0.1, -1.0, 1.0)
		if dice == null:
			b.speed = v
		else:
			b.speed = maxf(b.speed, minf(b.speed + 0.3, v))
			spare -= DT * (6.0 if b.h > 0.0 else 1.0)
			if spare < 0.0:
				spare = dice.randf_range(0.5, 3.0)
				b.invuln = 0.0
				b.hit(5.0, dice.randf_range(-5.0, 5.0), null, "kick")
				if dice.randf() < 0.4:
					b.speed *= dice.randf_range(0.4, 0.95)
				elif dice.randf() < 0.25 and b.h > 0.0:
					b.crash(Vector3(2.0, 2.0, 0.0), "test")
					while b.state == BikeBase.State.CRASHED and b.state_time < 6.0:
						b.step(DT)
						out["wreck"] = maxf(out["wreck"], b.h)
					b._set_state(BikeBase.State.RIDING)
					b.h = 0.0
					b.speed = v
					b.bike_spin = 0.0
					m["at"] = -1000.0
					m["top"] = 0.0
		b.step(DT)
		m["top"] = maxf(m["top"], b.h)
	if not airs.is_empty():
		out["n"] = airs.size()
		airs.sort()
		tops.sort()
		out["air"] = airs[airs.size() / 2]
		out["high"] = tops[tops.size() / 2]
		out["air_max"] = airs[-1]
		out["high_max"] = tops[-1]
	b.free()
	return out


## Binds a made-up T-pose skeleton facing -Z (face 1) or +Z (face -1) and checks where the
## hands and feet land. Also times the per-frame animation.
func _sim_skeleton(face: float) -> void:
	var b := _new_bike(Bikes.by_id("hairpin"), 100.0, true)
	b.speed = 30.0
	b.throttle = 0.5
	var t0 := Time.get_ticks_usec()
	for i in 240:
		b.step(DT)
	var t1 := Time.get_ticks_usec()
	for i in 240:
		b.visual.animate(DT)
	var t2 := Time.get_ticks_usec()
	var root := Node3D.new()
	var sk := Skeleton3D.new()
	root.add_child(sk)
	var add := func(n: String, parent: String, at: Vector3) -> void:
		var id := sk.add_bone(n)
		var from := Vector3.ZERO
		if parent != "":
			var p := sk.find_bone(parent)
			sk.set_bone_parent(id, p)
			from = sk.get_bone_global_rest(p).origin
		var to := at * Vector3(face, 1, face)
		var pb := sk.get_bone_global_rest(sk.find_bone(parent)).basis if parent != "" else Basis.IDENTITY
		var own := Basis.from_euler(Vector3(0.3, 0.5, -0.4) * float(id % 3))   # awkward bone rolls on purpose
		sk.set_bone_rest(id, Transform3D(pb.inverse() * own, pb.inverse() * (to - from)))
	add.call("Hips", "", Vector3(0, 0.95, 0))
	add.call("Spine", "Hips", Vector3(0, 1.08, 0))
	add.call("Spine1", "Spine", Vector3(0, 1.25, 0))
	add.call("Neck", "Spine1", Vector3(0, 1.48, 0))
	add.call("Head", "Neck", Vector3(0, 1.56, 0))
	for side: String in ["Left", "Right"]:
		var q := -1.0 if side == "Left" else 1.0
		add.call(side + "Arm", "Spine1", Vector3(q * 0.18, 1.42, 0))
		add.call(side + "ForeArm", side + "Arm", Vector3(q * 0.47, 1.42, 0))
		add.call(side + "Hand", side + "ForeArm", Vector3(q * 0.73, 1.42, 0))
		add.call(side + "UpLeg", "Hips", Vector3(q * 0.10, 0.92, 0))
		add.call(side + "Leg", side + "UpLeg", Vector3(q * 0.10, 0.50, -0.01))
		add.call(side + "Foot", side + "Leg", Vector3(q * 0.10, 0.09, 0))
	sk.reset_bone_poses()
	var v := b.visual
	v.rider_root.add_child(root)
	var ok := v._bind_skeleton(root)
	v.using_glb_rider = ok
	for i in 120:
		v.animate(DT)
	var err := 0.0
	var spots := {"LeftHand": v._pose.hand[0], "RightHand": v._pose.hand[1], "LeftFoot": v._pose.foot[0], "RightFoot": v._pose.foot[1]}
	for n: String in spots:
		var at := v.rider_root.global_transform.affine_inverse() * (sk.global_transform * sk.get_bone_global_pose(sk.find_bone(n)).origin)
		err = maxf(err, at.distance_to(spots[n]))
	print("SKELETON facing %+.0f: bound %s, worst hand/foot error %.3f m; step %.0f us, animate %.0f us per bike" % [face, ok, err, (t1 - t0) / 240.0, (t2 - t1) / 240.0])
	b.queue_free()


## Checks for the faults found in review. Prints OK or FAULT for each.
func _faults() -> void:
	track = StubTrack.new()
	add_child(track)
	track.flat = true
	track.bend_k = 0.0
	track.build()
	_fault_run_back()
	for from: int in [BikeBase.State.CRASHED, BikeBase.State.ON_FOOT, BikeBase.State.REMOUNTING]:
		_fault_bust(from)
	_fault_wreck()
	_fault_lights()


func _verdict(ok: bool, what: String) -> void:
	print("%s %s" % ["OK   " if ok else "FAULT", what])


## Throttle only, with the bike at every sideways and lengthwise offset.
func _fault_run_back() -> void:
	var worst := 0.0
	var stuck := 0
	var n := 0
	for steer: float in [0.0, 1.0]:
		for dx: float in [-6.0, -3.0, -2.0, -1.5, 0.0, 1.5, 2.0, 3.0, 6.0]:
			for ds: float in [-10.0, -3.0, -1.0, 0.0, 1.0, 3.0, 10.0]:
				var p := PlayerBike.new()
				p.make_visual = false
				p.setup(track, {}, "", 200.0, dx)
				add_child(p)
				p.speed = 20.0
				p.crash(Vector3.ZERO, "test")
				p.s = 200.0
				p.x = dx
				p.speed = 0.0
				p.rider_s = 200.0 - ds
				p.rider_x = 0.0
				p.rider_h = 0.0
				p.rider_speed = 0.0
				p._set_state(BikeBase.State.ON_FOOT)
				Input.action_press("throttle", 1.0)
				if steer > 0.0:
					Input.action_press("right", 1.0)
				var t := 0.0
				while p.state == BikeBase.State.ON_FOOT and t < 12.0:
					p.step(DT)
					t += DT
				Input.action_release("throttle")
				Input.action_release("right")
				n += 1
				if p.state == BikeBase.State.ON_FOOT:
					stuck += 1
				elif steer == 0.0:
					worst = maxf(worst, t)
				p.free()
	_verdict(stuck == 0, "run back: %d of %d starts never remount; throttle only: slowest %.1f s" % [stuck, n, worst])


func _fault_bust(from: int) -> void:
	var p := PlayerBike.new()
	p.input_enabled = false
	p.setup(track, Bikes.by_id("hairpin"), "", 300.0, 1.0)
	add_child(p)
	var c := ChaseCamera.new()
	c.auto_step = false
	add_child(c)
	c.follow(p)
	p.speed = 40.0
	p.crash(Vector3(2, 1, 0), "test")
	var guard := 0
	while guard < 2400 and (p.state != from or (from == BikeBase.State.REMOUNTING and p.remount01() < 0.5)):
		p.step(DT)
		p.visual.animate(DT)
		c.step(DT)
		guard += 1
	for i in 40 if from == BikeBase.State.CRASHED else 0:
		p.step(DT)
		p.visual.animate(DT)
		c.step(DT)
	p.bust()
	var last := p.visual.rider_root.global_position
	var jump := 0.0
	for i in 360:
		p.step(DT)
		p.visual.animate(DT)
		c.step(DT)
		var now := p.visual.rider_root.global_position
		jump = maxf(jump, now.distance_to(last))
		last = now
	var from_bike := p.visual.rider_root.global_position.distance_to(p.global_position)
	var seat := (p.visual._sprung.global_basis.y).dot(Vector3.UP)
	var upright := p.visual.rider_root.global_basis.y.dot(Vector3.UP)
	var ok := from_bike > 0.7 and seat < 0.4 and upright > 0.98 and jump < 0.35 \
		and c.global_position.distance_to(p.rider_position()) < 8.0 and p.state == BikeBase.State.BUSTED
	_verdict(ok, "bust while %s: after 3 s rider %.1f m from bike, bike uprightness %.2f, rider uprightness %.2f, biggest step %.2f m, camera %.1f m from rider" % [
		BikeBase.State.keys()[from], from_bike, seat, upright, jump, c.global_position.distance_to(p.rider_position())])
	c.free()
	p.free()


## A wrecked rival. Checks the state that Traffic uses to ignore a bike.
func _fault_wreck() -> void:
	for x0: float in [-4.4, 0.5, 4.4]:
		var b := _new_bike(Bikes.by_id("ditchdog"), 600.0)
		b.x = x0
		b.speed = 35.0
		b.bike_health = 3.0
		b.crash(Vector3(1, 1, 0), "test")
		var t := 0.0
		var settled := -1.0
		var turned := 0.0
		var travelled := 0.0
		while t < 50.0:
			var h0 := b.rider_heading
			var at := Vector2(b.rider_s, b.rider_x)
			b.step(DT)
			t += DT
			if b.state == BikeBase.State.FINISHED and settled < 0.0:
				settled = t
			if t > 30.0:
				turned += absf(angle_difference(h0, b.rider_heading))
				travelled += at.distance_to(Vector2(b.rider_s, b.rider_x))
		var blocks := b.state != BikeBase.State.FINISHED      # the test Traffic itself uses
		_verdict(not blocks and turned < 0.01 and travelled < 0.01 and absf(b.x) > 6.0 and not b.can_be_hit(),
			"wreck at x %+.1f: retired after %.1f s, bike x %+.1f, rider moved %.2f m and turned %.2f rad in the last 20 s, traffic stops for it: %s" % [x0, settled, b.x, travelled, turned, blocks])
		b.queue_free()


class NightTrack:
	extends StubTrack
	var venue: Dictionary = {}


func _fault_lights() -> void:
	for id: String in ["ironside", "gullcoast"]:
		var road := NightTrack.new()
		road.flat = true
		road.venue = Venues.get_venue(id)
		add_child(road)
		road.build()
		var b := BikeBase.new()
		add_child(b)                    # same order as Race: tree first, then setup
		b.setup(road, Bikes.by_id("hairpin"), "", 50.0, 1.0)
		var lit := 0
		for l in b.visual.find_children("*", "SpotLight3D", true, false):
			lit += 1 if (l as SpotLight3D).visible and not l.is_queued_for_deletion() else 0
		var want := 1 if Graphics.is_night(road.venue) else 0
		_verdict(lit == want, "headlight at %s: %d lit, %d expected" % [id, lit, want])
		b.free()
		road.free()


## ---- damage -------------------------------------------------------------------------------

## Crashes each body style softly and hard, then checks pieces, grips, wheels, flag mount and repair.
func _damage() -> void:
	var road := RoadTrack.new()
	road.create_atmosphere = false
	add_child(road)
	road.build(Venues.get_venue("saltpan"), 3000.0, 7)
	seed(5)
	for id: String in ["ditchdog", "plainsman", "mudlark", "hairpin", "fallback"]:
		if id == "fallback":
			BikeVisual._scenes[BikeVisual.BIKE_DIR] = []
		var t0 := Time.get_ticks_msec()
		var b := BikeBase.new()
		b.auto_remount = true
		add_child(b)
		b.setup(road, Bikes.by_id("ditchdog" if id == "fallback" else id), "Hollis Crane", 400.0, 2.0)
		b.visual.set_process(false)
		var d: BikeDamage = b.visual.damage
		var built := Time.get_ticks_msec() - t0
		var found := {}
		for e: Array in d._shells:
			if BikeDamage._cuts.has(e[1]):
				for p: String in BikeDamage._cuts[e[1]]["parts"]:
					found[p] = int(found.get(p, 0)) + 1
		print("%s: built in %d ms, %d pieces; levels per piece %s" % [id, built, found.size(), found])
		_verdict(found.size() == d._pieces.size(), "%s: every listed piece found (%d of %d)" % [id, found.size(), d._pieces.size()])
		b.visual.animate(DT)
		var tyre0 := _tyre_low(b)
		for v: float in [9.0, 24.0, 45.0]:
			b.bike_health = 90.0
			b.speed = v
			b.crash(Vector3(2.0, 1.0, 0.0), "traffic" if v > 40.0 else "bike")
			var worst_step := 0.0
			for i in int(16.0 / DT):
				b.step(DT)
				var u := Time.get_ticks_usec()
				b.visual.animate(DT)
				worst_step = maxf(worst_step, (Time.get_ticks_usec() - u) / 1000.0)
				if is_instance_valid(LooseParts._self):
					LooseParts._self._physics_process(DT)
				if b.state == BikeBase.State.RIDING:
					break
			b.speed = 20.0
			for i in 200:
				b.step(DT)
				b.visual.animate(DT)
			var off := 0.0
			var grips: Array[Vector3] = b.visual._grips()
			for i in 2:
				off = maxf(off, b.visual._last_root.affine_inverse().basis.get_scale().x * (b.visual._last_root * b.visual._pose.hand[i]).distance_to(grips[i]))
			print("  %2.0f m/s: wear %s, bars %.1f deg, lamp broken %s, off: %s, hand to grip %.3f m, tyre height %.4f m (new %.4f), slowest frame %.1f ms" % [v, d.wear.snappedf(0.01),
				rad_to_deg(d.twist.get_euler().y), d.lamp_broken, d.gone.keys(), off, _tyre_low(b), tyre0, worst_step])
			_verdict(absf(_tyre_low(b) - tyre0) < 0.02 and b.state == BikeBase.State.RIDING, "%s at %.0f m/s: rides on, tyre on the road" % [id, v])
		var low := 0.0
		var pieces := 0
		if is_instance_valid(LooseParts._self):
			for p in LooseParts._self._pieces:
				if p.age < LooseParts.KEEP:
					pieces += 1
					low = maxf(low, absf(p.h - LooseParts._self._ground(p)))
		_verdict(low < 0.02, "%s: %d pieces on the road, furthest from the surface %.3f m" % [id, pieces, low])
		_verdict(b.visual.find_child("FlagMount", true, false) != null, "%s: flag mount still there" % id)
		b.bike_health = 100.0
		b.visual.animate(DT)
		var same := d.wear == Vector4.ZERO and d.gone.is_empty() and d.twist == Basis.IDENTITY and not d.lamp_broken
		for e: Array in d._shells:
			same = same and (e[0] as MeshInstance3D).mesh == e[1] and (e[0] as MeshInstance3D).material_overlay == null
		_verdict(same, "%s: like new after the repair" % id)
		b.free()


func _tyre_low(b: BikeBase) -> float:
	var hub: Vector3 = (b.visual._node["WheelF"] as Node3D).global_position
	var f: Transform3D = b.track.sample(b.track.nearest_s(hub))
	return (hub - f.origin).dot(f.basis.y)


## ---- continuity ---------------------------------------------------------------------------

## Random crashes on the real roads. In every 120 Hz step nothing may move further than its speed
## allows plus 3 cm, and he must always get back on.
func _continuity(args: PackedStringArray) -> void:
	var opt := {"venue": "", "n": "40", "seed": "1", "rider": "male", "verbose": "0"}
	for a in args:
		if a.contains("="):
			opt[a.get_slice("=", 0)] = a.get_slice("=", 1)
	if opt["rider"] == "fallback":
		BikeVisual._scenes[BikeVisual.RIDER_DIR] = []
	var worst := {}          # what -> [value, text]
	var bad := {}
	var total := 0
	var times: Array[float] = []
	var gaps: Array[float] = []
	for venue: Dictionary in Venues.all():
		if opt["venue"] != "" and venue.get("id") != opt["venue"]:
			continue
		var road := RoadTrack.new()
		road.create_atmosphere = false
		add_child(road)
		road.build(venue, 3000.0, 7)
		var rng := RandomNumberGenerator.new()
		rng.seed = int(opt["seed"])
		for i in int(opt["n"]):
			total += 1
			var r := _one_crash(road, rng, opt["rider"], i)
			for k: String in r["worst"]:
				if not worst.has(k) or r["worst"][k] > worst[k][0]:
					worst[k] = [r["worst"][k], "%s #%d %s, %s" % [venue.get("id"), i, r["what"], r["when"].get(k, "")]]
			for k: String in r["bad"]:
				bad[k] = int(bad.get(k, 0)) + 1
				if opt["verbose"] == "1":
					print("  fails %s: %s #%d %s, %s = %.3f %s" % [k, venue.get("id"), i, r["what"], k, r["worst"].get(k, -1.0), r["when"].get(k, "")])
			if r["back"] > 0.0:
				times.append(r["back"])
			gaps.append(r["gap"])
		road.free()
	times.sort()
	gaps.sort()
	for k: String in worst:
		print("%s %s: worst %.3f, limit %.3f, %d of %d crashes over it. Worst case %s" % ["FAULT" if bad.has(k) else "OK   ", k, worst[k][0], LIMITS[k], int(bad.get(k, 0)), total, worst[k][1]])
	print("%s back on the bike: %d of %d" % ["OK   " if times.size() == total else "FAULT", times.size(), total])
	if not times.is_empty():
		print("CONTINUITY %s rider, %d crashes: from rest to riding median %.1f s, slowest %.1f s; bike rests median %.1f m from the rider" % [opt["rider"], total, times[times.size() / 2], times[-1], gaps[gaps.size() / 2]])


## Metres and degrees. "extra" is what a step covers beyond speed * dt.
const LIMITS := {"rider extra m": 0.03, "bike extra m": 0.03, "body extra m": 0.03, "camera extra m": 0.03, "camera deg/s": 200.0,
	"joint deg/s": 1500.0, "rest apart m": 10.0, "foot off m": 0.03, "foot slide m": 0.03, "hand off m": 0.03, "seconds to riding": 12.0, "off the saddle m": 0.45}


func _one_crash(road: RoadTrack, rng: RandomNumberGenerator, rider: String, i: int) -> Dictionary:
	var mode: String = ["auto", "throttle", "nothing", "steering"][rng.randi() % 4]
	# Not PlayerBike, which would read the keyboard instead of the inputs set below.
	var b := BikeBase.new()
	b.auto_remount = mode == "auto"
	var id: String = ["ditchdog", "plainsman", "mudlark", "hairpin"][i % 4]
	var limit: float = road.half_width(0.0) + road.shoulder(0.0)
	var v := rng.randf_range(6.0, 75.0)
	b.setup(road, Bikes.by_id(id), {"male": "Hollis Crane", "female": "Juno Rask"}.get(rider, ""), rng.randf_range(60.0, 2900.0), rng.randf_range(-limit, limit))
	add_child(b)
	b.visual.set_process(false)
	b.speed = v
	var c := ChaseCamera.new()
	c.auto_step = false
	c.shake_scale = 0.0
	add_child(c)
	c.follow(b)
	var worst := {}
	var when := {}
	var note := func(k: String, value: float, at: String) -> void:
		if value > float(worst.get(k, -1.0)):
			worst[k] = value
			when[k] = at
	for n in 60:
		b.throttle = 0.6
		b.integrate(DT, 0.6, 0.0, 0.0)
		b.place()
		b.visual.animate(DT)
		c.step(DT)
		if b.visual._anchor.has("Seat"):      # also over jumps: he never comes away from his bike
			note.call("off the saddle m", _bone(b, "pelvis").distance_to((b.visual._anchor["Seat"] as Node3D).global_position), "%.2f s before the crash" % ((60 - n) * DT))
	b._set_state(BikeBase.State.RIDING if b.h <= 0.0 else BikeBase.State.AIRBORNE)
	b.invuln = 0.0
	b.bike_health = 100.0
	var kind := rng.randi() % 4
	var side := 1.0 if rng.randf() < 0.5 else -1.0
	var before := b.speed
	var was := _joints(b)
	var last := {"rider": b.rider_position(), "bike": b.global_position, "cam": c.global_position, "camq": c.global_basis.get_rotation_quaternion(), "camstep": Vector3.ZERO, "pelvis": _bone(b, "pelvis"), "ball": [null, null]}
	var pre_cam := Vector3.INF
	b.crash([Vector3(rng.randf_range(-6, 6), rng.randf_range(0, 3), 0), Vector3(side * 2.5, 2.0 + v * 0.05, v * 0.4),
		Vector3(side * 2.0, 2.5, v * 0.4), Vector3(side * 3.0, 1.5, 0.0)][kind], "test")
	if kind == 1:                       # stopped by a vehicle, as CrashSystem does it
		b.speed = rng.randf_range(0.0, 6.0)
		b.lateral_v = side * 5.0
	elif kind == 2:                     # against something solid
		b.speed *= 0.25
	var what := "%s, %.0f km/h, %s, s %.0f x %+.1f, %s" % [["knocked off", "into a vehicle", "into an obstacle", "sideways"][kind], before * 3.6, id, b.s, b.x, mode]
	var t := 0.0
	var rest := -1.0
	var back := -1.0
	var gap := 0.0
	var after := 0.0
	var steer_to := side
	while t < 30.0 and after < 1.2:
		b.throttle = 0.0
		b.brake = 0.0
		b.steer = 0.0
		if b.state == BikeBase.State.RIDING:
			b.throttle = 0.7
			after += DT
		elif mode == "throttle":
			b.throttle = 1.0
		elif mode == "steering":
			b.throttle = 1.0
			b.steer = steer_to if fmod(t, 5.0) < 3.0 else 0.0
		var fall := Vector2(absf(b._rider_vh) if b.rider_h > 0.0 else 0.0, absf(b.vh) if b.h > 0.0 else 0.0)   # coming down from a jump
		b.step(DT)
		b.visual.animate(DT)
		c.step(DT)
		t += DT
		var at := "%.2f s %s" % [t, BikeBase.State.keys()[b.state]]
		if b.state == BikeBase.State.REMOUNTING:
			at += " +%.2f" % b.remount_time()
		elif b.state == BikeBase.State.CRASHED:
			at += " slide %.2f up %.2f" % [b.slide01(), b.get_up01()]
		# Whoever is on foot, sliding or riding: distance covered beyond his own speed.
		var pace: float = b.speed if b.is_riding() else b.rider_speed
		var walk := 2.2 if b.state == BikeBase.State.REMOUNTING else 0.0
		var pos := b.rider_position()
		note.call("rider extra m", (pos - last["rider"]).length() - Vector3(pace, maxf(7.0, fall.x) if b.rider_h > 0.0 or fall.x > 7.0 else 0.0, 6.0 if b.state == BikeBase.State.CRASHED or b.is_riding() else walk).length() * DT, at)
		note.call("bike extra m", (b.global_position - last["bike"]).length() - Vector3(b.speed, maxf(fall.y, absf(b.vh)), 6.0 if b.speed > 0.0 else 0.0).length() * DT, at)
		var pelvis := _bone(b, "pelvis")
		note.call("body extra m", ((pelvis - last["pelvis"]) - (pos - last["rider"])).length() - 3.0 * DT, at)
		var stepped: Vector3 = c.global_position - last["cam"]
		if t > DT * 1.5:
			note.call("camera extra m", stepped.length() - maxf((last["camstep"] as Vector3).length(), (pos - last["rider"]).length()), at)
		last["camstep"] = stepped
		var cq := c.global_basis.get_rotation_quaternion()
		note.call("camera deg/s", rad_to_deg(cq.angle_to(last["camq"])) / DT, at)
		var now := _joints(b)
		for k: String in now:
			note.call("joint deg/s", rad_to_deg((now[k] as Vector3).angle_to(was[k])) / DT, "%s %s mix %.2f land %d" % [at, k, b.visual._mix, b.land_kind])
		was = now
		if rest < 0.0 and b.slide01() >= 1.0 and b.speed <= 0.0 and b.rider_speed <= 0.0:
			rest = t
			gap = Vector2(b.s - b.rider_s, b.x - b.rider_x).length()
			note.call("rest apart m", gap, at)
		# Hands and feet, read back from the drawn skeleton.
		var vis := b.visual
		if vis._body != null and vis._mix <= 0.0 and b.state in [BikeBase.State.ON_FOOT, BikeBase.State.REMOUNTING]:
			for j in 2:
				var foot := _bone(b, "foot%d" % j)
				var planted: bool = not vis._off.gait.air[j] and (b.state == BikeBase.State.ON_FOOT or b.remount_time() < 1.6)
				if planted:
					note.call("foot off m", foot.distance_to(vis._last_root * vis._body.foot[j]), at)
					var ball: Vector3 = vis._last_root * (vis._last_root.affine_inverse() * foot + Basis(vis._body.fb[j]) * vis._off.BALL)
					if last["ball"][j] == null:
						last["ball"][j] = ball
					note.call("foot slide m", ball.distance_to(last["ball"][j]), at)
				else:
					last["ball"][j] = null
			if b.state == BikeBase.State.REMOUNTING and b.remount_time() > 0.52 and b.remount_time() < 1.28:
				var near := 1 if b.crash_side < 0.0 else 0
				var saddle := vis._sprung.global_transform.orthonormalized()
				note.call("hand off m", absf(_bone(b, "hand%d" % near).distance_to(vis._grips()[near]) - 0.075), at)
				note.call("hand off m", absf(_bone(b, "hand%d" % (1 - near)).distance_to(saddle * vis._rail()) - 0.075), at)
		else:
			last["ball"] = [null, null]
		last["rider"] = pos
		last["bike"] = b.global_position
		last["cam"] = c.global_position
		last["camq"] = cq
		last["pelvis"] = pelvis
		if back < 0.0 and b.state == BikeBase.State.RIDING:
			back = t - rest
			note.call("seconds to riding", back, at)
	if back < 0.0:
		when["seconds to riding"] = "never: rider at %s seen from the bike, x %.1f, bike x %.1f, run %s" % [b.to_bike(Vector2(b.rider_x, b.rider_s)), b.rider_x, b.x, b._run_v]
		worst["seconds to riding"] = 99.0
	var bad: Array[String] = []
	for k: String in worst:
		if worst[k] > LIMITS[k]:
			bad.append(k)
	c.free()
	b.free()
	return {"worst": worst, "when": when, "bad": bad, "what": what, "gap": gap, "back": back}


## World position of a joint as drawn: from the skeleton if there is one.
func _bone(b: BikeBase, n: String) -> Vector3:
	var v := b.visual
	if v.using_glb_rider:
		return v._skel.global_transform * v._skel.get_bone_global_pose(v._bones[n]).origin
	if n.begins_with("hand"):
		return v.rider_root.global_transform * ((v._joint["forearm" + n.right(1)] as Transform3D) * Vector3(0, -v._arm.y, 0))
	return v.rider_root.global_transform * (v._joint[n] as Transform3D).origin


## Each limb's turn against its parent.
func _joints(b: BikeBase) -> Dictionary:
	var j := b.visual._joint
	var out := {}
	for k: Array in [["chest", "pelvis"], ["head", "chest"], ["upper_arm0", "chest"], ["upper_arm1", "chest"], ["forearm0", "upper_arm0"], ["forearm1", "upper_arm1"],
			["thigh0", "pelvis"], ["thigh1", "pelvis"], ["shin0", "thigh0"], ["shin1", "thigh1"], ["foot0", "shin0"], ["foot1", "shin1"]]:
		# The angle between the bones, not their roll, which the skin hides.
		var parent := (j[k[1]] as Transform3D).basis
		var own := (j[k[0]] as Transform3D).basis
		out[k[0]] = (parent.inverse() * own.y).normalized()
	return out


## ---- a crash in the real race -------------------------------------------------------------

## godot --path . --fixed-fps 60 --write-movie x/chase.png scenes/test_bike.tscn -- --sequence out=x [venue=saltpan] [seed=3] [at=7] [lean=1]
## The movie is the race from the chase camera; side pictures go to out as side_NNNN.png.
func _sequence(args: PackedStringArray) -> void:
	var opt := {"venue": "saltpan", "seed": "3", "at": "7", "lean": "1", "out": "user://seq", "speed": "0", "land": "-1"}
	for a in args:
		if a.contains("="):
			opt[a.get_slice("=", 0)] = a.get_slice("=", 1)
	Save.path = "user://sequence_save.json"
	seed(int(opt["seed"]))
	var race := Race.new()
	add_child(race)
	race.setup(opt["venue"], 1, 2)
	Graphics.apply("High", race.track.world_environment, race.track.sun, race.track.venue)
	var p := race.player
	var side_view := SubViewport.new()
	side_view.size = Vector2i(960, 540)
	side_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(side_view)
	side_view.world_3d = get_viewport().find_world_3d()
	var eye := Camera3D.new()
	eye.fov = 42.0
	side_view.add_child(eye)
	eye.make_current()
	Input.action_press("throttle")
	var frame := 0
	var hit := -1
	var done := -1
	var last := -1
	var seen := Vector3.INF
	var out: String = opt["out"]
	while frame < 60 * 60 and (done < 0 or frame < done + 75):
		await get_tree().process_frame
		var steer := clampf((2.0 - p.x) * 0.25 - p.lateral_v * 0.15, -1.0, 1.0) if p.is_riding() else 0.0
		Input.action_press("right", steer) if steer > 0.05 else Input.action_release("right")
		Input.action_press("left", -steer) if steer < -0.05 else Input.action_release("left")
		frame += 1
		if hit < 0 and race.time > float(opt["at"]):
			hit = frame
			p.invuln = 0.0
			p.crash(Vector3(float(opt["lean"]) * 3.0, 1.5, 0), "test")
			print("SEQ impact frame %d at %.0f km/h" % [frame, p._launch * 3.6])
		if hit < 0:
			continue
		if int(opt["land"]) >= 0 and frame == hit + 2:
			p.land_kind = int(opt["land"])
			p._turn_go = TAU - 1.5 if p.land_kind == 1 else TAU + 1.53
			p._twist_go = (1.25 if p.land_mirror else -1.25) if p.land_kind == 2 else 0.0
		if p.state != last:
			last = p.state
			print("SEQ frame %d %s, bike %.1f m ahead, %.1f m across, land %d" % [frame, BikeBase.State.keys()[last], p.s - p.rider_s, p.x - p.rider_x, p.land_kind])
			if last == BikeBase.State.RIDING and frame > hit:
				done = frame
		var road := p.road_frame(p.rider_s if p.rider_is_off() else p.s)
		var at := p.rider_position()
		seen = at if seen == Vector3.INF else seen.lerp(at, 0.35)
		eye.global_position = seen + road.basis.x * 4.6 * float(opt["lean"]) * -1.0 + road.basis.y * 1.35 - road.basis.z * 0.6
		eye.look_at(seen + road.basis.y * 0.75 - road.basis.z * 0.5, road.basis.y)
		await RenderingServer.frame_post_draw
		if frame % 3 == 0:
			side_view.get_texture().get_image().save_jpg("%s/side_%04d.jpg" % [out, frame], 0.9)
	Input.action_release("throttle")
	print("SEQ end frame %d" % frame)
	get_tree().quit()


## ---- pictures -----------------------------------------------------------------------------

func _world() -> void:
	track = StubTrack.new()
	add_child(track)
	track.build()
	track.dress()
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.75, 0.7, 0)
	sun.light_energy = 2.2
	sun.light_color = Color(1.0, 0.95, 0.87)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 90.0
	add_child(sun)
	var env := Environment.new()
	var sky := Sky.new()
	var pan := ProceduralSkyMaterial.new()
	pan.sky_top_color = Color(0.20, 0.36, 0.62)
	pan.sky_horizon_color = Color(0.66, 0.72, 0.78)
	pan.ground_bottom_color = Color(0.16, 0.14, 0.10)
	pan.ground_horizon_color = Color(0.55, 0.52, 0.46)
	sky.sky_material = pan
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.ssao_enabled = true
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	player = PlayerBike.new()
	player.setup(track, Bikes.by_id("hairpin"), "", 40.0, 1.5)
	add_child(player)
	cam = ChaseCamera.new()
	cam.auto_step = _live
	add_child(cam)
	cam.make_current()
	cam.follow(player)


## Runs the simulation for a while with fixed inputs, drawing nothing in between.
func _advance(b: BikeBase, seconds: float, thr := 0.0, brk := 0.0, str_in := 0.0) -> void:
	var n := maxi(1, roundi(seconds / DT))
	for i in n:
		if b is PlayerBike:
			(b as PlayerBike).input_enabled = false
		b.throttle = thr
		b.brake = brk
		b.steer = str_in
		_raw_step(b, thr, brk, str_in)
		b.visual.animate(DT)
		cam.step(DT)


## PlayerBike.step() would replace the scripted inputs with the keyboard's.
func _raw_step(b: BikeBase, thr: float, brk: float, str_in: float) -> void:
	if b is PlayerBike:
		Input.action_press("throttle", thr) if thr > 0.0 else Input.action_release("throttle")
		Input.action_press("brake", brk) if brk > 0.0 else Input.action_release("brake")
		Input.action_press("right", str_in) if str_in > 0.0 else Input.action_release("right")
		Input.action_press("left", -str_in) if str_in < 0.0 else Input.action_release("left")
		(b as PlayerBike).input_enabled = true
	b.step(DT)


func _snap(shot: String, view: Camera3D = null) -> void:
	set_process(false)
	for b in find_children("*", "BikeVisual", true, false):
		b.set_process(false)
	(view if view != null else cam).make_current()
	await get_tree().process_frame
	for i in 3:
		RenderingServer.force_draw(false)   # works even when the window is hidden
	var img := get_viewport().get_texture().get_image()
	var path := ProjectSettings.globalize_path("%s%s_%s.png" % [out_dir, shot, tag])
	img.save_png(path)
	print("saved ", path)
	cam.make_current()


## A still camera placed relative to a node.
func _view(node: Node3D, from: Vector3, look: Vector3, fov := 38.0) -> Camera3D:
	var c := Camera3D.new()
	c.fov = fov
	add_child(c)
	var t := node.global_transform
	c.global_position = t * from
	c.look_at(t * look, Vector3.UP)
	return c


func _shots() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_dir))
	var only := ""
	var args := OS.get_cmdline_user_args()
	if args.has("--only"):
		only = args[args.find("--only") + 1]
	await get_tree().process_frame
	player.s = 200.0
	player.speed = 30.0
	_advance(player, 1.5, 0.6)
	if only == "" or only.contains("beauty"):
		await _snap("riding_side", _view(player, Vector3(3.4, 1.0, -0.4), Vector3(0, 0.72, 0.0)))
		await _snap("riding_front", _view(player, Vector3(1.5, 1.1, -3.3), Vector3(0, 0.75, 0)))
		await _snap("riding_rear", _view(player, Vector3(-1.5, 1.35, 3.0), Vector3(0, 0.8, 0)))
		for d: float in [12.0, 20.0, 60.0]:
			await _snap("lod_%02dm" % int(d), _view(player, Vector3(0.7 * d, 1.0, -0.7 * d), Vector3(0, 0.7, 0), 90.0 / d * 1.6))
		var flag := VehicleFlag.attach(player, "bike")
		if flag != null:
			for i in 60:
				flag._process(DT)
			await _snap("flag_mount", _view(player, Vector3(-2.6, 1.3, 2.4), Vector3(0, 0.95, 0.2)))
			flag.queue_free()
		var twin := BikeBase.new()
		twin.setup(track, Bikes.by_id("bellwether"), "Dutch Marrow", player.s + 40.0, 1.0)
		twin.speed = 25.0
		add_child(twin)
		_advance(twin, 1.0, 0.5)
		await _snap("roadster_side", _view(twin, Vector3(3.4, 1.0, -0.4), Vector3(0, 0.76, 0.0)))
		await _snap("roadster_front", _view(twin, Vector3(-1.6, 1.2, -3.2), Vector3(0, 0.78, 0)))
		twin.queue_free()
	if only.contains("looks"):
		for i in Bikes.ids().size():
			var id: String = Bikes.ids()[i]
			var b := BikeBase.new()
			b.setup(track, Bikes.by_id(id), ["Hollis Crane", "Juno Rask"][i % 2], 300.0 + 30.0 * i, 1.0)
			b.speed = 22.0
			add_child(b)
			_advance(b, 0.8, 0.5)
			await _snap("look_%s" % id, _view(b, Vector3(-2.6, 1.15, -2.2), Vector3(0, 0.72, 0)))
			b.queue_free()
	if only == "" or only.contains("chase"):
		cam.snap()
		_advance(player, 0.6, 1.0)
		await _snap("chase_cruise")
		player.speed = 64.0
		_advance(player, 1.2, 1.0)
		await _snap("chase_top_speed")
	if only == "" or only.contains("lean"):
		player.s = 1640.0
		player.x = 2.0
		player.speed = 42.0
		_advance(player, 0.8, 0.8, 0.0, 0.8)
		await _snap("lean_right_chase")
		await _snap("lean_right_front", _view(player, Vector3(-0.8, 0.9, -4.0), Vector3(0, 0.6, 0)))
	if only == "" or only.contains("attack"):
		await _attack_shots()
	if only == "" or only.contains("air"):
		player.s = 840.0
		player.x = 1.0
		player.speed = 52.0
		var guard := 0
		while player.state != BikeBase.State.AIRBORNE and guard < 600:
			_advance(player, DT, 1.0)
			guard += 1
		_advance(player, 0.25, 1.0)
		await _snap("airborne_chase")
		await _snap("airborne_side", _view(player, Vector3(4.2, 0.3, -0.5), Vector3(0, 0.5, 0)))
		_advance(player, 1.5, 0.5)
	if only == "" or only.contains("crash"):
		player.s = 1200.0
		player.x = 0.5
		player.speed = 45.0
		_advance(player, 0.3, 1.0)
		player.crash(Vector3(3, 1, 0), "test")
		for t: Array in [[0.12, "crash_1_thrown"], [0.33, "crash_2_tumble"], [0.6, "crash_3_slide"]]:
			_advance(player, t[0])
			await _snap(t[1])
		while player.rider_speed > 0.0 or player.speed > 0.0:
			_advance(player, DT)
		_advance(player, 0.1)
		await _snap("crash_4_down")
		while player.state == BikeBase.State.CRASHED:
			_advance(player, DT)
		_advance(player, 0.18, 1.0)
		await _snap("camera_orbit")
		_advance(player, 0.35, 1.0)
		await _snap("on_foot_run")
		await _snap("on_foot_side", _view(player.visual.rider_root, Vector3(3.2, 1.0, -0.6), Vector3(0, 0.85, 0)))
		var lim := 0
		while player.state == BikeBase.State.ON_FOOT and lim < 900:
			var dx := (player.x - player.rider_x) * player.foot_dir
			_advance(player, DT, 1.0, 0.0, clampf(dx, -1.0, 1.0))
			lim += 1
		_advance(player, 0.22)
		await _snap("remount_lift")
		await _snap("remount_lift_side", _view(player, Vector3(-player.crash_side * 1.6, 1.2, 3.2), Vector3(0, 0.6, 0)))
		_advance(player, 0.36)
		await _snap("remount_swing")
		await _snap("remount_swing_side", _view(player, Vector3(-player.crash_side * 2.4, 1.3, 2.4), Vector3(0, 0.8, 0)))
		_advance(player, 1.2, 1.0)
		await _snap("remounted")


func _attack_shots() -> void:
	player.s = 300.0
	player.x = 0.0
	player.speed = 38.0
	_advance(player, 0.8, 0.6)
	for kind: String in ["punch", "kick", "pipe", "chain"]:
		for side: int in [-1, 1]:
			player.weapon = kind if kind in ["pipe", "chain"] else ""
			player.s = 300.0
			player.x = 0.0
			player.lateral_v = 0.0
			_advance(player, 0.4, 0.6)
			player.attack_anim = kind
			player.attack_side = side
			var w: Vector3 = BikeVisual.SWING[kind]
			var total := w.x + w.y + w.z
			var t := 0.0
			var shot_wind := false
			var shot_hit := false
			while t < total:
				t += DT
				player.attack_t = t / total
				_advance(player, DT, 0.6)
				var name_ := "%s_%s" % [kind, "left" if side < 0 else "right"]
				if not shot_wind and side > 0 and t > w.x * 0.92:
					shot_wind = true
					await _snap("attack_%s_windup" % name_, _view(player, Vector3(0.5, 1.5, 3.4), Vector3(0.2, 1.0, 0)))
				if not shot_hit and t > w.x + w.y * 0.8:
					shot_hit = true
					await _snap("attack_%s_chase" % name_)
					if side > 0:
						await _snap("attack_%s_front" % name_, _view(player, Vector3(0.9, 1.4, -3.5), Vector3(0.3, 0.95, 0)))
			player.attack_anim = ""
			player.attack_t = 0.0
	player.weapon = "pipe"
	_advance(player, 0.5, 0.6)
	await _snap("pipe_carried", _view(player, Vector3(-1.4, 1.6, 2.6), Vector3(0, 1.0, 0)))
	player.weapon = ""
