class_name BikeBase
extends Node3D
## Road-relative kinematic motorcycle. Set throttle/brake/steer, then call step(dt) once per tick.
## s/x/h always describe the BIKE. After a crash the rider has a separate position
## (rider_s, rider_x, rider_h) until the remount.
## Sign conventions: x, lateral_v, lean, steer and push are all positive to the right.

signal crashed(cause: String)
signal remounted
signal landed(impact: float)
signal was_hit(from: BikeBase, kind: String, damage: float)
signal gear_changed(gear: int)
## Additions to the contract.
signal state_changed(state: int)
signal wrecked

enum State { RIDING, AIRBORNE, CRASHED, ON_FOOT, REMOUNTING, BUSTED, FINISHED }

const AIR_GRAVITY := 22.0
const LAUNCH_G := 9.0          ## crest acceleration (m/s^2) at which the tyres leave the road
const MAX_AIR := 0.65          ## after this long the bike is pulled down harder
const MAX_SINK := 15.0         ## m/s toward the road, keeps landings on steep hills fair
const GEAR_TOP: Array[float] = [0.24, 0.38, 0.53, 0.69, 0.85, 1.04]
const GEAR_PULL: Array[float] = [1.12, 1.02, 0.86, 0.71, 0.58, 0.47]
const DRIFT := 0.30            ## drift speed = curvature * speed^2 * DRIFT
const MAX_LEAN := PI / 4.0
const LEAN_TAU := 0.15
const OFF_ROAD_CAP := 0.45     ## of top speed
const SLIDE_MAX := 25.0
const RUN_SPEED := 8.0
const REMOUNT_REACH := 1.3
const REMOUNT_TIME := 0.8
const LIE_TIME := 0.2
const GET_UP_TIME := 0.5
const PROTECT_TIME := 1.5
const RESPAWN_AFTER := 3.0     ## seconds since the crash before throttle can call the bike back
const RESPAWN_HOLD := 1.0
const RESPAWN_FAR := 4.0       ## nearer than this the rider just finishes the run
const RESPAWN_ANYWHERE := 6.0  ## seconds after which the distance no longer matters
const PUSH_SPEED := 2.4        ## m/s, walking a wreck off the road
const RESPAWN_PENALTY := 0.7   ## extra remount seconds
const DEFAULT_STATS := {
	"id": "default", "name": "Default", "price": 0, "engine": "twin",
	"top_speed": 52.8, "accel": 7.2, "brake": 11.0, "handling": 1.0,
	"toughness": 1.0, "mass": 180.0,
}

## Kept as Node3D (not RoadTrack) so tests can use a stub; needs the RoadTrack methods.
var track: Node3D
var s := 0.0
var x := 0.0
var h := 0.0
var speed := 0.0
var lateral_v := 0.0
var vh := 0.0
var lean := 0.0
var state: State = State.RIDING
var health := 100.0
var bike_health := 100.0
var stats: Dictionary = DEFAULT_STATS.duplicate()
var rider_name := ""
var weapon := ""
var is_player := false
var throttle := 0.0
var brake := 0.0
var steer := 0.0
var gear := 1
var rpm01 := 0.0
var attack_anim := ""
var attack_side := 1
var attack_t := 0.0

## Additions to the contract: readable by AI, audio, fx, UI and police.
var protected: bool:           ## true while remounting and for 1.5 s after
	get: return invuln > 0.0 or state == State.REMOUNTING
