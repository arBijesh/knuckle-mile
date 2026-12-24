extends SceneTree
## godot --headless --path . -s scripts/road/road_cache.gd -- <dir with .glb and .png files> [names...]
## Turns prepared props into compressed meshes in assets/models/road, so the game needs no scene import:
## one ArrayMesh per file with engine LODs, mipmapped S3TC textures and leaf settings already on the materials.

const OUT := "res://assets/models/road/"
var _done: Dictionary[int, ImageTexture] = {}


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
	quit()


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
		_done[key] = _tex(t.get_image(), normal, size)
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
	var size: int = 2048 if id.begins_with("block") else 1024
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
