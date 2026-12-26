class_name RaceHud
extends Control
## In-race display. Either call bind(race) and let it read the race every frame, or drive it by hand
## with the set_ functions (used by tests and photo mode).

const RIVAL_RANGE := 60.0        ## metres within which the nearest rival is shown
const POLICE_RANGE := 350.0

var race: Object
var _place: Label
var _of: Label
var _time: Label
var _togo: Label
var _strip: CourseStrip
var _speed: Label
var _gear: Label
var _rpm: DashMeter
var _me: Dictionary
var _bike: Dictionary
var _weapon: Label
var _rival_box: Control
var _rival_name: Label
var _rival_gap: Label
var _rival_bar: DashMeter
var _grudge: GrudgeIcon
var _grudge_text: Label
var _law_box: Control
var _law: Label
var _bust: DashMeter
var _bust_text: Label
var _count: Label
var _count_plate: PanelContainer
var _message: Label
var _message_box: Control
var _message_left := 0.0
var _money: Label
var _money_shown := 0
var _money_hold := 0.0
var _threats: Array[ThreatMark] = []
var _fuel: Dictionary            ## gauge, way to the next station and warning: only in free roam
var _station: Label
var _warn: Label
var _warn_box: Control
var _pump: FuelPanel
var _go_left := 0.0
var _counting := false


func _init() -> void:
	UIKit.full(self)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = UIKit.theme()
	_build()


func _build() -> void:
	# Top left: place and time.
	var tl := _corner(Control.PRESET_TOP_LEFT, Vector2(48, 36))
	var pr := UIKit.hbox(14)
	_place = _shadowed("", 92, "display")
	_of = _shadowed("", 30)
	_of.size_flags_vertical = Control.SIZE_SHRINK_END
	pr.add_child(_place)
	pr.add_child(_of)
	tl.add_child(pr)
	_time = _shadowed("", 30)
	tl.add_child(_time)
	# Top centre: the road.
	var tc := _corner(Control.PRESET_CENTER_TOP, Vector2(0, 34))
	_strip = CourseStrip.new()
	tc.add_child(_strip)
	_togo = _shadowed("", 28)
	_togo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tc.add_child(_togo)
	# Top right: police.
	var tr := _corner(Control.PRESET_TOP_RIGHT, Vector2(-48, 40))
	_law_box = _tray()
	var lv := UIKit.vbox(8)
	_law = UIKit.label("", 30, UIKit.BONE, "display")
	lv.add_child(_law)
	_bust_text = UIKit.label("", 24, UIKit.MUTED)
	lv.add_child(_bust_text)
	_bust = DashMeter.make(12, Vector2(320, 18), UIKit.CORAL)
	lv.add_child(_bust)
	_law_box.add_child(lv)
	tr.add_child(_law_box)
	# Bottom left: the nearest rival above your own condition. The middle stays clear for the bike.
	var bl := _corner(Control.PRESET_BOTTOM_LEFT, Vector2(48, -40))
	var cond := _tray()
	var cv := UIKit.vbox(12)
	_me = _health_line(cv, "You")
	_bike = _health_line(cv, "Bike")
	_fuel = _health_line(cv, "Fuel")
	_station = UIKit.label("", 24, UIKit.MUTED)
	cv.add_child(_station)
	_weapon = UIKit.label("", 26)
	cv.add_child(_weapon)
	cond.add_child(cv)
	bl.add_child(cond)
	_message_box = _tray(14)
	_message = UIKit.label("", 30)
	_money = UIKit.label("", 40, UIKit.PAINT, "display")
	var mr := UIKit.hbox(18)
	mr.add_child(_message)
	mr.add_child(_money)
	_message_box.add_child(mr)
	_message_box.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	tc.add_child(UIKit.spacer(0, 14))
	_warn_box = _tray(14)
	_warn = UIKit.label("", 30)
	_warn_box.add_child(_warn)
	_warn_box.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	tc.add_child(_warn_box)
	tc.add_child(_message_box)
	_rival_box = _tray()
	var rv := UIKit.vbox(10)
	var rn := UIKit.hbox(20)
	_rival_name = UIKit.label("", 30, UIKit.BONE, "display")
	_rival_gap = UIKit.label("", 25, UIKit.MUTED)
	_rival_gap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rn.add_child(_rival_name)
	rn.add_child(UIKit.spacer(0, 0, true))
	rn.add_child(_rival_gap)
	rv.add_child(rn)
	_rival_bar = DashMeter.make(10, Vector2(398, 16))
	rv.add_child(_rival_bar)
	var gr := UIKit.hbox(14)
	_grudge = GrudgeIcon.new()
	_grudge_text = UIKit.label("", 23, UIKit.MUTED)
	gr.add_child(_grudge)
	gr.add_child(_grudge_text)
	rv.add_child(gr)
	_rival_box.add_child(rv)
	bl.add_theme_constant_override("separation", 14)
	bl.add_child(_rival_box)
	bl.move_child(_rival_box, 0)
	# Bottom right: speed.
	var br := _corner(Control.PRESET_BOTTOM_RIGHT, Vector2(-48, -40))
	var sp := _tray()
	var sv := UIKit.vbox(10)
	var sr := UIKit.hbox(16)
	_gear = UIKit.label("", 28, UIKit.MUTED)
	_gear.size_flags_vertical = Control.SIZE_SHRINK_END
	_gear.custom_minimum_size.x = 110
	_speed = UIKit.label("", 88, UIKit.BONE, "display")
	_speed.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_speed.custom_minimum_size.x = 170
	var unit := UIKit.label("km/h", 28, UIKit.MUTED)
	unit.size_flags_vertical = Control.SIZE_SHRINK_END
	for c: Control in [_gear, _speed, unit]:
		sr.add_child(c)
	sv.add_child(sr)
	_rpm = DashMeter.make(16, Vector2(370, 20))
	sv.add_child(_rpm)
	sp.add_child(sv)
	br.add_child(sp)
	for side: int in [-1, 1]:
		_threats.append(ThreatMark.make(side))
		add_child(_threats[-1])
	_pump = FuelPanel.new()
	add_child(_pump)
	# Centre: countdown plate.
	_count_plate = PanelContainer.new()
	var ps := UIKit.box(UIKit.BONE, 20)
	ps.corner_radius_top_left = 70
	ps.corner_radius_top_right = 70
	_count_plate.add_theme_stylebox_override("panel", ps)
	_count_plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_count_plate.custom_minimum_size = Vector2(220, 240)
	_count_plate.set_anchors_preset(Control.PRESET_CENTER)
	_count_plate.anchor_top = 0.36
	_count_plate.anchor_bottom = 0.36
	_count_plate.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_count_plate.grow_vertical = Control.GROW_DIRECTION_BOTH
	_count = UIKit.label("", 150, UIKit.INK, "display")
	_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_count.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_count_plate.add_child(_count)
	add_child(_count_plate)
	for c: Control in [_count_plate, _message_box, _law_box, _rival_box, _fuel["row"], _station, _warn_box]:
		c.visible = false
	set_place(1, 8)
	set_time(0.0)
	set_speed(0.0, 1, 0.0)
	set_health(100.0, 100.0)
	set_weapon("")


