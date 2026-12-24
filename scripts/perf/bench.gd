class_name PerfBench
extends Node3D
## Repeatable benchmark. Moves a camera along a RoadTrack by elapsed time and records every frame.
## Run it through tools/perf/bench.sh or tools/perf/soak.sh. Options follow `--`:
##   --venues=a,b  --presets=High,Ultra  --seconds=30  --warmup=8  --speed=45  --length=5000
##   --seed=1  --size=1920x1080  --pacing=vsync  --out=/abs/dir  --synthetic  --not-on-top
## Without --pacing each preset runs twice: "uncapped" shows capacity, "vsync" shows smoothness.
## (Uncapped frames above the display rate wait for macOS now and then, so their 1% low is not a verdict.)
##   --soak=1200   long run: uncapped probe, soak in --pacing (default vsync), the same probe again
##   --probe=15    seconds per probe
## Exit codes: 0 done, 2 nothing could be measured.

const ALL_VENUES := "saltpan,cutter,pinehollow,gullcoast,ironside"
const BUDGET_MS := 1000.0 / 60.0
const HEADROOM_MS := BUDGET_MS * 0.75   ## 25% headroom
const HITCH_MS := 25.0                  ## absolute floor for calling a frame a hitch
const PIPES := {
	"canvas": Performance.PIPELINE_COMPILATIONS_CANVAS, "mesh": Performance.PIPELINE_COMPILATIONS_MESH,
	"surface": Performance.PIPELINE_COMPILATIONS_SURFACE, "draw": Performance.PIPELINE_COMPILATIONS_DRAW,
	"special": Performance.PIPELINE_COMPILATIONS_SPECIALIZATION,
}
const RUN_COLS: Array[String] = ["run", "venue", "preset", "phase", "seconds", "frames", "median_ms", "p95_ms",
	"p99_ms", "worst_ms", "avg_fps", "low1_fps", "gpu_median_ms", "gpu_p99_ms", "cpu_median_ms", "hitches",
	"draws_median", "draws_max", "mtris_max", "video_mb", "texture_mb", "heap_mb", "pipe_canvas", "pipe_mesh",
	"pipe_surface", "pipe_draw", "pipe_special", "occluded", "load_s", "scale", "scale_mode", "size", "valid"]

var opt := {"venues": ALL_VENUES, "presets": "High", "seconds": "30", "warmup": "8", "speed": "45",
	"length": "5000", "seed": "1", "size": "1920x1080", "pacing": "", "out": "", "soak": "0", "probe": "15"}
var flags := {}
var out_dir := ""

var _cam: Camera3D
var _env: WorldEnvironment
var _sun: DirectionalLight3D
var _track: Node3D
var _venue_id := ""
var _preset := ""
var _load_s := 0.0
var _rows: Array[Dictionary] = []
var _notes: PackedStringArray = []

# Filled by _drive()
var _ms := PackedFloat32Array()
var _gpu := PackedFloat32Array()
var _cpu := PackedFloat32Array()
var _draws := PackedFloat32Array()
var _tris := PackedFloat32Array()
var _at := PackedFloat32Array()
var _time := PackedFloat32Array()
var _occluded := 0


func _ready() -> void:
	_parse()
	if DisplayServer.get_name() == "headless":
		push_error("PerfBench needs a real window: headless mode draws nothing.")
		get_tree().quit(2)
		return
	var wh := str(opt.size).split("x")
	var win := get_window()
	win.mode = Window.MODE_WINDOWED
	win.size = Vector2i(int(wh[0]), int(wh[1]))
	win.move_to_center()
	win.always_on_top = not flags.has("not-on-top")  # A covered window cannot be measured.
	win.grab_focus()
	PerfOverlay.set_measuring(get_viewport(), true)
	DirAccess.make_dir_recursive_absolute(out_dir)
	await _run()


func _parse() -> void:
	for arg in OS.get_cmdline_user_args():
		var kv := arg.trim_prefix("--").split("=", true, 1)
		if kv.size() == 2 and opt.has(kv[0]):
			opt[kv[0]] = kv[1]
		elif kv.size() == 1 and kv[0] in ["synthetic", "not-on-top"]:
			flags[kv[0]] = true
		else:
			push_warning("PerfBench: ignored option '%s'" % arg)
	out_dir = opt.out
	if out_dir == "":
		out_dir = OS.get_user_data_dir().path_join("bench").path_join(
				Time.get_datetime_string_from_system().replace(":", "-"))


