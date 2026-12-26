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

const AIR_GRAVITY := 9.81      ## real gravity: the roads are full size, so anything stronger looks like a toy
const DROOP := 0.10            ## metres the suspension and the rider's legs follow a falling road
const MAX_SINK := 15.0         ## m/s toward the road, keeps landings on steep hills fair
## Gearbox. Changing down always ends below where changing up begins, so a steady speed never makes it hunt.
const UP_EASY := 0.82          ## of RideParams.up_at: where a rider who is not in a hurry changes up
const DOWN_EASY := 0.55        ## .. and down again, rolling along
const DOWN_HARD := 0.78        ## .. on the brakes or at full throttle
const CUT_UP := 0.12           ## seconds without drive
const CUT_DOWN := 0.08
const VERGE_SOFT := 1.5        ## metres over which loose ground takes hold
const EDGE_FROM := 0.04        ## the last metres before the end of the verge push back from here
const EDGE_STIFF := 12.0       ## 1/s
const EDGE_GIVE := 0.30        ## metres he can press into it
const DRIFT := 0.30            ## drift speed = curvature * speed^2 * DRIFT
const MAX_LEAN := PI / 4.0
const OFF_ROAD_CAP := 0.45     ## of top speed
const RIDER_GRIP := 10.0        ## m/s^2; leathers really give about 7.6, a third more keeps the wait short; half as much again on dirt
const BIKE_GRIP := 7.5          ## m/s^2; a bike on its side really gives about 5.4
const DROP := 0.7               ## metres his middle falls from the saddle until he lies on the road
const SIDE_SPEED := 7.5        ## m/s, quickest way across the road
const TURN_ACROSS := 2.6       ## metres, sets the tightest circle at walking pace
const RUN_SPEED := 5.6
const RUN_ACCEL := 9.0
const RUN_BRAKE := 6.0
const LIE_TIME := 0.15
const GET_UP_TIME := 1.2
const REMOUNT_TIME := 2.4      ## crouch, lift the bike, swing the leg over, sit
const IDLE_RUN := 1.0          ## seconds without any input before the rider runs back by himself
const STAND_LAT := 0.55        ## where he stands beside the bike, metres from its tyre line
const STAND_FWD := 0.05
const LIFT_FROM := 0.55        ## seconds into the remount: hands take the weight ..
const LIFT_TO := 1.30          ## .. and the bike is upright
const LET_GO_BEFORE := 1.55    ## arrested before this he lets the bike down again
const PROTECT_TIME := 1.5
const PUSH_SPEED := 1.9        ## m/s, walking a wreck off the road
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
var rear_brake := 0.0          ## the rear brake alone, 0..1
var bend_carry := DRIFT        ## how hard a bend carries the bike wide; the player's is set by "Steering help"
var straighten := 1.0          ## how quickly the bike settles along the road when the bars are let go
var gear := 1
var rpm01 := 0.0               ## true engine speed: 0 at idle, 1 at the limiter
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
var forecourt := 0.0           ## metres of paved ground past the verge on the riders' side here: a fuel station in free roam, set by Fuel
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
var rider_twist := 0.0         ## roll about his own long axis while tumbling
var land_kind := 0             ## how he comes to rest: 0 on his front, 1 on his back, 2 on a side
var land_mirror := false       ## which arm and leg he uses to get up
var pushing := false           ## walking a wreck to the verge
var auto_remount := true       ## AI rider runs to the bike by itself; PlayerBike turns it off
var visual: BikeVisual
var make_visual := true

var _vy := 0.0                 # vertical world velocity
var _gap := 0.0                # how far the road has dropped away, before the tyres lift
var _slope := 0.0              # rise of the road under the bike a moment ago
var _shift := 0.0              # seconds of the gear change left
var _ratio := 0.0              # belt drive: speed at the limiter in the ratio it has now
var _in_gear := 0.0            # seconds since the last one
var _hurry := 0.0              # how hard he has been on the throttle lately
var _revs := 0.12              # engine speed as a share of the limiter
var _shove := 0.0              # sideways speed left over from hits, fades slowly
var _wobble_phase := 0.0
var _rider_vx := 0.0
var _rider_vh := 0.0
var _planned := false          # the slide is laid out on its first step, see _plan_slide()
var _launch := 0.0             # bike speed when it went down
var clear_x := NAN             ## set by CrashSystem: both must end beyond this line, clear of a vehicle ..
var clear_side := 1.0          ## .. on this side of it
var _slide_t := 0.0
var _bike_go: Slide
var _rider_go: Slide
var _air := 0.4                # seconds until he first touches the road
var _turn_t := 0.5             # seconds his body turns over
var _h0 := 0.0
var _heading0 := 0.0
var _spin0 := 0.0
var _spin_go := 0.0            # total yaw of the sliding bike
var _yaw_go := 0.0
var _turn_go := 0.0            # total somersault and long-axis roll of the rider
var _twist_go := 0.0
var _run_v := Vector2.ZERO     # x, s
var _idle := 0.0
var _mount_t := 0.0
var _mount_from := Vector3.ZERO  # lateral, forward, heading in the frame of the bike
var _still := 0.0
var _fork_v := 0.0
var _shock_v := 0.0
var _rp: RideParams            # chassis numbers for these stats, see chassis()
var _rp_stats: Dictionary
var _drive := 0.0              # throttle as the engine has answered it
var _bite := 0.0               # brake as the pads have answered it
var _rear_bite := 0.0          # the same for the rear brake alone
var _tow := 0.0                # slipstream asked for this tick
var _lift := 0.0               # front wheel up (+) under power, rear wheel up (-) under the brakes, radians
var _wet := -1.0               # wetness of this road, 0..1
var _lat_a := 0.0              # sideways pull of the tyres in the world, m/s^2: this is what the lean shows
var _lat_j := 0.0
var _bar := 0.0                # how far the bars were turned a moment ago
var _lean_v := 0.0
var _yaw := 0.0                # the rear tyre stepping out, radians
var _heavy := 1.0              # weight on the road: below 1 over crests, above 1 in dips
var _climb := 0.0
var _ended_off := false        # BUSTED or FINISHED while off the bike
var _ended_body: State = State.ON_FOOT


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
		_turn_engine(chassis().idle, 0.3, dt)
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
			_remount(dt)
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
			_turn_engine(chassis().idle, 0.3, dt)
	if bike_spin != 0.0 and is_riding():
		_straighten(dt)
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
	return -atan2(lateral_v - _shove * 0.8, maxf(speed, 5.0)) - _yaw * clampf(speed / 10.0, 0.0, 1.0)


## Road frame that also works before the start and past the end of the track.
func road_frame(at_s: float) -> Transform3D:
	var first := float(track.call("min_s")) if track.has_method("min_s") else 0.0
	var last := float(track.call("max_s")) if track.has_method("max_s") \
			else (float(track.get("length")) if track.get("length") != null else INF)
	var inside := clampf(at_s, first, last)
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


## Less wind behind somebody. Builds up and decays by itself, so call every tick while in another bike's wake.
func set_slipstream(amount: float) -> void:
	_tow = maxf(_tow, clampf(amount, 0.0, 1.0))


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
	_start_slide(impulse)
	health = maxf(0.0, health - fall_damage(_launch))
	bike_health = maxf(0.0, bike_health - (7.0 + _launch * 0.22) / maxf(0.3, _stat("toughness")))
	wobble = 0.0
	_shove = 0.0
	slipstream = 0.0
	attack_anim = ""
	attack_t = 0.0
	_still = 0.0
	_idle = 0.0
	pushing = false
	foot_dir = 1.0
	down_time = 0.0
	throttle = 0.0
	brake = 0.0
	_set_state(State.CRASHED)
	crashed.emit(cause)
	if bike_health <= 0.0:
		wrecked.emit()


## What a fall costs the rider: 10 at 60 km/h, 40 at 160 km/h.
static func fall_damage(v: float) -> float:
	return clampf((v - 7.4) * 1.08, 1.0, 70.0)


