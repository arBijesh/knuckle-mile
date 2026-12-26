extends Node
## Fuel, pumps and prices of free roam, and that a race knows nothing of them.
##   godot --headless --fixed-fps 60 --path . scenes/test_fuel.tscn [-- only=stations|ground|range|shop|safe|race]
## Exits 1 on any failure.

const DT := 1.0 / 120.0

var _bad := 0
var _only := ""


func _ready() -> void:
	Save.path = "user://autotest_save.json"
	InputSetup.register()
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("only="):
			_only = a.get_slice("=", 1)
	for part: String in ["stations", "ground", "range", "shop", "safe", "race"]:
		if _only == "" or _only == part:
			await call("_" + part)
	print("FUEL failures: %d" % _bad)
	get_tree().quit(1 if _bad > 0 else 0)


func _check(what: String, ok: bool) -> void:
	_bad += 0 if ok else 1
	print("FUEL %s %s" % ["ok " if ok else "BAD", what])


func _road(id: String, tier: int) -> RoadTrack:
	var t := RoadTrack.new()
	t.create_atmosphere = false
	add_child(t)
	t.build(Venues.get_venue(id), Venues.length_for_tier(tier), Venues.seed_for(id, tier))
	return t


## Two on every road, on level and straight ground, and never too far apart on the lap of free roam.
func _stations() -> void:
	for id: String in Venues.ORDER:
		for tier: int in 3:
			var t := _road(id, tier)
			var text := ""
			var ok := t.stops.size() == 2
			for s: float in t.stops:
				var k := 0.0
				var out := 0.0
				var g := 0.0
				for q: int in 17:
					var at := s - 40.0 + q * 5.0
					k = maxf(k, absf(t.curvature(at)))
					out = maxf(out, -t.curvature(at) * RoadTrack.KEEP)
					g = maxf(g, absf(t.grade(at)))
				var crest := 9999.0
				for c: float in t.crests:
					if c < s:
						crest = minf(crest, s - c)
				var cross := 9999.0
				for c: float in t.crossings:
					cross = minf(cross, absf(c - s))
				ok = ok and k < 1.0 / 180.0 and out < 1.0 / 450.0 and g < (0.085 if id == "cutter" else 0.055) and crest > 110.0 and cross > 54.0 and not t.is_drop(s, int(RoadTrack.KEEP))
				text += " | %d m: bend %d m, outside %d m, slope %.1f%%, crest %d m before, crossing %d m" % [s, 1.0 / maxf(k, 1e-5), 1.0 / maxf(out, 1e-5), g * 100.0, crest, cross]
			if tier == 2 and ok:
				var gap := t.stops[1] - t.stops[0]
				var back := t.length - Race.ROAM_TURN - Race.ROAM_START - gap
				ok = maxf(gap, back) <= 5000.0
				text += " | gaps %d and %d m" % [gap, back]
			_check("%s %d km%s" % [id, t.length / 1000.0, text], ok)
			t.queue_free()
			await get_tree().process_frame