func _run() -> void:
	print("PerfBench writing to ", out_dir)
	var soak := float(opt.soak)
	var venues := str(opt.venues).split(",", false)
	var presets := str(opt.presets).split(",", false)
	if soak > 0.0:
		venues = venues.slice(0, 1)
		presets = presets.slice(0, 1)
	for venue in venues:
		if not await _build(venue):
			continue
		for preset in presets:
			await _use_preset(preset)
			if soak > 0.0:
				await _soak(soak)
			else:
				var warm := float(opt.warmup)
				for mode: String in ([opt.pacing] if opt.pacing != "" else ["uncapped", "vsync"]):
					FramePacing.apply(mode)
					await _drive(warm, 0.0, false)
					warm = 1.0
					await _measure(mode, float(opt.seconds), 0.0)
	_finish()


# --- Scene -------------------------------------------------------------------------------------

func _class_script(cls: String) -> Script:
	for c in ProjectSettings.get_global_class_list():
		if c["class"] == cls:
			return load(c["path"]) as Script
	return null


func _build(venue_id: String) -> bool:
	for n in [_track, _env, _sun, _cam]:
		if n:
			n.free()
	_track = null
	_venue_id = venue_id
	var start := Time.get_ticks_usec()
	if flags.has("synthetic"):
		_track = BenchStubTrack.new()
	else:
		var script := _class_script("RoadTrack")
		if script == null or not script.can_instantiate():
			_note("%s skipped: class RoadTrack is missing or does not compile" % venue_id)
			return false
		_track = script.new() as Node3D
	_env = WorldEnvironment.new()
	_env.environment = Environment.new()
	_sun = DirectionalLight3D.new()
	_sun.shadow_enabled = true
	_sun.rotation = Vector3(-0.8, 0.6, 0)
	_cam = Camera3D.new()
	_cam.keep_aspect = Camera3D.KEEP_WIDTH  # As ChaseCamera at full speed: the widest, costliest view.
	_cam.fov = 95.0
	_cam.near = 0.1
	_cam.far = 2500.0
	for n: Node in [_env, _sun, _track, _cam]:
		add_child(n)
	_cam.make_current()
	_track.call("build", _venue(venue_id), float(opt.length), int(opt.seed))
	_place(0.0)
	await get_tree().process_frame
	await get_tree().process_frame
	_load_s = (Time.get_ticks_usec() - start) / 1e6
	return true


## The venue dictionary from Venues: a by_id/get_venue/get_by_id function, or a constant list or table.
func _venue(id: String) -> Dictionary:
	var script := null if flags.has("synthetic") else _class_script("Venues")
	if script:
		var statics := {}
		for m in script.get_script_method_list():
			if m.flags & METHOD_FLAG_STATIC:
				statics[m.name] = true
		for fn in ["by_id", "get_venue", "get_by_id"]:
			if statics.has(fn):
				var v: Variant = script.call(fn, id)
				if v is Dictionary and not v.is_empty():
					return v
		for value: Variant in script.get_script_constant_map().values():
			if value is Dictionary and value.get(id) is Dictionary:
				return value[id]
			if value is Array:
				for v: Variant in value:
					if v is Dictionary and str(v.get("id", "")) == id:
						return v
	if not flags.has("synthetic"):
		_note("%s: no Venues entry found, so the track was built from the id alone" % id)
	return {"id": id}


func _use_preset(preset: String) -> void:
	_preset = preset
	var script := _class_script("Graphics")
	if flags.has("synthetic") or script == null or not script.can_instantiate():
		_note("%s/%s: class Graphics not used, so this is default lighting and not a preset result" % [_venue_id, preset])
	else:
		script.call("apply", preset, _env, _sun, _venue(_venue_id))
	await get_tree().process_frame


func _place(s: float) -> void:
	var length: float = _track.get("length")
	s = fposmod(s, maxf(length - 60.0, 1.0))
	var eye: Transform3D = _track.call("sample", s)
	var ahead: Transform3D = _track.call("sample", s + 18.0)
	var pos := eye.origin + eye.basis.y * 2.2
	var look := ahead.origin + ahead.basis.y * 1.0
	if pos.distance_squared_to(look) > 0.01:
		_cam.look_at_from_position(pos, look, Vector3.UP)


# --- Measuring ---------------------------------------------------------------------------------

