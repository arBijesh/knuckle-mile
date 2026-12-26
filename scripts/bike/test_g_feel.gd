extends Node3D
## What the forces do to the picture, in numbers: launch, hard braking, a left-right flick and a crest.
##   tools/heavy.sh timeout 200 godot --headless --path . scenes/test_g_feel.tscn -- [table] [bike=theni]
## Without "table" it also checks the limits below. Pitch and roll are against the road under the bike.

const DT := 1.0 / 120.0
const N := 1600                ## metres of road


## Straight, a crest at 300 m, a right-hand bend from 700 to 900 m.
class Road extends Node3D:
	var at: Array[Transform3D] = []
	var hilly := false
	var bendy := false

	func _init(hill: bool, bend: bool) -> void:
		hilly = hill
		bendy = bend
		var p := Vector3.ZERO
		var yaw := 0.0
		for i in N * 2:
			var s := i * 0.5
			var pitch := atan(grade(s))
			var b := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch)
			at.append(Transform3D(b, p))
			p -= b.z * 0.5
			yaw -= curvature(s) * 0.5

	func sample(s: float) -> Transform3D:
		var f := clampf(s * 2.0, 0.0, at.size() - 1.001)
		return at[int(f)].interpolate_with(at[int(f) + 1], f - floorf(f))
	func ground_point(s: float, x: float) -> Vector3:
		var tr := sample(s)
		return tr.origin + tr.basis.x * x
	func curvature(s: float) -> float:
		return 0.0 if not bendy else 0.0085 * smoothstep(690.0, 730.0, s) * (1.0 - smoothstep(880.0, 920.0, s))
	func grade(s: float) -> float:
		var u := (s - 300.0) / 30.0
		return 0.0 if not hilly else -2.0 * u / 30.0 * 1.6 * exp(-u * u)
	func half_width(_s: float) -> float: return 6.0
	func shoulder(_s: float) -> float: return 4.0


var _bad := 0
var _road: Road


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("bike="):               # one bike: its table, and whether view, hands and feet keep to the limits
			_launch(a.trim_prefix("bike="))
			_brake(a.trim_prefix("bike="))
			_forces(a.trim_prefix("bike="))
			print("G FEEL: %s" % ("ok" if _bad == 0 else "%d FAULTS" % _bad))
			get_tree().quit(1 if _bad > 0 else 0)
			return
	for id: String in ["ditchdog", "nightjar"]:
		_launch(id)
		_brake(id)
		_flick(id)
		_crest(id)
	if not "table" in OS.get_cmdline_user_args():
		_bad += 1                      # taken back when the checks have run to their end
		_limits()
	print("G FEEL: %s" % ("ok" if _bad == 0 else "%d FAULTS" % _bad))
	get_tree().quit(1 if _bad > 0 else 0)


func _new(id: String, v: float, at := 50.0, hill := false, bend := false) -> Array:
	if _road != null:
		_road.free()
	_road = Road.new(hill, bend)
	add_child(_road)
	var b := BikeBase.new()
	b.bend_carry = 0.72            # the player's own steering, help on low
	b.straighten = 0.45
	b.setup(_road, Bikes.by_id(id), "You", at, 0.0)
	add_child(b)
	b.visual.set_process(false)
	b.speed = v
	var c := ChaseCamera.new()
	c.auto_step = false
	add_child(c)
	c.follow(b)
	return [b, c]


func _tick(b: BikeBase, c: ChaseCamera, dt := DT) -> void:
	b.step(dt)
	b.visual.animate(dt)
	c.step(dt)


## pitch deg, roll deg, fov deg, distance m, head forward mm, head up mm, head right mm, height m, aside m
func _look(b: BikeBase, c: ChaseCamera) -> PackedFloat32Array:
	var road := b.road_frame(b.s).basis.orthonormalized()
	var cam := road.inverse() * c.global_basis
	var rel := road.inverse() * (b.global_position - c.global_position)
	var head := (b.visual._joint["head"] as Transform3D).origin
	return PackedFloat32Array([rad_to_deg(asin(clampf(-cam.z.y, -1, 1))), rad_to_deg(-atan2(cam.x.y, cam.y.y)), c.fov, -rel.z,
		-head.z * 1000.0, head.y * 1000.0, head.x * 1000.0, -rel.y + c.v_offset, -rel.x])


