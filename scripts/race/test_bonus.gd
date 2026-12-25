extends Node
## Money for takedowns and close passes, the warning before a blow, and what the results pay.
##   godot --headless --fixed-fps 60 --path . scenes/test_bonus.tscn
## Exits 1 on any failure.

const DT := 1.0 / 60.0

var _bad := 0


func _ready() -> void:
	Save.path = "user://autotest_save.json"
	InputSetup.register()
	await _money()
	await _passes()
	_grabs()
	_ledger()
	print("BONUS failures: %d" % _bad)
	get_tree().quit(1 if _bad > 0 else 0)


func _check(what: String, ok: bool) -> void:
	_bad += 0 if ok else 1
	print("BONUS %s %s" % ["ok " if ok else "BAD", what])


func _new_race(tier: int, roam: bool) -> Race:
	var race := Race.new()
	race.roaming = roam
	add_child(race)
	race.set_physics_process(false)
	race.setup("saltpan", tier, 3)
	race.hud = RaceHud.new()
	add_child(race.hud)
	race.hud.bind(race)
	race.phase = "racing"
	return race


func _drop(race: Race) -> void:
	race.hud.queue_free()
	race.queue_free()
	await get_tree().process_frame


func _money() -> void:
	for tier: int in [1, 3]:
		var race := _new_race(tier, false)
		var them := race.bikes[0]
		race.crashes.takedown.emit(race.player, them, "traffic")
		_check("tier %d into traffic: $%d, line '%s' %s" % [tier, race.bonus, race.hud._message.text, race.hud._money.text], race.bonus == 100 * tier)
		race.hud.message("chatter")
		_check("chatter does not hide the money", race.hud._message.text.contains("into traffic"))
		race.hud.message("Finished", 3.0)
		_check("the finish does", race.hud._message.text == "Finished")
		race.crashes.takedown.emit(race.player, them, "obstacle")
		race.crashes.takedown.emit(race.player, them, "landing")
		race.crashes.takedown.emit(them, race.bikes[1], "traffic")
		_check("three kinds add up to $%d, others' takedowns pay nothing" % race.bonus, race.bonus == 210 * tier)
		if not race.police.officers.is_empty():
			race.crashes.takedown.emit(race.player, race.police.officers[0], "traffic")
			_check("police pay nothing", race.bonus == 210 * tier and race.takedowns == 3)
		for i in 9:
			race.crashes.takedown.emit(race.player, them, "traffic")
		_check("never above the cap: $%d" % race.bonus, race.bonus == Save.bonus_cap(tier))
		race.call("_end", false, false)
		race.crashes.takedown.emit(race.player, them, "traffic")
		_check("result %s" % race._result, race._result["bonus"] == Save.bonus_cap(tier) and race._result["takedowns"] == 12)
		await _drop(race)
	var free := _new_race(3, true)
	free.crashes.takedown.emit(free.player, free.bikes[0], "traffic")
	_check("free roam pays nothing, line '%s'" % free.hud._message.text, free.bonus == 0 and not free.hud._money.visible)
	await _drop(free)


## One vehicle past the player at a set side gap. Everything else is moved out of the way.
func _passes() -> void:
	for c: Array in [[0.3, 1, 38.0, 15], [0.3, -1, 38.0, 30], [1.2, 1, 38.0, 0], [0.3, 1, 26.0, 0], [0.0, 1, 38.0, 0], [0.3, -1, 38.0, -1]]:
		var race := _new_race(1, c[3] < 0)
		var p := race.player
		var v: Traffic.Vehicle = race.traffic.vehicles.filter(func(o: Traffic.Vehicle) -> bool: return o.across == 0)[0]
		race.traffic.vehicles = [v]
		race.traffic.bikes = [p]
		p.s = 700.0
		p.x = 0.0
		v.dir = c[1]
		v.speed = 16.0
		v.s = p.s + 25.0
		for i in 120:
			race._clock += DT
			p.x = 0.0
			p.speed = c[2]
			p.s += p.speed * DT
			v.s += v.dir * 16.0 * DT
			v.x = v.half_wid + CrashSystem.BIKE_HALF_WID + float(c[0])
			race.traffic._rebin()
			race._tick_close_pass()
		var want: int = maxi(0, c[3])
		_check("gap %.1f m, %s, %.0f m/s: $%d, %d counted, line '%s'" % [c[0], "oncoming" if c[1] < 0 else "same way", c[2], race.bonus, race.passes,
			race.hud._message.text], race.bonus == want and (c[3] >= 0 or race.hud._message.text.begins_with("Close pass")))
		await _drop(race)


## A rival swings a pipe at a player who answers with a punch after a set time.
func _grabs() -> void:
	for wait: float in [0.15, 0.20, 0.25, 0.30, 0.35, 0.40, 0.45, 0.50, 0.55]:
		var world := Node3D.new()
		add_child(world)
		var road := RoadTrack.new()
		var me := BikeBase.new()
		var him := BikeBase.new()
		var bikes: Array[BikeBase] = [me, him]
		for b in bikes:
			b.make_visual = false
			world.add_child(b)
		me.is_player = true
		him.x = 1.25
		him.weapon = "pipe"
		var combat := Combat.new()
		world.add_child(combat)
		combat.setup(bikes, null)
		var warned: Array = []
		var hit: Array[float] = [-1.0]
		var t := 0.0
		combat.threat.connect(func(a: BikeBase, k: String, w: float, _x: float) -> void: warned.append([a == him, k, w, combat.can_grab(me, a)]))
		combat.landed.connect(func(_a: BikeBase, v: BikeBase, _k: String, _p: Vector3) -> void:
			if v == me:
				hit[0] = 1.0)
		combat.try_attack(him, "pipe", -1)
		while t < 1.0:
			t += 1.0 / 120.0
			if t >= wait and t - 1.0 / 120.0 < wait:
				combat.try_attack(me, "punch", 0)
			for b in bikes:
				b.state = BikeBase.State.RIDING
			combat.tick(1.0 / 120.0)
		print("BONUS     punch after %.2f s: weapon %s, blow %s, warned %s" % [wait, "taken" if me.weapon == "pipe" else "not taken",
			"taken on the body" if hit[0] > 0.0 else "avoided", warned])
		if wait <= 0.30:
			_check("a normal reaction takes the weapon unhurt", me.weapon == "pipe" and hit[0] < 0.0 and warned.size() == 1 and warned[0][3])
		road.free()
		world.free()


func _ledger() -> void:
	var base := {"place": 2, "time": 100.0, "busted": false, "wrecked": false, "bike_health": 60.0}
	Save.new_game()
	var plain := Save.settle_race("saltpan", 1, base)
	Save.new_game()
	var more := base.duplicate()
	more.merge({"bonus": 215, "takedowns": 2, "passes": 1})
	var paid := Save.settle_race("saltpan", 1, more)
	_check("bonus reaches the cash: %d and %d" % [plain["net"], paid["net"]], paid["net"] - plain["net"] == 215)
	_check("repairs unchanged", paid["repairs"] == plain["repairs"])
	Save.new_game()
	Save.cash = 0
	more["bonus"] = 9999
	_check("capped again when paid out", Save.settle_race("saltpan", 1, more)["bonus"] == 250)
	Save.new_game()
	more["busted"] = true
	_check("nothing when busted", Save.settle_race("saltpan", 1, more)["bonus"] == 0)
	Save.new_game()
	Save.cash = 777
	Save._commit()
	var text := FileAccess.get_file_as_string(Save.path)
	Save.load_game()
	_check("save file has nothing new in it and loads", Save.cash == 777 and not text.contains("bonus"))
	Save.new_game()
