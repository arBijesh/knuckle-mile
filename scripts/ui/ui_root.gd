class_name UIRoot
extends CanvasLayer
## The one entry point for the interface. It shows one screen at a time and only ever talks to the
## game through the signals below. It never pauses the tree or changes scene itself.

signal start_race(venue_id: String, tier: int)
signal start_roam(venue_id: String)     ## free roam on one road
signal restart                 ## from pause or results: run the same venue and tier again
signal pause_requested         ## Esc or Start during a race: pause the tree, then call show_pause()
signal resume                  ## unpause; the HUD is already showing again
signal quit_to_menu            ## leave the race: unpause, free it, then call show_title()
signal results_closed          ## results dismissed, next menu already showing: free the race
signal quit_game
signal settings_changed(settings: Dictionary)
signal screen_changed(screen_name: String)

var hud: RaceHud
var screen_name := ""
var using_gamepad := false
var _screen: UIScreen
var _dialog: UIDialog
var _toast: PanelContainer
var _toast_label: Label
var _toast_left := 0.0
var _garage_from := "title"
var _deaf_until := 0
var _options_from := "title"


func _ready() -> void:
	layer = 10
	_map_gamepad()
	process_mode = Node.PROCESS_MODE_ALWAYS
	Save.settings_changed.connect(func(s: Dictionary) -> void: settings_changed.emit(s))
	resume.connect(_back_to_hud)
	_toast = UIKit.panel(UIKit.BONE, 20)
	_toast.theme = UIKit.theme()
	_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast.z_index = 20
	_toast.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_toast.offset_top = 40
	_toast.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_toast_label = UIKit.label("", 28, UIKit.INK)
	_toast.add_child(_toast_label)
	_toast.visible = false
	add_child(_toast)


## The engine leaves menu accept and back without gamepad buttons, so add A and B here.
func _map_gamepad() -> void:
	for pair: Array in [["ui_accept", JOY_BUTTON_A], ["ui_cancel", JOY_BUTTON_B]]:
		var e := InputEventJoypadButton.new()
		e.button_index = pair[1]
		e.device = -1
		if not InputMap.action_has_event(pair[0], e):
			InputMap.action_add_event(pair[0], e)


# --- Screens ---------------------------------------------------------------------------------

func show_title() -> void:
	_drop_hud()
	_open(TitleScreen.new(), "title")


func show_venues(tier: int = 0) -> void:
	_drop_hud()
	var s := VenueScreen.new()
	s.tier = tier if tier > 0 else Save.tier
	_open(s, "venues")


func show_roads() -> void:
	_drop_hud()
	var s := VenueScreen.new()
	s.roam = true
	_open(s, "roads")


func roaming() -> bool:
	return is_instance_valid(hud) and hud.race != null and is_instance_valid(hud.race) and bool(hud.race.get("roaming"))


func show_garage() -> void:
	_garage_from = "venues" if screen_name in ["venues", "results"] else "title"
	_drop_hud()
	_open(GarageScreen.new(), "garage")


func back_from_garage() -> void:
	if _garage_from == "venues":
		show_venues()
	else:
		show_title()


## Works from the title and from pause, and returns to whichever opened it.
func show_options() -> void:
	_options_from = screen_name
	var s := OptionsScreen.new()
	s.in_race = screen_name == "pause"
	_open(s, "options")


func close_options() -> void:
	if _options_from == "pause":
		show_pause()
	else:
		show_title()


func show_credits() -> void:
	_open(CreditsScreen.new(), "credits")


## Starts the race display. race may be null if the caller drives the HUD by hand.
func show_hud(race: Object = null) -> RaceHud:
	_close_screen()
	_drop_hud()
	hud = RaceHud.new()
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	add_child(hud)
	move_child(hud, 0)
	if race:
		hud.bind(race)
	screen_name = "hud"
	screen_changed.emit(screen_name)
	return hud


func show_pause() -> void:
	if is_instance_valid(hud):
		hud.visible = false
	_open(PauseScreen.new(), "pause")


## ledger is what Save.settle_race() returned. standings is optional: see standings_from().
func show_results(ledger: Dictionary, standings: Array = []) -> void:
	_drop_hud()
	var s := ResultsScreen.new()
	s.ledger = ledger
	s.standings = standings
	_open(s, "results")
	_deaf_until = Time.get_ticks_msec() + 500


