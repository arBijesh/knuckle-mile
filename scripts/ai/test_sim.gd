extends Node
## Headless race simulation with an autopilot player.
##   godot --headless --path . res://scenes/test_sim.tscn -- seeds=5 tier=1 race=3 venue=all stub=0

const DT := 1.0 / 120.0

## Used only until the real RoadTrack exists, or with stub=1.
class StubTrack extends Node3D:
	var length: float = 5000.0
	var _k: PackedFloat32Array = []
	var _g: PackedFloat32Array = []
	var _t: Array[Transform3D] = []
	var _posts: Array[Dictionary] = []
	func make(length_m: float, seed_value: int) -> void:
		length = length_m
		var r := RandomNumberGenerator.new()
		r.seed = seed_value
		var p1: float = r.randf() * TAU
		var p2: float = r.randf() * TAU
		var yaw: float = 0.0
		var pos := Vector3.ZERO
		for i: int in int(length / 5.0) + 60:
			var at: float = i * 5.0
			var bend: float = sin(at / 170.0 + p1) * sin(at / 410.0 + p2)
			_k.append(signf(bend) * pow(absf(bend), 2.0) * 0.012)
			_g.append(0.06 * sin(at / 95.0 + p2) * sin(at / 300.0))
			yaw -= _k[i] * 5.0
			var fwd: Vector3 = Vector3(-sin(yaw), _g[i], -cos(yaw)).normalized()
			_t.append(Transform3D(Basis.looking_at(fwd), pos))
			pos += fwd * 5.0
		var s: float = 60.0
		while s < length:
			for side: int in [-1, 1]:
				_posts.append({"s": s, "x": side * 7.4, "radius": 0.08, "kind": "post", "breakable": true})
			if r.randf() < 0.5:
				_posts.append({"s": s + 7.0, "x": (8.6 if r.randf() < 0.5 else -8.6), "radius": 0.35, "kind": "pole", "breakable": false})
			s += 16.0
	func _at(a: PackedFloat32Array, s: float) -> float:
		var f: float = clampf(s / 5.0, 0.0, a.size() - 1.01)
		return lerpf(a[int(f)], a[int(f) + 1], f - int(f))
	func sample(s: float) -> Transform3D:
		var f: float = clampf(s / 5.0, 0.0, _t.size() - 1.01)
		return _t[int(f)].interpolate_with(_t[int(f) + 1], f - int(f))
	func curvature(s: float) -> float:
		return _at(_k, s)
	func grade(s: float) -> float:
		return _at(_g, s)
	func half_width(_s: float) -> float:
		return 6.0
	func shoulder(_s: float) -> float:
		return 3.0
	func obstacles_near(s: float, r: float) -> Array[Dictionary]:
		var out: Array[Dictionary] = []
		var from: int = maxi(0, int((s - r - 60.0) / 16.0) * 2)
		for i: int in range(from, _posts.size()):
			if _posts[i]["s"] > s + r + 8.0:
				break
			if absf(_posts[i]["s"] - s) <= r:
				out.append(_posts[i])
		return out

var args: Dictionary = {"seeds": "5", "tier": "1", "race": "3", "venue": "all", "stub": "0", "ppace": "0.94",
		"pskill": "0.62", "visual": "0", "length": "0", "log": "0", "diff": "normal"}

var _roads: Dictionary = {}


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.contains("="):
			args[a.get_slice("=", 0)] = a.get_slice("=", 1)
	if args.has("blows"):       # blows=kick: how often the player's kicks land with the throttle held
		_blows(args["blows"])
		get_tree().quit()
		return
	var rows: Array[Dictionary] = []
	for i: int in int(args["seeds"]):
		for v: Dictionary in _venues():
			rows.append(_race(v, 1000 + i * 37))
	_summary(rows)
	get_tree().quit()


