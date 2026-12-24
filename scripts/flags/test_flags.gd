extends Node3D
## Pictures and timings for VehicleFlag.
## godot --path . res://scenes/test_flags.tscn -- shots=cars,close,bike,crash,hang,decal tag=v1 out=/abs/dir
## Other options: only=sedan,suv  venue=cutter  bench=60  gfx=High

const Flag := preload("res://scripts/flags/vehicle_flag.gd")
const DIR := "res://assets/models/traffic/"
const KINDS: Array[String] = ["hatchback", "sedan", "muscle_sedan", "muscle_wagon", "suv", "pickup_crew", "pickup_work",
	"van_panel", "truck_box", "semi_van", "semi_tanker", "bus_school", "bus_coach", "police_car", "police_interceptor"]
const DT := 1.0 / 60.0

var _args: Dictionary[String, String] = {}
var _track: RoadTrack
var _cam: Camera3D
var _out := "res://previews/flags"
var _tag := "v1"
var _movers: Array[Dictionary] = []    # {node, s, x, v, dir}


func _ready() -> void:
	InputSetup.register()
	for a: String in OS.get_cmdline_user_args():
		var kv := a.split("=")
		_args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	_out = _args.get("out", _out)
	_tag = _args.get("tag", _tag)
	_run()


func _run() -> void:
	var id: String = _args.get("venue", "cutter")
	_track = RoadTrack.new()
	add_child(_track)
	_track.build(Venues.get_venue(id), 3000.0, Venues.seed_for(id))
	Graphics.apply(_args.get("gfx", "High"), _track.world_environment, _track.sun, _track.venue)
	Graphics.motion_blur = float(_args.get("blur", "0"))
	_cam = Camera3D.new()
	_cam.far = 3000.0
	_cam.near = 0.05
	add_child(_cam)
	_cam.make_current()
	if _args.has("probe"):
		_use_probe_picture()
	if _args.has("bench"):
		await _bench(int(_args["bench"]))
	for shot: String in _args.get("shots", "").split(",", false):
		await call("_shoot_" + shot)
	get_tree().quit()


## Letters instead of the flag, to prove that neither side is mirrored or upside down.
func _use_probe_picture() -> void:
	var img := Image.create(24, 16, false, Image.FORMAT_RGB8)
	img.fill(Color.WHITE)
	for y in range(3, 13):
		img.set_pixel(5, y, Color.BLACK)
		img.set_pixel(6, y, Color.BLACK)
	for x in range(5, 12):
		img.set_pixel(x, 3, Color.RED)
		if x < 10:
			img.set_pixel(x, 7, Color.BLUE)
	img.resize(384, 256, Image.INTERPOLATE_NEAREST)
	img.generate_mipmaps()
	Flag._picture = ImageTexture.create_from_image(img)


func _car(kind: String, s: float, x: float, v: float, dir := 1) -> Node3D:
	var root := Node3D.new()
	root.add_child((load(DIR + kind + ".glb") as PackedScene).instantiate())
	add_child(root)
	_movers.append({"node": root, "s": s, "x": x, "v": v, "dir": dir})
	_put(_movers[-1])
	Flag.attach(root, kind)
	return root


func _put(m: Dictionary) -> void:
	var f: Transform3D = _track.sample(m["s"]).translated_local(Vector3(m["x"], 0.0, 0.0))
	if m["dir"] < 0:
		f = f.rotated_local(Vector3.UP, PI)
	(m["node"] as Node3D).global_transform = f


func _advance() -> void:
	for m in _movers:
		m["s"] += m["v"] * m["dir"] * DT
		_put(m)


func _clear() -> void:
	for m in _movers:
		(m["node"] as Node).queue_free()
	_movers.clear()
	await get_tree().process_frame


## Runs in fixed 60 Hz steps (start Godot with --fixed-fps 60) with the camera tied to a node.
func _ride(frames: int, on: Node3D, eye: Vector3, look: Vector3, fov: float) -> void:
	_cam.fov = fov
	for i in frames:
		_advance()
		_cam.global_position = on.global_transform * eye
		_cam.look_at(on.global_transform * look, on.global_basis.y)
		await get_tree().process_frame


func _save(label: String) -> void:
	await RenderingServer.frame_post_draw
	var path := ProjectSettings.globalize_path("%s/%s_%s.png" % [_out, label, _tag])
	get_viewport().get_texture().get_image().save_png(path)
	print("saved ", path)


func _kinds() -> Array[String]:
	if not _args.has("only"):
		return KINDS
	var out: Array[String] = []
	out.assign(Array(_args["only"].split(",")))
	return out