## Runs the drive for a while, prints it at the given times and what moved fastest.
func _run(what: String, b: BikeBase, c: ChaseCamera, seconds: float, show: Array[float], act: Callable, stop := Callable()) -> Array[PackedFloat32Array]:
	var log: Array[PackedFloat32Array] = []
	var rest := _look(b, c)
	var fast := [0.0, 0.0, 0.0]
	var was := rest
	print("\n%s\n  time s  km/h  pitch   roll    fov   dist | head fwd   up  right mm | height aside m" % what)
	for i in roundi(seconds / DT) + 1:
		var t := i * DT
		if show.any(func(u: float) -> bool: return absf(u - t) < DT * 0.5):
			var l := _look(b, c)
			print("  %5.2f  %5.0f %+6.2f %+6.2f %6.1f %6.2f | %+7.0f %+5.0f %+5.0f    |  %+5.2f %+5.2f" % [t, b.speed * 3.6, l[0], l[1], l[2], l[3], l[4] - rest[4], l[5] - rest[5], l[6] - rest[6], l[7], l[8]])
		act.call(t)
		_tick(b, c)
		var now := _look(b, c)
		for k in 3:
			fast[k] = maxf(fast[k], absf(now[k] - was[k]) / DT)
		was = now
		log.append(now)
		if stop.is_valid() and stop.call():
			break
	print("  largest speeds: pitch %.1f, roll %.1f, fov %.1f deg/s" % fast)
	log.append(PackedFloat32Array(fast))
	return log


func _end(made: Array) -> void:
	(made[1] as Node).free()
	(made[0] as Node).free()


func _launch(id: String) -> void:
	var made := _new(id, 0.0)
	var b: BikeBase = made[0]
	for i in 60: _tick(b, made[1])
	_run("LAUNCH %s" % id, b, made[1], 6.0, [0.0, 0.1, 0.25, 0.5, 0.75, 1.0, 1.5, 2.0, 3.0, 4.0, 6.0], func(_t: float) -> void: b.throttle = 1.0)
	_end(made)


func _brake(id: String) -> void:
	var made := _new(id, 160.0 / 3.6)
	var b: BikeBase = made[0]
	b.throttle = 0.6
	for i in 240:
		b.speed = 160.0 / 3.6
		_tick(b, made[1])
	_run("BRAKING 160 to 60 %s" % id, b, made[1], 4.0, [0.0, 0.1, 0.25, 0.5, 0.75, 1.0, 1.5, 2.0, 2.5, 3.0, 4.0], func(_t: float) -> void:
		var on := b.speed > 60.0 / 3.6 and b.brake >= 0.0
		b.throttle = 0.0 if on else 0.3
		b.brake = 1.0 if on else -0.0001)
	_end(made)


func _flick(id: String) -> void:
	var made := _new(id, 40.0)
	var b: BikeBase = made[0]
	b.throttle = 0.6
	for i in 240: _tick(b, made[1])
	_run("FLICK left, right %s" % id, b, made[1], 2.4, [0.0, 0.1, 0.2, 0.4, 0.6, 0.8, 1.0, 1.2, 1.4, 1.6, 1.8, 2.4], func(t: float) -> void:
		b.steer = -1.0 if t < 0.7 else (1.0 if t < 1.4 else 0.0))
	_end(made)


func _crest(id: String) -> void:
	var made := _new(id, 32.0, 170.0, true)
	var b: BikeBase = made[0]
	b.throttle = 0.5
	for i in 180:
		b.speed = 32.0
		_tick(b, made[1])
	b.s = 225.0
	b._slope = _road.grade(225.0)
	(made[1] as ChaseCamera).snap()
	for i in 3: _tick(b, made[1])
	_run("CREST %s (top after 2.3 s)" % id, b, made[1], 4.0, [0.0, 0.5, 1.0, 1.5, 1.75, 2.0, 2.25, 2.5, 2.75, 3.0, 3.5, 4.0], func(_t: float) -> void: b.speed = 32.0)
	_end(made)


