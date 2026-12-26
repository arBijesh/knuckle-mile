class_name CrashSystem
extends Node
## Works out what happens when bikes meet traffic, solid scenery, each other or the ground.
## Runs in road space (s, x, h), so it needs no physics bodies. Race calls tick(dt) after stepping.

signal takedown(by: BikeBase, victim: BikeBase, cause: String)
signal hit_stop(seconds: float, pos: Vector3)
signal shake(strength: float, pos: Vector3)
## Fed to Fx.spawn(kind, pos, normal, strength).
## kind is always one that Fx knows: crash, scrape, bump, debris, dust, skid, landing.
signal impact(kind: String, pos: Vector3, normal: Vector3, strength: float)

const BIKE_HALF_LEN := 0.95
const BIKE_HALF_WID := 0.32
const VEHICLE_CRASH := 7.0      ## closing speed with a vehicle that brings a rider down
const SOLID_CRASH := 8.0
const BIKE_CRASH := 17.0
const NUDGE := 25.0             ## m/s^2 at most that one bike gets from running into another, more once the metal meets
const HARD_LANDING := 25.0      ## fall speed in m/s that gives full landing effects
## A straight landing is always survivable. Sideways motion and wobble are what throw a rider.
const CROOKED_LANDING := 15.0
const VAULT := 2.3              ## metres; over anything lower a rider is thrown, against anything taller he stops
const BARS := 0.80              ## metres between two upright bikes whose bars just touch
const LEANING := 0.65           ## metres more, at most, when one leans over into the other
const SHOVE_CREDIT := 3.0       ## seconds a shove counts toward a takedown

var track: Node3D
var bikes: Array[BikeBase] = []
var traffic: Traffic
var combat: Combat
var stats: Dictionary = {"crashes": {}, "causes": {}, "takedowns": 0, "landings": []}
var _credit: Dictionary = {}    # victim -> {by, t}
var _fx_wait: Dictionary = {}   # bike -> seconds
var _smashed: Dictionary = {}   # broken post key -> true


func setup(new_track: Node3D, new_bikes: Array[BikeBase], new_traffic: Traffic, new_combat: Combat) -> void:
	track = new_track
	bikes = []
	traffic = new_traffic
	combat = new_combat
	for b: BikeBase in new_bikes:
		add_bike(b)
	combat.landed.connect(func(a: BikeBase, v: BikeBase, _k: String, _p: Vector3) -> void:
		_credit[v] = {"by": a, "t": SHOVE_CREDIT})


func add_bike(b: BikeBase) -> void:
	if bikes.has(b):
		return
	bikes.append(b)
	b.crashed.connect(_on_crashed.bind(b))
	b.landed.connect(_on_landed.bind(b))


func tick(dt: float) -> void:
	for v: BikeBase in _credit.keys():
		_credit[v]["t"] -= dt
		if _credit[v]["t"] <= 0.0:
			_credit.erase(v)
	for b: BikeBase in bikes:
		_fx_wait[b] = maxf(0.0, float(_fx_wait.get(b, 0.0)) - dt)
		if b.state == BikeBase.State.FINISHED and traffic != null:
			_roll_past_traffic(b)
		if b.state == BikeBase.State.CRASHED:
			if absf(b.speed) > 4.0 and absf(b.lean) > 1.2:     # pegs and bars grind along the road, or plough the verge
				var f: Transform3D = track.sample(b.s)
				var paved: bool = absf(b.x) < track.half_width(b.s)
				_puff(b, "scrape" if paved else "dust", f * Vector3(b.x + b.crash_side * 0.3, 0.05, 0.0), f.basis.y, clampf(absf(b.speed) / 35.0, 0.15, 0.8))
			if traffic != null:
				_slide_into_traffic(b)
		if not up(b):
			continue
		if traffic != null:
			_against_traffic(b, dt)
		if up(b):
			_against_scenery(b, dt)
	_against_bikes(dt)


