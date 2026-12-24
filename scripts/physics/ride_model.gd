class_name RideModel
extends RefCounted
## How a motorcycle rides, relative to the road. One instance per bike; no scene access.
##   var ride := RideModel.new()
##   ride.setup(stats)                      # setup(stats, false) for AI riders
##   state = ride.step(state, input, road, stats, 1.0 / 120.0)
## The result depends only on the arguments. `state` is not changed; a new dictionary comes back.
## x, lateral_v, lean, steer and slide are positive to the right. pitch is positive nose up.
##
## input:  throttle, brake 0..1, steer -1..1, slipstream 0..1
## road:   see RideRoad.sample(). Optional "surface" forces one surface under the bike.
## state (kept between steps): s, x, h, speed, lateral_v, vh, lean, wobble, shove, airborne, gear, ...
## Also returned: pitch, fork, shock (m, + compressed, 0 at rest), slip_front, slip_rear, slip (0..1),
##   slide (rad the rear has stepped out), load_front (0..1 share of weight), grip_use (1 = limit),
##   warn (0..1, rises before grip goes), bend_warn (0..1, too fast for the bend ahead),
##   bars (rad, countersteers into a lean), scrape (0..1, parts touching down), accel (smoothed m/s^2),
##   off_road, rpm01, and for this step only: launched, landed (impact m/s, 0 if none), shifted, edge_hit.

const G := RideParams.G
const HZ := 120.0              ## longer steps are split into ticks of this length
const AIR_GRAVITY := 22.0
const LAUNCH_A := 9.0          ## downward road acceleration at which the tyres leave the ground
const MAX_AIR := 1.0           ## pulled down harder after this long
const AIR_STEER := 0.30
const MAX_SINK := 11.0         ## fastest drop toward the road, so the longest jumps still land softly enough
const MAX_CLIMB := 3.0         ## m/s; when climbing faster the rider soaks up the hill until nearer the top
const SETTLE_TIME := 0.35      ## after a landing, before the tyres may leave the ground again
const DRIFT := 0.20            ## with the bars straight a bend carries the bike wide at k*v^2*DRIFT
const OFF_ROAD_CAP := 0.45
const MAX_BOG := 14.0          ## most slowing from soft ground, m/s^2
const STAND_UP := 1.7          ## how much quicker a bike comes upright than it leans in
const SHIFT_UP := 0.12
const SHIFT_DOWN := 0.08
const MAX_SLIDE := 0.40
const MAX_SPEED := 130.0
const FLOATS: Array[String] = ["s", "x", "h", "speed", "lateral_v", "vh", "vy", "lean", "lean_v", "wobble",
	"wobble_t", "shove", "air_time", "ground_t", "rpm01", "shift_t", "slip_front", "slip_rear", "slide",
	"slide_v", "fork", "fork_v", "shock", "shock_v", "lift", "air_pitch", "accel", "bars"]

var params: RideParams
var _source: Dictionary
var _ready := false


static func new_state(s := 0.0, x := 0.0, speed := 0.0) -> Dictionary:
	var st := {}
	for key in FLOATS:
		st[key] = 0.0
	st.merge({"s": s, "x": x, "speed": speed, "ground_t": 1.0, "gear": 1, "airborne": false,
		"pitch": 0.0, "slip": 0.0, "load_front": 0.5, "grip_use": 0.0, "warn": 0.0, "bend_warn": 0.0,
		"scrape": 0.0, "off_road": 0.0, "launched": false, "landed": 0.0, "shifted": false,
		"edge_hit": false}, true)
	return st


## Works out the bike's numbers. step() does this by itself for a new stats dictionary; call it
## again after changing a value inside the same dictionary.
func setup(stats: Dictionary, detail := true) -> void:
	params = RideParams.make(stats, detail)
	_source = stats
	_ready = true