var slipstream := 0.0          ## 0..1, call set_slipstream() each tick while drafting
var wobble := 0.0              ## 0..1.2 instability
var slip := 0.0                ## 0..1 tyre slide, for squeal and smoke
var off_road := 0.0            ## 0 on tarmac .. 1 deep in the dirt
## Written by integrate() for the visuals, audio and effects.
var fork := 0.0                ## front suspension travel in metres, + compressed, 0 = at rest
var shock := 0.0               ## rear suspension travel, same signs
var pitch := 0.0               ## whole-bike pitch in radians, + nose up (wheelie, crest, stoppie)
var slip_front := 0.0          ## 0..1 per tyre
var slip_rear := 0.0
var load_front := 0.5          ## share of the weight on the front tyre
var accel_g := 0.0             ## smoothed longitudinal acceleration, m/s^2
var invuln := 0.0              ## seconds of protection left
var state_time := 0.0
var down_time := 0.0           ## seconds since the crash, until back on the bike
var air_time := 0.0
var finish_time := 0.0         ## race seconds at the line, set by Race; 0 = not finished
var crash_cause := ""
var crash_side := 1.0
var bike_spin := 0.0           ## yaw of the sliding bike, radians
var rider_s := 0.0
var rider_x := 0.0
var rider_h := 0.0
var rider_speed := 0.0         ## m/s along s while tumbling, run speed on foot
var rider_tumble := 0.0        ## accumulated somersault angle
var rider_heading := 0.0       ## yaw relative to road forward, 0 = +s
var foot_dir := -1.0           ## +1 when the bike lies further along s than the rider
var auto_remount := true       ## AI rider runs to the bike by itself; PlayerBike turns it off
var visual: BikeVisual
var make_visual := true

var _vy := 0.0                 # vertical world velocity while airborne
var _shift := 0.0
var _shove := 0.0              # sideways speed left over from hits, fades slowly
var _wobble_phase := 0.0
var _bike_decel := 18.0
var _rider_decel := 15.0
var _rider_vx := 0.0
var _rider_vh := 0.0
var _spin_rate := 0.0
var _tumble_rate := 0.0
var _still := 0.0
var _fork_v := 0.0
var _shock_v := 0.0
var _hold := 0.0
var _ended_off := false        # BUSTED or FINISHED while off the bike
var _ended_body: State = State.ON_FOOT
var _remount_len := REMOUNT_TIME


func _ready() -> void:
	if make_visual and visual == null:
		visual = BikeVisual.new()
		visual.name = "Visual"
		add_child(visual)
		visual.setup(self)
	if track != null:
		place()


## One-call setup. Safe before or after the node enters the tree.
func setup(p_track: Node3D, p_stats: Dictionary, p_name: String, p_s := 0.0, p_x := 0.0) -> void:
	track = p_track
	stats = DEFAULT_STATS.duplicate()
	stats.merge(p_stats, true)
	rider_name = p_name
	s = p_s
	x = p_x
	if visual != null:
		visual.setup(self)
	if is_inside_tree():
		place()


func step(dt: float) -> void:
	dt = minf(dt, 0.05)
	if track == null or dt <= 0.0:
		return
	state_time += dt
	invuln = maxf(0.0, invuln - dt)
	if is_dismounted():
		down_time += dt
	match state:
		State.RIDING:
			integrate(dt, throttle, brake, steer)
		State.AIRBORNE:
			integrate(dt, throttle, brake, steer)
		State.CRASHED:
			_tumble(dt)
		State.ON_FOOT:
			_run(dt)
		State.REMOUNTING:
			_remount()
		State.FINISHED when _ended_off:
			rider_speed = 0.0
		State.BUSTED when _ended_off:
			_stay_down(dt)
		State.FINISHED:
			integrate(dt, 0.0, 0.25 if speed > 14.0 else 0.0, clampf(-x * 0.12, -0.5, 0.5))
		State.BUSTED:
			speed = move_toward(speed, 0.0, _stat("brake") * dt)
			s += speed * dt
			h = move_toward(h, 0.0, 6.0 * dt)
			lean = lerpf(lean, 0.0, 1.0 - exp(-6.0 * dt))
			rpm01 = move_toward(rpm01, 0.0, dt)
	place()