## Drives for `seconds` from distance `from_s`. Position follows elapsed time, so a slow machine sees
## the same course in the same time.
func _drive(seconds: float, from_s: float, record: bool) -> void:
	_ms = PackedFloat32Array(); _gpu = PackedFloat32Array(); _cpu = PackedFloat32Array()
	_draws = PackedFloat32Array(); _tris = PackedFloat32Array()
	_at = PackedFloat32Array(); _time = PackedFloat32Array()
	_occluded = 0
	var rid := get_viewport().get_viewport_rid()
	var speed := float(opt.speed)
	_place(from_s)
	await get_tree().process_frame
	var start := Time.get_ticks_usec()
	var last := start
	var covered := false
	while true:
		var t := (Time.get_ticks_usec() - start) / 1e6
		if t >= seconds:
			break
		_place(from_s + t * speed)
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		var frame := (now - last) / 1000.0
		last = now
		# A covered window gets no drawables and stalls for about a second. Drop that frame and the next.
		var visible_now := DisplayServer.window_can_draw()
		if not visible_now or covered:
			_occluded += 1
			covered = not visible_now
			continue
		if record:
			_ms.append(frame)
			_gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(rid))
			_cpu.append(RenderingServer.viewport_get_measured_render_time_cpu(rid) + RenderingServer.get_frame_setup_time_cpu())
			_draws.append(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
			_tris.append(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1e6)
			_at.append(from_s + t * speed)
			_time.append(t)


func _measure(phase: String, seconds: float, from_s: float) -> Dictionary:
	var before := {}
	for k: String in PIPES:
		before[k] = Performance.get_monitor(PIPES[k])
	await _drive(seconds, from_s, true)
	var row := FrameStats.summary(_ms)
	var gpu := FrameStats.summary(_gpu)
	var draws := FrameStats.summary(_draws)
	var mb := 1.0 / 1048576.0
	var limit := maxf(HITCH_MS, float(row.median_ms) * 1.5)
	var hitches := 0
	for v in _ms:
		hitches += int(v > limit)
	row.merge({
		"run": _rows.size() + 1, "venue": _venue_id, "preset": _preset, "phase": phase, "seconds": seconds,
		"gpu_median_ms": gpu.median_ms, "gpu_p99_ms": gpu.p99_ms, "cpu_median_ms": FrameStats.summary(_cpu).median_ms,
		"hitches": hitches, "draws_median": draws.median_ms, "draws_max": draws.worst_ms,
		"mtris_max": FrameStats.summary(_tris).worst_ms,
		"video_mb": Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) * mb,
		"texture_mb": Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) * mb,
		"heap_mb": OS.get_static_memory_usage() * mb,
		"occluded": _occluded, "load_s": _load_s, "scale": get_viewport().scaling_3d_scale,
		"scale_mode": get_viewport().scaling_3d_mode, "size": "%dx%d" % [get_window().size.x, get_window().size.y],
		# Any covered frames mean part of the course was not measured.
		"valid": _occluded == 0 and _ms.size() > 30,
	})
	for k: String in PIPES:
		row["pipe_" + k] = Performance.get_monitor(PIPES[k]) - before[k]
	_rows.append(row)
	_write_frames("%02d_%s_%s_%s.csv" % [row.run, _venue_id, _preset, phase])
	print("%s %s %s: median %.2f ms, 1%% low %.0f fps, worst %.1f ms, GPU %.2f ms, draws %d, hitches %d%s" % [
			_venue_id, _preset, phase, row.median_ms, row.low1_fps, row.worst_ms, row.gpu_median_ms,
			row.draws_max, hitches, "" if row.valid else "  [NOT VALID: window covered or too few frames]"])
	return row


## Long run. Under V-Sync frame time is pinned to the display, and the GPU slows its clocks to suit, so
## neither shows lost capacity. The uncapped probe over the same stretch before and after does.
func _soak(seconds: float) -> void:
	var probe := float(opt.probe)
	FramePacing.apply("uncapped")
	await _drive(float(opt.warmup), 0.0, false)
	var a := await _measure("probe_start", probe, 0.0)
	FramePacing.apply(opt.pacing if opt.pacing != "" else "vsync")
	var lap_s := minf((float(_track.get("length")) - 60.0) / float(opt.speed), seconds)
	var laps := maxi(1, ceili(seconds / lap_s - 0.01))  # Whole laps, never shorter than asked.
	var table: Array[Dictionary] = []
	for i in laps:  # Each lap covers the same road, so laps can be compared directly.
		var r := await _measure("lap%02d" % (i + 1), lap_s, 0.0)
		table.append({"lap": i + 1, "end_min": (i + 1) * lap_s / 60.0, "median_ms": r.median_ms,
				"p99_ms": r.p99_ms, "worst_ms": r.worst_ms, "low1_fps": r.low1_fps, "gpu_median_ms": r.gpu_median_ms,
				"hitches": r.hitches, "video_mb": r.video_mb, "heap_mb": r.heap_mb, "valid": r.valid})
	FramePacing.apply("uncapped")
	var b := await _measure("probe_end", probe, 0.0)
	_write_table("laps.csv", table, table[0].keys())
	var drift: float = (b.median_ms / a.median_ms - 1.0) * 100.0
	_note("Capacity, uncapped probe over the same road: %.2f ms at the start, %.2f ms after %.1f min (%+.1f%%)" % [
			a.median_ms, b.median_ms, laps * lap_s / 60.0, drift])
	_note("Headroom at the end: %.0f%% of the 16.67 ms budget (target 25%%)" % ((1.0 - b.median_ms / BUDGET_MS) * 100.0))
	if table.size() >= 4:
		var first: Dictionary = table[1]
		var final: Dictionary = table[-1]
		_note("Lap 2 to last lap: p99 %.2f to %.2f ms, engine heap %+.0f MB, video memory %+.0f MB" % [
				first.p99_ms, final.p99_ms, final.heap_mb - first.heap_mb, final.video_mb - first.video_mb])
	if not a.valid or not b.valid:
		_note("A probe was interrupted, so the drift figure is not valid")


