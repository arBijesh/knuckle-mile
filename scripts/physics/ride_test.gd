extends Node
## Checks for RideModel. All of it takes well under a minute:
##   godot --headless --path . scenes/test_ride_physics.tscn
## One part:  ... -- case=straight|corner|crest|slide|slow|rate|fuzz|cost
## Exits with code 1 if any check fails.

const Model := preload("res://scripts/physics/ride_model.gd")
const Road := preload("res://scripts/physics/ride_road.gd")
const Clock := preload("res://scripts/physics/ride_clock.gd")
const Shop := preload("res://scripts/data/bikes.gd")
const DT := 1.0 / 120.0
const KMH := 3.6

var _failed := 0


## Long road with bends and raised-cosine crests, the shape RoadTrack builds.
class StubTrack:
	extends RefCounted
	var bend := 0.0
	var amp := 0.0
	var span := 88.0
	var every := 400.0

	func curvature(s: float) -> float:
		return bend * sin(s * 0.012)

	func grade(s: float) -> float:
		var d := fposmod(s, every) - every * 0.5
		return -amp * PI / span * sin(TAU * d / span) if absf(d) < span * 0.5 else 0.0

	func half_width(_s: float) -> float:
		return 6.0

	func shoulder(_s: float) -> float:
		return 4.0


## The same road for BikeBase, which needs a node.
class LiveRoad extends Node3D:
	var shape := StubTrack.new()
	func sample(s: float) -> Transform3D: return Transform3D(Basis.IDENTITY, Vector3(0, height(s), -s))
	func curvature(_s: float) -> float: return 0.0
	func grade(s: float) -> float: return shape.grade(s)
	func half_width(_s: float) -> float: return 6.0
	func shoulder(_s: float) -> float: return 4.0
	func height(s: float) -> float:
		var d := fposmod(s, shape.every) - shape.every * 0.5
		return shape.amp * 0.5 * (1.0 + cos(TAU * d / shape.span)) if absf(d) < shape.span * 0.5 else 0.0


## One bend that never ends.
class BendRoad extends Node3D:
	var k := 0.0
	func sample(s: float) -> Transform3D: return Transform3D(Basis.IDENTITY, Vector3(0, 0, -s))
	func curvature(_s: float) -> float: return k
	func grade(_s: float) -> float: return 0.0
	func half_width(_s: float) -> float: return 500.0
	func shoulder(_s: float) -> float: return 4.0


func _ready() -> void:
	var only := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("case="):
			only = a.trim_prefix("case=")
	for name: String in ["straight", "corner", "crest", "slide", "slow", "handsoff", "rate", "fuzz", "cost"]:
		if only == "" or only == name:
			print("\n== ", name)
			call("_" + name)
	print("\nRESULT: ", "all checks passed" if _failed == 0 else "%d checks FAILED" % _failed)
	get_tree().quit(1 if _failed > 0 else 0)


func _check(ok: bool, text: String) -> void:
	if not ok:
		_failed += 1
		print("  FAIL ", text)


func _new(id: String, detail := true) -> RideModel:
	var m := Model.new()
	m.setup(Shop.by_id(id), detail)
	return m


func _go(m: RideModel, st: Dictionary, thr: float, brk: float, bar: float, road: Dictionary, n := 1) -> Dictionary:
	var input := {"throttle": thr, "brake": brk, "steer": bar}
	for i in n:
		st = m.step(st, input, road, m._source, DT)
	return st


func _top(m: RideModel, grade: float) -> float:
	var st := _go(m, Model.new_state(0, 0, m.params.top * 0.97), 1, 0, 0, Road.plain("asphalt", 0, grade), 120 * 30)
	return st["speed"]


## Seconds and metres to slow from 100 km/h.
func _stop(m: RideModel, surface: String, wet := 0.0) -> float:
	var road := Road.plain(surface)
	road["wet"] = wet
	var st := _go(m, Model.new_state(0, 0, 100.0 / KMH), 0, 0, 0, road, 30)
	st["s"] = 0.0
	st["speed"] = 100.0 / KMH
	for i in 3000:
		st = _go(m, st, 0, 1, 0, road)
		if st["speed"] <= 0.02:
			break
	return st["s"]


