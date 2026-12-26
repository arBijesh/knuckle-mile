extends Node
## Numbers for how the world moves: godot --headless --path . scenes/test_cars.tscn
## Hard braking and riders lying in the road, crossing cars, long vehicles on the real roads, bikes that touch, posts.

const DT := 1.0 / 120.0
const Sim := preload("res://scripts/ai/test_sim.gd")

var flat: Node3D


func _ready() -> void:
	flat = Sim.StubTrack.new()
	flat.make(5000.0, 3)
	add_child(flat)
	if OS.get_cmdline_user_args().has("models"):
		_models()
		get_tree().quit()
		return
	if OS.get_cmdline_user_args().has("police"):
		_officer()
		_arrests()
		get_tree().quit()
		return
	_fallen(false)
	_fallen(true)
	_contacts()
	_officer()
	_arrests()
	if not OS.get_cmdline_user_args().has("quick"):
		_roads()
	get_tree().quit()


## The small Indian vehicles: triangles, materials and draws at each distance, wheels, colours, loads, plates and dents.
func _models() -> void:
	var traffic := Traffic.new()
	add_child(traffic)
	var none: Array[BikeBase] = []
	traffic.setup(flat, none, 1, 5, 0.0)
	var bad: int = 0
	for kind: String in ["hatch_small", "saloon", "taxi", "truck_mini"]:
		var size: Vector3 = Traffic.KINDS[kind]["size"]
		var line: String = ""
		var v: Traffic.Vehicle = _car(kind, 1)
		v.node = traffic._take(v)
		for lod: int in 3:
			var tris: int = 0
			var draws: int = 0
			var mats: Dictionary = {}
			var box := AABB()
			for m: MeshInstance3D in v.node.get_child(lod).find_children("*", "MeshInstance3D", true, false):
				for q: int in m.mesh.get_surface_count():
					tris += m.mesh.surface_get_array_index_len(q) / 3
					draws += 1 if m.visible else 0
					mats[m.mesh.surface_get_material(q).resource_name] = true
					if m.mesh.surface_get_material(q).resource_name == "Coat" and not m.get_surface_override_material(q) is ShaderMaterial:
						bad += 1
				if m.name == "Body":
					box = m.get_aabb()
			bad += 1 if tris > [45000, 12000, 3000][lod] or mats.size() > [10, 6, 3][lod] else 0
			bad += 1 if absf(box.size.z - size.x) > 0.25 or absf(box.position.y + box.size.y - size.z) > 0.25 else 0
			line += " | %d triangles, %d draws, %d materials, box %.2f x %.2f x %.2f" % [tris, draws, mats.size(), box.size.z, box.size.x, box.end.y]
		bad += 1 if (v.node.get_meta("wheels") as Array).size() != 8 or not v.node.has_meta("lettering") else 0
		var seen: Dictionary = {}
		for paint: int in 10:
			SmallCars.dress(v.node, kind, paint)
			var shown: String = SmallCars.colour(kind, paint).to_html(false)
			for m: MeshInstance3D in v.node.get_child(0).find_children("Load_*", "MeshInstance3D", true, false):
				shown += " " + String(m.name) if m.visible else ""
			seen[shown] = true
		var dents: Array[bool] = []
		for at: Vector3 in [Vector3(0.2, 0.0, -size.x), Vector3(0.2, 0.0, size.x), Vector3(size.y, 0.0, 0.3)]:
			var hurt := Traffic.VehicleDamage.new()
			var d: Variant = hurt.add(size, v.mass_kg, at, at.x < 1.0, 25.0)
			var names: Dictionary = {}
			for key: String in v.node.get_meta("hulls"):
				var list: Array[String] = []
				var base: Mesh = v.node.get_meta("hulls")[key][1]
				for q: int in base.get_surface_count():
					list.append(base.surface_get_material(q).resource_name)
				names[key] = list
			for t: String in Traffic.VehicleDamage.TAILS:
				ResourceLoader.load_threaded_request("%s/%s%s.res" % [Traffic.VehicleDamage.DATA_DIR, SmallCars.model(kind), t])
			var out: Dictionary = {"names": names}
			Traffic.VehicleDamage.work(SmallCars.model(kind), hurt.dents, out)
			dents.append(d.found and (out["meshes"] as Dictionary).size() == 3)
		bad += dents.count(false)
		print("MODEL %s: wheel radius %.3f%s, looks %d, dents ahead, behind, beside %s" % [kind, v.node.get_meta("radius"), line, seen.size(), dents])
	print("MODELS wrong: %d" % bad)


