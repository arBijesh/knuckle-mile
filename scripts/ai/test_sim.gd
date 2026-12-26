extends Node
## Headless race simulation with an autopilot player.
##   godot --headless --path . res://scenes/test_sim.tscn -- seeds=5 tier=1 race=3 venue=all stub=0
## first=20 starts at another seed. why=1 tells what a rider did before he hit a vehicle.
## The SIDES lines tell who keeps to which side of the road. fair=1 ends with exit code 1 when fewer than 95% of the vehicles
## that go with the race are on RoadTrack.KEEP's side, or rivals spend 15% of their riding or more across the centre line.
## stub=1 flip=1 mirrors the made-up road: with RoadTrack.KEEP turned as well, a race must come out the same up to the first fall.
## lone=1 lets every rival ride alone; with guess=1 it checks Rival._ride_ahead() against the real bike.

const DT := 1.0 / 120.0

## Used only until the real RoadTrack exists, or with stub=1.
class StubTrack extends Node3D:
	var length: float = 5000.0
	var _k: PackedFloat32Array = []
	var _g: PackedFloat32Array = []
	var _t: Array[Transform3D] = []
	var _posts: Array[Dictionary] = []
	func make(length_m: float, seed_value: int, flip: float = 1.0) -> void:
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
			_k.append(signf(bend) * pow(absf(bend), 2.0) * 0.012 * flip)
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
				_posts.append({"s": s + 7.0, "x": (8.6 if r.randf() < 0.5 else -8.6) * flip, "radius": 0.35, "kind": "pole", "breakable": false})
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
		"pskill": "0.62", "visual": "0", "length": "0", "log": "0", "diff": "normal", "first": "0"}

var _roads: Dictionary = {}


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.contains("="):
			args[a.get_slice("=", 0)] = a.get_slice("=", 1)
	if args.has("blows"):       # blows=kick: how often the player's kicks land with the throttle held
		_blows(args["blows"])
		get_tree().quit()
		return
	if args.has("damage"):      # damage=1: dents on every traffic model
		_damage()
		get_tree().quit()
		return
	if args.has("lone"):        # lone=1: every rival alone on the road, without traffic
		_lone()
		get_tree().quit()
		return
	var rows: Array[Dictionary] = []
	for i: int in int(args["seeds"]):
		for v: Dictionary in _venues():
			rows.append(_race(v, 1000 + (i + int(args["first"])) * 37))
	_summary(rows)
	get_tree().quit(1 if args.get("fair", "0") == "1" and not _sides_fair(rows) else 0)