## Puts the node on the road from s, x, h.
func place() -> void:
	var t := road_frame(s)
	t.origin += t.basis.x * x + t.basis.y * h
	if not rider_is_off():
		t.basis = t.basis * Basis(Vector3.UP, heading())
	if is_inside_tree():
		global_transform = t
	else:
		transform = t


## Yaw of the bike relative to the road, from its lateral motion.
func heading() -> float:
	return -atan2(lateral_v, maxf(speed, 7.0)) * 0.85


## Road frame that also works before the start and past the end of the track.
func road_frame(at_s: float) -> Transform3D:
	var limit := float(track.get("length")) if track.get("length") != null else INF
	var inside := clampf(at_s, 0.0, limit)
	var t: Transform3D = track.sample(inside)
	if at_s != inside:
		t.origin -= t.basis.z * (at_s - inside)
	return t


func rider_transform() -> Transform3D:
	var t := road_frame(rider_s)
	t.origin += t.basis.x * rider_x + t.basis.y * rider_h
	t.basis = t.basis * Basis(Vector3.UP, rider_heading)
	return t


## Where the rider is, in every state. Use for camera, police and effects.
func rider_position() -> Vector3:
	return rider_transform().origin if rider_is_off() else global_position


func is_dismounted() -> bool:
	return state == State.CRASHED or state == State.ON_FOOT or state == State.REMOUNTING


## True whenever the rider is away from the bike, including busted on foot and a retired wreck.
func rider_is_off() -> bool:
	return is_dismounted() or (_ended_off and (state == State.BUSTED or state == State.FINISHED))


## The state that decides how rider and bike are drawn: CRASHED or ON_FOOT when the race ended
## with the rider off the bike, otherwise the state itself.
func body_state() -> State:
	return _ended_body if rider_is_off() and not is_dismounted() else state


func is_riding() -> bool:
	return state == State.RIDING or state == State.AIRBORNE


func can_be_hit() -> bool:
	return is_riding() and not protected


## Drafting bonus. Decays by itself, so call every tick while in another bike's wake.
func set_slipstream(amount: float) -> void:
	slipstream = maxf(slipstream, clampf(amount, 0.0, 1.0))


## push is a signed sideways kick in m/s (positive = to the right). Combat scales it by mass.
func hit(damage: float, push: float, from: BikeBase, kind: String) -> void:
	if not can_be_hit():
		return
	var tough := maxf(0.2, _stat("toughness"))
	var dealt := damage / tough
	health = maxf(0.0, health - dealt)
	lateral_v += push
	_shove = clampf(_shove + push, -8.0, 8.0)
	wobble = minf(1.2, wobble + absf(push) * 0.10 / tough + dealt * 0.012)
	was_hit.emit(from, kind, dealt)
	if health <= 0.0:
		crash(Vector3(push, 2.0, 0.0), "knocked_off")


## impulse is in the road frame, m/s: x right, y up, -z forward.
func crash(impulse: Vector3, cause: String) -> void:
	if not can_be_hit():
		return
	crash_cause = cause
	var side := lateral_v + impulse.x
	crash_side = signf(side) if absf(side) > 0.5 else (signf(lean) if absf(lean) > 0.05 else 1.0)
	var v0 := maxf(0.0, speed - impulse.z)
	rider_s = s
	rider_x = x
	rider_h = h + 0.9
	rider_speed = clampf(v0 * 0.72, 2.0, 30.0)
	var slide := minf(SLIDE_MAX, rider_speed * rider_speed / 24.0 + 1.0)
	_rider_decel = rider_speed * rider_speed / (2.0 * slide)
	_rider_vx = clampf(lateral_v * 0.6 + impulse.x * 0.8, -6.0, 6.0)
	_rider_vh = clampf(3.0 + v0 * 0.05 + impulse.y * 0.6 + maxf(vh, 0.0), 3.0, 8.0)
	_tumble_rate = clampf(4.0 + v0 * 0.14, 5.0, 11.0)
	rider_tumble = 0.0
	rider_heading = 0.0
	_spin_rate = crash_side * -clampf(speed * 0.12, 1.5, 6.5)
	bike_spin = heading()
	bike_health = maxf(0.0, bike_health - (7.0 + speed * 0.22) / maxf(0.3, _stat("toughness")))
	speed = minf(speed * 0.6, 24.0)
	_bike_decel = maxf(6.0, speed * speed / (2.0 * minf(slide * 0.55, 14.0)))
	lateral_v = clampf(lateral_v * 0.5 + impulse.x * 0.35, -5.0, 5.0)
	vh = minf(vh, 1.0)
	wobble = 0.0
	_shove = 0.0
	slipstream = 0.0
	attack_anim = ""
	attack_t = 0.0
	_still = 0.0
	_hold = 0.0
	_remount_len = REMOUNT_TIME
	down_time = 0.0
	throttle = 0.0
	brake = 0.0
	_set_state(State.CRASHED)
	crashed.emit(cause)
	if bike_health <= 0.0:
		wrecked.emit()


