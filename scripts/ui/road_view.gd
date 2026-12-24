class_name RoadView
extends Control
## A venue's photograph, taken in the game: assets/ui/venues/<id>.webp, .jpg or .png.
## Until one has been captured the frame stays plain.

var venue := "": set = set_venue
var _photo: Texture2D


static func make(id: String) -> RoadView:
	var v := RoadView.new()
	v.clip_contents = true
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.venue = id
	return v


func set_venue(v: String) -> void:
	venue = v
	_photo = VenueInfo.photo(v)
	queue_redraw()


func _draw() -> void:
	if _photo == null:
		draw_rect(Rect2(Vector2.ZERO, size), UIKit.PANEL)
		return
	# Fill the frame and crop the overflow evenly.
	var ts := _photo.get_size()
	var k := maxf(size.x / ts.x, size.y / ts.y)
	draw_texture_rect_region(_photo, Rect2(Vector2.ZERO, size), Rect2((ts - size / k) * 0.5, size / k))
