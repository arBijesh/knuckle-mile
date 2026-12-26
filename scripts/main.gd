extends Node
## Starts the game and moves between menus and races.
## Test run: godot --path . -- autotest venue=gullcoast tier=1 seconds=30 shots=/some/folder

var ui: UIRoot
var race: Race
var overlay: PerfOverlay
var _venue := ""
var _tier := 1
var _roam := false
var _loading := false
var _testing := false
var _quitting := false
var _cover_label: Label
var _keep_3d := false
var _applied: Array = []          ## graphics settings now in force for this race


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	InputSetup.register()
	ui = (load("res://scenes/ui_root.tscn") as PackedScene).instantiate()
	add_child(ui)
	overlay = PerfOverlay.new()
	add_child(overlay)
	ui.start_race.connect(start_race)
	ui.start_roam.connect(start_roam)
	ui.restart.connect(func() -> void:
		if _roam:
			start_roam(_venue)
		else:
			start_race(_venue, _tier))
	ui.pause_requested.connect(_pause)
	ui.resume.connect(_resume)
	Input.joy_connection_changed.connect(_on_pad)
	ui.quit_to_menu.connect(_to_menu)
	ui.results_closed.connect(func() -> void:
		_drop_race()
		Music.play_menu())
	ui.quit_game.connect(_quit)
	get_tree().auto_accept_quit = false
	ui.settings_changed.connect(_apply_settings)
	_apply_settings(Save.settings)
	var args := OS.get_cmdline_user_args()
	if args.has("autotest"):
		_autotest(args)
	else:
		_to_menu()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_quit()


## Sound stops first, and the mixer gets a moment to let go of the recordings it was playing.
func _quit() -> void:
	if _quitting:
		return
	_quitting = true
	InputSetup.still()
	_drop_race()
	Music.silence()
	Sfx.silence()
	var until := Time.get_ticks_msec() + 250
	while Time.get_ticks_msec() < until:
		await get_tree().process_frame
	get_tree().quit()


## The race never runs on without the player: any time the window is not in front, it pauses.
func _process(_delta: float) -> void:
	if race == null or _loading or _testing or race.autopilot or get_tree().paused:
		return
	if race.phase in ["countdown", "racing"] and not DisplayServer.window_is_focused():
		_pause()


## The longest version of a road, with no race on it.
func start_roam(venue_id: String, autopilot := false) -> void:
	await start_race(venue_id, Save.TIERS, autopilot, true)


func start_race(venue_id: String, tier: int, autopilot := false, roam := false) -> void:
	if _loading:
		return
	_loading = true
	_drop_race()
	_venue = venue_id
	_tier = tier
	_roam = roam
	Music.stop(0.6)
	var preparing := not _shaders_ready()
	var cover := _cover(preparing)
	# Two frames so the loading message is on screen before the road is built.
	await get_tree().process_frame
	await get_tree().process_frame
	race = Race.new()
	race.process_mode = Node.PROCESS_MODE_PAUSABLE
	race.autopilot = autopilot
	race.roaming = roam
	add_child(race)
	race.set_physics_process(false)
	var began := Time.get_ticks_msec()
	race.setup(venue_id, tier, 3 if roam else Save.races + 1)
	var built := Time.get_ticks_msec()
	race.finished.connect(_on_finished)
	race.hud = ui.show_hud(race)
	_apply_settings(Save.settings)
	await Fx.prewarm(race.camera, _show_step if preparing else Callable())
	if _quitting:        # closed half-way: the graphics are not ready, so the next start must say so again
		return
	_note_shaders_ready()
	if _testing:
		print("AUTOTEST loading: start-up %d ms, race %d ms, effects %d ms" % [began, built - began, Time.get_ticks_msec() - built])
	cover.queue_free()
	race.set_physics_process(true)
	Sfx.play_ambience(venue_id)
	Music.play_race(venue_id)
	_loading = false