func _straight() -> void:
	print("bike          style     kW  0-100 s 0-160 s  400 m s | 100-0 m dry wet gravel | top km/h flat +5%% -5%% tow (shop) | wheelie stoppie deg".replace("%%", "%"))
	for id in Shop.ids():
		var m := _new(id)
		var flat := Road.plain()
		var st := Model.new_state()
		var t100 := 0.0
		var t160 := 0.0
		var t400 := 0.0
		var nose := 0.0
		for i in 120 * 25:
			st = _go(m, st, 1, 0, 0, flat)
			nose = maxf(nose, st["pitch"])
			var t := (i + 1) * DT
			if t100 == 0.0 and st["speed"] >= 100.0 / KMH: t100 = t
			if t160 == 0.0 and st["speed"] >= 160.0 / KMH: t160 = t
			if t400 == 0.0 and st["s"] >= 400.0: t400 = t
		var dive := 0.0
		for i in 240:
			st = _go(m, st, 0, 1, 0, flat)
			dive = minf(dive, st["pitch"])
		var dry := _stop(m, "asphalt")
		var damp := _stop(m, "asphalt", 1.0)
		var loose := _stop(m, "gravel")
		var top := _top(m, 0.0)
		var tow := Model.new_state(0, 0, m.params.top)
		for i in 120 * 25:
			tow = m.step(tow, {"throttle": 1.0, "slipstream": 1.0}, flat, m._source, DT)
		print("%-13s %-8s %4.0f  %5.2f  %6.2f  %6.2f   |      %5.1f %5.1f %5.1f | %5.0f %5.0f %5.0f %5.0f (%3.0f) | %5.1f %5.1f" % [id, m.params.style,
			m.params.power_kw, t100, t160, t400, dry, damp, loose, top * KMH, _top(m, 0.05) * KMH, _top(m, -0.05) * KMH,
			float(tow["speed"]) * KMH, m.params.top * KMH, rad_to_deg(nose), rad_to_deg(dive)])
		_check(absf(top / m.params.top - 1.0) < 0.02, id + " top speed off the shop figure")
		_check(t100 > 2.5 and t100 < (6.5 if m.params.power_kw > 25.0 else 9.0), id + " 0-100 out of range")
		_check(dry > 28.0 and dry < 48.0, id + " 100-0 out of range")
		_check(damp > dry * 1.05 and loose > dry * 1.1, id + " surface order for braking")
		_check(float(tow["speed"]) < m.params.top * 1.10, id + " tow too strong")


## Fastest speed that keeps the bike within 1.5 m of its line with sensible steering.
func _hold_speed(m: RideModel, radius: float, surface: String, wet: float) -> Vector2:
	var best := 0.0
	var lean := 0.0
	var lo := m.corner_speed(1.0 / radius, surface, wet) * 0.80
	var hi := lo * 1.5
	for n in 7:
		var v := (lo + hi) * 0.5
		var road := Road.plain(surface, 0.0)
		road["wet"] = wet
		var st := Model.new_state(0, 0, v)
		var far := 0.0
		var peak := 0.0
		for i in 480:
			var k := smoothstep(0.0, 1.0, i * DT) / radius
			road["curvature"] = k
			var reach := m.steer_reach(v)
			var bar := clampf((-1.7 * float(st["x"]) + k * v * v * Model.DRIFT) / reach, -1, 1)
			st = _go(m, st, 0.5, 0, bar, road)
			st["speed"] = v
			far = maxf(far, absf(st["x"]))
			peak = maxf(peak, st["lean"])
		if far < 1.5:
			best = v
			lean = peak
			lo = v
		else:
			hi = v
	return Vector2(best, lean)


