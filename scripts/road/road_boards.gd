class_name RoadBoards
extends RoadPart
## Everything with words or arrows on it beside and over the road: bend signs, billboards, name boards, small warning and
## wayside boards, the start and finish board. Which board stands where is in scripts/data/road_words.gd, the painted
## pictures come from RoadSigns; shop signs of the city are in town.gd.

const LINE_WIDE := 9.6 ## start and finish board
const OVERHEAD_X := 2.6 * RoadTrack.KEEP ## middle of an overhead board, over the lanes that go with the race
const STEEL := Color(0.43, 0.44, 0.45)
const BACK := Color(0.36, 0.37, 0.37)

var _night: bool = false
var _flood: float = 0.0 ## lamp light on painted boards


func _init(sc: Scenery) -> void:
	super(sc)
	_night = bool(_venue["night"])
	_flood = 0.32 if _night else 0.0


## Frames of the boards that can be knocked over, for Scenery._variants(). False for any other kind; face() adds the picture.
## "chevron", "chevron_left"; "sign_<picture>"; "bend_<number>_<how many>".
func shape(sh: RoadShape, kind: String) -> bool:
	if kind.begins_with("chevron"):
		sh.box(Vector3(0, 0.75, -0.05), Vector3(0.07, 1.6, 0.07), Color(0.50, 0.50, 0.49), 0.0, 0.6)
		sh.box(Vector3(0, 1.35, 0), Vector3(0.75, 0.75, 0.03), BACK)
	elif kind.begins_with("sign_") or kind.begins_with("bend_"):
		var id: String = _picture(kind)
		var size: Vector2 = RoadSigns.size_of(id)
		var y: float = _height(id)
		var wood: bool = id.begins_with("way_")
		var top: float = y + (size.y * 0.5 - 0.08 if size.x > size.y else 0.1)
		for x: float in ([0.0] if size.x < 1.0 and id != "bend" else [-size.x * 0.36, size.x * 0.36]):
			if wood:
				sh.box(Vector3(x, top * 0.5 - 0.15, -0.045), Vector3(0.07, top + 0.3, 0.05), Color(0.38, 0.30, 0.22))
				continue
			for k: int in ceili(top / 0.3): # black and white bands
				var to: float = minf(0.3 * (k + 1), top)
				sh.box(Vector3(x, (0.3 * k + to) * 0.5 - (0.15 if k == 0 else 0.0), -0.045), Vector3(0.07, to - 0.3 * k + (0.3 if k == 0 else 0.0), 0.05),
						Color(0.80, 0.79, 0.75) if k % 2 == 1 else Color(0.10, 0.10, 0.10))
		if size.x > size.y:
			sh.box(Vector3(0, y, 0), Vector3(size.x, size.y, 0.03), BACK)
		else: # a warning triangle over a plate; its free corners stay open
			sh.box(Vector3(0, y - 0.43, 0), Vector3(size.x - 0.06, 0.38, 0.03), BACK)
			sh.tri(Vector3(0.40, y - 0.12, 0.0), Vector3(-0.40, y - 0.12, 0.0), Vector3(0, y + 0.60, 0.0), BACK)
	else:
		return false
	return true


## Adds the painted picture to the mesh of a kind from shape(); any other mesh comes back as it was.
func face(m: ArrayMesh, kind: String) -> ArrayMesh:
	var b := RoadSigns.Batch.new()
	var tint := Color.WHITE
	if kind.begins_with("chevron"):
		b.add("bend_arrow_left" if kind == "chevron_left" else "bend_arrow_right", Transform3D(Basis.IDENTITY, Vector3(0, 1.35, 0.018)), 0.0, tint, _flood)
	elif kind.begins_with("bend_"):
		b.bend(int(kind.get_slice("_", 1)), int(kind.get_slice("_", 2)), Transform3D(Basis.IDENTITY, Vector3(0, _height("bend"), 0.018)))
	elif kind.begins_with("sign_"):
		b.add(_picture(kind), Transform3D(Basis.IDENTITY, Vector3(0, _height(_picture(kind)), 0.018)), 0.0, tint, _flood)
	else:
		return m
	return b.mesh(m)


func _picture(kind: String) -> String:
	return "bend" if kind.begins_with("bend_") else kind.trim_prefix("sign_")


## Middle of a small board above the ground.
func _height(id: String) -> float:
	return 1.25 if id.begins_with("way_") else (1.55 if id == "bend" else 1.95)


## Arrow boards on the outside of bends.
func _bend_signs() -> void:
	var s: float = 100.0
	while s < _track.length + 300.0:
		var k: float = _track.curvature(s)
		if absf(k) > 1.0 / 190.0 and not _near_crossing(s, 14.0):
			var sg: float = -signf(k)
			_small("chevron" if k > 0.0 else "chevron_left", s, sg * (_edge + 1.1), sg * -0.35, 420.0)
			s += 16.0
		else:
			s += 4.0


