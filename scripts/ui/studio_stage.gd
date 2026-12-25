class_name StudioStage
extends SubViewportContainer
## A photo studio with the bike on a turntable: soft boxes overhead and at the sides, a dark polished
## floor and a long lens. The soft boxes are also in the sky, so paint and chrome reflect them.

const SKY_CODE := """
shader_type sky;
// Soft boxes as bright panels with feathered edges on a near-black room.
float panel(vec3 d, vec3 n, vec3 u, vec2 half_size, float feather) {
	float k = dot(d, n);
	if (k <= 0.02) return 0.0;
	vec3 r = normalize(cross(u, n));
	vec2 p = vec2(dot(d, r), dot(d, cross(n, r))) / k;
	vec2 e = smoothstep(half_size + feather, half_size - feather, abs(p));
	return e.x * e.y;
}
void sky() {
	vec3 c = mix(vec3(0.010, 0.011, 0.013), vec3(0.035, 0.037, 0.040), smoothstep(-0.2, 0.6, EYEDIR.y));
	c += vec3(1.00, 0.97, 0.93) * 9.0 * panel(EYEDIR, normalize(vec3(0.1, 1.0, 0.45)), vec3(0, 0, 1), vec2(1.2, 0.40), 0.05);
	c += vec3(0.86, 0.93, 1.00) * 5.0 * panel(EYEDIR, normalize(vec3(-0.9, 0.35, 0.75)), vec3(0, 1, 0), vec2(0.28, 0.62), 0.04);
	c += vec3(1.00, 0.88, 0.72) * 3.5 * panel(EYEDIR, normalize(vec3(0.9, 0.30, 0.8)), vec3(0, 1, 0), vec2(0.16, 0.70), 0.03);
	COLOR = c;
}
"""
const BACKDROP_CODE := """
shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
uniform vec3 base : source_color;
// The foot of the wall is the fog colour the floor fades to, so no corner shows.
void fragment() {
	float up = clamp((0.72 - UV.y) / 0.42, 0.0, 1.0);
	ALBEDO = mix(base, base * 0.12, smoothstep(0.0, 1.0, up));
}
"""
const HAZE := Color(0.15, 0.163, 0.172)
const MODEL_DIR := "res://assets/models/bikes"
const BIKE_PATH := "res://scripts/bike/bike_base.gd"

var turn_speed := 0.28
var look_offset := Vector2.ZERO     ## shifts the bike in frame, in metres at the bike
var distance := 6.0
var _view: SubViewport
var _table: Node3D
var _camera: Camera3D
var _shown := ""
var _flag: VehicleFlag
var _clock := 0.0


func _init() -> void:
	stretch = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	_view = SubViewport.new()
	_view.own_world_3d = true
	_view.msaa_3d = Viewport.MSAA_4X
	_view.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	_view.positional_shadow_atlas_size = 4096
	add_child(_view)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.006, 0.007, 0.008)
	var sky := Sky.new()
	var sky_mat := ShaderMaterial.new()
	sky_mat.shader = Shader.new()
	sky_mat.shader.code = SKY_CODE
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_256
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.55
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.1
	env.ssao_enabled = true
	env.ssao_radius = 0.6
	env.ssr_enabled = true
	env.ssr_max_steps = 96
	env.ssr_fade_in = 0.05
	env.ssr_fade_out = 1.5
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = HAZE
	env.fog_light_energy = 1.0
	env.fog_sky_affect = 0.0
	env.fog_depth_begin = 6.5
	env.fog_depth_end = 13.5
	env.fog_depth_curve = 1.0
	env.fog_density = 1.0
	var we := WorldEnvironment.new()
	we.environment = env
	_view.add_child(we)
	_light(Vector3(0.4, 4.6, 1.8), 4.5, Color("fff5ea"), 62.0, true)
	_light(Vector3(-4.2, 2.4, 2.4), 1.8, Color("dce9ff"), 48.0, false)
	_light(Vector3(4.2, 2.0, -2.8), 5.0, Color("ffdfb8"), 46.0, false)
	_floor()
	_table = Node3D.new()
	_table.rotation.y = 0.75
	_view.add_child(_table)
	_camera = Camera3D.new()
	_camera.fov = 24.0
	_view.add_child(_camera)
	_place_camera()


