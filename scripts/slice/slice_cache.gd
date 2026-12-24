extends SceneTree
## godot --headless --path . -s scripts/slice/slice_cache.gd -- <raw mesh dir> [tex] [mesh] [sky]
## Turns licensed source pictures and the prepared raw meshes into compressed cache files.

const SRC := "res://_incoming/models/"
const OUT := "res://scripts/slice/cache/"
## id: [colour or data path, kind, size]. Kinds: c colour, n normal, r roughness/ARM data, a colour with alpha from black,
## p colour + packed height in alpha.
const PH := {"shrub04": "ph_shrub_04/textures/shrub_04", "shrub02": "ph_shrub_02/textures/shrub_02",
	"shrub03": "ph_shrub_03/textures/shrub_03", "boulder1": "ph_boulder_01/textures/boulder_01",
	"boulder2": "ph_namaqualand_boulder_02/textures/namaqualand_boulder_02",
	"cliff1": "ph_namaqualand_cliff_01/textures/namaqualand_cliff_01", "mountain": "ph_mountainside/textures/mountainside",
	"rock9": "ph_rock_09/textures/rock_09", "pole": "ph_modular_electricity_poles/textures/modular_electricity_poles",
	"polebits": "ph_modular_electricity_poles/textures/modular_electricity_poles_pieces",
	"trunk": "ph_jacaranda_tree/textures/jacaranda_tree_trunk", "branch": "ph_jacaranda_tree/textures/jacaranda_tree_branches"}
const PH_CUT := {"weed2": "ph_weed_plant_02/textures/weed_plant_02", "heath": "ph_wild_rooibos_bush/textures/wild_rooibos_bush",
	"frond": "ph_jacaranda_tree/textures/jacaranda_tree_leaves", "bermuda": "ph_grass_bermuda_01/textures/grass_bermuda_01"}
const GROUND := {"asphalt": "pht_asphalt_02/asphalt_main", "drygrass": "pht_withered_grass/grass_dry",
	"grass": "pht_sparse_grass/grass", "stones": "pht_rock_ground_02/rock_ground", "gravel": "pht_gravel_floor_02/gravel",
	"rock": "pht_rock_face_03/rock", "sand": "pht_sand_01/sand", "dirt": "pht_dirt/dirt", "tar": "pht_worn_asphalt/asphalt_worn"}


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var a: PackedStringArray = OS.get_cmdline_user_args()
	if a.has("tex"):
		_textures()
	if a.has("sky"):
		var im: Image = _img("ph_belfast_sunset_puresky/belfast_sunset_puresky_4k.hdr", 4096)
		im.convert(Image.FORMAT_RGBE9995)
		_save(ImageTexture.create_from_image(im), "t_sky")
	if a.has("mesh"):
		var only: PackedStringArray = a.slice(a.find("mesh") + 1)
		for f: String in DirAccess.get_files_at(a[0]):
			if f.ends_with(".raw") and (only.is_empty() or only.has(f.get_basename())):
				_mesh(a[0].path_join(f), f.get_basename())
	quit()


func _img(path: String, size: int) -> Image:
	var im: Image = Image.load_from_file(ProjectSettings.globalize_path(SRC + path))
	if size > 0 and im.get_width() > size:
		im.resize(size, size * im.get_height() / im.get_width(), Image.INTERPOLATE_LANCZOS)
	return im


func _save(r: Resource, key: String) -> void:
	var e: Error = ResourceSaver.save(r, OUT + key + ".res", ResourceSaver.FLAG_COMPRESS)
	print(key, " ", error_string(e))


func _tex(im: Image, key: String, normal: bool = false) -> void:
	im.generate_mipmaps(normal)
	im.compress(Image.COMPRESS_S3TC, Image.COMPRESS_SOURCE_NORMAL if normal else Image.COMPRESS_SOURCE_GENERIC)
	_save(ImageTexture.create_from_image(im), "t_" + key)