## ---- limits ---------------------------------------------------------------------------------

const PAD := 6


func _limits() -> void:
	print("\nLIMITS")
	var far := {}
	for id: String in ["ditchdog", "nightjar"]:
		far[id] = _forces(id)
		_check(far[id][0] > 0.0, "%s measured" % id)
	var a: Array = far["ditchdog"]
	var b: Array = far["nightjar"]
	_check(b[0] > a[0] * 1.3 and b[1] > a[1] * 1.3, "power: the strong bike pulls away %.2f m and lifts the view %.2f deg, the starter %.2f and %.2f" % [b[0], b[1], a[0], a[1]])
	_check(b[2] > a[2] * 1.1, "brakes: the strong bike dips %.2f deg, the starter %.2f" % [b[2], a[2]])
	_even()
	_still()
	_off_setting()
	_interruptions()
	_hands()
	_bad -= 1


## Everything at once at full setting: how far, how fast, and do hands and feet stay on.
func _forces(id: String) -> Array:
	var made := _new(id, 0.0, 50.0, false, true)
	var b: BikeBase = made[0]
	var c: ChaseCamera = made[1]
	var top := [0.0, 0.0, 0.0, 0.0, 0.0]        # away m, up deg, down deg, aside m, roll deg
	var fast := [0.0, 0.0, 0.0]
	var off := Vector2.ZERO
	var near := 9.0
	var nod := 0.0
	var step_most := 0.0
	_tick(b, c)
	var was := _look(b, c)
	var was_g := c._g_at.duplicate()
	for i in 120 * 34:
		b.throttle = 1.0
		b.brake = 0.0
		b.steer = 0.0
		if b.s > 520.0 and b.s < 940.0:                       # as fast through the bend as it holds
			b.throttle = 1.0 if b.speed < 40.0 else 0.0
			b.brake = 1.0 if b.speed > 42.0 else 0.0
			b.steer = clampf(-b.x * 0.5 - b.lateral_v * 0.2, -1.0, 1.0)
		elif b.s > 1150.0:
			b.throttle = 0.0
			b.brake = 1.0
			b.steer = sin(i * DT * 7.0)
		_tick(b, c)
		var now := _look(b, c)
		for k in 3:
			fast[k] = maxf(fast[k], absf(now[k] - was[k]) / DT)
		was = now
		for k in 6:
			step_most = maxf(step_most, absf(c._g_at[k] - was_g[k]))
		was_g = c._g_at.duplicate()
		top[0] = maxf(top[0], c._g_at[0])
		top[1] = maxf(top[1], c._g_at[1])
		top[2] = maxf(top[2], -c._g_at[1])
		top[3] = maxf(top[3], absf(c._g_at[3]))
		top[4] = maxf(top[4], absf(c._g_at[4]))
		nod = maxf(nod, absf(c._nod))
		near = minf(near, now[3])
		var o := _off_controls(b)
		if b.speed < 3.0:              # his foot goes down to the road there
			o.y = 0.0
		off = off.max(o)
	print("  %s: away %.2f m, up %.2f, down %.2f deg, outward %.2f m, extra roll %.2f deg, gear nod %.2f g, nearest %.2f m; speeds pitch %.1f roll %.1f fov %.1f deg/s; hands %.0f mm off, feet %.0f" % [
		id, top[0], top[1], top[2], top[3], top[4], nod, near, fast[0], fast[1], fast[2], off.x * 1000.0, off.y * 1000.0])
	_check(top[2] < 4.2 and top[1] < 3.0 and top[4] < 3.6 and top[3] < 0.35, "%s: the view stays within its limits" % id)
	_check(fast[0] < 20.0 and fast[1] < 100.0 and fast[2] < 16.0, "%s: it turns no faster than 20, 100 and 16 deg/s" % id)
	_check(near > 3.2, "%s: the bike never comes nearer than 3.2 m" % id)
	_check(step_most < 0.20, "%s: no jumps, largest step %.3f" % [id, step_most])
	_check(nod < 0.01 if b.chassis().belt else nod > (0.3 if b.chassis().power_kw > 25.0 else 0.15), "%s: gear changes are felt, and a belt has none" % id)
	_check(off.x < 0.03 and off.y < 0.01, "%s: hands and feet stay on" % id)
	_end(made)
	return top


