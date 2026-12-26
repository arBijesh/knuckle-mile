extends Node
## Engine and gearbox of every bike in the shop, on a flat straight:
##   tools/heavy.sh godot --headless --path . scenes/test_drive.tscn
## Prints times, distances and every upshift, then checks them. Exits with code 1 if a check fails.

const DT := 1.0 / 120.0
const KMH := 3.6

var _failed := 0


class Plain extends Node3D:
	var length := 1.0e6
	var edge := 500.0
	func sample(s: float) -> Transform3D: return Transform3D(Basis.IDENTITY, Vector3(0, 0, -s))
	func curvature(_s: float) -> float: return 0.0
	func grade(_s: float) -> float: return 0.0
	func half_width(_s: float) -> float: return edge
	func shoulder(_s: float) -> float: return 4.0


func _ready() -> void:
	var road := Plain.new()
	add_child(road)
	var was := {}
	for id: String in Bikes.ids():
		was = _run(road, id, was)
	for id: String in Bikes.ids():
		_coast(road, id)
	for id: String in Bikes.ids():
		_cruise(road, id)
	_others(road)
	for id: String in ["ditchdog", "suzhal", "kaalai", "kaapi"]:
		_sound(road, id)
	_revs_of_belt(road, "theni")
	road.edge = 6.0
	_verge(road)
	_cost(road)
	print("\nRESULT: ", "all checks passed" if _failed == 0 else "%d checks FAILED" % _failed)
	get_tree().quit(1 if _failed > 0 else 0)


func _check(ok: bool, text: String) -> void:
	if not ok:
		_failed += 1
		print("  FAIL ", text)


func _bike(road: Node3D, id: String, v: float) -> BikeBase:
	var b := BikeBase.new()
	b.make_visual = false
	b.setup(road, Bikes.by_id(id), "", 0.0, 0.0)
	add_child(b)
	b.speed = v
	return b


func _rpm(b: BikeBase) -> float:
	return b.rpm() if b.has_method("rpm") else -1.0


## Flat out from rest, then one full stop from 100 km/h.
func _run(road: Node3D, id: String, last: Dictionary) -> Dictionary:
	var b := _bike(road, id, 0.0)
	var t := 0.0
	var at := {60: 0.0, 100: 0.0, 160: 0.0, 200: 0.0}
	var mile := 0.0
	var mile_v := 0.0
	var most := 0.0
	var ups: Array[String] = []
	var gear := 1
	var before := 0.0
	var low := 1.0e9
	b.throttle = 1.0
	while t < 90.0:
		var v := b.speed
		var r := _rpm(b)
		b.step(DT)
		t += DT
		most = maxf(most, (b.speed - v) / DT)
		for k: int in at:
			if at[k] == 0.0 and b.speed * KMH >= k:
				at[k] = t
		if mile == 0.0 and b.s >= 402.3:
			mile = t
			mile_v = b.speed
		if b.gear != gear:
			before = r
			low = 1.0e9
			ups.append("%d>%d %.0f km/h %.0f" % [gear, b.gear, b.speed * KMH, r])
			gear = b.gear
			for i in 24:                    # the revs once the next gear has hold
				b.step(DT)
				t += DT
				low = minf(low, _rpm(b))
			ups[-1] += "/%.0f rpm" % low
			_check(before < 0.0 or low < before * 0.93, "%s: revs drop at the change into gear %d" % [id, gear])
	var top := b.speed
	var p := b.chassis()
	print("DRIVE %-11s 0-60 %.2f  0-100 %.2f  0-160 %.2f  0-200 %.2f s  quarter mile %.2f s at %.0f km/h  top %.1f (shop %.1f) km/h  most %.1f m/s2" % [
		id, at[60], at[100], at[160], at[200], mile, mile_v * KMH, top * KMH, float(b.stats["top_speed"]) * KMH, most])
	print("      upshifts: ", ",  ".join(ups))
	b.speed = 100.0 / KMH
	b.throttle = 0.6
	for i in 90:
		b.step(DT)
		b.speed = 100.0 / KMH
	b.throttle = 0.0
	b.brake = 1.0
	var from := b.s
	while b.speed > 0.05:
		b.step(DT)
	var stop := b.s - from
	var best := 0.0                       # revs with the most pull
	for i in 51:
		best = i / 50.0 if p.torque_at(i / 50.0) > p.torque_at(best) else best
	var third := p.gear_top[2]
	print("      100-0 %.1f m, back in gear %d; %.0f kW at the wheel, engine tuned x%.3f, most torque at %.0f rpm; pull in 3rd at 30%% revs %.1f, best %.1f, limiter %.1f m/s2" % [
		stop, b.gear, p.power_kw, p.tune, best * p.limiter, p.drive_at(2, third * 0.3), p.drive_at(2, third * best), p.drive_at(2, third)])
	_check(absf(p.tune - 1.0) < 0.03, id + ": its own figures reach the shop's top speed")
	_check(p.drive_at(2, third * best) > 1.2 * p.drive_at(2, third * 0.3) and p.drive_at(2, third) < 0.88 * p.drive_at(2, third * best), id + ": pull swells to the best revs and falls after")
	_check(p.drive_at(5, 16.7) < 0.5 * p.drive_at(1, 16.7), id + ": a high gear at low speed bogs")
	b.free()
	var strong := id in ["suzhal", "lightkeeper", "nightjar"]
	var small := id in ["theni", "kaalai"]
	var belt := bool(EngineData.BIKES[id].get("belt", false))
	_check(absf(top / float(Bikes.by_id(id)["top_speed"]) - 1.0) < 0.012, id + ": top speed is the shop's")
	_check(at[100] > (2.9 if strong else 3.1) and at[100] < (3.55 if strong else (11.0 if small else 7.0)), id + ": 0-100 in a real range")
	_check(stop > 36.0 and stop < 45.5, id + ": 100-0 in a real range")
	_check(most < 12.0, id + ": no more pull than the front wheel allows")
	_check(ups.size() == (0 if belt else 5), id + (": a belt never changes gear" if belt else ": five upshifts, no more"))
	_check(last.is_empty() or mile < last["mile"], id + ": quicker over a quarter mile than the bike below it")
	return {"mile": mile}


