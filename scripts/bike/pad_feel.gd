class_name PadFeel
extends RefCounted
## What the tyres and the gearbox do in the player's hands. Heavy motor: braking near the limit. Light motor: a grain
## that grows with the load in bends. Blows, falls and landings go first and are never cut short. Silent with Vibration off.

const EVERY := 0.07            ## seconds between two orders to the controller
const LONG := 0.15

var _wait := 0.0
var _mine := Vector2.ZERO      ## what this class asked for last
var _seen := Vector2.ZERO      ## the last order found that came from elsewhere, and how long it still runs
var _other := 0.0
var _shifts := -1


## x: light motor, y: heavy motor
static func level(g: GFeel) -> Vector2:
	var b := g.bike
	if b.speed < 2.0 or g.live <= 0.0 or b.h > 0.0:
		return Vector2.ZERO
	var bend := smoothstep(0.55, 1.0, sqrt(maxf(0.0, g.grip_use * g.grip_use - g.brake_use * g.brake_use)))
	var stop := smoothstep(0.65, 1.0, g.brake_use)
	return Vector2(0.20 * bend + 0.06 * stop, 0.30 * stop + 0.10 * clampf(b.slip, 0.0, 1.0)) * g.live


func step(g: GFeel, dt: float) -> void:
	_wait -= dt
	_other -= dt
	var ticks := _shifts >= 0 and _shifts != g.shifts and g.live > 0.5
	_shifts = g.shifts
	if InputSetup.pad < 0 or not InputSetup.vibration:
		return
	var now := Input.get_joy_vibration_strength(InputSetup.pad)
	if now == Vector2.ZERO:
		_seen = now
		_other = 0.0
	elif now != _mine and now != _seen:
		_seen = now
		_other = Input.get_joy_vibration_duration(InputSetup.pad)
	elif now != _mine:             # a second blow as strong as the first also runs its full time
		_other = maxf(_other, Input.get_joy_vibration_remaining_duration(InputSetup.pad))
	if _other > 0.0:
		return
	if ticks:
		var hard := clampf(g.shift_size, 0.0, 1.0)
		_order(Vector2(0.35 + 0.25 * hard, 0.20 + 0.25 * hard), 0.05)
		return
	if _wait > 0.0:
		return
	var to := level(g)
	if to.x + to.y >= 0.02:
		_order(to, LONG)
		_wait = EVERY
	elif _mine != Vector2.ZERO and now == _mine:
		InputSetup.still()
		_mine = Vector2.ZERO


func _order(to: Vector2, seconds: float) -> void:
	Input.start_joy_vibration(InputSetup.pad, to.x, to.y, seconds)
	_mine = Input.get_joy_vibration_strength(InputSetup.pad)
	_seen = _mine
	InputSetup.under = _mine
	_wait = seconds
