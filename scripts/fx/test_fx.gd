extends Node3D
## Look-development stage: the game's own road and bikes under Graphics lighting, at a fixed 1920x1080.
## Args after `--`: venue=all|id preset=all|name tag=v1 shots=rear,side,front,vista,fx,speed,materials out=<dir>
##   bench=1  off=ssr,ssao  on=ssil  scale=0.6  s=900  hdri=<dir of raw .hdr files>

const VENUES: PackedStringArray = ["saltpan", "cutter", "pinehollow", "gullcoast", "ironside"]
const RAW_HDRI := {
	"saltpan": "belfast_sunset_puresky", "cutter": "kloofendal_48d_partly_cloudy_puresky",
	"pinehollow": "kloofendal_overcast_puresky", "gullcoast": "qwantani_dusk_2_puresky", "ironside": "qwantani_night_puresky",
}

var _args: Dictionary = {}
var _vp: SubViewport
var _world: Node3D
var _cam: Camera3D
var _track: RoadTrack
var _bikes: Array[BikeBase] = []
var _samples: Node3D
var _out: String
var _home: float = 900.0


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		var p: PackedStringArray = a.split("=")
		if p.size() == 2:
			_args[p[0]] = p[1]
	_out = _args.get("out", ProjectSettings.globalize_path("res://previews/fx"))
	_home = float(_args.get("s", "900"))
	DirAccess.make_dir_recursive_absolute(_out)
	_vp = SubViewport.new()
	_vp.size = Vector2i(1920, 1080)
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_vp)
	var view := TextureRect.new()
	view.texture = _vp.get_texture()
	view.set_anchors_preset(Control.PRESET_FULL_RECT)
	view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	add_child(view)
	_world = Node3D.new()
	_vp.add_child(_world)
	_cam = Camera3D.new()
	_cam.near = 0.08
	_cam.far = 4000.0
	_world.add_child(_cam)
	_cam.make_current()
	if _args.is_empty():
		_args["venue"] = "cutter"
		_stage("cutter")
		_setup("cutter", "High")
		_frame("rear")
		return
	if _args.has("checks"):
		await _checks()
	else:
		await _run()
	_world.queue_free()
	FxMaterials.clear_cache()
	for i: int in 3:
		await get_tree().process_frame
	get_tree().quit()


func _check(what: String, ok: bool, detail: String = "") -> void:
	print("CHECK %s %s %s" % ["pass" if ok else "FAIL", what, detail])


## Render scale, dynamic resolution, timing and re-apply behaviour.
func _checks() -> void:
	_stage("cutter")
	Graphics.user_scale = 0.75
	_setup("cutter", "High")
	var want: float = 720.0 / 1080.0 * 0.75
	_check("user scale after apply", absf(_vp.scaling_3d_scale - want) < 0.01, "%.3f" % _vp.scaling_3d_scale)
	_vp.size = Vector2i(1600, 900)
	await get_tree().process_frame
	_check("user scale after resize", absf(_vp.scaling_3d_scale - 0.6) < 0.01, "%.3f" % _vp.scaling_3d_scale)
	Graphics.user_scale = 1.0
	_vp.size = Vector2i(2560, 1664)
	await get_tree().process_frame
	var host := Node.new()
	_vp.add_child(host)
	var dyn: DynamicResolution = FramePacing.set_dynamic_scale(host, true, _vp.scaling_3d_scale)
	_check("fullscreen has room to drop", dyn.min_scale < dyn.max_scale - 0.05, "%.3f to %.3f, step %.3f, upscaler floor %.3f" % [dyn.min_scale, dyn.max_scale, dyn.step, Graphics.min_scale()])
	dyn._set_scale(_vp.scaling_3d_scale - dyn.step, false)
	_check("scale really drops", _vp.scaling_3d_scale < dyn.max_scale - 0.01, "%.3f" % _vp.scaling_3d_scale)
	for i: int in 5:
		await get_tree().process_frame
	var over := PerfOverlay.new()
	_vp.add_child(over)
	over.show_overlay(true)
	over.show_overlay(false)
	_check("overlay hidden, dynamic resolution still timed", PerfOverlay.measuring(_vp))
	over.show_overlay(true)
	_vp.size = Vector2i(1920, 1080)
	await get_tree().process_frame
	_check("dynamic range follows resize", absf(dyn.max_scale - 0.667) < 0.01, "%.3f" % dyn.max_scale)
	_setup("cutter", "Medium")
	FramePacing.set_dynamic_scale(host, false, _vp.scaling_3d_scale)
	_check("off keeps the new preset's scale", absf(_vp.scaling_3d_scale - 0.6) < 0.01, "%.3f" % _vp.scaling_3d_scale)
	_check("overlay still timed after dynamic resolution stops", PerfOverlay.measuring(_vp))
	over.show_overlay(false)
	_check("timing stops with the last user", not PerfOverlay.measuring(_vp))
	_setup("cutter", "High")
	var sky: Sky = _track.world_environment.environment.sky
	var sun: Basis = _track.sun.basis
	var t: int = Time.get_ticks_usec()
	_setup("cutter", "High")
	t = Time.get_ticks_usec() - t
	_check("same preset keeps the sky", _track.world_environment.environment.sky == sky and _track.sun.basis.is_equal_approx(sun), "%.2f ms" % (t / 1000.0))
	_setup("cutter", "Ultra")
	_check("new preset renews the sky", _track.world_environment.environment.sky != sky)
	var traffic := Traffic.new()
	_world.add_child(traffic)
	_frame("rear")
	var stand: Node3D = Fx.attach(_world)._traffic_stand_ins()
	_check("prewarm finds vehicle models", stand.get_child_count() > 0, "%d models" % stand.get_child_count())
	stand.free()
	await Fx.prewarm(_cam)
	_check("prewarm finished", true)
	host.free()


