class_name CarShots
extends RefCounted
## Pictures of the small Indian vehicles on a real road, for checking their looks: autotest cars=1 shots=<folder>.
## With cars=2 it weighs them instead: compare().
## Each one near from the front and the rear, all four just before and after each change of model, then braking and dented.

const LOOKS: Array[Array] = [["hatch_small", 0], ["hatch_small", 1], ["hatch_small", 2], ["hatch_small", 4], ["saloon", 0], ["taxi", 0],
	["truck_mini", 0], ["truck_mini", 1], ["truck_mini", 2], ["truck_mini", 3]]


static func shoot(host: Node, race: Node, dir: String) -> void:
	var traffic: Traffic = race.get("traffic")
	var track: RoadTrack = race.get("track")
	race.process_mode = Node.PROCESS_MODE_DISABLED
	var cam := Camera3D.new()
	cam.far = 4000.0
	race.add_child(cam)
	cam.make_current()
	for b: BikeBase in race.get("bikes"):
		b.visible = false
	for v: Traffic.Vehicle in traffic.vehicles:
		if v.node != null:
			v.node.visible = false
	var at: float = (race.get("player") as BikeBase).s + 120.0
	var spot: Transform3D = track.sample(at)
	for i: int in LOOKS.size():
		var v := _vehicle(LOOKS[i][0], LOOKS[i][1])
		v.node = traffic._take(v)
		v.node.global_transform = spot.translated_local(Vector3(1.6 * RoadTrack.KEEP, 0.0, 0.0))
		for view: Array in [["front", Vector3(3.4, 1.35, -5.0)], ["rear", Vector3(3.2, 1.6, 5.2)]]:
			cam.fov = 46.0
			cam.global_position = v.node.global_transform * (view[1] as Vector3)
			cam.look_at(v.node.global_position + Vector3.UP * 0.75)
			await _save(host, "%s/near_%02d_%s_%s.png" % [dir, i, v.kind, view[0]])
		v.node.free()
	var row: Array[Traffic.Vehicle] = []
	for look: Array in [LOOKS[2], LOOKS[4], LOOKS[5], LOOKS[6]]:
		var v := _vehicle(look[0], look[1])
		v.node = traffic._take(v)
		v.node.global_transform = spot.translated_local(Vector3(-4.2 + 2.8 * row.size(), 0.0, 0.0))
		row.append(v)
	for away: float in [21.0, 24.5, 73.0, 78.0]:
		cam.fov = rad_to_deg(2.0 * atan(3.4 / away))
		cam.global_position = spot * Vector3(0.0, 1.0 + away * 0.05, away)
		cam.look_at(spot * Vector3(0.0, 0.9, 0.0))
		await _save(host, "%s/row_%02d_rear.png" % [dir, int(away)])
		cam.global_position = spot * Vector3(0.0, 1.0 + away * 0.05, -away)
		cam.look_at(spot * Vector3(0.0, 0.9, 0.0))
		await _save(host, "%s/row_%02d_front.png" % [dir, int(away)])
	for v: Traffic.Vehicle in row:             # brake lamps on, hit in the tail and in the flank
		Traffic.VehicleLook.animate(v.node, 0.0, true)
		var size: Vector3 = Traffic.KINDS[v.kind]["size"]
		v.damage = Traffic.VehicleDamage.new()
		v.damage.add(size, v.mass_kg, Vector3(-0.3, 0.0, size.x), true, 26.0)
		v.damage.add(size, v.mass_kg, Vector3(size.y, 0.0, -0.4), false, 14.0)
		traffic._start_job(v)
		traffic._finish_job()
	for i: int in row.size():
		cam.fov = 46.0
		cam.global_position = row[i].node.global_transform * Vector3(1.4, 1.5, 5.4)
		cam.look_at(row[i].node.global_position + Vector3.UP * 0.75)
		await _save(host, "%s/hit_%d_%s.png" % [dir, i, row[i].kind])


## Frame time of eight cars of 6.4 against the eight that stand there now, in the same frozen picture, by turns.
static func compare(host: Node, race: Node) -> void:
	var traffic: Traffic = race.get("traffic")
	var track: RoadTrack = race.get("track")
	race.process_mode = Node.PROCESS_MODE_DISABLED
	FramePacing.apply("uncapped")
	var rid: RID = host.get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(rid, true)
	var from: float = (race.get("player") as BikeBase).s
	var sets: Array[Array] = [["hatchback", "suv", "hatchback", "sedan", "suv", "hatchback", "suv", "hatchback"],
			["hatch_small", "truck_mini", "taxi", "hatch_small", "saloon", "suv", "hatchback", "hatch_small"]]
	var nodes: Array[Array] = [[], []]
	for k: int in 2:
		for i: int in 8:
			var v := _vehicle(sets[k][i], i)
			var n: Node3D = traffic._take(v)
			n.global_transform = track.sample(from + [9.0, 16.0, 27.0, 40.0, 60.0, 90.0, 140.0, 200.0][i]) \
					.translated_local(Vector3((1.6 if i % 2 == 0 else -1.6) * RoadTrack.KEEP, 0.0, 0.0))
			nodes[k].append(n)
	var frame: Array = [[], []]
	var gpu: Array = [[], []]
	var draws: Array[int] = [0, 0]
	var tris: Array[int] = [0, 0]
	for turn: int in 24:
		var k: int = turn % 2
		for j: int in 2:
			for n: Node3D in nodes[j]:
				n.visible = j == k
		for i: int in 75:
			var t: int = Time.get_ticks_usec()
			await host.get_tree().process_frame
			if i > 14 and turn > 1:
				frame[k].append((Time.get_ticks_usec() - t) / 1000.0)
				gpu[k].append(RenderingServer.viewport_get_measured_render_time_gpu(rid))
		draws[k] = int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		tris[k] = int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	for k: int in 2:
		frame[k].sort()
		gpu[k].sort()
		print("AUTOTEST cars %s: frame median %.2f ms, gpu median %.2f ms, %d draws, %d triangles" % [["of 6.4", "of 6.5"][k],
			frame[k][frame[k].size() / 2], gpu[k][gpu[k].size() / 2], draws[k], tris[k]])
	FramePacing.apply("vsync")


static func _vehicle(kind: String, paint: int) -> Traffic.Vehicle:
	var v := Traffic.Vehicle.new()
	v.kind = kind
	v.paint = paint
	v.dirt = 0.3
	v.mass_kg = Traffic.KINDS[kind]["mass"]
	return v


static func _save(host: Node, path: String) -> void:
	for i: int in 8:
		await host.get_tree().process_frame
	await RenderingServer.frame_post_draw
	host.get_viewport().get_texture().get_image().save_png(path)
