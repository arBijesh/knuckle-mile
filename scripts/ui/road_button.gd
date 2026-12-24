class_name RoadButton
extends BaseButton
## Menu row. Focus is a painted slab with a pointed end, so it reads by shape as well as colour.

var text := "": set = set_text
var note := "": set = set_note
var selected := false: set = set_selected   ## the tab whose contents are showing
var font_size := 34
var _note_size := 24


static func make(p_text: String, on_press: Callable, p_note: String = "", size_px: int = 34) -> RoadButton:
	var b := RoadButton.new()
	b.font_size = size_px
	b.text = p_text
	b.note = p_note
	if on_press.is_valid():
		b.pressed.connect(on_press)
	return b


func _init() -> void:
	focus_mode = Control.FOCUS_ALL
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	mouse_entered.connect(func() -> void: if not disabled: grab_focus())
	focus_entered.connect(func() -> void: queue_redraw(); UIKit.sound(self, "ui_move"))
	focus_exited.connect(queue_redraw)
	pressed.connect(func() -> void: UIKit.sound(self, "ui_select"))


func set_text(v: String) -> void:
	text = v
	update_minimum_size()
	queue_redraw()


func set_note(v: String) -> void:
	note = v
	update_minimum_size()
	queue_redraw()


func set_selected(v: bool) -> void:
	selected = v
	queue_redraw()


func _get_minimum_size() -> Vector2:
	var w := UIKit.font("display").get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x + 76.0
	if note != "":
		w += UIKit.font("body").get_string_size(note, HORIZONTAL_ALIGNMENT_LEFT, -1, _note_size).x + 32.0
	return Vector2(w, font_size + 28.0)


func _draw() -> void:
	var f := UIKit.font("display")
	var on := has_focus()
	var h := size.y
	if on:
		draw_colored_polygon(PackedVector2Array([Vector2.ZERO, Vector2(size.x - h * 0.3, 0),
			Vector2(size.x, h * 0.5), Vector2(size.x - h * 0.3, h), Vector2(0, h)]), UIKit.PAINT)
	else:
		draw_rect(Rect2(0, h * 0.2, 3, h * 0.6), UIKit.LINE)
	if selected:
		draw_rect(Rect2(24, h - 6, size.x - 62, 6), UIKit.INK if on else UIKit.BONE)
	var c := UIKit.INK if on else (UIKit.MUTED if disabled else UIKit.BONE)
	draw_string(f, Vector2(24, _base(f, font_size)), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, c)
	if note != "":
		var g := UIKit.font("body")
		var w := g.get_string_size(note, HORIZONTAL_ALIGNMENT_LEFT, -1, _note_size).x
		draw_string(g, Vector2(size.x - w - 38, _base(g, _note_size)), note, HORIZONTAL_ALIGNMENT_LEFT, -1,
			_note_size, UIKit.INK if on else UIKit.MUTED)


func _base(f: Font, px: int) -> float:
	return size.y * 0.5 + (f.get_ascent(px) - f.get_descent(px)) * 0.5