## Hits every traffic model at the front, rear and flanks and checks where the metal moved.
func _damage() -> void:
	const Damage := preload("res://scripts/ai/vehicle_damage.gd")
	var bad: Array[int] = [0]
	var fail := func(what: String) -> void:
		bad[0] += 1
		print("DAMAGE FAIL ", what)
	# Cutting a flat square finer must not open gaps: only its rim may have edges used once.
	var g := Damage.Panel3.new()
	g.v = [Vector3(-2, 0, 0), Vector3(2, 0, 0), Vector3(2, 3, 0), Vector3(-2, 3, 0)]
	g.n = [Vector3.FORWARD, Vector3.FORWARD, Vector3.FORWARD, Vector3.FORWARD]
	var boxes: Array[AABB] = [AABB(Vector3(-0.4, 0.3, -0.3), Vector3(0.8, 0.8, 0.6))]
	var fine: PackedInt32Array = []
	g.split(0, 1, 2, boxes, 0.1, 0, fine)
	g.split(0, 2, 3, boxes, 0.1, 0, fine)
	var uses: Dictionary = {}
	for i: int in fine.size():
		var p: Vector3 = g.v[fine[i]]
		var q: Vector3 = g.v[fine[i + 1 if i % 3 < 2 else i - 2]]
		var key: Array = [p, q] if p < q else [q, p]
		uses[key] = int(uses.get(key, 0)) + 1
	var rim: float = 0.0
	for key: Array in uses:
		if uses[key] == 1:
			rim += (key[0] as Vector3).distance_to(key[1])
	print("DAMAGE square: %d triangles, rim %.3f m of 14" % [fine.size() / 3, rim])
	if absf(rim - 14.0) > 0.001:
		fail.call("gaps in the square")
	var road := StubTrack.new()
	road.make(5000.0, 3)
	add_child(road)
	Fx.attach(self)
	var none: Array[BikeBase] = []
	var traffic := Traffic.new()
	add_child(traffic)
	traffic.setup(road, none, 1, 5, 0.0)
	var slowest: int = 0
	# Several riders into the same end: the bumper hangs, but never through the road.
	for kind: String in Damage.BARS:
		for end: float in [-1.0, 1.0]:
			for set: Array in [[0.9, 0.3], [0.9, -0.9], [0.9, 0.3, -0.4]]:
				var v := Traffic.Vehicle.new()
				v.kind = kind
				v.mass_kg = Traffic.KINDS[kind]["mass"]
				v.dir = 1
				v.s = 500.0
				v.node = traffic._take(v)
				var hulls: Dictionary = v.node.get_meta("hulls")
				for x: float in set:
					traffic.mark(v, v.s - end * (Traffic.KINDS[kind]["size"] as Vector3).x * 0.5, v.x + x, 40.0, true)
				while not traffic._repairs.is_empty() or not traffic._job.is_empty():
					traffic._update_damage(0.0)
					OS.delay_msec(1)
				var lowest: float = INF
				for key: String in hulls:
					var now: Mesh = (hulls[key][0] as MeshInstance3D).mesh
					var base: Mesh = hulls[key][1]
					for q: int in base.get_surface_count() if now != base else 0:
						var a: PackedVector3Array = base.surface_get_arrays(q)[Mesh.ARRAY_VERTEX]
						var b: PackedVector3Array = now.surface_get_arrays(q)[Mesh.ARRAY_VERTEX]
						for i: int in a.size():
							if a[i].y - b[i].y > 0.02:
								lowest = minf(lowest, b[i].y)
				print("DAMAGE %s, %d hits on the %s: lowest bent point %.2f m" % [kind, v.damage.dents.size(), "front" if end < 0.0 else "rear", lowest])
				if lowest < 0.04 or lowest == INF:
					fail.call("%s: bumper at %.2f m after %d hits" % [kind, lowest, set.size()])
				traffic._give(v)
	for kind: String in Traffic.KINDS:
		var size: Vector3 = Traffic.KINDS[kind]["size"]
		var line: String = ""
		for hit: Array in [["front", 0.4, -1.0, true, 40.0], ["front", -0.2, -1.0, true, 12.0], ["rear", 0.0, 1.0, true, 25.0],
				["left", -1.0, 0.1, false, 9.0], ["right", 1.0, -0.6, false, 0.0]]:
			for dir: int in ([1, -1] if hit[4] == 40.0 else [1]):
				var v := Traffic.Vehicle.new()
				v.kind = kind
				v.mass_kg = Traffic.KINDS[kind]["mass"]
				v.dir = dir
				v.s = 500.0
				v.x = 1.0
				v.node = traffic._take(v)
				var hulls: Dictionary = v.node.get_meta("hulls")
				var flags: int = v.node.get_child_count()
				# Local (right, back) turned into road positions by hand, as a check on mark().
				var lx: float = hit[1] * (size.y * 0.5 if not hit[3] else 1.0)
				var lz: float = hit[2] * (size.x * 0.5 if hit[3] else 1.5)
				traffic.mark(v, v.s - lz * dir, v.x + lx * dir, hit[4], hit[3])
				var t0: int = Time.get_ticks_msec()
				while not traffic._repairs.is_empty() or not traffic._job.is_empty():
					traffic._update_damage(0.0)
					OS.delay_msec(1)
				slowest = maxi(slowest, Time.get_ticks_msec() - t0)
				var d: Variant = v.damage.dents[0]
				if not d.found or v.damage.meshes.is_empty():
					fail.call("%s %s: nothing to dent" % [kind, hit[0]])
					traffic._give(v)
					continue
				var want := Vector3(lx, d.at.y, lz)
				if (Vector2(d.at.x - lx, d.at.z - lz) * (Vector2(1.0, 0.4) if hit[3] else Vector2(0.4, 1.0))).length() > 0.5:
					fail.call("%s %s: dent at %s, bike at %s" % [kind, hit[0], d.at, want])
				var deep: PackedStringArray = []
				var scuffs: int = 0
				var hung: float = 0.0
				for lod: int in 3:
					var most: float = 0.0
					var where := Vector3.ZERO
					for hull: String in ["Body", "Trailer"]:
						var key: String = "%d/%s" % [lod, hull]
						if not hulls.has(key):
							continue
						var now: Mesh = (hulls[key][0] as MeshInstance3D).mesh
						var base: Mesh = hulls[key][1]
						if now == base:
							continue
						scuffs += (hulls[key][0] as MeshInstance3D).get_child_count()
						for q: int in base.get_surface_count():
							if now.surface_get_material(q) != base.surface_get_material(q):
								fail.call("%s: material %d changed" % [kind, q])
							var a: PackedVector3Array = base.surface_get_arrays(q)[Mesh.ARRAY_VERTEX]
							var b: PackedVector3Array = now.surface_get_arrays(q)[Mesh.ARRAY_VERTEX]
							for i: int in a.size():
								var m: float = a[i].distance_to(b[i])
								if d.hang > 0.0 and d.bar.has_point(a[i]):   # the bumper that came loose
									hung = maxf(hung, a[i].y - b[i].y)
									most = maxf(most, minf((b[i] - a[i]).dot(d.dir), d.depth * 1.35))
									if m > d.hang * 1.2 + d.depth * 1.4 or b[i].y < 0.04:
										fail.call("%s: bumper moved %.2f m to y %.2f" % [kind, m, b[i].y])
									continue
								if m > most:
									most = m
									where = a[i]
								if m > 0.002 and not (d.box() as AABB).grow(0.01).has_point(a[i]):
									fail.call("%s: moved outside the dent" % kind)
									break
							for i: int in range(a.size(), b.size()):   # points added on large flat panels
								var o: Vector3 = b[i] - d.at
								if absf(o.dot(d.along)) < d.ru and absf(o.y) < d.rv and o.dot(d.dir) < d.depth * 1.35:
									most = maxf(most, o.dot(d.dir))
					deep.append("%.0f" % (most * 100.0))
					if lod == 0 and args.has("obj") and dir == 1 and kind in args["obj"].split(","):
						_write_obj("build/dent/%s_%s%.0f.obj" % [kind, hit[0], hit[4]], hulls)
					if most > d.depth * 1.4 + 0.002:
						fail.call("%s %s: moved %.2f m, depth %.2f" % [kind, hit[0], most, d.depth])
				if scuffs == 0:
					fail.call("%s %s: no scratches" % [kind, hit[0]])
				if v.mass_kg > Damage.HEAVY and hit[4] >= 25.0 and (float(deep[0]) < 15.0 or hung < 0.1):
					fail.call("%s %s: a hard hit hardly shows" % [kind, hit[0]])
				if hung > 0.0 and hit[4] < 15.0:
					fail.call("%s %s: a light hit tore the bumper off" % [kind, hit[0]])
				if hit[4] == 40.0 and float(deep[0]) < d.depth * 45.0:
					fail.call("%s %s: hardly moved" % [kind, hit[0]])
				if dir == 1:
					line += " | %s %.0f: %.0f cm at y %.2f, lods %s%s" % [hit[0], hit[4], d.depth * 100.0, d.at.y, "/".join(deep), (", bumper hangs %.0f cm" % (hung * 100.0) if hung > 0.0 else "") + (" lamp" if v.damage.lamp_broken else "")]
				# Out of sight and back keeps the marks; another vehicle on the same node has none.
				var node: Node3D = v.node
				traffic._give(v)
				for key: String in hulls:
					if (hulls[key][0] as MeshInstance3D).mesh != hulls[key][1]:
						fail.call("%s: pooled node still dented" % kind)
				if node.has_meta("scuffs") or node.get_child_count() != flags:
					fail.call("%s: pooled node still scratched, or lost a part" % kind)
				v.node = traffic._take(v)
				traffic._show_damage(v.node, v.damage)
				if not v.node.has_meta("scuffs"):
					fail.call("%s: marks lost when it came back" % kind)
				traffic._give(v)
		print("DAMAGE %s%s" % [kind, line])
	# The whole way: a rider runs into the back of a car.
	var world := Node3D.new()
	add_child(world)
	var b := BikeBase.new()
	b.make_visual = false
	world.add_child(b)
	b.setup(road, Bikes.by_id("ditchdog"), "a", 400.0, 1.3)
	b.speed = 35.0
	var car := Traffic.Vehicle.new()
	car.kind = "sedan"
	car.mass_kg = 1550.0
	car.dir = 1
	car.half_len = 2.4
	car.half_wid = 0.96
	car.height = 1.5
	car.s = 403.2
	car.x = 1.0
	car.speed = 10.0
	car.node = traffic._take(car)
	traffic.vehicles.append(car)
	traffic._rebin()
	var riders: Array[BikeBase] = [b]
	var combat := Combat.new()
	var crashes := CrashSystem.new()
	world.add_child(combat)
	world.add_child(crashes)
	combat.setup(riders, road)
	crashes.setup(road, riders, traffic, combat)
	crashes.tick(DT)
	while not traffic._repairs.is_empty() or not traffic._job.is_empty():
		traffic._update_damage(DT)
		OS.delay_msec(1)
	var ok: bool = b.state == BikeBase.State.CRASHED and car.damage != null and car.node.has_meta("scuffs") and traffic._pieces != null
	print("DAMAGE rider into a car at 25 m/s: crashed %s, dent %s" % [b.state == BikeBase.State.CRASHED,
			"%.2f m at %s" % [car.damage.dents[0].depth, car.damage.dents[0].at] if car.damage != null else "none"])
	if not ok:
		fail.call("no damage after a real crash")
	for i: int in 600:
		traffic._pieces.step(DT)
	for e: Dictionary in traffic._pieces._all:
		var at: Vector3 = (e["node"] as Node3D).global_position
		if e["moving"] or not at.is_finite():
			fail.call("a loose piece never settled: %s" % at)
	print("DAMAGE slowest %d ms on the worker, failures %d" % [slowest, bad[0]])