func _run() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED) # this test process only
	Engine.max_fps = 0
	var venues: PackedStringArray = VENUES if _args.get("venue", "all") == "all" else str(_args["venue"]).split(",")
	var presets: PackedStringArray = Graphics.PRESETS if _args.get("preset", "High") == "all" else str(_args.get("preset", "High")).split(",")
	var warm: bool = false
	for v: String in venues:
		_stage(v)
		for p: String in presets:
			_setup(v, p)
			if not warm:
				await Fx.prewarm(_cam)
				warm = true
			if _args.has("bench"):
				await _bench(v, p)
				continue
			for s: String in str(_args.get("shots", "rear")).split(","):
				await _shot(s, "%s_%s_%s_%s" % [v, s, p.to_lower(), _args.get("tag", "v1")])


func _stage(venue: String) -> void:
	if _track != null:
		_track.free()
	for b: BikeBase in _bikes:
		b.free()
	_bikes.clear()
	_track = RoadTrack.new()
	_world.add_child(_track)
	_track.build(Venues.get_venue(venue), 3000.0, Venues.seed_for(venue))
	Fx.attach(_world)
	for d: Array in [["hairpin", "", 0.0, 1.5], ["bellwether", "Dutch Marrow", 9.0, 3.6]]:
		var b := BikeBase.new()
		b.setup(_track, Bikes.by_id(d[0]), d[1], _home + float(d[2]), float(d[3]))
		_world.add_child(b)
		b.add_child(Fx.contact_shadow(Vector2(0.55, 2.0)))
		if Venues.get_venue(venue).get("night", false) or venue == "gullcoast":
			var head := FxLamp.headlight(FxLamp.Mode.FULL if d[1] == "" else FxLamp.Mode.BEAM, d[1] == "")
			var body: Node3D = b.visual.get_node("Lean") if b.visual != null and b.visual.has_node("Lean") else b
			body.add_child(head)
			head.position = _part_center(b, "LightHead", body, Vector3(0, 0.86, -0.7))
			var tail := FxLamp.tail_light()
			body.add_child(tail)
			tail.position = _part_center(b, "LightBrake", body, Vector3(0, 0.8, 0.8))
			tail.rotation.y = PI
		_bikes.append(b)
	if _samples == null:
		_samples = Node3D.new()
		_world.add_child(_samples)
		var mats: Array[Material] = [FxMaterials.paint(Color(0.42, 0.015, 0.012)), FxMaterials.paint(Color(0.03, 0.09, 0.17), 0.7), FxMaterials.chrome(),
			FxMaterials.brushed_metal(), FxMaterials.exhaust(), FxMaterials.rubber(), FxMaterials.leather(), FxMaterials.textile(Color(0.05, 0.07, 0.11)), FxMaterials.visor(), FxMaterials.window()]
		var ball := SphereMesh.new()
		ball.radius = 0.2
		ball.height = 0.4
		for i: int in mats.size():
			var m := MeshInstance3D.new()
			m.mesh = ball
			m.material_override = mats[i]
			m.position = Vector3((i % 5) * 0.46 - 0.92, 0.2, -float(i / 5) * 0.5)
			_samples.add_child(m)
	_samples.visible = false