## macOS compiles the shaders the first time each new build runs, which is slow only that once.
func _build_id() -> String:
	return "%s %d" % [ProjectSettings.get_setting("application/config/version"),
		FileAccess.get_modified_time(OS.get_executable_path())]


func _shaders_ready() -> bool:
	return FileAccess.get_file_as_string("user://graphics_ready.txt") == _build_id()


func _note_shaders_ready() -> void:
	if DisplayServer.get_name() == "headless": # background tests draw nothing, so nothing is prepared
		return
	var f := FileAccess.open("user://graphics_ready.txt", FileAccess.WRITE)
	if f != null:
		f.store_string(_build_id())


func _show_step(step: int, steps: int) -> void:
	_cover_label.text = "Preparing the graphics for your Mac.\nThis happens once after installing and can take a few minutes.\n\n" \
			+ "Step %d of %d" % [step, steps]


func _cover(preparing: bool) -> CanvasLayer:
	var layer := CanvasLayer.new()
	layer.layer = 100
	var back := ColorRect.new()
	back.color = Color("141129")
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	var label := Label.new()
	_cover_label = label
	label.text = "Loading the road"
	if preparing:
		_show_step(1, Fx.STEPS)
	label.add_theme_font_size_override("font_size", 40)
	label.set_anchors_preset(Control.PRESET_FULL_RECT)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	layer.add_child(back)
	layer.add_child(label)
	add_child(layer)
	return layer


## The button that closes the pause menu is also a riding button (B swings the weapon), so the race
## goes on one physics step later, when that press is over.
func _resume() -> void:
	var step := Engine.get_physics_frames()
	while Engine.get_physics_frames() <= step:
		await get_tree().process_frame
	if race != null and not _loading and ui.screen_name == "hud":
		get_tree().paused = false


## The controller in use ran out of battery or was unplugged.
func _on_pad(device: int, connected: bool) -> void:
	if not connected and device == InputSetup.pad:
		InputSetup.pad = -1
		if race != null and not race.autopilot and not get_tree().paused:
			_pause()


func _pause() -> void:
	if race == null or _loading or race.phase in ["ending", "results"]:
		return
	get_tree().paused = true
	InputSetup.still()
	ui.show_pause()


func _on_finished(result: Dictionary) -> void:
	var standings := UIRoot.standings_from(race)
	if race.autopilot:
		print("AUTOTEST result ", result)
		return
	ui.show_results(Save.settle_race(_venue, _tier, result), standings)
	# The results cover the whole screen: stop the engines and stop drawing the road behind them.
	race.process_mode = Node.PROCESS_MODE_DISABLED
	get_viewport().disable_3d = not _keep_3d


func _to_menu() -> void:
	_drop_race()
	ui.show_title()
	Music.play_menu()


func _drop_race() -> void:
	get_tree().paused = false
	get_viewport().disable_3d = false
	_applied = []
	if race != null:
		Sfx.stop_ambience()
		race.queue_free()
		race = null


func _apply_settings(settings: Dictionary) -> void:
	FramePacing.apply(settings["frame_rate"])
	overlay.show_overlay(settings["perf_overlay"])
	InputSetup.vibration = settings["vibration"]
	if not InputSetup.vibration:
		InputSetup.still()
	Graphics.motion_blur = settings["motion_blur"]
	if race == null or race.track == null:
		return
	race.camera.shake_scale = settings["camera_shake"]
	if race.player is PlayerBike:
		(race.player as PlayerBike).apply_steering_help(settings["steering_help"])
	# Changing the volume must not rebuild the sky.
	var wanted := [settings["graphics"], settings["render_scale"], settings["dynamic_scale"], settings["motion_blur"]]
	if wanted == _applied:
		return
	_applied = wanted
	var preset := String(settings["graphics"]).capitalize()
	Graphics.user_scale = float(settings["render_scale"])
	Graphics.apply(preset, race.track.world_environment, race.track.sun, race.track.venue)
	var vp := get_viewport()
	FramePacing.set_dynamic_scale(self, settings["dynamic_scale"], vp.scaling_3d_scale)


