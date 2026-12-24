class_name ImpactModel
extends RefCounted
## Impact maths: two bodies, one contact, momentum in and momentum out. Pure functions, no scene access.
##
## All vectors are in the road frame used by BikeBase.crash(): x right, y up, z back (forward is -z), m/s.
## A body is a Dictionary; make one with bike(), vehicle() or prop():
##   kind "bike"|"vehicle"|"solid"|"rail"|"post", mass (kg, INF = fixed), vel: Vector3, inertia (yaw, kg m^2),
##   stability (1 = average), wobble (current 0..1.2), break_j (J a post absorbs when it snaps, 0 = unbreakable).
## A contact is {normal: unit Vector3 from b toward a, arm_a: float}; box_contact() builds one.

const RIDER_MASS := 80.0
const MASS := {   ## kg, laden
	"hatch": 900.0, "hatchback": 1050.0, "sedan": 1550.0, "wagon": 1600.0, "muscle_sedan": 1850.0, "muscle_wagon": 1900.0,
	"suv": 2250.0, "pickup": 2300.0, "pickup_crew": 2400.0, "pickup_work": 2500.0, "van": 2600.0, "van_panel": 2600.0,
	"truck_box": 6500.0, "bus_school": 9500.0, "bus": 13000.0, "bus_coach": 15500.0, "truck": 16000.0,
	"semi_van": 24000.0, "semi_tanker": 27000.0, "semi": 30000.0,
}
## Free mass (kg) and energy to snap (J) of the props that break.
const POSTS := {
	"marker_post": Vector2(5.0, 160.0), "chevron": Vector2(11.0, 420.0), "bollard": Vector2(10.0, 380.0),
	"mailbox": Vector2(12.0, 420.0), "cone": Vector2(4.0, 5.0), "sign": Vector2(14.0, 520.0),
}
const BOUNCE := {"bike": 0.15, "vehicle": 0.12, "solid": 0.10, "rail": 0.18, "post": 0.05}
const RUB := {"bike": 0.20, "vehicle": 0.28, "solid": 0.40, "rail": 0.22, "post": 0.10}

## Speed change that throws an average rider: along the road, and across it.
const THROW_LONG := 8.0
const THROW_SIDE := 6.2
const THROW_UP := 11.0
const SOFT_BIKE := 0.82
const GLANCE := 0.22            ## share of the throwing load that is shrugged off
const CORNER := 0.36            ## metres of overlap below which an end-on hit slides off the corner

## Sideways momentum (N s) of a clean hit. Set from TUNING.md: 260 kg of bike and rider, kick = 3 m/s.
const HITS := {
	"punch": {"js": 260.0, "wobble": 0.05, "recoil": 0.10}, "kick": {"js": 780.0, "wobble": 0.12, "recoil": 0.18},
	"pipe": {"js": 416.0, "wobble": 0.16, "recoil": 0.08}, "chain": {"js": 312.0, "wobble": 0.14, "recoil": 0.05},
}


static func bike(speed: float, lateral_v: float, vh: float = 0.0, mass: float = 180.0, handling: float = 1.0,
		wobble: float = 0.0) -> Dictionary:
	var m: float = mass + RIDER_MASS
	return {"kind": "bike", "mass": m, "vel": Vector3(lateral_v, vh, -speed), "inertia": m * 0.32,
		"stability": clampf(handling, 0.7, 1.35), "wobble": wobble}


## along is the speed along +s: negative for oncoming traffic.
## mass_kg overrides the table.
static func vehicle(kind: String, along: float, across: float = 0.0, mass_kg: float = 0.0) -> Dictionary:
	var m: float = mass_kg if mass_kg > 0.0 else float(MASS.get(kind, 1500.0))
	return {"kind": "vehicle", "mass": m, "vel": Vector3(across, 0.0, -along), "inertia": m * 1.8}


