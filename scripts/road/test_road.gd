extends Node3D
## Renders venues to PNG and measures them, then quits.
## godot --path . res://scenes/test_road.tscn -- venues=saltpan,cutter tag=v1 shots=900,2600 len=5000 fps=1 gfx=high
## check=1 runs geometry checks only and works headless. hash=1 prints a fingerprint of everything on the road (headless too).
## load=1 lists how many of each kind stand there and what a rider has ahead in triangles and draw calls (headless too).

var _track: RoadTrack = null
var _cam: Camera3D = null
var _vp: SubViewport = null
var _args: Dictionary[String, String] = {}


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		var kv: PackedStringArray = a.split("=")
		_args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	_run()


func _run() -> void:
	var ids: Array[String] = Venues.ORDER.duplicate()
	if _args.has("venues"):
		ids.assign(Array(_args["venues"].split(",")))
	var length: float = float(_args.get("len", "5000"))
	RoadFingerprint.on = _args.has("hash")
	_cam = Camera3D.new()
	_cam.fov = 75.0
	_cam.far = 4000.0
	_cam.near = 0.1
	# render off screen, so the window can stay small and nothing depends on it being visible
	_vp = SubViewport.new()
	_vp.size = Vector2i(1920, 1080)
	_vp.own_world_3d = true
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_vp)
	_vp.add_child(_cam)
	_cam.make_current()
	for id: String in ids:
		if _track != null:
			_track.queue_free()
			await get_tree().process_frame
		_track = RoadTrack.new()
		_vp.add_child(_track)
		_track.build(Venues.get_venue(id), length, int(_args.get("seed", str(Venues.seed_for(id)))))
		print("%s: built in %d ms, %d nodes, %d crests, %d crossings" % [id, _track.build_ms, _track.scenery.get_child_count(), _track.crests.size(), _track.crossings.size()])
		if _args.has("hash"):
			_print_hash(id)
			continue
		if _args.has("load"):
			_print_load(id)
			continue
		_check(id)
		if _args.has("check"):
			continue
		var gfx: String = _args.get("gfx", "")
		if gfx != "" and ResourceLoader.exists("res://scripts/fx/graphics.gd"):
			load("res://scripts/fx/graphics.gd").call("apply", gfx, _track.world_environment, _track.sun, _track.venue)
		await _shoot(id)
		if _args.has("prof"):
			await _profile(id)
		if _args.has("fps"):
			await _ride(id)
	get_tree().quit()


## Counts what Scenery has in range ahead of a rider, before the camera or the ground hides any of it.
func _print_load(id: String) -> void:
	print("  placed %s: %s" % [id, _track.scenery._count])
	var tris: Dictionary[String, float] = {}
	var calls: Dictionary[String, float] = {}
	const STOPS := 12
	for i: int in STOPS:
		var t: Transform3D = _track.sample(_track.length * (i + 0.5) / STOPS)
		for c: Node in _track.scenery.get_children():
			var g := c as GeometryInstance3D
			var to: Vector3 = g.position - t.origin
			if to.dot(-t.basis.z) < -20.0 or to.length() < g.visibility_range_begin or (g.visibility_range_end > 0.0 and to.length() > g.visibility_range_end):
				continue
			var mm: MultiMesh = (g as MultiMeshInstance3D).multimesh if g is MultiMeshInstance3D else null
			var mesh: Mesh = mm.mesh if mm != null else ((g as MeshInstance3D).mesh if g is MeshInstance3D else null)
			if mesh == null or mesh.get_surface_count() == 0:
				continue
			var mat := mesh.surface_get_material(0) as ShaderMaterial
			var key: String = mat.shader.resource_path.get_file().get_basename() if mat != null else "other"
			if g.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
				key = "shadow only"
			tris[key] = tris.get(key, 0.0) + mesh.get_faces().size() / 3.0 * (mm.instance_count if mm != null else 1) / STOPS
			calls[key] = calls.get(key, 0.0) + float(mesh.get_surface_count()) / STOPS
	var line := PackedStringArray()
	for key: String in tris:
		line.append("%s %d k / %d" % [key, roundi(tris[key] / 1000.0), roundi(calls[key])])
	print("  ahead %s: %d k triangles, %d calls (%s)" % [id, roundi(tris.values().reduce(func(a: float, b: float) -> float: return a + b) / 1000.0),
			roundi(calls.values().reduce(func(a: float, b: float) -> float: return a + b)), ", ".join(line)])


