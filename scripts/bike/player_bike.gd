class_name PlayerBike
extends BikeBase
## Reads the input map and drives BikeBase. Combat calls go to `combat` when it is set.

signal attack_requested(kind: String, side: int)

var combat: Node
var input_enabled := true      ## false during the countdown and in menus
var look_back := false
var hands_busy := false        ## stands at a pump: the buttons for blows choose there what he wants


func _init() -> void:
	is_player = true
	auto_remount = false
	apply_steering_help("low")


## "high" follows the road almost by itself, "low" needs steering through every bend, "off" gives no help:
## the bike runs on the way it points until you steer back, and only leans when you steer.
func apply_steering_help(level: String) -> void:
	var v: Array = {"off": [0.60, 0.0], "low": [0.50, 0.75], "high": [DRIFT, 1.0]}.get(level, [0.50, 0.75])
	bend_carry = v[0]
	straighten = v[1]


func step(dt: float) -> void:
	_read_input(dt)
	super.step(dt)


func _read_input(dt: float) -> void:
	if not input_enabled:
		throttle = 0.0
		brake = 0.0
		rear_brake = 0.0
		steer = move_toward(steer, 0.0, dt * 6.0)
		look_back = false
		return
	throttle = Input.get_action_strength("throttle")
	brake = Input.get_action_strength("brake")
	rear_brake = Input.get_action_strength("rear_brake")
	look_back = Input.is_action_pressed("look_back")
	var raw := Input.get_axis("left", "right")
	# Keys ramp in so taps are small corrections; releasing or reversing is quicker.
	var rate := 6.0 if absf(raw) > absf(steer) and raw * steer >= 0.0 else 10.0
	steer = move_toward(steer, raw, rate * dt)
	if not is_riding() or hands_busy:
		return
	if Input.is_action_just_pressed("punch"):
		_attack("punch")
	elif Input.is_action_just_pressed("kick"):
		_attack("kick")
	elif Input.is_action_just_pressed("weapon"):
		_attack(weapon if weapon != "" else "punch")


## Side 0 lets Combat pick the nearest rider.
func _attack(kind: String) -> void:
	attack_requested.emit(kind, 0)
	if combat != null and combat.has_method("try_attack"):
		combat.try_attack(self, kind, 0)