func _corner() -> void:
	print("measured corner speed km/h (lean deg) at radius 62 m and 150 m; api = corner_speed()")
	for id: String in Shop.ids():
		var m := _new(id)
		var line := "%-12s max lean %2.0f |" % [id, rad_to_deg(m.params.max_lean)]
		var last := INF
		for c: Array in [["asphalt", 0.0], ["asphalt", 1.0], ["gravel", 0.0], ["grass", 0.0], ["sand", 0.0]]:
			var a := _hold_speed(m, 62.0, c[0], c[1])
			var b := _hold_speed(m, 150.0, c[0], c[1])
			var api := m.corner_speed(1.0 / 62.0, c[0], c[1])
			line += " %s %3.0f (%2.0f) %3.0f |" % ["wet" if c[1] > 0.0 else c[0], a.x * KMH, rad_to_deg(a.y), b.x * KMH]
			_check(absf(a.x / api - 1.0) < 0.08, "%s %s corner_speed() %.1f against %.1f" % [id, c[0], api, a.x])
			_check(a.x <= last + 0.3 or c[0] != "gravel", id + " surface order for corners")
			_check(a.y <= PI / 4.0 + 0.001, id + " lean over 45")
			last = a.x
		print(line)
	print("steering at 30 m/s: time to 90% of lean, sideways after 1 s, bars turn the other way first")
	for id: String in Shop.ids():
		var m := _new(id)
		var st := Model.new_state(0, 0, 30.0)
		var road := Road.plain()
		var t90 := 0.0
		var leans := PackedFloat32Array()
		var counter := 0.0
		for i in 120:
			st = _go(m, st, 0.4, 0, 1, road)
			if i < 12: counter = minf(counter, st["bars"])
			leans.append(st["lean"])
		var most := 0.0
		for l in leans: most = maxf(most, l)
		for l in leans:
			t90 += DT
			if l >= most * 0.9: break
		var x1: float = st["x"]
		var over := x1
		var stop_x := 0.0
		for i in 240:
			st = _go(m, st, 0.4, 0, 0, road)
			over = maxf(over, st["x"])
		stop_x = st["x"]
		print("  %-12s %.2f s, %.1f m, then drifts %.1f m on release, counter-steer %.1f deg" % [id, t90, x1, stop_x - x1, rad_to_deg(counter)])
		_check(counter < 0.0 and t90 > 0.1 and t90 < 0.6, id + " steering response")
		_check(over - stop_x < 0.3, id + " wanders back after release")
		_check(stop_x - x1 < 3.0, id + " drifts too far after release")


func _crest() -> void:
	print("venue crests: rows amp/len, columns m/s: air s / height m / landing m/s")
	var shapes := [Vector2(2.8, 92.0), Vector2(3.6, 100.0), Vector2(4.0, 88.0), Vector2(4.8, 82.0), Vector2(4.8, 76.0)]
	for sh: Vector2 in shapes:
		var line := "  %.1f/%3.0f" % [sh.x, sh.y]
		for v: float in [20.0, 30.0, 40.0, 50.0, 65.0, 80.0]:
			var m := _new("nightjar")
			var t := StubTrack.new()
			t.amp = sh.x
			t.span = sh.y
			var road := Road.new(t)
			var st := Model.new_state(100, 0, v)
			var air := 0.0
			var high := 0.0
			var hit := 0.0
			var jumps := 0
			var after := 0
			var worst_fork := 0.0
			while float(st["s"]) < 330.0:
				st = _go(m, st, 0.3, 0, 0, road.sample(st["s"], st["speed"]))
				if st["launched"]: jumps += 1
				if st["airborne"]:
					air = maxf(air, st["air_time"])
					high = maxf(high, st["h"])
				if float(st["landed"]) > 0.0: hit = maxf(hit, st["landed"])
				worst_fork = maxf(worst_fork, st["fork"] / m.params.travel_f + 0.3)
				if hit > 0.0: after += 1
			line += " | %2.0f: %.2f %.1f %4.1f x%d f%2.0f%%" % [v, air, high, hit, jumps, worst_fork * 100]
			if jumps > 0:
				_check(air >= 0.15 and air <= 2.0, "air time %.2f at %.0f m/s on %.1f/%.0f" % [air, v, sh.x, sh.y])
			_check(st["h"] == 0.0 and not st["airborne"], "down again")
			_check(jumps < 3, "bounces along the crest")
		print(line)
	_live_flight()
	# Settling after a hard landing.
	var m := _new("ditchdog")
	var st := Model.new_state(0, 0, 40.0)
	st["airborne"] = true
	st["h"] = 2.0
	st["vy"] = 4.0
	var road := Road.plain()
	while st["airborne"]:
		st = _go(m, st, 0.5, 0, 0.3, road)
	var impact: float = st["landed"]
	var peak := 0.0
	var settle := 0.0
	for i in 360:
		st = _go(m, st, 0.5, 0, 0, road)
		peak = maxf(peak, st["fork"])
		if absf(float(st["fork_v"])) > 0.12: settle = i * DT
	print("  2 m drop at 40 m/s: impact %.1f, fork reaches %.0f%% of travel, settles in %.2f s, wobble left %.2f, speed %.1f" % [
		impact, (peak / m.params.travel_f + 0.3) * 100, settle, st["wobble"], st["speed"]])
	_check(settle < 1.0 and st["wobble"] < 0.1, "settles after landing")


