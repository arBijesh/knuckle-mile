class_name FxLamp
extends Node3D
## A lit lamp facing its own -Z. The glow and cone are single cheap draws; the real light is optional and
## fades out with distance, so only nearby lamps cost anything.

enum Mode { GLOW, BEAM, FULL } ## glow only | glow + real light | glow + real light + visible cone

var light: SpotLight3D
var _glow: MeshInstance3D
var _cone: MeshInstance3D
var _energy: float = 0.0
var _cone_strength: float = 0.05

static var _quad: QuadMesh
static var _cones: Dictionary = {}
static var _mats: Dictionary = {}


## Vehicle headlight. shadows only makes sense for the player's own lamp.
static func headlight(mode: Mode = Mode.BEAM, shadows: bool = false) -> FxLamp:
	var l := FxLamp.new()
	l._build(mode, Color(1.0, 0.93, 0.82), 34.0, 80.0, 30.0, 0.045, 9.0)
	if l.light != null:
		l.light.shadow_enabled = shadows
		l.light.rotation.x = deg_to_rad(-5.0) # dipped: the pool starts just ahead of the wheel
	return l


## Tail or brake lamp: glow only.
static func tail_light() -> FxLamp:
	var l := FxLamp.new()
	l._build(Mode.GLOW, Color(1.0, 0.045, 0.02), 0.0, 0.0, 0.0, 0.0, 0.0)
	l._glow.scale = Vector3.ONE * 0.22
	return l


## Street lamp pointing down its -Z; aim the node at the ground.
static func street(color: Color = Color(1.0, 0.72, 0.42), height: float = 8.0) -> FxLamp:
	var l := FxLamp.new()
	l._build(Mode.FULL, color, 26.0, height * 2.4, 62.0, 0.022, height * 0.95)
	return l


## 0 off, 1 normal, above 1 brighter (full beam, braking).
func set_level(level: float) -> void:
	visible = level > 0.001
	if light != null:
		light.light_energy = _energy * level
	_glow.set_instance_shader_parameter(&"lamp_on", level)
	if _cone != null:
		_cone.set_instance_shader_parameter(&"strength", _cone_strength * level)


func _build(mode: Mode, color: Color, energy: float, reach: float, angle: float, cone: float, cone_len: float) -> void:
	_energy = energy
	_cone_strength = cone
	if _quad == null:
		_quad = QuadMesh.new()
		_quad.size = Vector2(2.0, 2.0)
	_glow = MeshInstance3D.new()
	_glow.mesh = _quad
	_glow.material_override = _mat("fx_glow", "glow_color", color)
	_glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_glow.extra_cull_margin = 3.0
	_glow.visibility_range_end = 600.0
	add_child(_glow)
	if mode != Mode.GLOW and energy > 0.0:
		light = SpotLight3D.new()
		light.light_color = color
		light.light_energy = energy
		light.spot_range = reach
		light.spot_angle = angle
		light.spot_attenuation = 1.1
		light.spot_angle_attenuation = 1.3
		light.shadow_enabled = false
		light.light_size = 0.0
		light.shadow_bias = 0.05
		light.light_volumetric_fog_energy = 0.6
		light.distance_fade_enabled = true
		light.distance_fade_begin = 90.0
		light.distance_fade_length = 40.0
		light.distance_fade_shadow = 40.0
		add_child(light)
	if mode == Mode.FULL:
		_cone = MeshInstance3D.new()
		_cone.mesh = _cone_mesh(cone_len, tan(deg_to_rad(minf(angle, 40.0) * 0.72)) * cone_len)
		_cone.material_override = _mat("fx_beam_cone", "beam_color", color)
		_cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_cone.visibility_range_end = 120.0
		_cone.set_instance_shader_parameter(&"strength", cone)
		add_child(_cone)


static func _mat(shader: String, param: String, color: Color) -> ShaderMaterial:
	var key: String = shader + color.to_html()
	if not _mats.has(key):
		var m := ShaderMaterial.new()
		m.shader = load("res://assets/shaders/%s.gdshader" % shader)
		m.set_shader_parameter(param, color)
		m.set_shader_parameter("noise_tex", load("res://assets/shaders/fx_noise.png"))
		_mats[key] = m
	return _mats[key]


## Open cone along -Z with smooth normals; UV.y runs from the lamp outwards.
static func _cone_mesh(length: float, radius: float) -> ArrayMesh:
	var key := Vector2(length, radius)
	if _cones.has(key):
		return _cones[key]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const SIDES := 28
	const RINGS := 6
	for r: int in RINGS + 1:
		var t: float = float(r) / RINGS
		for i: int in SIDES + 1:
			var a: float = TAU * i / SIDES
			var rad: float = lerpf(0.05, radius, t)
			st.set_normal(Vector3(cos(a), sin(a), radius / length).normalized())
			st.set_uv(Vector2(float(i) / SIDES, t))
			st.add_vertex(Vector3(cos(a) * rad, sin(a) * rad, -length * t))
	for r: int in RINGS:
		for i: int in SIDES:
			var k: int = r * (SIDES + 1) + i
			for v: int in [k, k + 1, k + SIDES + 1, k + 1, k + SIDES + 2, k + SIDES + 1]:
				st.add_index(v)
	var mesh: ArrayMesh = st.commit()
	_cones[key] = mesh
	return mesh
