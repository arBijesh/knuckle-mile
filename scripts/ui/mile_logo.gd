class_name MileLogo
extends Control
## The Knuckle Mile mark: the word KNUCKLE over four mile-marker plates, one letter to a knuckle.
## The plates sit on an arc the way the knuckles of a closed fist do.

var letter := 132.0


static func make(plate: float) -> MileLogo:
	var l := MileLogo.new()
	l.letter = plate
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.custom_minimum_size = Vector2(plate * 4.42, plate * 2.62)
	return l


func _draw() -> void:
	var f := UIKit.font("display")
	var full_w := letter * 4.42
	var word := "KNUCKLE"
	var px := 10
	while f.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, px + 2).x < full_w \
			and f.get_ascent(px + 2) < letter * 1.56:
		px += 2
	var width := f.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var track := (full_w - width) / (word.length() - 1)
	var x := 0.0
	var base := f.get_ascent(px) * 0.735      # cap height of the heading face
	for ch in word:
		draw_string(f, Vector2(x, base), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, px, UIKit.BONE)
		x += f.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x + track
	var drop: Array[float] = [0.15, 0.0, 0.03, 0.2]
	for i in 4:
		var at := Vector2(i * letter * 1.14, base + letter * (0.15 + drop[i]))
		var plate := Rect2(at, Vector2(letter, letter * 1.1))
		draw_style_box(_plate(UIKit.PAINT if i == 0 else UIKit.BONE), plate)
		draw_circle(at + Vector2(letter * 0.5, letter * 0.11), letter * 0.035, UIKit.NIGHT)
		var ch := "MILE"[i]
		var s := int(letter * 0.86)
		var w := f.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, s).x
		var cy := plate.get_center().y + letter * 0.06 + (f.get_ascent(s) - f.get_descent(s)) * 0.5
		draw_string(f, Vector2(at.x + (letter - w) * 0.5, cy), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, s, UIKit.INK)


func _plate(c: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = c
	s.corner_radius_top_left = int(letter * 0.36)
	s.corner_radius_top_right = int(letter * 0.36)
	s.corner_radius_bottom_left = int(letter * 0.05)
	s.corner_radius_bottom_right = int(letter * 0.05)
	return s