# --- Automatic test drive ---------------------------------------------------------------------

func _autotest(args: PackedStringArray) -> void:
	# A test window is rarely in front, and test races must never touch the player's own save.
	_testing = true
	Save.path = "user://autotest_save.json"
	var opt := {"venue": "gullcoast", "tier": "1", "seconds": "30", "shots": "", "every": "5", "hands": "0", "left": "0", "keep3d": "0", "roam": "0", "break": "", "menus": "0", "bike": "", "clean": "0", "pages": "0", "above": "0", "pump": "0", "at": "", "stops": "1", "stations": "0"}
	for a in args:
		if a.contains("="):
			opt[a.get_slice("=", 0)] = a.get_slice("=", 1)
	# hands=1 rides the real player bike through the input map instead of the autopilot.
	# pump=1 rides a thirsty, battered bike into the first fuel station of free roam, buys everything and rides off (pump=2: the second).
	# stops=0 leaves the fuel stations off the road; stations=1 takes pictures of them from fixed places and measures the frames there.
	RoadsideStops.none = opt["stops"] == "0"
	var pump := int(opt["pump"])
	var hands: bool = opt["hands"] == "1" or pump > 0
	if pump > 0:
		opt["roam"] = "1"
	if Bikes.has(opt["bike"]):
		Save.current_bike = opt["bike"]
	if opt["pages"] == "1":
		await _shoot_pages(opt["shots"])
	if opt["roam"] == "1":
		await start_roam(opt["venue"], not hands)
	else:
		await start_race(opt["venue"], int(opt["tier"]), not hands)
	var cash_before := Save.cash
	var races_before := Save.races
	print("AUTOTEST built in %d ms, %d bikes" % [race.track.build_ms, race.bikes.size()])
	if args.has("cars=1") or args.has("cars=2"):       # pictures of the small vehicles, or what they cost, then done
		if args.has("cars=1"):
			await CarShots.shoot(self, race, opt["shots"])
		else:
			await CarShots.compare(self, race)
		_quit()
		return
	if float(opt["left"]) > 0.0:
		race.player.s = race.track.length - float(opt["left"])
	# at=1240: starts there on the road.
	if opt["at"] != "":
		race.player.s = float(opt["at"])
	if pump > 0:
		race.player.s = race.track.stops[pump - 1] - 420.0
		race.fuel.level = 0.18
		race.player.bike_health = 45.0
		race.player.health = 55.0
		race.traffic.spread_around(race.player.s)
	_keep_3d = opt["keep3d"] == "1"
	if opt["stations"] == "1":
		await _shoot_stations(opt["shots"], opt["venue"])
	ui.visible = opt["clean"] != "1"       # pictures without the meters
	if opt["menus"] == "1":
		await _check_roam_menus()
	# break=wreck or break=bust: free roam must put the player back on the road by itself.
	if opt["break"] == "wreck":
		race.player.bike_health = 0.0
		race.player.crash(Vector3(1.0, 2.0, 0.0), "wrecked")
	elif opt["break"] == "bust":
		race.player.bust()
		race.police.busted.emit(race.player)
	# break=police (free roam): after 6 s the player falls with an officer right behind him.
	var officer_due: bool = opt["break"] == "police" and not race.police.officers.is_empty()
	var frames: Array[float] = []
	var slow: Array = []
	var began := Time.get_ticks_msec()
	var next_shot := float(opt["every"])
	var last := Time.get_ticks_usec()
	# Race time, so a busy machine still drives the full distance; 240 s of real time at most.
	if hands:
		Input.action_press("throttle")
	while race.phase != "results" and race.time < float(opt["seconds"]) and Time.get_ticks_msec() - began < 240000:
		await get_tree().process_frame
		if pump > 0:
			_ride_to_pump(race.track.stops[pump - 1])
		elif hands:
			_ride_by_hand()
		if officer_due and race.time > 6.0 and race.player.is_riding():
			officer_due = false
			_officer_behind()
		var now := Time.get_ticks_usec()
		frames.append((now - last) / 1000.0)
		if frames[-1] > 25.0:
			slow.append([frames[-1], "%.0f ms at %.1f s (physics %.1f ms, objects %d, bike state %d)" % [frames[-1], race.time,
				Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0,
				Performance.get_monitor(Performance.OBJECT_NODE_COUNT), race.player.state]])
		last = now
		if opt["shots"] != "" and race.time >= next_shot:
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s/%s_%05.2f.png" % [opt["shots"], opt["venue"], next_shot])
			if opt["above"] == "1":
				await _shot_above("%s/%s_%05.2f_above.png" % [opt["shots"], opt["venue"], next_shot])
			next_shot += float(opt["every"])
			last = Time.get_ticks_usec()
	if hands:
		for a: String in ["throttle", "brake", "left", "right"]:
			Input.action_release(a)
	if hands and race.phase == "results":
		# Real players get the results screen, which the autopilot skips.
		await get_tree().create_timer(2.5).timeout
		print("AUTOTEST results screen, cash %d" % Save.cash)
		var drawn := Engine.get_frames_drawn()
		await get_tree().create_timer(2.0).timeout
		print("AUTOTEST results: %d frames drawn in 2 s, window can draw %s, focused %s" % [Engine.get_frames_drawn() - drawn,
			DisplayServer.window_can_draw(), DisplayServer.window_is_focused()])
		if Engine.get_frames_drawn() == drawn:
			opt["shots"] = ""
		if opt["shots"] != "":
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s/%s_results.png" % [opt["shots"], opt["venue"]])
	if opt["roam"] == "1":
		print("AUTOTEST roam: phase %s, s %.0f of %.0f, bike %.0f, cash and races unchanged %s, riders at %s" % [race.phase, race.player.s,
			race.track.length, race.player.bike_health, Save.cash == cash_before and Save.races == races_before,
			race.bikes.map(func(b: BikeBase) -> int: return roundi(b.s - race.player.s))])
	if frames.is_empty(): # the pictures took all the time there was
		frames.append(0.0)
	frames.sort()
	slow.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	for e: Array in slow.slice(0, 12):
		print("AUTOTEST slow frame: ", e[1])
	print("AUTOTEST frames over 25 ms: ", slow.size())
	print("AUTOTEST t=%.1f s=%.0f place=%d speed=%.0f km/h state=%d frames=%d median=%.1f ms p99=%.1f ms" % [race.time, race.player.s,
		race.place_of(race.player), race.player.speed * 3.6, race.player.state, frames.size(), frames[frames.size() / 2], frames[int(frames.size() * 0.99)]])
	_quit()