## The land is flat under a station, nothing else stands there, and its own solid parts keep well off the lanes.
func _ground() -> void:
	for id: String in Venues.ORDER:
		var t := _road(id, 2)
		var edge := t.half_width(0.0) + t.shoulder(0.0)
		var worst := 0.0
		var near := 99.0
		var strangers := 0
		var own := 0
		for at: float in t.stops:
			for q: int in 23:
				var s := at - 33.0 + q * 3.0
				var d := 0.5
				while d < RoadsideStops.depth(s - at):
					worst = maxf(worst, absf(t.surface_offset(s, RoadTrack.KEEP * (edge + d)) + RoadsideStops.SINK))
					d += 1.5
			for o: Dictionary in t.obstacles_near(at, 40.0):
				if float(o["x"]) * RoadTrack.KEEP < 0.0:
					continue
				if RoadsideStops.SOLID.any(func(v: Vector3) -> bool: return absf(at + v.x - float(o["s"])) < 0.01 and absf(edge + v.y - absf(float(o["x"]))) < 0.01):
					own += 1
					near = minf(near, absf(float(o["x"])) - float(o["radius"]) - t.half_width(at))
				elif RoadsideStops.on_ground(t, o["s"], o["x"]):
					strangers += 1
					print("  stranger ", o)
		var signs := "" # where the two boards before each station found room
		for at: float in t.stops:
			for back: float in [533.0, 133.0]:
				for o: Dictionary in t.obstacles_near(at - back, 51.0):
					var on := (float(o["s"]) - at + back) / 2.5
					if String(o["kind"]) == "chevron" and absf(on - roundf(on)) < 0.001 and absf(absf(float(o["x"])) - edge - (0.9 if id == "ironside" else 1.5)) < 0.001:
						signs += " %d" % (at - float(o["s"]) - 33.0)
						break
		_check("%s ground: land within %.2f m of level, %d solid parts of its own, nearest %.1f m from the lane, %d other things, boards%s m before" % [id, worst, own, near, strangers, signs],
				worst < 0.12 and own == 2 * RoadsideStops.SOLID.size() and near >= 2.5 and strangers == 0 and signs.split(" ", false).size() == 4
				and int(t.scenery._count.get("sign_fuel_500", 0)) == 2 and int(t.scenery._count.get("sign_fuel_100", 0)) == 2)
		t.queue_free()
		await get_tree().process_frame


## How long a tank lasts: gentle at half, brisk at three quarters of the starter's top speed, and with the throttle open.
func _range() -> void:
	var t := _road("saltpan", 2)
	var times: Dictionary = {}
	var list: Array[Dictionary] = []
	for id: String in Bikes.ids():
		list.append(Bikes.by_id(id))
	# A bike that has neither figures of its own nor an engine in EngineData still works.
	list.append({"id": "unknown", "name": "No figures 125", "engine": "twin", "top_speed": 34.0, "accel": 5.0, "brake": 10.0, "handling": 1.0, "toughness": 0.8, "mass": 118.0})
	for stats: Dictionary in list:
		var row := ""
		for pace: float in [26.0, 38.0, 99.0]:
			var race := Race.new()
			var b := BikeBase.new()
			b.make_visual = false
			b.setup(t, stats, "Test", 100.0, 0.0)
			race.track = t
			race.player = b
			race.police = Police.new()
			var f := Fuel.new(race)
			var clock := 0.0
			var far := 0.0
			while f.level > 0.0 and clock < 3600.0:
				# A real road: he slows for the bends and pulls away again, so the engine works more than at a steady speed.
				var want := pace * (0.72 if fmod(clock, 14.0) < 3.0 else 1.06)
				b.throttle = clampf((want - b.speed) * 0.5 + 0.35, 0.0, 1.0) if b.speed < want + 0.7 else 0.0
				b.brake = clampf((b.speed - want) * 0.1, 0.0, 0.5) if b.speed > want + 3.0 else 0.0
				var was := b.speed
				b.integrate(DT, b.throttle, b.brake, 0.0)
				b.x = 0.0
				b.lateral_v = 0.0
				b.s = 100.0 + fmod(b.s - 100.0, 8000.0)
				far += was * DT
				f.level -= f.burn(b) * DT / f.tank
				clock += DT
			times["%s %d" % [stats["id"], pace]] = clock
			row += " | %s %.1f min, %.1f km" % [{26.0: "gentle", 38.0: "brisk", 99.0: "flat out"}[pace], clock / 60.0, far / 1000.0]
			if pace == 99.0:
				row += " | tank %.1f l, %.0f km/l, full tank %s" % [f.tank, Fuel.kmpl_of(stats, b.chassis()), UIKit.money(ceili(f.tank * Fuel.RUPEES_A_LITRE / UIKit.RUPEES))]
			race.police.free()
			race.free()
			b.free()
		print("FUEL range %-24s%s" % [stats["name"], row])
	var brisk: float = times["ditchdog 38"] / 60.0
	_check("starter, brisk: %.1f minutes" % brisk, brisk > 10.0 and brisk < 12.5)
	_check("gentle lasts longer, flat out shorter", times["ditchdog 26"] > times["ditchdog 38"] * 1.25 and times["ditchdog 99"] < times["ditchdog 38"] * 0.8)
	var least := INF
	for key: String in times:
		if key.ends_with(" 38"):
			least = minf(least, times[key] / 60.0)
	_check("no bike is dry after less than 5 minutes of brisk riding: %.1f" % least, least > 5.0)
	t.queue_free()
	await get_tree().process_frame


