extends Node
## Numbers for the live riding (BikeBase), to compare one version with another.
##   tools/heavy.sh godot --headless --path . scenes/test_ride.tscn -- [laps]

const DT := 1.0 / 120.0


## Flat road with one bend that never ends, or a straight.
class Plain extends Node3D:
	var k := 0.0
	var length := 1.0e6
	func sample(s: float) -> Transform3D: return Transform3D(Basis.IDENTITY, Vector3(0, 0, -s))
	func curvature(s: float) -> float: return k * smoothstep(100.0, 160.0, s)
	func grade(_s: float) -> float: return 0.0
	func half_width(_s: float) -> float: return 500.0
	func shoulder(_s: float) -> float: return 4.0


func _ready() -> void:
	var plain := Plain.new()
	add_child(plain)
	var laps := OS.get_cmdline_user_args().has("laps")
	for id: String in [] if laps else Bikes.ids():
		_straight(plain, id)
	for id: String in [] if laps else ["ditchdog", "bellwether", "nightjar"]:
		_flick(plain, id)
		for level: String in ["off", "low", "high"]:
			_tap(plain, id, level)
		for level: String in ["off", "low", "high"]:
			_bends(plain, id, level)
	for venue: Dictionary in Venues.all():
		_lap(venue)
	get_tree().quit()


func _bike(track: Node3D, id: String, v: float) -> PlayerBike:
	var b := PlayerBike.new()
	b.make_visual = false
	b.setup(track, Bikes.by_id(id), "", 0.0, 0.0)
	add_child(b)
	b.speed = v
	return b


## Keys: the same ramp as PlayerBike._read_input.
func _go(b: PlayerBike, thr: float, brk: float, key: float) -> void:
	b.throttle = thr
	b.brake = brk
	b.steer = move_toward(b.steer, key, (6.0 if absf(key) > absf(b.steer) and key * b.steer >= 0.0 else 10.0) * DT)
	b.call("integrate", DT, thr, brk, b.steer)


func _straight(track: Plain, id: String) -> void:
	track.k = 0.0
	var b := _bike(track, id, 0.0)
	var t := 0.0
	var t100 := 0.0
	var t160 := 0.0
	var nose := 0.0
	while t < 60.0:
		_go(b, 1.0, 0.0, 0.0)
		t += DT
		nose = maxf(nose, b.pitch)
		t100 = t if t100 == 0.0 and b.speed >= 27.78 else t100
		t160 = t if t160 == 0.0 and b.speed >= 44.44 else t160
	var top := b.speed
	var out := "STRAIGHT %-11s 0-100 %.2f s, 0-160 %.2f s, top %.1f km/h, front lift %.1f deg" % [id, t100, t160, top * 3.6, rad_to_deg(nose)]
	for v: float in [27.78, 50.0]:
		b.speed = v
		for i in 60:
			_go(b, 0.6, 0.0, 0.0)
			b.speed = v
		var from := b.s
		var dive := 0.0
		var front := 0.0
		t = 0.0
		while b.speed > 0.1 and t < 20.0:
			_go(b, 0.0, 1.0, 0.0)
			t += DT
			if b.speed > 5.0:
				dive = maxf(dive, b.fork)
				front = maxf(front, b.load_front)
		out += "; %.0f-0 %.1f m, fork %.0f mm, front load %.2f" % [v * 3.6, b.s - from, dive * 1000.0, front]
	print(out)
	b.speed = 40.0
	b.gear = 6
	for i in 60:
		_go(b, 0.6, 0.0, 0.0)
		b.speed = 40.0
	for i in 120:
		_go(b, 0.0, 0.0, 0.0)
	print("COAST %-11s from 144 km/h, first second: -%.1f km/h, gear %d" % [id, (40.0 - b.speed) * 3.6, b.gear])
	b.free()


## Full key on a straight: how fast the bike rolls over, and how fast it crosses the road.
func _flick(track: Plain, id: String) -> void:
	track.k = 0.0
	for v: float in [15.0, 30.0, 48.0]:
		var b := _bike(track, id, v)
		var roll: Array[float] = []
		var side: Array[float] = []
		var peak := 0.0
		var was := 0.0
		for i in 120:
			_go(b, 0.5, 0.0, 1.0)
			b.speed = v
			roll.append(b.lean)
			side.append(b.x)
			peak = maxf(peak, (b.lateral_v - was) / DT)
			was = b.lateral_v
		var done := roll.find_custom(func(l: float) -> bool: return l >= 0.9 * roll[-1])
		var lane := side.find_custom(func(l: float) -> bool: return l >= 3.0)
		var over: float = roll.max() / roll[-1]
		var held := b.lateral_v
		var from := b.x
		var back := 0
		while absf(b.lean) > 0.1 * roll[-1] and back < 400:
			_go(b, 0.5, 0.0, 0.0)
			b.speed = v
			back += 1
		for i in 240 - back:
			_go(b, 0.5, 0.0, 0.0)
			b.speed = v
		print("FLICK %-11s %3.0f km/h: lean 90%% %.2f s (%.0f deg, peak x%.2f), 3 m over %.2f s, side speed %.1f m/s, side pull %.1f g, upright %.2f s, runs on %.1f m" % [
			id, v * 3.6, done * DT, rad_to_deg(roll[-1]), over, lane * DT, held, peak / 9.81, back * DT, b.x - from])
		b.free()