## The same at 60 and 120 steps a second.
func _even() -> void:
	var seen: Array[PackedFloat32Array] = []
	for rate: int in [120, 60]:
		var made := _new("nightjar", 45.0)
		var b: BikeBase = made[0]
		for i in rate: _tick(b, made[1], 1.0 / rate)
		b.brake = 1.0
		for i in rate * 3 / 4: _tick(b, made[1], 1.0 / rate)
		seen.append(_look(b, made[1]))
		_end(made)
	_check(absf(seen[0][0] - seen[1][0]) < 0.25 and absf(seen[0][3] - seen[1][3]) < 0.05 and absf(seen[0][2] - seen[1][2]) < 0.4,
		"same picture at 60 and 120 Hz: pitch %.2f %.2f, distance %.2f %.2f" % [seen[0][0], seen[1][0], seen[0][3], seen[1][3]])


func _quiet(c: ChaseCamera) -> float:
	var most := absf(c._nod)
	for v: float in c._g_at:
		most = maxf(most, absf(v))
	return most


func _still() -> void:
	var made := _new("nightjar", 0.0)
	var b: BikeBase = made[0]
	var c: ChaseCamera = made[1]
	for i in 60: _tick(b, c)
	var from := c.global_transform
	var most := 0.0
	for i in 360:
		_tick(b, c)
		most = maxf(most, _quiet(c))
	_check(most < 0.0001 and from.is_equal_approx(c.global_transform), "standing still: nothing moves (%.5f)" % most)
	b.speed = 40.0
	for i in 240: _tick(b, c)
	b.throttle = 0.0
	b.brake = 1.0
	while b.speed > 0.01: _tick(b, c)
	for i in 240: _tick(b, c)
	_check(_quiet(c) < 0.005, "two seconds after stopping it is at rest (%.4f)" % _quiet(c))
	_end(made)


func _off_setting() -> void:
	var made := _new("nightjar", 45.0)
	var b: BikeBase = made[0]
	var c: ChaseCamera = made[1]
	c.shake_scale = 0.0
	var most := 0.0
	for i in 480:
		b.throttle = 1.0 if i < 240 else 0.0
		b.brake = 1.0 - b.throttle
		b.steer = sin(i * 0.05)
		_tick(b, c)
		most = maxf(most, _quiet(c))
	_check(most == 0.0, "camera shake at 0%: the forces move nothing")
	_end(made)


func _interruptions() -> void:
	for what: String in ["look back", "crash", "finish", "new place", "bust"]:
		var made := _new("nightjar", 45.0)
		var b: BikeBase = made[0]
		var c: ChaseCamera = made[1]
		for i in 120: _tick(b, c)
		b.brake = 1.0
		b.steer = 0.6
		for i in 60: _tick(b, c)
		var before := _quiet(c)
		var worst := 0.0
		match what:
			"look back":
				c.look_back = true
				for i in 60:
					_tick(b, c)
					worst = maxf(worst, _quiet(c))
				_check(before > 0.5 and worst == 0.0, "look back: no forces in the picture")
				c.look_back = false
				_tick(b, c)
				_check(_quiet(c) < 0.3, "looking ahead again they come back gently")
			"new place":
				b.s = 900.0
				b.place()
				c.snap()
				_check(_quiet(c) == 0.0, "put somewhere else: nothing left over")
				_tick(b, c)
				_check(_quiet(c) < 0.05, "and no blow from the jump")
			"finish":
				b.finish()
				for i in 480:
					var at := _quiet(c)
					_tick(b, c)
					worst = maxf(worst, absf(_quiet(c) - at))
				_check(_quiet(c) < 0.01 and worst < 0.1, "finish: eases out to nothing (%.4f)" % _quiet(c))
			"bust":
				b.bust()
				for i in 240: _tick(b, c)
				_check(_quiet(c) < 0.01, "arrest: nothing left (%.4f)" % _quiet(c))
			"crash":
				var speed_was := 45.0
				var pos := c.global_position
				b.crash(Vector3(2, 2, 0), "test")
				var rides := -1
				var jump := 0.0
				for i in 120 * 30:
					b.throttle = 1.0 if b.state != BikeBase.State.RIDING else 0.0
					_tick(b, c)
					jump = maxf(jump, c.global_position.distance_to(pos) - speed_was * DT * 1.2)
					pos = c.global_position
					if b.rider_is_off() and i > 180:
						worst = maxf(worst, _quiet(c))
					elif rides < 0 and not b.rider_is_off():
						rides = i
						worst = maxf(worst, _quiet(c))
					elif rides >= 0 and i > rides + 60:
						break
				_check(rides > 0 and worst < 0.01 and jump < 0.05, "crash and remount: no forces while off the bike (%.4f), camera jumps %.3f m" % [worst, jump])
		_end(made)


