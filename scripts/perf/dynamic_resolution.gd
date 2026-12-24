class_name DynamicResolution
extends Node
## Optional safety net: lowers the 3D render scale when frames are really being missed.
##
## GPU time alone is not a safe signal on Apple silicon. The chip lowers its clocks under light load,
## so GPU milliseconds rise while nothing is wrong. The scale therefore drops only when frames arrive
## late AND the GPU is the busy part. Each change rebuilds render targets, so steps are coarse and rare.

signal scale_changed(scale: float)

const WINDOW := 60            ## frames per decision
const LATE := 1.25            ## a frame is late beyond this multiple of the target
const LATE_SHARE := 0.10      ## share of late frames that triggers a drop
const GPU_BUSY := 0.75        ## GPU time as a share of the target that counts as busy
const GPU_EASY := 0.60        ## below this share, there is room to go back up
const DROP_COOLDOWN := 1.0
const RAISE_COOLDOWN := 6.0
const MAX_RAISE_COOLDOWN := 60.0
const FLOOR_SHARE := 0.7      ## lowest scale as a share of the maximum
const STEP_SHARE := 0.1       ## size of one change as a share of the maximum

var min_scale := 0.5
var max_scale := 1.0
var step := 0.08

var _vp: Viewport
var _last_us := 0
var _frames := 0
var _late := 0
var _gpu_sum := 0.0
var _since := 0.0
var _raise_wait := RAISE_COOLDOWN
var _raised_last := false
var _fixed_floor := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_vp = get_viewport()
	PerfOverlay.set_measuring(_vp, true)
	_vp.scaling_3d_scale = max_scale
	_vp.size_changed.connect(_on_resized)


## `lowest` 0 means FLOOR_SHARE of the maximum, never below what the upscaler accepts.
func set_range(highest: float, lowest := 0.0) -> void:
	max_scale = highest
	_fixed_floor = lowest
	min_scale = minf(lowest if lowest > 0.0 else maxf(highest * FLOOR_SHARE, Graphics.min_scale()), highest)
	step = highest * STEP_SHARE


## A new window size has a new preset scale; start again from there.
func _on_resized() -> void:
	if Graphics.is_active():
		set_range(Graphics.target_scale(_vp), _fixed_floor)
		_vp.scaling_3d_scale = max_scale
		_restart()


func _exit_tree() -> void:
	if _vp:
		_vp.scaling_3d_scale = max_scale
		_vp.size_changed.disconnect(_on_resized)
		PerfOverlay.set_measuring(_vp, false)


func _process(_delta: float) -> void:
	var now := Time.get_ticks_usec()
	var ms := (now - _last_us) / 1000.0
	_last_us = now
	# Covered window, a pause or a loading stall: not a rendering problem, so start again.
	if ms > 250.0 or not DisplayServer.window_can_draw():
		_restart()
		return
	var target := 1000.0 / FramePacing.target_fps()
	_since += ms / 1000.0
	_frames += 1
	_late += int(ms > target * LATE)
	_gpu_sum += RenderingServer.viewport_get_measured_render_time_gpu(_vp.get_viewport_rid())
	if _frames < WINDOW:
		return
	var late := float(_late) / _frames
	var gpu := _gpu_sum / _frames
	_restart()
	var scale := _vp.scaling_3d_scale
	if late > LATE_SHARE and gpu > target * GPU_BUSY and _since > DROP_COOLDOWN and scale > min_scale + 0.001:
		if _raised_last:  # The last raise did not hold: wait longer before trying again.
			_raise_wait = minf(_raise_wait * 2.0, MAX_RAISE_COOLDOWN)
		_set_scale(scale - step, false)
	elif late < 0.02 and gpu < target * GPU_EASY and _since > _raise_wait and scale < max_scale - 0.001:
		_set_scale(scale + step, true)


func _restart() -> void:
	_frames = 0
	_late = 0
	_gpu_sum = 0.0


func _set_scale(value: float, raised: bool) -> void:
	_vp.scaling_3d_scale = clampf(value, min_scale, max_scale)
	_raised_last = raised
	_since = 0.0
	scale_changed.emit(_vp.scaling_3d_scale)