## 0..1, how hard the last crash was, for the damage that shows.
func crash_severity() -> float:
	return clampf(_launch / 42.0, 0.08, 1.0)


## The bike looks as good as new; its health is the caller's business.
func reset_damage() -> void:
	if visual != null and visual.has_method("reset_damage"):
		visual.reset_damage()


func bust() -> void:
	attack_anim = ""
	_ended_off = is_dismounted()
	if _ended_off:             # arrested on foot: the bike stays where it lies
		_ended_body = state
		if state == State.REMOUNTING and _mount_t < LET_GO_BEFORE:
			_ended_body = State.ON_FOOT        # lets the bike down again and steps back
		_run_v = Vector2.ZERO
		pushing = false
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

## The only place riding physics happens, on the ground and in the air. How fast, how far and which
## bends hold is set by the shop stats; RideParams gives each kind of bike its weight, roll and springs.
func integrate(dt: float, thr: float, brk: float, str_in: float) -> void:
	var p := chassis()
	if speed < 0.5:                # standing, or just back on the bike: nothing left over from before
		_lat_a = 0.0
		_lat_j = 0.0
		_lean_v = 0.0
		_yaw = 0.0
		_heavy = 1.0
	rear_brake = rear_brake if is_player and state != State.FINISHED else 0.0
	_rear_bite = lerpf(_rear_bite, rear_brake, 1.0 - exp(-dt / (0.08 if rear_brake > _rear_bite else 0.04)))
	# The engine and the brakes answer a moment after the hand.
	_drive = lerpf(_drive, thr, 1.0 - exp(-dt / (0.05 if thr > _drive else 0.04)))
	_bite = lerpf(_bite, brk, 1.0 - exp(-dt / (0.10 if brk > _bite else 0.04)))
	if h > 0.0:
		_fly(dt, thr, str_in)
	else:
		_ride(dt, _drive, _bite, str_in, p)
	_suspend(dt, thr, brk, p)


## Weights, lengths and springs of this kind of bike.
func chassis() -> RideParams:
	if _rp == null or not is_same(stats, _rp_stats):
		_rp = RideParams.make(stats)
		_rp_stats = stats
	return _rp


## Suspension. fork and shock are metres of travel from where the bike sits at rest, + pressed in. The sprung weight
## (body and rider) bounces on them at 1.6 to 2.5 Hz with about a third of critical damping: one dive, one rebound, still.
const REACH := 0.055           ## how far a hanging wheel drops
const HARD_HIT := 3.0          ## 1/m; dampers push back with the square of a fast blow
var _nose_hit := 0.0           # fall speed the fork has yet to take: the rear tyre lands first
var _nose_t := 0.0
var _nose_rate := 20.0
var _touch := 1.0              # seconds since the tyres came down
var _rough := false            # off the tarmac a moment ago
var _seam_s := 0.0


func _suspend(dt: float, thr: float, brk: float, p: RideParams) -> void:
	var v01 := clampf(speed / _stat("top_speed"), 0.0, 1.1)
	var flying := h > 0.0
	_touch = 0.0 if flying else _touch + dt
	# Braking throws weight onto the front tyre, power onto the rear; crests lift both, dips press both.
	var shift := accel_g * p.cg_h / (RideParams.G * p.wheelbase)
	load_front = 0.0 if flying else clampf(p.front_static - shift, 0.03, 0.97)
	var press := _heavy / maxf(cos(lean), 0.7)
	var reach := minf(_gap * 0.6, 0.05)
	var fork_to := -REACH
	var shock_to := -REACH
	if not flying:
		_bumps(p)
		var wave := 0.004 * v01 + 0.016 * off_road * clampf(speed / 10.0, 0.0, 1.0)      # long swells of the surface
		shock_to = -reach + p.travel_r * 0.50 * ((1.0 - load_front) * press / (1.0 - p.front_static) - 1.0) \
			+ sin((s - p.wheelbase) * lerpf(0.31, 0.95, off_road)) * wave
		if _nose_hit > 0.0:
			_nose_t += dt
			if pitch * p.wheelbase < 0.02 or _nose_t > 0.10:
				_fork_v += _nose_hit
				_nose_hit = 0.0
		if _nose_hit <= 0.0:
			fork_to = -reach + p.travel_f * 0.50 * (load_front * press / p.front_static - 1.0) + sin(s * lerpf(0.31, 0.95, off_road)) * wave
	var front := _spring(fork, _fork_v, fork_to, minf(p.travel_f * 0.9, 0.12), p, dt)
	fork = front.x
	_fork_v = front.y
	# A cruiser's rear tyre has little room under its mudguard.
	var rear := _spring(shock, _shock_v, shock_to, minf(p.travel_r * 0.9, 0.12) if p.travel_r > 0.10 else 0.048, p, dt)
	shock = rear.x
	_shock_v = rear.y
	var want := 0.0
	if flying:
		# Points along the flight path, and is brought level with the road, rear tyre first, to land.
		var path := atan(_vy / maxf(speed, 5.0)) - atan(float(track.grade(s)))
		var near := 1.0 - smoothstep(0.15, 0.55, h / maxf(-vh, 0.01)) if vh < 0.0 else 0.0
		want = lerpf(clampf(path + 0.02, -0.10, 0.25), 0.05, near) + thr * 0.02 - brk * 0.03
	else:
		want = _lift
	# With the rear tyre down the nose drops on at the speed of the fall.
	pitch = lerpf(pitch, want, 1.0 - exp(-(_nose_rate if _touch < 0.25 and not flying else 7.0) * dt))
	if flying:
		slip_front = 0.0
		slip_rear = 0.0


## One spring and damper, stiffer the deeper it goes. Returns the new travel and its speed.
func _spring(at: float, going: float, to: float, most: float, p: RideParams, dt: float) -> Vector2:
	var k := p.spring * p.spring
	going += ((to - at) * k - maxf(0.0, at - most * 0.6) * k * 5.0 - going * 2.0 * maxf(p.damp * 0.62, 0.35) * (1.0 if going > 0.0 else 1.2) * p.spring) * dt
	if going > 0.0:
		going /= 1.0 + HARD_HIT * going * dt
	at += going * dt
	if at > most:
		return Vector2(most, minf(going, 0.0))
	if at < -REACH:
		return Vector2(-REACH, maxf(going, 0.0))
	return Vector2(at, going)


## Seams, patches and stones: each knocks the front and then the rear wheel up. The same ones on every lap.
func _bumps(p: RideParams) -> void:
	var gap := lerpf(17.0, 4.0, off_road)
	var way := s - _seam_s
	_seam_s = s
	if way <= 0.0 or way > 3.0:
		return
	var knock := clampf(speed / 18.0, 0.0, 1.0) * (1.0 + off_road)
	for wheel in 2:
		var at := s + p.wheelbase * (0.5 - wheel)
		var cell := floorf(at / gap)
		var seam := (cell + 0.2 + 0.6 * _hash(cell)) * gap
		if at >= seam and at - way < seam:
			_knock(wheel, knock * lerpf(0.10, 0.42, _hash(cell + 0.5)))
	var rough := off_road > 0.02
	if rough != _rough:                 # over the kerb or the edge of the tarmac
		_rough = rough
		_knock(0, 0.55 * clampf(speed / 12.0, 0.0, 1.0))
		_knock(1, 0.45 * clampf(speed / 12.0, 0.0, 1.0))


func _knock(wheel: int, v: float) -> void:
	if wheel == 0:
		_fork_v += v
	else:
		_shock_v += v


static func _hash(n: float) -> float:
	return fposmod(sin(n * 127.1) * 43758.5, 1.0)


