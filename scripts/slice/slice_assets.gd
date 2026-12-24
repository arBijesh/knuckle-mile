class_name SliceAssets
extends RefCounted
## Compressed textures and meshes for the art slice, cached in scripts/slice/cache.
## Built once by slice_cache.gd from the licensed sources in _incoming (read as data only).

const CACHE := "res://scripts/slice/cache/"
static var _res: Dictionary[String, Resource] = {}


static func tex(id: String) -> Texture2D:
	return _load("t_" + id) as Texture2D


static func mesh(id: String) -> ArrayMesh:
	return _load("m_" + id) as ArrayMesh


static func has_mesh(id: String) -> bool:
	return FileAccess.file_exists(CACHE + "m_" + id + ".res")


static func shader(id: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://assets/shaders/slice_%s.gdshader" % id) as Shader
	m.set_shader_parameter("noise_tex", load("res://assets/shaders/fx_noise.png"))
	return m


static func _load(key: String) -> Resource:
	if not _res.has(key):
		var path: String = CACHE + key + ".res"
		if not FileAccess.file_exists(path):
			push_warning("Slice asset missing: %s (run scripts/slice/slice_cache.gd)" % key)
			_res[key] = null
		else:
			_res[key] = ResourceLoader.load(path)
	return _res[key]