## The bike of the game itself on a crest: gravity as on earth, only where the road falls away.
func _live_flight() -> void:
	_check(is_equal_approx(Model.AIR_GRAVITY, BikeBase.AIR_GRAVITY) and is_equal_approx(BikeBase.AIR_GRAVITY, 9.81), "gravity is 9.81 here and in the game")
	for amp: float in [1.2, 2.8]:      # 2.8 is already sharper than any crest RoadTrack builds
		var road := LiveRoad.new()
		add_child(road)
		road.shape.amp = amp
		for v: float in [12.0, 30.0, 45.0, 65.0]:
			var b := BikeBase.new()
			b.make_visual = false
			b.setup(road, Shop.by_id("nightjar"), "", 100.0, 0.0)
			add_child(b)
			b.speed = v
			var flights := 0
			var air := 0.0
			var off := 0.0             # furthest from the curve a thrown stone would follow
			var from := 0.0
			var up := 0.0
			var hit := [0.0]
			b.landed.connect(func(i: float) -> void: hit[0] = maxf(hit[0], i))
			while b.s < 330.0:
				var ground := b.h <= 0.0
				var y0 := road.height(b.s)
				b.integrate(DT, 0.3, 0.0, 0.0)
				if b.h <= 0.0:
					continue
				if ground:
					flights += 1
					from = road.height(b.s) + b.h
					up = (road.height(b.s) - y0) / DT + b.vh
				elif b.vh > -BikeBase.MAX_SINK:
					var t := b.air_time
					air = maxf(air, t)
					off = maxf(off, absf(road.height(b.s) + b.h - (from + up * t - 4.905 * t * t)))
			# Steepest fall of the road, and whether real gravity can follow it.
			var falls := amp * 0.5 * pow(TAU / road.shape.span * v, 2.0)
			print("  live %.1f m crest at %2.0f m/s: road falls at %4.1f m/s2, %d flight, air %.2f s, landing %.1f m/s, %.2f m off a free fall" % [amp, v, falls, flights, air, hit[0], off])
			_check(flights == 0 or falls > 9.81, "live bike flies where the road does not fall away")
			_check(flights == (1 if falls > 14.0 else flights), "live bike misses a jump, or hops")
			_check(off < 0.25, "live flight is not a free fall")
			b.free()
		road.free()


