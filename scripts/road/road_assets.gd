class_name RoadAssets
extends RefCounted
## Finds textures and models at run time and supplies procedural stand-ins, so a missing file
## costs looks and a warning, never a crash. Everything is cached for the life of the program.

const TEX_ROOT := "res://assets/textures"
const MODEL_ROOT := "res://assets/models"
const SHADER_ROOT := "res://assets/shaders/%s.gdshader"

const MAP_WORDS: Dictionary[String, Array] = {
	"color": ["_diff", "albedo", "basecolor", "base_color", "_color", "_col", "diffuse"],
	"normal": ["nor_gl", "normalgl", "normal_gl", "_normal", "_nor", "_nrm"],
	"rough": ["rough", "_arm", "_orm"],
}

static var _files: Dictionary[String, PackedStringArray] = {}
static var _textures: Dictionary[String, Texture2D] = {}
static var _means: Dictionary[String, Vector3] = {}
static var _meshes: Dictionary[String, Mesh] = {}
static var _generated: Dictionary[String, Texture2D] = {}


# ---------------------------------------------------------------- lookup

static func _scan(root: String) -> PackedStringArray:
	if _files.has(root):
		return _files[root]
	var out := PackedStringArray()
	var todo: Array[String] = [root]
	while not todo.is_empty():
		var dir: String = todo.pop_back()
		for f: String in ResourceLoader.list_directory(dir):
			if f.ends_with("/"):
				todo.append(dir.path_join(f.trim_suffix("/")))
			else:
				out.append(dir.path_join(f))
	out.sort()
	_files[root] = out
	return out


static func find_texture(words: Array, map: String) -> Texture2D:
	var key: String = "%s|%s" % [",".join(PackedStringArray(words)), map]
	if _textures.has(key):
		return _textures[key]
	var hit: Texture2D = null
	for w: String in words:
		for path: String in _scan(TEX_ROOT):
			var low: String = path.trim_prefix(TEX_ROOT).to_lower()
			if not low.contains(w) or not (low.get_extension() in ["png", "jpg", "jpeg", "webp", "ktx2", "tres"]):
				continue
			var file: String = low.get_file()
			for m: String in MAP_WORDS[map]:
				if file.contains(m):
					hit = ResourceLoader.load(path) as Texture2D
					break
			if hit != null:
				break
		if hit != null:
			break
	if hit == null and map == "color":
		push_warning("RoadAssets: no %s texture for %s, using the procedural one" % [map, words])
	_textures[key] = hit
	return hit


## Textures imported without mipmaps sparkle on a road at speed, so build and compress them here.
static func _with_mipmaps(tex: Texture2D, normal: bool) -> Texture2D:
	if tex == null:
		return null
	var img: Image = tex.get_image()
	if img == null or img.is_empty() or img.has_mipmaps():
		return tex
	img = img.duplicate()
	if img.is_compressed() and img.decompress() != OK:
		return tex
	if img.get_width() > 2048:
		img.resize(2048, 2048 * img.get_height() / img.get_width(), Image.INTERPOLATE_BILINEAR)
	img.generate_mipmaps(normal)
	if not normal:
		img.compress(Image.COMPRESS_S3TC)
	return ImageTexture.create_from_image(img)


## Average linear colour, so shaders can lay a photo's detail over the venue palette.
static func texture_mean(tex: Texture2D) -> Vector3:
	var key := str(tex.get_instance_id())
	if _means.has(key):
		return _means[key]
	var img: Image = tex.get_image()
	var mean := Vector3(0.2, 0.2, 0.2)
	if img != null and not img.is_empty():
		img = img.duplicate()
		if not img.is_compressed() or img.decompress() == OK:
			img.clear_mipmaps()
			img.convert(Image.FORMAT_RGB8)
			img.resize(256, 256, Image.INTERPOLATE_NEAREST)
			img.resize(16, 16, Image.INTERPOLATE_BILINEAR)
			var sum := Vector3.ZERO
			for y: int in 16:
				for x: int in 16:
					var c: Color = img.get_pixel(x, y).srgb_to_linear()
					sum += Vector3(c.r, c.g, c.b)
			mean = sum / 256.0
	_means[key] = mean
	return mean