## Every contact is judged here and nowhere else, so ImpactModel.resolve() can take over.
## contact: with ("vehicle"|"solid"|"bike"), end_on, closing (m/s), overlap (m), into (sideways m/s),
## mass_a, mass_b (kg). Returns "glance", "wobble" or "crash".
func resolve(contact: Dictionary) -> String:
	var closing: float = contact["closing"]
	var overlap: float = contact["overlap"]
	match contact["with"]:
		"vehicle":
			if contact["end_on"] and overlap > 0.22:
				return "crash" if closing > VEHICLE_CRASH else "wobble"
			return "crash" if float(contact["into"]) > 5.5 else "glance"
		"solid":
			return "crash" if closing > SOLID_CRASH and overlap > 0.18 else "glance"
	return "crash" if closing > BIKE_CRASH else "wobble"


## Every collision that brings a rider down starts here, so CrashRig can take over.
## impulse is in the road frame: x right, y up, -z forward, m/s.
func start_crash(b: BikeBase, impulse: Vector3, cause: String) -> void:
	b.crash(impulse, cause)


static func bike_mass(b: BikeBase) -> float:
	return float(b.stats.get("mass", 180.0)) + 85.0


func up(b: BikeBase) -> bool:
	return b.state == BikeBase.State.RIDING or b.state == BikeBase.State.AIRBORNE


func _against_traffic(b: BikeBase, dt: float) -> void:
	for v: Traffic.Vehicle in traffic.between(b.s - 1.5, b.s + 1.5):
		if b.h > v.height * 0.9:
			continue
		var ds: float = v.s - b.s
		var dx: float = b.x - v.x
		var pen_s: float = v.half_len + BIKE_HALF_LEN - absf(ds)
		var pen_x: float = v.half_wid + BIKE_HALF_WID - absf(dx)
		if pen_s <= 0.0 or pen_x <= 0.0:
			continue
		var side: float = signf(dx) if dx != 0.0 else 1.0
		var closing: float = (b.speed - v.vel()) * signf(ds)
		var pos: Vector3 = track.sample(b.s) * Vector3(b.x - side * 0.3, b.h + 0.7, 0.0)
		var normal: Vector3 = track.sample(b.s).basis.x * side
		if b.protected:
			b.x = v.x + side * (v.half_wid + BIKE_HALF_WID)
			continue
		# Seen from the front, a shallow overlap is a graze; anything deeper is a real impact.
		var end_on: bool = pen_s < absf(b.speed - v.vel()) * dt * 2.0 + 0.35
		var into: float = -b.lateral_v * side
		var outcome: String = resolve({"with": "vehicle", "end_on": end_on, "closing": closing, "overlap": pen_x,
				"into": into, "mass_a": bike_mass(b), "mass_b": v.mass_kg})
		if end_on and outcome == "crash":
			traffic.struck(v, clampf(closing / 40.0, 0.0, 1.0), b.s, b.x, closing)
			impact.emit("debris", pos, track.sample(b.s).basis.z, clampf(closing / 45.0, 0.2, 1.0))
			# The bike is stopped by the vehicle and falls beside it. He flies on over a car with what is left of
			# his speed; against a truck he stops as well.
			var other: float = v.vel()
			var tall: bool = v.height > VAULT
			var keep: float = clampf(other, -6.0, 40.0) if tall else maxf(other, 0.0) + (b.speed - maxf(other, 0.0)) * 0.28
			start_crash(b, Vector3(side * 3.0, 0.8 if tall else 2.6 + closing * 0.05, b.speed - keep), "traffic")
			b.s = v.s - signf(ds) * (v.half_len + BIKE_HALF_LEN)
			b.speed = clampf(other, -6.0, 40.0) * 0.9
			b.lateral_v = side * 5.0
			b.clear_x = v.x + side * (v.half_wid + 0.95)
			b.clear_side = side
			return
		if end_on and closing > 0.0 and pen_x > 0.22:
			if closing > 3.0:
				traffic.mark(v, b.s, b.x, closing, true)
			b.speed = maxf(0.0, v.vel())
			b.s = v.s - signf(ds) * (v.half_len + BIKE_HALF_LEN)
			_puff(b, "bump", pos, normal, 0.3)
			# Slide along the bumper so a rider never sits wedged behind a stopped vehicle.
			b.x += side * 1.2 * dt
			continue
		# Along the flank: scrape, get pushed off, and go down if driven hard into it.
		if into > 1.5 or absf(closing) > 6.0:
			traffic.mark(v, b.s, b.x, maxf(into * 1.6, 0.0), false)
		b.x = v.x + side * (v.half_wid + BIKE_HALF_WID)
		if outcome == "crash":
			start_crash(b, Vector3(side * 3.0, 1.5, 0.0), "traffic")
			return
		b.lateral_v = side * maxf(0.6, absf(b.lateral_v) * 0.25)
		b.speed = move_toward(b.speed, maxf(0.0, v.vel()), 9.0 * dt)
		_puff(b, "scrape", pos, normal, clampf(absf(b.speed - v.vel()) / 40.0, 0.2, 1.0))
		_wear(b, 5.0 * dt)
		if not up(b):
			return