## Middle of a named bike part in the space of `body`, so lamps sit on the real lens.
func _part_center(b: BikeBase, part: String, body: Node3D, fallback: Vector3) -> Vector3:
	var node: Node = b.visual.find_child(part, true, false) if b.visual != null else null
	if node == null:
		return fallback
	var meshes: Array[Node] = node.find_children("*", "MeshInstance3D", true, false)
	if node is MeshInstance3D:
		meshes.push_front(node)
	if meshes.is_empty():
		return fallback
	var m := meshes[0] as MeshInstance3D
	return body.global_transform.affine_inverse() * (m.global_transform * m.get_aabb().get_center())


func _setup(venue: String, preset: String) -> void:
	var d: Dictionary = _track.venue.duplicate()
	if _args.has("hdri"):
		var f: String = "%s/ph_%s/%s_4k.hdr" % [_args["hdri"], RAW_HDRI[venue], RAW_HDRI[venue]]
		d["hdri"] = f
	Graphics.apply(preset, _track.world_environment, _track.sun, d)
	var e: Environment = _track.world_environment.environment
	for f: String in str(_args.get("off", "")).split(",", false): # isolate one feature's cost
		match f:
			"ssao": e.ssao_enabled = false
			"ssil": e.ssil_enabled = false
			"ssr": e.ssr_enabled = false
			"glow": e.glow_enabled = false
			"sdfgi": e.sdfgi_enabled = false
			"vol": e.volumetric_fog_enabled = false
			"blur": _track.world_environment.compositor = null
			"shadow": _track.sun.shadow_enabled = false
			"contact": _track.sun.shadow_contact_shadows_allow = false
			"ae": _track.world_environment.camera_attributes.auto_exposure_enabled = false
			"scenery": _track.scenery.visible = false
	for f: String in str(_args.get("on", "")).split(",", false):
		match f:
			"ssil": e.ssil_enabled = true
			"ssr": e.ssr_enabled = true
			"vol": e.volumetric_fog_enabled = true
			"sdfgi": e.sdfgi_enabled = true
	if _args.has("nb"):
		_track.sun.shadow_normal_bias = float(_args["nb"])
	if _args.has("sb"):
		_track.sun.shadow_bias = float(_args["sb"])
	if _args.has("scale"):
		_vp.scaling_3d_scale = float(_args["scale"])


func _frame(kind: String) -> void:
	var b: BikeBase = _bikes[0]
	var t: Transform3D = _track.sample(b.s)
	var at: Vector3 = Vector3(b.x, 0, 0)
	match kind:
		"rear": _look(t, at + Vector3(-1.5, 1.5, 4.2), at + Vector3(0.35, 0.85, -3.0), 48.0)
		"side": _look(t, at + Vector3(-3.4, 0.95, 0.6), at + Vector3(0, 0.75, 0.0), 40.0)
		"front": _look(t, at + Vector3(-1.7, 0.9, -3.4), at + Vector3(0.1, 0.8, 0.0), 42.0)
		"vista": _look(t, Vector3(0.6, 2.0, 10.0), Vector3(0.4, 1.3, -12.0), 68.0)
		"fx", "speed": _look(t, at + Vector3(-0.3, 1.75, 4.6), at + Vector3(0.0, 1.0, -6.0), 74.0)
		"materials":
			_samples.global_transform = _track.sample(b.s - 14.0) * Transform3D(Basis.IDENTITY, Vector3(-2.0, 0, 0))
			_look(_samples.global_transform, Vector3(-0.5, 0.85, 2.0), Vector3(0, 0.15, -0.3), 45.0)


func _look(t: Transform3D, from: Vector3, to: Vector3, fov: float) -> void:
	_cam.fov = fov
	_cam.look_at_from_position(t * from, t * to, t.basis.y)


func _shot(kind: String, file: String) -> void:
	Fx.attach(_world).clear()
	_samples.visible = kind == "materials"
	_bikes[0].s = _home
	_bikes[1].s = _home + 9.0
	Graphics.set_dof(false)
	var speed: float = 58.0 if kind == "speed" else (24.0 if kind == "fx" else 14.0)
	var moving: bool = kind in ["speed", "fx"]
	for i: int in 100:
		var dt: float = clampf(get_process_delta_time(), 0.001, 0.05)
		for k: int in _bikes.size():
			var b: BikeBase = _bikes[k]
			b.speed = speed
			b.throttle = 0.4
			if moving:
				b.step(dt)
				b.x = (1.5 if k == 0 else 3.6) * RoadTrack.KEEP
			else:
				b.s = _home + 9.0 * k
				b.step(0.0001)
		_frame(kind)
		if kind == "fx":
			var b: BikeBase = _bikes[0]
			var t: Transform3D = _track.sample(b.s)
			var vel: Vector3 = -t.basis.z * speed
			Fx.skid(1, t * Vector3(b.x, 0, 0.7), t.basis.y, 0.15, 0.9)
			Fx.spawn(&"smoke", t * Vector3(b.x, 0.08, 0.8), t.basis.y, 0.5, vel)
			if i % 3 == 0:
				Fx.spawn(&"dust", _track.sample(b.s + 6.0) * Vector3(7.5 * RoadTrack.KEEP, 0.1, 0), t.basis.y, 0.8, vel * 0.5)
			if i >= 80 and i % 5 == 0:
				Fx.spawn(&"impact", t * Vector3(b.x + 0.8, 0.35, -1.6), (t.basis.y + t.basis.x * 0.4).normalized(), 1.0, vel)
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img: Image = _vp.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	img.save_png(_out.path_join(file + ".png"))
	print("SHOT ", file, " hdri=", str(_track.sun.get_meta(&"hdri", "")).get_file(), " mean=%.3f" % _mean(img))


