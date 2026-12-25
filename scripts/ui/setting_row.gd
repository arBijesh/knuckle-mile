class_name SettingRow
extends Control
## One option. Left and right change it, Enter steps to the next choice. Works with a mouse too.

signal changed(value: Variant)

var title := ""
var hint := ""
var values: Array = []
var names: Array = []
var index := 0
var is_level := false
var notes: Dictionary = {}      ## value -> short caution shown under the title


## A 0..1 level in tenths, from low to 1.0.
static func level(p_title: String, value: float, p_hint: String, low: float = 0.0, step: float = 0.1) -> SettingRow:
	var r := SettingRow.new()
	r.title = p_title
	r.hint = p_hint
	r.is_level = true
	var v := low
	while v < 1.001:
		r.values.append(snappedf(v, 0.01))
		r.names.append("%d%%" % roundi(v * 100.0))
		v += step
	var best := INF
	for i in r.values.size():
		if absf(float(r.values[i]) - value) < best:
			best = absf(float(r.values[i]) - value)
			r.index = i
	return r


static func choice(p_title: String, p_values: Array, p_names: Array, value: Variant, p_hint: String) -> SettingRow:
	var r := SettingRow.new()
	r.title = p_title
	r.hint = p_hint
	r.values = p_values
	r.names = p_names
	r.index = maxi(0, p_values.find(value))
	return r


func _init() -> void:
	focus_mode = Control.FOCUS_ALL
	custom_minimum_size = Vector2(500, 72)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mouse_entered.connect(grab_focus)
	focus_entered.connect(func() -> void: queue_redraw(); UIKit.sound(self, "ui_move"))
	focus_exited.connect(queue_redraw)


func _gui_input(e: InputEvent) -> void:
	if e is InputEventJoypadMotion:       # a stick reports many times on its way over: one step a push
		for a: String in ["ui_left", "ui_right"]:
			if e.is_action(a) and Input.is_action_just_pressed(a):
				_step(-1 if a == "ui_left" else 1, false)
				accept_event()
		return
	if e.is_action_pressed("ui_left", true):
		_step(-1, false)
	elif e.is_action_pressed("ui_right", true):
		_step(1, false)
	elif e.is_action_pressed("ui_accept"):
		_step(1, true)
	elif e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		_step(-1 if e.position.x < size.x - 135.0 else 1, not is_level)
	else:
		return
	accept_event()


func _step(by: int, wrap: bool) -> void:
	var next := wrapi(index + by, 0, values.size()) if wrap else clampi(index + by, 0, values.size() - 1)
	if next != index:
		index = next
		queue_redraw()
		changed.emit(values[index])
		UIKit.sound(self, "ui_move")


func _draw() -> void:
	var on := has_focus()
	var f := UIKit.font("body")
	var mid := size.y * 0.5
	var base := mid + (f.get_ascent(25) - f.get_descent(25)) * 0.5
	if on:
		draw_rect(Rect2(Vector2.ZERO, size), UIKit.PANEL_HI)
		draw_rect(Rect2(0, 0, 6, size.y), UIKit.PAINT)
	var note := String(notes.get(values[index], ""))
	if note != "":
		draw_string(f, Vector2(20, size.y - 9), note, HORIZONTAL_ALIGNMENT_LEFT, size.x - 30, 20, UIKit.PAINT)
		base -= 13.0
		mid -= 13.0
	draw_string(f, Vector2(20, base), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 25, UIKit.BONE)
	var box := Rect2(size.x - 250, 0, 230, size.y)
	var c := UIKit.PAINT if on else UIKit.MUTED
	if index > 0:
		draw_colored_polygon(PackedVector2Array([Vector2(box.position.x, mid), Vector2(box.position.x + 11, mid - 9),
			Vector2(box.position.x + 11, mid + 9)]), c)
	if index < values.size() - 1:
		draw_colored_polygon(PackedVector2Array([Vector2(box.end.x, mid), Vector2(box.end.x - 11, mid - 9),
			Vector2(box.end.x - 11, mid + 9)]), c)
	var text := String(names[index])
	var lift := 7.0 if is_level else 0.0
	draw_string(f, Vector2(box.position.x + 20, base - lift), text, HORIZONTAL_ALIGNMENT_CENTER, box.size.x - 40, 25,
		UIKit.BONE)
	if is_level:
		var bar := Rect2(box.position.x + 34, size.y - 13, box.size.x - 68, 4)
		draw_rect(bar, UIKit.LINE)
		draw_rect(Rect2(bar.position, Vector2(bar.size.x * float(values[index]), 4)), UIKit.PAINT)
