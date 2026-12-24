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

const IMPOSTOR_PATH := "res://assets/textures/impostors/%s_%d.png"

## Real models for each prop kind: files in assets/models/props whose name starts with one of the words.
## Files are already at real-world scale. "h" rescales a kind that borrows another kind's model.
const MODELS: Dictionary[String, Dictionary] = {
	"conifer": {"words": ["pine_tree"], "h": 0.0},
	"broadleaf": {"words": ["oak_tree"], "h": 0.0},
	"palm": {"words": ["fan_palm"], "h": 0.0},
	"cactus": {"words": ["saguaro"], "h": 0.0},
	"rock": {"words": ["boulder_"], "h": 0.0},
	"cliff": {"words": ["cliff_"], "h": 0.0},
	"fern": {"words": ["fern"], "h": 0.0},
	"scrub": {"words": ["shrub_04", "rooibos"], "h": 0.0},
	"juniper": {"words": ["shrub_02"], "h": 2.2},
	"shack": {"words": ["farmhouse"], "h": 0.0},
	"beach_house": {"words": ["bungalow", "farmhouse"], "h": 0.0},
	"warehouse": {"words": ["warehouse"], "h": 0.0},
	"tank": {"words": ["grain_bin"], "h": 0.0},
}

static var _files: Dictionary[String, PackedStringArray] = {}
static var _textures: Dictionary[String, Texture2D] = {}
static var _means: Dictionary[String, Vector3] = {}
static var _models: Dictionary[String, Array] = {}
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
	var path: String = "res://scripts/slice/cache/t_%s.res" % id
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
	if shader_name in ["road_rock", "road_prop"]:
		m.set_shader_parameter("grain_nrm", grain_normal())
	return m


static func font() -> Font:
	for path: String in _scan("res://assets/fonts"):
		if path.get_extension().to_lower() in ["ttf", "otf"]:
			var f: Font = ResourceLoader.load(path) as Font
			if f != null:
				return f
	return ThemeDB.fallback_font


## Variants of a prop kind, each [{mesh, xform}] with its base at y = 0 and real height. Empty if none.
static func models(kind: String) -> Array:
	if _models.has(kind):
		return _models[kind]
	var out: Array = []
	if MODELS.has(kind):
		var spec: Dictionary = MODELS[kind]
		for path: String in _scan(MODEL_ROOT):
			if not (path.get_extension().to_lower() in ["glb", "gltf"]) or not _matches(path.get_file().to_lower(), spec):
				continue
			var scene: PackedScene = ResourceLoader.load(path) as PackedScene
			if scene != null:
				var parts: Array = _flatten(scene, float(spec["h"]))
				if not parts.is_empty():
					parts[0]["file"] = path.get_file().get_basename()
					out.append(parts)
		if out.is_empty():
			push_warning("RoadAssets: no model for '%s', using the procedural mesh" % kind)
	_models[kind] = out
	return out


static func _matches(file: String, spec: Dictionary) -> bool:
	for w: String in spec["words"]:
		if file.begins_with(w):
			return true
	return false


## Crossed cards showing a tree baked from two sides, for distances where the real mesh is wasted.
## size is the square the picture covers in metres. Returns null if the pictures are missing.
static func impostor(file: String, size: float) -> Mesh:
	var m := ArrayMesh.new()
	for k: int in 2:
		var path: String = IMPOSTOR_PATH % [file, k]
		if not ResourceLoader.exists(path):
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
		st.set_material(mat)
		st.commit(m)
	return m


## Imported materials: accept the per-instance tint, let light through leaves, keep leaf edges crisp.
static func _prepare(mesh: Mesh) -> void:
	for i: int in mesh.get_surface_count():
		var m: BaseMaterial3D = mesh.surface_get_material(i) as BaseMaterial3D
		if m == null:
			continue
		m.vertex_color_use_as_albedo = true
		if m.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
			m.alpha_scissor_threshold = 0.35
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
			m.backlight_enabled = true
			m.backlight = Color(0.22, 0.26, 0.12)
			m.metallic_specular = 0.25


