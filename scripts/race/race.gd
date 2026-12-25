class_name Race
extends Node3D
## One race from countdown to result. Owns the order in which every system ticks.

signal finished(result: Dictionary)   ## {place, time, prize, busted, wrecked, bike_health}

const COUNTDOWN := 3.0
const RIVALS := 7
const ROAM_START := 70.0        ## just past the start gantry
const TAKEDOWN_PAY := {"traffic": 100, "obstacle": 70}   ## times the tier; any other fall 40
const PASS_PAY := 15            ## times the tier, double for an oncoming vehicle
const PASS_GAP := 0.75          ## metres of air between handlebar and vehicle
const PASS_CLOSING := 15.0      ## m/s
const ROAM_TURN := 250.0        ## metres before the end of the course where a lap ends

var bikes: Array[BikeBase] = []
var player: BikeBase
var track: RoadTrack
var time := 0.0
var phase := "countdown"
var countdown := COUNTDOWN
var police_gap := INF
var bust_progress := 0.0
var venue_id := ""
var tier := 1
var camera: ChaseCamera
var traffic: Traffic
var combat: Combat
var crashes: CrashSystem
var police: Police
var hud: RaceHud
var bonus := 0                       ## dollars for takedowns and close passes, up to Save.bonus_cap()
var takedowns := 0
var passes := 0
var roaming := false                 ## free roam: no countdown, places, finish or result. Set before setup()
var autopilot := false               ## a rival brain rides the player's bike, for tests

var _times: Dictionary = {}
var _ranks: Dictionary = {}          ## finishing order, so equal times never swap places
var _clock := 0.0                    ## keeps running after the player finishes, for the riders behind
var _last_hit: Array[BikeBase] = []
var _end_in := -1.0
var _result: Dictionary = {}
var _beep := 4
var _stop_until := 0
var _sirens: Dictionary = {}
var _fade: ColorRect
var _fade_to := 0.0
var _after_fade := ""                ## "lap" or "ride": what happens once the picture is black
var _smooth := SmoothMotion.new()
var _beside: Dictionary = {}         ## vehicle -> metres ahead at the last step
var _passed: Dictionary = {}         ## vehicle -> _clock when it last counted as a close pass
var _pass_due: Array[Dictionary] = []   ## close passes that count if he is still riding a moment later
var _streak := 0                     ## close passes in a row, for free roam
var _streak_at := -99.0
var _wait := -1.0                    ## seconds until a busted or wrecked rider gets a fresh bike


func setup(p_venue: String, p_tier: int, race_number: int) -> void:
	venue_id = p_venue
	tier = p_tier
	var first := race_number == 1 and not roaming
	var seed_value := randi()
	track = RoadTrack.new()
	add_child(track)
	track.build(Venues.get_venue(venue_id), Venues.length_for_tier(tier - 1), Venues.seed_for(venue_id, tier - 1))
	Fx.attach(self)
	traffic = Traffic.new()
	combat = Combat.new()
	crashes = CrashSystem.new()
	police = Police.new()
	for n: Node in [traffic, combat, crashes, police]:
		add_child(n)
	_line_up(seed_value, first)
	if roaming:
		phase = "racing"
		countdown = 0.0
		_open_road()
	traffic.night = Graphics.is_night(track.venue)
	traffic.wetness = Graphics.wetness_for(track.venue)
	traffic.setup(track, bikes, tier, seed_value, 3.0 if first else -1.0)
	traffic.focus = player
	Sfx.watch_traffic(traffic, player)
	combat.setup(bikes, track, first)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	combat.scatter_pickups(track.length, rng)
	crashes.setup(track, bikes, traffic, combat)
	police.setup(track, bikes, player, traffic, combat, crashes, tier, race_number, seed_value)
	for o in police.officers:
		var engine := EngineAudio.new()
		o.add_child(engine)
		engine.setup(o, "", false)
		o.add_child(Fx.contact_shadow(Vector2(0.6, 2.0)))
	# Cars stand on the road from the first frame, and are built behind the loading screen.
	if traffic.has_method("show_now"):
		traffic.call("show_now")
	for b in bikes:
		if b is Rival:
			(b as Rival).set_world(bikes, traffic, combat, player)
	camera = ChaseCamera.new()
	camera.auto_step = false
	add_child(camera)
	camera.follow(player)
	camera.make_current()
	_connect_all()
	if roaming:
		_make_fade()
		_spread_riders()