func step(state: Dictionary, input: Dictionary, road: Dictionary, stats: Dictionary, dt: float) -> Dictionary:
	if not _ready or not is_same(stats, _source):
		setup(stats, params == null or params.detail)
	var st := state.duplicate()
	st["launched"] = false
	st["landed"] = 0.0
	st["shifted"] = false
	st["edge_hit"] = false
	if not st.has("grip_use") or not is_finite(float(st["s"]) + float(st["x"]) + float(st["h"]) + float(st["speed"])
			+ float(st["lateral_v"]) + float(st["lean"]) + float(st["wobble"]) + float(st["shove"])):
		_repair(st)
	st["speed"] = clampf(st["speed"], 0.0, MAX_SPEED)
	st["lateral_v"] = clampf(st["lateral_v"], -25.0, 25.0)
	st["lean"] = clampf(st["lean"], -params.max_lean, params.max_lean)
	st["h"] = clampf(st["h"], 0.0, 60.0)
	if not is_finite(dt) or dt <= 0.0:
		return st
	dt = minf(dt, 0.1)
	var thr := _clean(input.get("throttle", 0.0), 0.0, 1.0)
	var brk := _clean(input.get("brake", 0.0), 0.0, 1.0)
	var bar := _clean(input.get("steer", 0.0), -1.0, 1.0)
	var tow := _clean(input.get("slipstream", 0.0), 0.0, 1.0)
	var parts := maxi(1, ceili(dt * HZ - 0.01))
	for i in parts:
		if st["airborne"]:
			_fly(st, thr, bar, road, dt / parts)
		else:
			_ride(st, thr, brk, bar, tow, road, dt / parts)
	_repair(st)
	return st


# --- Questions for AI riders, the HUD and tools ---------------------------------------------------

## Tyre grip as a multiple of weight, before the arcade help.
func grip_of(surface: String, wet := 0.0) -> float:
	var sf: Dictionary = RideRoad.SURFACES.get(surface, RideRoad.SURFACES["asphalt"])
	var grip: float = sf["grip"]
	if sf["loose"]:
		grip *= params.loose * lerpf(1.0, 0.85, wet)
	else:
		grip *= lerpf(1.0, RideRoad.WET_GRIP, wet)
	return params.mu * grip


## Most cornering acceleration the bike holds, m/s^2.
func corner_accel(surface := "asphalt", wet := 0.0) -> float:
	return minf(params.lat_lean, 0.92 * RideParams.LAT_ASSIST * G * grip_of(surface, wet))


## Fastest speed that holds a bend of this curvature.
func corner_speed(curvature: float, surface := "asphalt", wet := 0.0) -> float:
	return minf(MAX_SPEED, sqrt(corner_accel(surface, wet) / maxf(absf(curvature), 1.0e-5)))


## Full braking on a straight, m/s^2, without air drag.
func brake_accel(surface := "asphalt", wet := 0.0) -> float:
	return minf(minf(params.brake, params.stoppie_a), RideParams.LONG_ASSIST * G * grip_of(surface, wet))


## Sideways speed that full steering asks for on tarmac.
func steer_reach(speed: float) -> float:
	return minf(speed * 0.55, lerpf(7.7, 7.2, clampf(speed / params.top, 0.0, 1.0))) * params.handling


# --- Riding ---------------------------------------------------------------------------------------

