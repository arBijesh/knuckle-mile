extends Node
## Tests without a window: long play, controller, even movement, music, garage flag, kicks, first start.
## godot --headless --fixed-fps 60 --path . scenes/test_steady.tscn -- --long rounds=4 | --ends venue=cutter rounds=8 | --pad | --music | --extras
## godot --headless --fixed-fps 144 --path . scenes/test_steady.tscn -- --even venue=gullcoast
## Without a window Save uses its own file, so the player's progress is never read or written.

const PAD := 1
signal drawn                 ## after everything else had its _process

var m: Node
var ui: UIRoot
var bad := 0
var opt := {"rounds": "4", "venue": "gullcoast", "race": "60", "roam": "70"}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 1000
	if DisplayServer.get_name() != "headless":
		push_error("test_steady runs only with --headless")
		get_tree().quit(1)
		return
	Save.new_game()
	Save.settings = Save.DEFAULT_SETTINGS.duplicate()
	m = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	m._testing = true
	add_child(m)
	ui = m.ui
	var args := OS.get_cmdline_user_args()
	for a in args:
		if a.contains("="):
			opt[a.get_slice("=", 0)] = a.get_slice("=", 1)
	await frames(5)
	if args.has("--long"):
		await _long()
	elif args.has("--ends"):
		await _ends()
	elif args.has("--pad"):
		await _pad()
	elif args.has("--even"):
		await _even()
	elif args.has("--music"):
		await _music()
	elif args.has("--extras"):
		await _extras()
	print("STEADY done, %d failed" % bad)
	m._quit()


func _process(_d: float) -> void:
	drawn.emit()


func check(ok: bool, what: String) -> void:
	bad += 0 if ok else 1
	print("%s %s" % ["ok  " if ok else "FAIL", what])


func frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func loaded() -> void:
	while m._loading:
		await get_tree().process_frame


## ---- long play -----------------------------------------------------------------------------

func _long() -> void:
	var played := 0.0
	var rows: Array = []
	for round_no in int(opt["rounds"]):
		for v: String in Save.VENUES:
			await m.start_race(v, 1)
			played += await _ride(float(opt["race"]), false)
			var was := _where()
			for i in 20:                          # moving him in mid-crash would leave his bike behind
				if not m.race.player.is_riding():
					await _ride(1.0, false)
			m.race.player.s = m.race.track.length - 250.0
			played += await _ride(60.0, true)
			if m.race.phase != "results":
				print("     before the jump: %s\n     now: %s" % [was, _where()])
			ui.restart.emit()                      # "Race here again"
			await loaded()
			played += await _ride(12.0, false)
			m._pause()
			await frames(3)
			ui.quit_to_menu.emit()
			await m.start_roam(v)
			for what: String in ["wreck", "bust", "lap", "crash", "hits"]:
				var r: Race = m.race
				match what:
					"wreck":
						r.player.bike_health = 0.0
						r.player.crash(Vector3(1, 2, 0), "wrecked")
					"bust":
						r.player.bust()
						r.police.busted.emit(r.player)
					"lap":
						r.player.s = r.track.length - 400.0
					"crash":
						r.player.invuln = 0.0
						r.player.crash(Vector3(2, 3, 0), "traffic")
				played += await _ride(float(opt["roam"]) / 5.0, false)
			ui.restart.emit()
			await loaded()
			played += await _ride(5.0, false)
			m._to_menu()
			ui.show_garage()
			await frames(10)
			ui.show_title()
			await frames(200)
			rows.append(_row(v))
			print("LONG %5.1f min  round %d %-10s %s" % [played / 60.0, round_no + 1, v, rows[-1]])
	var n := Save.VENUES.size()
	for i in n:
		var a: Dictionary = rows[rows.size() - 2 * n + i]
		var b: Dictionary = rows[rows.size() - n + i]
		print("LONG last round against the one before, %-10s objects %+d, nodes %+d, resources %+d, memory %+.2f MB" % [Save.VENUES[i],
			b.objects - a.objects, b.nodes - a.nodes, b.resources - a.resources, b.mb - a.mb])
		check(b.orphans <= a.orphans and b.objects - a.objects < 150 and b.mb - a.mb < 3.0, "no growth on " + Save.VENUES[i])