func _line_up(seed_value: int, first: bool) -> void:
	for i in RIVALS + 1:
		var mine := i == RIVALS
		var b: BikeBase
		if mine and not autopilot:
			b = PlayerBike.new()
		else:
			b = Rival.new()
		if mine:
			b.is_player = true
			player = b
		add_child(b)
		var profile: Dictionary = {"name": "You", "pace": 0.94, "aggression": 0.5, "skill": 0.62, "likes": "punch"} if mine else Rival.ROSTER[i]
		var stats: Dictionary = Save.bike() if mine else Rival.bike_for(i, tier)
		# Two by two in the right-hand lanes, the player at the back.
		b.setup(track, stats, profile["name"], RoadTrack.START_LINE_S - 4.0 - floorf(i / 2.0) * 6.0, 1.6 if i % 2 == 0 else 4.4)
		if b is Rival:
			var r := b as Rival
			r.set("difficulty", Save.settings["difficulty"])
			r.setup_ai(profile, tier, 0.0 if roaming else Save.grudge(profile["name"]), seed_value + i)
			r.use_help = not mine and not roaming
			r.pace_scale = 0.96 if first and not mine else 1.0
		b.place()
		b.add_child(Fx.contact_shadow(Vector2(0.55, 1.9)))
		var engine := EngineAudio.new()
		b.add_child(engine)
		engine.setup(b, "", mine)
		bikes.append(b)
	if player is PlayerBike:
		(player as PlayerBike).combat = combat
		(player as PlayerBike).input_enabled = roaming


func _connect_all() -> void:
	for source: Object in [combat, crashes, traffic]:
		source.connect("impact", _on_impact)
	combat.landed.connect(_on_hit_landed)
	combat.swung.connect(func(a: BikeBase, _k: String, _s: int) -> void: Sfx.play("whoosh", a.global_position, -4.0))
	combat.weapon_stolen.connect(func(thief: BikeBase, from: BikeBase, w: String) -> void:
		_last_hit = [thief, from]
		if thief == player:
			_say("You took the %s from %s" % [w, from.rider_name])
		elif from == player:
			_say("%s took your %s" % [thief.rider_name, w]))
	combat.weapon_picked.connect(func(b: BikeBase, w: String) -> void:
		if b == player:
			_say("Picked up a %s" % w))
	crashes.takedown.connect(func(by: BikeBase, victim: BikeBase, cause: String) -> void:
		if by == player:
			_on_takedown(victim, cause))
	combat.threat.connect(func(a: BikeBase, _k: String, windup: float, active: float) -> void:
		if is_instance_valid(hud):
			hud.show_threat(-1 if a.x < player.x else 1, a, windup, windup + active, combat.can_grab(player, a))
		InputSetup.shake(0.25, 0.0, 0.10))
	combat.hit_stop.connect(func(seconds: float, _at: Variant = null) -> void:
		if player in _last_hit:
			_on_hit_stop(seconds))
	crashes.hit_stop.connect(func(seconds: float, _at: Variant = null) -> void: _on_hit_stop(seconds))
	for source: Object in [combat, crashes]:
		source.connect("shake", _on_shake)
	traffic.horn.connect(func(v: Variant, pos: Vector3) -> void:
		Sfx.play("truck_horn" if v != null and v.mass_kg > 6000.0 else "car_horn", pos))
	traffic.braking_hard.connect(func(_v: Variant, pos: Vector3) -> void: Sfx.play("skid", pos, -6.0))
	police.siren.connect(_on_siren)
	police.busted.connect(func(_p: BikeBase) -> void:
		if roaming:
			_fresh_bike_soon("Busted. They let you off with a warning")
		else:
			_end(true, false))
	player.wrecked.connect(func() -> void:
		if roaming:
			_fresh_bike_soon("Bike wrecked. A repaired one is on its way")
		else:
			_end(false, true))
	if player is PlayerBike:
		_connect_shakes()
	for b in bikes:
		b.crashed.connect(_on_crashed.bind(b))
		if b is Rival and b != player:
			(b as Rival).taunt.connect(func(r: Rival, line: String) -> void: _say("%s: %s" % [r.rider_name, line]))


