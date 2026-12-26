extends Node3D
## Checks the painted boards on all roads, the Tamil letters of the menus and the prices. Needs no window:
##   godot --headless --path . scenes/test_signs.tscn
var _bad: int = 0


func _ready() -> void:
	for e: Array in [[0, "₹0"], [999, "₹39,960"], [1000, "₹40,000"], [4000, "₹1,60,000"], [30000, "₹12,00,000"], [100000, "₹40,00,000"],
			[250000, "₹1,00,00,000"], [-300, "-₹12,000"], [1, "₹40"], [25, "₹1,000"]]:
		_check("%d reads %s" % [e[0], UIKit.money(e[0])], UIKit.money(e[0]) == e[1])
	for role: String in ["display", "body"]:
		var f: Font = UIKit.font(role)
		for id: String in VenueInfo.ORDER:
			var text: String = VenueInfo.tamil(id) + " ₹"
			var missing: String = ""
			for i: int in text.length():
				if not f.has_char(text.unicode_at(i)):
					missing += text[i]
			_check("%s letters for %s, %.0f wide" % [role, id, f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x], missing == "")
			_check("%s has the name of the board" % id, VenueInfo.tamil(id) == SignsIn.PLACES[id][0] and VenueInfo.title(id) == Venues.get_venue(id)["name"])
	for t: Array in RoadWords.TRADES + [RoadWords.CLOSED, RoadWords.TALL, RoadWords.ADS, [RoadWords.START, RoadWords.FINISH]]:
		for id: String in t:
			_check("picture " + id, RoadSigns.has(id))
	for id: String in VenueInfo.ORDER:
		_road(id)
	print("SIGNS failures: %d" % _bad)
	get_tree().quit(1 if _bad > 0 else 0)


func _road(id: String) -> void:
	var track := RoadTrack.new()
	add_child(track)
	track.build(Venues.get_venue(id), 5000.0, Venues.seed_for(id))
	var words: Dictionary = RoadWords.BOARDS[id]
	for p: String in words["over"] + words["caution"] + words["way"] + ["welcome_" + id]:
		_check("picture " + p, RoadSigns.has(p))
	_check("%s has no text objects" % id, track.find_children("*", "Label3D", true, false).is_empty())
	var boards: int = 0
	var draws: int = 0
	for n: Node in track.scenery.get_children():
		var m: Mesh = null
		if n is MeshInstance3D:
			m = (n as MeshInstance3D).mesh
		elif n is MultiMeshInstance3D and (n as MultiMeshInstance3D).multimesh != null:
			m = (n as MultiMeshInstance3D).multimesh.mesh
		for i: int in (m.get_surface_count() if m != null else 0):
			var mat := m.surface_get_material(i) as ShaderMaterial
			if mat != null and mat.shader.resource_path.ends_with("road_sign.gdshader"):
				draws += 1
				@warning_ignore("integer_division")
				boards += (m as ArrayMesh).surface_get_array_len(i) / 4 * ((n as MultiMeshInstance3D).multimesh.instance_count if n is MultiMeshInstance3D else 1)
	var own: int = 0
	var bends: int = track.scenery._boards._bends().size() if bool(words.get("bends", false)) else 0
	var s: float = 0.0
	while s < track.length:
		for o: Dictionary in track.obstacles_near(s, 12.5):
			if String(o["kind"]) == "chevron" and signf(float(o["x"])) == signf(RoadTrack.KEEP):
				own += 1
		s += 25.0
	print("  %s: %d pictures in %d meshes, %d small boards on the riders' own side, %d numbered bends" % [id, boards, draws, own, bends])
	var finish: Array[Node] = get_tree().get_nodes_in_group(RoadSigns.FINISH)
	_check("%s has one finish board" % id, finish.size() == 1)
	RoadSigns.hide_finish(get_tree())
	_check("%s hides it" % id, finish.size() == 1 and not (finish[0] as Node3D).visible)
	remove_child(track)
	track.free()


func _check(what: String, ok: bool) -> void:
	if not ok:
		_bad += 1
	if not ok or not what.begins_with("picture"):
		print("  %s %s" % ["ok " if ok else "BAD", what])
