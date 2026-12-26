class_name VenueCard
extends BaseButton
## One stop on the season road: picture, name and best place.

var venue := ""
var tier := 1
var roam := false              ## free roam: no locks or places


static func make(id: String, p_tier: int) -> VenueCard:
	var c := VenueCard.new()
	c.venue = id
	c.tier = p_tier
	c.focus_mode = Control.FOCUS_ALL
	c.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	c.custom_minimum_size = Vector2(300, 414)
	var art := RoadView.make(id)
	art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	art.offset_left = 8
	art.offset_top = 8
	art.offset_right = -8
	art.offset_bottom = -166
	c.add_child(art)
	c.focus_entered.connect(func() -> void: c.queue_redraw(); UIKit.sound(c, "ui_move"))
	c.focus_exited.connect(c.queue_redraw)
	c.mouse_entered.connect(c.grab_focus)
	c.pressed.connect(func() -> void: UIKit.sound(c, "ui_select"))
	return c


func _draw() -> void:
	var on := has_focus()
	var open := Save.tier_open(tier)
	draw_rect(Rect2(Vector2.ZERO, size), UIKit.PAINT if on else UIKit.PANEL)
	var ink := UIKit.INK if on else UIKit.BONE
	var f := UIKit.font("display")
	var g := UIKit.font("body")
	draw_string(f, Vector2(22, size.y - 116), VenueInfo.title(venue), HORIZONTAL_ALIGNMENT_LEFT, size.x - 40, 34, ink)
	draw_string(g, Vector2(22, size.y - 78), VenueInfo.tamil(venue), HORIZONTAL_ALIGNMENT_LEFT, size.x - 40, 26, ink)
	if roam:
		draw_string(g, Vector2(22, size.y - 34), "%d km, open" % Save.TIER_LENGTH_KM[-1], HORIZONTAL_ALIGNMENT_LEFT, size.x - 40, 24,
			ink if on else UIKit.MUTED)
		return
	var place := Save.place_at(venue, tier)
	var status := "Locked"
	if open:
		status = "%s place, qualified" % UIKit.ordinal(place) if place > 0 else "Not qualified yet"
	draw_string(g, Vector2(54, size.y - 34), status, HORIZONTAL_ALIGNMENT_LEFT, size.x - 70, 24,
		ink if on else UIKit.MUTED)
	# Tick when qualified, empty ring when not, bar when locked.
	var at := Vector2(34, size.y - 42)
	if place > 0:
		draw_polyline(PackedVector2Array([at + Vector2(-11, 0), at + Vector2(-3, 9), at + Vector2(12, -10)]),
			ink if on else UIKit.MINT, 5.0, true)
	elif open:
		draw_arc(at, 9.0, 0, TAU, 32, ink if on else UIKit.MUTED, 3.0, true)
	else:
		draw_rect(Rect2(at - Vector2(11, 3), Vector2(22, 6)), ink if on else UIKit.MUTED)