static func _flatten(scene: PackedScene, height: float) -> Array:
	var root: Node = scene.instantiate()
	var parts: Array = []
	var box := AABB()
	var todo: Array = [[root, Transform3D.IDENTITY]]
	while not todo.is_empty():
		var it: Array = todo.pop_back()
		var node: Node = it[0]
		var xf: Transform3D = it[1]
		if node is Node3D:
			xf = xf * (node as Node3D).transform
		if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
			var mesh: Mesh = (node as MeshInstance3D).mesh
			_prepare(mesh)
			var b: AABB = xf * mesh.get_aabb()
			box = b if parts.is_empty() else box.merge(b)
			parts.append({"mesh": mesh, "xform": xf})
		for c: Node in node.get_children():
			todo.append([c, xf])
	root.free()
	if parts.is_empty():
		return parts
	var k: float = height / maxf(box.size.y, 0.001) if height > 0.0 else 1.0
	var c0: Vector3 = box.get_center()
	var fix := Transform3D(Basis.from_scale(Vector3.ONE * k), Vector3(-c0.x, -box.position.y, -c0.z) * k)
	parts[0]["size"] = maxf(box.size.y, maxf(box.size.x, box.size.z)) * k
	for p: Dictionary in parts:
		p["xform"] = fix * (p["xform"] as Transform3D)
	return parts


# ---------------------------------------------------------------- generated textures

const RGB_NOISE: Array[String] = ["road_surface", "road_ground", "road_grass", "road_facade"]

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


