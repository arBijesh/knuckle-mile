class_name BenchStubTrack
extends Node3D
## Plain stand-in course for testing the benchmark itself (--synthetic). It has the parts of the
## RoadTrack contract the benchmark uses. Its timings say nothing about the real game.

const CHUNK := 100.0

var length := 2000.0


func build(_venue: Dictionary, length_m: float, rng_seed: int) -> void:
	length = length_m
	var rng := RandomNumberGenerator.new()
	rng.seed = rng_seed
	var road_mat := StandardMaterial3D.new()
	road_mat.albedo_color = Color(0.12, 0.12, 0.13)
	var post := BoxMesh.new()
	post.size = Vector3(0.6, 3.0, 0.6)
	var ground := PlaneMesh.new()
	ground.size = Vector2(200.0, CHUNK)
	ground.material = road_mat
	for i in ceili((length + 400.0) / CHUNK):
		var z := -(i + 0.5) * CHUNK
		var g := MeshInstance3D.new()
		g.mesh = ground
		g.position.z = z
		add_child(g)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = post
		mm.instance_count = 60
		for j in mm.instance_count:
			var side := 1.0 if j % 2 else -1.0
			mm.set_instance_transform(j, Transform3D(Basis(), Vector3(side * rng.randf_range(8, 60), 1.5,
					rng.randf_range(-0.5, 0.5) * CHUNK)))
		var node := MultiMeshInstance3D.new()
		node.multimesh = mm
		node.position.z = z
		node.visibility_range_end = 600.0
		add_child(node)


func sample(s: float) -> Transform3D:
	return Transform3D(Basis(), Vector3(0, 0, -s))