func _physics_process(dt: float) -> void:
	_smooth.before_step()
	match phase:
		"countdown":
			countdown -= dt
			var left := ceili(countdown)
			if left < _beep and left > 0:
				_beep = left
				Sfx.play("countdown")
			if countdown <= 0.0:
				phase = "racing"
				Sfx.play("go")
				if player is PlayerBike:
					(player as PlayerBike).input_enabled = true
			for b in bikes:
				b.step(dt)
		"racing", "ending":
			if phase == "racing":
				time += dt
			_clock += dt
			_tick_race(dt)
			if roaming:
				_tick_roam(dt)
			if _end_in >= 0.0:
				_end_in -= dt
				if _end_in < 0.0:
					phase = "results"
					finished.emit(_result)
	camera.step(dt)
	if FramePacing.smooth:
		_smooth.after_step(bikes, police.officers, traffic.vehicles, camera)
	else:
		_smooth.clear()


func _tick_race(dt: float) -> void:
	for b in bikes:
		if b is Rival:
			(b as Rival).think(dt)
		elif b.is_riding():
			b.set_slipstream(Rival.wake_of(b, bikes))
		b.step(dt)
		if not roaming and b.s >= track.length and b.is_riding() and not _times.has(b):
			_times[b] = _clock
			_ranks[b] = _ranks.size()
			b.set("finish_time", _clock)
			b.finish()
			if b == player:
				_end(false, false)
	police.tick(dt)
	traffic.tick(dt)
	crashes.tick(dt)
	combat.tick(dt)
	_tick_close_pass()
	bust_progress = police.bust_progress
	police_gap = INF
	for o in police.officers:
		if o.duty == Police.Officer.Duty.CHASING and absf(o.s - player.s) < absf(police_gap):
			police_gap = o.s - player.s
	_tyre_marks()


func _tyre_marks() -> void:
	for i in bikes.size():
		var b := bikes[i]
		if b.slip > 0.45 and b.state == BikeBase.State.RIDING:
			var frame := track.sample(b.s)
			var pos := frame.origin + frame.basis.x * b.x + frame.basis.y * 0.01
			Fx.skid(i, pos, frame.basis.y, 0.13, b.slip, b.off_road > 0.5)
			if randf() < 0.12:
				Fx.spawn(&"dirt" if b.off_road > 0.5 else &"smoke", pos, frame.basis.y, b.slip * 0.5)
		else:
			Fx.skid_end(i)


func place_of(b: BikeBase) -> int:
	var place := 1
	for other in bikes:
		if other != b and _ahead(other, b):
			place += 1
	return place


func _ahead(a: BikeBase, b: BikeBase) -> bool:
	if _ranks.has(a) or _ranks.has(b):
		return int(_ranks.get(a, 999)) < int(_ranks.get(b, 999))
	return a.s > b.s


func _end(was_busted: bool, was_wrecked: bool) -> void:
	if phase != "racing":
		return
	phase = "ending"
	var place := place_of(player)
	var clean := not was_busted and not was_wrecked
	_result = {"place": place, "time": time, "prize": Save.prize_for(tier, place) if clean else 0,
		"busted": was_busted, "wrecked": was_wrecked, "bike_health": player.bike_health,
		"bonus": bonus if clean else 0, "takedowns": takedowns, "passes": passes}
	for b in bikes:
		if b is Rival and b != player:
			Save.add_grudge(b.rider_name, (b as Rival).grudge - Save.grudge(b.rider_name))
	_end_in = 3.0
	if clean:
		Sfx.play("finish")
	_say("Busted" if was_busted else "Bike wrecked" if was_wrecked else "Finished", 3.0)