## For looking at a dent without a window: body and scratches as one OBJ file, scratches in their own group.
func _write_obj(path: String, hulls: Dictionary) -> void:
	var f := FileAccess.open("res://" + path, FileAccess.WRITE)
	var from: int = 1
	for key: String in hulls:
		if not key.begins_with("0/"):
			continue
		var m: MeshInstance3D = hulls[key][0]
		var list: Array = [[m.mesh, "body"]]
		if m.get_child_count() > 0:
			list.append([(m.get_child(0) as MeshInstance3D).mesh, "scuff"])
		for part: Array in list:
			for q: int in (1 if part[1] == "scuff" else (part[0] as Mesh).get_surface_count()):
				var a: Array = (part[0] as Mesh).surface_get_arrays(q)
				var own: Material = (hulls[key][1] as Mesh).surface_get_material(q) if part[1] == "body" else null
				f.store_line("usemtl %s" % (own.resource_name if own != null else "scuff"))
				var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
				var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
				var uv: Variant = a[Mesh.ARRAY_TEX_UV]
				for i: int in v.size():
					f.store_line("v %f %f %f" % [v[i].x, v[i].y, v[i].z])
					f.store_line("vn %f %f %f" % [n[i].x, n[i].y, n[i].z])
					f.store_line("vt %f %f" % ([uv[i].x, 1.0 - uv[i].y] if uv != null else [0.0, 0.0]))
				var idx: Variant = a[Mesh.ARRAY_INDEX]
				var count: int = idx.size() if idx != null else v.size()
				for i: int in range(0, count, 3):
					var c: Array[int] = []
					for k: int in [0, 2, 1]:           # Godot winds the other way round
						c.append((idx[i + k] if idx != null else i + k) + from)
					f.store_line("f %d/%d/%d %d/%d/%d %d/%d/%d" % [c[0], c[0], c[0], c[1], c[1], c[1], c[2], c[2], c[2]])
				from += v.size()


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
		t.make(length_m, seed_value, -1.0 if args.has("flip") else 1.0)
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
		r.setup(track, st, who["name"], 34.0 - (i / 2) * 6.0, (1.6 if i % 2 == 0 else 4.4) * RoadTrack.KEEP)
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
	var trail: Dictionary = {}    # bike -> what it did in the last 6 s, for why=1
	var why: bool = args.has("why")
	if why:
		for b: BikeBase in bikes:
			trail[b] = []
			b.crashed.connect(func(c: String) -> void:
				if c == "traffic":
					_explain(b as Rival, trail[b], traffic))
	var sides: Dictionary = {"with": 0, "with_ok": 0, "against": 0, "against_ok": 0, "ride": 0.0, "wrong": 0.0, "me": 0.0, "me_wrong": 0.0,
			"head_on": 0, "me_head_on": 0, "same_way": 0, "crossing": 0}
	for b: BikeBase in bikes + Array(police.officers):
		b.crashed.connect(func(c: String) -> void:
			if c == "traffic":
				var car: Traffic.Vehicle = _touching(b, traffic)
				if car != null:
					var how: String = "crossing" if car.across != 0 else ("same_way" if car.dir > 0 else ("me_head_on" if b.is_player else "head_on"))
					sides[how] += 1)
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
			if b.state == BikeBase.State.RIDING or b.state == BikeBase.State.AIRBORNE:
				var way: String = "me" if b.is_player else "ride"
				sides[way] += DT
				if b.x * RoadTrack.KEEP < 0.0:
					sides["me_wrong" if b.is_player else "wrong"] += DT
		police.tick(DT)
		traffic.tick(DT)
		crashes.tick(DT)
		combat.tick(DT)
		if why and steps % 12 == 0:
			for b: BikeBase in bikes:
				_note(b as Rival, trail[b], traffic)
		if steps % 60 == 0:
			for v: Traffic.Vehicle in traffic.vehicles:
				if v.across == 0:
					var way: String = "with" if v.dir > 0 else "against"
					sides[way] += 1
					sides[way + "_ok"] += 1 if v.x * RoadTrack.KEEP * v.dir > 0.0 else 0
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
		"sides": sides, "busts": busts[0], "lead": lead_changes, "stuck": worst, "dnf": bikes.size() - times.size()}
	print("%-10s seed %d win %.1f 4th %.1f last %.1f player P%d crashes %d hits %d/%d takedowns %d steals %d pickups %d bust %d lead %d mid %.0fm still %.1fs near %.0f%% dnf %d %.2fms" % [
		venue["id"], seed_value, sorted[0] if sorted.size() > 0 else 0.0, sorted[3] if sorted.size() > 3 else 0.0,
		sorted[-1] if sorted.size() > 0 else 0.0, place, _total(crashes.stats["crashes"]), combat.stats["hits"], combat.stats["swings"],
		crashes.stats["takedowns"], combat.stats["steals"], combat.stats["pickups"], busts[0], lead_changes, spread_mid, worst,
		100.0 * close / float(times.get("PLAYER", time)), out["dnf"], ms])
	print("   SIDES ", _sides_line(sides))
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


