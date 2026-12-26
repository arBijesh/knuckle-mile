class_name RoadBoards
extends RoadPart
## Everything with words or arrows on it beside and over the road: bend signs, billboards, the start and finish board and
## the overhead boards. The words are in scripts/data/road_words.gd; shop signs of the city are in town.gd.

const LINE_WIDE := 9.6 ## start and finish board
const OVERHEAD_X := 2.6 * RoadTrack.KEEP ## middle of an overhead board, over the lanes that go with the race


## The bend sign, for Scenery._variants(). False for any other kind.
func shape(sh: RoadShape, kind: String) -> bool:
	match kind:
		"chevron", "chevron_left":
			_chevron(sh, -1.0 if kind == "chevron_left" else 1.0)
		_:
			return false
	return true


func _chevron(sh: RoadShape, flip: float) -> void:
	sh.box(Vector3(0, 0.75, -0.05), Vector3(0.07, 1.6, 0.07), Color(0.50, 0.50, 0.49), 0.0, 0.6)
	sh.box(Vector3(0, 1.35, 0), Vector3(0.75, 0.75, 0.03), Color(0.09, 0.09, 0.09))
	for sg: float in [1.0, -1.0]:
		var q: Array[Vector3] = [Vector3(0.05, 1.35, 0.02), Vector3(0.29, 1.35, 0.02), Vector3(0.02, 1.35 + sg * 0.33, 0.02), Vector3(-0.22, 1.35 + sg * 0.33, 0.02)]
		for j: int in 4:
			q[j].x *= flip
		if sg * flip < 0.0:
			q.reverse()
		sh.quad(q[0], q[1], q[2], q[3], Color(0.88, 0.67, 0.16), 0.15)


## Chevron boards on the outside of bends.
func _bend_signs() -> void:
	var s: float = 100.0
	while s < _track.length + 300.0:
		var k: float = _track.curvature(s)
		if absf(k) > 1.0 / 190.0 and not _near_crossing(s, 14.0):
			var sg: float = -signf(k)
			var x: float = sg * (_edge + 1.1)
			_put("chevron" if k > 0.0 else "chevron_left", s, _stand(s, x, sg * -0.35), Color.WHITE, 420.0)
			_track.add_obstacle(s, x, 0.1, "chevron", true)
			_tag_last(s, x)
			s += 16.0
		else:
			s += 4.0


func _billboards() -> void:
	var n: int = int(_track.length * float(_venue["billboards_per_km"]) / 1000.0)
	var night: bool = bool(_venue["night"])
	var gorge: bool = String(_venue["terrain"]) == "gorge"
	var first: int = _rng.randi_range(0, RoadWords.ADS.size() - 1)
	for i: int in n:
		var s: float = lerpf(170.0, _track.length - 120.0, (i + _rng.randf_range(0.25, 0.75)) / n)
		var sg: float = 1.0 if i % 2 == 0 else -1.0
		var tries: int = 0
		while tries < 12 and ((gorge and not _track.is_drop(s, int(sg))) or _near_crossing(s, 16.0)):
			sg = -sg
			s += 9.0
			tries += 1
		var ad: Array = RoadWords.ADS[(first + i) % RoadWords.ADS.size()]
		var x: float = sg * (_edge + (2.0 if night else (4.2 if gorge else 6.5)))
		var sh := RoadShape.new()
		var bg: Color = ad[2]
		var ink: Color = ad[3]
		var frame := Color(0.36, 0.34, 0.32)
		var glow: float = 0.3 if night else 0.0
		var base: float = 5.4 if night else (3.6 if gorge else 2.6)
		for px: float in ([0.0] if night else [-2.6, 0.0, 2.6]):
			sh.box(Vector3(px, base * 0.5 - 0.5, -0.2), Vector3(0.22, base + 7.0, 0.22), frame)
		sh.box(Vector3(0, base + 1.55, 0), Vector3(7.3, 3.3, 0.14), frame)
		sh.box(Vector3(0, base + 1.55, 0.08), Vector3(7.0, 3.0, 0.04), bg, glow)
		sh.box(Vector3(0, base + 0.42, 0.105), Vector3(6.7, 0.07, 0.01), ink, glow)
		sh.box(Vector3(0, base - 0.18, 0.45), Vector3(7.2, 0.05, 0.6), frame)
		if night:
			for px: float in [-2.2, 0.0, 2.2]:
				sh.beam(Vector3(px, base - 0.15, 0.2), Vector3(px, base - 0.05, 1.0), 0.05, frame)
				sh.box(Vector3(px, base, 1.0), Vector3(0.45, 0.12, 0.16), Color(1.0, 0.94, 0.80), 3.0)
		var mi: MeshInstance3D = _single(sh.mesh(_prop_mat), _stand(s, x, -sg * 0.28), Scenery.FAR)
		_label(mi, String(ad[0]), Vector3(0, base + 1.95, 0.12), 1.05, 6.4, ink.darkened(0.25) if night else ink, 500.0)
		_label(mi, String(ad[1]), Vector3(0, base + 0.88, 0.12), 0.46, 6.2, ink.darkened(0.25) if night else ink, 260.0)
		_track.add_obstacle(s, x, 0.4, "billboard", false)