func _on_impact(kind: String, pos: Vector3, normal: Vector3, strength: float) -> void:
	if kind == "hit":                    # drawn and heard in _on_hit_landed, which knows who was hit
		return
	Fx.spawn(StringName(kind), pos, normal, strength)
	if kind == "crash":
		Sfx.play("crash", pos, linear_to_db(clampf(strength, 0.3, 1.0)))
	elif kind == "debris":
		Sfx.play("metal_debris", pos, -4.0)
	elif kind == "scrape":
		Sfx.play("slide", pos, linear_to_db(clampf(strength, 0.1, 1.0)) - 6.0)
	elif kind == "bump":
		Sfx.play("metal_hit", pos, linear_to_db(clampf(strength, 0.1, 1.0)) - 6.0, 0.8)
	elif kind == "landing":
		Sfx.land(pos, sqrt(strength))        # an everyday landing falls at 2 to 5 m/s, a fifth of the hardest


func _on_hit_landed(a: BikeBase, victim: BikeBase, kind: String, pos: Vector3) -> void:
	_last_hit = [a, victim]
	var mine := a == player or victim == player
	Sfx.blow(kind, pos, mine)
	# Carried along at road speed, or it would be left behind before anyone could see it.
	var along := -track.sample(victim.s).basis.z * victim.speed
	Fx.spawn(&"kick" if kind == "kick" else &"blow", pos, (victim.global_position - a.global_position).normalized(), 1.0 if mine else 0.5, along)
	if randf() < 0.6:
		Sfx.grunt(victim)


## What the player feels in the hands: a tap for a blow he lands, more for one he takes, most for a fall.
func _connect_shakes() -> void:
	combat.landed.connect(func(a: BikeBase, _v: BikeBase, _k: String, _p: Vector3) -> void:
		if a == player:
			InputSetup.shake(0.35, 0.2, 0.10))
	player.was_hit.connect(func(_f: BikeBase, _k: String, damage: float) -> void:
		InputSetup.shake(0.4, clampf(0.3 + damage * 0.015, 0.3, 0.6), 0.18))
	player.crashed.connect(func(_c: String) -> void: InputSetup.shake(0.6, 0.8, 0.45))
	player.landed.connect(func(impact: float) -> void:
		if impact > 1.5:
			var hard := clampf(impact / 9.0, 0.0, 1.0)
			InputSetup.shake(0.15 + 0.25 * hard, 0.15 + 0.5 * hard, 0.08 + 0.14 * hard))
	crashes.impact.connect(func(kind: String, pos: Vector3, _n: Vector3, strength: float) -> void:
		if kind == "bump" and pos.distance_to(player.global_position) < 3.0:
			InputSetup.shake(0.3, 0.2 + 0.3 * clampf(strength, 0.0, 1.0), 0.12))


func _on_crashed(_cause: String, b: BikeBase) -> void:
	Sfx.play("body_fall", b.global_position)
	Sfx.play("slide", b.global_position, -4.0)


func _on_siren(officer: Node3D, on: bool) -> void:
	if on and not _sirens.has(officer):
		_sirens[officer] = Sfx.attach_siren(officer)
		_say("Police")
	elif not on and _sirens.has(officer):
		if is_instance_valid(_sirens[officer]):
			_sirens[officer].release()
		_sirens.erase(officer)


func _on_shake(strength: float, pos: Vector3) -> void:
	var near := 1.0 - clampf(pos.distance_to(player.global_position) / 25.0, 0.0, 1.0)
	camera.add_shake(strength * near)


## A few hundredths of a second of slow motion, only for hits the player gives or takes.
func _on_hit_stop(seconds: float) -> void:
	_stop_until = maxi(_stop_until, Time.get_ticks_msec() + int(seconds * 1000.0))
	Engine.time_scale = 0.15