## Compare this output before and after a change that must not alter a road.
func _print_hash(id: String) -> void:
	var f: Dictionary = RoadFingerprint.of(_track)
	for key: String in f:
		print("  hash %s %s: %s" % [id, key, f[key]])
	var cars := Traffic.new()
	cars.visuals_enabled = false
	add_child(cars)
	cars.setup(_track, [] as Array[BikeBase], 2, 4242)
	var list: Array = cars.vehicles.map(func(v: Traffic.Vehicle) -> Array: return [v.kind, v.s, v.x, v.dir, v.paint, v.mass_kg, v.across])
	print("  hash %s traffic: %d %s" % [id, list.size(), var_to_str(list).md5_text()])
	cars.queue_free()


func _place(s: float, height: float = 1.75, x: float = 1.5) -> void:
	var t: Transform3D = _track.sample(s)
	var a: Transform3D = _track.sample(s + 14.0)
	_cam.global_position = t * Vector3(x, height, 0.0)
	_cam.look_at(a * Vector3(x * 0.7, height * 0.72, 0.0), t.basis.y)


func _shoot(id: String) -> void:
	var tag: String = _args.get("tag", "v1")
	var dir: String = _args.get("out", "res://previews/road")
	var shots: PackedStringArray = _args.get("shots", "8,900,2300").split(",")
	for i: int in shots.size():
		_place(float(shots[i]), float(_args.get("h", "1.75")), float(_args.get("x", "1.5")))
		for f: int in 12:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var img: Image = _vp.get_texture().get_image()
		var suffix: String = "" if shots.size() == 1 else "_" + ["a", "b", "c", "d", "e", "f"][i % 6]
		img.save_png(ProjectSettings.globalize_path("%s/%s_%s%s.png" % [dir, id, tag, suffix]))
		print("  s=%s draws=%d prims=%d objects=%d" % [shots[i], _info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
				_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), _info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME)])


func _info(what: RenderingServer.RenderingInfo) -> int:
	return RenderingServer.get_rendering_info(what)


## Rides the road at 60 m/s with V-Sync off and reports frame times.
func _ride(id: String) -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	RenderingServer.viewport_set_measure_render_time(_vp.get_viewport_rid(), true)
	var ms: Array[float] = []
	var gpu: Array[float] = []
	var s: float = 0.0
	var worst_draws: int = 0
	var last: int = Time.get_ticks_usec()
	var secs: float = float(_args.get("secs", "20"))
	var t0: int = last
	while Time.get_ticks_usec() - t0 < secs * 1e6:
		await get_tree().process_frame
		var now: int = Time.get_ticks_usec()
		var dt: float = (now - last) / 1000.0
		last = now
		s += 60.0 * dt / 1000.0
		_place(s)
		worst_draws = maxi(worst_draws, _info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
		ms.append(dt)
		gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(_vp.get_viewport_rid()))
	ms = ms.slice(20)
	ms.sort()
	gpu = gpu.slice(20)
	gpu.sort()
	print("  %s ride: median %.2f ms, 1%% low %.2f ms, worst %.2f ms, max draws %d, graphics median %.2f ms" % [id, ms[ms.size() / 2], ms[int(ms.size() * 0.99)], ms[-1], worst_draws, gpu[gpu.size() / 2]])