func bust() -> void:
	attack_anim = ""
	_ended_off = is_dismounted()
	if _ended_off:             # arrested on foot: the bike stays where it lies
		_ended_body = State.CRASHED if state == State.CRASHED else State.ON_FOOT
		if state == State.REMOUNTING:
			rider_x = _keep_in(x - crash_side * 0.9, s)   # steps back and lets it drop
		if state != State.CRASHED:
			speed = 0.0
			lateral_v = 0.0
	_set_state(State.BUSTED)


func finish() -> void:
	if is_riding():
		attack_anim = ""
		_ended_off = false
		_set_state(State.FINISHED)


## ---- riding -------------------------------------------------------------------------------

## The only place riding physics happens, on the ground and in the air. A RideModel can replace
## the body of this function. It must update: s, x, h, speed, lateral_v, vh, lean, gear, rpm01,
## slip, off_road, wobble, accel_g, fork, shock, pitch, slip_front, slip_rear, load_front, the
## RIDING/AIRBORNE state, and emit gear_changed and landed.
func integrate(dt: float, thr: float, brk: float, str_in: float) -> void:
	if h > 0.0:
		_fly(dt, thr, str_in)
	else:
		_ride(dt, thr, brk, str_in)
	_suspend(dt, thr, brk, str_in)


## Fork and shock as two spring-dampers fed by weight transfer, road texture and landings.
func _suspend(dt: float, thr: float, brk: float, str_in: float) -> void:
	var v01 := clampf(speed / _stat("top_speed"), 0.0, 1.1)
	var flying := h > 0.0
	load_front = 0.0 if flying else clampf(0.5 - accel_g * 0.03, 0.08, 0.95)
	var bump := (sin(s * 1.7) + sin(s * 0.53 + 1.0)) * 0.0016 * v01
	bump += sin(s * 2.9) * 0.013 * off_road * clampf(speed / 10.0, 0.0, 1.0)
	var fork_to := -0.05 if flying else (load_front - 0.5) * 0.14 + absf(lean) * 0.012 + bump
	var shock_to := -0.05 if flying else (0.5 - load_front) * 0.10 + absf(lean) * 0.012 + sin((s - 1.41) * 1.7) * 0.0016 * v01
	_fork_v += ((fork_to - fork) * 300.0 - _fork_v * 21.0) * dt
	_shock_v += ((shock_to - shock) * 260.0 - _shock_v * 20.0) * dt
	fork = clampf(fork + _fork_v * dt, -0.05, 0.10)
	shock = clampf(shock + _shock_v * dt, -0.05, 0.09)
	var want := 0.0
	if flying:
		want = clampf(0.10 + vh * 0.016, -0.09, 0.20)
	elif gear == 1 and thr > 0.9 and speed > 3.0:
		want = clampf((accel_g - 6.0) * 0.035, 0.0, 0.16)          # strong bikes lift the front
	elif brk > 0.9 and speed > 12.0 and off_road < 0.1:
		want = -clampf((-accel_g - 11.0) * 0.010, 0.0, 0.04)
	pitch = lerpf(pitch, want, 1.0 - exp(-7.0 * dt))
	slip_front = maxf(slip * 0.6, brk * absf(str_in) * v01 * 0.7) if not flying else 0.0
	slip_rear = slip if not flying else 0.0


