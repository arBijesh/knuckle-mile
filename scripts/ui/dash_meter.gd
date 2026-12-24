class_name DashMeter
extends Control
## A meter made of road-paint dashes. Filled dashes are full height and empty ones are thin, so the
## level reads by shape as well as colour. An optional marker shows a second value to compare with.

var value := 1.0: set = set_value
var marker := -1.0: set = set_marker
var dashes := 10
var fill := UIKit.BONE: set = set_fill


static func make(count: int, min_size: Vector2, color: Color = UIKit.BONE) -> DashMeter:
	var m := DashMeter.new()
	m.dashes = count
	m.custom_minimum_size = min_size
	m.fill = color
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return m


func set_value(v: float) -> void:
	v = clampf(v, 0.0, 1.0)
	if not is_equal_approx(v, value):
		value = v
		queue_redraw()


func set_marker(v: float) -> void:
	marker = v
	queue_redraw()


func set_fill(c: Color) -> void:
	if c != fill:
		fill = c
		queue_redraw()


func _draw() -> void:
	var gap := maxf(3.0, size.x * 0.008)
	var w := (size.x - gap * (dashes - 1)) / dashes
	for i in dashes:
		var x := i * (w + gap)
		draw_rect(Rect2(x, size.y * 0.36, w, size.y * 0.28), UIKit.LINE)
		var part := clampf(value * dashes - i, 0.0, 1.0)
		if part > 0.02:
			draw_rect(Rect2(x, 0, w * part, size.y), fill)
	if marker >= 0.0:
		var mx := clampf(marker, 0.0, 1.0) * size.x
		draw_line(Vector2(mx, -7), Vector2(mx, size.y + 7), UIKit.PANEL, 10.0)
		draw_line(Vector2(mx, -7), Vector2(mx, size.y + 7), UIKit.PAINT, 4.0)
