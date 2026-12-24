class_name InputSetup
## Registers every action in code so the bindings live in one readable place.

const KEYS := {
	"throttle": [KEY_W, KEY_UP], "brake": [KEY_S, KEY_DOWN],
	"left": [KEY_A, KEY_LEFT], "right": [KEY_D, KEY_RIGHT],
	"punch": [KEY_J], "kick": [KEY_K], "weapon": [KEY_L],
	"look_back": [KEY_C], "pause": [KEY_ESCAPE],
}
const PADS := {
	"punch": JOY_BUTTON_X, "kick": JOY_BUTTON_A, "weapon": JOY_BUTTON_B,
	"look_back": JOY_BUTTON_LEFT_SHOULDER, "pause": JOY_BUTTON_START,
}
const AXES := {
	"throttle": [JOY_AXIS_TRIGGER_RIGHT, 1.0], "brake": [JOY_AXIS_TRIGGER_LEFT, 1.0],
	"left": [JOY_AXIS_LEFT_X, -1.0], "right": [JOY_AXIS_LEFT_X, 1.0],
}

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
			InputMap.action_add_event(action, button)
		if AXES.has(action):
			var motion := InputEventJoypadMotion.new()
			motion.axis = AXES[action][0]
			motion.axis_value = AXES[action][1]
			InputMap.action_add_event(action, motion)