## The vehicle a rider has just run into.
func _touching(b: BikeBase, traffic: Traffic) -> Traffic.Vehicle:
	var best: Traffic.Vehicle = null
	for v: Traffic.Vehicle in traffic.between(b.s - 1.5, b.s + 1.5):
		if best == null or absf(v.x - b.x) < absf(best.x - b.x):
			best = v
	return best


func _sides_line(d: Dictionary) -> String:
	return "own side: vehicles with the race %.1f%%, against it %.1f%% | across the centre: rivals %.1f%%, player's bike %.1f%% | into oncoming: rivals and patrol %d, player %d; same way %d, crossing %d" % [
		100.0 * d["with_ok"] / maxf(1.0, d["with"]), 100.0 * d["against_ok"] / maxf(1.0, d["against"]), 100.0 * d["wrong"] / maxf(0.1, d["ride"]),
		100.0 * d["me_wrong"] / maxf(0.1, d["me"]), d["head_on"], d["me_head_on"], d["same_way"], d["crossing"]]


func _sides_sum(rows: Array[Dictionary]) -> Dictionary:
	var all: Dictionary = {}
	for r: Dictionary in rows:
		for k: String in r["sides"]:
			all[k] = all.get(k, 0) + r["sides"][k]
	return all


func _sides_fair(rows: Array[Dictionary]) -> bool:
	var d: Dictionary = _sides_sum(rows)
	return d["with_ok"] >= 0.95 * d["with"] and d["wrong"] < 0.15 * d["ride"]


