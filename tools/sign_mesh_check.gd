extends SceneTree
## Headless: builds every board the way the game will and prints what came out. Imported sheets are used when they are there.

func _init() -> void:
	var b := RoadSigns.Batch.new()
	for w: Dictionary in SignsIn.all_words():
		b.add(w["id"], Transform3D.IDENTITY)
	b.number("12", Transform3D.IDENTITY, 0.14)
	b.bend(3, 14, Transform3D.IDENTITY)
	b.bend(27, 38, Transform3D.IDENTITY)
	var m: ArrayMesh = b.mesh()
	var tris: int = 0
	for i: int in m.get_surface_count():
		tris += m.surface_get_array_index_len(i) / 3
		var mat: ShaderMaterial = m.surface_get_material(i)
		for p: String in ["color_tex", "surf_tex"]:
			var t: Texture2D = mat.get_shader_parameter(p)
			if t == null:
				print("surface %d %s not imported yet" % [i, p])
			else:
				var img: Image = t.get_image()
				print("surface %d %s %dx%d format %d mipmaps %s %.1f MB" % [i, p, t.get_width(), t.get_height(), img.get_format(), img.has_mipmaps(), img.get_data_size() / 1048576.0])
		var nrm: PackedVector3Array = m.surface_get_arrays(i)[Mesh.ARRAY_NORMAL]
		var v: PackedVector3Array = m.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]
		var idx: PackedInt32Array = m.surface_get_arrays(i)[Mesh.ARRAY_INDEX]
		if (v[idx[2]] - v[idx[0]]).cross(v[idx[1]] - v[idx[0]]).dot(nrm[idx[0]]) <= 0.0: # Godot fronts run clockwise
			print("WRONG: surface %d faces away" % i)
	print("boards %d, surfaces %d, triangles %d" % [SignsIn.all_words().size(), m.get_surface_count(), tris])
	quit()
