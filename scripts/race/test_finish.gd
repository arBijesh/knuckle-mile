extends Node
## Every way a race can end, on every venue: do bike, rider and camera stay on the drawn road?
##   godot --headless --fixed-fps 60 --path . scenes/test_finish.tscn -- [venue=x] [tier=1] [bike=theni]
## Exits 1 if the bike or rider is ever more than 0.25 m off the drawn ground (while not in the air).

const CASES: Array[String] = ["fast", "air", "busted", "busted_foot", "wrecked", "verge"]
const AFTER := 6.0        ## seconds watched past the end of the race; the game itself shows 3
const LIMIT := 0.25

var _bad := 0
var _odd := false


func _ready() -> void:
	Save.path = "user://autotest_save.json"
	var only := ""
	var tier := 1
	for a in OS.get_cmdline_user_args():
		if a.begins_with("venue="):
			only = a.trim_prefix("venue=")
		elif a.begins_with("tier="):
			tier = int(a.trim_prefix("tier="))
		elif a.begins_with("bike="):
			Save.current_bike = a.trim_prefix("bike=")
	for v: String in Venues.ORDER:
		if only == "" or only == v:
			for c in CASES:
				await _run(v, tier, c)
	print("FINISH failures: %d" % _bad)
	get_tree().quit(1 if _bad > 0 else 0)


## Height of the drawn surface under a point, from the real mesh triangles.
func _drawn(track: RoadTrack, p: Vector3) -> float:
	var best := -INF
	for c: Node in track.get_node("Surface").get_children():
		var mi := c as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		var at := mi.global_transform.affine_inverse() * p
		var box := mi.mesh.get_aabb().grow(1.0)
		if not box.has_point(Vector3(at.x, box.get_center().y, at.z)):
			continue
		if not mi.has_meta("tri"):
			mi.set_meta("tri", mi.mesh.generate_triangle_mesh())
		var hit: Dictionary = (mi.get_meta("tri") as TriangleMesh).intersect_ray(at + Vector3.UP * 60.0, Vector3.DOWN)
		if not hit.is_empty():
			var y: float = (mi.global_transform * (hit["position"] as Vector3)).y
			var s := track.nearest_s(p)
			var f := track.sample(s)
			var ground := track.ground_point(s, (p - f.origin).dot(f.basis.x)).y
			if absf(y - ground) > 3.0:    # a ray along a mesh seam can report a false hit
				if not _odd:
					_odd = true
					print("FINISH ignored ray hit %.1f m from the ground (normal %s)" % [y - ground, hit["normal"]])
				continue
			best = maxf(best, y)
	return best


func _run(venue: String, tier: int, how: String) -> void:
	var race := Race.new()
	race.autopilot = true
	add_child(race)
	race.set_physics_process(false)
	race.setup(venue, tier, 2)
	var p := race.player
	var len_m := race.track.length
	race.phase = "racing"
	p.speed = float(p.stats["top_speed"]) * 0.9
	p.s = len_m - 40.0
	p.x = 2.0 * RoadTrack.KEEP
	match how:
		"air":
			p.s = len_m - 12.0
			p.h = 0.8
			p.set("_vy", 2.0 + float(race.track.grade(p.s)) * p.speed)
			p.call("_set_state", BikeBase.State.AIRBORNE)
		"verge":
			p.x = (race.track.half_width(p.s) + 1.2) * RoadTrack.KEEP
		"busted", "busted_foot", "wrecked":
			p.s = len_m - 25.0    # comes to rest on either side of the line
	# The test jumped the bike here from the grid; view and rider must not ease over from there.
	p.place()
	p.visual.set("_fresh", true)
	p.visual.animate(0.016)
	race.camera.snap()
	if how == "wrecked":
		p.bike_health = 1.0
	if how in ["busted_foot", "wrecked"]:
		p.crash(Vector3(1.0, 2.0, 0.0), "traffic")
	var dt := 1.0 / 60.0
	var t := 0.0
	var after := 0.0
	var low := INF
	var low3 := INF
	var high := -INF
	var body := INF
	var cam := INF
	var note := ""
	while after < AFTER and t < 20.0:
		t += dt
		if how == "busted" and t > 0.1 and race.phase == "racing":
			p.bust()
			race.call("_end", true, false)
		if how == "busted_foot" and t > 2.0 and race.phase == "racing":
			p.bust()
			race.call("_end", true, false)
		if race.phase == "results":
			race.phase = "ending"    # keep rolling, to see what happens behind the results
		race.call("_physics_process", dt)
		p.visual.animate(dt)
		if race.phase == "racing":
			continue
		after += dt
		var gap := p.global_position.y - _drawn(race.track, p.global_position)
		if p.h <= 0.0:
			if gap < low:
				low = gap
				note = "s=%+.0f x=%.1f state=%d pitch=%.2f fork=%.2f speed=%.0f t=%.1f" % [p.s - len_m, p.x, p.state, p.pitch, p.fork, p.speed, after]
			if after <= 3.0:
				low3 = minf(low3, gap)
			high = maxf(high, gap)
		var j: Dictionary = p.visual.get("_joint")
		for n: String in j:
			var at: Vector3 = p.visual.rider_root.global_transform * (j[n] as Transform3D).origin
			body = minf(body, at.y - _drawn(race.track, at))
		var c := race.camera.global_position
		cam = minf(cam, c.y - _drawn(race.track, c))
	var ok := low > -LIMIT and high < LIMIT and body > -LIMIT and cam > 0.3
	_bad += 0 if ok else 1
	print("FINISH %s %-10s %-11s bike %.2f..%.2f m (first 3 s %.2f), lowest joint %.2f, camera %.2f, end s=%+.0f state=%d  [%s]" % ["ok " if ok else "BAD",
		venue, how, low, high, low3, body, cam, p.s - len_m, p.state, note])
	race.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