## Lap time of each rival alone, and how much of the road he used.
func _lone() -> void:
	var tier: int = int(args["tier"])
	var length_m: float = [5000.0, 7000.0, 9000.0][tier - 1]
	for v: Dictionary in _venues():
		var track: Node3D = _track(v, length_m, 1000)
		var none: Array[BikeBase] = []
		var traffic := Traffic.new()
		traffic.visuals_enabled = false
		add_child(traffic)
		traffic.setup(track, none, tier, 1, 0.0)
		var combat := Combat.new()
		add_child(combat)
		combat.setup(none, track)
		var line: String = ""
		var sum: float = 0.0
		var falls: int = 0
		for i: int in 7:
			var r := Rival.new()
			r.make_visual = false
			add_child(r)
			r.setup(track, Rival.bike_for(i, tier), Rival.ROSTER[i]["name"], 5.0, 3.0 * RoadTrack.KEEP)
			r.use_help = false
			r.setup_ai(Rival.ROSTER[i], tier, 0.0, 100 + i)
			var all: Array[BikeBase] = [r]
			r.set_world(all, traffic, combat, null)
			var t: float = 0.0
			var off: float = 0.0
			var wide: float = 0.0
			var bends: float = 0.0
			var pull: float = 0.0
			var stray: float = 0.0
			var guess := PackedFloat32Array()
			var guess_x: float = 0.0
			var tries: int = 0
			var misses: Array[float] = [0.0, 0.0, 0.0, 0.0]
			var worst: Array[float] = [0.0, 0.0, 0.0, 0.0]
			while r.s < length_m and t < 500.0:
				t += DT
				r.think(DT)
				r.step(DT)
				off += DT if r.off_road > 0.0 else 0.0
				wide = maxf(wide, absf(r.x - r._aim_x))
				stray += pow(r.x - r._aim_x, 2.0) * DT
				pull = maxf(pull, absf(track.curvature(r.s)) * r.speed * r.speed)
				if args.has("trace") and int(args["trace"]) == i and r.s > float(args.get("from", 600)) and r.s < float(args.get("to", 1000)) and int(t / DT) % 6 == 0:
					print("T s%.0f k%+.4f v%.1f>%.1f x%+.1f>%+.1f lv%+.1f need%+.0f lat%+.0f st%+.2f br%.1f lean%+.0f" % [r.s, track.curvature(r.s), r.speed, r._aim_v, r.x, r._aim_x, r.lateral_v, track.curvature(r.s) * r.speed * r.speed, r._lat_a, r.steer, r.brake, rad_to_deg(r.lean)])
				if args.has("guess"):
					# How good are his guesses? Freeze one, keep steering for it, compare after 0.5, 1.0, 1.5 and 2 s.
					var n: int = int(round(t / DT)) % 300
					if n == 0 and r.speed > 20.0:
						guess_x = r._aim_x
						r._look_ahead(Rival.PLAN_STEPS, r._aim_v)
						r._ride_ahead(guess_x, Rival.PLAN_STEPS)
						guess = r._path.duplicate()
					if not guess.is_empty():
						r._aim_x = guess_x
						r._think_wait = 0.2
						if n in [60, 120, 180, 240]:
							var miss: float = r.x - guess[n / 12 - 1]
							var q: int = n / 60 - 1
							misses[q] += absf(miss)
							worst[q] = maxf(worst[q], absf(miss))
							if q == 0:
								tries += 1
							if absf(miss) > 1.2 and args.has("trace"):
								print("GUESS s%.0f after %.1f s: %+.1f, was %+.1f aim %+.1f k %.4f" % [r.s, n * DT, guess[n / 12 - 1], r.x, guess_x, track.curvature(r.s)])
				bends += DT if r._aim_v < r._cruise_speed() - 0.5 else 0.0
			if args.has("guess"):
				print("  guesses %s: mean miss %.2f %.2f %.2f %.2f m, worst %.1f %.1f %.1f %.1f" % [r.stats["id"], misses[0] / tries, misses[1] / tries, misses[2] / tries, misses[3] / tries, worst[0], worst[1], worst[2], worst[3]])
			sum += t
			falls += 1 if r.is_dismounted() else 0
			line += " | %s %.2f (bends %.0f s, off %.1f s, off line %.2f, at most %.1f m, %.1f g)" % [r.stats["id"], t, bends, off, sqrt(stray / t), wide, pull / 9.81]
			r.free()
		print("LONE %-10s mean %.2f s falls %d%s" % [v["id"], sum / 7.0, falls, line])
		traffic.free()
		combat.free()