func _ride(dt: float, thr: float, brk: float, str_in: float) -> void:
	var top := _stat("top_speed")
	var handling := _stat("handling")
	var v01 := clampf(speed / top, 0.0, 1.2)
	var k: float = track.curvature(s)

	# Surface.
	var edge: float = track.half_width(s)
	var beyond := absf(x) - edge
	off_road = clampf(beyond / 1.5, 0.0, 1.0)
	var grip := lerpf(1.0, 0.55, off_road)

	# Longitudinal.
	_update_gearbox(dt, thr)
	var pull := _stat("accel") * GEAR_PULL[gear - 1] * thr
	if _shift > 0.0:
		pull *= 0.25
	pull *= lerpf(1.0, 0.8, off_road)
	var drag := _stat("accel") * GEAR_PULL[5] * v01 * v01 * (1.0 - 0.20 * slipstream)
	var a := pull * (1.0 + 0.10 * slipstream) - drag
	a -= (1.0 - thr) * 1.6 * clampf(speed / 6.0, 0.0, 1.0)
	a -= brk * _stat("brake") * grip * clampf(speed / 1.5, 0.0, 1.0)
	a -= 4.5 * float(track.grade(s)) * clampf(speed / 4.0, 0.0, 1.0)
	a -= off_road * clampf(speed / 4.0, 0.0, 1.0)
	var cap := top * OFF_ROAD_CAP
	if off_road > 0.0 and speed > cap * 0.94:
		a -= off_road * (4.0 + (speed - cap * 0.94) * 1.1)
	a -= slip * 2.5
	a -= absf(str_in) * 0.5 * v01
	speed = maxf(0.0, speed + a * dt)
	accel_g = lerpf(accel_g, a, 1.0 - exp(-7.0 * dt))
	slipstream = move_toward(slipstream, 0.0, dt * 1.5)

	# Lateral: the bars ask for a sideways speed, the bend pushes wide.
	var lat_max := minf(speed * 0.55, lerpf(13.0, 10.0, v01)) * handling
	lat_max *= grip * lerpf(1.0, 1.12, brk)
	var bend := k * speed * speed * DRIFT
	_wobble_phase += dt * lerpf(17.0, 26.0, v01)
	var shimmy := sin(_wobble_phase) * wobble * 2.6 * clampf(speed / 15.0, 0.0, 1.0)
	_shove = lerpf(_shove, 0.0, 1.0 - exp(-3.2 * dt))
	var target := str_in * lat_max - bend + shimmy + _shove
	var response := lerpf(7.5, 4.0, clampf(v01, 0.0, 1.0)) * handling * grip
	lateral_v = lerpf(lateral_v, target, 1.0 - exp(-response * dt))
	var over := (absf(bend) - lat_max) / maxf(lat_max, 1.0)
	var skid := clampf(over * 1.6, 0.0, 1.0) * clampf(speed / 10.0, 0.0, 1.0)
	skid = maxf(skid, brk * absf(str_in) * v01 * 0.7)
	slip = lerpf(slip, skid, 1.0 - exp(-8.0 * dt))

	# Wobble settles unless the ground keeps feeding it.
	wobble = maxf(0.0, wobble - dt * (0.55 + 0.25 * handling))
	if off_road > 0.0 and speed > 8.0:
		wobble = maxf(wobble, off_road * 0.42 * clampf(speed / 30.0, 0.3, 1.0))

	s += speed * dt / clampf(1.0 - x * k, 0.5, 1.6)
	x += lateral_v * dt
	var limit := edge + float(track.shoulder(s))
	if absf(x) > limit:
		x = signf(x) * limit
		if absf(lateral_v) > 4.0:
			wobble = minf(1.2, wobble + 0.35)
			speed *= 0.94
		lateral_v = -lateral_v * 0.25

	var want := atan(k * speed * speed / 18.0)
	want += str_in * 0.52 * clampf(speed / 12.0, 0.0, 1.0) + shimmy * 0.05
	want = clampf(want, -MAX_LEAN, MAX_LEAN)
	lean = lerpf(lean, want, 1.0 - exp(-dt / LEAN_TAU))

	_check_launch()