func _check(id: String) -> void:
	var bad: int = 0
	var max_k: float = 0.0
	var max_g: float = 0.0
	var prev: Transform3D = _track.sample(-600.0)
	var s: float = -599.0
	while s < _track.length + 1300.0:
		var t: Transform3D = _track.sample(s)
		var step: float = prev.origin.distance_to(t.origin)
		if absf(step - 1.0) > 0.02 or (-t.basis.z).dot(t.origin - prev.origin) < 0.98 or not t.basis.is_conformal():
			bad += 1
		if t.origin.z >= prev.origin.z:
			bad += 1
		max_k = maxf(max_k, absf(_track.curvature(s)))
		max_g = maxf(max_g, absf(_track.grade(s)))
		prev = t
		s += 1.0
	# terrain must stay below the road plane at the shoulder edge
	var poke: int = 0
	var near_bad: int = 0
	var edge: float = _track.half_width(0.0) + _track.shoulder(0.0)
	for i: int in 400:
		var q: float = _track.length * i / 400.0
		for sg: float in [-1.0, 1.0]:
			if _track.surface_offset(q, sg * (edge + 0.5)) > 0.12:
				poke += 1
		if absf(_track.nearest_s(_track.to_global(_track.sample(q).origin)) - q) > 0.5:
			near_bad += 1
	var solid_on_road: int = 0
	var total: int = 0
	var brk: int = 0
	var o_s: float = 0.0
	while o_s < _track.length:
		for o: Dictionary in _track.obstacles_near(o_s, 25.0):
			total += 1
			if o["breakable"]:
				brk += 1
			if absf(float(o["x"])) - float(o["radius"]) < edge - 0.4:
				solid_on_road += 1
		o_s += 50.0
	print("  check %s: discontinuities %d, min radius %.0f m, max grade %.0f%%, shoulder pokes %d, nearest_s errors %d, obstacles %d (%d breakable), intruding %d"
			% [id, bad, 1.0 / maxf(max_k, 0.0001), max_g * 100.0, poke, near_bad, total, brk, solid_on_road])
	var fell: int = 0
	var broke: int = 0
	for o: Dictionary in _track.obstacles_near(500.0, 200.0):
		if o["breakable"]:
			broke += 1
			var left: int = _track.scenery._breakables.size()
			_track.break_obstacle(o)
			fell += left - _track.scenery._breakables.size()
	print("  broke %d breakables, %d fell, %d still reported" % [broke, fell, _track.obstacles_near(500.0, 200.0).filter(func(o: Dictionary) -> bool: return o["breakable"]).size()])
	var t0: int = Time.get_ticks_usec()
	for i: int in 20000:
		_track.sample(i * 0.2)
	print("  sample(): %.2f us" % ((Time.get_ticks_usec() - t0) / 20000.0))

## prof=1: graphics time (lower quartile) over the same stretch with one group of things hidden at a time.
func _profile(id: String) -> void:
	RenderingServer.viewport_set_measure_render_time(_vp.get_viewport_rid(), true)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	for mode: String in ["all", "grass", "road_leaf", "road_scan", "road_foliage", "road_facade", "road_ground", "Sea", "Surface", "no shadows", "all"]:
		var off: Array[Node3D] = []
		for c: Node in _track.get_children() + _track.scenery.get_children():
			var hit: bool = c.name == mode
			var mi := c as MultiMeshInstance3D
			if mi != null and mi.multimesh != null and mi.multimesh.mesh != null:
				var mat := mi.multimesh.mesh.surface_get_material(0) as ShaderMaterial
				hit = mat != null and mat.shader.resource_path.contains("road_grass" if mode == "grass" else mode)
			if hit:
				off.append(c as Node3D)
		for n: Node3D in off:
			n.process_mode = Node.PROCESS_MODE_DISABLED
			n.position.y -= 5000.0
			n.hide()
		if mode == "grass":
			_track.scenery.set_process(false)
		_track.sun.shadow_enabled = mode != "no shadows"
		var ms: Array[float] = []
		for f: int in 230:
			_place(700.0 + f * 1.7)
			await get_tree().process_frame
			if f > 30:
				ms.append(RenderingServer.viewport_get_measured_render_time_gpu(_vp.get_viewport_rid()))
		ms.sort()
		print("  %s without %s: %.2f ms (%d hidden)" % [id, mode, ms[ms.size() / 4], off.size()])
		for n: Node3D in off:
			n.show()
			n.position.y += 5000.0
		_track.scenery.set_process(true)
	_track.sun.shadow_enabled = true
