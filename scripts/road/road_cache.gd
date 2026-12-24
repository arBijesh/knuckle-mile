extends SceneTree
## godot --headless --path . -s scripts/road/road_cache.gd -- <dir with .glb and .png files> [names...]
## Turns prepared props into compressed meshes in assets/models/road, so the game needs no scene import:
## one ArrayMesh per file with engine LODs, mipmapped S3TC textures and leaf settings already on the materials.

const OUT := "res://assets/models/road/"
const TEX_OUT := "res://assets/textures/road/"
var _done: Dictionary[int, Texture2D] = {}


func _init() -> void:
	var a: PackedStringArray = OS.get_cmdline_user_args()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var only: PackedStringArray = a.slice(1)
	for f: String in DirAccess.get_files_at(a[0]):
		var id: String = f.get_basename()
		if not only.is_empty() and not only.has(id):
			continue
		if f.ends_with(".glb"):
			_model(a[0].path_join(f), id)
		elif f.ends_with(".png"):
			var im: Image = Image.load_from_file(a[0].path_join(f))
			im.fix_alpha_edges()
			_save(_tex(im, false, 1024), "card_" + id)
	if only.is_empty() or only.has("shared"):
		_shared()
	if only.is_empty() or only.has("rocks"):
		for id: String in ["rockA", "rockB"]:
			_slim(id, [2600, 700, 160])
		for id: String in ["cliffA", "cliffB"]:
			_slim(id, [7000, 1700])
	if only.is_empty() or only.has("plants"):
		for e: Array in [["bushA0_l2", 0.30], ["bushA1_l2", 0.30], ["bushA2_l2", 0.30], ["bushB0_l2", 0.40], ["bushB1_l2", 0.40],
				["heath0_l2", 0.22], ["heath1_l2", 0.32], ["heath2_l2", 0.45], ["weedA0_l1", 0.30], ["tree0_l2", 0.38]]:
			_thin(e[0], e[1])
	quit()


## Keeps a share of a plant's loose leaves and enlarges them, so the outline and cover stay the same.
func _thin(id: String, keep: float) -> void:
	var src: ArrayMesh = load("res://scripts/slice/cache/m_%s.res" % id)
	var out := ArrayMesh.new()
	for s: int in src.get_surface_count():
		var a: Array = src.surface_get_arrays(s)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		# join vertices that share a position, then find loose parts
		var root := PackedInt32Array()
		root.resize(v.size())
		var at: Dictionary = {}
		for i: int in v.size():
			root[i] = at.get_or_add(v[i].snapped(Vector3.ONE * 0.0001), i)
		var top := func(i: int) -> int:
			while root[i] != i:
				root[i] = root[root[i]]
				i = root[i]
			return i
		for i: int in range(0, idx.size(), 3):
			for k: int in [1, 2]:
				var x: int = top.call(idx[i])
				var y: int = top.call(idx[i + k])
				if x != y:
					root[maxi(x, y)] = mini(x, y)
		var parts: Dictionary = {} # part -> triangles
		for i: int in range(0, idx.size(), 3):
			(parts.get_or_add(top.call(idx[i]), []) as Array).append(i)
		var biggest: int = 0
		for p: int in parts:
			biggest = maxi(biggest, (parts[p] as Array).size())
		var solid: bool = src.surface_get_name(s).contains("trunk")
		var twigs: bool = src.surface_get_name(s).contains("branch") # keep the thick ones as they are
		# twigs all have about as many triangles, so they are ranked by length
		var reach: Dictionary = {}
		if twigs:
			for p: int in parts:
				var box := AABB(v[idx[parts[p][0]]], Vector3.ZERO)
				for t: int in parts[p]:
					box = box.expand(v[idx[t]]).expand(v[idx[t + 1]]).expand(v[idx[t + 2]])
				reach[p] = box.size.length()
		var sizes: Array = reach.values()
		sizes.sort()
		var longest: float = sizes[int(sizes.size() * (1.0 - keep * 0.6))] if twigs else 0.0
		var cut: int = (1 << 30 if id.begins_with("heath") else maxi(60, biggest / 2))
		var rg := RandomNumberGenerator.new()
		rg.seed = 5
		var st := PackedInt32Array()
		var grow: float = minf(pow(keep, -0.5), 1.9)
		for p: int in parts:
			var tris: Array = parts[p]
			var small: bool = not solid and (float(reach[p]) < longest if twigs else tris.size() < cut)
			if small and (twigs or rg.randf() > keep):
				continue
			var mid := Vector3.ZERO
			var used: Dictionary = {}
			for t: int in tris:
				for k: int in 3:
					st.append(idx[t + k])
					used[idx[t + k]] = true
			for i: int in used:
				mid += v[i] / used.size()
			if small:
				for i: int in used:
					v[i] = mid + (v[i] - mid) * grow
		if st.is_empty():
			continue
		a[Mesh.ARRAY_VERTEX] = v
		a[Mesh.ARRAY_INDEX] = st
		var tool := SurfaceTool.new()
		tool.create_from_arrays(a)
		tool.deindex()
		tool.index()
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, tool.commit_to_arrays())
		out.surface_set_name(out.get_surface_count() - 1, src.surface_get_name(s))
		print("%s %s: %d parts, %d of %d triangles" % [id, src.surface_get_name(s), parts.size(), st.size() / 3, idx.size() / 3])
	_save(out, id + "_thin")