func _ride(dt: float, thr: float, brk: float, str_in: float, p: RideParams) -> void:
	var top := _stat("top_speed")
	var handling := _stat("handling")
	var v01 := clampf(speed / top, 0.0, 1.2)
	var k: float = track.curvature(s)
	var rear := _rear_bite

	# Surface. Wet tarmac holds a little less, dirt and grass about half.
	var edge: float = track.half_width(s)
	var beyond := absf(x) - edge
	if forecourt > 0.0 and x * RoadTrack.KEEP > 0.0:
		beyond = 0.0
	var was_off := off_road
	off_road = clampf(beyond / VERGE_SOFT, 0.0, 1.0)
	if _wet < 0.0:
		var place_of: Variant = track.get("venue")
		_wet = clampf(Graphics.wetness_for(place_of), 0.0, 1.0) if place_of is Dictionary and not place_of.is_empty() else 0.0
	var grip := lerpf(1.0 - 0.14 * _wet, 0.55, off_road)
	if absf(off_road - was_off) > 0.0 and signf(off_road - 0.25) != signf(was_off - 0.25) and speed > 6.0:
		_fork_v += clampf(speed * 0.022, 0.2, 0.8)          # over the edge of the tarmac
		_shock_v += clampf(speed * 0.018, 0.2, 0.7)

	# lat_max: sideways speed that full steering is worth; it also says which bends hold.
	var lat_max := minf(speed * 0.55, lerpf(13.0, 10.0, v01)) * handling * grip
	var needs := k * speed * speed                          # what the bend asks of the tyres, m/s^2
	var push_wide := needs * DRIFT
	var rolling := clampf((speed - 3.0) / 7.0, 0.0, 1.0)
	# What the tyres give sideways on a straight: about 1.1 to 1.3 g. Braking takes its share.
	var side_max := RideParams.G * RideParams.SIDE_USE * p.mu * grip * clampf(_heavy, 0.5, 1.1)
	side_max *= sqrt(1.0 - 0.5 * minf(brk * brk + 0.4 * rear * rear, 1.0)) * (1.0 - 0.35 * minf(wobble, 1.0)) * (1.0 - maxf(_lift, 0.0))
	var side := maxf(absf(push_wide) / maxf(lat_max, 1.0) * rolling, 0.75 * minf(absf(_lat_a) / maxf(side_max, 1.0), 1.0))
	var spare := sqrt(1.0 - 0.6 * minf(side * side, 1.0))
	var light := clampf(_heavy, 0.6, 1.0)
	var stopping := brk * p.brake_hard * minf(grip, 1.0) * spare * light
	stopping += rear * (1.0 - 0.85 * brk) * minf(RideParams.REAR_BRAKE, p.brake_hard * 0.45) * grip * spare * light
	stopping *= clampf(speed / 1.5, 0.0, 1.0)

	# Longitudinal. No more drive than keeps the front wheel near the road, or than the ground holds.
	var gear_v := _update_gearbox(dt, thr, brk, p)
	var revs := speed / gear_v
	var clutch := lerpf(p.idle, RideParams.LAUNCH_REVS, thr) if gear == 1 else p.idle      # slips until the wheel has caught up
	_turn_engine(maxf(revs, clutch), 0.03 if _shift > 0.0 or _touch < 0.2 else 0.012, dt)
	var pull := p.pull * p.torque_at(maxf(revs, clutch)) / gear_v * thr * clampf((1.01 - revs) * 100.0, 0.0, 1.0)
	if _shift > 0.0:
		pull *= 0.2
	var holds := p.wheelie_a * lerpf(1.0, 0.52, off_road) * (1.0 - 0.18 * _wet)
	var spin := clampf(pull / holds - 1.0, 0.0, 1.0) * rolling * (1.0 if off_road + _wet > 0.05 else 0.3)
	pull = minf(pull, holds) * lerpf(0.70, 1.0, clampf(speed / 5.0, 0.0, 1.0))      # the clutch slips off the line
	var drag := p.drag_at(speed) * (1.0 - RideParams.TOW * slipstream) + p.roll_res * RideParams.G * minf(speed, 1.0)
	# Engine braking comes from the revs and the gear, and lets go when he pulls the clutch near idle. The rear tyre
	# holds only so much: under full braking it replaces brake instead of adding to it.
	if _shift <= 0.0:
		drag += (1.0 - thr) * lerpf(p.hold_low, p.hold_high, revs) / gear_v * clampf((revs - p.idle) * 12.0, 0.0, 1.0) * (1.0 - 0.85 * brk * brk * brk)
	var a := (pull - drag) * p.spin_up[5 if p.belt else gear - 1]       # a belt lets the engine keep its revs
	a -= stopping
	a -= 4.5 * float(track.grade(s)) * clampf(speed / 4.0, 0.0, 1.0)
	# The tyres sink in bit by bit: hardly felt on the edge of the tarmac, in full a metre and a half further out.
	var sunk := smoothstep(0.0, 1.0, off_road)
	a -= sunk * clampf(speed / 4.0, 0.0, 1.0)
	var fast := speed - top * OFF_ROAD_CAP * 0.94
	if sunk > 0.0 and fast > 0.0:
		a -= sunk * (4.0 * minf(fast / 3.0, 1.0) + fast * 1.1)
	a -= slip * 2.5 * minf(side, 1.0)
	a -= wobble * 1.5 * rolling
	a -= absf(str_in) * 0.5 * v01
	speed = maxf(0.0, speed + a * dt)
	accel_g = lerpf(accel_g, a, 1.0 - exp(-7.0 * dt))
	slipstream = move_toward(slipstream, _tow, dt * (1.4 if _tow > slipstream else 2.0))
	_tow = 0.0

	# Lateral. The bars ask for a sideways speed, the bend asks for its share, and the bike has to lean for
	# both: _lat_a is the pull of the tyres, the lean belongs to it, and nothing else moves the bike sideways.
	# A little brake loads the front tyre and helps it turn; all of it uses the grip up.
	lat_max *= 1.0 + 0.30 * brk * (1.0 - brk) + 0.10 * rear
	var bend := push_wide
	if bend_carry > DRIFT:
		# More steering for the player, but full lock still holds every bend the rivals can hold.
		bend = signf(k) * clampf(absf(needs) * bend_carry, absf(bend), maxf(absf(bend), lat_max * 0.62))
	_wobble_phase += dt * lerpf(17.0, 26.0, v01)
	_shove = lerpf(_shove, 0.0, 1.0 - exp(-3.2 * dt))
	var skilled := 1.0 if is_player else 1.4      # rivals cannot see trouble coming as a person does, so they roll quicker
	var quick := 2.0 * skilled / (p.roll_tau * RideParams.ROLL_WEIGHT * lerpf(0.85, 1.15, minf(v01, 1.0)))      # 1/s, how soon it is over
	var going := lateral_v + (_lat_a - needs) * 1.6 / quick      # where the lean it has now is taking it
	var response := minf(lerpf(7.5, 4.0, minf(v01, 1.0)) * handling * grip, quick * 0.45) * (1.0 - 0.4 * minf(wobble, 1.0))
	var across := minf(lat_max, SIDE_SPEED * handling)
	var tips_in := float(track.curvature(s + speed * (2.0 / quick + 0.22))) * speed * speed      # while he steers he leans in time for the bend
	var ask := tips_in + (clampf(str_in * lat_max - bend, -maxf(across, absf(bend)), maxf(across, absf(bend))) + _shove - going) * response
	_bar = lerpf(_bar, absf(str_in), 1.0 - exp(-14.0 * dt))
	if straighten < 1.0:
		# Hands off: he runs straight on. Low help settles him along the road, but never leans him into a bend.
		var calm := response * straighten
		if needs * lateral_v < 0.0:
			calm = lerpf(calm, minf(calm, 0.35), clampf(absf(needs) / 2.5, 0.0, 1.0))
		calm = lerpf(response, calm, clampf(speed / 8.0, 0.0, 1.0))
		var free := (_shove - lateral_v) * calm
		if straighten > 0.0 and _lat_a * needs > 0.0:
			# In a bend a bike that has been leaned over stays over and comes up slowly, it does not snap upright.
			var stays := minf(absf(_lat_a), absf(needs)) * lerpf(0.0, 0.93, clampf(absf(needs) / 5.0, 0.0, 1.0))
			free = maxf(free, stays) if needs > 0.0 else minf(free, -stays)
		ask = lerpf(free, ask, smoothstep(0.0, 0.10, _bar))
	var give := minf(side_max, speed * speed / TURN_ACROSS)
	var most := maxf(give, minf(maxf(absf(needs), absf(tips_in)) + give * 0.95, lat_max * 3.6))      # bends hold more than a real road would
	ask = clampf(ask, -most if tips_in < 0.0 else -give, most if tips_in > 0.0 else give)
	if _lat_a == 0.0 and state_time <= dt * 1.5 and speed > 5.0:
		# Down from a jump: the tyres grip with the lean he has, and for the bend if he already steers into it.
		_lat_a = lerpf(RideParams.G * tan(clampf(lean, -0.5, 0.5)), needs, clampf(str_in * signf(needs) * 1.2, 0.0, 0.9))
	var tip := lean - p.lean_for(_lat_a)          # what a kick or a landing has added
	var was := _lat_a
	var pulled := RideParams.settle(_lat_a, _lat_j, ask, quick * (1.25 if absf(ask) < absf(_lat_a) else 1.0), dt)
	var turned := absf(p.lean_for(pulled.x) - p.lean_for(was)) / dt
	var share := minf(1.0, p.roll_rate * RideParams.ROLL_RATE_USE * skilled * clampf(speed / 9.0, 0.35, 1.0) / maxf(turned, 0.01))
	_lat_a = lerpf(was, pulled.x, share)
	_lat_j = pulled.y * share
	lateral_v += (_lat_a - needs + tip * 3.0 * rolling) * dt
	if speed < 3.0:
		lateral_v = move_toward(lateral_v, 0.0, (3.0 - speed) * 1.5 * dt)      # feet down
	var shaken := RideParams.settle(tip, _lean_v, sin(_wobble_phase) * wobble * 0.10 * rolling, quick * 1.3, dt)
	_lean_v = shaken.y
	lean = p.lean_for(_lat_a) + shaken.x

	# What is asked beyond the grip slides: the front runs wide, the rear steps out.
	var over := (absf(bend) - lat_max) / maxf(lat_max, 1.0)
	var skid := clampf(over * 1.6, 0.0, 1.0) * clampf(speed / 10.0, 0.0, 1.0)
	var front_use := sqrt(pow(brk * minf(p.brake_hard * 0.92 / p.stoppie_a, 0.95), 2.0) + side * side)
	var rear_use := sqrt(pow(pull * (1.0 - side * 0.3) / (p.wheelie_a * 1.25), 2.0) + side * side)
	rear_use = maxf(rear_use, front_use * (1.0 + 0.15 * brk))     # hard braking leaves the rear light
	rear_use = maxf(rear_use, sqrt(pow(rear * lerpf(1.02, 1.25, brk), 2.0) + side * side))
	var ease_in := 1.0 - exp(-8.0 * dt)
	slip_front = lerpf(slip_front, maxf(skid * 0.6, clampf((front_use - 1.0) * 1.6, 0.0, 1.0) * rolling), ease_in)
	slip_rear = lerpf(slip_rear, maxf(maxf(skid, spin), clampf((rear_use - 1.0) * 1.6, 0.0, 1.0) * rolling), ease_in)
	slip = maxf(slip_front, slip_rear)
	_yaw = lerpf(_yaw, clampf(slip_rear * 0.30, 0.0, 0.16 + 0.10 * rear) * signf(lean) * clampf(absf(lean) * 4.0, 0.0, 1.0) * rolling, 1.0 - exp(-6.0 * dt))

	# Front wheel up when a strong bike pulls hard out of a slow corner, rear wheel light at the very limit of
	# the brakes. Both follow the hand and stop by themselves: nobody falls off from them.
	var up := pull / p.wheelie_a * clampf(1.15 - speed / 60.0, 0.0, 1.0) if gear < 4 else 0.0
	var flat := 1.0 - smoothstep(0.45, 0.85, absf(lean))
	var lift := clampf((up - 0.72) * 0.9, 0.0, 0.20) * flat * (1.0 - rear) if speed > 4.0 else 0.0
	if stopping > 0.0 and speed > 7.0 and off_road < 0.1:
		lift = -clampf((stopping / p.stoppie_a - 0.74) * 0.38, 0.0, 0.065) * flat * brk
	_lift = lerpf(_lift, lift, 1.0 - exp(-(4.0 if absf(lift) > absf(_lift) else 7.0) * dt))

	# Wobble settles unless the ground keeps feeding it.
	wobble = maxf(0.0, wobble - dt * (0.55 + 0.25 * handling))
	if off_road > 0.0 and speed > 8.0:
		wobble = maxf(wobble, off_road * 0.42 * clampf(speed / 30.0, 0.3, 1.0))

	s += speed * dt / clampf(1.0 - x * k, 0.5, 1.6)
	x += lateral_v * dt
	# The end of the verge gives a little and pushes back, as a rail or a bank does, instead of stopping him dead.
	var limit := edge + float(track.shoulder(s)) + (forecourt if x * RoadTrack.KEEP > 0.0 else 0.0)
	var press := absf(x) - limit + EDGE_FROM
	if press > 0.0:
		var out := lateral_v * signf(x)
		lateral_v -= signf(x) * (EDGE_STIFF * EDGE_STIFF * press + (1.5 if out > 0.0 else 0.9) * EDGE_STIFF * out) * dt
		if out > 1.0:
			wobble = minf(1.2, wobble + out * 1.6 * dt)
			speed *= maxf(0.0, 1.0 - out * 0.3 * dt)
		if absf(x) > limit + EDGE_GIVE:
			x = signf(x) * (limit + EDGE_GIVE)
			lateral_v = signf(x) * minf(lateral_v * signf(x), 0.0)

	# How hard the road presses back over crests and through dips.
	var climb := float(track.grade(s)) * speed
	_heavy = lerpf(_heavy, clampf(1.0 + (climb - _climb) / dt / AIR_GRAVITY, 0.2, 1.6), 1.0 - exp(-12.0 * dt))
	_climb = climb

	_check_launch(dt)