## Board of the start (finish false) and finish frame; RoadHardware._gantry() builds the frame round it.
func _line_panel(sh: RoadShape, finish: bool) -> void:
	var lit: float = 0.4 if bool(_venue["night"]) else 0.0
	sh.box(Vector3(0, 6.9, 0.48), Vector3(LINE_WIDE, 1.9, 0.08), Color(0.13, 0.13, 0.14), lit)
	if finish:
		for r: int in 2:
			for i: int in 24:
				if (i + r) % 2 == 0:
					for y: float in [7.65, 6.05]:
						sh.box(Vector3(-LINE_WIDE * 0.5 + (i + 0.5) * LINE_WIDE / 24.0, y + r * 0.2 - 0.1, 0.53), Vector3(LINE_WIDE / 24.0, 0.2, 0.02), Color(0.86, 0.85, 0.82), lit)
	else:
		for y: float in [7.70, 6.10]:
			sh.box(Vector3(0, y, 0.53), Vector3(LINE_WIDE, 0.10, 0.02), Color(0.72, 0.44, 0.20), lit)


## race.gd finds the finish board by its Label3D when the road is ridden freely.
func _line_text(mi: MeshInstance3D, finish: bool) -> void:
	_label(mi, RoadWords.FINISH if finish else RoadWords.START, Vector3(0, 6.88, 0.56), 1.05, LINE_WIDE - 1.0, Color(0.90, 0.88, 0.82), 700.0)


func _overhead_panel(sh: RoadShape) -> void:
	sh.box(Vector3(OVERHEAD_X, 6.95, 0.2), Vector3(5.4, 1.9, 0.06), Color(0.72, 0.72, 0.70))
	sh.box(Vector3(OVERHEAD_X, 6.95, 0.235), Vector3(5.2, 1.7, 0.02), Color(0.20, 0.31, 0.38))


func _overhead_text(mi: MeshInstance3D, i: int) -> void:
	var names: Array = RoadWords.OVERHEAD[_venue["id"]]
	_label(mi, String(names[i % names.size()]), Vector3(OVERHEAD_X, 6.95, 0.26), 0.62, 4.6, Color(0.88, 0.89, 0.88), 450.0)


func _label(parent: Node3D, text: String, pos: Vector3, height: float, max_w: float, ink: Color, reach: float) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font = _font
	l.font_size = 128
	l.outline_size = 0
	var w: float = _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 128).x
	l.pixel_size = minf(height / 128.0, max_w / maxf(w, 1.0))
	l.modulate = ink
	l.shaded = not bool(_venue["night"])
	l.double_sided = false
	l.alpha_cut = Label3D.ALPHA_CUT_OPAQUE_PREPASS
	l.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	l.position = pos
	l.visibility_range_end = reach
	l.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(l)
	return l
