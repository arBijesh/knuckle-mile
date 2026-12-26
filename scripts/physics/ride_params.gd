class_name RideParams
extends RefCounted
## Fixed numbers for one bike, worked out once from its shop stats and its EngineData. Read only while riding.
## Chassis figures are ordinary textbook ranges for each kind of motorcycle, not any real model.

const G := 9.81
const AIR_DENSITY := 1.2
const RIDER_KG := 80.0
## Arcade help. 1.0 would be a careful real rider on road tyres.
## The cornering figure is far beyond real tyres so that races keep an arcade pace.
const LAT_ASSIST := 3.0       ## cornering g for a given lean angle
const LONG_ASSIST := 1.10      ## straight-line tyre grip
const BRAKE_USE := 0.80        ## share of the shop's brake figure the bike really reaches
const DRIVE_USE := 1.0        ## share of the shop's acceleration figure felt off the line
const MAX_LEAN := PI / 4.0
## Live riding only (BikeBase).
const SIDE_USE := 1.12         ## times mu: sideways g of the tyres on a dry straight
const ROLL_WEIGHT := 1.35      ## times roll_tau
const ROLL_RATE_USE := 0.80    ## share of the quickest roll
const REAR_BRAKE := 4.2        ## m/s^2 from the rear brake alone
const TOW := 0.14              ## share of the wind the best slipstream takes away
const DEEPEST := {"standard": 48.0, "cruiser": 42.0, "tall": 48.0, "naked": 50.0, "big_naked": 50.0, "sport": 52.0, "tourer": 48.0, "classic": 46.0,
	"light": 47.0, "cafe": 49.0, "scooter": 44.0}   ## degrees

## wheelbase, cg_h: m. cg_b: centre of gravity ahead of the rear tyre, m.
## lean: degrees before parts touch down. mu: dry tyre grip. roll: lean lag, 1 = 0.15 s.
## loose: grip bonus off the tarmac.
## travel: m, front and rear. hz, damp: suspension. rate: quickest roll, degrees/s.
const STYLES := {
	"standard": {"wheelbase": 1.40, "cg_h": 0.63, "cg_b": 0.66, "lean": 43.0, "mu": 1.08,
		"roll": 1.0, "rate": 150.0, "loose": 1.0, "travel_f": 0.130, "travel_r": 0.120, "hz": 2.1, "damp": 0.55},
	"cruiser": {"wheelbase": 1.62, "cg_h": 0.58, "cg_b": 0.72, "lean": 36.0, "mu": 1.00,
		"roll": 1.40, "rate": 95.0, "loose": 0.95, "travel_f": 0.125, "travel_r": 0.090, "hz": 1.7, "damp": 0.42},
	"tall": {"wheelbase": 1.52, "cg_h": 0.70, "cg_b": 0.73, "lean": 42.0, "mu": 1.05,
		"roll": 1.05, "rate": 140.0, "loose": 1.22, "travel_f": 0.200, "travel_r": 0.190, "hz": 1.6, "damp": 0.50},
	"naked": {"wheelbase": 1.39, "cg_h": 0.63, "cg_b": 0.66, "lean": 44.0, "mu": 1.12,
		"roll": 0.88, "rate": 175.0, "loose": 0.95, "travel_f": 0.125, "travel_r": 0.125, "hz": 2.2, "damp": 0.58},
	"big_naked": {"wheelbase": 1.45, "cg_h": 0.62, "cg_b": 0.70, "lean": 44.0, "mu": 1.14,
		"roll": 0.94, "rate": 165.0, "loose": 0.93, "travel_f": 0.120, "travel_r": 0.140, "hz": 2.2, "damp": 0.74},
	"sport": {"wheelbase": 1.40, "cg_h": 0.62, "cg_b": 0.67, "lean": 45.0, "mu": 1.18,
		"roll": 0.85, "rate": 180.0, "loose": 0.88, "travel_f": 0.115, "travel_r": 0.120, "hz": 2.5, "damp": 0.62},
	"tourer": {"wheelbase": 1.46, "cg_h": 0.61, "cg_b": 0.70, "lean": 43.0, "mu": 1.14,
		"roll": 1.0, "rate": 155.0, "loose": 0.92, "travel_f": 0.125, "travel_r": 0.125, "hz": 2.1, "damp": 0.72},
	# The short travel is what the mudguards of km_classic leave free.
	"classic": {"wheelbase": 1.39, "cg_h": 0.62, "cg_b": 0.67, "lean": 40.0, "mu": 1.06,
		"roll": 1.08, "rate": 140.0, "loose": 1.02, "travel_f": 0.100, "travel_r": 0.090, "hz": 2.1, "damp": 0.55},
	# The same holds for these three: their tyres have room for 70% of the travel and little more.
	"light": {"wheelbase": 1.36, "cg_h": 0.61, "cg_b": 0.64, "lean": 42.0, "mu": 1.05,
		"roll": 0.88, "rate": 165.0, "loose": 1.05, "travel_f": 0.100, "travel_r": 0.090, "hz": 2.1, "damp": 0.55},
	"cafe": {"wheelbase": 1.40, "cg_h": 0.61, "cg_b": 0.67, "lean": 43.5, "mu": 1.12,
		"roll": 0.92, "rate": 165.0, "loose": 0.93, "travel_f": 0.100, "travel_r": 0.085, "hz": 2.35, "damp": 0.60},
	"scooter": {"wheelbase": 1.32, "cg_h": 0.58, "cg_b": 0.58, "lean": 40.0, "mu": 1.02,
		"roll": 0.86, "rate": 150.0, "loose": 0.96, "travel_f": 0.075, "travel_r": 0.075, "hz": 2.3, "damp": 0.55},
}
const STYLE_OF := {
	"theni": "scooter", "kaalai": "light", "kaapi": "cafe",
	"ditchdog": "classic", "plainsman": "classic", "pinwheel": "naked", "mudlark": "tall",
	"hairpin": "sport", "bellwether": "cruiser", "lightkeeper": "tourer", "nightjar": "sport",
}
const TORQUE_STEPS := 50
const WHEELS_KG := 10.0        ## what turning both wheels adds to the weight
const LAUNCH_REVS := 0.55      ## of the limiter: where the clutch is held off the line on full throttle
const BELT_LOW := 0.46         ## of the limiter: revs a belt drive holds on a closed throttle ..
const BELT_HIGH := 0.90        ## .. and flat out, about where the engine is strongest
const TUNE_MOST := 1.3         ## an engine is never made stronger than this to reach a top speed; the air gives way instead