## One board on its own posts that a bike can knock over.
func _small(kind: String, s: float, x: float, yaw: float, reach: float) -> void:
	_put(kind, s, _stand(s, x, yaw), Color.WHITE, reach)
	_track.add_obstacle(s, x, 0.1, "chevron", true)
	_tag_last(s, x)


func _billboards() -> void:
	var n: int = int(_track.length * float(_venue["billboards_per_km"]) / 1000.0)
	var gorge: bool = String(_venue["terrain"]) == "gorge"
	var first: int = _rng.randi_range(0, RoadWords.ADS.size() - 1)
	for i: int in n:
		var s: float = lerpf(170.0, _track.length - 120.0, (i + _rng.randf_range(0.25, 0.75)) / n)
		var sg: float = 1.0 if i % 2 == 0 else -1.0
		var tries: int = 0
		while tries < 12 and ((gorge and not _track.is_drop(s, int(sg))) or _near_crossing(s, 16.0) or RoadsideStops.on_ground(_track, s, sg * (_edge + 2.0), 4.0) or (_night and _sc._is_taken(s, sg * (_edge + 2.0)))):
			sg = -sg
			s += 9.0
			tries += 1
		var x: float = sg * (_edge + (2.0 if _night else (4.2 if gorge else 6.5)))
		var sh := RoadShape.new()
		var frame := Color(0.36, 0.34, 0.32)
		var base: float = 5.4 if _night else (3.6 if gorge else 2.6)
		for px: float in ([0.0] if _night else [-2.6, 0.0, 2.6]):
			sh.box(Vector3(px, base * 0.5 - 0.5, -0.2), Vector3(0.22, base + 7.0, 0.22), frame)
		sh.box(Vector3(0, base + 1.55, 0), Vector3(7.3, 3.3, 0.14), frame)
		sh.box(Vector3(0, base - 0.18, 0.45), Vector3(7.2, 0.05, 0.6), frame)
		if _night:
			for px: float in [-2.2, 0.0, 2.2]:
				sh.beam(Vector3(px, base - 0.15, 0.2), Vector3(px, base - 0.05, 1.0), 0.05, frame)
				sh.box(Vector3(px, base, 1.0), Vector3(0.45, 0.12, 0.16), Color(1.0, 0.94, 0.80), 3.0)
		_single(_painted(sh, RoadWords.ADS[(first + i) % RoadWords.ADS.size()], Vector3(0, base + 1.55, 0.08), _flood * 1.8), _stand(s, x, -sg * 0.28), Scenery.FAR)
		_track.add_obstacle(s, x, 0.4, "billboard", false)


## A frame and its picture as one mesh.
func _painted(sh: RoadShape, id: String, at: Vector3, flood: float) -> ArrayMesh:
	var b := RoadSigns.Batch.new()
	b.add(id, Transform3D(Basis.IDENTITY, at), 0.0, Color.WHITE, flood)
	return b.mesh(sh.mesh(_prop_mat))


## Board of the start (finish false) and finish frame; RoadHardware._gantry() builds the frame round it.
func _line_panel(sh: RoadShape, _finish: bool) -> void:
	sh.box(Vector3(0, 6.9, 0.48), Vector3(LINE_WIDE + 0.1, 2.0, 0.08), BACK)


## race.gd hides the marked node when the road is ridden freely.
func _line_text(mi: MeshInstance3D, finish: bool) -> void:
	var b := RoadSigns.Batch.new()
	b.add(RoadWords.FINISH if finish else RoadWords.START, Transform3D(Basis.IDENTITY, Vector3(0, 6.9, 0.53)), 0.0, Color.WHITE, _flood * 1.6)
	b.mesh(mi.mesh as ArrayMesh)
	if finish:
		RoadSigns.mark_finish(mi)


func _overhead_panel(sh: RoadShape) -> void:
	sh.box(Vector3(OVERHEAD_X, 6.95, 0.2), Vector3(5.3, 1.8, 0.06), BACK)


func _overhead_text(mi: MeshInstance3D, i: int) -> void:
	var names: Array = RoadWords.BOARDS[_venue["id"]]["over"]
	var b := RoadSigns.Batch.new()
	b.add(names[i % names.size()], Transform3D(Basis.IDENTITY, Vector3(OVERHEAD_X, 6.95, 0.24)), 0.0, Color.WHITE, _flood)
	b.mesh(mi.mesh as ArrayMesh)