## Closed throttle: strong in a low gear at high revs, mild in top.
func _coast(road: Node3D, id: String) -> void:
	var out := "COAST %-11s from 100 km/h:" % id
	for g: int in [2, 3, 6]:
		var b := _bike(road, id, 0.0)
		b.speed = 100.0 / KMH
		b.gear = g
		var from := b.speed
		var n := 0
		while n < 60 and b.gear == g:
			b.step(DT)
			n += 1
		var a := (from - b.speed) / (n * DT)
		if b.chassis().belt:
			_check(a > 1.0 and a < 2.4, id + ": engine braking through the belt")
		elif n > 20:
			_check(a > (1.8 if g == 2 else 1.2) and a < (3.3 if g == 2 else (2.8 if g == 3 else 1.9)), "%s: engine braking in gear %d" % [id, g])
		out += "  gear %d -%.2f m/s2 (%.2f s)" % [g, a, n * DT]
		b.free()
	print(out)


## A rider holding a speed the way rivals do: the gearbox must come to rest.
func _cruise(road: Node3D, id: String) -> void:
	var worst := 0
	var where := 0.0
	var out := ""
	var top := float(Bikes.by_id(id)["top_speed"])
	for i in 24:
		var want := lerpf(6.0, top * 0.97, i / 23.0)
		var b := _bike(road, id, want)
		var n := [0]
		for k in 120 * 14:
			var aim := want + 0.8 * sin(k * DT * 1.3)
			var gap := aim - b.speed
			b.throttle = clampf(0.72 + gap * 0.5, 0.0, 1.0) if gap > -1.2 else 0.0
			b.brake = 0.0 if gap > -1.2 else clampf(-gap / 4.0, 0.1, 1.0)
			b.step(DT)
			if k == 480:
				b.gear_changed.connect(func(_g: int) -> void: n[0] += 1)
		if n[0] > worst:
			worst = n[0]
			where = want
		if i % 6 == 5:
			out += "  %.0f km/h gear %d %.0f rpm" % [want * KMH, b.gear, _rpm(b)]
		b.free()
	print("HOLD  %-11s%s; at most %d changes in 10 s (at %.0f km/h)" % [id, out, worst, where * KMH])
	_check(worst <= 2, id + ": no hunting between gears")


## The engine that is heard: does its note fall by the step between the gears?
func _sound(road: Node3D, id: String) -> void:
	var b := _bike(road, id, 0.0)
	var e := EngineAudio.new()
	b.add_child(e)
	e.setup(b)
	e.set_process(false)
	b.throttle = 1.0
	var out := "SOUND %-11s" % id
	var gear := 1
	var t := 0.0
	var wait := 0.0
	var from := 0.0
	while t < 14.0:
		var was := e.rpm
		b.step(DT)
		e._read_bike()
		e._crank(DT)
		t += DT
		if b.gear != gear:
			gear = b.gear
			from = was
			wait = 0.2
		if wait > 0.0:
			wait -= DT
			if wait <= 0.0:
				var step := b.chassis().gear_top[gear - 2] / b.chassis().gear_top[gear - 1]
				out += "  into %d: x%.2f (gears x%.2f)" % [gear, e.rpm / from, step]
				_check(absf(e.rpm / from - step) < 0.06, "%s: the note into gear %d" % [id, gear])
	print(out)
	b.free()