## What one short tap of a key does: metres moved, and when the bike runs straight again.
func _tap(track: Plain, id: String, level: String) -> void:
	track.k = 0.0
	var out := "TAP %-11s %-4s" % [id, level]
	for v: float in [30.0, 48.0]:
		var b := _bike(track, id, v)
		b.apply_steering_help(level)
		var calm := 0
		for i in 360:
			_go(b, 0.5, 0.0, 1.0 if i < 14 else 0.0)
			b.speed = v
			calm = i if absf(b.lateral_v) > 0.2 else calm
		out += "  %3.0f km/h: %.2f m, straight after %.2f s" % [v * 3.6, b.x, calm * DT]
		b.free()
	print(out)


## Fastest speed at which a full key still holds the line in a bend, and what happens hands off.
func _bends(track: Plain, id: String, level: String) -> void:
	var out := ""
	for r: float in [80.0, 130.0, 200.0]:
		track.k = 1.0 / r
		var top: float = float(Bikes.by_id(id)["top_speed"])
		var best := 0.0
		var drift := 0.0
		var v := 15.0
		while v <= top:
			var b := _bike(track, id, v)
			b.apply_steering_help(level)
			b.s = 200.0
			for i in 360:
				_go(b, 0.7, 0.0, 1.0)
				b.speed = v
			if b.lateral_v >= 0.0:
				best = v
			b.free()
			v += 1.0
		var c := _bike(track, id, 30.0)
		c.apply_steering_help(level)
		c.s = 200.0
		for i in 180:
			_go(c, 0.7, 0.0, 0.0)
			c.speed = 30.0
		drift = c.x
		c.free()
		out += "  R%.0f held to %.0f km/h, hands off %+.1f m" % [r, best * 3.6, drift]
	print("BENDS %-11s %-4s%s" % [id, level, out])


## A whole tier 1 road alone, flat out, with key presses only and the reactions of a person: he sees
## where the bike was 0.2 s ago, thinks where it is heading, and holds a key at least 0.1 s.
func _lap(venue: Dictionary) -> void:
	var road := RoadTrack.new()
	road.create_atmosphere = false
	add_child(road)
	road.build(venue, Venues.length_for_tier(0), Venues.seed_for(venue["id"], 0))
	for ride: Array in [["ditchdog", 0.5], ["ditchdog", 0.7], ["ditchdog", 1.0], ["hairpin", 0.7], ["nightjar", 0.7], ["nightjar", 1.0], ["ditchdog", 0.7, "off"], ["nightjar", 0.7, "off"]]:
		var id: String = ride[0]
		var b := _bike(road, id, 0.0)
		var help: String = ride[2] if ride.size() > 2 else "low"
		b.apply_steering_help(help)
		b.s = 5.0
		b.x = 2.0
		var t := 0.0
		var off := 0.0
		var skid := 0.0
		var flights := [0]
		var held := 0.0
		var swaps := 0
		var last := 0.0
		var seen: Array[float] = []
		var going: Array[float] = []
		var key := 0.0
		var wait := 0.0
		var wide := 0.0
		var stray := 0.0
		b.landed.connect(func(_i: float) -> void: flights[0] += 1)
		while b.s < road.length and t < 400.0:
			seen.append(b.x)
			going.append(b.lateral_v)
			wait -= DT
			if seen.size() > 24 and wait <= 0.0:
				var want := 2.0 - seen[-25] - going[-25] * float(ride[1]) + road.curvature(b.s + b.speed * 0.5) * b.speed * b.speed * 0.13
				var was := key
				key = 0.0 if absf(want) < (0.6 if key != 0.0 else 1.1) else signf(want)
				wait = 0.1 if key != was else 0.0
			stray += pow(b.x - 2.0, 2.0) * DT
			wide = maxf(wide, absf(b.x - 2.0) if b.s > 100.0 else 0.0)
			swaps += 1 if key != 0.0 and key != last else 0
			last = key
			held += absf(b.steer) * DT
			_go(b, 1.0, 0.0, key)
			t += DT
			off += DT if b.off_road > 0.1 else 0.0
			skid += DT if b.slip > 0.2 else 0.0
		print("LAP %-10s %-9s help %-4s care %.1f: %.2f s, off road %.1f s, sliding %.1f s, flights %d, key presses %d, steering %.1f s, from line %.2f m, at most %.1f m, finite %s" % [venue["id"], id, help, ride[1], t, off, skid, flights[0], swaps, held, sqrt(stray / t), wide, is_finite(b.x + b.speed + b.lean + b.fork)])
		b.free()
	road.free()