func _note(r: Rival, trail: Array, traffic: Traffic) -> void:
	if not r.is_riding():
		trail.clear()
		return
	var cars: Dictionary = {}
	for v: Traffic.Vehicle in traffic.between(r.s - 5.0, r.s + 500.0):
		cars[v] = Vector3(v.s, v.x, v.vel())
	trail.append({"x": r.x, "s": r.s, "v": r.speed, "side": r.lateral_v, "aim": r._aim_x, "aim_v": r._aim_v, "daze": r._daze > 0.0,
			"fight": r.target != null, "brake": r.brake, "shove": r._shove, "wobble": r.wobble, "cars": cars, "steer": r.steer, "h": r.h, "heavy": r._heavy, "lat": r._lat_a, "need": r.track.curvature(r.s) * r.speed * r.speed,
			"near": _nearest(r), "lead": r._lead})
	if trail.size() > 60:
		trail.pop_front()


func _nearest(r: Rival) -> String:
	var best: BikeBase = null
	for o: BikeBase in r.world_bikes:
		if o != r and (best == null or absf(o.s - r.s) < absf(best.s - r.s)):
			best = o
	return "%+.1f,%+.1f" % [best.s - r.s, best.x - r.x] if best != null and absf(best.s - r.s) < 9.0 else "-"