func _light(at: Vector3, energy: float, color: Color, angle: float, shadow: bool) -> void:
	var l := SpotLight3D.new()
	l.light_energy = energy
	l.light_color = color
	l.light_specular = 0.0     # highlights come from the soft boxes in the sky
	l.light_size = 0.9          # wide source, so shadow edges stay soft
	l.spot_range = 12.0
	l.spot_angle = angle
	l.spot_angle_attenuation = 0.6
	l.shadow_enabled = shadow
	l.shadow_blur = 2.5
	_view.add_child(l)
	l.look_at_from_position(at, Vector3(0, 0.45, 0), Vector3.FORWARD if absf(at.x) < 1.0 else Vector3.UP)


func _floor() -> void:
	var mesh := PlaneMesh.new()
	mesh.size = Vector2(40, 40)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.022, 0.024, 0.026)
	mat.metallic = 0.0
	mat.metallic_specular = 0.75
	mat.roughness = 0.13
	mesh.material = mat
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	_view.add_child(mi)
	var wall := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(34, 14)
	var wm := ShaderMaterial.new()
	wm.shader = Shader.new()
	wm.shader.code = BACKDROP_CODE
	wm.set_shader_parameter("base", HAZE)
	quad.material = wm
	wall.mesh = quad
	wall.position = Vector3(0, 2.2, -9.0)
	_view.add_child(wall)


func _place_camera() -> void:
	if _camera:
		_camera.look_at_from_position(Vector3(look_offset.x, 1.05 + look_offset.y, distance),
			Vector3(look_offset.x, 0.56 + look_offset.y, 0.0))


## Puts a bike on the turntable. With no finished model for it, the studio stays empty.
func show_bike(id: String) -> void:
	if id == _shown or _table == null:
		return
	_shown = id
	for c in _table.get_children():
		c.queue_free()
	if not has_models() or not ResourceLoader.exists(BIKE_PATH):
		return
	var script := load(BIKE_PATH) as GDScript
	if script == null or not script.can_instantiate():
		return
	var bike: Node3D = script.new()
	bike.call("setup", null, Bikes.by_id(id), "You")
	bike.visible = false
	bike.ready.connect(_undress.bind(bike), CONNECT_DEFERRED)
	_table.add_child(bike)


static func has_models() -> bool:
	for f in ResourceLoader.list_directory(MODEL_DIR):
		if f.begins_with("km_") and f.ends_with(".glb"):
			return true
	return false


## Hides the rider and weapons, and shows the bike only if it is the real model.
func _undress(bike: Node3D) -> void:
	if not is_instance_valid(bike):
		return
	bike.set_process(false)
	bike.set_physics_process(false)
	var visual: Variant = bike.get("visual")
	if not visual is Node3D:
		return
	for key: String in ["rider_root", "_pipe", "_chain"]:
		var part: Variant = (visual as Node3D).get(key)
		if part is Node3D:
			(part as Node3D).visible = false
	bike.visible = bool((visual as Node3D).get("using_glb_bike"))
	if bike.visible:
		_flag = VehicleFlag.attach(bike, "bike")


func _process(delta: float) -> void:
	if is_visible_in_tree() and _table:
		_table.rotation.y += delta * turn_speed
		if is_instance_valid(_flag):       # a studio fan ahead of the bike, never quite steady
			_clock += delta
			var b := _flag.vehicle.global_basis
			_flag.set_motion(0.0, 0.0, b.z * (4.6 + 1.4 * sin(_clock * 0.9)) + b.x * 1.6 * sin(_clock * 0.55))
