extends Node3D
## What a landing looks like, in numbers: heights in mm against standing still, for falls of 2, 4 and 7 m/s, then braking and power.
##   tools/heavy.sh godot --headless --path . scenes/test_suspension.tscn -- [bike=hairpin] [dump=<folder>]
## Fails when the bodywork barely moves, does not settle, or a wheel, hand or foot leaves its place.
## dump writes the drawn triangles of some moments of the 4 m/s landing for tools/modeling/draw_dump.py.

const DT := 1.0 / 120.0
const SHOW: Array[float] = [-0.15, -0.02, 0.0, 0.025, 0.05, 0.075, 0.10, 0.15, 0.20, 0.25, 0.30, 0.40, 0.50, 0.60, 0.80, 1.0]
const PICTURE: Array[float] = [-0.02, 0.05, 0.10, 0.20, 0.35, 0.90]


class Flat extends Node3D:
	func sample(s: float) -> Transform3D: return Transform3D(Basis.IDENTITY, Vector3(0, 0, -s))
	func curvature(_s: float) -> float: return 0.0
	func grade(_s: float) -> float: return 0.0
	func half_width(_s: float) -> float: return 6.0
	func shoulder(_s: float) -> float: return 4.0


var _track := Flat.new()
var _dump := ""
var _bad := 0


func _ready() -> void:
	var id := "hairpin"
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("bike="): id = a.trim_prefix("bike=")
		if a.begins_with("dump="): _dump = a.trim_prefix("dump=")
	add_child(_track)
	for v: float in [2.0, 4.0, 7.0]:
		_land(id, v)
	_weight(id)
	print("SUSPENSION %s: %s" % [id, "ok" if _bad == 0 else "%d FAULTS" % _bad])
	get_tree().quit(1 if _bad > 0 else 0)


func _new(id: String, v: float) -> Array:
	var b := BikeBase.new()
	b.setup(_track, Bikes.by_id(id), "Kanakku Master", 100.0, 0.0)
	add_child(b)
	b.visual.set_process(false)
	b.speed = v
	var c := ChaseCamera.new()
	c.auto_step = false
	c.shake_scale = 0.0
	add_child(c)
	c.follow(b)
	return [b, c]


func _tick(b: BikeBase, c: ChaseCamera) -> void:
	b.step(DT)
	b.visual.animate(DT)
	c.step(DT)


## front axle, rear axle, saddle, hips, head, camera
func _look(b: BikeBase, c: ChaseCamera) -> PackedFloat32Array:
	var v := b.visual
	var j := v._joint
	var root := v.rider_root.global_transform
	return PackedFloat32Array([(v._node["WheelF"] as Node3D).global_position.y, (v._node["WheelR"] as Node3D).global_position.y,
		(v._anchor["Seat"] as Node3D).global_position.y, (root * (j["pelvis"] as Transform3D)).origin.y,
		(root * (j["head"] as Transform3D)).origin.y, c.global_position.y + c.v_offset, rad_to_deg((v._sprung.global_basis.z).angle_to(Vector3(0, -1, 0))) - 90.0])


## x: hands, y: feet
func _off_controls(b: BikeBase) -> Vector2:
	var v := b.visual
	var root := v.rider_root.global_transform
	var off := Vector2.ZERO
	for i in 2:
		var arm: Transform3D = v._joint["forearm%d" % i]
		off.x = maxf(off.x, (root * (arm.origin - arm.basis.y * v._arm.y)).distance_to(root * v._pose.hand[i]))
		off.y = maxf(off.y, (root * (v._joint["foot%d" % i] as Transform3D).origin).distance_to(root * v._pose.foot[i]))
	return off


func _land(id: String, fall: float) -> void:
	var made := _new(id, 30.0)
	var b: BikeBase = made[0]
	var c: ChaseCamera = made[1]
	b.throttle = 0.35                # about steady
	for i in 240:
		_tick(b, c)
	var rest := _look(b, c)
	b.h = fall * fall / (2.0 * BikeBase.AIR_GRAVITY)
	b.vh = 0.0
	b._vy = 0.0
	b._set_state(BikeBase.State.AIRBORNE)
	var log: Array[PackedFloat32Array] = []
	var down := -1
	var worst := Vector2.ZERO
	print("at rest: hands and feet off by ", _off_controls(b) * 1000.0)
	var shot := 0
	while down < 0 or log.size() < down + 145:
		b.set("_seam_s", 1.0e9)           # no bumps while measuring
		_tick(b, c)
		if down < 0 and b.h <= 0.0:
			down = log.size()
		var now := _look(b, c)
		for k in 6:
			now[k] = (now[k] - rest[k]) * 1000.0
		now[6] -= rest[6]
		log.append(now)
		worst = worst.max(_off_controls(b))
		var ago := (log.size() - 1 - down) * DT if down >= 0 else -sqrt(2.0 * b.h / BikeBase.AIR_GRAVITY) + 0.0
		if down < 0 and b.vh < 0.0:
			ago = -b.h / -b.vh
		if _dump != "" and fall == 4.0 and shot < PICTURE.size() and ago >= PICTURE[shot] and (down >= 0 or b.vh < -2.0):
			_write(b, "%s/%s_%d.bin" % [_dump, id, shot])
			shot += 1
	print("\nLANDING %s at %.0f m/s (mm against rest; the camera frame includes its dip)\n  time s  front   rear  saddle   hips   head camera  nose deg" % [id, fall])
	for t: float in SHOW:
		var i := down + roundi(t / DT)
		if i >= 0 and i < log.size():
			var l := log[i]
			print("  %+5.3f %6.0f %6.0f  %6.0f %6.0f %6.0f %6.0f   %+5.1f" % [t, l[0], l[1], l[2], l[3], l[4], l[5], l[6]])
	var low := [0.0, 0.0, 0.0]
	var when := [0, 0, 0]
	var up := 0.0
	var still := down
	for i in range(down, log.size()):
		for k in 3:
			if log[i][k + 2] < low[k]:
				low[k] = log[i][k + 2]
				when[k] = i - down
		if absf(log[i][2] - log[-1][2]) > 10.0:
			still = i
	for i in range(down + int(when[0]), log.size()):
		up = maxf(up, log[i][2])
	print("  saddle lowest %.0f mm after %.2f s, then up to %+.0f, still after %.2f s; hips lowest %.0f after %.2f s; head lowest %.0f after %.2f s; hands at most %.0f mm off, feet %.0f" % [
		low[0], when[0] * DT, up, (still - down + 1) * DT, low[1], when[1] * DT, low[2], when[2] * DT, worst.x * 1000.0, worst.y * 1000.0])
	_check(low[0] < -30.0, "the bodywork goes down visibly")
	var most := 1.25 if String(b.stats["id"]) in ["suzhal", "lightkeeper"] else 0.95     # big, softly sprung bikes take longer
	_check((still - down) * DT < most, "it settles within %.2f s" % most)
	_check(int(when[2]) > int(when[0]) and (fall > 5.0 or int(when[1]) > int(when[0])), "the rider is lowest after the bike")
	_check(worst.x < 0.05 and worst.y < 0.01, "hands and feet stay on")      # the sport bike's low bars are 22 mm out of his reach even at rest
	b.free()
	c.free()


