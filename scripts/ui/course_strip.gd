class_name CourseStrip
extends Control
## The road from start to finish with everyone on it.

var length_m := 5000.0
var player_at := 0.0           ## 0..1
var others: Array[float] = []  ## 0..1


func _init() -> void:
	custom_minimum_size = Vector2(640, 34)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var y := size.y * 0.62
	var w := size.x - 20.0
	draw_line(Vector2(10, y), Vector2(10 + w, y), Color(0, 0, 0, 0.55), 10.0)
	draw_line(Vector2(10, y), Vector2(10 + w, y), UIKit.BONE, 3.0)
	for km in range(1, int(length_m / 1000.0)):
		var x := 10 + w * km * 1000.0 / length_m
		draw_line(Vector2(x, y - 6), Vector2(x, y + 6), UIKit.BONE, 2.0)
	# Finish: two rows of checks.
	for i in 6:
		draw_rect(Rect2(10 + w - 5 + (i % 2) * 5, y - 15 + i * 5, 5, 5), UIKit.BONE)
		draw_rect(Rect2(10 + w - 5 + ((i + 1) % 2) * 5, y - 15 + i * 5, 5, 5), UIKit.INK)
	for o in others:
		var x := 10 + w * clampf(o, 0.0, 1.0)
		draw_circle(Vector2(x, y), 7.0, UIKit.INK, true, -1.0, true)
		draw_circle(Vector2(x, y), 5.0, UIKit.BONE, true, -1.0, true)
	var px := 10 + w * clampf(player_at, 0.0, 1.0)
	var tri := PackedVector2Array([Vector2(px, y + 1), Vector2(px - 11, y - 19), Vector2(px + 11, y - 19)])
	draw_polyline(PackedVector2Array([tri[0], tri[1], tri[2], tri[0]]), UIKit.INK, 5.0, true)
	draw_colored_polygon(tri, UIKit.PAINT)
