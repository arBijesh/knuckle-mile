class_name FramePacing
extends RefCounted
## Frame-rate option. Usage: FramePacing.apply("vsync" | "60" | "120" | "uncapped").
## Never touches macOS settings. V-Sync follows the display's own refresh rate.

const MODES: Array[String] = ["vsync", "60", "120", "uncapped"]
const LABELS := {"vsync": "V-Sync", "60": "60 fps", "120": "120 fps", "uncapped": "Uncapped"}
const DEFAULT := "vsync"
const DYNRES_NAME := "DynamicResolution"

static var current := DEFAULT
static var smooth := false      ## frames and physics steps do not line up: SmoothMotion fills in


## Applies a mode and returns the one used (an unknown name falls back to V-Sync).
static func apply(mode: String) -> String:
	if not MODES.has(mode):
		push_warning("FramePacing: unknown mode '%s', using V-Sync" % mode)
		mode = DEFAULT
	current = mode
	var vsync := DisplayServer.VSYNC_ENABLED
	var cap := 0
	match mode:
		"uncapped":
			vsync = DisplayServer.VSYNC_DISABLED
		"60", "120":
			var want := int(mode)
			var hz := refresh_rate()
			if absf(hz - want) < 1.5:
				pass  # The display already paces this; a second limiter would only add beating.
			elif hz > want:
				cap = want
			else:
				# Display slower than asked for: V-Sync would hold the game at the display's rate.
				vsync = DisplayServer.VSYNC_DISABLED
				cap = want
	Engine.max_fps = cap
	_set_smooth(vsync == DisplayServer.VSYNC_DISABLED or not lines_up(refresh_rate(), cap))
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_vsync_mode(vsync)
	return mode


## True when every frame shows the same number of physics steps. 59.94 Hz counts as 60: the engine evens
## that out by itself. cap: a frame limit under the display's rate, 0 for none.
static func lines_up(hz: float, cap := 0) -> bool:
	var steps := Engine.physics_ticks_per_second / hz
	var even := absf(steps - roundf(steps)) < 0.03 and steps > 0.9
	return even and (cap == 0 or absf(hz / cap - roundf(hz / cap)) < 0.03)


static func _set_smooth(on: bool) -> void:
	smooth = on
	# The engine's own evening-out shifts steps between frames, which would work against the drawing.
	Engine.physics_jitter_fix = 0.0 if on else 0.5


## Refresh rate of the screen the window is on; 60 when macOS does not report one.
static func refresh_rate() -> float:
	var hz := DisplayServer.screen_get_refresh_rate(DisplayServer.window_get_current_screen()) \
			if DisplayServer.get_name() != "headless" else -1.0
	return hz if hz > 1.0 else 60.0


## Frame rate the current mode aims for. Uncapped has no target, so it reports 60 (the budget).
static func target_fps() -> float:
	match current:
		"60": return 60.0
		"120": return 120.0
		"uncapped": return 60.0
	return refresh_rate()


## Turns the optional dynamic render scale on or off (off unless this is called).
## `max_scale` is the preset's own scale: the controller never goes above it, and restores it when
## switched off. Call again after Graphics.apply() changes the preset. Returns the node, or null.
## `min_scale` 0 picks a floor relative to the maximum, so it also works at the low scales fullscreen uses.
static func set_dynamic_scale(host: Node, on: bool, max_scale := 1.0, min_scale := 0.0) -> DynamicResolution:
	var old := host.get_node_or_null(DYNRES_NAME) as DynamicResolution
	if old:
		host.remove_child(old)
		old.queue_free()
	if not on:
		if old: # the old node restored the scale it was made with, which may be another preset's
			host.get_viewport().scaling_3d_scale = max_scale
		return null
	var node := DynamicResolution.new()
	node.name = DYNRES_NAME
	node.set_range(max_scale, min_scale)
	host.add_child(node)
	return node
