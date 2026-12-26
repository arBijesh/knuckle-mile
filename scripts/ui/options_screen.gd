class_name OptionsScreen
extends UIScreen

const CONTROLS: Array[Array] = [
	["Throttle", "W or Up", "RT"], ["Brake", "S or Down", "LT"], ["Rear brake", "Space", "RB"], ["Steer", "A D or arrows", "Left stick"],
	["Punch", "J", "X"], ["Kick", "K", "A"], ["Swing weapon", "L", "B"], ["Look back", "C", "LB"],
	["Pause", "Esc", "Start"],
]
var in_race := false
var _columns: Array[Array] = [[], []]
var _hint: Label


func build() -> void:
	frame("Options", UIKit.NIGHT)
	var cols := UIKit.hbox(44)
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var a := _column(cols, "Sound")
	first_focus = _level(a, "Everything", "master", "Overall volume.")
	_level(a, "Effects", "sfx", "Hits, traffic, sirens, wind and menus.")
	_level(a, "Engines", "engine", "Your engine and the bikes around you.")
	_level(a, "Music", "music", "Menu and race music.")
	a.add_child(UIKit.spacer(0, 14))
	a.add_child(UIKit.label("Riding", 32, UIKit.BONE, "display"))
	_level(a, "Camera shake", "camera_shake", "Shaking, and the pull of power, brakes and bends. Lower it if you feel uncomfortable. 0% turns it off.")
	_pick(a, "Difficulty", "difficulty", ["Easy", "Normal", "Hard"], "How hard rivals ride and how hard they hit.")
	_pick(a, "Steering help", "steering_help", ["Off", "Low", "High"], "High turns with the road for you. Off leaves every bend to you.")
	var b := _column(cols, "Picture")
	_toggle(b, "Fullscreen", "fullscreen", "Fill the whole display.")
	_pick(b, "Graphics", "graphics", ["Medium", "High", "Ultra"], "High is made for 60 frames a second. Ultra trades speed for detail.")
	_level(b, "Render scale", "render_scale", "Lower is faster and softer. Menus and text stay sharp.", 0.5, 0.05)
	_level(b, "Motion blur", "motion_blur", "Blur at speed. 0% turns it off.")
	var rate := _pick(b, "Frame rate", "frame_rate", _rate_names(), "V-Sync matches your display. Uncapped makes the Mac work hardest.")
	rate.notes = _rate_notes()
	_toggle(b, "Dynamic resolution", "dynamic_scale", "Lowers the render scale for a moment when frames run late.")
	_toggle(b, "Performance display", "perf_overlay", "Shows frame times in a corner. F3 also turns it on and off.")
	var c := _column(cols, "Controls")
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 28)
	grid.add_theme_constant_override("v_separation", 31)
	for h: String in ["", "Keyboard", "Gamepad"]:
		grid.add_child(UIKit.label(h, 23, UIKit.MUTED))
	for line in CONTROLS:
		grid.add_child(UIKit.label(line[0], 25))
		grid.add_child(UIKit.label(line[1], 25, UIKit.MUTED))
		grid.add_child(UIKit.label(line[2], 25, UIKit.MUTED))
	c.add_child(grid)
	c.add_child(UIKit.spacer(0, 14))
	_toggle(c, "Vibration", "vibration", "Hits, falls and landings, gear changes and tyres near their limit.")
	body.add_child(cols)
	_hint = UIKit.label("", 26)
	var foot := UIKit.hbox(24)
	foot.add_child(_hint)
	foot.add_child(UIKit.spacer(0, 0, true))
	var done := RoadButton.make("Done", back, "", 28)
	if not in_race:
		foot.add_child(RoadButton.make("Start over", _start_over, "", 28))
	foot.add_child(done)
	body.add_child(foot)
	# Left and right change values, so up and down run through every column and on to Done.
	UIKit.chain(_columns[0] + _columns[1] + [done])
	footer(true, [["Left / Right  Change", "D-pad  Change"]])


func _rate_names() -> Array:
	var out: Array = []
	for v: String in Save.CHOICES["frame_rate"]:
		out.append(String(FramePacing.LABELS.get(v, v)))
	return out


## On a 60 Hz display, rates above 60 cannot be seen, so say what they cost.
func _rate_notes() -> Dictionary:
	var hz := DisplayServer.screen_get_refresh_rate(get_window().current_screen)
	if hz <= 0.0 or hz > 65.0:
		return {}
	var text := "Adds heat, looks no smoother on this 60 Hz display"
	return {"120": text, "uncapped": text}


func _column(parent: Control, heading: String) -> VBoxContainer:
	var v := UIKit.vbox(6)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(UIKit.label(heading, 32, UIKit.BONE, "display"))
	parent.add_child(v)
	return v


func _put(parent: Control, row: SettingRow, key: String) -> SettingRow:
	row.changed.connect(func(v: Variant) -> void: Save.set_setting(key, v))
	row.focus_entered.connect(func() -> void: _hint.text = row.hint)
	parent.add_child(row)
	_columns[mini(parent.get_index(), 1)].append(row)
	return row


func _level(p: Control, title: String, key: String, hint: String, low: float = 0.0, step: float = 0.1) -> SettingRow:
	return _put(p, SettingRow.level(title, float(Save.settings[key]), hint, low, step), key)


func _toggle(p: Control, title: String, key: String, hint: String) -> SettingRow:
	return _put(p, SettingRow.choice(title, [false, true], ["Off", "On"], Save.settings[key], hint), key)


func _pick(p: Control, title: String, key: String, names: Array, hint: String) -> SettingRow:
	return _put(p, SettingRow.choice(title, Save.CHOICES[key], names, Save.settings[key], hint), key)


func _start_over() -> void:
	ui.ask("Start over?", "Your cash, bikes and results will be erased. This cannot be undone. Options are kept.", [
		["Keep my progress", Callable()],
		["Erase and start over", func() -> void: Save.new_game(); ui.toast("A new Five Lands Run has begun.")]])


func back() -> void:
	ui.close_options()