func _slide() -> void:
	print("R 140 at 93% of its limit; from t = 0 full brake and lean for 1 s, then released (-9 = never)")
	for id: String in Shop.ids():
		for wet: float in [0.0, 1.0]:
			var m := _new(id)
			var road := Road.plain("asphalt", 1.0 / 140.0)
			road["wet"] = wet
			var v0 := m.corner_speed(1.0 / 140.0, "asphalt", wet) * 0.93
			var st := Model.new_state(0, 0, v0)
			var warn_at := -9.0
			var slip_at := -9.0
			for i in 120:
				st = _go(m, st, 0.4, 0, 0.35, road)
				if warn_at == -9.0 and st["warn"] > 0.5: warn_at = i * DT - 1.0
				if slip_at == -9.0 and st["slip"] > 0.3: slip_at = i * DT - 1.0
			var slip := 0.0
			var slide := 0.0
			for i in 120:
				var pull := minf(1.0, i * DT / 0.35)
				st = _go(m, st, 0, pull, 1, road)
				if warn_at == -9.0 and st["warn"] > 0.5: warn_at = i * DT
				if slip_at == -9.0 and st["slip"] > 0.3: slip_at = i * DT
				slip = maxf(slip, st["slip"])
				slide = maxf(slide, absf(st["slide"]))
			var back := 0.0
			for i in 240:
				st = _go(m, st, 0.3, 0, 0.2, road)
				if st["slip"] > 0.1 or absf(st["slide"]) > 0.03: back = (i + 1) * DT
			print("  %-12s %s warn %.2f s, slip %.2f s (peak %.2f), rear out %4.1f deg, recovered in %.2f s" % [id,
				"wet" if wet > 0.0 else "dry", warn_at, slip_at, slip, rad_to_deg(slide), back])
			_check(slip_at == -9.0 or (warn_at > -9.0 and slip_at - warn_at >= 0.04), id + " warning before slip")
			_check(back < 1.0, id + " recovers")
	print("full throttle out of a wet bend, 14 m/s: rear out deg, held / steered into / rolled off, after 1 s")
	for id: String in ["ditchdog", "nightjar", "bellwether"]:
		var row: Array[float] = []
		for way in 3:
			var m := _new(id)
			var road := Road.plain("asphalt", 1.0 / 30.0)
			road["wet"] = 1.0
			var st := _go(m, Model.new_state(0, 0, 14.0), 0.2, 0, 0.8, road, 100)
			st = _go(m, st, 1, 0, 0.8, road, 60)
			row.append(rad_to_deg(absf(st["slide"])))
			st = _go(m, st, 0.0 if way == 2 else 1.0, 0, -0.6 if way == 1 else 0.8, road, 60)
			row.append(rad_to_deg(absf(st["slide"])))
		print("  %-12s start %.1f | %.1f / %.1f / %.1f" % [id, row[0], row[1], row[3], row[5]])
		_check(row[5] <= row[1] + 0.01, id + " easing off helps")
	print("off road at full throttle: settles at share of top speed (target 0.45); leaves the edge and returns")
	for id: String in Shop.ids():
		var m := _new(id)
		var t := StubTrack.new()
		var road := Road.new(t, 0.0, "grass")
		var st := Model.new_state(0, 8.0, m.params.top)
		for i in 1200:
			var bar := clampf((8.0 - float(st["x"])) * 0.3, -1, 1)
			st = _go(m, st, 1, 0, bar, road.sample(st["s"], st["speed"]))
		var share: float = st["speed"] / m.params.top
		var t_back := 0.0
		while float(st["x"]) > 4.0 and t_back < 10.0:
			st = _go(m, st, 1, 0, -1, road.sample(st["s"], st["speed"]))
			t_back += DT
		print("  %-12s %.2f, back on tarmac in %.1f s" % [id, share, t_back])
		_check(absf(share - 0.45) < 0.04 and t_back < 3.0, id + " off-road")


func _slow() -> void:
	var road := Road.plain()
	for id: String in ["ditchdog", "bellwether", "nightjar"]:
		var m := _new(id)
		var st := _go(m, Model.new_state(), 0, 0, 1, road, 240)
		_check(absf(st["x"]) < 0.001 and st["lean"] == 0.0, id + " creeps when parked")
		_check(_go(m, st, 0, 1, -1, road, 240)["speed"] == 0.0, id + " brakes backwards")
		var hill := _go(m, st, 0, 0, 0, Road.plain("asphalt", 0, 0.10), 240)
		_check(float(hill["speed"]) == 0.0, id + " rolls back")
		var climb := _go(m, st, 1, 0, 0, Road.plain("asphalt", 0, 0.24), 240)
		_check(float(climb["speed"]) > 5.0, id + " cannot climb the steepest grade")
		st = _go(m, Model.new_state(0, 0, 5.0), 0.12, 0, 1, road, 60)
		var x1: float = st["x"]
		print("  %-12s 5 m/s full steer 0.5 s: %.2f m across, lean %.1f deg; coasts from 5 m/s for %.0f m" % [id, x1,
			rad_to_deg(st["lean"]), _go(m, Model.new_state(0, 0, 5.0), 0, 0, 0, road, 2400)["s"]])
		_check(x1 > 0.3 and x1 < 2.0, id + " walking-pace steering")


