class_name UIDialog
extends UIScreen
## A question with a short list of answers. Each option is [text, Callable]; an empty Callable cancels.

var question := ""
var detail := ""
var options: Array = []
var _return_to: Control


func build() -> void:
	UIKit.full(self)
	theme = UIKit.theme()
	mouse_filter = Control.MOUSE_FILTER_STOP
	_return_to = ui.get_viewport().gui_get_focus_owner()
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.66)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(UIKit.full(shade))
	var centre := CenterContainer.new()
	add_child(UIKit.full(centre))
	var p := UIKit.panel(UIKit.PANEL, 44)
	p.custom_minimum_size.x = 760
	centre.add_child(p)
	var v := UIKit.vbox(16)
	p.add_child(v)
	var q := UIKit.wrapped(question, 40)
	q.add_theme_font_override("font", UIKit.font("display"))
	v.add_child(q)
	v.add_child(UIKit.wrapped(detail, 27, UIKit.MUTED))
	v.add_child(UIKit.spacer(0, 8))
	var made: Array[RoadButton] = []
	for o: Array in options:
		var b := RoadButton.make(o[0], _answer.bind(o[1]), "", 32)
		made.append(b)
		v.add_child(b)
	# Keep focus inside the dialog.
	UIKit.chain(made)
	for i in made.size():
		made[i].focus_neighbor_left = NodePath(".")
		made[i].focus_neighbor_right = NodePath(".")
		made[i].focus_next = made[i].focus_neighbor_bottom
		made[i].focus_previous = made[i].focus_neighbor_top
	first_focus = made[0]


func _answer(action: Callable) -> void:
	ui.drop_dialog()
	if is_instance_valid(_return_to) and _return_to.is_inside_tree():
		_return_to.grab_focus()
	if action.is_valid():
		action.call()


func back() -> void:
	_answer(Callable())