## Six gears. Flat out he changes up where the next one begins to pull more, sooner when he is just riding along;
## down for the corner on the brakes, and for more pull at full throttle. Returns the speed at the limiter in this gear.
func _update_gearbox(dt: float, thr: float, brk: float, p: RideParams) -> float:
	if p.belt:
		return _belt(dt, thr, p)
	_shift = maxf(0.0, _shift - dt)
	_in_gear += dt
	_hurry = lerpf(_hurry, minf(thr / 0.85, 1.0), 1.0 - exp(-dt / (0.25 if thr > _hurry else 0.7)))
	var old := gear
	if _shift <= 0.0:
		if gear < 6 and (speed > p.gear_top[gear - 1] or (thr > 0.02 and brk < 0.05 and _in_gear > 0.25 \
				and speed > p.up_at[gear - 1] * lerpf(UP_EASY, 1.0, _hurry))):
			gear += 1
		elif gear > 1 and (_in_gear > 0.25 or brk > 0.05 or speed < 4.0) \
				and speed < p.up_at[gear - 2] * lerpf(DOWN_EASY, DOWN_HARD, maxf(_hurry, minf(brk * 1.5, 1.0))):
			gear -= 1
	if gear != old:
		_shift = CUT_UP if gear > old else (CUT_DOWN if speed > 4.0 else 0.0)
		_in_gear = 0.0
		gear_changed.emit(gear)
	return p.gear_top[gear - 1]


## A scooter without gears: the belt moves so that the engine turns as fast as the throttle asks while the bike gains speed.
## Nothing is cut and no gear is announced. Returns the same as a gear would: the speed at the limiter in this ratio.
func _belt(dt: float, thr: float, p: RideParams) -> float:
	gear = 1
	var to := clampf(speed / lerpf(RideParams.BELT_LOW, RideParams.BELT_HIGH, thr), p.gear_top[0], p.gear_top[5])
	_ratio = to if _ratio == 0.0 else lerpf(_ratio, to, 1.0 - exp(-dt / 0.22))
	_ratio = maxf(_ratio, minf(speed / 0.97, p.gear_top[5]))        # never past the limiter
	return _ratio