# --- Output ------------------------------------------------------------------------------------

func _note(text: String) -> void:
	if not _notes.has(text):
		_notes.append(text)
		print("note: ", text)


func _cell(v: Variant) -> String:
	return "%.3f" % v if v is float else str(v)


func _write_table(file: String, rows: Array[Dictionary], cols: Array) -> void:
	var f := FileAccess.open(out_dir.path_join(file), FileAccess.WRITE)
	if f == null:
		push_error("PerfBench: cannot write %s" % out_dir.path_join(file))
		return
	f.store_line(",".join(PackedStringArray(cols)))
	for r in rows:
		var line: PackedStringArray = []
		for c: String in cols:
			line.append(_cell(r.get(c, "")))
		f.store_line(",".join(line))


func _write_frames(file: String) -> void:
	var f := FileAccess.open(out_dir.path_join(file), FileAccess.WRITE)
	if f == null:
		push_error("PerfBench: cannot write %s" % out_dir.path_join(file))
		return
	f.store_line("t_s,road_s,frame_ms,gpu_ms,cpu_ms,draws,mtris")
	for i in _ms.size():
		f.store_line("%.3f,%.1f,%.3f,%.3f,%.3f,%d,%.3f" % [_time[i], _at[i], _ms[i], _gpu[i], _cpu[i], _draws[i], _tris[i]])


func _verdict(r: Dictionary) -> String:
	if not r.valid:
		return "NOT VALID"
	if r.phase == "uncapped" or str(r.phase).begins_with("probe"):
		return "capacity ok" if r.median_ms <= HEADROOM_MS and r.gpu_p99_ms <= BUDGET_MS else "capacity LOW"
	return "smooth" if r.hitches < r.frames * 0.01 and r.median_ms < BUDGET_MS * 1.1 else "NOT SMOOTH"


func _finish() -> void:
	_write_table("runs.csv", _rows, RUN_COLS)
	var t: PackedStringArray = ["Knuckle Mile benchmark  %s" % Time.get_datetime_string_from_system(),
		"%s, %s, Godot %s, %s build" % [RenderingServer.get_video_adapter_name(),
			RenderingServer.get_current_rendering_driver_name(), Engine.get_version_info().string,
			"debug" if OS.is_debug_build() else "release"],
		"Display %.0f Hz, window %s" % [FramePacing.refresh_rate(), get_window().size], ""]
	t.append("%-11s %-7s %-12s %8s %8s %8s %8s %8s %7s %8s  %s" % ["venue", "preset", "phase", "median", "p99",
			"worst", "1%low", "GPU ms", "draws", "hitches", "verdict"])
	for r in _rows:
		var verdict := _verdict(r)
		t.append("%-11s %-7s %-12s %8.2f %8.2f %8.1f %8.0f %8.2f %7d %8d  %s" % [r.venue, r.preset, r.phase,
				r.median_ms, r.p99_ms, r.worst_ms, r.low1_fps, r.gpu_median_ms, r.draws_max, r.hitches, verdict])
	t.append("")
	t.append("capacity: uncapped median at or under 12.5 ms (60 fps with 25% to spare) and GPU p99 inside 16.67 ms")
	t.append("smooth: fewer than 1 frame in 100 late, V-Sync, on a display of 60 Hz or more")
	for n in _notes:
		t.append("- " + n)
	var text := "\n".join(t) + "\n"
	var f := FileAccess.open(out_dir.path_join("summary.txt"), FileAccess.WRITE)
	if f:
		f.store_string(text)
	print("\n", text)
	get_tree().quit(0 if not _rows.is_empty() else 2)
