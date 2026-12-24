class_name FxMaterials
extends RefCounted
## Shared, cached photographic materials. Same arguments return the same material, so draws batch.
## All work on meshes without UVs or tangents; dirt heights are in the mesh's own space, in metres.

const DIR := "res://assets/shaders/"
static var _cache: Dictionary = {}


## Clearcoat vehicle paint. metallic 0 = solid colour, 0.6 = metallic. Per-node colour: set_tint().
static func paint(color: Color, metallic: float = 0.55, flake: float = 0.35, dirt: float = 0.15,
		dirt_low: float = 0.1, dirt_high: float = 0.9, livery: Texture2D = null) -> ShaderMaterial:
	return _make("fx_paint", {"base_color": color, "metallic_amount": metallic, "flake": flake, "dirt": dirt,
		"dirt_low": dirt_low, "dirt_high": dirt_high, "livery_tex": livery})


static func chrome(dirt: float = 0.08) -> ShaderMaterial:
	return _make("fx_metal", {"rough": 0.035, "dirt": dirt})


## axis: object-space direction of the brush lines.
static func brushed_metal(color: Color = Color(0.72, 0.73, 0.74), rough: float = 0.30, axis: Vector3 = Vector3.BACK, dirt: float = 0.15) -> ShaderMaterial:
	return _make("fx_metal", {"metal_color": color, "rough": rough, "brushed": 1.0, "brush_axis": axis, "dirt": dirt})


static func cast_metal(color: Color = Color(0.32, 0.32, 0.33), rough: float = 0.52, dirt: float = 0.3) -> ShaderMaterial:
	return _make("fx_metal", {"metal_color": color, "rough": rough, "brushed": 0.0, "dirt": dirt})


## Steel exhaust with blue and straw heat tint.
static func exhaust(heat: float = 0.7) -> ShaderMaterial:
	return _make("fx_metal", {"metal_color": Color(0.66, 0.64, 0.61), "rough": 0.20, "heat": heat, "dirt": 0.2})


static func rubber(dirt: float = 0.35) -> ShaderMaterial:
	return _make("fx_fabric", {"base_color": Color(0.022, 0.022, 0.023), "rough": 0.72, "rough_var": 0.2, "spec": 0.35,
		"grain_scale": 14.0, "grain_depth": 0.12, "scuff": 0.35, "sheen": 0.0, "dirt": dirt, "dirt_low": -0.4, "dirt_high": 0.4})


static func leather(color: Color = Color(0.030, 0.027, 0.025), creases: float = 0.6, dirt: float = 0.18) -> ShaderMaterial:
	return _make("fx_fabric", {"base_color": color, "rough": 0.46, "rough_var": 0.35, "spec": 0.5, "grain_scale": 9.0,
		"grain_depth": 0.22, "crease_depth": creases * 0.3, "scuff": 0.35, "sheen": 0.06, "dirt": dirt})


static func textile(color: Color, dirt: float = 0.2) -> ShaderMaterial:
	return _make("fx_fabric", {"base_color": color, "rough": 0.92, "rough_var": 0.1, "spec": 0.2, "grain_scale": 22.0,
		"grain_depth": 0.25, "crease_depth": 0.2, "scuff": 0.1, "sheen": 0.35, "dirt": dirt})


static func plastic(color: Color = Color(0.03, 0.03, 0.032), rough: float = 0.48, dirt: float = 0.25) -> ShaderMaterial:
	return _make("fx_fabric", {"base_color": color, "rough": rough, "rough_var": 0.15, "spec": 0.5, "grain_scale": 30.0,
		"grain_depth": 0.12, "scuff": 0.15, "sheen": 0.0, "dirt": dirt})


## Mirror-coated opaque visor.
static func visor(coat: Color = Color(0.9, 0.55, 0.25), coating: float = 0.35) -> ShaderMaterial:
	return _make("fx_visor", {"coat_color": coat, "coating": coating, "iridescence": 0.35})


## Dark opaque window for traffic: cheap, sorts correctly, takes reflections.
static func window() -> ShaderMaterial:
	return _make("fx_visor", {"glass_color": Color(0.014, 0.017, 0.018), "coating": 0.0, "dirt": 0.18})


static func clear_glass(opacity: float = 0.16) -> ShaderMaterial:
	return _make("fx_glass", {"opacity": opacity})


## Lamp lens. Drive brightness per node with set_lamp().
static func lens(color: Color = Color(1.0, 0.95, 0.88), energy: float = 12.0, ribs: float = 0.0) -> ShaderMaterial:
	return _make("fx_lens", {"lens_color": color, "energy": energy, "ribs": ribs})


static func asphalt(wetness: float = 0.0, tint: Color = Color(0.36, 0.36, 0.355)) -> ShaderMaterial:
	return _make("fx_asphalt", {"wetness": wetness, "tint": tint})


static func set_tint(node: GeometryInstance3D, color: Color) -> void:
	node.set_instance_shader_parameter(&"tint", color)


static func set_lamp(node: GeometryInstance3D, on: float) -> void:
	node.set_instance_shader_parameter(&"lamp_on", on)


## Drops the shared materials. Call when leaving to the menu if memory matters; nodes keep what they use.
static func clear_cache() -> void:
	_cache.clear()


static func _make(shader: String, params: Dictionary) -> ShaderMaterial:
	var key: String = shader + str(params)
	if _cache.has(key):
		return _cache[key]
	var m := ShaderMaterial.new()
	m.shader = load(DIR + shader + ".gdshader")
	for k: String in params:
		if params[k] != null:
			m.set_shader_parameter(k, params[k])
	m.set_shader_parameter("noise_tex", load(DIR + "fx_noise.png"))
	match shader:
		"fx_paint":
			m.set_shader_parameter("flake_tex", load(DIR + "fx_flake.png"))
		"fx_fabric":
			m.set_shader_parameter("grain_tex", load(DIR + "fx_leather_n.png"))
		"fx_asphalt":
			m.set_shader_parameter("arh_tex", load(DIR + "fx_asphalt_arh.png"))
			m.set_shader_parameter("normal_tex", load(DIR + "fx_asphalt_n.png"))
	_cache[key] = m
	return m
