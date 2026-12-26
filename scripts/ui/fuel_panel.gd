class_name FuelPanel
extends PanelContainer
## The small board at the pumps in free roam: three things to buy, each on one of the buttons for blows.

const KEYS: Array[String] = ["J", "K", "L"]
const PADS: Array[String] = ["X", "A", "B"]

var _caps: Array[Label] = []
var _names: Array[Label] = []
var _notes: Array[Label] = []
var _costs: Array[Label] = []
var _cash: Label


func _init() -> void:
	add_theme_stylebox_override("panel", UIKit.box(Color(UIKit.NIGHT, 0.86), 26))
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	anchor_left = 1.0
	anchor_right = 1.0
	anchor_top = 0.46
	anchor_bottom = 0.46
	offset_left = -48.0
	offset_right = -48.0
	grow_horizontal = Control.GROW_DIRECTION_BEGIN
	grow_vertical = Control.GROW_DIRECTION_BOTH
	var all := UIKit.vbox(16)
	var head := UIKit.hbox(24)
	head.add_child(UIKit.label("மின்மினி", 34, UIKit.BONE, "display"))
	head.add_child(UIKit.spacer(0, 0, true))
	_cash = UIKit.label("", 34, UIKit.PAINT, "display")
	head.add_child(_cash)
	all.add_child(head)
	for i in 3:
		var row := UIKit.hbox(18)
		var cap := UIKit.panel(UIKit.PAINT, 4)
		cap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_caps.append(UIKit.label("", 32, UIKit.INK, "display"))
		_caps[i].custom_minimum_size.x = 36
		_caps[i].horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cap.add_child(_caps[i])
		row.add_child(cap)
		var text := UIKit.vbox(0)
		text.custom_minimum_size.x = 300
		_names.append(UIKit.label("", 30))
		_notes.append(UIKit.label("", 23, UIKit.MUTED))
		text.add_child(_names[i])
		text.add_child(_notes[i])
		row.add_child(text)
		_costs.append(UIKit.label("", 30, UIKit.BONE, "display"))
		_costs[i].custom_minimum_size.x = 130
		_costs[i].horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_costs[i].size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(_costs[i])
		all.add_child(row)
	all.add_child(UIKit.label("Ride off when you are done", 23, UIKit.MUTED))
	add_child(all)
	visible = false


func show_offers(offers: Array[Dictionary]) -> void:
	_put(_cash, UIKit.money(Save.cash))
	for i in offers.size():
		var o := offers[i]
		var on: bool = o["on"]
		_put(_caps[i], (PADS if InputSetup.pad >= 0 else KEYS)[i])
		(_caps[i].get_parent() as Control).modulate.a = 1.0 if on else 0.35
		_put(_names[i], o["name"])
		_names[i].modulate.a = 1.0 if on else 0.6
		_put(_notes[i], o["note"])
		_put(_costs[i], "" if not on else ("Free" if o["free"] else UIKit.money(o["cost"])))


func _put(l: Label, t: String) -> void:
	if l.text != t:
		l.text = t