## pages=1: pictures of the menus before the drive, to see that words and prices fit and every letter is there.
func _shoot_pages(dir: String) -> void:
	var pages: Dictionary[String, Callable] = {"venues": ui.show_venues, "roads": ui.show_roads, "garage": ui.show_garage,
		"results": ui.show_results.bind({"venue": "pinehollow", "tier": 2, "place": 2, "prize": 2400, "fine": 300, "cash_after": 30000, "time": 251.3, "qualified": true})}
	for id: String in pages:
		pages[id].call()
		await get_tree().create_timer(1.2).timeout
		if dir != "" and DisplayServer.get_name() != "headless":
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s/page_%s.png" % [dir, id])
	print("AUTOTEST pages: %s" % ", ".join(pages.keys()))


## Both stations from where a rider sees them, and the time a frame takes at each place (same places with stops=0).
func _shoot_stations(dir: String, venue: String) -> void:
	RoadsideStops.none = false
	var places := RoadsideStops.find(race.track)
	var vp := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	ui.visible = false
	var eye := Camera3D.new()
	race.add_child(eye)
	eye.fov = 70.0
	eye.far = race.camera.far
	for i in places.size():
		var at := places[i]
		race.player.s = at - 60.0
		# [metres along the road, metres out from the verge, height] of the eye and of what it looks at
		for v: Array in [["far", Vector3(-120, -5, 2.2), Vector3(0, 3, 2)], ["near", Vector3(-38, -4.5, 2.0), Vector3(0, 6, 2.2)], ["bay", Vector3(-9, 1.2, 1.7), Vector3(3, 6.2, 1.7)],
				["pumps", Vector3(-4.6, 1.8, 1.6), Vector3(-1, 6, 1.5)], ["tea", Vector3(6.0, 1.0, 1.9), Vector3(16, 9, 1.5)], ["back", Vector3(42, -6, 2.4), Vector3(0, 5, 2)]]:
			var a := v[1] as Vector3
			var b := v[2] as Vector3
			var verge := race.track.half_width(at) + race.track.shoulder(at)
			eye.look_at_from_position(race.track.sample(at + a.x) * Vector3(RoadTrack.KEEP * (verge + a.y), a.z, 0),
					race.track.sample(at + b.x) * Vector3(RoadTrack.KEEP * (verge + b.y), b.z, 0))
			eye.make_current()
			for q in 30:
				await get_tree().process_frame
			# by turns with and without the station, so that a busy Mac slows both alike; every frame is drawn, a hidden window too
			var parts := get_tree().get_nodes_in_group("fuel_station")
			var ms := [[], []]
			var tris := [0, 0]
			for turn in 12:
				for n in parts:
					n.visible = turn % 2 == 0
				for q in 12:
					RenderingServer.force_draw(false)
					if q >= 4: # the graphics chip reports a few frames late
						ms[turn % 2].append(RenderingServer.viewport_get_measured_render_time_gpu(vp))
				tris[turn % 2] = RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
			for n in parts:
				n.visible = true
			for k: Array in ms:
				k.sort()
			print("AUTOTEST station %s %d %s: graphics chip %.2f ms (quickest quarter %.2f), without the station %.2f ms (%.2f), %d triangles, without %d" % [venue, i + 1, v[0],
					ms[0][24], ms[0][12], ms[1][24], ms[1][12], tris[0], tris[1]])
			RenderingServer.force_draw(false)
			if dir != "" and DisplayServer.get_name() != "headless":
				get_viewport().get_texture().get_image().save_png("%s/%s_station%d_%s.png" % [dir, venue, i + 1, v[0]])
	race.camera.make_current()
	eye.queue_free()