## A roadside obstacle as returned by RoadTrack.obstacles_near().
static func prop(o: Dictionary) -> Dictionary:
	if bool(o.get("breakable", false)):
		var p: Vector2 = POSTS.get(String(o.get("kind", "")), Vector2(8.0, 300.0))
		return {"kind": "post", "mass": p.x, "vel": Vector3.ZERO, "break_j": p.y}
	return {"kind": "solid", "mass": INF, "vel": Vector3.ZERO}


static func rail() -> Dictionary:
	return {"kind": "rail", "mass": INF, "vel": Vector3.ZERO}


## Contact between two upright boxes in road space, or {} when they do not touch.
## Boxes: {s, x, half_len, half_wid}. The face reached last is the one that was hit; a narrow
## overlap turns the normal toward the side so that a clipped corner deflects.
## Adds push_x and push_s: how far a must move to be clear of b.
static func box_contact(a: Dictionary, b: Dictionary, rel_vel: Vector3) -> Dictionary:
	var ds: float = float(a["s"]) - float(b["s"])
	var dx: float = float(a["x"]) - float(b["x"])
	var over_s: float = float(a["half_len"]) + float(b["half_len"]) - absf(ds)
	var over_x: float = float(a["half_wid"]) + float(b["half_wid"]) - absf(dx)
	if over_s <= 0.0 or over_x <= 0.0:
		return {}
	var side: float = -1.0 if dx < 0.0 else 1.0
	var end: float = -1.0 if ds < 0.0 else 1.0
	var in_s: float = rel_vel.z * end        # closing speed along the road
	var in_x: float = -rel_vel.x * side
	var t_s: float = over_s / in_s if in_s > 0.05 else INF
	var t_x: float = over_x / in_x if in_x > 0.05 else INF
	var end_on: bool = t_s <= t_x if t_s != t_x else over_s < over_x
	# Long side-by-side rubs also have an s overlap; those are never end-on.
	if end_on and over_s > maxf(0.6, in_s * 0.05):
		end_on = false
	var n := Vector3(side, 0.0, 0.0)
	var push_x: float = side * over_x
	var push_s: float = 0.0
	if end_on:
		var square: float = smoothstep(0.0, 1.0, over_x / CORNER)
		n = Vector3(side * (1.0 - square), 0.0, -end * square).normalized()
		if square > 0.5:
			push_x = 0.0
			push_s = end * over_s
	var lap: float = minf(over_x, 2.0 * float(a["half_wid"]))
	return {"normal": n, "end_on": end_on, "overlap": over_x, "push_x": push_x, "push_s": push_s,
		"arm_a": -side * (float(a["half_wid"]) - lap * 0.5) if end_on else 0.0,
		# A clipped corner only catches the bars and mirror, not the whole bike.
		"engage": clampf(over_x / CORNER, 0.12, 1.0) if end_on else 1.0}


## resolve() for a caller that only knows closing speeds, such as CrashSystem.resolve(). contact:
##   with "vehicle"|"solid"|"bike"|"rail", end_on, closing (m/s along the road), overlap (m), into (m/s
##   sideways), mass_a, mass_b (kg, rider included); optional ahead (-1 when struck from behind),
##   stability, wobble. The other body is taken to be on the left, so dv x comes out positive:
##   use mirrored() when it is on the right.
static func judge(contact: Dictionary) -> Dictionary:
	var ahead: float = float(contact.get("ahead", 1.0))
	var closing: float = float(contact.get("closing", 0.0))
	var n := Vector3.RIGHT
	var engage: float = 1.0
	if contact.get("end_on", false):
		var lap: float = float(contact.get("overlap", 1.0)) / CORNER
		var square: float = smoothstep(0.0, 1.0, lap)
		n = Vector3(1.0 - square, 0.0, ahead * square).normalized()
		engage = clampf(lap, 0.12, 1.0)
	var mass: float = float(contact.get("mass_a", 260.0))
	var a: Dictionary = {"kind": "bike", "mass": mass, "inertia": mass * 0.32, "stability": contact.get("stability", 1.0),
		"wobble": contact.get("wobble", 0.0), "vel": Vector3(-maxf(0.0, float(contact.get("into", 0.0))), 0.0, -closing * ahead)}
	return resolve(a, {"kind": contact.get("with", "solid"), "mass": contact.get("mass_b", INF), "vel": Vector3.ZERO},
			{"normal": n, "engage": engage})


