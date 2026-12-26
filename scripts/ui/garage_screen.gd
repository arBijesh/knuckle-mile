class_name GarageScreen
extends UIScreen

const STATS: Array[Array] = [
	["top_speed", "Top speed", "%d km/h", 3.6], ["accel", "Acceleration", "%.1f", 1.0],
	["brake", "Braking", "%.1f", 1.0], ["handling", "Handling", "%d%%", 100.0],
	["toughness", "Toughness", "%d%%", 100.0],
]
var _rows: Dictionary = {}
var _stage: StudioStage
var _title: Label
var _blurb: Label
var _facts: Label
var _legend: Label
var _bars: Array[Dictionary] = []
var _selected := ""


func build() -> void:
	frame("Garage", UIKit.NIGHT, true)
	var cols := UIKit.hbox(36)
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var list := UIKit.vbox(8)
	list.custom_minimum_size.x = 560
	for b: Dictionary in Bikes.CATALOGUE:
		var id := String(b["id"])
		var row := RoadButton.make(Bikes.words(id, "name"), _choose.bind(id), "", 27)
		row.custom_minimum_size = Vector2(560, 58)      # twelve rows fill the page; test_names checks that they fit
		row.focus_entered.connect(_show.bind(id))
		_rows[id] = row
		list.add_child(row)
	cols.add_child(list)
	var right := UIKit.vbox(20)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_stage = StudioStage.new()
	_stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_stage.distance = 4.6
	_stage.custom_minimum_size.y = 340
	right.add_child(_stage)
	var sheet := UIKit.hbox(48)
	var words := UIKit.vbox(10)
	words.custom_minimum_size.x = 440
	_title = UIKit.label("", 34, UIKit.BONE, "display")
	_blurb = UIKit.wrapped("", 25, UIKit.MUTED)
	_facts = UIKit.wrapped("", 25)
	for c: Control in [_title, _blurb, _facts]:
		words.add_child(c)
	sheet.add_child(words)
	var stats := UIKit.vbox(12)
	stats.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for s in STATS:
		var line := UIKit.hbox(18)
		var l := UIKit.label(s[1], 24, UIKit.MUTED)
		l.custom_minimum_size.x = 150
		var bar := DashMeter.make(12, Vector2(180, 18))
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var v := UIKit.label("", 24)
		v.custom_minimum_size.x = 210
		v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		for c: Control in [l, bar, v]:
			line.add_child(c)
		stats.add_child(line)
		_bars.append({"bar": bar, "value": v})
	_legend = UIKit.label("", 22, UIKit.MUTED)
	stats.add_child(_legend)
	sheet.add_child(stats)
	right.add_child(sheet)
	cols.add_child(right)
	body.add_child(cols)
	UIKit.chain(_rows.values())
	footer(true)
	_refresh()
	first_focus = _rows[Save.current_bike]
	_stage.ready.connect(func() -> void: _show(Save.current_bike))


func _refresh() -> void:
	for id: String in _rows:
		var note := UIKit.money(Bikes.price(id))
		if id == Save.current_bike:
			note = "Riding"
		elif Save.owns(id):
			note = "Owned"
		(_rows[id] as RoadButton).note = note


func _show(id: String) -> void:
	_selected = id
	_stage.show_bike(id)
	var b := Bikes.by_id(id)
	var mine := Save.bike()
	_title.text = b["name"]
	_blurb.text = b["blurb"]
	var engine := String(b.get("layout", "Four cylinders" if b["engine"] == "four" else "Twin"))
	var deal := ""
	if id == Save.current_bike:
		deal = "You are riding this one."
	elif Save.owns(id):
		deal = "In your garage. Sells for %s." % UIKit.money(Bikes.resale(id))
	else:
		var cost := Save.buy_cost(id, true)
		deal = ("%s after trading in your bike." % UIKit.money(cost)) if cost >= 0 \
				else "Trade in your bike and take %s back." % UIKit.money(-cost)
	_facts.text = "%s, %d kg.\n%s" % [engine, int(b["mass"]), deal]
	for i in STATS.size():
		var s := STATS[i]
		var r := Bikes.stat_range(s[0])
		var mult := float(s[3])
		var v := float(b[s[0]]) * mult
		var delta := v - float(mine[s[0]]) * mult
		var bar: DashMeter = _bars[i]["bar"]
		# Bars start at 15% so the lowest bike in the shop still shows something.
		bar.value = 0.15 + 0.85 * inverse_lerp(r.x, r.y, float(b[s[0]]))
		bar.marker = -1.0 if id == Save.current_bike else 0.15 + 0.85 * inverse_lerp(r.x, r.y, float(mine[s[0]]))
		var text: String = String(s[2]) % (roundi(v) if "%d" in String(s[2]) else v)
		var small := 0.05 if "%.1f" in String(s[2]) else 0.5
		if id != Save.current_bike and absf(delta) >= small:
			text += "  (%s)" % (("%+.1f" % delta) if "%.1f" in String(s[2]) else "%+d" % roundi(delta))
		var out: Label = _bars[i]["value"]
		out.text = text
	_legend.text = "" if id == Save.current_bike else "Upright mark and (+/-) compare with your current bike."


func _choose(id: String) -> void:
	var name_text := String(Bikes.by_id(id)["name"])
	if id == Save.current_bike:
		ui.toast("You are already riding the %s." % name_text)
		return
	if Save.owns(id):
		ui.ask(name_text, "Ride it, or sell it for %s?" % UIKit.money(Bikes.resale(id)), [
			["Ride this bike", _done.bind(Save.ride.bind(id), "Now riding the %s." % name_text)],
			["Sell for %s" % UIKit.money(Bikes.resale(id)), _done.bind(Save.sell.bind(id), "%s sold." % name_text)],
			["Cancel", Callable()]])
		return
	var trade := Save.buy_cost(id, true)
	var options: Array = []
	if Save.can_buy(id, true):
		options.append(["Trade in and pay %s" % UIKit.money(trade) if trade >= 0 \
				else "Trade in and get %s" % UIKit.money(-trade),
			_done.bind(Save.buy.bind(id, true), "The %s is yours." % name_text)])
	if Save.can_buy(id):
		options.append(["Keep both and pay %s" % UIKit.money(Bikes.price(id)),
			_done.bind(Save.buy.bind(id, false), "The %s is yours." % name_text)])
	if options.is_empty():
		ui.toast("You need %s more, even with a trade-in." % UIKit.money(trade - Save.cash))
		UIKit.sound(self, "ui_error")
		return
	options.append(["Cancel", Callable()])
	ui.ask("Buy the %s?" % name_text, "Your %s is worth %s in part exchange. You have %s." % [
		Save.bike()["name"], UIKit.money(Bikes.resale(Save.current_bike)), UIKit.money(Save.cash)], options)


func _done(action: Callable, message: String) -> void:
	if action.call():
		UIKit.sound(self, "ui_cash")
		ui.toast(message)
	_refresh()
	_show(_selected)


func back() -> void:
	ui.back_from_garage()