## The same ride drawn at different frame rates must match exactly.
## The owner's rule: the bike must not steer itself. With the help off, a tap into a bend and then
## no hands must still let the bend push the bike wide.
func _handsoff() -> void:
	for radius: float in [300.0, 500.0]:
		for tap: float in [0.2, 0.4]:
			var road := BendRoad.new()
			road.k = 1.0 / radius
			add_child(road)
			var b := PlayerBike.new()
			b.make_visual = false
			b.setup(road, Shop.by_id("ditchdog"), "", 200.0, 0.0)
			add_child(b)
			b.apply_steering_help("off")
			b.speed = 30.0
			for i in int((tap + 4.0) / DT):
				b.steer = move_toward(b.steer, 1.0 if i < int(tap / DT) else 0.0, (6.0 if i < int(tap / DT) else 10.0) * DT)
				b.throttle = 0.5
				b.brake = 0.0
				b.integrate(DT, 0.5, 0.0, b.steer)
				b.speed = 30.0
			print("  R%.0f, %.1f s tap inward, 4 s hands off: %+.1f m, %+.1f m/s" % [radius, tap, b.x, b.lateral_v])
			_check(b.lateral_v < -0.3 and b.x < 1.0, "help off follows the bend by itself")
			b.free()
			road.free()


func _rate() -> void:
	var results := {}
	for fps: int in [30, 60, 90, 120, 144]:
		var m := _new("hairpin")
		var t := StubTrack.new()
		t.bend = 0.008
		t.amp = 4.4
		var road := Road.new(t, 0.35, "grass")
		var clock := Clock.new()
		var st := Model.new_state()
		var tick := 0
		while tick < 7200:
			for i in clock.ticks(1.0 / fps):
				if tick >= 7200: break
				var tm := tick * DT
				var input := {"throttle": 1.0 if fmod(tm, 9.0) < 7.0 else 0.0, "brake": 0.8 if fmod(tm, 9.0) > 7.6 else 0.0, "steer": sin(tm * 1.3) * 0.7}
				st = m.step(st, input, road.sample(st["s"], st["speed"]), m._source, DT)
				tick += 1
		results[fps] = var_to_str(st).md5_text()
		print("  %3d fps: s %.6f x %.6f speed %.6f  %s" % [fps, st["s"], st["x"], st["speed"], results[fps].left(8)])
		_check(results[fps] == results[30], "%d fps differs" % fps)
	var counts := []
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var clock := Clock.new()
	var time := 0.0
	var total := 0
	while time < 60.0:
		var d := rng.randf_range(0.004, 0.05)
		time += d
		total += clock.ticks(d)
	print("  uneven frames: %d ticks in %.3f s (exact %.1f)" % [total, time, time * 120])
	_check(absf(total - time * 120) < 1.01, "clock drifts")
	# The caller's own state must not change.
	var m := _new("ditchdog")
	var st := Model.new_state(0, 0, 20.0)
	var before := var_to_str(st)
	_go(m, st, 1, 0, 1, Road.plain())
	_check(var_to_str(st) == before, "step() changed its input")