## The crankshaft on its way to `to` (share of the limiter). tau: seconds; short with the clutch home.
func _turn_engine(to: float, tau: float, dt: float) -> void:
	var low := chassis().idle
	_revs = clampf(lerpf(_revs, to, 1.0 - exp(-dt / tau)), low, 1.02)
	rpm01 = clampf((_revs - low) / (1.0 - low), 0.0, 1.0)


## Engine speed in turns a minute.
func rpm() -> float:
	return _revs * chassis().limiter


## The tyres stay down as long as the road falls away no faster than the bike does. Past that a gap
## opens; fork, shock and the rider's legs reach after the road first, so ripples never lift the bike.
func _check_launch(dt: float) -> void:
	var slope: float = track.grade(s)
	var climb := slope * speed
	if _gap <= 0.0:                # the bike runs along the road, also when a hit has just taken speed off it
		_vy = _slope * speed
	if state != State.RIDING or absf(slope - _slope) > 0.03:       # put somewhere else
		_gap = 0.0
		_slope = slope
		_vy = climb
		return
	_slope = slope
	_vy -= AIR_GRAVITY * dt
	_gap += (_vy - climb) * dt
	if _gap <= 0.0:
		_gap = 0.0
		_vy = climb
		return
	if _gap < (DROOP if _vy - climb > 0.4 else DROOP * 2.0):       # hardly parting any more: no hop worth the name
		return
	_gap = 0.0
	vh = _vy - climb
	h = maxf(vh * dt, 0.001)
	air_time = 0.0
	_set_state(State.AIRBORNE)


func _fly(dt: float, thr: float, str_in: float) -> void:
	air_time += dt
	_vy -= AIR_GRAVITY * dt
	_slope = track.grade(s)
	var climb := _slope * speed
	_vy = maxf(_vy, climb - MAX_SINK)
	vh = _vy - climb
	h += vh * dt
	speed = maxf(0.0, speed - (0.4 + speed * 0.006) * dt)
	s += speed * dt
	# 30% of the steering authority while the tyres are off the ground.
	lateral_v = lerpf(lateral_v, str_in * 10.0 * _stat("handling"), 1.0 - exp(-4.0 * 0.3 * dt))
	var room := maxf(_limit(s), absf(x))     # a hop off the end of the verge starts where he is
	x = clampf(x + lateral_v * dt, -room, room)
	lean = lerpf(lean, str_in * 0.25, 1.0 - exp(-3.0 * dt))
	_lat_a = 0.0
	_lat_j = 0.0
	_lean_v = 0.0
	_yaw = lerpf(_yaw, 0.0, 1.0 - exp(-6.0 * dt))
	_heavy = 1.0
	_climb = climb
	# Nothing holds the rear wheel back: the revs run up on the throttle and hang on without it.
	var p := chassis()
	_turn_engine(lerpf(clampf(speed / (maxf(_ratio, p.gear_top[0]) if p.belt else p.gear_top[gear - 1]) * 0.95, p.idle, 1.0), 1.0, thr), 0.25, dt)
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
	# The wheels stop, bike and rider go on down at the same speed until the springs have caught them.
	_shock_v += minf(impact, 9.0)
	_nose_hit = minf(impact, 9.0)
	_nose_t = 0.0
	_nose_rate = clampf(impact * 13.0, 10.0, 60.0)
	landed.emit(impact)


## ---- off the bike -------------------------------------------------------------------------
## Nobody is ever put somewhere: the slide is laid out once so that both come to rest in reach
## of each other, and everything after that is walked.

## One body coming to rest: it keeps its speed while it flies, then friction slows it evenly. Sideways it is
## either carried along with that, or knocked aside at once (aside = seconds).
class Slide:
	var at := Vector2.ZERO         # x, s
	var go := Vector2.ZERO
	var bow := 0.0                 # it keeps straight on where the road bends
	var pace := 0.0
	var fly := 0.0
	var time := 0.0
	var aside := 0.0
	var t0 := 0.0

	func _init(from: Vector2, by: Vector2, v: float, air: float, knock := 0.0) -> void:
		at = from
		go = by
		var d := absf(by.y)
		pace = maxf(absf(v), sqrt(6.0 * d))         # nothing glides on as if on ice
		fly = minf(air, 0.8 * d / pace) if pace > 0.0 else 0.0
		time = fly + 2.0 * (d - pace * fly) / pace if pace > 0.05 else 0.0
		aside = minf(maxf(knock, 0.3), maxf(time, 0.6)) if knock > 0.0 else 0.0
		if aside <= 0.0 and absf(by.x) > 2.5 * time:       # hardly any way forward: sideways takes its own time
			aside = maxf(absf(by.x) / 2.5, 0.3)
		time = maxf(time, maxf(aside, 0.5))

	## Share of the way, and how fast that grows.
	func part(t: float) -> Vector2:
		t -= t0
		var d := absf(go.y)
		if d < 0.05:
			return Vector2(_ease(t / time), 2.0 / time * maxf(0.0, 1.0 - t / time))
		var stop := 2.0 * (d - pace * fly) / pace
		var on := clampf(t - fly, 0.0, stop)
		return Vector2((pace * (minf(t, fly) + on - on * on / (2.0 * stop))) / d, pace * (1.0 - on / stop) / d)

	func _ease(u: float) -> float:
		u = clampf(u, 0.0, 1.0)
		return 1.0 - (1.0 - u) * (1.0 - u)

	func end() -> float:
		return t0 + time

	## x, s
	func pos(t: float) -> Vector2:
		var p := part(t).x
		return at + Vector2(go.x * (_ease((t - t0) / aside) if aside > 0.0 else p) + bow * p * (1.0 - p), go.y * p)


## Velocities at the moment of the crash. The caller may still change speed, s and lateral_v
## (a bike stopped by a truck), so the slide itself is laid out on the next step.
func _start_slide(impulse: Vector3) -> void:
	rider_s = s
	rider_x = x
	rider_h = h
	rider_speed = clampf(speed - impulse.z, -8.0, 80.0)
	rider_heading = heading() + bike_spin
	rider_tumble = 0.0
	rider_twist = 0.0
	_rider_vx = clampf(lateral_v * 0.6 + impulse.x * 0.8, -6.0, 6.0)
	_rider_vh = clampf(0.3 + impulse.y * 0.8 + maxf(vh, 0.0), 0.3, 4.6)
	bike_spin += heading()
	_launch = speed
	lateral_v = clampf(lateral_v * 0.5 + impulse.x * 0.35, -5.0, 5.0)
	vh = minf(vh, 1.0)
	_lean_v = crash_side * 2.0
	clear_x = NAN
	_planned = false