## Every vehicle at 20 m/s: whole vehicle from the front right, then a chase view from behind.
func _shoot_cars() -> void:
	for kind in _kinds():
		var n := _car(kind, 300.0, 2.6, 20.0)
		var half: float = VehicleFlag._bounds(n, Transform3D.IDENTITY).size.z * 0.5
		var high: float = VehicleFlag._bounds(n, Transform3D.IDENTITY).size.y
		await _ride(70, n, Vector3(2.0 + half * 0.55, 0.9 + high * 0.45, -half - 1.6 - half * 0.25), Vector3(0.2, high * 0.55, -half * 0.35), 48.0)
		await _save(kind + "_front")
		await _ride(30, n, Vector3(2.1, maxf(1.8, high * 0.62), half + 2.6 + high * 0.9), Vector3(0.6, high * 0.65, -3.0), 55.0)
		await _save(kind + "_chase")
		await _clear()


## The cloth itself, from both sides.
func _shoot_close() -> void:
	for kind in _kinds():
		var n := _car(kind, 300.0, 2.6, float(_args.get("v", "14")))
		var f := Flag.attach(n, kind)
		var mid := f.position + Vector3(0.0, f.pole_length - f.flag_height * 0.6, f.flag_height * 0.7)
		await _ride(80, n, mid + Vector3(0.75, 0.12, 0.25), mid, 45.0)
		await _save(kind + "_cloth_right")
		await _ride(20, n, mid + Vector3(-0.75, 0.12, 0.25), mid, 45.0)
		await _save(kind + "_cloth_left")
		await _clear()


## Standing still in a light breeze.
func _shoot_hang() -> void:
	for wind: Vector3 in [Vector3(0.1, 0, 0.3), Vector3(2.0, 0, 1.4), Vector3(4.0, 0, 3.0)]:
		VehicleFlag.world_wind = wind
		var n := _car("sedan", 300.0, 2.6, 0.0)
		var f := Flag.attach(n, "sedan")
		var mid := f.position + Vector3(0.0, f.pole_length * 0.55, 0.12)
		await _ride(90, n, mid + Vector3(1.0, 0.15, -0.3), mid, 45.0)
		await _save("parked_wind_%d" % roundi(wind.length()))
		await _clear()


func _rider(cls: String, stats: Dictionary, who: String, s: float, x: float, v: float) -> BikeBase:
	var b: BikeBase = PlayerBike.new() if cls == "player" else (Police.Officer.new() if cls == "police" else BikeBase.new())
	b.setup(_track, stats, who, s, x)
	b.set_process(false)
	b.set_physics_process(false)
	add_child(b)
	b.speed = v
	b.place()
	Flag.attach(b, "bike")
	return b


func _follow_bike(bikes: Array[BikeBase], chase: ChaseCamera, frames: int, steer := 0.0, throttle := 0.7) -> void:
	for i in frames:
		for b in bikes:
			b.throttle = throttle
			b.steer = steer
			b.step(DT)
		chase.step(DT)
		await get_tree().process_frame


## Player, a rival and a police rider, seen by the real chase camera, then from the side.
func _shoot_bike() -> void:
	var player := _rider("player", Bikes.by_id("hairpin"), "", 300.0, 1.5, 38.0)
	var rival := _rider("rival", Bikes.by_id("nightjar"), "Sister Voltage", 306.0, 4.0, 38.0)
	var cop := _rider("police", Police.STATS, "Officer 1", 309.0, -0.8, 38.0)
	var bikes: Array[BikeBase] = [player, rival, cop]
	var chase := ChaseCamera.new()
	chase.auto_step = false
	chase.shake_scale = 0.0
	add_child(chase)
	chase.follow(player)
	chase.make_current()
	await _follow_bike(bikes, chase, 60)
	await _save("bike_chase")
	await _follow_bike(bikes, chase, 26, 0.9)
	await _save("bike_chase_lean")
	await _follow_bike(bikes, chase, 60)
	_cam.make_current()
	for view: Array in [["bike_side", Vector3(-3.0, 1.1, 0.9), Vector3(0, 0.95, 0.35), 45.0], ["bike_rear", Vector3(-1.3, 1.45, 2.3), Vector3(0, 1.05, 0.5), 50.0],
			["bike_cloth", Vector3(-0.95, 1.35, 1.35), Vector3(-0.15, 1.25, 0.95), 45.0]]:
		_cam.fov = view[3]
		for i in 14:
			player.throttle = 0.7
			player.step(DT)
			_cam.global_position = player.global_transform * (view[1] as Vector3)
			_cam.look_at(player.global_transform * (view[2] as Vector3))
			await get_tree().process_frame
		await _save(view[0])
	for b in bikes:
		b.queue_free()
	chase.queue_free()


