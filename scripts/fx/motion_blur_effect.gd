class_name MotionBlurEffect
extends CompositorEffect
## Camera and object motion blur plus distant road shimmer, run at internal resolution before upscaling.
## Blur length follows a fixed shutter time, so it looks the same at any frame rate.

const SHADER_PATH := "res://assets/shaders/fx_motion_blur.glsl"
const SHUTTER := 1.0 / 90.0
## Longest smear at normal strength, as a share of the picture height.
const LONGEST := 0.05

## Shutter time against SHUTTER: a camera in daylight uses a shorter one, and the road keeps its grain at speed.
var shutter: float = 1.0

## User strength 0..1 (0 and no haze skips all GPU work).
var strength: float = 0.5
## Shimmer amplitude in internal pixels.
var haze: float = 0.0

var _rd: RenderingDevice
var _shader: RID
var _pipeline: RID
var _linear: RID
var _nearest: RID
var _last_usec: int = 0
var _dt: float = 1.0 / 60.0
var _prev: Dictionary = {}


func _init() -> void:
	effect_callback_type = EFFECT_CALLBACK_TYPE_POST_TRANSPARENT
	needs_motion_vectors = true
	access_resolved_color = true
	access_resolved_depth = true
	RenderingServer.call_on_render_thread(_setup)


func _setup() -> void:
	_rd = RenderingServer.get_rendering_device()
	if _rd == null:
		return
	var file := load(SHADER_PATH) as RDShaderFile
	if file == null:
		push_warning("Motion blur shader missing; effect disabled")
		return
	_shader = _rd.shader_create_from_spirv(file.get_spirv())
	if not _shader.is_valid():
		return
	_pipeline = _rd.compute_pipeline_create(_shader)
	var ss := RDSamplerState.new()
	ss.min_filter = RenderingDevice.SAMPLER_FILTER_LINEAR
	ss.mag_filter = RenderingDevice.SAMPLER_FILTER_LINEAR
	_linear = _rd.sampler_create(ss)
	_nearest = _rd.sampler_create(RDSamplerState.new())


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and _rd != null:
		for r: RID in [_shader, _linear, _nearest]: # the pipeline goes with its shader
			if r.is_valid():
				_rd.free_rid(r)


func _render_callback(_type: int, data: RenderData) -> void:
	if _rd == null or not _pipeline.is_valid():
		return
	var now: int = Time.get_ticks_usec()
	if _last_usec > 0:
		# Smoothed, so an uneven frame does not make the smear length flicker.
		_dt = lerpf(_dt, clampf((now - _last_usec) * 1e-6, 0.002, 0.05), 0.15)
	_last_usec = now
	if strength <= 0.001 and haze <= 0.001:
		return
	var rb := data.get_render_scene_buffers() as RenderSceneBuffersRD
	var sd := data.get_render_scene_data()
	if rb == null or sd == null:
		return
	var size: Vector2i = rb.get_internal_size()
	if size.x < 8 or size.y < 8:
		return
	var scratch: RID = rb.create_texture(&"km_fx", &"blur", RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT,
		RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT | RenderingDevice.TEXTURE_USAGE_STORAGE_BIT,
		RenderingDevice.TEXTURE_SAMPLES_1, size, 1, 1, true, false)
	var proj: Projection = sd.get_cam_projection()
	var xf: Transform3D = sd.get_cam_transform()
	var key: int = rb.get_instance_id()
	var cur: Projection = proj * Projection(xf.affine_inverse())
	if _prev.size() > 4:
		_prev.clear()
	var old: Projection = _prev.get(key, cur)
	_prev[key] = cur
	var m: Projection = old * cur.inverse()
	var near: float = proj.get_z_near()
	for view: int in rb.get_view_count():
		var color: RID = rb.get_color_layer(view)
		var depth: RID = rb.get_depth_layer(view)
		var vel: RID = rb.get_velocity_layer(view)
		_pass(color, depth, vel, scratch, size, m, near, 0.0)
		_pass(scratch, depth, vel, color, size, m, near, 1.0)


func _pass(src: RID, depth: RID, vel: RID, dst: RID, size: Vector2i, m: Projection, near: float, mode: float) -> void:
	var uniforms: Array[RDUniform] = [_tex(0, _linear, src), _tex(1, _nearest, depth), _tex(2, _nearest, vel)]
	var img := RDUniform.new()
	img.uniform_type = RenderingDevice.UNIFORM_TYPE_IMAGE
	img.binding = 3
	img.add_id(dst)
	uniforms.append(img)
	var uset: RID = UniformSetCacheRD.get_cache(_shader, 0, uniforms)
	var pc := PackedFloat32Array([
		m.x.x, m.x.y, m.x.z, m.x.w, m.y.x, m.y.y, m.y.z, m.y.w,
		m.z.x, m.z.y, m.z.z, m.z.w, m.w.x, m.w.y, m.w.z, m.w.w,
		size.x, size.y, strength * 2.0 * SHUTTER * shutter / _dt, LONGEST * strength * 2.0,
		haze, fmod(Time.get_ticks_msec() * 0.001, 100.0), near, mode])
	var bytes: PackedByteArray = pc.to_byte_array()
	var list: int = _rd.compute_list_begin()
	_rd.compute_list_bind_compute_pipeline(list, _pipeline)
	_rd.compute_list_bind_uniform_set(list, uset, 0)
	_rd.compute_list_set_push_constant(list, bytes, bytes.size())
	_rd.compute_list_dispatch(list, ceili(size.x / 8.0), ceili(size.y / 8.0), 1)
	_rd.compute_list_end()


func _tex(binding: int, sampler: RID, tex: RID) -> RDUniform:
	var u := RDUniform.new()
	u.uniform_type = RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE
	u.binding = binding
	u.add_id(sampler)
	u.add_id(tex)
	return u
