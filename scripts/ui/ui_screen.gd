class_name UIScreen
extends Control
## Base for full-screen menus: backdrop, margins, title row, footer hints and focus handling.

var ui: UIRoot
var body: VBoxContainer
var first_focus: Control
var _hints: Label
var _extra_hints: Array = []       ## [[keyboard text, gamepad text], ...]


func build() -> void:
	pass


## Called for the back action. Screens that can go back override this.
func back() -> void:
	pass


## Lays out the frame. heading may be empty for screens that draw their own.
func frame(heading: String, backdrop: Color = UIKit.NIGHT, show_cash: bool = false) -> void:
	UIKit.full(self)
	theme = UIKit.theme()
	var bg := ColorRect.new()
	bg.color = backdrop
	add_child(UIKit.full(bg))
	var m := MarginContainer.new()
	for side: String in ["left", "right"]:
		m.add_theme_constant_override("margin_" + side, 88)
	m.add_theme_constant_override("margin_top", 56)
	m.add_theme_constant_override("margin_bottom", 36)
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(UIKit.full(m))
	body = UIKit.vbox(28)
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.add_child(body)
	if heading != "":
		var row := UIKit.hbox(24)
		row.add_child(UIKit.label(heading, 60, UIKit.BONE, "display"))
		row.add_child(UIKit.spacer(0, 0, true))
		if show_cash:
			row.add_child(cash_label())
		body.add_child(row)


func cash_label() -> Label:
	var l := UIKit.label(UIKit.money(Save.cash), 52, UIKit.PAINT, "display")
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var refresh := func() -> void: l.text = UIKit.money(Save.cash)
	Save.changed.connect(refresh)
	l.tree_exiting.connect(func() -> void: Save.changed.disconnect(refresh))
	return l


## Bottom line of key hints. Each extra is [keyboard text, gamepad text].
func footer(can_go_back: bool, extra: Array = []) -> void:
	_extra_hints = [["Enter  Select", "A  Select"]] + extra
	if can_go_back:
		_extra_hints.append(["Esc  Back", "B  Back"])
	_hints = UIKit.label("", 23, UIKit.MUTED)
	body.add_child(_hints)
	refresh_hints()


func refresh_hints() -> void:
	if _hints:
		var parts: Array[String] = []
		for h: Array in _extra_hints:
			parts.append(h[1] if ui and ui.using_gamepad else h[0])
		_hints.text = "        ".join(parts)


func take_focus() -> void:
	if first_focus and first_focus.is_inside_tree():
		first_focus.grab_focus()