func _fuzz() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var bad := [NAN, INF, -INF, 1e30, -1e30, 5.0, -5.0]
	var names := Shop.ids()
	var steps := 0
	var most := {"speed": 0.0, "lateral_v": 0.0, "lean": 0.0, "h": 0.0, "slide": 0.0, "pitch": 0.0, "wobble": 0.0, "accel": 0.0}
	var clean_h := 0.0
	for id: String in names:
		var m := _new(id, names.find(id) % 2 == 0)
		var t := StubTrack.new()
		t.bend = 0.016
		t.amp = 4.8
		t.span = 76.0
		var road := Road.new(t)
		var st := Model.new_state()
		var input := {"throttle": 1.0, "brake": 0.0, "steer": 0.0}
		var fooled := false
		for i in 15000:
			if i % 7 == 0:
				input = {"throttle": rng.randf_range(-1, 2), "brake": rng.randf_range(-1, 1.5) if rng.randf() < 0.4 else 0.0, "steer": rng.randf_range(-2, 2)}
				if rng.randf() < 0.3: input["steer"] = signf(input["steer"])
				if rng.randf() < 0.02: input[["throttle", "brake", "steer"].pick_random()] = bad[rng.randi() % 7]
				road.wet = rng.randf()
				road.verge = ["gravel", "grass", "sand"][rng.randi() % 3]
			if rng.randf() < 0.004:          # hits and collisions from combat
				st["lateral_v"] = float(st["lateral_v"]) + rng.randf_range(-8, 8)
				st["shove"] = rng.randf_range(-8, 8)
				st["wobble"] = 1.2
			if rng.randf() < 0.001: st["speed"] = rng.randf_range(0, 90)
			if i % 3000 == 2999: st[["speed", "lean", "fork_v", "lateral_v"][rng.randi() % 4]] = bad[rng.randi() % 5]
			var r := road.sample(st["s"], st["speed"])
			if rng.randf() < 0.002:
				r[["curvature", "grade", "grade_rate"][rng.randi() % 3]] = bad[rng.randi() % 7]
				fooled = true
			var dt: float = DT if rng.randf() < 0.95 else [0.0, NAN, 0.05, 3.0, -1.0, 1e-7][rng.randi() % 6]
			st = m.step(st, input, r, m._source, dt)
			steps += 1
			var fine := true
			for key: String in st:
				if st[key] is float and not is_finite(st[key]):
					fine = false
			for key: String in most:
				most[key] = maxf(most[key], absf(st[key]))
			# A false slope in the middle of a jump throws the bike up at the full 20 m/s, so 20.4 m
			# is the most it can reach. A jump that saw only the true road must stay low.
			if not fooled: clean_h = maxf(clean_h, st["h"])
			if not st["airborne"]: fooled = false
			if not fine or absf(st["x"]) > 10.001 or st["h"] < 0.0 or st["speed"] < 0.0 or absf(st["lean"]) > 0.7855:
				_check(false, "%s step %d: %s" % [id, i, st])
				break
	print("  %d steps, largest values: %s, highest jump on a true road %.2f m" % [steps, most, clean_h])
	_check(steps >= 100000, "ran every step")
	_check(most["speed"] <= 130.0 and clean_h < 7.0 and most["h"] < 21.0 and most["slide"] <= 0.41 and most["pitch"] < 0.6 and most["accel"] < 60.0, "runaway value")


func _cost() -> void:
	for detail: bool in [true, false]:
		var t := StubTrack.new()
		t.bend = 0.006
		t.amp = 4.0
		var road := Road.new(t, 0.2)
		var models: Array[RideModel] = []
		var states: Array[Dictionary] = []
		for i in 10:
			models.append(_new(Shop.ids()[i % 8], detail))
			states.append(Model.new_state(i * 20.0, 0, 30.0))
		var input := {"throttle": 0.8, "brake": 0.0, "steer": 0.2}
		var chunks: Array[int] = []
		for c in 60:
			var t0 := Time.get_ticks_usec()
			for n in 20:
				for i in 10:
					states[i] = models[i].step(states[i], input, road.sample(states[i]["s"], states[i]["speed"]), models[i]._source, DT)
			chunks.append(Time.get_ticks_usec() - t0)
		chunks.sort()
		var per := chunks[6] / 200.0       # a busy machine only makes this slower, so read the quick runs
		print("  detail %-5s %.1f us a bike step; 10 bikes at 120 Hz = %.2f ms per 60 fps frame, %.1f%% of one core (median %.1f us)" % [detail,
			per, per * 20 / 1000.0, per * 1200 / 10000.0, chunks[30] / 200.0])
		_check(per < 120.0, "too slow")