static func mirrored(result: Dictionary) -> Dictionary:
	var out: Dictionary = result.duplicate()
	for k: String in ["impulse_a", "impulse_b", "dv_a", "dv_b", "rider_dv"]:
		out[k] = (out[k] as Vector3) * Vector3(-1, 1, 1)
	out["yaw_a"] = -float(out["yaw_a"])
	return out


## The contract call. Returns impulse_a, impulse_b (N s, equal and opposite), severity 0..1 and
## outcome "glance"|"wobble"|"crash" for a, plus:
##   dv_a, dv_b (m/s), yaw_a (rad/s), load (1 = exactly enough to throw the rider), wobble (to add),
##   outcome_b, severity_b, load_b, wobble_b (when b is a bike), broken (post snapped),
##   energy_lost (J, never negative), rider_dv (what the rider feels), strength 0..1 and event
##   ("bump"|"scrape"|"debris") for effects.
static func resolve(a: Dictionary, b: Dictionary, contact: Dictionary) -> Dictionary:
	var n: Vector3 = (contact.get("normal", Vector3.RIGHT) as Vector3)
	n = n.normalized() if n.length_squared() > 1e-8 else Vector3.RIGHT
	var va: Vector3 = _finite(a.get("vel", Vector3.ZERO))
	var vb: Vector3 = _finite(b.get("vel", Vector3.ZERO))
	var kind: String = b.get("kind", "solid")
	var ia: float = _inverse(a.get("mass", 260.0))
	var ib: float = _inverse(b.get("mass", INF))
	var rel: Vector3 = va - vb
	var vn: float = rel.dot(n)
	var out: Dictionary = {"impulse_a": Vector3.ZERO, "impulse_b": Vector3.ZERO, "dv_a": Vector3.ZERO, "dv_b": Vector3.ZERO,
		"yaw_a": 0.0, "load": 0.0, "severity": 0.0, "outcome": "glance", "wobble": 0.0, "rider_dv": Vector3.ZERO,
		"load_b": 0.0, "severity_b": 0.0, "outcome_b": "glance", "wobble_b": 0.0, "broken": false,
		"energy_lost": 0.0, "strength": 0.0, "event": "scrape"}
	if vn >= 0.0 or ia + ib <= 0.0:
		return out

	var e: float = float(contact.get("bounce", BOUNCE.get(kind, 0.1)))
	var mu: float = float(contact.get("friction", RUB.get(kind, 0.3)))
	# Off-centre contact also turns the bike, which takes some of the energy.
	var arm: float = clampf(float(contact.get("arm_a", 0.0)), -1.0, 1.0)
	var turn: float = arm * n.z
	var ii: float = _inverse(a.get("inertia", INF))
	var k: float = ia + ib + turn * turn * ii
	var jn: float = -(1.0 + e) * vn / k
	jn *= clampf(float(contact.get("engage", 1.0)), 0.0, 1.0)
	var free_jn: float = jn                                  # what a broken post itself is thrown with
	var snap: float = float(b.get("break_j", 0.0))
	if kind == "post":
		var stop: float = -vn / (ia + turn * turn * ii)     # impulse that would stop a against a fixed post
		if 0.5 * vn * stop * -1.0 > snap:
			out["broken"] = true
			jn = minf(jn + snap / absf(vn), stop)
		else:
			jn = stop
			ib = 0.0
	var along: Vector3 = rel - n * vn
	var slide: float = along.length()
	var jt: float = minf(mu * jn, slide / (ia + ib)) if slide > 0.01 else 0.0
	var j: Vector3 = n * jn - (along / slide * jt if slide > 0.01 else Vector3.ZERO)
	var dva: Vector3 = j * ia
	var dvb: Vector3 = -j * ib
	if out["broken"]:           # the ground takes the rest of the impulse
		dvb = -n * free_jn * ib
	var yaw: float = turn * jn * ii
	out["impulse_a"] = j
	out["impulse_b"] = -j
	out["dv_a"] = dva
	out["dv_b"] = dvb
	out["yaw_a"] = yaw
	# Energy in minus energy out, from the velocity changes so that INF masses drop out.
	var lost: float = -(dva.dot(rel) + 0.5 * dva.length_squared()) / ia if ia > 0.0 else 0.0
	if ib > 0.0:
		lost -= 0.5 * dvb.length_squared() / ib
	if ii > 0.0:
		lost -= 0.5 * yaw * yaw / ii
	out["energy_lost"] = maxf(0.0, lost)
	# Another bike gives way: its suspension and tyres take part of the blow.
	_judge(out, a, dva * (SOFT_BIKE if kind == "bike" else 1.0), "")
	if kind == "bike":
		_judge(out, b, dvb, "_b")
	# The rider keeps going when the bike stops: only part of the change reaches the seat and bars.
	var stopping: float = absf(dva.z)
	out["rider_dv"] = Vector3(dva.x * 0.55, clampf(1.0 + stopping * 0.10, 1.0, 4.2), dva.z * 0.35)
	out["strength"] = clampf(-vn / 28.0 + slide * 0.006, 0.08, 1.0)
	out["event"] = "debris" if out["broken"] else ("bump" if absf(n.z) > 0.5 or -vn > 3.0 else "scrape")
	return out