## Many race endings on one road: does the results screen always come?
func _ends() -> void:
	for n in int(opt["rounds"]):
		await m.start_race(opt["venue"], 1)
		await _ride(10.0 + 7.0 * n, false)
		var was := _where()
		for i in 20:                          # moving him in mid-crash would leave his bike behind
			if not m.race.player.is_riding():
				await _ride(1.0, false)
		m.race.player.s = m.race.track.length - 250.0
		for part in 12:
			await _ride(5.0, part == 11)
			if part > 3 and m.race.phase != "results":
				print("     %d s: %s" % [part * 5 + 5, _where()])
			elif m.race.phase == "results":
				break
		if m.race.phase != "results":
			print("     before the jump: ", was)
		else:
			print("ok   results after ", _where())


func _where() -> String:
	var p: PlayerBike = m.race.player
	return "phase %s, state %d for %.1f s, s %.1f of %.0f, x %.2f, h %.2f, %.0f km/h, throttle %.1f, brake %.1f, health %.0f, input %s" % [m.race.phase, p.state,
		p.state_time if "state_time" in p else -1.0, p.s, m.race.track.length, p.x, p.h, p.speed * 3.6, p.throttle, p.brake, p.bike_health, p.input_enabled]


func _row(_v: String) -> Dictionary:
	return {"objects": int(Performance.get_monitor(Performance.OBJECT_COUNT)), "nodes": int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
		"orphans": int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)), "resources": int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)),
		"mb": snappedf(Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0, 0.01)}


## Rides by itself for some race seconds, or until the results are up. Returns the seconds ridden.
func _ride(seconds: float, to_end: bool) -> float:
	var ticks := Engine.get_physics_frames()
	Input.action_press("throttle")
	while (Engine.get_physics_frames() - ticks) / 120.0 < seconds and m.race.phase != "results":
		await get_tree().process_frame
		m._ride_by_hand()
	for a: String in ["throttle", "left", "right", "punch"]:
		Input.action_release(a)
	if to_end:
		check(m.race.phase == "results" and ui.screen_name == "results", "race finished, results shown")
	return (Engine.get_physics_frames() - ticks) / 120.0


## ---- controller ----------------------------------------------------------------------------

func button(b: JoyButton, down: bool) -> void:
	var e := InputEventJoypadButton.new()
	e.device = PAD
	e.button_index = b
	e.pressed = down
	e.pressure = 1.0 if down else 0.0
	Input.parse_input_event(e)


func tap(b: JoyButton) -> void:
	button(b, true)
	await frames(3)
	button(b, false)
	await frames(3)


func axis(a: JoyAxis, v: float) -> void:
	var e := InputEventJoypadMotion.new()
	e.device = PAD
	e.axis = a
	e.axis_value = v
	Input.parse_input_event(e)


func focus_text() -> String:
	var c := get_viewport().gui_get_focus_owner()
	if c is RoadButton:
		return (c as RoadButton).text
	if c is VenueCard:
		return (c as VenueCard).venue
	if c is SettingRow:
		return (c as SettingRow).title
	return str(c)


## Presses down until the wanted entry has the focus.
func go_to(text: String, way := JOY_BUTTON_DPAD_DOWN) -> bool:
	for i in 30:
		if focus_text() == text:
			return true
		await tap(way)
	return false