func _textures() -> void:
	for k: String in PH:
		var c: Image = _img(PH[k] + "_diff_2k.jpg", 2048)
		_tex(c, k)
		_tex(_img(PH[k] + "_nor_gl_2k.jpg", 2048), k + "_n", true)
		_tex(_img(PH[k] + "_arm_2k.jpg", 1024), k + "_r")
	for k: String in PH_CUT:
		_tex(_cutout(_img(PH_CUT[k] + "_diff_2k.jpg", 2048)), k)
		_tex(_img(PH_CUT[k] + "_nor_gl_2k.jpg", 1024), k + "_n", true)
	for k: String in GROUND:
		# colour with height in alpha, so layers can meet stone by stone instead of fading
		var c: Image = _img(GROUND[k] + "_albedo.jpg", 2048)
		var h: Image = _img(GROUND[k] + "_height.jpg", 2048)
		c.convert(Image.FORMAT_RGBA8)
		h.convert(Image.FORMAT_L8)
		var cd: PackedByteArray = c.get_data()
		var hd: PackedByteArray = h.get_data()
		for i: int in hd.size():
			cd[i * 4 + 3] = hd[i]
		_tex(Image.create_from_data(c.get_width(), c.get_height(), false, Image.FORMAT_RGBA8, cd), k)
		_tex(_img(GROUND[k] + "_normal.jpg", 2048), k + "_n", true)
		_tex(_img(GROUND[k] + "_roughness.jpg", 1024), k + "_r")


## Alpha from a black background; colour is spread outward so mip levels keep no dark fringe.
func _cutout(im: Image) -> Image:
	im.convert(Image.FORMAT_RGBA8)
	var w: int = im.get_width()
	var h: int = im.get_height()
	var d: PackedByteArray = im.get_data()
	for i: int in range(0, d.size(), 4):
		var l: int = maxi(d[i], maxi(d[i + 1], d[i + 2]))
		d[i + 3] = clampi((l - 16) * 9, 0, 255)
	im = Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, d)
	var pre: Image = im.duplicate() as Image
	pre.premultiply_alpha()
	pre.resize(w / 32, h / 32, Image.INTERPOLATE_TRILINEAR)
	for y: int in pre.get_height():
		for x: int in pre.get_width():
			var c: Color = pre.get_pixel(x, y)
			pre.set_pixel(x, y, Color(c.r / c.a, c.g / c.a, c.b / c.a, 1.0) if c.a > 0.02 else Color(0.18, 0.2, 0.09))
	pre.resize(w, h, Image.INTERPOLATE_BILINEAR)
	var b: PackedByteArray = pre.get_data()
	d = im.get_data()
	for i: int in range(0, d.size(), 4):
		if d[i + 3] < 200:
			d[i] = b[i]
			d[i + 1] = b[i + 1]
			d[i + 2] = b[i + 2]
	return Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, d)


func _mesh(path: String, key: String) -> void:
	var f := FileAccess.open(path, FileAccess.READ)
	var meta: Dictionary = JSON.parse_string(f.get_buffer(f.get_32()).get_string_from_utf8())
	var base: int = f.get_position()
	var im := ImporterMesh.new()
	var plant: bool = false
	for s: Dictionary in meta["surfaces"]:
		var n: int = int(s["verts"])
		f.seek(base + int(s["off"]))
		var arr: Array = []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = f.get_buffer(n * 12).to_vector3_array()
		arr[Mesh.ARRAY_NORMAL] = f.get_buffer(n * 12).to_vector3_array()
		arr[Mesh.ARRAY_TEX_UV] = f.get_buffer(n * 8).to_vector2_array()
		arr[Mesh.ARRAY_COLOR] = f.get_buffer(n * 16).to_color_array()
		arr[Mesh.ARRAY_INDEX] = f.get_buffer(int(s["idx"]) * 4).to_int32_array()
		plant = plant or s["name"] == "leaf" or String(s["name"]).contains("rooibos")
		var st := SurfaceTool.new()
		st.create_from_arrays(arr)
		st.generate_tangents()
		im.add_surface(Mesh.PRIMITIVE_TRIANGLES, st.commit_to_arrays(), [], {}, null, s["name"])
	if not plant: # plants carry hand-made LODs; solid things use the engine's
		im.generate_lods(25.0, 60.0, [])
	var m: ArrayMesh = im.get_mesh()
	for i: int in m.get_surface_count():
		m.surface_set_name(i, im.get_surface_name(i))
	_save(m, "m_" + key)