## The road round the player from 40 m up, forward at the top: who rides and drives on which side.
func _shot_above(path: String) -> void:
	var eye := Camera3D.new()
	race.add_child(eye)
	eye.fov = 62.0
	var f := race.track.sample(race.player.s + 12.0)
	eye.look_at_from_position(f * Vector3(0.0, 40.0, 0.0), f.origin, -f.basis.z)
	eye.make_current()
	for i in 4:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
	race.camera.make_current()
	eye.queue_free()


func _officer_behind() -> void:
	var o: Police.Officer = race.police.officers[0]
	o.duty = Police.Officer.Duty.CHASING
	o.siren_time = Police.SIREN_LEAD
	o.s = race.player.s - 25.0
	o.x = race.player.x
	o.speed = race.player.speed
	race.player.crash(Vector3(1.0, 1.5, 0.0), "test")


## Steers toward the lane that goes with the race with key presses and throws a punch now and then.
func _ride_by_hand(lane := 3.0, hits := true) -> void:
	var p := race.player
	# Like a person he sees how far the bike leans and where that will take it.
	var v2 := p.speed * p.speed
	var going := p.lateral_v + (tan(p.lean) * 9.81 - race.track.curvature(p.s) * v2) * 0.25
	var want := lane * RoadTrack.KEEP - p.x - going * 0.7 + race.track.curvature(p.s + p.speed * 0.5) * v2 * 0.22
	for a: String in ["left", "right"]:
		var on := want < -0.5 if a == "left" else want > 0.5
		if on:
			Input.action_press(a)
		else:
			Input.action_release(a)
	if hits and Engine.get_process_frames() % 180 == 0:
		Input.action_press("punch")
	else:
		Input.action_release("punch")


