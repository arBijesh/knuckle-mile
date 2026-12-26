extends Node3D
## One finished stretch of Gull Coast at low sun. Runs as a slow ride-through, or takes pictures:
## godot --path . --resolution 1920x1080 res://scenes/slice.tscn -- shots=chase,side,bike tag=v1 [fps=1] [gfx=High] [free=1]

const VIEW := {"chase": 150.0, "side": 158.0, "bike": 150.0, "sea": 330.0, "far": 420.0}
## Low sun over the water, ahead and to the right.
const LIGHT := {
	"sun_az": 44.0, "sun_color": Color(1.0, 0.80, 0.58), "sun_energy": 4.6, "sky_mean": 0.50, "exposure": 0.90,
	"ambient": 1.0, "contrast": 1.30, "saturation": 1.0, "fog_color": Color(0.70, 0.60, 0.55), "fog_density": 0.00034,
	"fog_scatter": 0.07, "fog_height": -10.0, "fog_height_density": 0.0022, "wetness": 0.0, "glow": 0.10, "sun_size": 0.6,
}
const SUN_EL := 9.5
## kind, s offset from the bike, metres into its lane (below 0 the other half), speed m/s
const CARS: Array = [["sedan", 34.0, 1.55, 24.0], ["pickup_work", 78.0, 4.4, 21.0], ["suv", 58.0, -1.6, -23.0],
	["hatchback", 128.0, -1.7, -24.0], ["semi_van", 175.0, 4.4, 20.0], ["muscle_wagon", 215.0, -4.4, -22.0]]

var track: RoadTrack
var world: SliceWorld
var bike: BikeBase
var cam: ChaseCamera
var env: WorldEnvironment
var sun: DirectionalLight3D
var _args: Dictionary[String, String] = {}
var _cars: Array[Node3D] = []
var _riding: bool = true


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		_args[a.get_slice("=", 0)] = a.get_slice("=", 1) if a.contains("=") else "1"
	var t0: int = Time.get_ticks_msec()
	var venue: Dictionary = Venues.get_venue("gullcoast").duplicate(true)
	venue["props"] = []
	venue["billboards_per_km"] = 0.0
	venue["guardrail"] = false
	venue["overhead_every"] = [1.0e6, 1.0e6]
	venue["hdri"] = SliceAssets.CACHE + "t_sky.res"
	venue["lighting"] = LIGHT
	track = RoadTrack.new()
	track.create_atmosphere = false
	add_child(track)
	track.build(venue, 1600.0, int(_args.get("seed", str(Venues.seed_for("gullcoast")))))
	track.scenery.visible = false
	world = SliceWorld.new()
	add_child(world)
	world.build(track, 100.0, 700.0)
	env = WorldEnvironment.new()
	env.environment = Environment.new()
	add_child(env)
	sun = DirectionalLight3D.new()
	add_child(sun)
	Graphics.apply(_args.get("gfx", "High"), env, sun, venue)
	_light()
	_add_bike()
	_add_cars()
	_place_all(VIEW["chase"])
	print("slice built in %d ms" % (Time.get_ticks_msec() - t0))
	if _args.has("shots") or _args.has("fps"):
		_riding = false
		_run()


## What the slice needs beyond the preset; reported to the graphics owner.
func _light() -> void:
	var az: float = deg_to_rad(float(LIGHT["sun_az"]))
	var el: float = deg_to_rad(SUN_EL)
	sun.basis = Basis.looking_at(-Vector3(sin(az) * cos(el), sin(el), -cos(az) * cos(el)), Vector3.UP)
	# 9 degrees of sun needs more bias than the preset gives, or flat ground shows acne stripes
	sun.shadow_bias = 0.09
	sun.shadow_normal_bias = 3.2
	sun.shadow_contact_shadows_allow = _args.has("contact") # speckles grass and grazing road at this sun height


func _add_bike() -> void:
	bike = BikeBase.new()
	var stats: Dictionary = Bikes.by_id("bellwether")
	add_child(bike)
	bike.setup(track, stats, "", VIEW["chase"], 2.1 * RoadTrack.KEEP)
	bike.speed = 31.0
	bike.set_physics_process(false)
	cam = ChaseCamera.new()
	cam.auto_step = false
	add_child(cam)
	cam.far = 9000.0
	cam.follow(bike)
	cam.make_current()