func _pad() -> void:
	await tap(JOY_BUTTON_DPAD_DOWN)
	check(ui.using_gamepad and InputSetup.pad == PAD, "second controller is noticed, hints switch")
	# Every menu from the title.
	for e: Array in [["Garage", "garage"], ["Options", "options"], ["Credits", "credits"], ["Free roam", "roads"], ["Start racing", "venues"]]:
		check(await go_to(e[0]), "title: D-pad reaches " + e[0])
		await tap(JOY_BUTTON_A)
		check(ui.screen_name == e[1], "A opens " + e[1])
		if e[1] == "garage":
			await tap(JOY_BUTTON_DPAD_DOWN)
			var before := focus_text()
			await tap(JOY_BUTTON_DPAD_DOWN)
			check(focus_text() != before, "garage: D-pad walks the bikes")
		elif e[1] == "options":
			await _pad_options()
		elif e[1] == "credits":
			await tap(JOY_BUTTON_DPAD_DOWN)
			check((ui._screen as CreditsScreen)._scroll.scroll_vertical == 130, "credits: one D-pad press scrolls once")
			await _push_stick(JOY_AXIS_LEFT_Y, 1.0)
			check((ui._screen as CreditsScreen)._scroll.scroll_vertical == 260, "credits: one stick push scrolls once (%d)" % (ui._screen as CreditsScreen)._scroll.scroll_vertical)
		elif e[1] == "venues":
			await tap(JOY_BUTTON_RIGHT_SHOULDER)
			check((ui._screen as VenueScreen).tier == 2, "RB: tier 2")
			await tap(JOY_BUTTON_LEFT_SHOULDER)
			check((ui._screen as VenueScreen).tier == 1, "LB: tier 1")
			check(await go_to("Garage"), "season: D-pad reaches Garage")
			await tap(JOY_BUTTON_A)
			await tap(JOY_BUTTON_B)
			check(ui.screen_name == "venues", "garage: B goes back to the season")
		await tap(JOY_BUTTON_B)
		check(ui.screen_name == "title", "B goes back to the title")
	# Free roam.
	await go_to("Free roam")
	await tap(JOY_BUTTON_A)
	await tap(JOY_BUTTON_DPAD_RIGHT)
	check(focus_text() == "cutter", "road picker: D-pad right")
	await _push_stick(JOY_AXIS_LEFT_X, 1.0)
	check(focus_text() == "pinehollow", "road picker: one stick push moves one road (%s)" % focus_text())
	await tap(JOY_BUTTON_A)
	await loaded()
	check(m.race != null and m.race.roaming and m._venue == "pinehollow", "A starts free roam on that road")
	await _pad_riding()
	await tap(JOY_BUTTON_START)
	check(get_tree().paused and ui.screen_name == "pause", "Start pauses free roam")
	check(Input.get_joy_vibration_strength(PAD) == Vector2.ZERO, "nothing shakes while paused")
	await go_to("Options")
	await tap(JOY_BUTTON_A)
	await tap(JOY_BUTTON_B)
	check(ui.screen_name == "pause", "options in a pause: B goes back to the pause")
	var swings := [0]
	m.race.combat.swung.connect(func(a: BikeBase, _k: String, _s: int) -> void: swings[0] += 1 if a == m.race.player else 0)
	await tap(JOY_BUTTON_B)
	await frames(10)
	check(not get_tree().paused and ui.screen_name == "hud" and swings[0] == 0, "B goes on riding without a swing (%d)" % swings[0])
	await tap(JOY_BUTTON_START)
	await tap(JOY_BUTTON_START)
	check(not get_tree().paused and ui.screen_name == "hud", "Start again goes on riding")
	Input.joy_connection_changed.emit(PAD, false)
	await frames(2)
	check(get_tree().paused and ui.screen_name == "pause", "controller unplugged: the game pauses")
	await go_to("Start again")
	await tap(JOY_BUTTON_A)
	await loaded()
	check(m.race.roaming and not get_tree().paused, "Start again works")
	await tap(JOY_BUTTON_START)
	await go_to("Leave")
	await tap(JOY_BUTTON_A)
	check(ui.screen_name == "title" and m.race == null, "Leave works")
	# A race to its results.
	await go_to("Start racing")
	await tap(JOY_BUTTON_A)
	await tap(JOY_BUTTON_A)
	await loaded()
	check(m.race != null and not m.race.roaming, "A on a venue starts the race")
	await tap(JOY_BUTTON_START)
	await go_to("Leave the race")
	await tap(JOY_BUTTON_A)
	check(ui.dialog_open(), "leaving a race asks first")
	await tap(JOY_BUTTON_B)
	check(not ui.dialog_open() and ui.screen_name == "pause", "B closes only the question")
	await tap(JOY_BUTTON_B)
	await frames(420)
	m.race.player.s = m.race.track.length - 3.0
	m.race.player.speed = 30.0
	while m.race.phase != "results":
		button(JOY_BUTTON_A, Engine.get_process_frames() % 6 < 3)      # still kicking
		await get_tree().process_frame
	button(JOY_BUTTON_A, false)
	await frames(2)
	button(JOY_BUTTON_A, true)
	await frames(2)
	button(JOY_BUTTON_A, false)
	await frames(2)
	check(ui.screen_name == "results", "a late kick does not skip the results")
	var until := Time.get_ticks_msec() + 600
	while Time.get_ticks_msec() < until:
		await get_tree().process_frame
	check(await go_to("Pick the next race"), "results: D-pad works")
	await tap(JOY_BUTTON_A)
	check(ui.screen_name == "venues", "results: A goes on")


## A real stick sends many reports on its way over and back.
func _push_stick(a: JoyAxis, to: float) -> void:
	for v: float in [0.3, 0.55, 0.7, 0.8, 0.9, 1.0]:
		axis(a, v * to)
		await frames(1)
	for v: float in [0.6, 0.2, 0.0]:
		axis(a, v * to)
		await frames(1)
	await frames(2)