## A crash: the flag must stay with the bike, stream while it slides and settle on the road.
func _shoot_crash() -> void:
	for side: float in [-1.0, 1.0]:
		var b := _rider("rival", Bikes.by_id("hairpin"), "Pike Odom", 300.0, 1.5, 34.0)
		for i in 30:
			b.throttle = 0.7
			b.step(DT)
			await get_tree().process_frame
		b.crash(Vector3(3.0 * side, 1.0, 0.0), "test")
		_cam.make_current()
		_cam.fov = 48.0
		for i in 150:
			b.step(DT)
			_cam.global_position = b.global_transform * Vector3(-2.2 * side, 1.7, 2.4)
			_cam.look_at(b.global_transform * Vector3(0, 0.3, 0.3))
			await get_tree().process_frame
			if i in [10, 34, 140]:
				await _save("crash_%s_%d" % ["left" if side < 0.0 else "right", [10, 34, 140].find(i) + 1])
		# Once settled, a close look at the cloth on the road.
		var f := Flag.attach(b, "bike")
		for i in 30:
			var top := f.global_transform * Vector3(0.0, f.pole_length * 0.8, 0.0)
			_cam.global_position = top + b.global_transform.basis * Vector3(-0.7 * side, 0.55, 0.5)
			_cam.look_at(top)
			await get_tree().process_frame
		await _save("crash_%s_settled" % ["left" if side < 0.0 else "right"])
		b.queue_free()


func _shoot_decal() -> void:
	var n := _car("sedan", 300.0, 2.6, 15.0)
	Flag.add_decals(n, "sedan")
	await _ride(60, n, Vector3(4.2, 1.5, -1.4), Vector3(0.0, 0.8, 0.0), 45.0)
	await _save("decal_door_right")
	await _ride(20, n, Vector3(-4.2, 1.5, -1.4), Vector3(0.0, 0.8, 0.0), 45.0)
	await _save("decal_door_left")
	await _clear()
	var b := _rider("rival", Bikes.by_id("hairpin"), "Hollis Crane", 300.0, 1.5, 0.0)
	Flag.add_decals(b, "bike")
	for i in 30:
		_cam.global_position = b.global_transform * Vector3(-1.7, 1.25, -0.5)
		_cam.look_at(b.global_transform * Vector3(0, 0.8, -0.05))
		await get_tree().process_frame
	await _save("decal_tank")
	b.queue_free()


## Same traffic with and without flags, V-Sync off. Start WITHOUT --fixed-fps.
func _bench(count: int) -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var flags: Array[VehicleFlag] = []
	for i in count:
		var n := _car(["sedan", "hatchback", "suv", "van_panel"][i % 4] if not _args.has("bare") else "sedan",
			300.0 + 2.6 * (i / 2), 3.0 if i % 2 == 0 else -3.0, 0.001)
		flags.append(Flag.attach(n, ""))
	var base := _track.sample(292.0)
	_cam.fov = 70.0
	_cam.global_position = base * Vector3(0, 2.2, 0)
	_cam.look_at(_track.sample(330.0) * Vector3(0, 1.0, 0))
	for i in 240:
		await get_tree().process_frame
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	var sums := {true: [[], [], []], false: [[], [], []]}
	var draws := {}
	for block in 8:
		var on := block % 2 == 0
		for f in flags:
			f.visible = on
			f.set_process(on)
		for i in 30:
			await get_tree().process_frame
		var last := Time.get_ticks_usec()
		for i in 250:
			await get_tree().process_frame
			var now := Time.get_ticks_usec()
			(sums[on][0] as Array).append((now - last) / 1000.0)
			last = now
			(sums[on][1] as Array).append(RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid()))
			(sums[on][2] as Array).append(RenderingServer.viewport_get_measured_render_time_cpu(get_viewport().get_viewport_rid()))
		draws[on] = [RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)]
	var t0 := Time.get_ticks_usec()
	for i in 200:
		for f in flags:
			f._process(DT)
	var script_ms := (Time.get_ticks_usec() - t0) / 200000.0
	for on: bool in [true, false]:
		var med: Array[float] = []
		for a: Array in sums[on]:
			a.sort()
			med.append(a[a.size() / 2])
		print("BENCH %d flags %s: frame %.3f ms, gpu %.3f ms, render cpu %.3f ms, draws %d, tris %d" % [count, "ON " if on else "OFF", med[0], med[1], med[2], draws[on][0], draws[on][1]])
	print("BENCH script for %d moving flags: %.3f ms a frame" % [count, script_ms])
	await _clear()