## Roads whose structures overhead carry no board get the same names on an arm that reaches over the riders' own lanes.
func _name_boards() -> void:
	if String(_venue["overhead"]) == "sign_gantry":
		return
	var s: float = 260.0
	var i: int = 0
	while s < _track.length - 250.0:
		var tries: int = 0
		while tries < 25 and (_near_crossing(s, 30.0) or absf(_track.curvature(s)) > 0.004 or _big_near(s, 40.0) or RoadsideStops.on_ground(_track, s, RoadTrack.KEEP * (_edge + 1.2), 12.0)):
			s += 12.0
			tries += 1
		var sh := RoadShape.new()
		var x: float = RoadTrack.KEEP * (_edge + 1.2)
		sh.tube(Vector3(x, -1.5, 0), Vector3(x, 7.8, 0), 0.19, 0.14, 12, STEEL, 0.6)
		for y: float in [6.45, 7.4]:
			sh.tube(Vector3(x, y, 0), Vector3(RoadTrack.KEEP * 0.1, y, 0), 0.08, 0.07, 10, STEEL, 0.6)
		_overhead_panel(sh)
		var mi: MeshInstance3D = _single(sh.mesh(_prop_mat), _track.sample(s), 700.0)
		_overhead_text(mi, i)
		_track.add_obstacle(s, x, 0.2, "utility_pole", false)
		i += 1
		s += 1150.0


func _big_near(s: float, r: float) -> bool:
	return _track.obstacles_near(s, r).any(func(o: Dictionary) -> bool: return not o["breakable"] and float(o["radius"]) >= 0.4)


## The welcome board, numbered bends, warnings and hand-painted wayside boards, all on the side the riders keep to.
## No shared random numbers, so nothing else on the road changes place.
func _small_boards() -> void:
	var words: Dictionary = RoadWords.BOARDS[_venue["id"]]
	var side: float = RoadTrack.KEEP
	var city: bool = String(_venue["terrain"]) == "city"
	var turn: float = -side * 0.22
	var sh := RoadShape.new()
	for px: float in [-1.0, 1.0]:
		sh.box(Vector3(px, 0.2, -0.06), Vector3(0.22, 1.4, 0.18), Color(0.62, 0.59, 0.53))
	sh.box(Vector3(0, 1.35, -0.04), Vector3(2.5, 1.3, 0.10), Color(0.62, 0.59, 0.53))
	var from: float = _free(75.0, side * (_edge + 2.4))
	_single(_painted(sh, "welcome_" + String(_venue["id"]), Vector3(0, 1.35, 0.015), _flood), _stand(from, side * (_edge + 2.4), turn), 320.0)
	_track.add_obstacle(from, side * (_edge + 2.4), 0.5, "billboard", false)

	for at: float in _track.stops: # told in good time where the next fuel is
		for m: Array in [["sign_fuel_500", 500.0], ["sign_fuel_100", 100.0]]:
			var x: float = side * (_edge + (0.9 if city else 1.5))
			_small(m[0], _about(at - RoadsideStops.HALF - float(m[1]), x), x, turn, 320.0)
	if bool(words.get("bends", false)):
		var bends: Array[float] = _bends()
		for i: int in bends.size():
			_small("bend_%d_%d" % [i + 1, bends.size()], bends[i], side * (_edge + 1.5), turn, 220.0)
	var s: float = 190.0
	var i: int = 0
	while s < _track.length - 120.0:
		var way: bool = i % 2 == 1 and not (words["way"] as Array).is_empty()
		var list: Array = words["way" if way else "caution"]
		var x: float = side * (_edge + (0.9 if city else (2.2 if way else 1.5)))
		s = _free(s, x)
		@warning_ignore("integer_division")
		_small("sign_" + String(list[(i / 2 if not (words["way"] as Array).is_empty() else i) % list.size()]), s, x, turn, 220.0)
		i += 1
		s += 230.0 + 90.0 * (i % 3)


## The place nearest to s where a board at x touches nothing solid, at most 50 m away: for boards that tell a distance.
func _about(s: float, x: float) -> float:
	for i: int in 41:
		@warning_ignore("integer_division")
		var at: float = s + (i + 1) / 2 * (2.5 if i % 2 == 1 else -2.5)
		if not _near_crossing(at, 12.0) and not _track.obstacles_near(at, 4.0).any(func(o: Dictionary) -> bool:
				return Vector2(float(o["s"]) - at, float(o["x"]) - x).length() < float(o["radius"]) + 0.95):
			return at
	return s


## The first place from s on where a board at x has room and is not behind something. Posts at the edge do not count.
func _free(s: float, x: float) -> float:
	for tries: int in 20:
		if not _near_crossing(s, 16.0) and not RoadsideStops.on_ground(_track, s, x, 1.0) and not _track.obstacles_near(s, 11.0).any(func(o: Dictionary) -> bool:
				return absf(float(o["x"]) - x) < 2.0 and String(o["kind"]) != "marker_post"):
			return s
		s += 9.0
	return s


## Where the boards of all bends stand: a little before each begins.
func _bends() -> Array[float]:
	var out: Array[float] = []
	var from: float = -1.0
	var way: float = 0.0
	for q: int in range(60, int(_track.length) - 40, 4):
		var k: float = _track.curvature(q)
		var turns: float = signf(k) if absf(k) > 1.0 / 420.0 else 0.0
		if turns != way:
			if way != 0.0 and q - from > 24.0:
				out.append(_free(maxf(from - 30.0, 40.0), RoadTrack.KEEP * (_edge + 1.5)))
			from = q
			way = turns
	return out