func _ride(st: Dictionary, thr: float, brk: float, bar: float, tow: float, road: Dictionary, dt: float) -> void:
	var p := params
	var v: float = st["speed"]
	var x: float = st["x"]
	var lat_v: float = st["lateral_v"]
	var lean: float = st["lean"]
	var k: float = _clean(road.get("curvature", 0.0), -0.2, 0.2)
	var grade: float = _clean(road.get("grade", 0.0), -0.6, 0.6)
	var bend: float = _clean(road.get("grade_rate", 0.0), -0.2, 0.2)
	var wet: float = _clean(road.get("wet", 0.0), 0.0, 1.0)
	var edge: float = road.get("half_width", 6.0)
	var v01 := clampf(v / p.top, 0.0, 1.2)
	var moving := clampf(v / 4.0, 0.0, 1.0)

	# Surface: tarmac fading into the verge.
	var off := clampf((absf(x) - edge) / RideRoad.EDGE_BLEND, 0.0, 1.0)
	var paved: Dictionary = RideRoad.SURFACES.get(road.get("surface", "asphalt"), RideRoad.SURFACES["asphalt"])
	var grip: float = float(paved["grip"]) * (p.loose if paved["loose"] else lerpf(1.0, RideRoad.WET_GRIP, wet))
	var ground_drag: float = paved["drag"]
	var rough: float = paved["rough"]
	if off > 0.0:
		var verge: Dictionary = RideRoad.SURFACES.get(road.get("verge", "gravel"), RideRoad.SURFACES["gravel"])
		grip = lerpf(grip, minf(grip, float(verge["grip"]) * p.loose * lerpf(1.0, 0.85, wet)), off)
		ground_drag = lerpf(ground_drag, verge["drag"], off)
		rough = lerpf(rough, verge["rough"], off)

	# Weight on the tyres: light over crests, heavy in dips.
	var weight := clampf((G + bend * v * v) / G, 0.30, 1.35)
	var hold := G * p.mu * grip * weight
	var long_max := hold * RideParams.LONG_ASSIST
	var lat_max := hold * RideParams.LAT_ASSIST

	# Sideways: the bars ask for a sideways speed; the rider leans for the bend and for the change.
	var need := k * v * v
	var lat_lim := minf(p.lat_lean, lat_max * 0.92)
	st["wobble_t"] = fposmod(float(st["wobble_t"]) + dt * lerpf(17.0, 26.0, minf(v01, 1.0)), TAU)
	var wobble: float = st["wobble"]
	var shimmy := sin(st["wobble_t"]) * wobble * clampf(v / 15.0, 0.0, 1.0)
	var shove: float = float(st["shove"]) * exp(-3.2 * dt)
	var reach := steer_reach(v) * lerpf(1.0, clampf(grip * 1.25, 0.6, 1.0), off)
	var want_v := bar * reach - need * DRIFT + shimmy * 2.6 + shove
	var lead: float = _clean(road.get("curvature_lean", k), -0.2, 0.2) * v * v   # start leaning just before the bend
	var settle := lerpf(0.28, 0.36, minf(v01, 1.0)) / p.handling
	if absf(want_v) < absf(lat_v):         # letting go of the bars: gather the bike up promptly
		settle *= 0.6
	var want_a := lead + (want_v - lat_v) / settle
	want_a = clampf(want_a, -lat_lim, lat_lim)

	# Drive.
	var gear := _gearbox(st, v, thr, dt)
	var drive := 0.0
	var gear_v := p.gear_top[gear - 1]
	var revs := v / gear_v
	if thr > 0.0 and revs < 1.03:
		var clutch := maxf(revs, 0.45 * thr) if gear == 1 else revs
		drive = minf(p.pull * p.torque_at(clutch) / gear_v, p.launch) * thr
		if float(st["shift_t"]) > 0.0:
			drive *= 0.25
		drive *= lerpf(1.0, 0.8, off)
	var lift_want := 0.0
	if drive > p.wheelie_a * 0.97:
		lift_want = minf((drive / p.wheelie_a - 0.97) * 0.9, 0.21)
		drive = p.wheelie_a * 0.97
	var stopping := brk * p.brake * clampf(v / 1.2, 0.0, 1.0)
	var stop_lim := p.stoppie_a * weight
	if stopping > stop_lim * 0.97:
		lift_want -= minf((stopping / stop_lim - 0.97) * 0.8, 0.12)
		stopping = minf(stopping, stop_lim)

	# One grip budget per tyre, shared by stopping or driving and cornering.
	var side := absf(want_a) / lat_max
	var front_x := stopping / long_max
	var rear_load := clampf(1.0 - p.front_static + drive * p.cg_h / (G * p.wheelbase), 0.2, 1.0)
	var rear_x := drive / (long_max * rear_load)
	var front_use := sqrt(front_x * front_x + side * side)
	var rear_use := sqrt(rear_x * rear_x + side * side)
	var cornering := 1.0
	var spare := sqrt(maxf(0.0, 1.0 - side * side))
	if front_use > 1.0:
		var kept := minf(maxf(spare, front_x * 0.55), 0.95)
		stopping *= minf(1.0, kept / front_x) if front_x > 0.0 else 1.0
		cornering = minf(1.0, sqrt(1.0 - kept * kept) / maxf(side, 0.01))
	if rear_use > 1.0 and rear_x > 0.0:
		drive *= minf(1.0, (spare + 0.12) / rear_x)
	var too_fast := absf(need) / lat_lim
	var over_front := maxf(front_use, too_fast) - 1.0
	var over_rear := maxf(rear_use, 1.0 + (front_use - 1.0) * 0.45) - 1.0
	var rolling := clampf((v - 3.0) / 7.0, 0.0, 1.0)
	var ease := 1.0 - exp(-9.0 * dt)
	var slip_f: float = lerpf(st["slip_front"], clampf(over_front * 2.5, 0.0, 1.0) * rolling, ease)
	var slip_r: float = lerpf(st["slip_rear"], clampf(over_rear * 2.5, 0.0, 1.0) * rolling, ease)
	cornering *= 1.0 - 0.10 * slip_f - 0.06 * slip_r

	# The rear steps out in a slide. Easing off or steering into it brings it back sooner;
	# it also comes back by itself, and never goes past MAX_SLIDE.
	var slide: float = st["slide"]
	if p.detail:
		var out := signf(lean) * clampf(over_rear * 1.1, 0.0, MAX_SLIDE) * rolling * clampf(absf(lean) * 4.0, 0.0, 1.0)
		if bar * slide < -0.02:
			out *= 1.0 - 0.7 * absf(bar)
		var slide_v: float = st["slide_v"]
		slide_v += (49.0 * (out - slide) - 11.0 * slide_v) * dt
		slide = clampf(slide + slide_v * dt, -MAX_SLIDE, MAX_SLIDE)
		st["slide_v"] = slide_v
		st["slide"] = slide

	# Forward.
	var a := drive - stopping
	a -= p.drag_at(v) * (1.0 - 0.25 * tow)
	a -= (p.roll_res * G + ground_drag * clampf(v / 12.0, 0.0, 1.0)) * minf(v, 1.0)
	a -= (1.0 - thr) * lerpf(0.5, 1.3, clampf(revs, 0.0, 1.0)) * moving
	a -= G * grade * (moving if thr <= 0.0 or grade > 0.0 else 1.0)
	a -= 0.02 * absf(want_a) * cornering * rolling
	a -= hold * 0.45 * sin(absf(slide)) + slip_f * 1.2
	var cap := p.top * OFF_ROAD_CAP
	if off > 0.0 and v > cap * 0.94:
		a -= off * minf(4.0 + (v - cap * 0.94) * 1.1, MAX_BOG)
	v = clampf(v + a * dt, 0.0, MAX_SPEED)
	st["accel"] = lerpf(st["accel"], a, 1.0 - exp(-7.0 * dt))

	# Lean follows a moment late: the rider has to steer the wheels out from under the bike first.
	var upright := clampf((v - 2.0) / 8.0, 0.0, 1.0)
	var lean_to := atan(want_a / (RideParams.LAT_ASSIST * G)) * upright
	var lean_v: float = st["lean_v"]
	var rate := 2.0 / p.roll_tau
	var quickest := p.roll_rate
	if (lean_to - lean) * lean < 0.0:      # standing the bike up is quicker than laying it down
		rate *= STAND_UP
		quickest *= STAND_UP
	lean_v = clampf(lean_v + (rate * rate * (lean_to - lean) - 2.0 * rate * lean_v) * dt, -quickest, quickest)
	lean = clampf(lean + lean_v * dt, -p.max_lean, p.max_lean)
	st["lean_v"] = lean_v
	st["lean"] = lean
	st["bars"] = -lean_v * 0.045 * rolling + bar * lerpf(0.40, 0.02, clampf(v / 15.0, 0.0, 1.0)) - slide * 0.8

	# Tyres push sideways only as far as the bike is leaned over. At walking pace the bars steer.
	var pushed := RideParams.LAT_ASSIST * G * tan(lean) * cornering
	var leaned := lat_v + (pushed - need) * dt
	var steered := lerpf(lat_v, want_v, 1.0 - exp(-7.0 * dt))
	lat_v = lerpf(steered, leaned, upright)
	lat_v = clampf(lat_v, -25.0, 25.0)

	# Wobble dies away unless rough ground feeds it.
	wobble = maxf(0.0, wobble - dt * (0.55 + 0.25 * p.handling))
	if off > 0.0 and v > 8.0:
		wobble = maxf(wobble, off * clampf(rough * 28.0, 0.2, 0.5) / p.loose * clampf(v / 30.0, 0.3, 1.0))

	st["s"] = float(st["s"]) + v * dt / clampf(1.0 - x * k, 0.5, 1.6)
	x += lat_v * dt
	st["wobble"] = wobble
	st["shove"] = shove
	st["speed"] = v
	st["lateral_v"] = lat_v
	_keep_on(st, x, edge + float(road.get("shoulder", 4.0)), true)

	# Reports.
	var use := maxf(maxf(front_use, rear_use), too_fast * 0.95)
	st["slip_front"] = slip_f
	st["slip_rear"] = slip_r
	st["slip"] = maxf(slip_f, slip_r)
	st["grip_use"] = lerpf(st["grip_use"], use * rolling, 1.0 - exp(-30.0 * dt))
	st["warn"] = smoothstep(0.86, 1.0, st["grip_use"])
	var k2: float = _clean(road.get("curvature_ahead", k), -0.2, 0.2)
	st["bend_warn"] = smoothstep(0.90, 1.15, absf(k2) * v * v / lat_lim)
	st["scrape"] = smoothstep(0.96, 1.0, absf(lean) / p.max_lean) * rolling
	st["off_road"] = off
	st["ground_t"] = minf(float(st["ground_t"]) + dt, 1.0)
	_suspension(st, a, weight / cos(lean), rough, lift_want, false, dt)
	_launch(st, v, grade, bend)


