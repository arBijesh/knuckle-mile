class_name ChaseCamera
extends Camera3D
## Chase camera that works in road coordinates, so it follows bends and crests instead of
## cutting through them. With auto_step on it runs in _physics_process after the bikes;
## otherwise call step(dt) right after them.

const MAX_SHAKE := 0.05        ## metres
## How far the forces move the view, per g and at most. All of it follows the Camera shake option; 0 = none.
const PULL_AWAY := Vector2(0.50, 0.80)     ## m, drive
const RUN_UP := Vector2(0.45, 0.80)        ## m, braking
const NOSE_UP := Vector2(1.25, 2.0)        ## degrees, drive
const NOSE_DOWN := Vector2(1.7, 3.2)       ## degrees, braking
const WIDEN := Vector2(2.6, 4.0)           ## degrees of view, drive
const OUTWARD := Vector2(0.14, 0.30)       ## m, bends
const HEAVY_ROLL := Vector2(1.4, 3.0)      ## degrees on top of the share of the lean

var target: BikeBase
var shake_scale := 1.0         ## 0..1, options menu
var look_back := false         ## OR-ed with PlayerBike.look_back
var auto_step := true
var fov_slow := 70.0           ## horizontal degrees
var fov_fast := 95.0

var _trail := 4.4
var _height := 2.0
var _cam_x := 0.0
var _roll := 0.0
var _ahead := 0.0              # looks a little to where the bike is heading, metres
var _trauma := 0.0
var _kick := 0.0               # vertical spring for landings
var _kick_v := 0.0
var _kick_wait := 0.0          # the dip follows the landing, so the bike is seen going down first
var _kick_due := 0.0
var _phase := 0.0
var _hop := 0.0
var _hop_v := 0.0
var _orbit := 0.0              # angle round the rider: 0 = behind along the road, + = from his right
var _orbit_v := 0.0
var _off := false              # last frame's framing
var _err_pos := Vector3.ZERO   # what is left of the previous framing; dies away smoothly
var _err_pos_v := Vector3.ZERO
var _err_look := Vector3.ZERO
var _err_look_v := Vector3.ZERO
var _soft := 3.5               # 1/s, how quickly it dies away
var _pos := Vector3.ZERO
var _look := Vector3.ZERO
var _pos_v := Vector3.ZERO
var _look_v := Vector3.ZERO
var _close := 0.0              # nearer while the bike is picked up
var _fresh := true
var feel: GFeel
var _g_at := PackedFloat32Array([0, 0, 0, 0, 0, 0])     # springs: gap, nose, fov, aside, roll, height
var _nod := 0.0                # gear change, already a spring of its own
var _g_v := PackedFloat32Array([0, 0, 0, 0, 0, 0])


func _init() -> void:
	process_physics_priority = 100
	near = 0.1
	far = 2500.0
	fov = fov_slow
	keep_aspect = Camera3D.KEEP_WIDTH


func follow(bike: BikeBase) -> void:
	if target != null:
		target.landed.disconnect(_on_landed)
		target.was_hit.disconnect(_on_hit)
		target.crashed.disconnect(_on_crashed)
		feel.led = false
	target = bike
	feel = GFeel.of(bike)
	feel.led = true
	target.landed.connect(_on_landed)
	target.was_hit.connect(_on_hit)
	target.crashed.connect(_on_crashed)
	snap()


## Drop all smoothing, e.g. after a teleport or at the start of a race.
func snap() -> void:
	_fresh = true
	_trauma = 0.0
	_kick = 0.0
	_kick_v = 0.0
	_kick_due = 0.0
	_err_pos = Vector3.ZERO
	_err_pos_v = Vector3.ZERO
	_err_look = Vector3.ZERO
	_err_look_v = Vector3.ZERO
	feel.reset()
	fov -= _g_at[2]
	_g_at.fill(0.0)
	_g_v.fill(0.0)
	step(0.001)
	_fresh = false


## amount 0..1, for effects such as a near miss.
func add_shake(amount: float) -> void:
	_trauma = minf(1.0, _trauma + amount)


func _physics_process(delta: float) -> void:
	if auto_step:
		step(delta)


