class_name GrudgeIcon
extends Control
## Four knuckles seen head on. One to four are filled as the rival's grudge grows.

var level := 0.0: set = set_level


func _init() -> void:
	custom_minimum_size = Vector2(58, 30)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func set_level(v: float) -> void:
	if ceili(v * 4.0) != ceili(level * 4.0):
		level = v
		queue_redraw()


func _draw() -> void:
	var n := ceili(level * 4.0 - 0.01)
	var w := size.x / 4.0
	for i in 4:
		var y: float = [3.0, 0.0, 1.0, 5.0][i]
		var s := StyleBoxFlat.new()
		s.bg_color = UIKit.CORAL if i < n else Color.TRANSPARENT
		s.border_color = UIKit.CORAL if i < n else UIKit.MUTED
		s.set_border_width_all(2)
		s.corner_radius_top_left = 6
		s.corner_radius_top_right = 6
		s.corner_radius_bottom_left = 2
		s.corner_radius_bottom_right = 2
		draw_style_box(s, Rect2(i * w + 1, y, w - 2, size.y - 6))
