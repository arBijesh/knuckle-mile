extends Node3D
## How rider and bike move in a fall, measured from the drawn skeleton on a flat, straight road, with a real
## traffic vehicle where one is hit.   godot --headless --path . scenes/test_crash.tscn [-- n=6] [bike=theni]
## apex, throw: highest point of the hips above the road, metres until he first lies on it (hips below 0.45 m).
## slide: metres on the ground; g: mean braking there. turn: fastest turn of the hips over 0.1 s, deg/s.
## bump: biggest loss of speed in one step after the hit, m/s. in car: seconds the hips (bike) are inside the vehicle.

const DT := 1.0 / 120.0
const Bench := preload("res://scripts/bike/test_bike.gd")
const KINDS := ["low side", "kicked off", "crooked landing", "into a car", "into an oncoming car", "into a truck", "into a tree"]
const WORST := ["turn", "bump", "b.turn", "in car", "bike in car", "car jerk"]

var track: Node3D
var only := ""


func _ready() -> void:
	var n := 6
	for a in OS.get_cmdline_user_args():
		if a.begins_with("n="):
			n = int(a.get_slice("=", 1))
		elif a.begins_with("bike="):
			only = a.get_slice("=", 1)
	track = Bench.StubTrack.new()
	track.flat = true
	track.build()
	add_child(track)
	print("%-21s %5s | %5s %6s %6s %5s %5s | %6s %5s %6s | %5s %5s %5s %6s | %s" % ["fall", "km/h", "apex", "throw", "slide", "g", "turn", "b.dist", "b.g", "b.turn", "bump", "rest", "apart", "knee", "vehicle"])
	for kind: String in KINDS:
		for kmh: float in [60.0, 100.0, 160.0]:
			var sum := {}
			for i in n:
				var r := _fall(kind, kmh / 3.6, i)
				for k: String in r:
					if k in WORST:
						sum[k] = maxf(sum.get(k, 0.0), r[k])
					elif k == "knee":
						if r[k] < sum.get(k, 9.0):
							sum[k] = r[k]
							sum["knee at"] = r["knee at"]
					elif k == "knee at":
						pass
					else:
						sum[k] = float(sum.get(k, 0.0)) + r[k] / n
			print("%-21s %5.0f | %5.2f %6.1f %6.1f %5.2f %5.0f | %6.1f %5.2f %6.0f | %5.1f %5.1f %5.1f %6.2f at %.2f | %s" % [kind, kmh, sum.apex, sum.throw, sum.slide, sum.g, sum.turn, sum["b.dist"], sum["b.g"], sum["b.turn"], sum.bump, sum.rest, sum.apart, sum.knee, sum.get("knee at", 0.0),
				"" if not sum.has("in car") else "in car %.2f s, bike %.2f s, pushed %+.1f m/s, hardest braking %.0f m/s2" % [sum["in car"], sum["bike in car"], sum.pushed, sum["car jerk"]]])
	get_tree().quit()