## Sets a texture, its "has" switch and optionally its mean on a material, if the texture exists.
static func bind(m: ShaderMaterial, words: Array, map: String, slot: String, has_slot: String, mean_slot: String = "") -> void:
	var tex: Texture2D = find_texture(words, map)
	if tex == null:
		return
	m.set_shader_parameter(slot, tex)
	m.set_shader_parameter(has_slot, 1.0)
	if mean_slot != "":
		m.set_shader_parameter(mean_slot, texture_mean(tex))


## Fallback folders in assets/textures for each cached surface.
const LAYERS: Dictionary[String, Array] = {
	"asphalt": ["asphalt_main", "asphalt"], "stones": ["rock_ground", "gravel"], "rock": ["rock/", "rock"],
	"sand": ["sand/", "sand"], "dirt": ["dirt"], "drygrass": ["grass_dry", "grass"], "grass": ["grass/", "grass"],
	"gravel": ["gravel"], "concrete": ["concrete"],
}


## Binds one photographed surface: colour (with height in alpha when it comes from the shared cache),
## its mean colour, normal and roughness maps. Empty slot names are skipped.
static func layer(m: ShaderMaterial, id: String, slot: String, mean_slot: String = "", n_slot: String = "", r_slot: String = "") -> void:
	var sets: Array[Array] = [[slot, "", "color"], [n_slot, "_n", "normal"], [r_slot, "_r", "rough"]]
	for e: Array in sets:
		if e[0] == "":
			continue
		var t: Texture2D = cached(id + String(e[1]))
		if t == null:
			t = find_texture(LAYERS[id], e[2])
		if t == null and e[2] != "color":
			t = flat_texture(Color(0.5, 0.5, 1.0) if e[2] == "normal" else Color(1.0, 0.9, 0.0))
		if t == null:
			t = flat_texture(Color(0.45, 0.45, 0.45))
		m.set_shader_parameter(e[0], t)
		if e[2] == "color" and mean_slot != "":
			m.set_shader_parameter(mean_slot, texture_mean(t).max(Vector3(0.02, 0.02, 0.02)))


## A ready-compressed texture from the shared cache, or null.
static func cached(id: String) -> Texture2D:
	var path: String = "res://assets/textures/road/%s.res" % id
	return ResourceLoader.load(path) as Texture2D if ResourceLoader.exists(path) else null


static func flat_texture(c: Color) -> Texture2D:
	var key: String = "flat_" + c.to_html()
	if not _generated.has(key):
		var img := Image.create_empty(4, 4, false, Image.FORMAT_RGBA8)
		img.fill(c)
		_generated[key] = ImageTexture.create_from_image(img)
	return _generated[key]