## Flat out the engine of a scooter runs up at once and then stays near its best revs while the speed grows.
func _revs_of_belt(road: Node3D, id: String) -> void:
	var b := _bike(road, id, 0.0)
	b.throttle = 1.0
	var out := "BELT  %-11s" % id
	var low := 1.0e9
	var high := 0.0
	for i in 120 * 20:
		b.step(DT)
		if i % 240 == 119:
			out += "  %.0f km/h %.0f rpm" % [b.speed * KMH, _rpm(b)]
		if b.speed > 14.0:
			low = minf(low, _rpm(b))
			high = maxf(high, _rpm(b))
	_check(low > 0.80 * b.chassis().limiter and high < 0.97 * b.chassis().limiter, id + ": the revs stay near the best while it gains speed")
	b.throttle = 0.25
	for i in 120 * 6:
		b.step(DT)
	out += "; rolling on a little gas %.0f km/h %.0f rpm" % [b.speed * KMH, _rpm(b)]
	print(out)
	b.free()


## Bikes without shop figures: the law's, geared to catch the player's, and a made-up one.
func _others(road: Node3D) -> void:
	var law: Dictionary = load("res://scripts/ai/police.gd").STATS.duplicate()
	for st: Dictionary in [law.merged({"top_speed": 60.7}, true), law.merged({"top_speed": 92.7}, true), {"id": "made up", "top_speed": 80.0}]:
		var b := BikeBase.new()
		b.make_visual = false
		b.setup(road, st, "", 0.0, 0.0)
		add_child(b)
		b.throttle = 1.0
		var t := 0.0
		var t100 := 0.0
		var t200 := 0.0
		while t < 90.0:
			b.step(DT)
			t += DT
			t100 = t if t100 == 0.0 and b.speed * KMH >= 100.0 else t100
			t200 = t if t200 == 0.0 and b.speed * KMH >= 200.0 else t200
		print("OTHER %-11s 0-100 %.2f  0-200 %.2f s  top %.1f (asked %.1f) km/h, tuned x%.2f, air drag %.2f m2" % [st["id"], t100, t200, b.speed * KMH, float(st["top_speed"]) * KMH, b.chassis().tune, b.chassis().cda])
		_check(absf(b.speed / float(st["top_speed"]) - 1.0) < 0.012, "%s: reaches its top speed" % st["id"])
		b.free()


## Off the edge of the road and on to the end of the verge.
func _verge(road: Node3D) -> void:
	for id: String in ["ditchdog", "nightjar"]:
		var out := "VERGE %-11s at 35 m/s, slowing by metres off the road:" % id
		for beyond: float in [-0.1, 0.1, 0.3, 0.6, 1.0, 1.5, 2.5]:
			var b := _bike(road, id, 35.0)
			b.throttle = 0.5
			for i in 60:
				b.x = 6.0 + beyond
				b.lateral_v = 0.0
				b.speed = 35.0
				b.step(DT)
			out += "  %.1f: %.1f" % [beyond, (b.speed - 35.0) / DT]
			_check(beyond > 0.15 or b.speed - 35.0 > -0.8 * DT, "the first hand's breadth of dirt is hardly felt")
			b.free()
		print(out)
	for v: float in [2.0, 4.0, 8.0]:
		var b := _bike(road, "ditchdog", 25.0)
		b.x = 9.0
		b.throttle = 0.5
		b.lateral_v = v
		var most := 0.0
		var hard := 0.0
		var spark := 0
		var was := v
		for i in 240:
			b.step(DT)
			hard = maxf(hard, absf(b.lateral_v - was) / DT)
			was = b.lateral_v
			most = maxf(most, b.x)
			spark += 1 if b.x > 10.0 - 0.05 else 0
			b.steer = 1.0 if v == 4.0 else 0.0
		print("EDGE  drifting out at %.0f m/s: furthest %.2f of 10 m, hardest %.0f m/s2, at the edge %.2f s, speed %.1f" % [v, most, hard, spark * DT, b.speed])
		_check(most < 10.35 and hard < 200.0 and (v < 4.0 or spark > 0), "the edge holds him and still throws sparks")
		b.free()


func _cost(road: Node3D) -> void:
	var b := _bike(road, "nightjar", 40.0)
	b.throttle = 1.0
	var from := Time.get_ticks_usec()
	for i in 20000:
		b.integrate(DT, 1.0, 0.0, 0.1)
	print("COST  %.1f us a step" % ((Time.get_ticks_usec() - from) / 20000.0))
	b.free()