func _process(_delta: float) -> void:
	if FramePacing.smooth and phase != "results":
		_smooth.draw(Engine.get_physics_interpolation_fraction())
	if Engine.time_scale < 1.0 and Time.get_ticks_msec() >= _stop_until:
		Engine.time_scale = 1.0


func _exit_tree() -> void:
	InputSetup.still()
	Engine.time_scale = 1.0


func _say(text: String, seconds := 2.5, money := 0) -> void:
	if is_instance_valid(hud):
		hud.message(text, seconds, money)


# --- Money on the road -------------------------------------------------------------------------

## Adds to the bonus as far as the race allows and returns what was really paid. Free roam never pays.
func _earn(dollars: int) -> int:
	if roaming or phase != "racing":
		return 0
	var paid := mini(dollars * tier, Save.bonus_cap(tier) - bonus)
	bonus += paid
	return paid


func _full(paid: int) -> String:
	return ", bonus full" if paid > 0 and bonus >= Save.bonus_cap(tier) else ""


func _on_takedown(victim: BikeBase, cause: String) -> void:
	if victim is Police.Officer:
		_say("You took down %s" % victim.rider_name)
		return
	takedowns += 1 if phase == "racing" else 0
	var paid := _earn(TAKEDOWN_PAY.get(cause, 40))
	_say({"traffic": "%s into traffic", "obstacle": "%s off the road"}.get(cause, "You took down %s") % victim.rider_name + _full(paid), 2.5, paid)
	if paid > 0:
		Sfx.play("ui_cash")


## A vehicle slips by with hardly any air between. It counts only if he is still riding, unscratched, 0.4 s later.
func _tick_close_pass() -> void:
	var up := player.state == BikeBase.State.RIDING and not player.protected
	var seen: Dictionary = {}
	for v: Traffic.Vehicle in traffic.between(player.s - 12.0, player.s + 12.0):
		if v.across != 0:
			continue
		var ds := v.s - player.s
		seen[v] = ds
		var air := absf(v.x - player.x) - v.half_wid - CrashSystem.BIKE_HALF_WID
		if up and _beside.has(v) and (ds > 0.0) != (float(_beside[v]) > 0.0) and absf(ds) < 6.0 and air > 0.02 and air < PASS_GAP \
				and absf(player.speed - v.vel()) > PASS_CLOSING and _clock - float(_passed.get(v, -99.0)) > 3.0:
			_passed[v] = _clock
			_pass_due.append({"at": _clock + 0.4, "oncoming": v.dir < 0, "bike": player.bike_health})
			camera.add_shake(0.35)
			InputSetup.shake(0.3, 0.15, 0.10)
	_beside = seen
	while not _pass_due.is_empty() and (not player.is_riding() or float(_pass_due[0]["at"]) <= _clock):
		var p: Dictionary = _pass_due.pop_front()
		if not player.is_riding() or player.bike_health < float(p["bike"]):
			_streak = 0
			continue
		passes += 1 if phase == "racing" else 0
		_streak = _streak + 1 if _clock - _streak_at < 15.0 else 1
		_streak_at = _clock
		var paid := _earn(PASS_PAY * (2 if p["oncoming"] else 1))
		var text := "Close pass, oncoming" if p["oncoming"] else "Close pass"
		if roaming:
			_say(text + (", %d in a row" % _streak if _streak > 1 else ""), 1.6)
		elif paid > 0:
			_say(text + _full(paid), 1.6, paid)
			Sfx.play("ui_prize", Vector3.INF, -8.0)


# --- Free roam ---------------------------------------------------------------------------------

## No finish line or finish sign on the road.
func _open_road() -> void:
	player.s = ROAM_START
	player.place()
	for l: Label3D in track.find_children("*", "Label3D", true, false):
		if l.text == "FINISH" and l.get_parent() is MeshInstance3D:
			(l.get_parent() as MeshInstance3D).visible = false
	var road: Variant = track.get("_road_mat")
	if road is ShaderMaterial:
		(road as ShaderMaterial).set_shader_parameter("finish_s", -100000.0)


func _make_fade() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 5                  # over the road, under the display
	_fade = ColorRect.new()
	_fade.color = Color(0.0, 0.0, 0.0, 0.0)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(_fade)
	add_child(layer)