func step(dt: float) -> void:
	if target == null or target.track == null or not is_inside_tree():
		return
	var v01 := clampf(target.speed / maxf(1.0, float(target.stats.get("top_speed", 60.0))), 0.0, 1.1)
	var back := look_back or (target is PlayerBike and (target as PlayerBike).look_back)
	var off := target.rider_is_off() or target.state == BikeBase.State.BUSTED
	var fast := smoothstep(0.0, 1.0, v01)

	feel.step(dt)
	fov -= _g_at[2]
	_press(dt, back, off)
	_trail = lerpf(_trail, 4.1 + 0.5 * fast, _k(4.0, dt))
	_height = lerpf(_height, lerpf(2.2, 1.6, fast), _k(4.0, dt))
	_cam_x = lerpf(_cam_x, target.x, _k(lerpf(9.0, 7.5, shake_scale), dt))
	var hop_to := target.rider_h if target.rider_is_off() else target.h
	_hop_v = 0.0 if _fresh else _hop_v + ((hop_to - _hop) * 144.0 - _hop_v * 24.0) * dt
	_hop = hop_to if _fresh else _hop + _hop_v * dt
	_ahead = lerpf(_ahead, 0.0 if back or off else tan(clampf(-target.heading(), -0.35, 0.35)) * 3.2, _k(5.0, dt))
	_roll = lerpf(_roll, 0.0 if back or off else -target.lean * 0.30, _k(8.0, dt))
	fov = lerpf(fov, 74.0 if off else lerpf(fov_slow, fov_fast, fast) + target.slipstream * 5.0,
		_k(1.0 / lerpf(0.3, 0.8, shake_scale * clampf(-feel.long, 0.0, 1.0)), dt))     # the rush lasts while he brakes
	fov += _g_at[2]

	var pos: Vector3
	var look: Vector3
	var up: Vector3
	if off:
		var rider := target.rider_s if target.rider_is_off() else target.s
		var across := target.rider_x if target.rider_is_off() else target.x
		var frame := target.road_frame(rider)
		up = frame.basis.y.normalized()
		_turn(dt)
		var ahead := -frame.basis.z.rotated(up, _orbit)
		var at := frame.origin + frame.basis.x * across
		var near := _lift01()
		var far := lerpf(5.4, 4.5, near)
		pos = at - ahead * far + up * (lerpf(2.3, 1.9, near) + _hop * 0.4)
		# Beside the road the land may rise: stay well above it.
		var land: Vector3 = target.track.ground_point(rider - cos(_orbit) * far, across + sin(_orbit) * far)
		pos.y = maxf(pos.y, land.y + 1.1)
		look = at + up * (0.75 + _hop * 0.5) + ahead * 1.6
	else:
		_orbit = 0.0
		_orbit_v = 0.0
		# A small hop hardly moves the view, so bike and springs are seen working; a high flight is followed.
		var hop := lerpf(0.2, 0.7, smoothstep(0.3, 3.0, _hop))
		var frame := target.road_frame(target.s + (_trail if back else -_trail - _g_at[0] - _nod * 0.10))
		up = frame.basis.y
		pos = frame.origin + frame.basis.x * (_cam_x + _g_at[3]) + up * (_height + _g_at[5] + _hop * hop)
		var focus := target.road_frame(target.s + (-9.0 if back else 9.0))
		look = focus.origin + focus.basis.x * (lerpf(_cam_x, target.x, 0.6) + _ahead) \
			+ focus.basis.y * (1.05 + _hop * (hop + 0.05) + _g_at[5] + tan(deg_to_rad(_g_at[1] + _nod * 0.75)) * (9.0 + _trail))

	if off != _off and not _fresh:
		# New framing: start from the picture on screen, with its speed, and ease over.
		var now := _subject_velocity()
		_err_pos = _pos + now * dt - pos
		_err_look = _look + now * dt - look
		_err_pos_v = _pos_v - now
		_err_look_v = _look_v - now
		# Runs on by two or three metres at most, however hard the rider stops.
		_soft = maxf(3.2 if off else 2.6, _err_pos_v.length() / 7.0)
	_off = off
	_err_pos_v = _settle(_err_pos, _err_pos_v, dt)
	_err_pos += _err_pos_v * dt
	_err_look_v = _settle(_err_look, _err_look_v, dt)
	_err_look += _err_look_v * dt
	var was_pos := _pos
	var was_look := _look
	_pos = pos + _err_pos
	_look = look + _err_look
	if not _fresh:
		_pos_v = (_pos - was_pos) / dt
		_look_v = (_look - was_look) / dt

	global_position = _pos
	if _pos.distance_squared_to(_look) > 0.01:
		look_at(_look, up)
	rotate_object_local(Vector3.BACK, _roll - deg_to_rad(_g_at[4]))
	_shake(dt, v01)


