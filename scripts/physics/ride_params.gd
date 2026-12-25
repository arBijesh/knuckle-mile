class_name RideParams
extends RefCounted
## Fixed numbers for one bike, worked out once from its shop stats. Read only while riding.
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
const DEEPEST := {"standard": 48.0, "cruiser": 42.0, "tall": 48.0, "naked": 50.0, "big_naked": 50.0, "sport": 52.0, "tourer": 48.0}   ## degrees

## wheelbase, cg_h: m. cg_b: centre of gravity ahead of the rear tyre, m. cda: m^2 with rider.
## lean: degrees before parts touch down. mu: dry tyre grip. roll: lean lag, 1 = 0.15 s.
## loose: grip bonus off the tarmac. first: 1st gear top as a share of top speed.
## travel: m, front and rear. hz, damp: suspension. rate: quickest roll, degrees/s.
const STYLES := {
	"standard": {"wheelbase": 1.40, "cg_h": 0.63, "cg_b": 0.66, "cda": 0.44, "lean": 43.0, "mu": 1.08,
		"roll": 1.0, "rate": 150.0, "loose": 1.0, "first": 0.31, "travel_f": 0.130, "travel_r": 0.120, "hz": 2.1, "damp": 0.55},
	"cruiser": {"wheelbase": 1.62, "cg_h": 0.58, "cg_b": 0.72, "cda": 0.50, "lean": 36.0, "mu": 1.00,
		"roll": 1.40, "rate": 95.0, "loose": 0.95, "first": 0.36, "travel_f": 0.125, "travel_r": 0.090, "hz": 1.7, "damp": 0.42},
	"tall": {"wheelbase": 1.52, "cg_h": 0.70, "cg_b": 0.73, "cda": 0.48, "lean": 42.0, "mu": 1.05,
		"roll": 1.05, "rate": 140.0, "loose": 1.22, "first": 0.32, "travel_f": 0.200, "travel_r": 0.190, "hz": 1.6, "damp": 0.50},
	"naked": {"wheelbase": 1.39, "cg_h": 0.63, "cg_b": 0.66, "cda": 0.42, "lean": 44.0, "mu": 1.12,
		"roll": 0.88, "rate": 175.0, "loose": 0.95, "first": 0.38, "travel_f": 0.125, "travel_r": 0.125, "hz": 2.2, "damp": 0.58},
	"big_naked": {"wheelbase": 1.45, "cg_h": 0.62, "cg_b": 0.70, "cda": 0.43, "lean": 44.0, "mu": 1.14,
		"roll": 0.94, "rate": 165.0, "loose": 0.93, "first": 0.43, "travel_f": 0.120, "travel_r": 0.140, "hz": 2.2, "damp": 0.74},
	"sport": {"wheelbase": 1.40, "cg_h": 0.62, "cg_b": 0.67, "cda": 0.40, "lean": 45.0, "mu": 1.18,
		"roll": 0.85, "rate": 180.0, "loose": 0.88, "first": 0.40, "travel_f": 0.115, "travel_r": 0.120, "hz": 2.5, "damp": 0.62},
	"tourer": {"wheelbase": 1.46, "cg_h": 0.61, "cg_b": 0.70, "cda": 0.37, "lean": 43.0, "mu": 1.14,
		"roll": 1.0, "rate": 155.0, "loose": 0.92, "first": 0.44, "travel_f": 0.125, "travel_r": 0.125, "hz": 2.1, "damp": 0.72},
}
const STYLE_OF := {
	"ditchdog": "standard", "plainsman": "cruiser", "pinwheel": "naked", "mudlark": "tall",
	"hairpin": "sport", "bellwether": "cruiser", "lightkeeper": "tourer", "nightjar": "sport",
}
## Torque against revs at 0, 0.2, 0.4, 0.6, 0.8 and 1.0 of the limiter. Twins pull early, fours late.
const TORQUE := {
	"twin": [0.62, 0.86, 1.00, 0.98, 0.88, 0.70],
	"four": [0.42, 0.60, 0.77, 0.92, 1.00, 0.90],
}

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
var gear_top := PackedFloat32Array()
var torque := PackedFloat32Array()
var pull := 1.0                ## peak drive m/s^2 times m/s in a gear of top speed 1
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
	p.cda = c["cda"]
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
	p.brake_hard = 9.0 + (clampf(_num(stats, "brake", 11.0), 2.0, 25.0) - 11.0) * 0.41
	p.tilt_most = tan(deg_to_rad(DEEPEST[p.style]))
	p.travel_f = c["travel_f"]
	p.travel_r = c["travel_r"]
	p.spring = TAU * float(c["hz"])
	p.damp = c["damp"]
	p.front_static = p.cg_b / p.wheelbase
	p.torque = PackedFloat32Array(TORQUE.get(stats.get("engine", "twin"), TORQUE["twin"]))
	# Six speeds, closing up toward the top, with the limiter 4% past top speed.
	var first: float = c["first"]
	for i in 6:
		p.gear_top.append(p.top * lerpf(first, 1.04, pow(i / 5.0, 0.90)))
	# Engine sized so drive exactly meets drag and rolling resistance at the shop's top speed.
	var drag := p.drag_at(p.top) + p.roll_res * G
	p.pull = drag * p.gear_top[5] / p.torque_at(p.top / p.gear_top[5])
	p.power_kw = drag * p.mass * p.top / 1000.0
	return p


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
	var f := clampf(revs, 0.0, 1.0) * 5.0
	var i := mini(int(f), 4)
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