func _pad_options() -> void:
	check(await go_to("Everything"), "options: focus on the first row")
	var row := get_viewport().gui_get_focus_owner() as SettingRow
	var at := row.index
	await tap(JOY_BUTTON_DPAD_LEFT)
	check(row.index == at - 1, "options: D-pad left lowers by one step")
	await _push_stick(JOY_AXIS_LEFT_X, -1.0)
	check(row.index == at - 2, "options: one stick push is one step (moved %d)" % (at - 1 - row.index))
	check(await go_to("Vibration"), "options: Vibration can be reached")
	await tap(JOY_BUTTON_A)
	check(Save.settings["vibration"] == false and not InputSetup.vibration, "vibration off")
	InputSetup.shake(1.0, 1.0, 0.5)
	check(Input.get_joy_vibration_strength(PAD) == Vector2.ZERO, "no shake while it is off")
	await tap(JOY_BUTTON_A)
	check(Save.settings["vibration"] == true, "vibration on")
	check(await go_to("Done"), "options: Done can be reached")
	var cols := ui._screen.body.get_child(0) as Control
	print("     options: %s; columns %s; body %s of %s" % [get_viewport().get_visible_rect().size, cols.get_children().map(func(c: Control) -> float: return c.get_combined_minimum_size().y), ui._screen.body.get_combined_minimum_size(), ui._screen.body.get_global_rect()])