## The player presses once at a rider who is passing or being passed, throttle held all the time.
func _blows(kind: String) -> void:
	InputSetup.register()
	Input.action_press("throttle")
	var sfx: Node = get_node("/root/Sfx")
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var road := StubTrack.new()
	road.make(5000.0, 3)
	add_child(road)
	var heard: Array[int] = [0]
	var got: Array[int] = [0]
	var moved: float = 0.0
	for n: int in 400:
		var world := Node3D.new()
		add_child(world)
		var me := PlayerBike.new()
		var other := BikeBase.new()
		var bikes: Array[BikeBase] = [me, other]
		for b: BikeBase in bikes:
			b.make_visual = false
			world.add_child(b)
			b.setup(road, Bikes.by_id("ditchdog"), "a", 400.0, 0.0)
		var combat := Combat.new()
		world.add_child(combat)
		combat.setup(bikes, road)
		me.speed = rng.randf_range(25.0, 42.0)
		other.speed = me.speed + rng.randf_range(-5.0, 5.0)
		other.s = me.s + rng.randf_range(-2.4, 2.4)
		other.x = (1.0 if rng.randf() < 0.5 else -1.0) * rng.randf_range(0.9, 2.3)
		other.throttle = 0.8
		var x0: float = other.x
		var before: int = got[0]
		combat.landed.connect(func(_a: BikeBase, _v: BikeBase, k: String, pos: Vector3) -> void:
			got[0] += 1
			(sfx.get("_last_start") as Dictionary).clear()
			sfx.call("blow", k, pos, true)
			heard[0] += 0 if (sfx.get("_last_start") as Dictionary).is_empty() else 1)
		combat.try_attack(me, kind, 0)
		for i: int in 108:
			me.step(DT)
			other.step(DT)
			combat.tick(DT)
		if got[0] > before:
			moved += absf(other.x - x0)
		remove_child(world)
		world.free()
	print("BLOWS %s: %d of 400 landed, sound started for %d, victim moved %.2f m on average" % [kind, got[0], heard[0], moved / maxf(1.0, got[0])])


func _venues() -> Array:
	var path: String = "res://scripts/data/venues.gd"
	var stub: Array = [{"id": "stub"}]
	if args["stub"] == "1" or not ResourceLoader.exists(path) or not ResourceLoader.exists("res://scripts/road/road_track.gd"):
		return stub
	var list: Array = (load(path) as GDScript).call("all")
	if args["venue"] != "all":
		list = list.filter(func(v: Dictionary) -> bool: return v["id"] == args["venue"])
	return list


func _track(venue: Dictionary, length_m: float, seed_value: int) -> Node3D:
	if venue["id"] == "stub":
		var t := StubTrack.new()
		t.make(length_m, seed_value)
		add_child(t)
		return t
	# A venue is always the same road, so it is built once and shared by every seed.
	if not _roads.has(venue["id"]):
		var real: Node3D = (load("res://scripts/road/road_track.gd") as GDScript).new()
		add_child(real)
		real.build(venue, length_m, Venues.seed_for(venue["id"], int(args["tier"]) - 1))
		_roads[venue["id"]] = real
	return _roads[venue["id"]]