func _new_race(venue: String, tier: int, roam: bool) -> Race:
	var race := Race.new()
	race.roaming = roam
	add_child(race)
	race.set_physics_process(false)
	race.setup(venue, tier, 5)
	race.hud = RaceHud.new()
	add_child(race.hud)
	race.hud.bind(race)
	race.phase = "racing"
	return race


func _drop(race: Race) -> void:
	race.hud.queue_free()
	race.queue_free()
	await get_tree().process_frame


## Stands him in the bay of station i.
func _park(race: Race, i: int) -> void:
	var p := race.player
	p.s = race.track.stops[i]
	p.x = RoadTrack.KEEP * (race.track.half_width(p.s) + race.track.shoulder(p.s) + 2.7)
	p.speed = 0.0
	p.invuln = 0.0
	if race.fuel != null:
		p.forecourt = RoadsideStops.LANE
	p.place()


func _run(race: Race, seconds: float) -> void:
	for i in int(seconds / DT):
		race._physics_process(DT)


func _shop() -> void:
	var race := _new_race("saltpan", 3, true)
	var p := race.player
	var f := race.fuel
	_check("a free ride starts full", f.level == 1.0)
	f.level = 0.5
	p.bike_health = 40.0
	p.health = 30.0
	_run(race, 0.1)
	p.health = 100.0
	_run(race, 0.1)
	_check("after a hard fall health comes back to %.0f by itself" % p.health, p.health == Fuel.TIRED)
	_check("no service on the road", not f.serving and not f.buy(0))
	_park(race, 0)
	_run(race, 0.2)
	race.hud._process(0.0)
	_check("panel in the bay", f.serving and race.hud._pump.visible and (p as PlayerBike).hands_busy)
	Save.cash = 1450
	var o := f.offers()
	print("FUEL offers %s" % [o])
	_check("fuel for %s" % UIKit.money(o[0]["cost"]), f.buy(0) and f.level > 0.995 and Save.cash == 1450 - int(o[0]["cost"]))
	var before := Save.cash
	_check("repair for %s" % UIKit.money(o[1]["cost"]), f.buy(1) and p.bike_health == 100.0 and Save.cash == before - int(o[1]["cost"]))
	_check("tea", f.buy(2) and p.health == 100.0 and f.rest == 100.0 and Save.cash == before - int(o[1]["cost"]) - Fuel.TEA)
	_check("nothing twice", not f.buy(0) and not f.buy(1) and not f.buy(2))
	Save.cash = 5
	f.level = 0.05
	f.buy(0)
	_check("for the last ₹200 he gets as much, and at least a quarter: %.0f%%, cash %d" % [f.level * 100.0, Save.cash], f.level >= Fuel.FREE and Save.cash == 0)
	f.level = 0.0
	_check("without money a little free: %s" % f.offers()[0], f.offers()[0]["free"] and f.buy(0) and f.level == Fuel.FREE and Save.cash == 0)
	_check("but not a second time", not f.buy(0))
	_check("no repair without money", not f.buy(1))
	Save.cash = 1450
	# Empty: down to a crawl and on to the pumps, never standing still.
	p.x = RoadTrack.KEEP * 3.0
	p.s = race.track.stops[0] + 300.0
	p.speed = 40.0
	f.level = 0.0
	(p as PlayerBike).input_enabled = true
	Input.action_press("throttle")
	var slowest := INF
	for i in int(40.0 / DT):
		race._physics_process(DT)
		p.x = RoadTrack.KEEP * 3.0
		p.lateral_v = 0.0
		p.invuln = 1.0
		if i > int(20.0 / DT):
			slowest = minf(slowest, p.speed)
	race.hud._process(0.0)
	_check("dry: %.0f to %.0f km/h, '%s'" % [slowest * 3.6, p.speed * 3.6, race.hud._warn.text], slowest * 3.6 > 24.0 and p.speed * 3.6 < 31.0 and race.hud._warn_box.visible)
	Input.action_release("throttle")
	f.level = 0.2
	race.hud._process(0.0)
	_check("low: '%s', '%s'" % [race.hud._warn.text, race.hud._station.text], race.hud._warn.text.begins_with("Low fuel"))
	p.s = race.track.length - 400.0
	race.hud._process(0.0)
	_check("the way leads over the end of the lap: %s" % race.hud._station.text, absf(f.to_next() - (150.0 + race.track.stops[0] - Race.ROAM_START)) < 1.0)
	await _drop(race)


