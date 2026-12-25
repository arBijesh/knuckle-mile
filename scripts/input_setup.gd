class_name InputSetup
## Registers every action in code so the bindings live in one readable place.

const KEYS := {
	"throttle": [KEY_W, KEY_UP], "brake": [KEY_S, KEY_DOWN],
	"left": [KEY_A, KEY_LEFT], "right": [KEY_D, KEY_RIGHT],
	"punch": [KEY_J], "kick": [KEY_K], "weapon": [KEY_L],
	"look_back": [KEY_C], "rear_brake": [KEY_SPACE], "pause": [KEY_ESCAPE],
}
const PADS := {
	"punch": JOY_BUTTON_X, "kick": JOY_BUTTON_A, "weapon": JOY_BUTTON_B,
	"look_back": JOY_BUTTON_LEFT_SHOULDER, "rear_brake": JOY_BUTTON_RIGHT_SHOULDER, "pause": JOY_BUTTON_START,
}
const AXES := {
	"throttle": [JOY_AXIS_TRIGGER_RIGHT, 1.0], "brake": [JOY_AXIS_TRIGGER_LEFT, 1.0],
	"left": [JOY_AXIS_LEFT_X, -1.0], "right": [JOY_AXIS_LEFT_X, 1.0],
}

## The controller in use, or -1 while the keyboard is. Only a controller that is being used shakes.
static var pad := -1
static var vibration := true         ## option
static var under := Vector2(-1, -1)  ## what tyres and gearbox asked for last; anything else goes over it


## Which device an event came from; menu noise from a resting stick does not count.
static func note_device(e: InputEvent) -> void:
	if e is InputEventJoypadButton or (e is InputEventJoypadMotion and absf(e.axis_value) > 0.5):
		pad = e.device
	elif e is InputEventKey or e is InputEventMouseButton:
		pad = -1


## weak is the light buzzing motor, strong the heavy one, 0..1. A softer shake never cuts a harder one short.
static func shake(weak: float, strong: float, seconds: float) -> void:
	if not vibration or pad < 0:
		return
	var now := Input.get_joy_vibration_strength(pad)
	if now != under and Input.get_joy_vibration_remaining_duration(pad) > 0.02 and now.x + now.y > weak + strong:
		return
	Input.start_joy_vibration(pad, clampf(weak, 0.0, 1.0), clampf(strong, 0.0, 1.0), seconds)


static func still() -> void:
	if pad >= 0:
		Input.stop_joy_vibration(pad)


static func register() -> void:
	for action in KEYS:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action, 0.2)
		for code in KEYS[action]:
			var key := InputEventKey.new()
			key.physical_keycode = code
			InputMap.action_add_event(action, key)
		if PADS.has(action):
			var button := InputEventJoypadButton.new()
			button.button_index = PADS[action]
			button.device = -1             # any controller, not only the first
			InputMap.action_add_event(action, button)
		if AXES.has(action):
			var motion := InputEventJoypadMotion.new()
			motion.axis = AXES[action][0]
			motion.axis_value = AXES[action][1]
			motion.device = -1
			InputMap.action_add_event(action, motion)