## A box that grows from a screen corner or edge, inset by offset.
func _corner(preset: Control.LayoutPreset, offset: Vector2) -> VBoxContainer:
	var v := UIKit.vbox(6)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(v)
	v.set_anchors_and_offsets_preset(preset)
	v.grow_horizontal = [Control.GROW_DIRECTION_END, Control.GROW_DIRECTION_BOTH,
		Control.GROW_DIRECTION_BEGIN][roundi(v.anchor_left * 2.0)]
	v.grow_vertical = Control.GROW_DIRECTION_BEGIN if v.anchor_top > 0.5 else Control.GROW_DIRECTION_END
	v.offset_left = offset.x
	v.offset_right = offset.x
	v.offset_top = offset.y
	v.offset_bottom = offset.y
	return v


func _tray(pad: int = 22) -> PanelContainer:
	var p := UIKit.panel(Color(UIKit.NIGHT, 0.78), pad)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p


## Text that sits straight on the picture, outlined so it reads over sky and road alike.
func _shadowed(text: String, px: int, role: String = "body") -> Label:
	var l := UIKit.label(text, px, UIKit.BONE, role)
	l.add_theme_color_override("font_outline_color", Color(UIKit.NIGHT, 0.85))
	l.add_theme_constant_override("outline_size", 10)
	return l


func _health_line(parent: Control, what: String) -> Dictionary:
	var row := UIKit.hbox(16)
	var name_label := UIKit.label(what, 26)
	name_label.custom_minimum_size.x = 60
	var bar := DashMeter.make(10, Vector2(250, 20))
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var n := UIKit.label("", 26)
	n.custom_minimum_size.x = 56
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	for c: Control in [name_label, bar, n]:
		row.add_child(c)
	parent.add_child(row)
	return {"bar": bar, "n": n, "row": row}


