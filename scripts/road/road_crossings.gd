class_name RoadCrossings
extends RoadPart
## Side streets that cross the main road, with their painted bars and traffic lights.


## The traffic light, for Scenery._variants().
func shape(sh: RoadShape, kind: String) -> bool:
	var steel := Color(0.26, 0.27, 0.28)
	match kind:
		"signal":
			sh.tube(Vector3(0, -0.1, 0), Vector3(0, 6.0, 0), 0.11, 0.08, 10, steel, 0.4)
			for k: int in 6: # yellow and black at the foot
				sh.tube(Vector3(0, 0.05 + k * 0.28, 0), Vector3(0, 0.33 + k * 0.28, 0), 0.122, 0.120, 10, Color(0.78, 0.56, 0.10) if k % 2 == 0 else Color(0.07, 0.07, 0.07), 0.0, 0.0, false)
			var over: float = -RoadTrack.KEEP          # the arm reaches in over the lanes it is for
			sh.tube(Vector3(0, 5.8, 0), Vector3(4.2 * over, 6.1, 0), 0.06, 0.05, 8, steel, 0.4)
			for x: float in [4.0 * over, 0.35 * over]:
				var y: float = 5.9 if absf(x) > 1.0 else 3.4
				sh.box(Vector3(x, y, 0), Vector3(0.36, 1.05, 0.28), Color(0.10, 0.10, 0.10))
				sh.box(Vector3(x, y - 0.33, 0.15), Vector3(0.2, 0.2, 0.02), Color(0.15, 1.0, 0.55), 4.0)
				sh.box(Vector3(x, y, 0.15), Vector3(0.2, 0.2, 0.02), Color(0.20, 0.13, 0.04))
				sh.box(Vector3(x, y + 0.33, 0.15), Vector3(0.2, 0.2, 0.02), Color(0.20, 0.05, 0.04))
		_:
			return false
	return true


func _cross_streets() -> void:
	var tar: ShaderMaterial = RoadAssets.shader_material("road_prop")
	tar.set_shader_parameter("grime", 0.3)
	var col := Color(0.25, 0.255, 0.265)
	var paint := Color(0.70, 0.70, 0.68)
	for c: float in _track.crossings:
		var sh := RoadShape.new()
		var origin: Vector3 = _track.sample(c).origin
		var lift: Vector3 = Vector3(0, 0.025, 0) - origin
		for sg: float in [-1.0, 1.0]:
			var ds: Array[float] = [_track.half_width(c), _edge, _edge + 3.0, 25.0, 60.0, 130.0]
			for i: int in ds.size() - 1:
				var q: Array[Vector3] = [_track.ground_point(c - 5.5, sg * ds[i]) + lift, _track.ground_point(c - 5.5, sg * ds[i + 1]) + lift,
						_track.ground_point(c + 5.5, sg * ds[i + 1]) + lift, _track.ground_point(c + 5.5, sg * ds[i]) + lift]
				if sg < 0.0:
					q.reverse()
				sh.quad(q[0], q[1], q[2], q[3], col)
			# signals on the far corner of its own side for each direction of travel
			var x: float = sg * (_edge + 0.2) * RoadTrack.KEEP
			var ss: float = c + sg * 7.0
			_put("signal", ss, _stand(ss, x, 0.0 if sg > 0.0 else PI), Color.WHITE, 700.0)
			_track.add_obstacle(ss, x, 0.15, "signal", false)
			# pedestrian bars across the main road
			for k: int in 12:
				var px: float = -5.4 + k * 0.98
				var bar: Array[Vector3] = []
				for o: Vector2 in [Vector2(px - 0.24, -1.4), Vector2(px + 0.24, -1.4), Vector2(px + 0.24, 1.4), Vector2(px - 0.24, 1.4)]:
					bar.append(_track.sample(c + sg * 8.0 + o.y) * Vector3(o.x, 0.012, 0) - origin)
				sh.quad(bar[0], bar[1], bar[2], bar[3], paint)
		_single(sh.mesh(tar), Transform3D(Basis.IDENTITY, origin), 600.0, false).layers |= RoadTrack.ROAD_LAYER