## The view has weight: it is left behind under power, runs up and dips on the brakes, is pressed outward in bends
## and down in hollows. Springs a little under critical damping, the same at any frame rate.
func _press(dt: float, back: bool, off: bool) -> void:
	if back or off:                          # another picture; _err_pos carries the old one over
		for i in 6:
			if back or i in [0, 1, 3, 5]:
				_g_at[i] = 0.0
				_g_v[i] = 0.0
	var share := 0.0 if back or off else shake_scale * feel.live
	var push := maxf(feel.long, 0.0)
	var stop := maxf(-feel.long, 0.0)
	var side := absf(feel.lat)
	var vert := clampf(feel.vert, -1.0, 1.0)
	var nose := minf(push * NOSE_UP.x, NOSE_UP.y) - minf(stop * NOSE_DOWN.x, NOSE_DOWN.y) - vert * 1.3
	_give(0, minf(push * PULL_AWAY.x, PULL_AWAY.y) - minf(stop * RUN_UP.x, RUN_UP.y), share, 7.0, 0.8, dt)
	# Down at once on the brakes, up again slowly.
	_give(1, nose, share, 3.8 if _g_at[1] < 0.0 and nose * share > _g_at[1] else 9.0, 0.8, dt)
	_give(2, minf(push * WIDEN.x, WIDEN.y), share, 5.0, 0.8, dt)
	_give(3, -clampf(feel.lat * OUTWARD.x, -OUTWARD.y, OUTWARD.y), share, 5.5, 0.8, dt)
	_give(4, clampf(feel.lat * HEAVY_ROLL.x, -HEAVY_ROLL.y, HEAVY_ROLL.y), share, 6.0, 0.8, dt)
	_nod = feel.nod * share
	_give(5, -vert * 0.30 - minf(stop * 0.06, 0.10) - minf(side * 0.03, 0.06), share, 8.0, 0.75, dt)


func _give(i: int, to: float, share: float, rate: float, damp: float, dt: float) -> void:
	var f := GFeel.swing(_g_at[i], _g_v[i], to * share, rate, damp, dt)
	_g_at[i] = f.x
	_g_v[i] = f.y


func _exit_tree() -> void:
	if is_instance_valid(target):
		feel.led = false


## Critically damped return to zero. Returns the new speed.
func _settle(at: Vector3, v: Vector3, dt: float) -> Vector3:
	return v + (-at * _soft * _soft - v * 2.0 * _soft) * dt


func _subject_velocity() -> Vector3:
	if target.rider_is_off():
		return target.road_frame(target.rider_s).basis.z * -target.rider_speed
	return target.road_frame(target.s).basis.z * -target.speed


## 0 .. 1 while he is at the bike: the view closes in a little to show the pick-up.
func _lift01() -> float:
	if target.body_state() != BikeBase.State.REMOUNTING:
		_close = maxf(0.0, _close - 0.02)
		return smoothstep(0.0, 1.0, _close)
	var t := target.remount_time()
	_close = move_toward(_close, 1.0 if t < 1.5 else 0.0, 0.010)
	return smoothstep(0.0, 1.0, _close)


## Swings gently to the side he works on, and only turns round when the bike lies behind him.
func _turn(dt: float) -> void:
	var to := 0.0
	var body := target.body_state()
	if target.rider_is_off() and body != BikeBase.State.CRASHED:
		to = target.crash_side * -0.42 if body == BikeBase.State.REMOUNTING and target.remount_time() < 1.6 else 0.0
		if body == BikeBase.State.ON_FOOT and target.s < target.rider_s - 2.0:
			to = PI
	_orbit_v += ((to - _orbit) * 9.0 - _orbit_v * 6.0) * dt
	_orbit_v = clampf(_orbit_v, -1.3, 1.3)
	_orbit += _orbit_v * dt


func _shake(dt: float, v01: float) -> void:
	_trauma = maxf(0.0, _trauma - dt * 1.9)
	_phase += dt
	var buzz := clampf((v01 - 0.7) / 0.3, 0.0, 1.0) * 0.18
	buzz = maxf(buzz, target.slipstream * clampf(target.speed / 50.0, 0.0, 1.0) * 0.16)
	buzz = maxf(buzz, target.off_road * clampf(target.speed / 25.0, 0.0, 1.0) * 0.30)
	var amount := clampf(maxf(_trauma * _trauma, buzz), 0.0, 1.0) * shake_scale
	var jx := sin(_phase * 71.0) * 0.6 + sin(_phase * 113.0 + 1.3) * 0.4
	var jy := sin(_phase * 83.0 + 0.7) * 0.6 + sin(_phase * 127.0) * 0.4
	# Landing dip: a slow damped spring of its own, never the movement of the bike.
	_kick_wait -= dt
	if _kick_due > 0.0 and _kick_wait <= 0.0:
		_kick_v -= _kick_due
		_kick_due = 0.0
	_kick_v += (-_kick * 90.0 - _kick_v * 15.0) * dt
	_kick += _kick_v * dt
	h_offset = jx * MAX_SHAKE * amount
	v_offset = jy * MAX_SHAKE * amount + _kick * lerpf(0.3, 1.0, shake_scale)
	rotate_object_local(Vector3.BACK, jx * 0.012 * amount)


func _on_landed(impact: float) -> void:
	_kick_due = 1.1 * (1.0 - exp(-impact / 4.0))
	_kick_wait = 0.10
	add_shake(clampf(impact * 0.05, 0.0, 0.7))


func _on_hit(_from: BikeBase, _kind: String, damage: float) -> void:
	add_shake(0.35 + damage * 0.02)


func _on_crashed(_cause: String) -> void:
	add_shake(1.0)


func _k(rate: float, dt: float) -> float:
	return 1.0 if _fresh else 1.0 - exp(-rate * dt)