func _pad_riding() -> void:
	var p: PlayerBike = m.race.player
	axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	await frames(180)
	check(p.throttle > 0.95 and p.speed > 15.0, "RT: throttle %.2f, %.0f km/h" % [p.throttle, p.speed * 3.6])
	axis(JOY_AXIS_TRIGGER_RIGHT, 0.6)
	await frames(4)
	check(p.throttle > 0.3 and p.throttle < 0.7, "RT half: throttle %.2f" % p.throttle)
	axis(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	axis(JOY_AXIS_TRIGGER_LEFT, 1.0)
	await frames(10)
	check(p.brake > 0.95 and p.throttle == 0.0, "LT: brake %.2f" % p.brake)
	axis(JOY_AXIS_TRIGGER_LEFT, 0.0)
	for side: float in [-1.0, 1.0]:
		axis(JOY_AXIS_LEFT_X, side * 0.6)
		await frames(20)
		check(p.steer * side > 0.3 and p.steer * side < 0.7, "stick 60%%: steer %.2f" % p.steer)
		axis(JOY_AXIS_LEFT_X, 0.1)
		await frames(20)
	check(absf(p.steer) < 0.01, "resting stick does not steer")
	button(JOY_BUTTON_LEFT_SHOULDER, true)
	await frames(3)
	check(p.look_back, "LB: look back")
	button(JOY_BUTTON_LEFT_SHOULDER, false)
	await frames(3)
	check(not p.look_back, "LB released")
	for e: Array in [[JOY_BUTTON_X, "", "punch"], [JOY_BUTTON_A, "", "kick"], [JOY_BUTTON_B, "pipe", "pipe"]]:
		while not p.is_riding() or p.attack_anim != "":
			await get_tree().process_frame
		p.weapon = e[1]
		await frames(100)
		button(e[0], true)
		await frames(2)
		check(p.attack_anim == e[2], "%s starts (%s)" % [e[2], p.attack_anim])
		button(e[0], false)
		await frames(60)
	# Shaking.
	Input.stop_joy_vibration(PAD)
	p.landed.emit(6.0)
	check(Input.get_joy_vibration_strength(PAD).y > 0.3, "hard landing shakes %s" % Input.get_joy_vibration_strength(PAD))
	Input.stop_joy_vibration(PAD)
	p.landed.emit(0.6)
	check(Input.get_joy_vibration_strength(PAD) == Vector2.ZERO, "small bump does not")
	p.invuln = 0.0
	p.hit(10.0, 1.0, m.race.bikes[0], "punch")
	check(Input.get_joy_vibration_strength(PAD).x > 0.3, "a blow taken shakes %s" % Input.get_joy_vibration_strength(PAD))
	p.crash(Vector3(1, 2, 0), "test")
	check(Input.get_joy_vibration_strength(PAD).y >= 0.75, "a crash shakes more %s" % Input.get_joy_vibration_strength(PAD))
	axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	var waited := 0
	while not p.is_riding() and waited < 1800:
		waited += 1
		await get_tree().process_frame
	check(p.is_riding(), "back on the bike after a fall, %.1f s" % (waited / 60.0))
	axis(JOY_AXIS_TRIGGER_RIGHT, 0.0)


## ---- even movement -------------------------------------------------------------------------

func _even() -> void:
	for on: bool in [false, true]:
		seed(7)
		await m.start_race(opt["venue"], 1)
		var r: Race = m.race
		FramePacing._set_smooth(on)
		seed(7)
		var jerk := {"camera over road": [], "car over road": [], "bike in picture": [], "rider in picture": [], "fallen rider in picture": []}
		var before := {}
		var ticks := Engine.get_physics_frames()
		var fell := false
		Input.action_press("throttle")
		while Engine.get_physics_frames() - ticks < 120 * 25:
			await drawn
			m._ride_by_hand()
			var t := (Engine.get_physics_frames() - ticks) / 120.0
			if not fell and t > 16.0:
				fell = true
				r.player.invuln = 0.0
				r.player.crash(Vector3(1, 2, 0), "test")
			if t < 8.0 or (t > 15.8 and t < 16.4):
				before.clear()
				continue
			var cam := r.camera.global_transform
			var back := cam.affine_inverse()
			var now := {"camera over road": cam.origin}
			var v := r.player.visual
			if not r.player.rider_is_off():
				now["bike in picture"] = back * r.player.global_position
				now["rider in picture"] = back * v.rider_root.global_position
			else:
				now["fallen rider in picture"] = back * v.rider_root.global_position
			for car: Object in r.traffic.vehicles:
				if car.node != null and car.speed > 5.0 and absf(car.s - r.player.s) < 120.0:
					now["car over road"] = car.node.global_position
					now["car"] = car
					break
			for k: String in jerk:
				if not now.has(k):
					before.erase(k)
					continue
				var pos: Vector3 = now[k]
				if k == "car over road" and before.get("car") != now["car"]:
					before.erase(k)
				var h: Array = before.get(k, [])
				h.append(pos)
				if h.size() > 3:
					h.pop_front()
				if h.size() == 3:
					jerk[k].append(((h[2] - h[1]) - (h[1] - h[0])).length() * 1000.0)
				before[k] = h
			before["car"] = now.get("car")
		Input.action_release("throttle")
		print("EVEN smoothing %s, %d km/h:" % ["on " if on else "off", roundi(r.player.speed * 3.6)])
		for k: String in jerk:
			var a: Array = jerk[k]
			a.sort()
			if not a.is_empty():
				print("     %-24s uneven by %6.1f mm typical, %6.1f mm in the worst 5%% (%d frames)" % [k, a[a.size() / 2], a[int(a.size() * 0.95)], a.size()])
		if on:
			r._smooth.before_step()
			var exact := _state(r)
			r._smooth.after_step(r.bikes, r.police.officers, r.traffic.vehicles, r.camera)
			r._smooth.draw(0.37)
			var moved := _state(r) != exact
			r._smooth.before_step()
			check(moved and _state(r) == exact, "after drawing, every value is put back exactly")
			var t0 := Time.get_ticks_usec()
			for i in 200:
				r._smooth.after_step(r.bikes, r.police.officers, r.traffic.vehicles, r.camera)
				r._smooth.draw(0.5)
				r._smooth.before_step()
			print("     cost %.3f ms a frame, %d things" % [(Time.get_ticks_usec() - t0) / 200000.0, r._smooth._things.size()])
		FramePacing._set_smooth(false)


func _state(r: Race) -> Array:
	var out: Array = [r.camera.global_transform, r.camera.fov, r.camera.h_offset, r.camera.v_offset]
	for group: Array in [r.bikes, r.police.officers]:
		for b: BikeBase in group:
			out.append(b.global_transform)
			for k in SmoothMotion.BIKE_AND_RIDER:
				out.append(b.get(k))
	for car: Object in r.traffic.vehicles:
		out.append(car.node.global_transform if car.node != null else null)
	return out


## ---- music ---------------------------------------------------------------------------------

func _music() -> void:
	for v: String in Save.VENUES:
		var t := Time.get_ticks_usec()
		Music.play_race(v)
		var call_ms := (Time.get_ticks_usec() - t) / 1000.0
		var worst := 0.0
		t = Time.get_ticks_usec()
		for i in 400:
			await get_tree().process_frame
			OS.delay_msec(1)
			worst = maxf(worst, (Time.get_ticks_usec() - t) / 1000.0)
			t = Time.get_ticks_usec()
		var p: AudioStreamPlayer = Music._players[Music._active]
		print("MUSIC %-10s call %.2f ms, longest frame after it %.1f ms, plays %s" % [v, call_ms, worst, Music.current.get_file()])
		check(p.playing and p.stream.resource_path == Music.current, "it plays")
	# Quick changes of mind.
	Music.play_menu()
	Music.play_race("cutter")
	Music.stop(0.1)
	Music.play_race("ironside")
	await frames(400)
	check(Music.current.contains("metalmania") and Music._players[Music._active].stream.resource_path == Music.current, "the last wish wins: " + Music.current.get_file())
	Music.stop(0.1)
	await frames(200)
	check(not Music._players[0].playing and not Music._players[1].playing, "stop stops")


## ---- extras: garage flag, kick, first start --------------------------------------------------

func _extras() -> void:
	ui.show_garage()
	await frames(20)
	var flag := ui.find_child("VehicleFlag", true, false) as VehicleFlag
	check(flag != null and flag.is_visible_in_tree(), "garage: the bike carries the flag")
	if flag != null:
		var a := flag._sent_air
		await frames(60)
		check(a.distance_to(flag._sent_air) > 0.2, "garage: the flag moves (%.1f to %.1f m/s)" % [Vector3(a.x, a.y, a.z).length(), Vector3(flag._sent_air.x, flag._sent_air.y, flag._sent_air.z).length()])
		var top := flag.global_transform * Vector3(0, flag.pole_length, 0)
		var cam := flag.get_viewport().get_camera_3d()
		check(cam.is_position_in_frustum(top) and cam.is_position_in_frustum(flag.global_position), "garage: whole pole in the picture")
	ui.show_title()
	var steps: Array = []
	var seen: Array = []
	var count := func(n: int, of: int) -> void:
		steps.append("%d/%d" % [n, of])
		seen.append(_visible_meshes())
	await m.start_race("saltpan", 1)
	var before := _visible_meshes()
	await Fx.prewarm(m.race.camera, count)
	check(steps.size() == Fx.STEPS - 1 and steps[-1] == "12/12", "first start counts its steps: %s" % [steps])
	print("     meshes shown at each step: %s, then %d (before: %d)" % [seen, _visible_meshes(), before])
	check(absi(_visible_meshes() - before) <= before * 0.03, "everything is back in view afterwards")
	var r: Race = m.race
	await frames(400)
	for kind: String in ["punch", "kick without the rocking", "kick"]:
		for player_hit: bool in [false, true]:
			var a: BikeBase = r.bikes[0] if player_hit else r.player
			var v: BikeBase = r.player if player_hit else r.bikes[0]
			for i in 3000:
				if a.is_riding() and v.is_riding():
					break
				await frames(1)
			for car in r.traffic.vehicles:         # an empty road
				if absf(car.s - r.player.s) < 400.0:
					car.s += 1000.0
			for b in r.bikes:
				b.health = 100.0
				b.invuln = 0.0
				if b != a and b != v:
					b.s = r.player.s + 150.0 + 10.0 * r.bikes.find(b)
			var peak := 0.0
			var side := 0.0
			for i in 40:
				v.x = 2.5
				v.lateral_v = 0.0
				v._shove = 0.0
				v.wobble = 0.0
				a.s = v.s
				a.x = v.x - 1.2
				a.speed = 30.0
				v.speed = 30.0
				v.invuln = 0.0
				a.invuln = 0.0
				await frames(1)
			var lean := v.lean
			var x := v.x
			a.attack_anim = ""
			r.combat._swings.clear()
			r.combat._rocked.clear()
			if not r.combat.try_attack(a, kind.left(5).strip_edges(), 1):
				print("     no swing")
			var hits: int = r.combat.stats["hits"]
			while r.combat.stats["hits"] == hits and r.combat._swings.has(a):
				await frames(1)
			lean = v.lean
			x = v.x
			var back := 0.0
			for i in 60:
				if kind.ends_with("rocking"):
					r.combat._rocked.clear()
				a.speed = v.speed
				await frames(1)
				peak = maxf(peak, v.lean - lean)
				back = minf(back, v.lean - lean)
				side = maxf(side, absf(v.x - x))
			print("     %-24s %-14s leans %.0f degrees over, %.0f back, pushed %.2f m, state %d" % [kind, "on the player" if player_hit else "on a rival", rad_to_deg(peak), rad_to_deg(back), side, v.state])


func _visible_meshes() -> int:
	return (m.race as Node).find_children("*", "GeometryInstance3D", true, false).filter(func(n: Node3D) -> bool: return n.is_visible_in_tree()).size()