## Shove from a punch, kick or weapon. side is -1 or +1, the way the victim is pushed.
## clean 0..1 is how well it connected (1 = dead alongside). Returns push and recoil (m/s, signed, for
## lateral_v of victim and attacker), wobble to add for the victim, and impulse (N s).
static func hit_push(kind: String, side: float, attacker_mass: float, victim_mass: float, clean: float = 1.0,
		airborne: bool = false) -> Dictionary:
	var m: Dictionary = HITS.get(kind, HITS["punch"])
	var ma: float = attacker_mass + RIDER_MASS
	var mv: float = victim_mass + RIDER_MASS
	var j: float = float(m["js"]) * clampf(ma / 260.0, 0.85, 1.15) * lerpf(0.65, 1.0, clampf(clean, 0.0, 1.0))
	var push: float = clampf(j / mv, 0.0, 4.5)
	return {"push": signf(side) * push, "recoil": -signf(side) * j * float(m["recoil"]) / ma,
		"wobble": float(m["wobble"]) * (1.35 if airborne else 1.0) * lerpf(0.65, 1.0, clampf(clean, 0.0, 1.0)),
		"impulse": j}


## Load on a rider from a speed change: 1 throws them. Speed changes add up as a vector.
static func rider_load(dv: Vector3, stability: float, wobble: float) -> float:
	var l: float = Vector3(dv.x / THROW_SIDE, dv.y / THROW_UP, dv.z / THROW_LONG).length() / maxf(0.3, stability)
	return l + wobble * 0.22 * smoothstep(0.12, 0.6, l)


static func _judge(out: Dictionary, body: Dictionary, dv: Vector3, tail: String) -> void:
	var l: float = rider_load(dv, body.get("stability", 1.0), body.get("wobble", 0.0))
	out["load" + tail] = l
	out["severity" + tail] = clampf(l / 3.5, 0.0, 1.0)
	out["outcome" + tail] = "crash" if l >= 1.0 else ("wobble" if l >= GLANCE else "glance")
	out["wobble" + tail] = clampf(l * 0.9, 0.0, 1.0)


static func _inverse(m: float) -> float:
	return 0.0 if is_inf(m) or m <= 0.0 else 1.0 / m


static func _finite(v: Vector3) -> Vector3:
	return v if v.is_finite() else Vector3.ZERO