## Alpha cards painted stroke by stroke. RGB carries leaf colour everywhere so mips do not go dark.
static func leaf(kind: String) -> Texture2D:
	var key: String = "leaf_" + kind
	if _generated.has(key):
		return _generated[key]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(kind)
	var size: int = 256
	var img := Image.create_empty(size, size, false, Image.FORMAT_RGBA8)
	match kind:
		"needle":
			img.fill(Color(0.13, 0.19, 0.09, 0.0))
			_stroke(img, Vector2(4, 128), Vector2(250, 132), 3.0, 1.0, Color(0.26, 0.19, 0.12))
			for t: int in 15:
				var bx: float = 14.0 + t * 15.5
				for sg: float in [-1.0, 1.0]:
					var a := Vector2(bx, 129)
					var l: float = lerpf(98.0, 26.0, float(t) / 14.0) * rng.randf_range(0.8, 1.05)
					var dir := Vector2(0.62, sg * 0.78).rotated(rng.randf_range(-0.12, 0.12))
					var e: Vector2 = a + dir * l
					_stroke(img, a, e, 1.8, 1.0, Color(0.27, 0.20, 0.12))
					var nn: int = int(l / 1.9)
					for k: int in nn:
						var q: Vector2 = a.lerp(e, float(k) / nn)
						for s2: float in [-1.0, 1.0]:
							var nd: Vector2 = dir.rotated(s2 * rng.randf_range(0.5, 1.0)) * rng.randf_range(9.0, 16.0)
							_stroke(img, q, q + nd, 1.5, 0.7, _green(rng, Color(0.12, 0.20, 0.08), Color(0.27, 0.36, 0.15)))
		"clump":
			img.fill(Color(0.22, 0.28, 0.11, 0.0))
			for t: int in 26:
				var c := Vector2(128, 128) + Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf()) * 78.0
				_stroke(img, Vector2(128, 128), c, 1.6, 1.0, Color(0.28, 0.21, 0.14))
				for k: int in 11:
					var an: float = rng.randf() * TAU
					var p: Vector2 = c + Vector2.from_angle(an) * rng.randf_range(4.0, 22.0)
					_leaf_blade(img, p, an + rng.randf_range(-0.7, 0.7), rng.randf_range(9.0, 15.0), 3.8,
							_green(rng, Color(0.17, 0.25, 0.08), Color(0.42, 0.46, 0.18)))
		"frond":
			img.fill(Color(0.28, 0.34, 0.14, 0.0))
			_stroke(img, Vector2(2, 128), Vector2(252, 128), 3.2, 1.2, Color(0.46, 0.43, 0.22))
			for t: int in 58:
				var f: float = float(t) / 57.0
				for sg: float in [-1.0, 1.0]:
					var a := Vector2(8.0 + f * 238.0, 128)
					var l: float = 118.0 * sin(PI * clampf(f * 0.86 + 0.12, 0.0, 1.0)) * rng.randf_range(0.82, 1.0)
					_stroke(img, a, a + Vector2(0.52, sg * 0.86).rotated(rng.randf_range(-0.05, 0.05)) * l, 2.7, 0.6,
							_green(rng, Color(0.22, 0.30, 0.10), Color(0.45, 0.48, 0.21)))
		"grass", "dry_grass":
			var dry: bool = kind == "dry_grass"
			var lo := Color(0.44, 0.37, 0.20) if dry else Color(0.20, 0.27, 0.09)
			var hi := Color(0.72, 0.62, 0.39) if dry else Color(0.46, 0.50, 0.21)
			img.fill(Color(lo.lerp(hi, 0.5), 0.0))
			for t: int in (70 if dry else 110):
				var x: float = rng.randfn(128.0, 50.0 if not dry else 26.0)
				var h: float = rng.randf_range(90.0, 236.0) * (1.0 - absf(x - 128.0) / 300.0)
				var bend: float = rng.randf_range(-46.0, 46.0) + (x - 128.0) * (0.5 if not dry else 1.3)
				var col: Color = _green(rng, lo, hi)
				var prev := Vector2(x, 255)
				for k: int in range(1, 9):
					var f: float = k / 8.0
					var nx := Vector2(x + bend * f * f, 255.0 - h * f)
					_stroke(img, prev, nx, lerpf(3.0, 0.8, f - 0.125), lerpf(3.0, 0.8, f), col.darkened(0.45 * (1.0 - f)))
					prev = nx
		"fern":
			img.fill(Color(0.24, 0.32, 0.12, 0.0))
			_stroke(img, Vector2(2, 128), Vector2(250, 128), 2.4, 0.9, Color(0.33, 0.30, 0.15))
			for t: int in 27:
				var f: float = t / 26.0
				for sg: float in [-1.0, 1.0]:
					var a := Vector2(26.0 + f * 220.0, 128)
					var l: float = 96.0 * (1.0 - f * 0.93) * smoothstep(-0.1, 0.18, f)
					var dir := Vector2(0.38, sg * 0.92)
					var col: Color = _green(rng, Color(0.18, 0.28, 0.08), Color(0.36, 0.46, 0.17))
					var nn: int = maxi(int(l / 5.0), 1)
					for k: int in nn:
						_leaf_blade(img, a + dir * l * (float(k) / nn), dir.angle(), lerpf(9.0, 3.0, float(k) / nn), 3.0, col)
	img.generate_mipmaps()
	_generated[key] = ImageTexture.create_from_image(img)
	return _generated[key]


static func _green(rng: RandomNumberGenerator, a: Color, b: Color) -> Color:
	return a.lerp(b, rng.randf())


static func _stroke(img: Image, a: Vector2, b: Vector2, w0: float, w1: float, col: Color) -> void:
	var n: int = maxi(int(a.distance_to(b)), 1)
	var bounds := Rect2i(Vector2i.ZERO, img.get_size())
	for i: int in n + 1:
		var f: float = float(i) / n
		var w: float = maxf(lerpf(w0, w1, f), 0.9)
		var p: Vector2 = a.lerp(b, f) - Vector2(w, w) * 0.5
		var r := Rect2i(Vector2i(p.round()), Vector2i(maxi(roundi(w), 1), maxi(roundi(w), 1))).intersection(bounds)
		if r.has_area():
			img.fill_rect(r, Color(col, 1.0))


static func _leaf_blade(img: Image, p: Vector2, ang: float, l: float, w: float, col: Color) -> void:
	var d := Vector2.from_angle(ang)
	_stroke(img, p, p + d * l * 0.5, 1.0, w, col)
	_stroke(img, p + d * l * 0.5, p + d * l, w, 1.0, col.lightened(0.08))
