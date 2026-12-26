class_name VenueScreen
extends UIScreen
## Pick a tier and a venue. Five stops, left to right, with progress for the chosen tier.

var tier := 1
var roam := false              ## picks a road for free roam instead of a race
var _tabs: Array[RoadButton] = []
var _cards: Array[VenueCard] = []
var _name: Label
var _text: Label
var _facts: Label
var _progress: Label
var _meter: DashMeter


func build() -> void:
	if roam:
		_build_roam()
		return
	if not Save.tier_open(tier):
		tier = Save.tier
	frame("The Five Lands Run", UIKit.NIGHT, true)
	var tabs := UIKit.hbox(20)
	for t in range(1, Save.TIERS + 1):
		var state := "%d of 5 done" % Save.qualified_count(t) if Save.tier_open(t) else "locked"
		var b := RoadButton.make("Tier %d" % t, set_tier.bind(t), state, 32)
		b.custom_minimum_size = Vector2(290, 68)
		_tabs.append(b)
		tabs.add_child(b)
	tabs.add_child(UIKit.spacer(0, 0, true))
	body.add_child(tabs)
	var row := UIKit.hbox(20)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	for id in VenueInfo.ORDER:
		var c := VenueCard.make(id, tier)
		c.focus_entered.connect(_describe.bind(id))
		c.pressed.connect(_go.bind(id))
		_cards.append(c)
		row.add_child(c)
	body.add_child(row)
	var info := UIKit.hbox(64)
	info.custom_minimum_size.y = 190
	var words := UIKit.vbox(6)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name = UIKit.label("", 34, UIKit.BONE, "display")
	_text = UIKit.wrapped("", 27, UIKit.MUTED)
	_facts = UIKit.label("", 26)
	for c: Control in [_name, _text, _facts]:
		words.add_child(c)
	info.add_child(words)
	var side := UIKit.vbox(16)
	side.custom_minimum_size.x = 520
	_progress = UIKit.wrapped("", 25)
	_meter = DashMeter.make(5, Vector2(520, 22), UIKit.MINT)
	side.add_child(_meter)
	side.add_child(_progress)
	var garage := RoadButton.make("Garage", ui.show_garage, _bike_name(), 30)
	side.add_child(garage)
	info.add_child(side)
	body.add_child(info)
	footer(true, [["Q / E  Change tier", "LB / RB  Change tier"]])
	set_tier(tier)
	first_focus = _cards[_next_stop()]
	_describe(VenueInfo.ORDER[_next_stop()])


func _build_roam() -> void:
	frame("Free roam")
	body.add_child(UIKit.label("Pick one of the five roads and ride. No race and no finish: each road loops back to its start.", 28, UIKit.MUTED))
	var row := UIKit.hbox(20)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	for id in VenueInfo.ORDER:
		var c := VenueCard.make(id, tier)
		c.roam = true
		c.pressed.connect(func() -> void: ui.start_roam.emit(id))
		_cards.append(c)
		row.add_child(c)
	body.add_child(row)
	footer(true)
	first_focus = _cards[0]


func _bike_name() -> String:
	return String(Save.bike()["name"])


## First venue still to qualify in, so Enter always does the useful thing.
func _next_stop() -> int:
	for i in VenueInfo.ORDER.size():
		if Save.place_at(VenueInfo.ORDER[i], tier) == 0:
			return i
	return 0


func set_tier(t: int) -> void:
	tier = clampi(t, 1, Save.TIERS)
	for i in _tabs.size():
		_tabs[i].selected = i + 1 == tier
	for c in _cards:
		c.tier = tier
		c.queue_redraw()
	var done := Save.qualified_count(tier)
	_meter.value = done / 5.0
	if not Save.tier_open(tier):
		_progress.text = "Finish in the top 4 at every tier %d venue to open this tier." % (tier - 1)
	elif done == 5:
		_progress.text = "All five done. " + ("Tier %d is open." % (tier + 1) if tier < Save.TIERS \
				else "The Five Lands Run is yours.")
	else:
		_progress.text = "%d of 5 venues qualified. Finish in the top 4 to qualify." % done
	var focused := get_viewport().gui_get_focus_owner() if is_inside_tree() else null
	if focused is VenueCard:
		_describe((focused as VenueCard).venue)


func _describe(id: String) -> void:
	_name.text = "%s   %s" % [VenueInfo.title(id), VenueInfo.tamil(id)]
	_text.text = String(VenueInfo.of(id)["text"])
	var best := Save.result_for(id, tier)
	_facts.text = "%s.  %d km.  %s to win.  Best: %s" % [VenueInfo.of(id)["road"], Save.TIER_LENGTH_KM[tier - 1],
		UIKit.money(Save.prize_for(tier, 1)), UIKit.clock(float(best.get("time", 0.0)))]


func _go(id: String) -> void:
	if Save.tier_open(tier):
		ui.request_race(id, tier)
	else:
		ui.toast("Tier %d is locked. Qualify at all five tier %d venues first." % [tier, tier - 1])


func _unhandled_input(e: InputEvent) -> void:
	if roam or ui.dialog_open():
		return
	var step := 0
	if e is InputEventKey and e.pressed and not e.echo:
		step = {KEY_Q: -1, KEY_E: 1}.get(e.physical_keycode, 0)
	elif e is InputEventJoypadButton and e.pressed:
		step = {JOY_BUTTON_LEFT_SHOULDER: -1, JOY_BUTTON_RIGHT_SHOULDER: 1}.get(e.button_index, 0)
	if step != 0:
		UIKit.sound(self, "ui_move")
		set_tier(tier + step)
		get_viewport().set_input_as_handled()


func back() -> void:
	ui.show_title()