func _bike(world: Node, at_s: float, at_x: float, v: float) -> BikeBase:
	var b := BikeBase.new()
	b.make_visual = false
	world.add_child(b)
	b.setup(flat, Bikes.by_id("ditchdog"), "a", at_s, at_x)
	b.speed = v
	return b


func _car(kind: String, dir: int) -> Traffic.Vehicle:
	var v := Traffic.Vehicle.new()
	var size: Vector3 = Traffic.KINDS[kind]["size"]
	v.kind = kind
	v.dir = dir
	v.half_len = size.x * 0.5
	v.half_wid = size.y * 0.5
	v.height = size.z
	v.mass_kg = Traffic.KINDS[kind]["mass"]
	v.cruise = Traffic.KINDS[kind]["v"]
	v.speed = v.cruise
	return v


## Riders fall in front of cars, or already lie there when the car is first told (late). A car may shove him, never pass over him.
func _fallen(late: bool) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var names: Array = Traffic.KINDS.keys()
	var over: int = 0
	var fast: int = 0
	var hardest := [0.0, 0.0]
	var aside: float = 0.0
	var worst: String = ""
	for n: int in 600:
		var world := Node3D.new()
		add_child(world)
		var b: BikeBase = _bike(world, 1000.0, 0.0, 0.0)
		var list: Array[BikeBase] = [b]
		var traffic := Traffic.new()
		traffic.visuals_enabled = false
		world.add_child(traffic)
		traffic.setup(flat, list, 1, 5, 0.0)
		var v: Traffic.Vehicle = _car(names[n % names.size()], 1 if rng.randf() < 0.5 else -1)
		v.lane = 1 if v.half_len > 3.0 else n % 2
		v.x = traffic._lane_x(v)
		b.x = v.x + rng.randf_range(-1.4, 1.4)
		b.speed = 0.0 if late else rng.randf_range(12.0, 45.0)
		v.s = b.s - v.dir * (v.half_len + (rng.randf_range(6.0, 40.0) if late else rng.randf_range(4.0, 60.0)))
		traffic.vehicles.append(v)
		var combat := Combat.new()
		var crashes := CrashSystem.new()
		world.add_child(combat)
		world.add_child(crashes)
		crashes.setup(flat, list, traffic, combat)
		b.crash(Vector3(rng.randf_range(-2.0, 2.0), 1.5, 0.0), "test")
		if late:
			for i: int in 400:
				b.step(DT)
			v.s = b.rider_s - v.dir * (v.half_len + rng.randf_range(6.0, 40.0))
			b.throttle = 0.0
		var heavy: int = 1 if v.mass_kg > 6000.0 else 0
		var under: float = 0.0
		var home: float = v.x
		var t: float = 0.0
		var was: float = v.speed
		var how: String = "%s at %.0f m" % [v.kind, absf(v.s - b.rider_s)]
		while t < 7.0 and b.is_dismounted():
			t += DT
			b.step(DT)
			was = v.speed
			traffic.tick(DT)
			if t > 0.02:        # brakes only, not the knock from a bike that runs into it
				hardest[heavy] = maxf(hardest[heavy], (was - v.speed) / DT)
			crashes.tick(DT)
			aside = maxf(aside, absf(v.x - home))
			# Lying down with the vehicle over him and moving: run over. Standing there still does not count.
			if absf(b.rider_s - v.s) < v.half_len - 0.3 and absf(b.rider_x - v.x) < v.half_wid - 0.15 and b.rider_h < 0.6 and v.speed > 1.0:
				under += DT
		if under > 0.1:
			over += 1
			if under > 0.3:
				fast += 1
			worst += " | %s, %.2f s, %s at the end, he %.1f m off his middle" % [how, under, b.state_time, b.rider_x - v.x]
		world.free()
	print("CARS %s: hardest braking cars %.1f, heavy %.1f m/s2; over a rider %d of 600 (%d longer than 0.3 s) %s; most aside %.1f m" % [
		"rider already lying, seen late" if late else "rider falls in front", hardest[0], hardest[1], over, fast, worst, aside])