## Someone already down slides into a vehicle: it stops him, he goes on at its pace and ends beside it.
func _slide_into_traffic(b: BikeBase) -> void:
	for rider: bool in [true, false]:
		var at_s: float = b.rider_s if rider else b.s
		var at_x: float = b.rider_x if rider else b.x
		var v_s: float = b.rider_speed if rider else b.speed
		for v: Traffic.Vehicle in traffic.between(at_s - 0.6, at_s + 0.6):
			var dx: float = at_x - v.x
			var closing: float = (v_s - v.vel()) * signf(v.s - at_s)
			if absf(dx) > v.half_wid + 0.25 or closing < 1.0 or b.thrown_past(rider, v.height > VAULT) or (b.rider_h if rider else b.h) > v.height * 0.6:
				continue
			var side: float = signf(dx) if dx != 0.0 else 1.0
			b.block_slide(rider, clampf(v.vel(), -6.0, 40.0) * 0.9, v.x + side * (v.half_wid + (0.7 if rider else 0.95)))
			if not rider and closing > 3.0:
				traffic.struck(v, clampf(closing / 40.0, 0.0, 1.0), at_s, at_x, closing)
				impact.emit("bump", track.sample(at_s) * Vector3(at_x, 0.4, 0.0), track.sample(at_s).basis.z, clampf(closing / 30.0, 0.2, 1.0))


## A finished bike is only coasting: it slows behind vehicles and slides along them, and never crashes.
func _roll_past_traffic(b: BikeBase) -> void:
	for v: Traffic.Vehicle in traffic.between(b.s - 1.5, b.s + 12.0):
		var ds: float = v.s - b.s
		var pen_x: float = v.half_wid + BIKE_HALF_WID - absf(b.x - v.x)
		var gap: float = absf(ds) - v.half_len - BIKE_HALF_LEN
		if pen_x <= 0.0 or b.h > v.height * 0.9:
			continue
		var side: float = signf(b.x - v.x) if b.x != v.x else 1.0
		if gap < 0.0:
			b.x += side * minf(pen_x, 0.12)
			if ds > 0.0:
				b.speed = minf(b.speed, maxf(2.0, v.vel()))
		elif ds > 0.0:
			b.speed = minf(b.speed, maxf(0.0, v.vel()) + gap * 3.0)


## Wear that is not a crash. At zero the bike is finished, so it goes down and BikeBase reports the wreck.
func _wear(b: BikeBase, amount: float) -> void:
	b.bike_health = maxf(0.0, b.bike_health - amount)
	if b.bike_health <= 0.0:
		start_crash(b, Vector3(0.0, 1.0, 0.0), "wrecked")