## Average display brightness, to compare exposure between venues.
func _mean(img: Image) -> float:
	var small: Image = img.duplicate()
	small.resize(32, 18, Image.INTERPOLATE_TRILINEAR)
	var sum: float = 0.0
	for y: int in 18:
		for x: int in 32:
			sum += small.get_pixel(x, y).get_luminance()
	return sum / 576.0


## Uncapped frame times riding along the road. ablate=1 also switches features off one at a time, in the same
## process and in alternation with the full preset, so other load on the machine affects both sides alike.
func _bench(venue: String, preset: String) -> void:
	RenderingServer.viewport_set_measure_render_time(_vp.get_viewport_rid(), true)
	await _ride(120)
	var base: Dictionary = await _ride(300)
	print("BENCH %s %s scale=%.2f wall_median=%.2f p99=%.2f worst=%.2f gpu_median=%.2f gpu_low=%.2f vram=%dMB static=%dMB draws=%d" % [venue, preset,
		_vp.scaling_3d_scale, base["med"], base["p99"], base["worst"], base["gpu"], base["gpu_low"],
		int(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)) >> 20, int(Performance.get_monitor(Performance.MEMORY_STATIC)) >> 20, base["draws"]])
	if not _args.has("ablate"):
		return
	for f: String in ["ssao", "ssil", "ssr", "blur", "glow", "contact", "shadow", "vol", "sdfgi", "ae", "scenery"]:
		var with_f := PackedFloat32Array()
		var without := PackedFloat32Array()
		for pass_i: int in 2:
			_args["off"] = ""
			_setup(venue, preset)
			_track.scenery.visible = true
			await _ride(40)
			var a: Dictionary = await _ride(70)
			with_f.append(a["gpu_low"])
			_args["off"] = f
			_setup(venue, preset)
			await _ride(40)
			var b: Dictionary = await _ride(70)
			without.append(b["gpu_low"])
		print("BENCH   %-8s costs %.2f ms (with %s, without %s)" % [f, (with_f[0] + with_f[1] - without[0] - without[1]) * 0.5, with_f, without])
	_args["off"] = ""


func _ride(frames: int) -> Dictionary:
	var wall: Array[float] = []
	var gpu: Array[float] = []
	var draws: int = 0
	var rid: RID = _vp.get_viewport_rid()
	if _bikes[0].s > 2300.0 or _bikes[0].s < 60.0 or _bikes[0].s == _home:
		_bikes[0].s = 60.0
		_bikes[1].s = 69.0
	var last: int = Time.get_ticks_usec()
	for i: int in frames:
		for k: int in _bikes.size():
			_bikes[k].speed = 50.0
			_bikes[k].step(1.0 / 60.0)
			_bikes[k].x = (1.5 if k == 0 else 3.6) * RoadTrack.KEEP
		_bikes[1].s = _bikes[0].s + 9.0
		_frame("speed")
		var t: Transform3D = _track.sample(_bikes[0].s)
		if i % 2 == 0:
			Fx.spawn(&"smoke", t * Vector3(1.5 * RoadTrack.KEEP, 0.1, 0.8), Vector3.UP, 0.5, -t.basis.z * 50.0)
		if i % 40 == 0:
			Fx.spawn(&"crash", t * Vector3(2.4 * RoadTrack.KEEP, 0.3, -2.0), Vector3.UP, 1.0, -t.basis.z * 50.0)
		await get_tree().process_frame
		var now: int = Time.get_ticks_usec()
		wall.append((now - last) / 1000.0)
		gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(rid))
		draws = maxi(draws, RenderingServer.viewport_get_render_info(rid, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME))
		last = now
	wall.sort()
	gpu.sort()
	return {"med": wall[frames / 2], "p99": wall[int(frames * 0.99)], "worst": wall[-1], "gpu": gpu[frames / 2], "gpu_low": gpu[frames / 5], "draws": draws}
