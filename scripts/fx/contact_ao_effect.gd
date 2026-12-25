class_name ContactAoEffect
extends CompositorEffect
## Contact shading that needs only the depth picture. The engine's own version makes the graphics chip draw the whole
## scene a second time for surface normals, which costs about a sixth of a frame. Used where nothing else needs them.

const SHADER_PATH := "res://assets/shaders/fx_contact_ao.glsl"

var radius := 0.55
var strength := 3.4
## Brightness of a white surface in direct sun, in the scene's own light units.
var lit := 1.0

var _rd: RenderingDevice
var _shader: RID
var _pipeline: RID
var _nearest: RID
var _frame := 0


func _init() -> void:
	effect_callback_type = EFFECT_CALLBACK_TYPE_POST_OPAQUE
	access_resolved_color = true
	access_resolved_depth = true
	RenderingServer.call_on_render_thread(_setup)


func _spirv() -> RDShaderSPIRV:
	var file := load(SHADER_PATH) as RDShaderFile
	return file.get_spirv() if file != null else null


func _setup() -> void:
	_rd = RenderingServer.get_rendering_device()
	if _rd == null:
		return
	var code := _spirv()
	if code == null:
		push_warning("Contact shading shader missing; effect disabled")
		return
	_shader = _rd.shader_create_from_spirv(code)
	if _shader.is_valid():
		_pipeline = _rd.compute_pipeline_create(_shader)
		_nearest = _rd.sampler_create(RDSamplerState.new())


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and _rd != null:
		for r: RID in [_shader, _nearest]: # the pipeline goes with its shader
			if r.is_valid():
				_rd.free_rid(r)


func _render_callback(_type: int, data: RenderData) -> void:
	if _rd == null or not _pipeline.is_valid():
		return
	var rb := data.get_render_scene_buffers() as RenderSceneBuffersRD
	var sd := data.get_render_scene_data()
	if rb == null or sd == null:
		return
	var size: Vector2i = rb.get_internal_size()
	if size.x < 16 or size.y < 16:
		return
	_frame = (_frame + 1) % 64
	var half := Vector2i(size.x / 2, size.y / 2)
	var ao: RID = rb.create_texture(&"km_fx", &"ao", RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT,
		RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT | RenderingDevice.TEXTURE_USAGE_STORAGE_BIT,
		RenderingDevice.TEXTURE_SAMPLES_1, half, 1, 1, true, false)
	var proj: Projection = sd.get_cam_projection()
	for view: int in rb.get_view_count():
		var color: RID = rb.get_color_layer(view)
		var depth: RID = rb.get_depth_layer(view)
		_pass(depth, depth, ao, size, half, proj, 0.0)
		_pass(depth, ao, color, size, size, proj, 1.0)


func _pass(depth: RID, ao: RID, dst: RID, size: Vector2i, area: Vector2i, proj: Projection, mode: float) -> void:
	var img := RDUniform.new()
	img.uniform_type = RenderingDevice.UNIFORM_TYPE_IMAGE
	img.binding = 2
	img.add_id(dst)
	var uset: RID = UniformSetCacheRD.get_cache(_shader, 0, [_tex(0, depth), _tex(1, ao), img] as Array[RDUniform])
	# Godot keeps depth reversed: 1 at the near plane.
	var bytes: PackedByteArray = PackedFloat32Array([size.x, size.y, 1.0 / proj.x.x, 1.0 / proj.y.y,
		proj.w.z, 1.0 + proj.z.z, radius, strength, lit, _frame, mode, 90.0]).to_byte_array()
	var list: int = _rd.compute_list_begin()
	_rd.compute_list_bind_compute_pipeline(list, _pipeline)
	_rd.compute_list_bind_uniform_set(list, uset, 0)
	_rd.compute_list_set_push_constant(list, bytes, bytes.size())
	_rd.compute_list_dispatch(list, ceili(area.x / 8.0), ceili(area.y / 8.0), 1)
	_rd.compute_list_end()


func _tex(binding: int, tex: RID) -> RDUniform:
	var u := RDUniform.new()
	u.uniform_type = RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE
	u.binding = binding
	u.add_id(_nearest)
	u.add_id(tex)
	return u