func _update_gearbox(dt: float, thr: float) -> void:
	var top := _stat("top_speed")
	_shift = maxf(0.0, _shift - dt)
	var old := gear
	if gear < 6 and speed > top * GEAR_TOP[gear - 1] * 0.97:
		gear += 1
	elif gear > 1 and speed < top * GEAR_TOP[gear - 2] * 0.80:
		gear -= 1
	if gear != old:
		_shift = 0.12 if gear > old else 0.08
		gear_changed.emit(gear)
	var want := 0.12 + 0.86 * speed / (top * GEAR_TOP[gear - 1])
	if gear == 1:
		want = maxf(want, 0.12 + 0.42 * thr)
	want -= (1.0 - thr) * 0.05
	rpm01 = lerpf(rpm01, clampf(want, 0.08, 1.0), 1.0 - exp(-14.0 * dt))


func _check_launch() -> void:
	if state != State.RIDING or speed < 14.0:
		return
	var g0: float = track.grade(maxf(0.0, s - 1.5))
	var g1: float = track.grade(s + 1.5)
	var fall := -(g1 - g0) / 3.0 * speed * speed   # downward acceleration the road asks for
	if fall < LAUNCH_G:
		return
	vh = clampf(3.6 + (fall - LAUNCH_G) * 0.13, 3.6, 5.6)
	_vy = float(track.grade(s)) * speed + vh
	h = 0.01
	air_time = 0.0
	_set_state(State.AIRBORNE)


func _fly(dt: float, thr: float, str_in: float) -> void:
	air_time += dt
	_vy -= AIR_GRAVITY * (1.0 if air_time < MAX_AIR else 3.5) * dt
	var climb := float(track.grade(s)) * speed
	_vy = maxf(_vy, climb - MAX_SINK)
	vh = _vy - climb
	h += vh * dt
	speed = maxf(0.0, speed - (0.4 + speed * 0.006) * dt)
	s += speed * dt
	# 30% of the steering authority while the tyres are off the ground.
	lateral_v = lerpf(lateral_v, str_in * 10.0 * _stat("handling"), 1.0 - exp(-4.0 * 0.3 * dt))
	x = _keep_in(x + lateral_v * dt, s)
	lean = lerpf(lean, str_in * 0.25, 1.0 - exp(-3.0 * dt))
	rpm01 = lerpf(rpm01, 0.15 + 0.85 * thr, 1.0 - exp(-5.0 * dt))
	accel_g = lerpf(accel_g, 0.0, 1.0 - exp(-5.0 * dt))
	slip = 0.0
	if h > 0.0:
		return
	var impact := maxf(0.0, -vh)
	h = 0.0
	vh = 0.0
	if state == State.AIRBORNE:
		_set_state(State.RIDING)
	if impact > 2.0:
		wobble = minf(1.2, wobble + impact * 0.025 + absf(lateral_v) * impact * 0.003)
		speed *= 1.0 - clampf(impact * 0.004, 0.0, 0.08)
	_fork_v += clampf(impact * 0.17, 0.0, 2.2)
	_shock_v += clampf(impact * 0.15, 0.0, 2.0)
	landed.emit(impact)


