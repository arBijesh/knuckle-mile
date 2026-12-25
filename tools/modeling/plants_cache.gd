extends SceneTree
## godot --headless --path . -s tools/modeling/plants_cache.gd -- <work dir of plants.py>
## Packs the firs of tools/modeling/plants.py into assets/models/plants: meshes without materials, compressed pictures.

const OUT := "res://assets/models/plants/"


func _init() -> void:
	var dir: String = OS.get_cmdline_user_args()[0]
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(dir.path_join("trees.json")))
	for i: int in (data["trees"] as Array).size():
		var t: Dictionary = data["trees"][i]
		for l: int in 2:
			var d: Dictionary = t["lods"][l]
			var a: Array = []
			a.resize(Mesh.ARRAY_MAX)
			a[Mesh.ARRAY_VERTEX] = _v3(d["v"])
			a[Mesh.ARRAY_NORMAL] = _v3(d["n"])
			var uv := PackedVector2Array()
			for k: int in range(0, (d["u"] as Array).size(), 2):
				uv.append(Vector2(d["u"][k], d["u"][k + 1]))
			var c := PackedColorArray()
			for k: int in range(0, (d["c"] as Array).size(), 4):
				c.append(Color(d["c"][k], d["c"][k + 1], d["c"][k + 2]))
			a[Mesh.ARRAY_TEX_UV] = uv
			a[Mesh.ARRAY_COLOR] = c
			a[Mesh.ARRAY_TANGENT] = PackedFloat32Array(d["tan"])
			a[Mesh.ARRAY_INDEX] = PackedInt32Array(d["i"])
			var m := ArrayMesh.new()
			m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
			m.set_meta(&"size", float(t["size"])) # height the far picture covers
			_save(m, "fir%d_l%d" % [i, l])
	for id: String in ["fir_atlas", "fir_far"]:
		for map: String in ["", "_n"]:
			var im: Image = Image.load_from_file(dir.path_join(id + map + ".png"))
			im.fix_alpha_edges()
			if map == "_n":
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


func _save(r: Resource, id: String) -> void:
	print("%s %s" % [id, error_string(ResourceSaver.save(r, OUT + id + ".res", ResourceSaver.FLAG_COMPRESS))])