## Copies the compressed scans the game needs out of the art test's private cache into assets/.
func _shared() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(TEX_OUT))
	for id: String in ["asphalt", "stones", "drygrass", "grass", "dirt", "rock", "sand", "shrub02", "shrub03", "shrub04", "heath", "weed2",
			"frond", "trunk", "branch", "pole", "polebits", "boulder1", "boulder2", "cliff1", "mountain"]:
		for map: String in ["", "_n", "_r"]:
			var path: String = "res://scripts/slice/cache/t_%s%s.res" % [id, map]
			if not ResourceLoader.exists(path):
				continue
			if map == "_r" and id in ["asphalt", "stones", "drygrass", "grass", "dirt", "rock", "sand", "shrub02", "shrub03", "shrub04"]:
				continue # those shaders do without
			var im: Image = (load(path) as Texture2D).get_image()
			var keep: int = 2048 if id in ["asphalt", "stones", "drygrass", "grass", "dirt", "rock"] else 1024
			while im.get_width() > keep and im.has_mipmaps(): # drop the largest mip as it stands, without packing again
				im = Image.create_from_data(im.get_width() / 2, im.get_height() / 2, true, im.get_format(), im.get_data().slice(im.get_mipmap_offset(1)))
			print("%s%s %s" % [id, map, error_string(ResourceSaver.save(ImageTexture.create_from_image(im), TEX_OUT + id + map + ".res", ResourceSaver.FLAG_COMPRESS))])
	for id: String in ["bushA0_l2", "bushA1_l2", "bushA2_l2", "bushA0_l3", "bushA1_l3", "bushA2_l3", "bushB0_l2", "bushB1_l2", "bushB0_l3", "bushB1_l3",
			"heath0_l2", "heath1_l2", "heath2_l2", "weedB0_l1", "tree0_l2", "tree0_l3", "pole1", "pole2", "pole3"]:
		_save(load("res://scripts/slice/cache/m_%s.res" % id), id)


## Lighter versions of a scanned rock, about as many triangles as asked, saved as <id>_l0, _l1.
func _slim(id: String, targets: Array) -> void:
	var src: ArrayMesh = load("res://scripts/slice/cache/m_%s.res" % id)
	var im := ImporterMesh.new()
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, src.surface_get_arrays(0), [], {}, null, "rock")
	im.generate_lods(180.0, 180.0, [])
	for t: int in targets.size():
		var best := PackedInt32Array()
		for l: int in im.get_surface_lod_count(0):
			var idx: PackedInt32Array = im.get_surface_lod_indices(0, l)
			if best.is_empty() or absi(idx.size() / 3 - int(targets[t])) < absi(best.size() / 3 - int(targets[t])):
				best = idx
		if best.is_empty():
			push_warning("no lighter version of %s" % id)
			return
		var a: Array = src.surface_get_arrays(0)
		a[Mesh.ARRAY_INDEX] = best
		var tool := SurfaceTool.new()
		tool.create_from_arrays(a)
		tool.deindex()
		tool.index()
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, tool.commit_to_arrays())
		m.surface_set_name(0, "rock")
		print("%s_l%d: %d triangles" % [id, t, best.size() / 3])
		_save(m, "%s_l%d" % [id, t])