## ---- off the bike -------------------------------------------------------------------------

func _tumble(dt: float) -> void:
	# Bike slides on its side.
	speed = move_toward(speed, 0.0, _bike_decel * dt)
	s += speed * dt
	lateral_v = move_toward(lateral_v, 0.0, 6.0 * dt)
	x = _keep_in(x + lateral_v * dt, s)
	bike_spin += _spin_rate * clampf(speed / 12.0, 0.0, 1.0) * dt
	vh -= AIR_GRAVITY * dt
	h += vh * dt
	if h <= 0.0:
		h = 0.0
		vh = -vh * 0.25 if vh < -3.0 else 0.0
	lean = lerpf(lean, crash_side * 1.42, 1.0 - exp(-9.0 * dt))
	rpm01 = lerpf(rpm01, 0.0, 1.0 - exp(-3.0 * dt))
	slip = clampf(speed / 20.0, 0.0, 1.0)

	# Rider bounces and slides.
	_rider_vh -= 14.0 * dt
	rider_h += _rider_vh * dt
	var grounded := false
	if rider_h <= 0.0:
		rider_h = 0.0
		grounded = true
		if _rider_vh < -2.5:
			_rider_vh *= -0.34
			_tumble_rate *= 0.75
		else:
			_rider_vh = 0.0
	rider_speed = move_toward(rider_speed, 0.0, _rider_decel * dt)
	_rider_vx = move_toward(_rider_vx, 0.0, (6.0 if grounded else 1.0) * dt)
	rider_s += rider_speed * dt
	rider_x = _keep_in(rider_x + _rider_vx * dt, rider_s)
	if grounded:
		_tumble_rate = move_toward(_tumble_rate, minf(rider_speed * 0.9, 10.0), 18.0 * dt)
	rider_tumble += _tumble_rate * dt
	if speed <= 0.0 and rider_speed <= 0.0 and rider_h <= 0.0:
		_tumble_rate = 0.0
		_still += dt
		if _still >= LIE_TIME + GET_UP_TIME:
			foot_dir = 1.0 if s > rider_s else -1.0
			slip = 0.0
			if state == State.BUSTED:
				_ended_body = State.ON_FOOT
			else:
				_set_state(State.ON_FOOT)


## Arrested off the bike: finish the slide and stand up, then wait there beside the fallen bike.
func _stay_down(dt: float) -> void:
	if _ended_body == State.CRASHED:
		_tumble(dt)
		return
	rider_speed = 0.0
	rider_h = 0.0
	h = move_toward(h, 0.0, 6.0 * dt)
	lean = lerpf(lean, crash_side * 1.42, 1.0 - exp(-9.0 * dt))
	rpm01 = move_toward(rpm01, 0.0, dt)


## 0..1 progress of the rider standing up at the end of CRASHED.
func get_up01() -> float:
	if body_state() != State.CRASHED:
		return 1.0
	return clampf((_still - LIE_TIME) / GET_UP_TIME, 0.0, 1.0)