## Lays out where bike and rider stop. Speed and friction say how far; within what is believable the spot is
## picked so that both lie on ground he can walk on, clear of posts and trunks, in reach of each other.
func _plan_slide() -> void:
	_planned = true
	_slide_t = 0.0
	var dice := fposmod(s * 0.7317 + _launch * 0.3713 + absf(x) * 1.37, 1.0)
	_air = (_rider_vh + sqrt(_rider_vh * _rider_vh + 2.0 * AIR_GRAVITY * (rider_h + DROP))) / AIR_GRAVITY
	_h0 = rider_h
	var bike_air := (vh + sqrt(vh * vh + 2.0 * AIR_GRAVITY * h)) / AIR_GRAVITY if h > 0.0 else 0.0
	var v_r := rider_speed
	var v_b := speed
	var limit := _limit(s)
	var edge := float(track.half_width(s))
	var k_road := float(track.curvature(s)) if track.has_method("curvature") else 0.0
	var knocked := not is_nan(clear_x)
	# Air holds a body back as well; it matters above 100 km/h.
	var hold_r := (RIDER_GRIP + v_r * v_r * 0.0007) * lerpf(0.95, 1.08, dice)
	var hold_b := BIKE_GRIP + v_b * v_b * 0.0007
	var near := lerpf(2.8, 4.4, dice) * clampf(_launch / 14.0, 0.6, 1.0)
	var reach := maxf(near, 12.0 if speed < _launch * 0.5 else minf(4.0 + _launch * 0.12, 9.5))
	var time_r := _air + absf(v_r) / hold_r
	var drift_r := clampf(_rider_vx * time_r * 0.35, -2.5, 2.5)
	var drift_b := clampf(lateral_v * time_r * 0.35, -2.5, 2.5)
	# Toward the roadside if that is within a slide's reach, so the bike is picked up out of the traffic.
	var out := signf(x + drift_b * 1.5) if absf(x + drift_b) > 0.3 else crash_side
	var verge := minf(edge + 0.5, limit - 1.4)
	var best := INF
	var go_r := Vector2.ZERO
	var go_b := Vector2.ZERO
	var start := Vector2(x, s)
	for k: float in [1.0, 0.92, 1.08, 0.84, 1.18, 0.74, 1.3, 0.6, 0.48]:
		for inward: float in [0.0, 1.2, 2.4, 4.0, -1.0, -2.0, -3.2, -4.4]:
			var d := v_r * _air + signf(v_r) * v_r * v_r / (2.0 * hold_r) * k
			var wide := -0.5 * k_road * d * d          # straight on, while the road turns away
			var to_r := clampf(_inward(x + drift_r + wide, inward, out), -limit + 0.7, limit - 0.7)
			var to_b := clampf(_inward(x + drift_b + wide, inward, out), -limit + 1.4, limit - 1.4)
			if absf(inward) > absf(d) * 0.12 + 1.5:
				continue
			# On dirt both dig in and stop sooner.
			var dirt := clampf((maxf(absf(to_r), absf(x)) - edge) / 1.5, 0.0, 1.0) * clampf(1.0 - (edge - absf(x)) / maxf(absf(to_r - x), 0.1), 0.0, 1.0)
			d = lerpf(d, v_r * _air + (d - v_r * _air) * 0.68, dirt)
			var d_b := v_b * bike_air + signf(v_b) * v_b * v_b / (2.0 * hold_b) * lerpf(1.0, 0.6, dirt)
			var gap := d_b - d
			gap = clampf(absf(gap), near, reach) * (1.0 if gap >= -0.5 else -1.0)
			if knocked:
				to_r = clear_side * maxf(clear_side * to_r, clear_side * clear_x)
				to_b = clear_side * maxf(clear_side * to_b, clear_side * clear_x)
				to_r = clampf(to_r, -limit + 0.7, limit - 0.7)
				to_b = clampf(to_b, -limit + 1.4, limit - 1.4)
			to_r = clampf(to_r, to_b - 1.6, to_b + 1.6)
			var end_r := Vector2(to_r, s + d)
			var end_b := Vector2(to_b, s + d + gap)
			var bad := _clutter(start, end_r, 0.35) + _clutter(start, end_b, 0.45)
			bad += 6.0 * (_clutter(end_b, end_b, 1.2) + _clutter(end_r, end_b, 0.4))
			bad += absf(k - 1.0) * 0.8 + absf(inward) * 0.05 + 0.25 * maxf(0.0, verge - absf(to_b))
			if bad < best:
				best = bad
				go_r = end_r - start
				go_b = end_b - start
	_rider_go = Slide.new(Vector2(rider_x, rider_s), go_r, v_r, _air, absf(go_r.x) / 2.8 if knocked else 0.0)
	_bike_go = Slide.new(start, go_b, v_b, bike_air, absf(go_b.x) / 2.8 if knocked else 0.0)
	_rider_go.bow = _bow(go_r.x - drift_r, k_road, go_r.y)
	_bike_go.bow = _bow(go_b.x - drift_b, k_road, go_b.y)
	# Thrown high he goes over once. From a bike that slides away he just drops and slides, mostly on his back.
	var over := _air > 0.78 and absf(v_r) > 4.0
	var pick := fposmod(dice * 7.13, 1.0)
	land_kind = 0 if pick < (0.45 if over else 0.2) else (1 if pick < (0.72 if over else 0.65) else 2)
	land_mirror = fposmod(dice * 13.7, 1.0) < 0.5
	_turn_go = (-1.5 if land_kind == 1 else 1.53) + (TAU if over else 0.0)
	_twist_go = (1.25 if land_mirror else -1.25) if land_kind == 2 else 0.0
	_turn_t = _air * 1.25 + 0.12
	_heading0 = rider_heading
	_yaw_go = lerpf(-1.0, 1.0, fposmod(dice * 5.31, 1.0)) * clampf(absf(go_r.y) * 0.03, 0.3, 1.6) - rider_heading
	_spin0 = bike_spin
	var rest := -crash_side * lerpf(0.10, 0.26, dice)
	_spin_go = rest - bike_spin - (crash_side * TAU if _bike_go.time > 2.4 else 0.0)


## Sideways metres that come from the bend grow with the square of the way, not evenly.
static func _bow(by: float, k: float, d: float) -> float:
	var wide := 0.5 * k * d * d
	return clampf(-by, 0.0, wide) if wide > 0.0 else clampf(-by, wide, 0.0)


## True while a body is still being knocked aside, or he flies over what he hit.
func thrown_past(rider: bool, tall: bool) -> bool:
	if not _planned or (rider and not tall and _slide_t < _air):
		return true
	var g := _rider_go if rider else _bike_go
	return g.aside > 0.0 and _slide_t - g.t0 < g.aside


## Something stands in the way of a sliding body: it goes on at that thing's speed and is pushed aside.
func block_slide(rider: bool, v: float, past_x: float) -> void:
	var from := Vector2(rider_x, rider_s) if rider else Vector2(x, s)
	var by := Vector2(past_x - from.x, signf(v) * v * v / (2.0 * BIKE_GRIP))
	var g := Slide.new(from, by, v, 0.0, maxf(absf(by.x) / 2.8, 0.3))
	g.t0 = _slide_t
	if rider:
		_heading0 = rider_heading
		_yaw_go = 0.0
		_rider_go = g
	else:
		_spin0 = bike_spin
		_spin_go = 0.0
		_bike_go = g


## Positive: toward the middle of the road. Negative: outward on the given side.
static func _inward(at: float, by: float, out: float) -> float:
	return move_toward(at, 0.0, by) if by >= 0.0 else at - by * out


## How badly solid things stand in the way along a line, 0 = clear. Points are (x, s).
func _clutter(from: Vector2, to: Vector2, room: float) -> float:
	if not track.has_method("obstacles_near"):
		return 0.0
	var worst := 0.0
	for o: Dictionary in track.obstacles_near((from.y + to.y) * 0.5, absf(to.y - from.y) * 0.5 + 3.0):
		var at := Vector2(float(o["x"]), float(o["s"]))
		var near := Geometry2D.get_closest_point_to_segment(at, from, to).distance_to(at)
		worst = maxf(worst, (float(o["radius"]) + room - near) * (0.4 if o.get("breakable", false) else 1.0))
	return maxf(0.0, worst)


func _tumble(dt: float) -> void:
	if not _planned:
		_plan_slide()
	_slide_t += dt
	_slide_bike(dt)
	_slide_rider(dt)
	if _slide_t < _rider_go.end() or _slide_t < _turn_t or rider_h > 0.0:
		return
	_still += dt
	_idle = 0.0 if throttle > 0.1 or brake > 0.1 or absf(steer) > 0.1 else _idle + dt
	if _still >= LIE_TIME + GET_UP_TIME and _slide_t >= _bike_go.end():
		slip = 0.0
		_run_v = Vector2.ZERO
		foot_dir = 1.0 if s > rider_s - 1.0 else -1.0
		if state == State.BUSTED:
			_ended_body = State.ON_FOOT
		else:
			_set_state(State.ON_FOOT)


## Where the two will lie, as (s, x), so that traffic can stop in time.
func rest_spots() -> Array[Vector2]:
	if state != State.CRASHED or not _planned:
		return []
	return [Vector2(_bike_go.at.y + _bike_go.go.y, _bike_go.at.x + _bike_go.go.x), Vector2(_rider_go.at.y + _rider_go.go.y, _rider_go.at.x + _rider_go.go.x)]