# --- Values ----------------------------------------------------------------------------------

func set_place(place: int, total: int) -> void:
	_text(_place, UIKit.ordinal(place))
	_text(_of, "of %d" % total)


func set_time(seconds: float) -> void:
	var whole := maxi(0, int(seconds))
	@warning_ignore("integer_division")
	_text(_time, "%d:%02d" % [whole / 60, whole % 60])


## others holds each rival's progress along the course, 0..1.
func set_course(player_s: float, length_m: float, others: Array[float]) -> void:
	_strip.length_m = maxf(length_m, 1.0)
	_strip.player_at = player_s / _strip.length_m
	_strip.others = others
	_strip.queue_redraw()
	var left := maxf(0.0, length_m - player_s)
	_text(_togo, "%.1f km to go" % (left / 1000.0) if left >= 1000.0 else "%d m to go" % (roundi(left / 10.0) * 10))


## gear: 0 while nobody is in the saddle, -1 for a scooter without gears.
func set_speed(mps: float, gear: int, rpm01: float) -> void:
	_text(_speed, str(roundi(absf(mps) * 3.6)))
	_text(_gear, "Gear %d" % gear if gear > 0 else ("Auto" if gear < 0 else "Neutral"))
	_rpm.value = rpm01
	_rpm.fill = UIKit.PAINT if rpm01 > 0.94 else UIKit.BONE


func set_health(rider: float, bike: float) -> void:
	for pair: Array in [[_me, rider], [_bike, bike]]:
		var v := clampf(float(pair[1]), 0.0, 100.0)
		var bar: DashMeter = pair[0]["bar"]
		bar.value = v / 100.0
		bar.fill = UIKit.CORAL if v < 30.0 else UIKit.BONE
		_text(pair[0]["n"], ("%d!" if v < 30.0 else "%d") % ceili(v))


## The gauge of free roam. station_m: the way to the next pumps. warning: a line that stays up, or "".
func set_fuel(level: float, low: bool, station_m: float, warning: String) -> void:
	(_fuel["row"] as Control).visible = true
	_station.visible = is_finite(station_m)
	_warn_box.visible = warning != ""
	var bar: DashMeter = _fuel["bar"]
	bar.value = level
	bar.fill = UIKit.CORAL if low else UIKit.BONE
	_text(_fuel["n"], ("%d!" if low else "%d") % ceili(level * 100.0))
	_text(_station, "Fuel station %s" % Fuel.way(station_m) if is_finite(station_m) else "")
	_text(_warn, warning)
	_warn.modulate = UIKit.CORAL if low else UIKit.BONE


func set_weapon(weapon: String) -> void:
	_text(_weapon, "Bare hands" if weapon == "" else "Holding a %s" % weapon)


## gap_m is positive when the rival is ahead. An empty name hides the box.
func set_rival(rival: String, health: float, gap_m: float, grudge: float) -> void:
	_rival_box.visible = rival != ""
	if rival == "":
		return
	_text(_rival_name, rival)
	var d := roundi(absf(gap_m))
	_text(_rival_gap, "alongside" if d < 3 else "%d m %s" % [d, "ahead" if gap_m > 0.0 else "behind"])
	_rival_bar.value = health / 100.0
	_rival_bar.fill = UIKit.CORAL if health < 30.0 else UIKit.BONE
	_grudge.level = grudge
	_text(_grudge_text, "No grudge" if grudge < 0.02 else ("Remembers you" if grudge < 0.5 \
			else ("Holds a grudge" if grudge < 0.8 else "Wants you off the road")))


## gap_m: distance to the nearest patrol, positive when it is ahead, INF for none. bust: 0..1.
func set_police(gap_m: float, bust: float) -> void:
	_law_box.visible = is_finite(gap_m) and absf(gap_m) < POLICE_RANGE or bust > 0.0
	if not _law_box.visible:
		return
	_text(_law, "Police" if not is_finite(gap_m) else "Police %d m %s" % [roundi(absf(gap_m)), "ahead" if gap_m > 0.0 else "behind"])
	_text(_bust_text, "Being arrested. Get moving!" if bust > 0.0 else "Do not stop near them.")
	_bust.value = bust


## Pass 3, 2, 1, then 0 for "Go". Go hides itself.
func set_countdown(n: int) -> void:
	_count_plate.visible = true
	_text(_count, str(n) if n > 0 else "Go")
	_go_left = 0.9 if n <= 0 else 0.0


func hide_countdown() -> void:
	_count_plate.visible = false
	_go_left = 0.0