func _save(r: Resource, id: String) -> void:
	print("%s %s" % [id, error_string(ResourceSaver.save(r, OUT + id + ".res", ResourceSaver.FLAG_COMPRESS))])


func _tex(im: Image, normal: bool, size: int) -> ImageTexture:
	im = im.duplicate() as Image
	if im.is_compressed():
		im.decompress()
	im.clear_mipmaps()
	if im.get_width() > size:
		im.resize(size, size * im.get_height() / im.get_width(), Image.INTERPOLATE_LANCZOS)
	im.resize(maxi(im.get_width() & ~3, 4), maxi(im.get_height() & ~3, 4))
	im.generate_mipmaps(normal)
	im.compress(Image.COMPRESS_S3TC, Image.COMPRESS_SOURCE_NORMAL if normal else Image.COMPRESS_SOURCE_GENERIC)
	return ImageTexture.create_from_image(im)


func _shrink(t: Texture2D, normal: bool, size: int) -> Texture2D:
	if t == null:
		return null
	var key: int = t.get_instance_id()
	if not _done.has(key):
		# kit buildings use the same maps, so textures are files of their own, shared by content
		var im: Image = t.get_image()
		var file: String = OUT + "tex_%s.res" % str(hash(im.get_data()) ^ size).md5_text().left(10)
		if not ResourceLoader.exists(file):
			ResourceSaver.save(_tex(im, normal, size), file, ResourceSaver.FLAG_COMPRESS)
		_done[key] = load(file)
	return _done[key]


func _model(path: String, id: String) -> void:
	var doc := GLTFDocument.new()
	var st := GLTFState.new()
	if doc.append_from_file(path, st) != OK:
		push_warning("cannot read %s" % path)
		return
	var root: Node = doc.generate_scene(st)
	var im := ImporterMesh.new()
	var leafy: bool = false
	var size: int = 4096 if id.begins_with("fir") else (2048 if id.begins_with("block") else 1024)
	var todo: Array = [[root, Transform3D.IDENTITY]]
	while not todo.is_empty():
		var it: Array = todo.pop_back()
		var xf: Transform3D = it[1]
		if it[0] is Node3D:
			xf = xf * (it[0] as Node3D).transform
		for c: Node in (it[0] as Node).get_children():
			todo.append([c, xf])
		var src: Mesh = null
		if it[0] is ImporterMeshInstance3D:
			src = (it[0] as ImporterMeshInstance3D).mesh.get_mesh()
		elif it[0] is MeshInstance3D:
			src = (it[0] as MeshInstance3D).mesh
		if src == null:
			continue
		for i: int in src.get_surface_count():
			var tool := SurfaceTool.new()
			tool.append_from(src, i, xf)
			tool.index()
			var m := (src.surface_get_material(i) as StandardMaterial3D).duplicate() as StandardMaterial3D
			m.albedo_texture = _shrink(m.albedo_texture, false, size)
			m.normal_texture = _shrink(m.normal_texture, true, size)
			m.roughness_texture = _shrink(m.roughness_texture, false, 1024)
			m.metallic_texture = _shrink(m.metallic_texture, false, 1024)
			m.ao_texture = _shrink(m.ao_texture, false, 1024)
			m.emission_texture = _shrink(m.emission_texture, false, 1024)
			m.vertex_color_use_as_albedo = true
			if m.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED and not m.resource_name.to_lower().contains("glass"):
				leafy = true
				m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
				m.alpha_scissor_threshold = 0.35
				m.cull_mode = BaseMaterial3D.CULL_DISABLED
				m.backlight_enabled = true
				m.backlight = Color(0.20, 0.24, 0.10)
				m.metallic_specular = 0.25
			else:
				m.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
			im.add_surface(Mesh.PRIMITIVE_TRIANGLES, tool.commit_to_arrays(), [], {}, m, m.resource_name)
	root.free()
	if im.get_surface_count() == 0:
		return
	if not leafy:
		im.generate_lods(25.0, 60.0, [])
	var out: ArrayMesh = im.get_mesh()
	for i: int in out.get_surface_count():
		out.surface_set_name(i, im.get_surface_name(i))
	print("%s: %d surfaces, size %s" % [id, out.get_surface_count(), out.get_aabb()])
	_save(out, id)
