class_name ResultsScreen
extends UIScreen

var ledger: Dictionary = {}
var standings: Array = []


func build() -> void:
	frame("", UIKit.NIGHT)
	var cols := UIKit.hbox(88)
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var left := UIKit.vbox(16)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 1.1
	left.add_child(UIKit.label("%s, tier %d" % [VenueInfo.title(String(ledger.get("venue", ""))), int(ledger.get("tier", 1))],
		28, UIKit.MUTED))
	left.add_child(UIKit.label(_headline(), 92, UIKit.BONE, "display"))
	left.add_child(UIKit.wrapped(_story(), 29, UIKit.MUTED))
	left.add_child(UIKit.spacer(0, 14))
	_line(left, "Prize money", int(ledger.get("prize", 0)))
	if int(ledger.get("bonus", 0)) > 0:
		_line(left, _bonus_text(), int(ledger["bonus"]))
	if int(ledger.get("fine", 0)) > 0:
		_line(left, "Fine", -int(ledger["fine"]))
	_line(left, "Repairs", -int(ledger.get("repairs", 0)))
	if int(ledger.get("waived", 0)) > 0:
		_line(left, "Written off, you were out of cash", int(ledger["waived"]))
	var rule := ColorRect.new()
	rule.color = UIKit.LINE
	rule.custom_minimum_size.y = 2
	left.add_child(rule)
	_line(left, "Cash now", int(ledger.get("cash_after", Save.cash)), 40)
	left.add_child(UIKit.spacer(0, 0, true))
	var menu := UIKit.vbox(8)
	menu.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	menu.custom_minimum_size.x = 460
	var onward := RoadButton.make("Pick the next race", func() -> void: ui.leave_results("venues"), "", 34)
	var again := RoadButton.make("Race here again", func() -> void: ui.restart.emit(), "", 34)
	first_focus = onward if ledger.get("qualified", false) else again
	menu.add_child(onward)
	menu.add_child(again)
	menu.add_child(RoadButton.make("Garage", func() -> void: ui.leave_results("garage"), "", 34))
	left.add_child(menu)
	cols.add_child(left)
	if not standings.is_empty():
		cols.add_child(_board())
	body.add_child(cols)
	UIKit.chain(menu.get_children())
	footer(false)


func _headline() -> String:
	if ledger.get("busted", false):
		return "Busted"
	if ledger.get("wrecked", false):
		return "Wrecked"
	return "%s place" % UIKit.ordinal(int(ledger.get("place", 8)))


func _story() -> String:
	if ledger.get("champion", false):
		return "That was the last one. All three tiers, all five roads. The Five Lands Run is yours."
	if int(ledger.get("tier_opened", 0)) > 0:
		return "Qualified everywhere. Tier %d is open: longer roads, faster riders, more police." % int(ledger["tier_opened"])
	if ledger.get("busted", false):
		return "The police got to you first. No prize, and the fine comes out of your pocket."
	if ledger.get("wrecked", false):
		return "The bike gave out before the finish. It will be fixed by the next race."
	var text := "Time %s. " % UIKit.clock(float(ledger.get("time", 0.0)))
	if ledger.get("qualified", false):
		return text + ("Qualified, and your best here so far." if ledger.get("best_place", false) else "Qualified.")
	return text + "Only the top 4 qualify. You still get a little for turning up."


## "2 takedowns, 1 close pass"
func _bonus_text() -> String:
	var parts: PackedStringArray = []
	for k: Array in [["takedowns", "takedown", "takedowns"], ["passes", "close pass", "close passes"]]:
		var n := int(ledger.get(k[0], 0))
		if n > 0:
			parts.append("%d %s" % [n, k[1 if n == 1 else 2]])
	return ", ".join(parts)


func _line(parent: Control, what: String, amount: int, px: int = 30) -> void:
	var row := UIKit.hbox(24)
	var role := "display" if px > 30 else "body"
	row.add_child(UIKit.label(what, px, UIKit.BONE, role))
	row.add_child(UIKit.spacer(0, 0, true))
	row.add_child(UIKit.label(UIKit.money(amount), px, UIKit.PAINT if px > 30 else UIKit.BONE, role))
	parent.add_child(row)


## standings entries: {name, time, is_player, note}. note replaces the time, e.g. "Wrecked".
func _board() -> Control:
	var p := UIKit.panel(UIKit.PANEL, 32)
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var v := UIKit.vbox(8)
	p.add_child(v)
	v.add_child(UIKit.label("Finishing order", 34, UIKit.BONE, "display"))
	for i in standings.size():
		var s: Dictionary = standings[i]
		var me := bool(s.get("is_player", false))
		var cell := PanelContainer.new()
		var st := UIKit.box(UIKit.BONE if me else Color.TRANSPARENT, 14)
		cell.add_theme_stylebox_override("panel", st)
		var row := UIKit.hbox(20)
		var ink := UIKit.INK if me else UIKit.BONE
		var n := UIKit.label(str(i + 1), 28, ink, "display")
		n.custom_minimum_size.x = 40
		row.add_child(n)
		row.add_child(UIKit.label("You" if me else String(s.get("name", "Unknown")), 28, ink))
		row.add_child(UIKit.spacer(0, 0, true))
		var note := String(s.get("note", ""))
		row.add_child(UIKit.label(note if note != "" else UIKit.clock(float(s.get("time", 0.0))), 27,
			UIKit.INK if me else UIKit.MUTED))
		cell.add_child(row)
		v.add_child(cell)
		if i == 3 and standings.size() > 4:
			var cut := UIKit.hbox(16)
			cut.add_child(UIKit.label("Top 4 qualify", 22, UIKit.MUTED))
			var line := ColorRect.new()
			line.color = UIKit.LINE
			line.custom_minimum_size.y = 2
			line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			line.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			cut.add_child(line)
			v.add_child(cut)
	return p


func back() -> void:
	pass