var _stop_at := -1.0                ## race time when he stood in the bay
var _bought := 0


## Like a person: pulls in, stops in the bay, presses the three buttons one after another and rides off.
func _ride_to_pump(at: float) -> void:
	var p := race.player
	var left := at - p.s
	var stay := _bought < 4
	var out := race.track.half_width(p.s) + race.track.shoulder(p.s) + 2.7
	_ride_by_hand(out if left < 34.0 and left > -14.0 and stay or absf(left) < 14.0 else 3.0, false)
	Input.action_release("punch")
	var want := 30.0 if left > 400.0 or not stay else maxf(sqrt(2.0 * 4.0 * maxf(left - 0.5, 0.0)), 0.0)
	for a: String in ["throttle", "brake"]:
		if (p.speed < want - 0.5) if a == "throttle" else (p.speed > want + 0.4 or (stay and left < 0.8)):
			Input.action_press(a)
		else:
			Input.action_release(a)
	if not race.fuel.serving or not stay:
		return
	if _stop_at < 0.0:
		_stop_at = race.time
		print("AUTOTEST pump: stands %.1f m from the middle, x %.1f, tank %.0f%%, bike %.0f, cash %d, offers %s" % [p.s - at, p.x, race.fuel.level * 100.0,
				p.bike_health, Save.cash, race.fuel.offers()])
	if race.time > _stop_at + 2.0 + 1.6 * _bought:
		if _bought < 3:
			Input.action_press(Fuel.BUTTONS[_bought])
			get_tree().create_timer(0.1).timeout.connect(Input.action_release.bind(Fuel.BUTTONS[_bought]))
		_bought += 1
		if _bought == 4:
			print("AUTOTEST pump: tank %.0f%%, bike %.0f, health %.0f, cash %d, riding off" % [race.fuel.level * 100.0, p.bike_health, p.health, Save.cash])


## menus=1: road picker, pause, start again and leave, as the buttons do them.
func _check_roam_menus() -> void:
	var words := func() -> Array:
		return ui.find_children("*", "BaseButton", true, false).filter(func(b: Node) -> bool: return b is RoadButton \
				and not b.is_queued_for_deletion()).map(func(b: RoadButton) -> String: return b.text)
	_pause()
	print("AUTOTEST roam pause: paused %s, %s" % [get_tree().paused, words.call()])
	ui.resume.emit()
	while get_tree().paused:
		await get_tree().process_frame
	print("AUTOTEST roam resume: paused %s, on %s" % [get_tree().paused, ui.screen_name])
	_pause()
	ui.restart.emit()
	while _loading:
		await get_tree().process_frame
	print("AUTOTEST roam again: roaming %s, paused %s" % [race.roaming, get_tree().paused])
	_to_menu()
	await get_tree().process_frame
	print("AUTOTEST roam left: on %s, race gone %s, %s" % [ui.screen_name, race == null, words.call()])
	ui.show_roads()
	var cards := ui.find_children("*", "BaseButton", true, false).filter(func(b: Node) -> bool: return b is VenueCard)
	(cards[2] as VenueCard).pressed.emit()
	while _loading:
		await get_tree().process_frame
	print("AUTOTEST roam picked: %s, roaming %s, %d cards" % [_venue, race.roaming, cards.size()])