func _race(venue: Dictionary, seed_value: int) -> Dictionary:
	var tier: int = int(args["tier"])
	var race_no: int = int(args["race"])
	var length_m: float = float(args["length"]) if float(args["length"]) > 0.0 else [5000.0, 7000.0, 9000.0][tier - 1]
	var visuals: bool = args["visual"] == "1"
	var world := Node3D.new()
	add_child(world)
	var track: Node3D = _track(venue, length_m, seed_value)
	var bikes: Array[BikeBase] = []
	var traffic := Traffic.new()
	var combat := Combat.new()
	var crashes := CrashSystem.new()
	var police := Police.new()
	for n: Node in [traffic, combat, crashes, police]:
		world.add_child(n)
	var player := Rival.new()     # same brain as the rivals, marked as the player
	player.is_player = true
	for i: int in 8:
		var r: Rival = player if i == 7 else Rival.new()
		r.make_visual = visuals
		world.add_child(r)
		var st: Dictionary = Bikes.by_id(["ditchdog", "mudlark", "lightkeeper"][tier - 1]) if i == 7 else Rival.bike_for(i, tier)
		var who: Dictionary = {"name": "PLAYER", "pace": float(args["ppace"]), "aggression": 0.5, "skill": float(args["pskill"]), "likes": "punch"} if i == 7 else Rival.ROSTER[i]
		r.setup(track, st, who["name"], 34.0 - (i / 2) * 6.0, 1.6 if i % 2 == 0 else 4.4)
		if i < 7:
			r.difficulty = args["diff"]
		r.setup_ai(who, tier, 0.2, seed_value * 10 + i)
		bikes.append(r)
	player.use_help = false
	if race_no == 1:
		for b: BikeBase in bikes:
			(b as Rival).pace_scale = 1.0 if b.is_player else 0.96
	traffic.visuals_enabled = visuals
	traffic.setup(track, bikes, tier, seed_value, 3.0 if race_no == 1 else -1.0)
	combat.setup(bikes, track, race_no == 1)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	combat.scatter_pickups(length_m, rng)
	crashes.setup(track, bikes, traffic, combat)
	police.setup(track, bikes, player, traffic, combat, crashes, tier, race_no, seed_value, visuals)
	for b: BikeBase in bikes:
		(b as Rival).set_world(bikes, traffic, combat, player)
	var busts: Array[int] = [0]
	police.busted.connect(func(_p: BikeBase) -> void: busts[0] += 1)
	var hits: Dictionary = {}
	var on_player: Array[int] = [0]
	combat.landed.connect(func(a: BikeBase, v: BikeBase, _k: String, _p: Vector3) -> void:
		hits[a.rider_name] = int(hits.get(a.rider_name, 0)) + 1
		if v.is_player:
			on_player[0] += 1)
	if args["log"] == "1":
		for b: BikeBase in bikes:
			b.crashed.connect(func(c: String) -> void: print("   crash %s s=%.0f x=%.1f aim=%.1f v=%.0f %s k=%.4f fight=%s" % [
				b.rider_name, b.s, b.x, (b as Rival)._aim_x, b.speed, c, track.curvature(b.s), (b as Rival).target != null]))
	var times: Dictionary = {}
	var slow: Dictionary = {}
	var worst: float = 0.0
	var time: float = 0.0
	var lead_changes: int = 0
	var leader: BikeBase = null
	var spread_mid: float = 0.0
	var close: float = 0.0        # share of the race with a rival within 40 m of the player
	var wall: int = Time.get_ticks_usec()
	var steps: int = 0
	while time < 600.0:
		time += DT
		steps += 1
		for b: BikeBase in bikes:
			(b as Rival).think(DT)
			b.step(DT)
			if b.s >= length_m and b.is_riding() and not times.has(b.rider_name):
				times[b.rider_name] = time
				b.finish()
			var idle: bool = b.state == BikeBase.State.RIDING and b.speed < 3.0 and time > 3.0
			slow[b] = float(slow.get(b, 0.0)) + DT if idle else 0.0
			worst = maxf(worst, slow[b])
		police.tick(DT)
		traffic.tick(DT)
		crashes.tick(DT)
		combat.tick(DT)
		if steps % 60 == 0:
			var order: Array = bikes.duplicate()
			order.sort_custom(func(a: BikeBase, b: BikeBase) -> bool: return a.s > b.s)
			if order[0] != leader and time > 8.0 and times.is_empty():
				lead_changes += 1 if leader != null else 0
				leader = order[0]
			if spread_mid == 0.0 and order[3].s > length_m * 0.5:
				spread_mid = order[0].s - order[6].s
			if not times.has("PLAYER") and bikes.any(func(b: BikeBase) -> bool: return not b.is_player and absf(b.s - player.s) < 40.0):
				close += 0.5
			if bikes.all(func(b: BikeBase) -> bool: return times.has(b.rider_name) or b.state == BikeBase.State.BUSTED or b.bike_health <= 0.0):
				break
	var ms: float = (Time.get_ticks_usec() - wall) / 1000.0 / steps
	var sorted: Array = times.values()
	sorted.sort()
	var place: int = sorted.find(times["PLAYER"]) + 1 if times.has("PLAYER") else 0
	var out: Dictionary = {"times": times, "sorted": sorted, "place": place,
		"crashes": crashes.stats["crashes"], "causes": crashes.stats["causes"], "takedowns": crashes.stats["takedowns"],
		"hits": hits, "on_player": on_player[0], "landed": combat.stats["hits"],
		"busts": busts[0], "lead": lead_changes, "stuck": worst, "dnf": bikes.size() - times.size()}
	print("%-10s seed %d win %.1f 4th %.1f last %.1f player P%d crashes %d hits %d/%d takedowns %d steals %d pickups %d bust %d lead %d mid %.0fm still %.1fs near %.0f%% dnf %d %.2fms" % [
		venue["id"], seed_value, sorted[0] if sorted.size() > 0 else 0.0, sorted[3] if sorted.size() > 3 else 0.0,
		sorted[-1] if sorted.size() > 0 else 0.0, place, _total(crashes.stats["crashes"]), combat.stats["hits"], combat.stats["swings"],
		crashes.stats["takedowns"], combat.stats["steals"], combat.stats["pickups"], busts[0], lead_changes, spread_mid, worst,
		100.0 * close / float(times.get("PLAYER", time)), out["dnf"], ms])
	var falls: Array = crashes.stats["landings"].map(func(l: Vector2) -> float: return l.x)
	var sums: Array = crashes.stats["landings"].map(func(l: Vector2) -> float: return l.x + l.y)
	falls.sort()
	sums.sort()
	if args["log"] == "1" and falls.size() > 4:
		print("   landings %d: fall median %.1f, 95th %.1f, max %.1f; with twist median %.1f, 90th %.1f, 95th %.1f, max %.1f" % [falls.size(), falls[falls.size() / 2],
			falls[int(falls.size() * 0.95)], falls[-1], sums[sums.size() / 2], sums[int(sums.size() * 0.9)], sums[int(sums.size() * 0.95)], sums[-1]])
	remove_child(world)
	world.free()
	if venue["id"] == "stub":
		remove_child(track)
		track.free()
	return out


