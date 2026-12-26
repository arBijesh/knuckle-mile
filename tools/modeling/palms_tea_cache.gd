extends SceneTree
## godot --headless --path . -s tools/modeling/palms_tea_cache.gd -- <work dir of palms_tea.py>
## Packs the plants of tools/modeling/palms_tea.py into assets/models/plants: meshes without materials, compressed pictures.

const OUT := "res://assets/models/plants/"


func _init() -> void:
	var dir: String = OS.get_cmdline_user_args()[0]
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(dir.path_join("palms.json")))
	for id: String in data["plants"]:
		var lods: Array = data["plants"][id]["lods"]
		for l: int in lods.size():
			var d: Dictionary = lods[l]
			var a: Array = []
			a.resize(Mesh.ARRAY_MAX)
			a[Mesh.ARRAY_VERTEX] = _v3(d["v"])
			a[Mesh.ARRAY_NORMAL] = _v3(d["n"])
			a[Mesh.ARRAY_TEX_UV] = _v2(d["u"])
			var c := PackedColorArray()
			for k: int in range(0, (d["c"] as Array).size(), 4):
				c.append(Color(d["c"][k], d["c"][k + 1], d["c"][k + 2]))
			a[Mesh.ARRAY_COLOR] = c
			a[Mesh.ARRAY_TANGENT] = PackedFloat32Array(d["tan"])
			a[Mesh.ARRAY_INDEX] = PackedInt32Array(d["i"])
			var m := ArrayMesh.new()
			m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
			m.set_meta(&"atlas", data["plants"][id]["atlas"])
			_save(m, "%s_l%d" % [id, l])
	for name: String in data["far"]: # one upright square a plant; UV = place in its picture, UV2 = row and rows, COLOR = middles of the four views
		var rows: Array = data["far"][name]
		for i: int in rows.size():
			var h: float = rows[i]["size"]
			var w: float = h * (0.5 if name == "oak_far" else 1.0)
			var a: Array = []
			a.resize(Mesh.ARRAY_MAX)
			var mid: Array = rows[i]["mid"]
			var uv := PackedVector2Array([Vector2(0, 1), Vector2(0, 0), Vector2(1, 0), Vector2(1, 1)])
			var v := PackedVector3Array()
			var side := PackedVector2Array()
			var mids := PackedFloat32Array()
			for q: Vector2 in uv:
				v.append(Vector3((q.x - 0.5) * w, (1.0 - q.y) * h, 0.0))
				side.append(Vector2(i, rows.size()))
				mids.append_array(PackedFloat32Array([mid[0], mid[1], mid[2], mid[3]]))
			a[Mesh.ARRAY_VERTEX] = v
			a[Mesh.ARRAY_NORMAL] = PackedVector3Array([Vector3.BACK, Vector3.BACK, Vector3.BACK, Vector3.BACK])
			a[Mesh.ARRAY_TEX_UV] = uv
			a[Mesh.ARRAY_TEX_UV2] = side
			a[Mesh.ARRAY_CUSTOM0] = mids
			a[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 0, 2, 3])
			var m := ArrayMesh.new()
			m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
			m.custom_aabb = AABB(Vector3(-w, 0.0, -w), Vector3(w * 2.0, h, w * 2.0)) # it turns, so the box covers every side
			m.set_meta(&"atlas", name)
			_save(m, "%s_flat" % rows[i]["id"])
	for id: String in ["palm_atlas", "hill_atlas", "palm_far"]:
		for map: String in ["", "_n"]:
			var im: Image = Image.load_from_file(dir.path_join(id + map + ".png"))
			if map == "":
				im.fix_alpha_edges()
			else:
				im.convert(Image.FORMAT_RGB8)
				im.resize(im.get_width() / 2, im.get_height() / 2, Image.INTERPOLATE_LANCZOS)
			im.generate_mipmaps(map == "_n")
			im.compress(Image.COMPRESS_S3TC, Image.COMPRESS_SOURCE_NORMAL if map == "_n" else Image.COMPRESS_SOURCE_GENERIC)
			_save(ImageTexture.create_from_image(im), id + map)
	quit()


func _v3(f: Array) -> PackedVector3Array:
	var out := PackedVector3Array()
	for k: int in range(0, f.size(), 3):
		out.append(Vector3(f[k], f[k + 1], f[k + 2]))
	return out


func _v2(f: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for k: int in range(0, f.size(), 2):
		out.append(Vector2(f[k], f[k + 1]))
	return out


func _save(r: Resource, id: String) -> void:
	print("%s %s" % [id, error_string(ResourceSaver.save(r, OUT + id + ".res", ResourceSaver.FLAG_COMPRESS))])
