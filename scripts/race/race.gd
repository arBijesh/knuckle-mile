class_name Race
extends Node3D
## One race from countdown to result. Owns the order in which every system ticks.

signal finished(result: Dictionary)   ## {place, time, prize, busted, wrecked, bike_health}

const COUNTDOWN := 3.0
const RIVALS := 7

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


func setup(p_venue: String, p_tier: int, race_number: int) -> void:
	venue_id = p_venue
	tier = p_tier
	var first := race_number == 1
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
			r.setup_ai(profile, tier, Save.grudge(profile["name"]), seed_value + i)
			r.use_help = not mine
			r.pace_scale = 0.96 if first and not mine else 1.0
		b.place()
		VehicleFlag.attach(b, "bike")
		b.add_child(Fx.contact_shadow(Vector2(0.55, 1.9)))
		var engine := EngineAudio.new()
		b.add_child(engine)
		engine.setup(b, "", mine)
		bikes.append(b)
	if player is PlayerBike:
		(player as PlayerBike).combat = combat
		(player as PlayerBike).input_enabled = false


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
	crashes.takedown.connect(func(by: BikeBase, victim: BikeBase, _c: String) -> void:
		if by == player:
			_say("You took down %s" % victim.rider_name))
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
	police.busted.connect(func(_p: BikeBase) -> void: _end(true, false))
	player.wrecked.connect(func() -> void: _end(false, true))
	for b in bikes:
		b.crashed.connect(_on_crashed.bind(b))
		if b is Rival and b != player:
			(b as Rival).taunt.connect(func(r: Rival, line: String) -> void: _say("%s: %s" % [r.rider_name, line]))


func _physics_process(dt: float) -> void:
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
			if _end_in >= 0.0:
				_end_in -= dt
				if _end_in < 0.0:
					phase = "results"
					finished.emit(_result)
	camera.step(dt)


func _tick_race(dt: float) -> void:
	for b in bikes:
		if b is Rival:
			(b as Rival).think(dt)
		elif b.is_riding():
			b.set_slipstream(Rival.wake_of(b, bikes))
		b.step(dt)
		if b.s >= track.length and b.is_riding() and not _times.has(b):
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
		"busted": was_busted, "wrecked": was_wrecked, "bike_health": player.bike_health}
	for b in bikes:
		if b is Rival and b != player:
			Save.add_grudge(b.rider_name, (b as Rival).grudge - Save.grudge(b.rider_name))
	_end_in = 3.0
	if clean:
		Sfx.play("finish")
	_say("Busted" if was_busted else "Bike wrecked" if was_wrecked else "Finished", 3.0)


func _on_impact(kind: String, pos: Vector3, normal: Vector3, strength: float) -> void:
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
		Sfx.play("kick", pos, linear_to_db(clampf(strength, 0.15, 1.0)) - 3.0, 0.6)


func _on_hit_landed(a: BikeBase, victim: BikeBase, kind: String, pos: Vector3) -> void:
	_last_hit = [a, victim]
	Sfx.play({"pipe": "metal_hit", "chain": "chain"}.get(kind, kind), pos)
	if randf() < 0.6:
		Sfx.grunt(victim)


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
	if Engine.time_scale < 1.0 and Time.get_ticks_msec() >= _stop_until:
		Engine.time_scale = 1.0


func _exit_tree() -> void:
	Engine.time_scale = 1.0


func _say(text: String, seconds := 2.5) -> void:
	if is_instance_valid(hud):
		hud.message(text, seconds)