## On foot the view faces the bike: throttle runs toward it, brake backs off, steer is
## screen-relative. Holding throttle long enough calls the bike back for a small penalty.
func _run(dt: float) -> void:
	var ds := s - rider_s
	var dx := x - rider_x
	if absf(ds) > 2.5:
		foot_dir = signf(ds)
	var want := Vector2.ZERO   # x across road, y along road
	if auto_remount:
		if bike_health <= 0.0 and _leave_wreck(dt):
			return
		want = Vector2(dx, ds).normalized()
	elif throttle > brake and absf(steer) < 0.1:
		# Throttle alone runs straight to the bike, also when it lies off to one side.
		want = Vector2(dx, ds).normalized() * (throttle - brake)
	else:
		want = Vector2(steer * foot_dir, (throttle - brake) * foot_dir).limit_length(1.0)
	rider_speed = move_toward(rider_speed, RUN_SPEED * want.length(), 30.0 * dt)
	if want.length() > 0.05:
		var dir := want.normalized()
		rider_heading = lerp_angle(rider_heading, -atan2(dir.x, dir.y), 1.0 - exp(-12.0 * dt))
		rider_s += dir.y * rider_speed * dt
		rider_x = _keep_in(rider_x + dir.x * rider_speed * dt, rider_s)
	rider_h = 0.0
	if bike_health <= 0.0:
		return
	if Vector2(dx, ds).length() < REMOUNT_REACH:
		_begin_remount(REMOUNT_TIME)
		return
	var far := Vector2(dx, ds).length() > RESPAWN_FAR
	if throttle <= 0.5:
		_hold = 0.0
	elif down_time > RESPAWN_AFTER and (far or down_time > RESPAWN_ANYWHERE):
		_hold += dt
	if _hold >= RESPAWN_HOLD:
		_begin_remount(REMOUNT_TIME + RESPAWN_PENALTY)


## A wrecked bike cannot be ridden on. Its rider walks it to the nearest verge and retires there.
## FINISHED takes both out of play: traffic no longer stops for them. True once at the bike.
func _leave_wreck(dt: float) -> bool:
	if Vector2(x - rider_x, s - rider_s).length() > REMOUNT_REACH:
		return false
	if is_player:              # the race is ending; just stand by the bike
		rider_speed = 0.0
		return true
	var side := 1.0 if x >= 0.0 else -1.0
	var limit: float = float(track.half_width(s)) + float(track.shoulder(s))
	var bike_to := side * (limit - 0.95)
	rider_s = move_toward(rider_s, s, PUSH_SPEED * dt)
	rider_x = move_toward(rider_x, _keep_in(x + side * 0.75, s), PUSH_SPEED * 1.5 * dt)
	lean = lerpf(lean, side * 0.16, 1.0 - exp(-5.0 * dt))
	bike_spin = lerp_angle(bike_spin, 0.0, 1.0 - exp(-4.0 * dt))
	x = move_toward(x, bike_to, PUSH_SPEED * dt)
	rider_speed = PUSH_SPEED
	rider_heading = lerp_angle(rider_heading, -side * PI * 0.5, 1.0 - exp(-10.0 * dt))
	if is_equal_approx(x, bike_to) and absf(lean) < 0.2:
		rider_speed = 0.0
		_ended_off = true
		_ended_body = State.ON_FOOT
		_set_state(State.FINISHED)
	return true


func _begin_remount(seconds: float) -> void:
	_remount_len = seconds
	rider_speed = 0.0
	rider_s = s
	rider_x = x
	_set_state(State.REMOUNTING)


func _remount() -> void:
	var p := remount01()
	lean = crash_side * 1.42 * (1.0 - smoothstep(0.05, 0.75, p))
	bike_spin = lerp_angle(bike_spin, 0.0, smoothstep(0.1, 1.0, p) * 0.15)
	rpm01 = lerpf(0.0, 0.25, p)
	if p < 1.0:
		return
	speed = 2.0
	fork = 0.0
	shock = 0.0
	pitch = 0.0
	slip = 0.0
	lateral_v = 0.0
	lean = 0.0
	bike_spin = 0.0
	gear = 1
	health = maxf(health, 60.0)
	invuln = PROTECT_TIME
	_set_state(State.RIDING)
	remounted.emit()


func remount01() -> float:
	return clampf(state_time / _remount_len, 0.0, 1.0)


func _keep_in(px: float, at_s: float) -> float:
	var limit: float = float(track.half_width(at_s)) + float(track.shoulder(at_s))
	return clampf(px, -limit, limit)


func _stat(key: String) -> float:
	return float(stats.get(key, DEFAULT_STATS.get(key, 1.0)))


func _set_state(next: State) -> void:
	state = next
	state_time = 0.0
	state_changed.emit(next)