func _fall(kind: String, v: float, i: int) -> Dictionary:
	var b := BikeBase.new()
	b.setup(track, Bikes.by_id(only if only != "" else ["ditchdog", "plainsman", "mudlark", "hairpin"][i % 4]), "Kanakku Master", 200.0 + 3.7 * i, (2.0 + 0.3 * (i % 3)) * RoadTrack.KEEP)
	add_child(b)
	b.visual.set_process(false)
	b.speed = v
	for q in 30:
		b.visual.animate(DT)
	var side := 1.0 if i % 2 else -1.0
	var traffic: Traffic
	var car: Traffic.Vehicle
	var crashes: CrashSystem
	var combat: Combat
	var on_road := kind.contains("car") or kind.contains("truck")
	if on_road:
		traffic = Traffic.new()
		traffic.visuals_enabled = false
		add_child(traffic)
		traffic.setup(track, [b] as Array[BikeBase], 1, 5, 0.0)
		combat = Combat.new()
		add_child(combat)
		crashes = CrashSystem.new()
		add_child(crashes)
		crashes.setup(track, [b] as Array[BikeBase], traffic, combat)
		car = Traffic.Vehicle.new()
		car.kind = "truck_box" if kind.contains("truck") else ["hatchback", "sedan"][i % 2]
		var size: Vector3 = Traffic.KINDS[car.kind]["size"]
		car.half_len = size.x * 0.5
		car.half_wid = size.y * 0.5
		car.height = size.z
		car.mass_kg = Traffic.KINDS[car.kind]["mass"]
		car.dir = -1 if kind.contains("oncoming") else 1
		car.cruise = 8.0
		car.speed = 8.0
		car.lane = 1
		car.x = b.x - side * 0.5
		car.s = b.s + car.half_len + 3.0
		traffic.vehicles.append(car)
		traffic._rebin()
	match kind:
		"low side":
			b.lean = side * 0.75
			b.crash(Vector3(side * 0.5, 0.0, 0.0), "test")
		"kicked off":
			b.lateral_v = side * 2.5
			b.crash(Vector3(side * 2.5, 2.0, 0.0), "knocked_off")
		"crooked landing":
			b.lateral_v = side * 6.0
			b.crash(Vector3(side * 3.0, 1.0, 0.0), "landing")
		"into a tree":
			b.crash(Vector3(side * 2.0, 1.6 + v * 0.05, v * 0.72), "obstacle")      # as CrashSystem does it
			b.speed *= 0.12
	var t := 0.0
	var from := b.s
	var fell := not on_road
	var landed := -1.0
	var down_v := 0.0
	var down_s := 0.0
	var fell_at := b.s
	var pace := v
	var bike_pace := 0.0
	var spins: Array[Quaternion] = []
	var bike_spins: Array[float] = []
	var car_v := 0.0
	var paces: Array[float] = []
	var out := {"apex": 0.0, "throw": 0.0, "slide": 0.0, "g": 0.0, "turn": 0.0, "b.dist": 0.0, "b.g": 0.0, "b.turn": 0.0, "bump": 0.0, "rest": 0.0, "apart": 0.0, "knee": 9.0}
	while t < 25.0 and (not fell or b.state == BikeBase.State.CRASHED and (t < 0.2 or b.slide01() < 1.0 or b.speed != 0.0)):
		b.step(DT)
		if car != null:
			car_v = car.vel()
			traffic.tick(DT)
			if fell:
				paces.append(absf(car.vel()))
				if paces.size() > 12:
					out["car jerk"] = maxf(out["car jerk"], (paces[-13] - paces[-1]) / 0.1)
			crashes.tick(DT)
			if not fell and b.state == BikeBase.State.CRASHED:
				out["pushed"] = car.vel() - car_v
				out["in car"] = 0.0
				out["bike in car"] = 0.0
				out["car jerk"] = 0.0
				from = b.s
		b.visual.animate(DT)
		t += DT
		if not fell:
			if b.state == BikeBase.State.CRASHED:
				fell = true
				t = 0.0
				fell_at = b.rider_s
			elif t > 5.0:
				break
			continue
		var body: Transform3D = _hips(b)
		var up := body.origin.y
		var v_now := b.rider_speed
		if t > 0.02:
			out.bump = maxf(out.bump, absf(pace) - absf(v_now))
		pace = v_now
		out.apex = maxf(out.apex, up)
		if landed < 0.0 and up < 0.45:
			landed = t
			down_v = absf(v_now)
			down_s = b.rider_s
			out.throw = absf(b.rider_s - fell_at)
		if v_now != 0.0:
			out.rest = t
		spins.append(body.basis.get_rotation_quaternion())
		bike_spins.append(b.bike_spin)
		if spins.size() > 12:
			out.turn = maxf(out.turn, rad_to_deg(spins[-1].angle_to(spins[-13])) / 0.1)
			out["b.turn"] = maxf(out["b.turn"], rad_to_deg(absf(angle_difference(bike_spins[-13], bike_spins[-1]))) / 0.1)
		if t > 0.02 and bike_pace == 0.0:
			bike_pace = absf(b.speed)
		if b.speed != 0.0:
			out["b.g"] = t
		for q in 2:
			var knee: float = (b.visual.rider_root.global_transform * (b.visual._joint["shin%d" % q] as Transform3D).origin).y
			if knee < out.knee:
				out.knee = knee
				out["knee at"] = t
		if car != null:
			if absf(b.rider_s - car.s) < car.half_len and absf(b.rider_x - car.x) < car.half_wid and up < car.height - 0.1:
				out["in car"] = float(out["in car"]) + DT
			if absf(b.s - car.s) < car.half_len and absf(b.x - car.x) < car.half_wid:
				out["bike in car"] = float(out["bike in car"]) + DT
	out.slide = absf(b.rider_s - down_s)
	out.g = down_v * down_v / 2.0 / maxf(out.slide, 0.1) / 9.81
	out["b.dist"] = absf(b.s - from)
	out["b.g"] = bike_pace / maxf(out["b.g"], 0.1) / 9.81
	out.apart = Vector2(b.s - b.rider_s, b.x - b.rider_x).length()
	for node: Node in [crashes, combat, traffic, b]:
		if node != null:
			node.free()
	return out


func _hips(b: BikeBase) -> Transform3D:
	return b.visual.rider_root.global_transform * (b.visual._joint["pelvis"] as Transform3D)