var style := "standard"
var detail := true             ## false: AI riders, same pace and grip, no suspension or slide motion
var top := 52.8
var handling := 1.0
var toughness := 1.0
var mass := 238.0              ## bike and rider
var wheelbase := 1.4
var cg_h := 0.63
var cg_b := 0.66
var cda := 0.44
var roll_res := 0.015
var mu := 1.08
var loose := 1.0
var max_lean := 0.75
var lat_lean := 12.8           ## cornering m/s^2 at max_lean
var roll_tau := 0.15
var roll_rate := 2.6
var launch := 7.2              ## most drive, m/s^2
var brake := 8.8               ## most braking, m/s^2, before grip and stoppie limits
var wheelie_a := 10.3          ## drive that lifts the front wheel, m/s^2
var stoppie_a := 11.5          ## braking that lifts the rear wheel, m/s^2
## Engine and gearbox. Revs are a share of the limiter: speed / gear_top[gear - 1] with the clutch home.
var gear_top := PackedFloat32Array()     ## m/s at the limiter in each gear
var up_at := PackedFloat32Array()        ## m/s where the next gear begins to pull more, or just short of the limiter
var spin_up := PackedFloat32Array()      ## share of the pull left after turning the engine and the wheels faster
var torque := PackedFloat32Array()       ## share of the most torque, at even steps of the revs from 0 to 1
var belt := false              ## no gears: gear_top[0] and gear_top[5] are the two ends of its range
var pull := 1.0                ## most drive, m/s^2, times m/s: drive in a gear = pull * torque_at(revs) / gear_top
var hold_low := 0.1            ## the same for engine braking on a closed throttle: at no revs ..
var hold_high := 0.3           ## .. and at the limiter
var limiter := 11000.0         ## rpm
var idle := 0.12               ## share of the limiter
var red := 0.95
var tune := 1.0                ## how far the engine was made stronger to just reach the shop's top speed
var brake_hard := 9.0          ## the same for the live bike, m/s^2
var tilt_most := 1.11          ## tan of the deepest lean of the live bike
var travel_f := 0.13
var travel_r := 0.12
var spring := 13.0             ## rad/s
var damp := 0.55
var front_static := 0.47       ## share of weight on the front tyre at rest
var power_kw := 40.0           ## at the wheel, for information


static func make(stats: Dictionary, full_detail := true) -> RideParams:
	var p := RideParams.new()
	p.detail = full_detail
	p.style = String(stats.get("ride_style", STYLE_OF.get(stats.get("id", ""), "standard")))
	if not STYLES.has(p.style):
		p.style = "standard"
	var c: Dictionary = STYLES[p.style]
	p.top = clampf(_num(stats, "top_speed", 52.8), 10.0, 120.0)
	p.handling = clampf(_num(stats, "handling", 1.0), 0.5, 1.6)
	p.toughness = clampf(_num(stats, "toughness", 1.0), 0.2, 3.0)
	p.mass = clampf(_num(stats, "mass", 180.0), 60.0, 600.0) + RIDER_KG
	p.wheelbase = c["wheelbase"]
	p.cg_h = c["cg_h"]
	p.cg_b = c["cg_b"]
	p.mu = c["mu"]
	p.loose = c["loose"]
	p.max_lean = minf(deg_to_rad(c["lean"]), MAX_LEAN)
	p.lat_lean = LAT_ASSIST * G * tan(p.max_lean)
	p.roll_tau = 0.15 * float(c["roll"]) / p.handling
	p.roll_rate = deg_to_rad(c["rate"])
	p.wheelie_a = G * p.cg_b / p.cg_h
	p.stoppie_a = G * (p.wheelbase - p.cg_b) / p.cg_h
	p.launch = clampf(_num(stats, "accel", 7.2), 1.0, 25.0) * DRIVE_USE
	p.brake = clampf(_num(stats, "brake", 11.0), 2.0, 25.0) * BRAKE_USE
	p.brake_hard = 9.0 + (clampf(_num(stats, "brake", 11.0), 2.0, 25.0) - 11.0) * 0.22
	p.tilt_most = tan(deg_to_rad(DEEPEST[p.style]))
	p.travel_f = c["travel_f"]
	p.travel_r = c["travel_r"]
	p.spring = TAU * float(c["hz"])
	p.damp = c["damp"]
	p.front_static = p.cg_b / p.wheelbase
	p._drivetrain(EngineData.of(stats))
	return p