## What the controller is told: quiet when riding along, more near the limit, a tick per gear, nothing with vibration off.
func _hands() -> void:
	var made := _new("ditchdog", 40.0)
	var b: BikeBase = made[0]
	var c: ChaseCamera = made[1]
	b.throttle = 0.5
	for i in 240: _tick(b, c)
	_check(PadFeel.level(c.feel).length() < 0.01, "controller quiet when riding along")
	b.throttle = 0.0
	b.brake = 0.35
	for i in 60: _tick(b, c)
	_check(PadFeel.level(c.feel).y < 0.02, "and in light braking")
	b.brake = 1.0
	for i in 60: _tick(b, c)
	_check(PadFeel.level(c.feel).y > 0.15, "rumbles in full braking (%.2f)" % PadFeel.level(c.feel).y)
	var pad := PadFeel.new()
	var kept := [InputSetup.pad, InputSetup.vibration]
	InputSetup.pad = PAD
	InputSetup.vibration = true
	for i in 12: pad.step(c.feel, DT)
	_check(Input.get_joy_vibration_strength(PAD).y > 0.15, "and that reaches the controller")
	InputSetup.still()
	InputSetup.shake(0.6, 0.8, 0.45)
	for i in 30: pad.step(c.feel, DT)
	_check(Input.get_joy_vibration_strength(PAD).y > 0.7, "a crash is not cut short")
	InputSetup.still()
	for i in 12: pad.step(c.feel, DT)
	InputSetup.shake(0.4, 0.5, 0.18)
	for i in 4: pad.step(c.feel, DT)
	InputSetup.shake(0.4, 0.5, 0.18)         # an equal blow while the first still runs
	for i in 18: pad.step(c.feel, DT)
	_check(Input.get_joy_vibration_strength(PAD).y > 0.45, "a second equal blow runs its full time too")
	InputSetup.still()
	b.gear_changed.emit(b.gear + 1)
	c.feel.shift_size = 0.6
	pad.step(c.feel, DT)
	_check(Input.get_joy_vibration_strength(PAD).x > 0.35, "a tick for a gear")
	InputSetup.still()
	InputSetup.vibration = false
	pad._wait = 0.0
	b.gear_changed.emit(b.gear)
	for i in 12: pad.step(c.feel, DT)
	_check(Input.get_joy_vibration_strength(PAD) == Vector2.ZERO, "vibration off: nothing")
	InputSetup.pad = kept[0]
	InputSetup.vibration = kept[1]
	_end(made)


## x: hands, y: feet, metres from where they belong
func _off_controls(b: BikeBase) -> Vector2:
	var v := b.visual
	var off := Vector2.ZERO
	for i in 2:
		var arm: Transform3D = v._joint["forearm%d" % i]
		off.x = maxf(off.x, (arm.origin - arm.basis.y * v._arm.y).distance_to(v._pose.hand[i]))
		off.y = maxf(off.y, (v._joint["foot%d" % i] as Transform3D).origin.distance_to(v._pose.foot[i]))
	return off


func _check(ok: bool, what: String) -> void:
	if not ok:
		_bad += 1
	print("  %s %s" % ["ok   " if ok else "FAULT", what])
