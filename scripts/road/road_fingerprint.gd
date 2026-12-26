class_name RoadFingerprint
extends RefCounted
## Turns a built road into a few numbers, so that a change meant to alter nothing can prove it (test_road, hash=1).
## Works headless too. There a MultiMesh forgets transforms set one by one, so such code also leaves its list in the
## MultiMesh's meta "placed" while "on" is set.

static var on: bool = false
static var _seen: Dictionary = {} ## resource -> its text, so shared meshes and materials are read once


static func of(track: RoadTrack) -> Dictionary:
	_seen.clear()
	var kinds: Dictionary[String, int] = {}
	var placed := HashingContext.new()
	var looks := HashingContext.new()
	placed.start(HashingContext.HASH_MD5)
	looks.start(HashingContext.HASH_MD5)
	var instances: int = 0
	var todo: Array[Node] = [track]
	while not todo.is_empty(): # in tree order, which is the drawing and building order
		var n: Node = todo.pop_front()
		todo = n.get_children() + todo
		kinds[n.get_class()] = int(kinds.get(n.get_class(), 0)) + 1
		if n is Node3D:
			placed.update(var_to_bytes([n.get_class(), (n as Node3D).transform, (n as Node3D).visible, n.get_groups()]))
		if n is GeometryInstance3D:
			var g := n as GeometryInstance3D
			placed.update(var_to_bytes([g.visibility_range_begin, g.visibility_range_end, g.cast_shadow, g.layers, g.custom_aabb]))
			looks.update(_look(g.material_override).to_utf8_buffer())
		if n is Label3D:
			var l := n as Label3D
			looks.update(var_to_bytes([l.text, l.pixel_size, l.font_size, l.modulate, l.shaded, l.double_sided, l.alpha_cut, l.line_spacing]))
		elif n is MultiMeshInstance3D and (n as MultiMeshInstance3D).multimesh != null:
			var mm: MultiMesh = (n as MultiMeshInstance3D).multimesh
			instances += mm.instance_count
			placed.update(var_to_bytes([mm.instance_count, mm.use_colors, mm.use_custom_data, mm.buffer, mm.get_meta(&"placed", [])]))
			looks.update(_look(mm.mesh).to_utf8_buffer())
		elif n is MeshInstance3D:
			looks.update(_look((n as MeshInstance3D).mesh).to_utf8_buffer())
	var out: Dictionary = {"nodes": str(kinds), "instances": instances, "placed": placed.finish().hex_encode(), "looks": looks.finish().hex_encode()}
	out["obstacles"] = var_to_str(track._obstacles).md5_text()
	var falls: Array = []
	for tag: String in track.scenery._breakables:
		for e: Array in track.scenery._breakables[tag]:
			falls.append([tag, e[1], e[2]])
	out["breakables"] = "%d %s" % [falls.size(), var_to_str(falls).md5_text()]
	out["dice"] = track.scenery._rng.state # moves if anything drew one random number more or less
	_seen.clear()
	return out


static func _look(r: Resource) -> String:
	if r == null:
		return "-"
	if _seen.has(r):
		return _seen[r]
	var t: String = r.get_class()
	if r is Texture2D or r is Texture2DArray:
		t += r.resource_path
		if r.resource_path == "" and r is ImageTexture and (r as ImageTexture).get_image() != null:
			t += (r as ImageTexture).get_image().get_data().hex_encode().md5_text()
	elif r is ShaderMaterial:
		var sh: Shader = (r as ShaderMaterial).shader
		t += sh.resource_path
		for id: String in _uniforms(sh.code):
			var v: Variant = (r as ShaderMaterial).get_shader_parameter(id)
			t += "|%s=%s" % [id, _look(v as Resource) if v is Resource else var_to_str(v)]
	elif r is ArrayMesh:
		var m := r as ArrayMesh
		var parts := PackedStringArray([str(m.custom_aabb)])
		for i: int in m.get_surface_count():
			parts.append(m.surface_get_name(i) + Marshalls.raw_to_base64(var_to_bytes(m.surface_get_arrays(i))).md5_text() + _look(m.surface_get_material(i)))
		t += "/".join(parts)
	else:
		for p: Dictionary in r.get_property_list():
			if int(p["usage"]) & PROPERTY_USAGE_STORAGE and not String(p["name"]).begins_with("resource_"):
				var v: Variant = r.get(p["name"])
				t += "|%s=%s" % [p["name"], _look(v as Resource) if v is Resource else (var_to_str(v) if not v is Object else "")]
	_seen[r] = t.md5_text()
	return _seen[r]


static func _uniforms(code: String) -> PackedStringArray:
	var out := PackedStringArray()
	var find := RegEx.create_from_string("(?m)^\\s*(?:instance |global )?uniform\\s+\\w+\\s+(\\w+)|^\\s*#include\\s+\"([^\"]+)\"")
	for hit: RegExMatch in find.search_all(code):
		if hit.get_string(2) != "":
			out.append_array(_uniforms((load(hit.get_string(2)) as ShaderInclude).code))
		else:
			out.append(hit.get_string(1))
	return out
