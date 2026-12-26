extends SceneTree
## godot --headless --path . -s tools/modeling/road_kit_pack.gd -- <folder with .tri files from road_kit_in.py>
## Turns them into meshes with lighter versions for the distance: assets/models/road/kit_*.res, one surface each.
## COLOR = paint (alpha: worn edge), UV2 = (finish, trim), as road_kit.gdshader reads them.

func _init() -> void:
	var dir: String = OS.get_cmdline_user_args()[0]
	for f: String in DirAccess.get_files_at(dir):
		if not f.ends_with(".tri"):
			continue
		var d: PackedFloat32Array = FileAccess.get_file_as_bytes(dir.path_join(f)).to_float32_array()
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i: int in range(0, d.size(), 12):
			st.set_normal(Vector3(d[i + 3], d[i + 4], d[i + 5]))
			st.set_color(Color(d[i + 6], d[i + 7], d[i + 8], d[i + 9]))
			st.set_uv2(Vector2(d[i + 10], d[i + 11]))
			st.add_vertex(Vector3(d[i], d[i + 1], d[i + 2]))
		st.index()
		var im := ImporterMesh.new()
		im.add_surface(Mesh.PRIMITIVE_TRIANGLES, st.commit_to_arrays())
		im.generate_lods(25.0, 60.0, [])
		var m: ArrayMesh = im.get_mesh()
		var id: String = f.get_basename()
		print("%s: %d triangles, %d lighter versions, box %s, %s" % [id, d.size() / 36, im.get_surface_lod_count(0), m.get_aabb(),
				error_string(ResourceSaver.save(m, "res://assets/models/road/%s.res" % id, ResourceSaver.FLAG_COMPRESS))])
	quit()