## One short line under the road strip. A new message replaces the old one, but money just earned stays
## readable for a moment. money: prize money, shown large in yellow after the text.
func message(text: String, seconds: float = 2.5, money: int = 0) -> void:
	if _money_hold > 0.0 and money < _money_shown and seconds < 3.0:
		return
	_money_hold = 1.2 if money > 0 else 0.0
	_money_shown = money
	_money.visible = money > 0
	_text(_money, "+" + UIKit.money(money))
	_text(_message, text)
	_message_box.visible = text != ""
	_message_left = seconds


## A rival's blow at the player is on its way. side: -1 he is on the left, 1 on the right. seconds: until his
## swing can no longer hit. can_grab: a punch now would take his weapon.
func show_threat(side: int, attacker: Object, windup: float, seconds: float, can_grab: bool) -> void:
	_threats[0 if side < 0 else 1].start(attacker, windup, seconds, can_grab)


func _text(l: Label, t: String) -> void:
	if l.text != t:
		l.text = t


# --- Reading a race --------------------------------------------------------------------------

func bind(p_race: Object) -> void:
	race = p_race
	_counting = false
	if bool(race.get("roaming")):
		for c: Control in [_place, _of, _time, _strip, _togo]:
			c.visible = false
	hide_countdown()
	message("")


func _process(delta: float) -> void:
	if not get_tree().paused:
		_money_hold -= delta
		for m in _threats:
			m.tick(delta)
		if _message_left > 0.0:
			_message_left -= delta
			if _message_left <= 0.0:
				_message_box.visible = false
		if _go_left > 0.0:
			_go_left -= delta
			if _go_left <= 0.0:
				_count_plate.visible = false
	if race != null and is_instance_valid(race):
		_read_race()


func _read_race() -> void:
	var player: Variant = race.get("player")
	if player == null or not is_instance_valid(player):
		return
	var bikes: Array = race.get("bikes") if race.get("bikes") is Array else []
	var track: Variant = race.get("track")
	var length := float(_num(track, "length", 5000.0))
	var my_s := float(_num(player, "s", 0.0))
	if race.has_method("place_of"):
		set_place(int(race.call("place_of", player)), bikes.size())
	set_time(float(_num(race, "time", 0.0)))
	var gear := 0 if player.has_method("rider_is_off") and player.rider_is_off() else int(_num(player, "gear", 1))
	if gear > 0 and player is BikeBase and (player as BikeBase).chassis().belt:
		gear = -1
	set_speed(float(_num(player, "speed", 0.0)), gear, float(_num(player, "rpm01", 0.0)))
	set_health(float(_num(player, "health", 100.0)), float(_num(player, "bike_health", 100.0)))
	set_weapon(String(player.get("weapon")) if player.get("weapon") != null else "")
	var fuel: Variant = race.get("fuel")
	if fuel is Fuel:
		var f := fuel as Fuel
		set_fuel(f.shown, f.is_low(), f.to_next(), f.guide())
		_pump.visible = f.serving
		if f.serving:
			_pump.show_offers(f.offers())
	var others: Array[float] = []
	var near: Object = null
	for b: Variant in bikes:
		if b == null or not is_instance_valid(b) or b == player:
			continue
		var bs := float(_num(b, "s", 0.0))
		others.append(bs / maxf(length, 1.0))
		if near == null or absf(bs - my_s) < absf(float(_num(near, "s", 0.0)) - my_s):
			near = b
	set_course(my_s, length, others)
	var gap := float(_num(near, "s", 0.0)) - my_s if near else INF
	if near and absf(gap) <= RIVAL_RANGE:
		var who := String(near.get("rider_name"))
		set_rival(who, float(_num(near, "health", 100.0)), gap, float(_num(near, "grudge", Save.grudge(who))))
	else:
		set_rival("", 0.0, 0.0, 0.0)
	# Optional extras: the race may publish these.
	var law: Variant = race.get("police_gap")
	var bust: Variant = race.get("bust_progress")
	if law != null or bust != null:
		set_police(float(law) if law != null else INF, float(bust) if bust != null else 0.0)
	var left: Variant = race.get("countdown")
	if left != null:
		if race.get("phase") == "countdown":
			_counting = true
			set_countdown(maxi(1, ceili(float(left))))
		elif _counting:
			_counting = false
			set_countdown(0)


func _num(from: Variant, key: String, fallback: float) -> float:
	if from is Object and is_instance_valid(from):
		var v: Variant = (from as Object).get(key)
		if v is float or v is int:
			return float(v)
	return fallback