## why=1: what a rider did in the seconds before he hit a vehicle.
func _explain(r: Rival, trail: Array, traffic: Traffic) -> void:
	var car: Traffic.Vehicle = null
	for v: Traffic.Vehicle in traffic.between(r.s - 1.5, r.s + 1.5):
		if car == null or absf(v.x - r.x) < absf(car.x - r.x):
			car = v
	if car == null or trail.is_empty():
		return
	var last: Dictionary = trail[-1]
	var at: Vector3 = (last["cars"] as Dictionary).get(car, Vector3(car.s, car.x, car.vel()))
	var daze: int = 0
	var fight: int = 0
	var shove: float = 0.0
	for i: int in range(maxi(0, trail.size() - 25), trail.size()):
		daze += 1 if trail[i]["daze"] else 0
		fight += 1 if trail[i]["fight"] else 0
		shove = maxf(shove, absf(trail[i]["shove"]))
	print("  WHY %s s=%.0f v=%.0f closing=%.0f %s %s len=%.0f x=%.1f k=%.4f, last 2.5 s: dazed %.1f fight %.1f shove %.1f late=%s grip needs %.1f" % [r.rider_name, r.s, last["v"], last["v"] - at.z,
			"cross" if car.across != 0 else ("oncoming" if car.dir < 0 else "same way"), car.kind, car.half_len * 2.0, car.x, r.track.curvature(r.s),
			daze * 0.1, fight * 0.1, shove, r._missed.get(car.get_instance_id(), false), last["v"] * last["v"] * absf(r.track.curvature(r.s))])
	var out: String = "     "
	for back: int in [50, 40, 30, 25, 20, 15, 12, 9, 6, 3, 1]:
		if back > trail.size():
			continue
		var e: Dictionary = trail[-back]
		var c: Variant = (e["cars"] as Dictionary).get(car)
		var near: String = ""
		if back in [30, 20, 9]:
			for o: Traffic.Vehicle in e["cars"]:
				var p: Vector3 = e["cars"][o]
				if o != car and p.x - e["s"] < 160.0:
					near += "(%+.0f x%.1f %+.0f)" % [p.x - e["s"], p.y, p.z]
		if back < 10:
			near += "[side %+.1f lat %+.0f/%+.0f st %+.2f lead %+.1f h %.1f w %.2f near %s wob %.1f]" % [e["side"], e["lat"], e["need"], e["steer"], e["lead"], e["h"], e["heavy"], e["near"], e["wobble"]]
		out += " | -%.1f: x%.1f>%.1f v%.0f>%.0f gap %.0f at x%.1f %+.0f k%.4f%s%s" % [back * 0.1, e["x"], e["aim"], e["v"], e["aim_v"], (c.x - e["s"] - car.half_len) if c != null else -1.0, c.y if c != null else 0.0, c.z if c != null else 0.0,
				r.track.curvature(e["s"]), "B%.1f" % e["brake"] if e["brake"] > 0.0 else "", near]
	print(out)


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
	print("  SIDES ", _sides_line(_sides_sum(rows)))


func _row(per: Dictionary, k: String) -> Dictionary:
	if not per.has(k):
		per[k] = {"t": [], "wins": 0, "crashes": 0, "hits": 0}
	return per[k]