static func shader_material(shader_name: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	var sh: Shader = ResourceLoader.load(SHADER_ROOT % shader_name) as Shader
	if sh == null:
		push_warning("RoadAssets: missing shader %s" % shader_name)
		return m
	m.shader = sh
	m.set_shader_parameter("noise_tex", noise_rgb() if shader_name in RGB_NOISE else noise())
	if shader_name == "road_prop":
		m.set_shader_parameter("grain_nrm", grain_normal())
	return m


static func font() -> Font:
	for path: String in _scan("res://assets/fonts"):
		if path.get_extension().to_lower() in ["ttf", "otf"]:
			var f: Font = ResourceLoader.load(path) as Font
			if f != null:
				return f
	return ThemeDB.fallback_font


## A prepared model from assets/models/road (built by road_cache.gd), or null. Plants and rocks come without materials.
static func model(id: String) -> Mesh:
	return _mesh_at("res://assets/models/road/%s.res" % id)


static func _mesh_at(path: String) -> Mesh:
	if not _meshes.has(path):
		_meshes[path] = ResourceLoader.load(path) as Mesh if ResourceLoader.exists(path) else null
	return _meshes[path]


## Binds the maps of a scan: colour, normal, roughness.
static func maps(m: ShaderMaterial, id: String, slots: Array) -> void:
	for i: int in slots.size():
		var t: Texture2D = cached(id + ["", "_n", "_r"][i])
		if t != null:
			m.set_shader_parameter(slots[i], t)


static func scan_material(id: String, tint: Color, keep: float, gain: float, dust: float, sea: float) -> ShaderMaterial:
	var m: ShaderMaterial = shader_material("road_scan")
	maps(m, id, ["albedo_tex", "normal_tex", "arm_tex"])
	m.set_shader_parameter("tint", tint)
	m.set_shader_parameter("keep_colour", keep)
	m.set_shader_parameter("gain", gain)
	m.set_shader_parameter("top_dust", dust)
	m.set_shader_parameter("sea_level", sea)
	return m


## Crossed cards showing a tree baked from two sides, for distances where a real mesh is wasted.
## size is the square the picture covers in metres.
static func card(file: String, size: float) -> Mesh:
	var key: String = "card:" + file
	if _meshes.has(key):
		return _meshes[key]
	var m := ArrayMesh.new()
	for k: int in 2:
		var path: String = "res://assets/models/road/card_%s_%d.res" % [file, k]
		if not ResourceLoader.exists(path):
			_meshes[key] = null
			return null
		var axis: Vector3 = Vector3.RIGHT if k == 0 else Vector3.FORWARD
		var h: float = size * 0.5
		var ps: Array[Vector3] = [-axis * h, axis * h, axis * h + Vector3.UP * size, -axis * h + Vector3.UP * size]
		var uv: Array[Vector2] = [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i: int in [0, 1, 2, 0, 2, 3]:
			# rounded normals so the flat card shades like a crown
			st.set_normal((axis * (uv[i].x - 0.5) * 1.4 + Vector3.UP * 0.8).normalized())
			st.set_uv(uv[i])
			st.set_uv2(Vector2.ZERO)
			st.set_color(Color.WHITE)
			st.add_vertex(ps[i])
		var mat: ShaderMaterial = shader_material("road_foliage")
		mat.set_shader_parameter("leaf_tex", ResourceLoader.load(path))
		mat.set_shader_parameter("translucency", 0.25)
		mat.set_shader_parameter("cutoff", 0.36)
		st.set_material(mat)
		st.commit(m)
	_meshes[key] = m
	return m


# ---------------------------------------------------------------- generated textures

const RGB_NOISE: Array[String] = ["road_surface", "road_ground", "road_grass", "road_facade", "road_leaf", "road_leaf_cut", "road_scan",
		"road_steel", "road_wire", "road_sea", "road_kit"]

## Three independent tiling noises in one texture.
static func noise_rgb() -> Texture2D:
	const PATH := "res://assets/shaders/fx_noise.png"
	return ResourceLoader.load(PATH) as Texture2D if ResourceLoader.exists(PATH) else noise()


static func noise() -> Texture2D:
	if not _generated.has("noise"):
		var n := FastNoiseLite.new()
		n.seed = 4211
		n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		n.frequency = 0.012
		n.fractal_octaves = 5
		var img: Image = n.get_seamless_image(512, 512)
		img.generate_mipmaps()
		_generated["noise"] = ImageTexture.create_from_image(img)
	return _generated["noise"]


static func grain_normal() -> Texture2D:
	if not _generated.has("grain"):
		var n := FastNoiseLite.new()
		n.seed = 977
		n.noise_type = FastNoiseLite.TYPE_CELLULAR
		n.cellular_return_type = FastNoiseLite.RETURN_DISTANCE
		n.frequency = 0.06
		n.fractal_octaves = 3
		var img: Image = n.get_seamless_image(512, 512)
		img.convert(Image.FORMAT_RGBA8)
		img.bump_map_to_normal_map(5.0)
		img.generate_mipmaps(true)
		_generated["grain"] = ImageTexture.create_from_image(img)
	return _generated["grain"]