## Two minutes at the pumps of every road, with an officer on his heels, then off again.
func _safe() -> void:
	for id: String in Venues.ORDER:
		for i: int in (2 if id == "ironside" else 1):
			var race := _new_race(id, 3, true)
			var p := race.player
			for at: float in race.track.stops:
				for o in race.police.officers:
					if o.post_s > at - 80.0 and o.post_s < at + 219.0:
						_check("%s: an officer waits at a station" % id, false)
			_park(race, i)
			race.traffic.spread_around(p.s)
			race._spread_riders()
			var o := race.police.officers[0]
			o.duty = Police.Officer.Duty.CHASING
			o.siren_time = 5.0
			o.s = p.s - 60.0
			o.x = 3.0 * RoadTrack.KEEP
			o.speed = 25.0
			var falls := [0]
			var busts := [0]
			p.crashed.connect(func(_c: String) -> void: falls[0] += 1)
			race.police.busted.connect(func(_p: BikeBase) -> void: busts[0] += 1)
			p.was_hit.connect(func(_f: BikeBase, _k: String, _d: float) -> void: falls[0] += 1)
			var near := INF
			var bike_near := INF
			var bust := 0.0
			var gone := 0.0
			for q in int(120.0 / DT):
				race._physics_process(DT)
				bust = maxf(bust, race.police.bust_progress)
				for v: Traffic.Vehicle in race.traffic.between(p.s - 12.0, p.s + 12.0):
					near = minf(near, absf(v.x - p.x) - v.half_wid - CrashSystem.BIKE_HALF_WID if absf(v.s - p.s) < v.half_len + 1.0 else INF)
				for b: BikeBase in race.bikes + (race.police.officers as Array):
					if b != p and absf(b.s - p.s) < 2.0:
						bike_near = minf(bike_near, absf(b.x - p.x))
				if gone == 0.0 and o.duty != Police.Officer.Duty.CHASING:
					gone = q * DT
			_check("%s station %d: stood 2 min, moved %.2f m, %d blows or falls, %d arrests (meter %.2f), nearest vehicle %.1f m, nearest rider %.1f m, officer let go after %.1f s" % [id, i + 1,
					absf(p.s - race.track.stops[i]), falls[0], busts[0], bust, near, bike_near, gone], falls[0] + busts[0] == 0 and bust < 0.05 and near > 1.0 and bike_near > 1.0 and gone < 1.0)
			await _drop(race)


## A race has no gauge, no pumps that serve, and no costs.
func _race() -> void:
	for id: String in ["gullcoast", "ironside"]:
		var race := _new_race(id, 3, false)
		_check("%s race: no fuel in it" % id, race.fuel == null)
		_park(race, 0)
		var cash := Save.cash
		race.player.bike_health = 50.0
		_run(race, 1.0)
		race.hud._process(0.0)
		var hud := race.hud
		_check("no gauge, line, warning or panel", not hud._fuel["row"].visible and not hud._station.visible and not hud._warn_box.visible and not hud._pump.visible)
		_check("the forecourt is closed: x %.1f, nothing bought, bike still at %.0f" % [race.player.x, race.player.bike_health], race.player.forecourt == 0.0 and Save.cash == cash
				and race.player.bike_health <= 50.0 and not (race.player as PlayerBike).hands_busy)
		await _drop(race)