func _gearbox(st: Dictionary, v: float, thr: float, dt: float) -> int:
	var p := params
	var gear: int = clampi(st["gear"], 1, 6)
	var shift := maxf(0.0, float(st["shift_t"]) - dt)
	var old := gear
	if shift <= 0.0:
		if gear < 6 and v > p.gear_top[gear - 1] * 0.96:
			gear += 1
			shift = SHIFT_UP
		elif gear > 1 and v < p.gear_top[gear - 2] * 0.78:
			gear -= 1
			shift = SHIFT_DOWN
	st["shift_t"] = shift
	if gear != old:
		st["gear"] = gear
		st["shifted"] = true
	var show := 0.12 + 0.86 * v / p.gear_top[gear - 1] - (1.0 - thr) * 0.05
	if gear == 1:
		show = maxf(show, 0.12 + 0.42 * thr)
	st["rpm01"] = lerpf(st["rpm01"], clampf(show, 0.08, 1.0), 1.0 - exp(-14.0 * dt))
	return gear


## Fork and shock settle to the weight on each tyre, follow bumps and take up landings.
func _suspension(st: Dictionary, a: float, weight: float, rough: float, lift_want: float, flying: bool, dt: float) -> void:
	var p := params
	var shift := clampf(a, -14.0, 14.0) * p.cg_h / (G * p.wheelbase)
	var front := clampf(p.front_static * weight - shift, 0.0, 1.5)
	var rear := clampf((1.0 - p.front_static) * weight + shift, 0.0, 1.5)
	var total := maxf(front + rear, 0.01)
	st["load_front"] = 0.0 if flying else clampf(front / total, 0.0, 1.0)
	var sag_f := p.travel_f * 0.30
	var sag_r := p.travel_r * 0.30
	if not p.detail:
		var follow := 1.0 - exp(-10.0 * dt)
		st["fork"] = lerpf(st["fork"], (0.0 if flying else sag_f * front / p.front_static) - sag_f, follow)
		st["shock"] = lerpf(st["shock"], (0.0 if flying else sag_r * rear / (1.0 - p.front_static)) - sag_r, follow)
		st["pitch"] = (float(st["shock"]) - float(st["fork"])) / p.wheelbase
		return
	var to_f := -sag_f
	var to_r := -sag_r
	if not flying:
		var s: float = st["s"]
		to_f += sag_f * front / p.front_static + _bump(s + p.wheelbase, rough)
		to_r += sag_r * rear / (1.0 - p.front_static) + _bump(s, rough)
	var w2 := p.spring * p.spring
	var c := 2.0 * p.damp * p.spring
	var fork: float = st["fork"]
	var fork_v: float = st["fork_v"]
	var shock: float = st["shock"]
	var shock_v: float = st["shock_v"]
	fork_v += (w2 * (to_f - fork) - c * fork_v) * dt
	shock_v += (w2 * (to_r - shock) - c * shock_v) * dt
	fork += fork_v * dt
	shock += shock_v * dt
	if fork < -sag_f or fork > p.travel_f - sag_f:
		fork = clampf(fork, -sag_f, p.travel_f - sag_f)
		fork_v = 0.0
	if shock < -sag_r or shock > p.travel_r - sag_r:
		shock = clampf(shock, -sag_r, p.travel_r - sag_r)
		shock_v = 0.0
	var lift: float = lerpf(st["lift"], lift_want, 1.0 - exp(-(5.0 if absf(lift_want) > absf(st["lift"]) else 8.0) * dt))
	var air: float = lerpf(st["air_pitch"], clampf(0.10 + float(st["vh"]) * 0.016, -0.09, 0.22) if flying else 0.0, 1.0 - exp(-7.0 * dt))
	st["fork"] = fork
	st["fork_v"] = fork_v
	st["shock"] = shock
	st["shock_v"] = shock_v
	st["lift"] = lift
	st["air_pitch"] = air
	st["pitch"] = lift + air + (shock - fork) / p.wheelbase