func leave_results(to: String) -> void:
	if to == "garage":
		show_garage()
	else:
		show_venues()
	results_closed.emit()


## Finishing order from a race. Uses finish_time on a bike if it has one, else its distance back.
static func standings_from(race: Object) -> Array:
	var bikes: Array = (race.get("bikes") as Array).duplicate()
	bikes.sort_custom(func(a: Object, b: Object) -> bool: return race.call("place_of", a) < race.call("place_of", b))
	var out: Array = []
	var lead := float(bikes[0].get("s")) if not bikes.is_empty() else 0.0
	for b: Object in bikes:
		var t: Variant = b.get("finish_time")
		var timed := (t is float or t is int) and float(t) > 0.0
		out.append({"name": String(b.get("rider_name")), "is_player": bool(b.get("is_player")),
			"time": float(t) if timed else 0.0,
			"note": "" if timed else "%d m back" % roundi(maxf(0.0, lead - float(b.get("s"))))})
	return out


func request_race(venue_id: String, tier: int) -> void:
	start_race.emit(venue_id, tier)


# --- Dialog and toast ------------------------------------------------------------------------

## options: [[text, Callable], ...]. The first one gets focus.
func ask(question: String, detail: String, options: Array) -> void:
	drop_dialog()
	_dialog = UIDialog.new()
	_dialog.ui = self
	_dialog.question = question
	_dialog.detail = detail
	_dialog.options = options
	add_child(_dialog)
	_dialog.build()
	_dialog.take_focus()


func dialog_open() -> bool:
	return is_instance_valid(_dialog)


func drop_dialog() -> void:
	if is_instance_valid(_dialog):
		_dialog.queue_free()
	_dialog = null


func toast(text: String, seconds: float = 3.0) -> void:
	_toast_label.text = text
	_toast.reset_size()
	_toast.visible = true
	_toast_left = seconds
	move_child(_toast, -1)


# --- Internals -------------------------------------------------------------------------------

func _open(s: UIScreen, id: String) -> void:
	_close_screen()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_screen = s
	s.ui = self
	add_child(s)
	s.build()
	s.take_focus()
	screen_name = id
	screen_changed.emit(id)


func _close_screen() -> void:
	drop_dialog()
	if is_instance_valid(_screen):
		remove_child(_screen)
		_screen.queue_free()
	_screen = null


func _drop_hud() -> void:
	if is_instance_valid(hud):
		hud.queue_free()
	hud = null


func _back_to_hud() -> void:
	if is_instance_valid(hud):
		_close_screen()
		Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
		hud.visible = true
		screen_name = "hud"
		screen_changed.emit(screen_name)


func _process(delta: float) -> void:
	if _toast_left > 0.0:
		_toast_left -= delta
		if _toast_left <= 0.0:
			_toast.visible = false
	# If focus is ever lost (a click on nothing, a closed dialog), a key press must still work.
	if is_instance_valid(_screen) and get_viewport().gui_get_focus_owner() == null:
		(_dialog if dialog_open() else _screen).take_focus()


func _input(e: InputEvent) -> void:
	InputSetup.note_device(e)
	# A kick or punch thrown as the race ends must not press a button on the results.
	if screen_name == "results" and Time.get_ticks_msec() < _deaf_until and e is InputEventJoypadButton and e.pressed:
		get_viewport().set_input_as_handled()
		return
	var pad := using_gamepad
	if e is InputEventJoypadButton or (e is InputEventJoypadMotion and absf(e.axis_value) > 0.5):
		pad = true
	elif e is InputEventKey or e is InputEventMouseButton:
		pad = false
	if pad != using_gamepad:
		using_gamepad = pad
		if is_instance_valid(_screen):
			_screen.refresh_hints()


func _unhandled_input(e: InputEvent) -> void:
	var pause_key := InputMap.has_action("pause") and e.is_action_pressed("pause")
	if screen_name == "hud":
		if pause_key:
			get_viewport().set_input_as_handled()
			pause_requested.emit()
		return
	if e.is_action_pressed("ui_cancel") or (pause_key and screen_name == "pause"):
		get_viewport().set_input_as_handled()
		var top: UIScreen = _dialog if dialog_open() else _screen
		if is_instance_valid(top):
			UIKit.sound(self, "ui_back")
			top.back()