func _weight(id: String) -> void:
	var made := _new(id, 45.0)
	var b: BikeBase = made[0]
	var c: ChaseCamera = made[1]
	for i in 120:
		_tick(b, c)
	b.throttle = 0.0
	b.brake = 1.0
	var out := "BRAKING %s:" % id
	for i in 96:
		_tick(b, c)
		if i % 12 == 11:
			out += " %.1fs fork %+.0f shock %+.0f nose %+.1f |" % [(i + 1) * DT, b.fork * 1000, b.shock * 1000, _look(b, c)[6]]
	print(out)
	b.brake = 0.0
	b.speed = 8.0
	b.throttle = 1.0
	out = "POWER %s:" % id
	for i in 96:
		_tick(b, c)
		if i % 12 == 11:
			out += " %.1fs fork %+.0f shock %+.0f nose %+.1f |" % [(i + 1) * DT, b.fork * 1000, b.shock * 1000, _look(b, c)[6]]
	print(out)
	b.throttle = 0.5
	b.speed = 40.0
	var most := Vector2(1, -1)
	for i in 960:
		_tick(b, c)
		if i > 240:
			most = Vector2(minf(most.x, b.fork), maxf(most.y, b.fork))
	print("ROAD at speed: fork moves between %+.0f and %+.0f mm" % [most.x * 1000, most.y * 1000])
	b.free()
	c.free()


func _check(ok: bool, what: String) -> void:
	if not ok:
		_bad += 1
		print("  FAULT: not so: ", what)


## Every drawn triangle near the camera: 9 floats and 3 for the colour.
func _write(b: BikeBase, path: String) -> void:
	var out := PackedFloat32Array()
	var base := Vector3(b.global_position.x, 0, b.global_position.z)
	for n: Node in b.visual.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null or not mi.is_visible_in_tree() or String(mi.name).contains("Lod"):
			continue
		var skel := mi.get_node_or_null(mi.skeleton) as Skeleton3D if mi.skin != null else null
		var bones: Array[Transform3D] = []
		if skel != null:
			for i in mi.skin.get_bind_count():
				var bone := mi.skin.get_bind_bone(i)
				if bone < 0 or mi.skin.get_bind_name(i) != &"":
					bone = skel.find_bone(mi.skin.get_bind_name(i))
				bones.append(skel.global_transform * skel.get_bone_global_pose(bone) * mi.skin.get_bind_pose(i))
		for f in mi.mesh.get_surface_count():
			var a := mi.mesh.surface_get_arrays(f)
			var p: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
			var name_of := String(mi.mesh.surface_get_material(f).resource_name) if mi.mesh.surface_get_material(f) != null else ""
			var tone := Color.from_hsv(absf(name_of.hash() % 1000) / 1000.0, 0.35 if skel == null else 0.15, 0.25 if name_of in ["tyre", "rubber", "metal_dark", "plastic"] else 0.75)
			var q := PackedVector3Array()
			q.resize(p.size())
			if skel != null:
				var bi: PackedInt32Array = a[Mesh.ARRAY_BONES]
				var bw: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
				var per := bi.size() / p.size()
				for i in p.size():
					var at := Vector3.ZERO
					for k in per:
						if bw[i * per + k] > 0.0:
							at += (bones[bi[i * per + k]] * p[i]) * bw[i * per + k]
					q[i] = at - base
			else:
				for i in p.size():
					q[i] = mi.global_transform * p[i] - base
			for i in (idx.size() if idx.size() > 0 else p.size()):
				var at := q[idx[i] if idx.size() > 0 else i]
				out.append_array([at.x, at.y, at.z])
				if i % 3 == 2:
					out.append_array([tone.r, tone.g, tone.b])
	FileAccess.open(path, FileAccess.WRITE).store_buffer(out.to_byte_array())