func _contacts() -> void:
	for gap: float in [4.0, 9.0, 15.0]:
		var world := Node3D.new()
		add_child(world)
		var rear: BikeBase = _bike(world, 1000.0, 2.0, 35.0 + gap)
		var front: BikeBase = _bike(world, 1004.0, 2.1, 35.0)
		var list: Array[BikeBase] = [rear, front]
		var combat := Combat.new()
		var crashes := CrashSystem.new()
		world.add_child(combat)
		world.add_child(crashes)
		crashes.setup(flat, list, null, combat)
		var jump := [0.0, 0.0, 0.0]
		var least: float = INF
		for i: int in 240:
			var was := [rear.speed, front.speed]
			rear.throttle = 0.6
			front.throttle = 0.6
			rear.step(DT)
			front.step(DT)
			var s0: float = rear.s
			crashes.tick(DT)
			jump[0] = maxf(jump[0], absf(rear.speed - was[0]))
			jump[1] = maxf(jump[1], absf(front.speed - was[1]))
			jump[2] = maxf(jump[2], absf(rear.s - s0))
			least = minf(least, front.s - rear.s)
		print("BIKES closing %.0f m/s: largest change in one step rear %.2f, front %.2f m/s, moved back %.3f m, nearest %.2f m, after 2 s %.1f and %.1f m/s, crashed %s" % [
			gap, jump[0], jump[1], jump[2], least, rear.speed, front.speed, rear.state == BikeBase.State.CRASHED])
		world.free()


## Wheels against the road surface, and against the line they should follow, for the long ones.
func _roads() -> void:
	for venue: Dictionary in Venues.all():
		var road := RoadTrack.new()
		add_child(road)
		road.build(venue, 5000.0, Venues.seed_for(venue["id"], 0))
		var traffic := Traffic.new()
		add_child(traffic)
		var none: Array[BikeBase] = []
		traffic.setup(road, none, 1, 5, 0.0)
		var line: String = ""
		for kind: String in ["sedan", "auto_passenger", "hatch_small", "taxi", "truck_mini", "lorry", "bus_town", "bus_coach"]:
			var v: Traffic.Vehicle = _car(kind, 1)
			v.node = traffic._take(v)
			traffic.vehicles.assign([v])
			var high: float = 0.0
			var low: float = 0.0
			var off: float = 0.0
			var s: float = 60.0
			while s < 4900.0:
				v.s = s
				v.x = traffic._lane_x(v)
				traffic._update_visuals(0.0, 0)
				for w: Node3D in v.node.get_meta("wheels"):
					var p: Vector3 = w.global_position
					var g: Transform3D = road.sample(road.nearest_s(p))
					var l: Vector3 = g.affine_inverse() * p
					var up: float = l.y - float(w.get_meta("rest", w.position).y)
					high = maxf(high, up)
					low = minf(low, up)
					off = maxf(off, absf(l.x - v.x - float(w.get_meta("rest", w.position).x)))
				s += 7.0
			line += " | %s %+.2f %+.2f side %.2f" % [kind, high, low, off]
			traffic.vehicles.clear()
			v.node.free()
		print("WHEELS %s%s" % [venue["id"], line])
		traffic.free()
		road.free()