## Gears, torque and change-up points from the figures of a real engine: force = torque * ratio / tyre radius.
func _drivetrain(d: Dictionary) -> void:
	limiter = d["limiter"]
	idle = float(d["idle"]) / limiter
	red = float(d["red"]) / limiter
	cda = d["cda"]
	belt = bool(d.get("belt", false))
	var turns := limiter * TAU / 60.0                        # rad/s at the limiter
	var ratio: float = float(d["primary"]) * float(d["final"]) / float(d["tyre"]) * float(d["top"]) / top
	var peak := 0.0
	for nm: float in d["nm"]:
		peak = maxf(peak, nm)
	for i in TORQUE_STEPS + 1:
		torque.append(_curve(d["rpm"], d["nm"], limiter * i / TORQUE_STEPS) / peak)
	for g: float in d["gears"]:
		var whole := ratio * g
		gear_top.append(turns / whole)
		spin_up.append(mass / (mass + WHEELS_KG + float(d["inertia"]) * whole * whole))
	# The engine just holds the shop's top speed against air and tyres. For the shop's bikes the figures already fit.
	pull = peak * EngineData.LOSS * turns / mass
	var gives := pull * torque_at(top / gear_top[5]) / gear_top[5]
	tune = minf((drag_at(top) + roll_res * G) / gives, TUNE_MOST)
	pull *= tune
	var drag := gives * tune
	cda = (drag - roll_res * G) * 2.0 * mass / (AIR_DENSITY * top * top)
	power_kw = drag * mass * top / 1000.0
	hold_low = float(d["drag"][0]) * turns / mass
	hold_high = float(d["drag"][1]) * turns / mass
	for i in 5:
		var v := gear_top[i] * 0.5
		while v < gear_top[i] * 0.985 and drive_at(i + 1, v) < drive_at(i, v):
			v += gear_top[i] * 0.005
		up_at.append(v)


## Drive on full throttle in gear g (0 to 5) at v, after what the engine keeps to speed itself up. For setting up.
func drive_at(g: int, v: float) -> float:
	return pull * torque_at(v / gear_top[g]) / gear_top[g] * spin_up[g]


static func _curve(rpm: Array, nm: Array, at: float) -> float:
	if at <= float(rpm[0]):
		return float(nm[0]) * lerpf(0.6, 1.0, at / float(rpm[0]))
	for i in rpm.size() - 1:
		if at <= float(rpm[i + 1]):
			return remap(at, rpm[i], rpm[i + 1], nm[i], nm[i + 1])
	return nm[-1]


## Aerodynamic slowing, m/s^2.
func drag_at(v: float) -> float:
	return 0.5 * AIR_DENSITY * cda * v * v / mass


## Lean of a bike that is pulled sideways with a (m/s^2): tan(lean) = a / g, as on a real one. Only close to
## the deepest lean it stays behind, because some bends here are ridden faster than any road tyre allows.
func lean_for(a: float) -> float:
	var t := absf(a) / G
	var bow := tilt_most * 0.72
	if t > bow:
		t = tilt_most - (tilt_most - bow) * exp(-(t - bow) / (tilt_most - bow))
	return atan(t) * signf(a)


func torque_at(revs: float) -> float:
	var f := clampf(revs, 0.0, 1.0) * TORQUE_STEPS
	var i := mini(int(f), TORQUE_STEPS - 1)
	return lerpf(torque[i], torque[i + 1], f - i)


## Moves a value to a target like something with weight on a firm spring: slow start, no overshoot.
## Exact for any step length. Returns the new value and its speed.
static func settle(at: float, going: float, to: float, rate: float, dt: float) -> Vector2:
	var gap := at - to
	var push := (going + rate * gap) * dt
	var left := exp(-rate * dt)
	return Vector2(to + (gap + push) * left, (going - rate * push) * left)


static func _num(d: Dictionary, key: String, fallback: float) -> float:
	var v := float(d.get(key, fallback))
	return v if is_finite(v) else fallback