func _add_cars() -> void:
	for c: Array in CARS:
		var path: String = "res://assets/models/traffic/%s.glb" % c[0]
		if not ResourceLoader.exists(path):
			push_warning("Slice: %s has not arrived" % path)
			continue
		var n := Node3D.new()
		var from: float = 0.0
		for l: int in 3: # detailed, middle and far models by distance
			var lod: Node3D = (load(path.replace(".glb", ["", "_lod1", "_lod1"][l] + ".glb")) as PackedScene).instantiate() as Node3D
			n.add_child(lod)
			for g: Node in lod.find_children("*", "GeometryInstance3D", true, false):
				(g as GeometryInstance3D).visibility_range_begin = from
				(g as GeometryInstance3D).visibility_range_end = [22.0, 70.0, 0.0][l]
			from = [22.0, 70.0, 0.0][l]
		n.set_meta(&"plan", c)
		add_child(n)
		_cars.append(n)


func _place_all(s: float, t: float = 0.0) -> void:
	bike.s = s
	bike.place()
	for n: Node3D in _cars:
		var c: Array = n.get_meta(&"plan")
		var xf: Transform3D = track.sample(s + float(c[1]) + float(c[3]) * t)
		if float(c[3]) < 0.0:
			xf = xf * Transform3D(Basis(Vector3.UP, PI), Vector3(float(c[2]) * RoadTrack.KEEP, 0.0, 0.0))
		else:
			xf = xf * Transform3D(Basis.IDENTITY, Vector3(float(c[2]) * RoadTrack.KEEP, 0.0, 0.0))
		n.global_transform = xf


func _process(dt: float) -> void:
	if not _riding:
		return
	var s: float = bike.s + bike.speed * dt
	if s > 690.0:
		s = 110.0
		cam.snap()
	_place_all(s)
	bike.lean = -atan(bike.speed * bike.speed * track.curvature(s) / 9.81) * -1.0
	cam.step(dt)


func _run() -> void:
	for i: int in 5:
		await get_tree().process_frame
	for v: String in _args.get("shots", "").split(",", false):
		var free: Camera3D = _frame(v)
		for i: int in int(_args.get("settle", "40")):
			bike.lean = atan(bike.speed * bike.speed * track.curvature(bike.s) / 9.81)
			if free == null:
				cam.step(0.016)
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var out: String = "%s/slice_%s_%s.png" % [_args.get("out", "res://previews/race"), v, _args.get("tag", "v0")]
		get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path(out))
		print("%s draws=%d prims=%.2fM" % [out, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
				RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1e6])
		if free != null:
			free.queue_free()
	if _args.has("profile"):
		await _profile()
	if _args.has("fps"):
		await _measure()
	get_tree().quit()


## Returns a stand-alone camera for every view except the chase view.
func _frame(v: String) -> Camera3D:
	_place_all(VIEW.get(v, 150.0))
	if v == "chase":
		cam.make_current()
		cam.snap()
		return null
	var c := Camera3D.new()
	add_child(c)
	c.near = 0.05
	c.far = 9000.0
	var f: Transform3D = track.sample(bike.s)
	var at := Vector3.ZERO
	match v:
		"side": # knee height on the inland verge, looking across the road to the sea
			c.fov = 42.0
			c.global_position = track.ground_point(bike.s - 9.0, -11.6) + Vector3.UP * 0.62
			at = track.sample(bike.s + 7.0) * Vector3(4.0, 0.9, 0.0)
		"bike":
			c.fov = 32.0
			c.global_position = f * Vector3(2.1 * RoadTrack.KEEP - 4.0, 1.15, 3.9)
			at = f * Vector3(2.1 * RoadTrack.KEEP + 0.05, 0.78, -0.1)
		"sea":
			c.fov = 50.0
			c.global_position = track.ground_point(bike.s, 13.0) + Vector3.UP * 2.0
			at = track.sample(bike.s + 60.0) * Vector3(70.0, -16.0, 0.0)
		"far":
			c.fov = 38.0
			c.global_position = f * Vector3(5.0, 2.4, 0.0)
			at = track.sample(bike.s + 200.0) * Vector3(60.0, 0.0, 0.0)
	c.look_at(at)
	c.make_current()
	return c