## How often a rider who hurries back to his bike is arrested, by where the officer was when he fell.
func _arrests() -> void:
	var said: String = ""
	for from: Array in [[-120.0, -60.0], [-60.0, -20.0], [-20.0, 10.0]]:
		var rng := RandomNumberGenerator.new()
		rng.seed = 5
		var caught: int = 0
		var when: float = 0.0
		for n: int in 60:
			var world := Node3D.new()
			add_child(world)
			var v: float = rng.randf_range(22.0, 50.0)
			var b: BikeBase = _bike(world, 1000.0 + n * 13.0, rng.randf_range(0.5, 4.5) * RoadTrack.KEEP, v)
			var list: Array[BikeBase] = [b]
			var combat := Combat.new()
			var crashes := CrashSystem.new()
			var police := Police.new()
			for c: Node in [combat, crashes, police]:
				world.add_child(c)
			combat.setup(list, flat)
			crashes.setup(flat, list, null, combat)
			police.setup(flat, list, b, null, combat, crashes, 2, 3, n, false)
			police.officers.resize(1)
			var o: Police.Officer = police.officers[0]
			o.duty = Police.Officer.Duty.CHASING
			o.siren_time = 9.0
			o.s = b.s + rng.randf_range(from[0], from[1])
			o.x = 3.0 * RoadTrack.KEEP
			o.speed = v
			b.crash(Vector3(rng.randf_range(-2.0, 2.0), 1.5, 0.0), "test")
			var t: float = 0.0
			while t < 16.0 and police.bust_progress < 1.0:
				b.throttle = 1.0
				b.step(DT)
				police.tick(DT)
				t += DT
			if police.bust_progress >= 1.0:
				caught += 1
				when += t
			world.free()
		said += " | %.0f..%.0f m: %d%% after %.1f s" % [from[0], from[1], roundi(caught / 0.6), when / maxf(1.0, caught)]
	print("ARRESTS, officer at", said)


## An officer rides past a rider who has just gone down: his way back, and when the arrest starts.
func _officer() -> void:
	for v: float in [20.0, 40.0]:
		var world := Node3D.new()
		add_child(world)
		var b: BikeBase = _bike(world, 1000.0, 2.0 * RoadTrack.KEEP, v)
		var list: Array[BikeBase] = [b]
		var combat := Combat.new()
		var crashes := CrashSystem.new()
		var police := Police.new()
		for n: Node in [combat, crashes, police]:
			world.add_child(n)
		combat.setup(list, flat)
		crashes.setup(flat, list, null, combat)
		police.setup(flat, list, b, null, combat, crashes, 1, 3, 4, false)
		var o: Police.Officer = police.officers[0]
		o.duty = Police.Officer.Duty.CHASING
		o.siren_time = 9.0
		o.s = 985.0
		o.x = 3.0 * RoadTrack.KEEP
		o.speed = v
		b.crash(Vector3(1.0, 1.5, 0.0), "test")
		var began: float = -1.0
		var done: float = -1.0
		var fastest: float = 0.0
		var most: float = 0.0
		var slid: float = 0.0
		var t: float = 0.0
		var trail: String = ""
		while t < 14.0:
			var was: float = o.speed
			var yaw: float = o.global_basis.get_euler().y
			b.throttle = 0.0
			b.step(DT)
			police.tick(DT)
			most = maxf(most, absf(o.speed - was) / DT)
			if t > 0.1:
				fastest = maxf(fastest, absf(angle_difference(yaw, o.global_basis.get_euler().y)) / DT)
			if began < 0.0 and police.bust_progress > 0.0:
				began = t
				slid = b.rider_speed
			if done < 0.0 and police.bust_progress >= 1.0:
				done = t
			if int(t / DT) % 120 == 0:
				trail += " %+.0f/%.0f/%s/%.0f%%" % [o.s - b.rider_s, o.speed, ["ride", "air", "down", "foot", "mount", "end", "bust"][b.state], police.bust_progress * 100.0]
			t += DT
		print("POLICE fall at %.0f m/s: turns %.0f deg/s at most, speed changes %.0f m/s2 at most, arrest starts at %.1f s with the rider at %.1f m/s, done %.1f s | each second, metres past him / officer's speed / rider / meter:%s" % [
			v, rad_to_deg(fastest), most, began, slid, done, trail])
		world.free()