## Bike slides on its side, slowing evenly, and swings round to lie nearly along the road.
func _slide_bike(dt: float) -> void:
	var part := _bike_go.part(_slide_t)
	var to := _bike_go.pos(_slide_t)
	to.x = clampf(to.x, -maxf(_limit(s) - 0.9, absf(x)), maxf(_limit(s) - 0.9, absf(x)))
	speed = part.y * _bike_go.go.y if part.x < 1.0 else 0.0
	lateral_v = (to.x - x) / dt
	s = to.y
	x = to.x
	bike_spin = _spin0 + _spin_go * part.x
	if part.x >= 1.0:
		bike_spin = wrapf(bike_spin, -PI, PI)
	vh -= AIR_GRAVITY * dt
	h += vh * dt
	if h <= 0.0:
		h = 0.0
		vh = -vh * 0.25 if vh < -3.0 else 0.0
	_let_go(dt)
	slip = clampf(absf(speed) / 20.0, 0.0, 1.0)


## Nobody holds the bike: it topples like the heavy thing it is, knocks once and lies there, engine dying.
func _let_go(dt: float) -> void:
	_lean_v += crash_side * 15.0 * maxf(sin(minf(absf(lean), 1.4)), 0.25) * dt
	lean += _lean_v * dt
	if lean * crash_side >= 1.42:
		lean = crash_side * 1.42
		_lean_v = _lean_v * -0.22 if absf(_lean_v) > 1.2 else 0.0
	rpm01 = lerpf(rpm01, 0.0, 1.0 - exp(-3.0 * dt))
	fork = lerpf(fork, 0.0, 1.0 - exp(-8.0 * dt))
	shock = lerpf(shock, 0.0, 1.0 - exp(-8.0 * dt))
	pitch = lerpf(pitch, 0.0, 1.0 - exp(-8.0 * dt))
	_fork_v = 0.0
	_shock_v = 0.0


## Rider flies on under real gravity, lands with one small hop, and slides to a stop lying flat.
func _slide_rider(dt: float) -> void:
	var part := _rider_go.part(_slide_t)
	var to := _rider_go.pos(_slide_t)
	rider_speed = part.y * _rider_go.go.y if part.x < 1.0 else 0.0
	rider_s = to.y
	var side := maxf(_limit(rider_s) - 0.5, absf(rider_x))
	rider_x = clampf(to.x, -side, side)
	if _slide_t < _air:            # his middle falls DROP further than this, see off_bike_pose
		var c := AIR_GRAVITY * 0.5 - DROP / (_air * _air)
		var was := rider_h
		rider_h = maxf(0.0001, _h0 + _launch_vh() * _slide_t - c * _slide_t * _slide_t)
		_rider_vh = (rider_h - was) / dt
	else:
		if rider_h > 0.0 and _rider_vh < 0.0 and _still <= 0.0 and _slide_t - dt < _air:
			_rider_vh = minf(0.22 * (AIR_GRAVITY * _air - _launch_vh()), 1.2)
			rider_h = 0.0
		rider_h += _rider_vh * dt
		_rider_vh -= AIR_GRAVITY * dt
		if rider_h <= 0.0:
			rider_h = 0.0
			_rider_vh = 0.0
	# He starts turning gently, turns evenly while he flies, and the road stops it.
	var u := clampf(_slide_t / _turn_t, 0.0, 1.0)
	u = (u * u / 0.24 if u < 0.12 else (u - 0.06 if u < 0.7 else 0.79 - (1.0 - u) * (1.0 - u) / 0.6)) / 0.79
	rider_tumble = _turn_go * u
	rider_twist = _twist_go * u
	# On the road he swings round slowly.
	var on := clampf((_slide_t - _air) / maxf(_rider_go.end() - _air, 0.3), 0.0, 1.0)
	rider_heading = _heading0 + _yaw_go * (1.0 - (1.0 - on) * (1.0 - on))


## The upward speed he was thrown with.
func _launch_vh() -> float:
	return AIR_GRAVITY * 0.5 * _air - (_h0 + DROP) / _air


## 0..1 progress of the slide of the rider, in time.
func slide01() -> float:
	return clampf(_slide_t / maxf(_rider_go.end(), 0.01), 0.0, 1.0) if _planned else 0.0


## Arrested off the bike: finish what cannot be stopped, then wait beside the fallen bike.
func _stay_down(dt: float) -> void:
	if _ended_body == State.CRASHED:
		_tumble(dt)
		return
	if _ended_body == State.REMOUNTING:
		_remount(dt)
		return
	rider_h = 0.0
	h = move_toward(h, 0.0, 6.0 * dt)
	_let_go(dt)
	# Give the falling bike room, walking.
	var at := to_bike(Vector2(rider_x, rider_s))
	var clear := STAND_LAT + 0.25
	var back := -at.x * crash_side
	if absf(at.y) < 1.2 and back < clear and back > -0.2:
		_run_v = _run_v.move_toward(bike_point(-crash_side, 0.0) - bike_point(0.0, 0.0), 6.0 * dt)
	else:
		_run_v = _run_v.move_toward(Vector2.ZERO, RUN_ACCEL * dt)
	_walk(dt)


## 0..1 progress of the rider standing up at the end of CRASHED.
func get_up01() -> float:
	if body_state() != State.CRASHED:
		return 1.0
	return clampf((_still - LIE_TIME) / GET_UP_TIME, 0.0, 1.0)


## Road position (x, s) of a point beside the bike: lat metres to its right, fwd ahead.
func bike_point(lat: float, fwd: float) -> Vector2:
	return Vector2(x + lat * cos(bike_spin) - fwd * sin(bike_spin), s + lat * sin(bike_spin) + fwd * cos(bike_spin))


## The reverse: (lat, fwd) of a road position (x, s) as seen from the bike.
func to_bike(at: Vector2) -> Vector2:
	var d := at - Vector2(x, s)
	return Vector2(d.x * cos(bike_spin) + d.y * sin(bike_spin), d.y * cos(bike_spin) - d.x * sin(bike_spin))


## On foot. Throttle, or no input for a second, runs him to the bike by himself; steering bends the
## way there or walks him sideways, and the brake makes him wait.
func _run(dt: float) -> void:
	rider_h = 0.0
	if pushing:
		_push_wreck(dt)
		return
	var me := Vector2(rider_x, rider_s)
	var goal := bike_point(-crash_side * STAND_LAT, STAND_FWD)
	var left := me.distance_to(goal)
	_idle = 0.0 if throttle > 0.1 or brake > 0.1 or absf(steer) > 0.1 else _idle + dt
	var go := auto_remount or throttle > maxf(0.1, brake) or _idle >= IDLE_RUN
	var want := Vector2.ZERO
	var top := RUN_SPEED
	if brake > maxf(0.1, throttle):
		go = false
	elif go:
		if left < 0.12 and _run_v.length() < 1.6:
			_run_v = Vector2.ZERO
			rider_speed = 0.0
			if is_player and bike_health <= 0.0:
				return             # the race is ending; just stand by the bike
			_begin_remount()
			return
		var way := _way_to(me, goal)
		want = (way - me).normalized()
		top = minf(RUN_SPEED, sqrt(2.0 * RUN_BRAKE * maxf(left - 0.05, 0.0)) + 0.12)
		if way != goal:            # slow enough to turn the corner
			top = minf(top, sqrt(2.0 * RUN_BRAKE * me.distance_to(way)) + 1.6)
			if me.distance_to(way) < 0.25:
				want = (goal - me).normalized()
	if absf(steer) > 0.1 and not auto_remount and brake <= 0.1 and (not go or (left > 1.4 and state_time < 5.0)):
		want.x += steer * (0.55 if go else 0.8)
	want = _round_posts(me, want.limit_length(1.0), left)
	_run_v = _run_v.move_toward(want * top, RUN_ACCEL * dt)
	if go and left < 1.2:
		_run_v = _run_v.limit_length(top)
	_walk(dt)