## GPU time of the still chase view with one thing switched off at a time.
func _profile() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	_frame("chase")
	var e: Environment = env.environment
	var plain := StandardMaterial3D.new()
	var road_parts: Array = track.get_node(^"Surface").get_children()
	var paint := func(slot: int, m: Material) -> Array:
		var was: Material = (road_parts[0] as MeshInstance3D).get_surface_override_material(slot)
		for mi: MeshInstance3D in road_parts:
			mi.set_surface_override_material(slot, m if m != null else was)
		return [was]
	var base: float = await _gpu()
	print("fps profile base %.1f ms" % base)
	var tris := func() -> float:
		return RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1e6
	var all: float = tris.call()
	for g: String in ["grass0", "grass1", "grass2", "tree", "tree_shadow", "bushA", "bushA_shadow", "bushB", "bushB_shadow", "heath", "heath_shadow", "thicket", "weedA", "weedB", "rockA", "rockA_shadow", "rockB", "rockB_shadow", "sea"]:
		get_tree().call_group("slice_" + g, "hide")
		for i: int in 3:
			await get_tree().process_frame
		print("fps tris %s %.2f M" % [g, all - float(tris.call())])
		get_tree().call_group("slice_" + g, "show")
	for part: Array in [["cars", _cars], ["bike", [bike, bike.visual.rider_root]], ["track", [track]], ["world", [world]]]:
		for n: Node3D in part[1]:
			n.hide()
		for i: int in 3:
			await get_tree().process_frame
		print("fps tris %s %.2f M" % [part[0], all - float(tris.call())])
		for n: Node3D in part[1]:
			n.show()
	await _gpu()
	for g: String in ["grass0", "grass1", "grass2", "sea", "tree", "tree_shadow", "bushA", "bushB", "heath", "bushA_shadow", "thicket", "weedA", "rockA", "rockB"]:
		get_tree().call_group("slice_" + g, "hide")
		print("fps profile -%s %.1f" % [g, base - await _gpu()])
		get_tree().call_group("slice_" + g, "show")
	for slot: int in 2:
		var was: Array = paint.call(slot, plain)
		print("fps profile -%s shader %.1f" % [["road", "ground"][slot], base - await _gpu()])
		paint.call(slot, was[0])
	for n: Node3D in _cars:
		n.hide()
	print("fps profile -cars %.1f" % (base - await _gpu()))
	for n: Node3D in _cars:
		n.show()
	bike.hide()
	bike.visual.rider_root.hide()
	print("fps profile -bike %.1f" % (base - await _gpu()))
	bike.show()
	bike.visual.rider_root.show()
	sun.shadow_enabled = false
	print("fps profile -shadows %.1f" % (base - await _gpu()))
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	print("fps profile 2 splits %.1f" % (base - await _gpu()))
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	var far_was: float = sun.directional_shadow_max_distance
	sun.directional_shadow_max_distance = 90.0
	print("fps profile shadows to 90 m %.1f" % (base - await _gpu()))
	sun.directional_shadow_max_distance = far_was
	RenderingServer.environment_set_ssao_quality(RenderingServer.ENV_SSAO_QUALITY_VERY_LOW, true, 0.5, 1, 40.0, 90.0)
	print("fps profile ssao very low %.1f" % (base - await _gpu()))
	RenderingServer.environment_set_ssao_quality(RenderingServer.ENV_SSAO_QUALITY_LOW, true, 0.5, 2, 60.0, 160.0)
	e.ssao_enabled = false
	print("fps profile -ssao %.1f" % (base - await _gpu()))
	e.ssao_enabled = true
	e.glow_enabled = false
	print("fps profile -glow %.1f" % (base - await _gpu()))
	e.glow_enabled = true
	var comp: Compositor = env.compositor
	env.compositor = null
	print("fps profile -blur %.1f" % (base - await _gpu()))
	env.compositor = comp
	world.hide()
	print("fps profile -world %.1f" % (base - await _gpu()))
	track.hide()
	print("fps profile -world -track %.1f" % (base - await _gpu()))
	track.show()
	world.show()
	print("fps profile base again %.1f ms" % await _gpu())


func _gpu() -> float:
	var v: PackedFloat32Array = []
	for i: int in 40:
		await get_tree().process_frame
		if i >= 10:
			v.append(RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid()))
	v.sort()
	return v[v.size() / 2]


func _measure() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	_frame("chase")
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	var ms: PackedFloat32Array = []
	var gpu: PackedFloat32Array = []
	var last: int = Time.get_ticks_usec()
	var secs: float = float(_args.get("secs", "20"))
	var t0: int = last
	while Time.get_ticks_usec() - t0 < secs * 1e6:
		await get_tree().process_frame
		var now: int = Time.get_ticks_usec()
		var dt: float = (now - last) / 1e6
		last = now
		_riding = true
		_process(minf(dt, 0.05))
		_riding = false
		ms.append(dt * 1000.0)
		gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid()))
	ms = ms.slice(30)
	gpu = gpu.slice(30)
	ms.sort()
	gpu.sort()
	print("fps: median %.2f ms, 99%% %.2f ms, worst %.2f ms, gpu median %.2f ms, frames %d" % [ms[ms.size() / 2], ms[int(ms.size() * 0.99)], ms[-1], gpu[gpu.size() / 2], ms.size()])