func _against_scenery(b: BikeBase, dt: float) -> void:
	# On the pavement there is nothing solid to hit.
	if absf(b.x) < track.half_width(b.s) - 0.6:
		return
	# At the edge of the course: along the rail with sparks, else dirt flies.
	var out: float = signf(b.x)
	if b.state == BikeBase.State.RIDING and b.speed > 4.0 and absf(b.x) > track.half_width(b.s) + track.shoulder(b.s) - 0.05 + b.forecourt:
		var f: Transform3D = track.sample(b.s)
		var rail: bool = track.has_method("has_guardrail") and track.has_guardrail(b.s, int(out))
		_puff(b, "scrape" if rail else "dust", f * Vector3(b.x + out * 0.3, 0.55 if rail else 0.05, 0.0), f.basis.x * -out, clampf(b.speed / 45.0, 0.2, 0.8))
	for o: Dictionary in track.obstacles_near(b.s, 4.0 + b.speed * dt):
		var ds: float = float(o["s"]) - b.s
		var dx: float = b.x - float(o["x"])
		var r: float = float(o["radius"])
		if absf(ds) > r + BIKE_HALF_LEN * 0.6 + b.speed * dt * 0.5 or absf(dx) > r + BIKE_HALF_WID or b.h > 1.6:
			continue
		var side: float = signf(dx) if dx != 0.0 else 1.0
		var frame: Transform3D = track.sample(b.s)
		var pos: Vector3 = frame * Vector3(b.x, b.h + 0.6, 0.0)
		if bool(o.get("breakable", false)):
			var key: String = "%.1f/%.1f" % [o["s"], o["x"]]
			if _smashed.has(key):
				continue
			_smashed[key] = true
			b.speed *= 0.985        # a thin post snaps off at the foot
			impact.emit("debris", pos, frame.basis.z, 0.4)
			shake.emit(0.3, pos)
			if track.has_method("break_obstacle"):
				track.break_obstacle(o)
			_wear(b, 2.0)
			if not up(b):
				return
			continue
		if b.protected:
			b.x = float(o["x"]) + side * (r + BIKE_HALF_WID + 0.05)
			continue
		var graze: bool = absf(dx) > r + BIKE_HALF_WID - 0.18
		if resolve({"with": "solid", "end_on": true, "closing": b.speed, "overlap": r + BIKE_HALF_WID - absf(dx),
				"into": 0.0, "mass_a": bike_mass(b), "mass_b": INF}) == "crash":
			start_crash(b, Vector3(side * 2.0, 1.6 + b.speed * 0.05, b.speed * 0.72), "obstacle")
			b.speed *= 0.12
			return
		b.x = float(o["x"]) + side * (r + BIKE_HALF_WID + 0.05)
		b.lateral_v = side * 1.0
		b.speed *= 0.9 if graze else 0.4
		_puff(b, "scrape", pos, frame.basis.x * side, 0.5)


func _against_bikes(dt: float) -> void:
	for i: int in bikes.size():
		var a: BikeBase = bikes[i]
		if not up(a) or a.protected:
			continue
		for j: int in range(i + 1, bikes.size()):
			var b: BikeBase = bikes[j]
			if absf(a.s - b.s) > 2.0 or absf(a.x - b.x) > BARS + LEANING or not up(b) or b.protected:
				continue
			if absf(a.h - b.h) > 1.1:
				continue
			_pair(a, b, dt)