func _bump(s: float, rough: float) -> float:
	return rough * (sin(s * 0.83) + 0.6 * sin(s * 1.71 + 1.0) + 0.4 * sin(s * 2.47 + 2.0))


# --- Air ------------------------------------------------------------------------------------------

func _launch(st: Dictionary, v: float, grade: float, bend: float) -> void:
	var fall := -bend * v * v
	if v < 14.0 or fall < LAUNCH_A or grade * v > MAX_CLIMB or float(st["ground_t"]) < SETTLE_TIME:
		return
	var up := clampf(3.6 + (fall - LAUNCH_A) * 0.06, 3.6, 5.5)
	st["vh"] = up
	st["vy"] = grade * v + up
	st["h"] = 0.01
	st["air_time"] = 0.0
	st["airborne"] = true
	st["launched"] = true


func _fly(st: Dictionary, thr: float, bar: float, road: Dictionary, dt: float) -> void:
	var p := params
	var v: float = st["speed"]
	var k: float = _clean(road.get("curvature", 0.0), -0.2, 0.2)
	var grade: float = _clean(road.get("grade", 0.0), -0.6, 0.6)
	st["air_time"] = float(st["air_time"]) + dt
	st["vy"] = float(st["vy"]) - AIR_GRAVITY * (1.0 if float(st["air_time"]) < MAX_AIR else 3.0) * dt
	var vh: float = clampf(float(st["vy"]) - grade * v, -MAX_SINK, 20.0)
	st["vy"] = vh + grade * v
	var h: float = float(st["h"]) + vh * dt
	v = maxf(0.0, v - (p.drag_at(v) + 0.2) * dt)
	st["speed"] = v
	st["s"] = float(st["s"]) + v * dt / clampf(1.0 - float(st["x"]) * k, 0.5, 1.6)
	var lat_v: float = st["lateral_v"]
	lat_v = lerpf(lat_v, bar * steer_reach(v), 1.0 - exp(-4.0 * AIR_STEER * dt))
	st["lateral_v"] = lat_v
	st["shove"] = float(st["shove"]) * exp(-3.2 * dt)
	_keep_on(st, float(st["x"]) + lat_v * dt, float(road.get("half_width", 6.0)) + float(road.get("shoulder", 4.0)), false)
	st["lean"] = lerpf(st["lean"], bar * 0.25, 1.0 - exp(-3.0 * dt))
	st["lean_v"] = 0.0
	st["bars"] = lerpf(st["bars"], bar * 0.1, 1.0 - exp(-8.0 * dt))
	st["rpm01"] = lerpf(st["rpm01"], 0.15 + 0.85 * thr, 1.0 - exp(-5.0 * dt))
	st["accel"] = lerpf(st["accel"], 0.0, 1.0 - exp(-5.0 * dt))
	for key: String in ["slip", "slip_front", "slip_rear", "slide", "slide_v", "grip_use", "warn", "scrape"]:
		st[key] = 0.0
	st["vh"] = vh
	st["h"] = h
	_suspension(st, 0.0, 1.0, 0.0, 0.0, true, dt)
	if h > 0.0:
		return
	var impact := maxf(0.0, -vh)
	st["h"] = 0.0
	st["vh"] = 0.0
	st["vy"] = 0.0
	st["airborne"] = false
	st["ground_t"] = 0.0
	st["landed"] = maxf(impact, 0.001)
	st["fork_v"] = impact * 0.24
	st["shock_v"] = impact * 0.28
	if impact > 2.0:
		st["wobble"] = minf(1.2, float(st["wobble"]) + impact * 0.025 + absf(lat_v) * impact * 0.003)
		st["speed"] = v * (1.0 - clampf(impact * 0.004, 0.0, 0.08))