func _walk(dt: float) -> void:
	rider_speed = _run_v.length()
	rider_s += _run_v.y * dt
	var to := rider_x + _run_v.x * dt
	var edge := maxf(_limit(rider_s) - 0.3, absf(rider_x))
	rider_x = clampf(to, -edge, edge)
	if rider_speed > 0.4 and not (state == State.BUSTED):
		var face := -atan2(_run_v.x, _run_v.y)
		rider_heading = rotate_toward(rider_heading, face, minf(7.0, 14.0 * absf(angle_difference(rider_heading, face))) * dt)


## Next point on the way: straight to the goal, or round the tail or nose of the fallen bike.
func _way_to(me: Vector2, goal: Vector2) -> Vector2:
	if _clear_of_bike(me, goal):
		return goal
	var at := to_bike(me)
	var end := 1.0 if at.y > 0.3 else -1.0
	var corner := bike_point(-crash_side * 0.62, end * 1.45)
	if _clear_of_bike(me, corner):
		return corner
	return bike_point(crash_side * 1.55, end * 1.6)


func _clear_of_bike(a: Vector2, b: Vector2) -> bool:
	for i in 13:
		var p := to_bike(a.lerp(b, i / 12.0))
		if absf(p.y) < 1.2 and p.x * crash_side > -0.25 and p.x * crash_side < 1.3:
			return false
	return true


## Bends the wanted direction round posts and trunks.
func _round_posts(me: Vector2, want: Vector2, left: float) -> Vector2:
	if want.length() < 0.05 or not track.has_method("obstacles_near"):
		return want
	var dir := want.normalized()
	for o: Dictionary in track.obstacles_near(me.y, 4.0):
		var d := Vector2(float(o["x"]), float(o["s"])) - me
		var room := float(o["radius"]) + 0.42
		var ahead := d.dot(dir)
		var off := d.dot(dir.orthogonal())
		if ahead > -0.1 and ahead < minf(2.2, left) + room and absf(off) < room:
			# Pass on the side nearer the road.
			var turn := -signf(off) if absf(off) > 0.08 else signf(dir.orthogonal().dot(Vector2(-me.x, 0.0)) + 0.01)
			want = (dir + dir.orthogonal() * turn * 1.6).normalized() * want.length()
			dir = want.normalized()
	return want


## A wrecked bike cannot be ridden on. Its rider picks it up, walks it to the nearest verge and
## retires there. FINISHED takes both out of play: traffic no longer stops for them.
func _push_wreck(dt: float) -> void:
	var side := 1.0 if x >= 0.0 else -1.0
	var bike_to := side * (_limit(s) - 1.05)
	var off := bike_to - x
	if absf(x) > absf(bike_to):
		off = 0.0
	var yaw := -clampf(off * 1.2, -0.95, 0.95)
	bike_spin = rotate_toward(bike_spin, yaw, 1.1 * dt)
	var there := absf(off) < 0.12 and absf(bike_spin) < 0.12
	rider_speed = move_toward(rider_speed, 0.0 if there else PUSH_SPEED, 2.5 * dt)
	s += cos(bike_spin) * rider_speed * dt
	x += -sin(bike_spin) * rider_speed * dt
	lean = move_toward(lean, -0.13 if there else 0.0, 0.3 * dt)
	var at := bike_point(-crash_side * STAND_LAT, 0.0)
	rider_x = at.x
	rider_s = at.y
	rider_heading = bike_spin
	if there and rider_speed <= 0.0 and is_equal_approx(lean, -0.13):
		pushing = false
		_run_v = Vector2.ZERO
		_ended_off = true
		_ended_body = State.ON_FOOT
		_set_state(State.FINISHED)


func _begin_remount() -> void:
	var at := to_bike(Vector2(rider_x, rider_s))
	_mount_from = Vector3(at.x, at.y, angle_difference(bike_spin, rider_heading))
	_mount_t = 0.0
	rider_speed = 0.0
	_set_state(State.REMOUNTING)


## Seconds: 0 step in and crouch, LIFT_FROM lift, LIFT_TO upright, then the leg goes over.
## The rider is walked from where he stopped; the bike turns about its tyres as he lifts.
func _remount(dt: float) -> void:
	_mount_t += dt
	var t := _mount_t
	var high := -crash_side
	var face := high * PI * 0.5                  # looking at the bike
	var lift := smoothstep(0.0, 1.0, pow(clampf((t - LIFT_FROM) / (LIFT_TO - LIFT_FROM), 0.0, 1.0), 1.3))
	lean = crash_side * 1.42 * (1.0 - lift)
	if t > LIFT_TO:                              # rocks once against his hands
		lean = -crash_side * 0.035 * sin((t - LIFT_TO) * 12.0) * exp(-(t - LIFT_TO) * 6.0)
	rpm01 = lerpf(0.0, 0.22, smoothstep(1.9, 2.3, t))
	# Weight comes onto the springs with the bike, then with the rider.
	var load := 0.012 * smoothstep(0.8, 1.0, lift) + 0.028 * smoothstep(1.95, 2.15, t)
	_fork_v += ((load - fork) * 220.0 - _fork_v * 15.0) * dt
	_shock_v += ((load * 1.2 - shock) * 200.0 - _shock_v * 14.0) * dt
	fork = clampf(fork + _fork_v * dt, -0.05, 0.10)
	shock = clampf(shock + _shock_v * dt, -0.05, 0.09)
	# Where he stands, in the frame of the bike.
	var lat := lerpf(_mount_from.x, high * 0.10, smoothstep(0.0, 0.42, t))
	lat = lerpf(lat, high * 0.52, smoothstep(0.62, 1.22, t))
	lat = lerpf(lat, 0.0, smoothstep(1.62, 2.2, t))
	var fwd := lerpf(_mount_from.y, 0.06, smoothstep(0.0, 0.42, t))
	fwd = lerpf(fwd, 0.18, smoothstep(1.1, 1.6, t))
	fwd = lerpf(fwd, 0.0, smoothstep(1.62, 2.2, t))
	var turn := _mount_from.z + angle_difference(_mount_from.z, face) * smoothstep(0.0, 0.42, t) if t < 0.42 else face
	turn = lerpf(turn, 0.0, smoothstep(1.2, 1.62, t))
	var at := bike_point(lat, fwd)
	rider_x = at.x
	rider_s = at.y
	rider_heading = bike_spin + turn
	if bike_health <= 0.0 and t >= LET_GO_BEFORE + 0.1 and state == State.REMOUNTING:
		pushing = true                           # nothing to ride: walks it away
		rider_speed = 0.0
		_set_state(State.ON_FOOT)
		return
	health = maxf(health, 60.0 * remount01())    # gets his breath back; no more jump of the bar at the end
	if t < REMOUNT_TIME:
		return
	lateral_v = 0.0
	slip = 0.0
	lean = 0.0
	gear = 1
	if state == State.BUSTED:                    # was already climbing on: arrested in the saddle
		_ended_off = false
		speed = 0.0
		return
	speed = 1.0
	_gap = 0.0                     # nothing left of the climb he crashed on
	_vy = float(track.grade(s)) * speed
	invuln = PROTECT_TIME
	_set_state(State.RIDING)
	remounted.emit()


func remount01() -> float:
	return clampf(_mount_t / REMOUNT_TIME, 0.0, 1.0)


func remount_time() -> float:
	return _mount_t


## Rides out of the angle the bike lay at, instead of snapping it straight.
func _straighten(dt: float) -> void:
	var room := maxf(_limit(s), absf(x))
	x = clampf(x - speed * sin(bike_spin) * dt, -room, room)
	bike_spin *= exp(-0.45 * speed * dt)
	if absf(bike_spin) < 0.002:
		bike_spin = 0.0


func _limit(at_s: float) -> float:
	return float(track.half_width(at_s)) + float(track.shoulder(at_s))


func _keep_in(px: float, at_s: float) -> float:
	var limit: float = float(track.half_width(at_s)) + float(track.shoulder(at_s))
	return clampf(px, -limit, limit)


func _stat(key: String) -> float:
	return float(stats.get(key, DEFAULT_STATS.get(key, 1.0)))


func _set_state(next: State) -> void:
	state = next
	state_time = 0.0
	state_changed.emit(next)