func _fresh_bike_soon(text: String) -> void:
	if _wait < 0.0 and _after_fade == "":
		_wait = 3.0
		_say(text, 3.5)


func _tick_roam(dt: float) -> void:
	if _wait >= 0.0:
		_wait -= dt
		if _wait < 0.0:
			_after_fade = "ride"
	elif _after_fade == "" and player.s >= track.length - ROAM_TURN and player.is_riding():
		_after_fade = "lap"
	_fade_to = 1.0 if _after_fade != "" else 0.0
	_fade.color.a = move_toward(_fade.color.a, _fade_to, dt / 0.4)
	if _after_fade != "" and _fade.color.a >= 1.0:
		var lap := _after_fade == "lap"
		_after_fade = ""
		_reset_road(lap)
	for b in bikes:
		if b != player:
			_keep_company(b)


## Behind a black picture: player, riders, traffic, police and camera all start clean together.
func _reset_road(lap: bool) -> void:
	var v := player.speed if lap else 12.0
	var at := ROAM_START if lap or player.s > track.length - ROAM_TURN - 200.0 else player.s
	var bike_left := player.bike_health if lap and player.bike_health > 0.0 else 100.0
	var health_left := player.health if lap else 100.0
	_put(player, at, clampf(player.x, 1.0, 4.5) if lap else 2.5, v)
	player.bike_health = bike_left
	player.health = health_left
	player.invuln = 2.5
	police.start_over()
	traffic.spread_around(at)
	LooseParts.clear_all()
	if lap:
		while not combat.pickups.is_empty():
			combat._remove_pickup(0)
		var rng := RandomNumberGenerator.new()
		rng.randomize()
		combat.scatter_pickups(track.length, rng)
		_say("A new lap of the same road", 3.0)
	_spread_riders()
	for i in bikes.size():
		Fx.skid_end(i)
	camera.snap()


## Puts a bike upright on the road, repaired, whatever state it was in.
func _put(b: BikeBase, s: float, x: float, speed: float) -> void:
	combat._end_swing(b)
	b.s = s
	b.x = x
	b.speed = speed
	b.health = 100.0
	b.bike_health = 100.0
	b.invuln = 1.5
	for key: String in ["h", "vh", "lateral_v", "lean", "wobble", "slip", "pitch", "bike_spin", "down_time", "_shove", "_vy", "_idle", "_still", "rider_speed", "rider_h"]:
		b.set(key, 0.0)
	b.pushing = false
	b.set("_ended_off", false)
	b.call("_set_state", BikeBase.State.RIDING)
	b.place()
	if b.visual != null:
		b.visual.set("_fresh", true)


func _spread_riders() -> void:
	var spots: Array[float] = [45.0, 130.0, 260.0, 420.0, 640.0, -90.0, -220.0]
	for i in RIVALS:
		var b := bikes[i]
		var at := clampf(player.s + spots[i], -300.0, track.length + 300.0)
		_put(b, at, 1.6 if i % 2 == 0 else 4.4, 25.0)


## Riders wait up ahead and catch up from behind. One left far off comes back where nobody sees it.
func _keep_company(b: BikeBase) -> void:
	var gap := b.s - player.s
	var r := b as Rival
	r.pace_scale = 0.55 if gap > 110.0 else (0.95 if gap < -40.0 else 0.8)
	var gone := b.state == BikeBase.State.FINISHED or b.state == BikeBase.State.BUSTED
	if gap > -480.0 and gap < 1300.0 and not (gone and absf(gap) > 480.0):
		return
	var ahead := gap < 0.0 and player.speed > 15.0
	var to := player.s + (randf_range(950.0, 1150.0) if ahead else randf_range(-440.0, -340.0))
	if to < -300.0 or to > track.length + 300.0 or not traffic.between(to - 30.0, to + 40.0).is_empty():
		return
	for o in bikes:
		if o != b and absf(o.s - to) < 60.0:
			return
	_put(b, to, 2.5, 25.0)
