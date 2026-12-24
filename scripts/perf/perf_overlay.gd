class_name PerfOverlay
extends CanvasLayer
## Performance overlay, toggled with F3. Add once: add_child(PerfOverlay.new()). Starts hidden, and
## does no measuring while hidden.

const HISTORY := 1000
const REFRESH := 0.25

static var _measured := {}  ## viewport instance id -> number of users

var _label: Label
var _ms := PackedFloat32Array()
var _head := 0
var _last_us := 0
var _wait := 0.0
var _cpu := 0.0
var _gpu := 0.0


static func measuring(vp: Viewport) -> bool:
	return _measured.has(vp.get_instance_id())


## Counted: every user turns it on once and off once, and timing stops with the last one.
static func set_measuring(vp: Viewport, on: bool) -> void:
	var id := vp.get_instance_id()
	var users := maxi(int(_measured.get(id, 0)) + (1 if on else -1), 0)
	if users > 0:
		_measured[id] = users
	else:
		_measured.erase(id)
	RenderingServer.viewport_set_measure_render_time(vp.get_viewport_rid(), users > 0)


func _init() -> void:
	layer = 120
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false


func _ready() -> void:
	_label = Label.new()
	_label.position = Vector2(48, 250) # below the race place and time, above the rival and condition panels
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.add_theme_font_size_override("font_size", 18)
	_label.add_theme_constant_override("outline_size", 6)
	_label.add_theme_color_override("font_outline_color", Color.BLACK)
	add_child(_label)
	set_process(visible)


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key and key.pressed and not key.echo and key.physical_keycode == KEY_F3:
		show_overlay(not visible)


func show_overlay(on: bool) -> void:
	if on == visible:
		return
	visible = on
	set_process(on)
	if on:
		set_measuring(get_viewport(), true)
		_ms.clear()
		_head = 0
		_last_us = 0
	else:
		set_measuring(get_viewport(), false)


func _exit_tree() -> void:
	if visible:
		set_measuring(get_viewport(), false)


func _process(delta: float) -> void:
	var now := Time.get_ticks_usec()
	if _last_us > 0 and DisplayServer.window_can_draw():
		var ms := (now - _last_us) / 1000.0
		if _ms.size() < HISTORY:
			_ms.append(ms)
		else:
			_ms[_head] = ms
			_head = (_head + 1) % HISTORY
	_last_us = now
	var rid := get_viewport().get_viewport_rid()
	_cpu = lerpf(_cpu, RenderingServer.viewport_get_measured_render_time_cpu(rid)
			+ RenderingServer.get_frame_setup_time_cpu(), 0.1)
	_gpu = lerpf(_gpu, RenderingServer.viewport_get_measured_render_time_gpu(rid), 0.1)
	_wait -= delta
	if _wait <= 0.0 and not _ms.is_empty():
		_wait = REFRESH
		_label.text = _text()


func _text() -> String:
	var st := FrameStats.summary(_ms)
	var vp := get_viewport()
	var mb := 1.0 / 1048576.0
	return "%d fps   1%% low %d   median %.1f ms   worst %.1f ms\n" % [
			roundi(Engine.get_frames_per_second()), roundi(st.low1_fps), st.median_ms, st.worst_ms] \
		+ "GPU %.1f ms   render CPU %.1f ms   main loop, slowest %.1f ms incl. display wait\n" % [
			_gpu, _cpu, Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0] \
		+ "%d draw calls   %.2f M triangles   %d objects\n" % [
			Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
			Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1e6,
			Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)] \
		+ "video %d MB (textures %d)   engine heap %d MB\n" % [
			Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) * mb,
			Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) * mb, OS.get_static_memory_usage() * mb] \
		+ "%dx%d at %d%%   %s   on-demand pipelines %d" % [
			DisplayServer.window_get_size().x, DisplayServer.window_get_size().y,
			roundi(vp.scaling_3d_scale * 100.0), FramePacing.LABELS[FramePacing.current],
			Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_DRAW)]