# --- Limits ---------------------------------------------------------------------------------------

func _keep_on(st: Dictionary, x: float, limit: float, bounce: bool) -> void:
	if absf(x) > limit:
		x = clampf(x, -limit, limit)
		var lat_v: float = st["lateral_v"]
		if lat_v * x > 0.0:
			if bounce and absf(lat_v) > 4.0:
				st["edge_hit"] = true
				st["wobble"] = minf(1.2, float(st["wobble"]) + 0.35)
				st["speed"] = float(st["speed"]) * 0.94
			st["lateral_v"] = -lat_v * 0.25 if bounce else 0.0
	st["x"] = x


static func _clean(value: float, lo: float, hi: float) -> float:
	return clampf(value, lo, hi) if is_finite(value) else clampf(0.0, lo, hi)


## Fills in anything missing from a hand-made state and resets values that are not numbers.
static func _repair(st: Dictionary) -> void:
	if not st.has("grip_use"):
		st.merge(new_state())
	var sum := 0.0
	for key in FLOATS:
		sum += float(st[key])
	sum += float(st["grip_use"]) + float(st["pitch"])
	if not is_finite(sum):
		for key: String in FLOATS + ["grip_use", "pitch"]:
			if not is_finite(float(st[key])):
				st[key] = 0.0
	st["wobble"] = clampf(st["wobble"], 0.0, 1.2)