func _pair(a: BikeBase, b: BikeBase, dt: float) -> void:
	var rear: BikeBase = a if a.s < b.s else b
	var front: BikeBase = b if a.s < b.s else a
	var ds: float = front.s - rear.s
	var dx: float = b.x - a.x
	var closing: float = rear.speed - front.speed
	var pos: Vector3 = (a.global_position + b.global_position) * 0.5 + Vector3.UP * 0.6
	var ma: float = bike_mass(a)
	var mb: float = bike_mass(b)
	if ds > (1.45 if closing < 1.0 else 0.6) and absf(dx) < 0.45 and closing > 0.0:
		if resolve({"with": "bike", "end_on": true, "closing": closing, "overlap": 0.72 - absf(dx), "into": 0.0,
				"mass_a": bike_mass(rear), "mass_b": bike_mass(front)}) == "crash":
			start_crash(rear, Vector3(signf(rear.x - front.x) * 2.0, 1.5, 0.0), "bike")
			return
		# Tyre and springs give way: the push takes about a tenth of a second and unsettles both.
		var share: float = bike_mass(rear) / (ma + mb)
		var part: float = minf(closing * dt / 0.10, NUDGE * (1.0 + 5.0 * clampf(1.75 - ds, 0.0, 1.0)) * dt / maxf(share, 1.0 - share))
		rear.speed -= part * (1.0 - share)
		front.speed += part * share * 0.6
		for b2: BikeBase in [rear, front]:
			b2.wobble = minf(1.2, b2.wobble + part * 0.02)
		if ds < 1.95:
			rear.s -= minf(1.95 - ds, 3.0 * dt)
		if closing > 3.0 and float(_fx_wait.get(rear, 0.0)) <= 0.0:
			_puff(rear, "bump", pos, Vector3.UP, clampf(closing / BIKE_CRASH, 0.1, 1.0))
			_fx_wait[rear] = 0.35      # one contact, one sound
		if ds > 1.45:
			return
	# Bar to bar: push apart, the lighter bike further.
	# A rider hanging into the bend needs the room of his body, not of his wheels.
	var dir: float = signf(dx) if dx != 0.0 else 1.0
	var over: float = clampf((sin(a.lean) - sin(b.lean)) * dir * 0.95, 0.0, LEANING)
	var pen: float = BARS + over - absf(dx)
	if pen <= 0.0:
		return
	var hard: float = clampf((BARS - absf(dx)) / 0.10, 0.0, 1.0)       # shoulders give, bars do not
	var rate: float = minf(pen, lerpf(2.2, 4.0, hard) * dt)
	a.x -= dir * rate * mb / (ma + mb)
	b.x += dir * rate * ma / (ma + mb)
	var toward: float = (a.lateral_v - b.lateral_v) * dir
	if toward > 0.0:
		var back: float = lerpf(0.5, 1.2, hard)
		a.lateral_v -= dir * toward * back * mb / (ma + mb)
		b.lateral_v += dir * toward * back * ma / (ma + mb)
		if toward > 1.5 and hard > 0.0:
			_puff(a, "scrape", pos, Vector3.UP, clampf(toward / 6.0, 0.1, 1.0))


func _on_landed(fall: float, b: BikeBase) -> void:
	if fall < 1.2:                       # set down so gently that nobody hears or feels it
		return
	var twist: float = absf(b.lateral_v) * 1.1 + b.wobble * 4.0
	(stats["landings"] as Array).append(Vector2(fall, twist))
	var f: Transform3D = track.sample(b.s)
	var pos: Vector3 = f * Vector3(b.x, 0.05, 0.0)
	impact.emit("landing", pos, f.basis.y, clampf(fall / HARD_LANDING, 0.1, 1.0))
	if b.is_player:
		shake.emit(clampf(fall / HARD_LANDING, 0.1, 1.0), pos)
	# Sideways landings are the ones that throw riders off.
	if up(b) and not b.protected and fall > 7.0 and fall * 0.35 + twist > CROOKED_LANDING:
		start_crash(b, Vector3(b.lateral_v * 0.5, 1.0, 0.0), "landing")


func _on_crashed(cause: String, b: BikeBase) -> void:
	stats["crashes"][b.rider_name] = int(stats["crashes"].get(b.rider_name, 0)) + 1
	stats["causes"][cause] = int(stats["causes"].get(cause, 0)) + 1
	combat.drop_weapon(b)
	var f: Transform3D = track.sample(b.s)
	var pos: Vector3 = f * Vector3(b.x, 0.4, 0.0)
	var k: float = clampf(b.speed / 45.0, 0.3, 1.0)
	impact.emit("crash", pos, f.basis.y, k)
	impact.emit("skid" if absf(b.x) < track.half_width(b.s) else "dust", pos, f.basis.y, k)
	shake.emit(1.0 if b.is_player else 0.4, pos)
	if _credit.has(b):
		stats["takedowns"] += 1
		takedown.emit(_credit[b]["by"], b, cause)
		_credit.erase(b)
	if b.is_player:
		hit_stop.emit(Combat.HEAVY_STOP, pos)


## Contact effects are rate limited: a long scrape is a stream of puffs, not one every step.
func _puff(b: BikeBase, kind: String, pos: Vector3, normal: Vector3, strength: float) -> void:
	if float(_fx_wait.get(b, 0.0)) > 0.0:
		return
	_fx_wait[b] = 0.06
	impact.emit(kind, pos, normal, strength)