func _total(d: Dictionary) -> int:
	var n: int = 0
	for k: Variant in d:
		n += int(d[k])
	return n


func _summary(rows: Array[Dictionary]) -> void:
	var n: float = maxf(1.0, rows.size())
	var per: Dictionary = {}
	var causes: Dictionary = {}
	var top4: int = 0
	var sum: Dictionary = {"win": 0.0, "gap4": 0.0, "last": 0.0, "bust": 0, "landed": 0, "on": 0, "lead": 0, "stuck": 0.0, "dnf": 0, "take": 0}
	for r: Dictionary in rows:
		if r["place"] >= 1 and r["place"] <= 4:
			top4 += 1
		for k: String in r["times"]:
			_row(per, k)["t"].append(r["times"][k])
			if r["times"][k] == r["sorted"][0]:
				_row(per, k)["wins"] += 1
		for k: String in r["crashes"]:
			_row(per, k)["crashes"] += r["crashes"][k]
		for k: String in r["hits"]:
			_row(per, k)["hits"] += r["hits"][k]
		for c: String in r["causes"]:
			causes[c] = int(causes.get(c, 0)) + r["causes"][c]
		if r["sorted"].size() > 3:
			sum["win"] += r["sorted"][0]
			sum["gap4"] += r["sorted"][3] - r["sorted"][0]
			sum["last"] += r["sorted"][-1] - r["sorted"][0]
		sum["bust"] += r["busts"]
		sum["landed"] += r["landed"]
		sum["on"] += r["on_player"]
		sum["lead"] += r["lead"]
		sum["dnf"] += r["dnf"]
		sum["take"] += r["takedowns"]
		sum["stuck"] = maxf(sum["stuck"], r["stuck"])
	print("=== %d races, tier %s, race number %s ===" % [rows.size(), args["tier"], args["race"]])
	print("winner %.1fs | 4th +%.1fs | last +%.1fs | player top 4 %.0f%% | hits %.1f, on player %.1f | takedowns %.1f | busts %d | lead changes %.1f | longest standstill %.1fs | dnf %d" % [
		sum["win"] / n, sum["gap4"] / n, sum["last"] / n, 100.0 * top4 / n, sum["landed"] / n, sum["on"] / n, sum["take"] / n, sum["bust"], sum["lead"] / n, sum["stuck"], sum["dnf"]])
	for k: String in per:
		var t: Array = per[k]["t"]
		var mean: float = 0.0
		for f: float in t:
			mean += f / maxf(1.0, t.size())
		print("  %-16s mean %.1fs wins %d crashes %.2f hits %.1f" % [k, mean, per[k]["wins"], per[k]["crashes"] / n, per[k]["hits"] / n])
	print("  causes: ", causes)


func _row(per: Dictionary, k: String) -> Dictionary:
	if not per.has(k):
		per[k] = {"t": [], "wins": 0, "crashes": 0, "hits": 0}
	return per[k]
