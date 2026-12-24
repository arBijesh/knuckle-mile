class_name BikeMeshes
extends RefCounted
## Procedural fallback bike and rider, original designs, used when no km_* GLB is present.
## Every part is one ArrayMesh with a surface per material name, cached and shared by all bikes.

const AXLE_F := Vector3(0, 0.305, -0.72)
const AXLE_R := Vector3(0, 0.315, 0.69)
const HEAD := Vector3(0, 0.90, -0.40)      ## steering head
const RAKE := 0.49
const TORSO := 0.50
const SHOULDER := 0.185
const HIP := 0.095
const ARM := Vector2(0.285, 0.265)
const LEG := Vector2(0.425, 0.42)

static var _cache: Dictionary = {}


## Collects triangles per material name.
class Kit:
	var v: Dictionary = {}
	var n: Dictionary = {}
	var i: Dictionary = {}

	func add(mat: String, verts: PackedVector3Array, norms: PackedVector3Array, idx: PackedInt32Array) -> void:
		if not v.has(mat):
			v[mat] = PackedVector3Array()
			n[mat] = PackedVector3Array()
			i[mat] = PackedInt32Array()
		var base: int = v[mat].size()
		v[mat].append_array(verts)
		n[mat].append_array(norms)
		var shifted := PackedInt32Array()
		shifted.resize(idx.size())
		for k in idx.size():
			shifted[k] = idx[k] + base
		i[mat].append_array(shifted)

	func prim(mat: String, mesh: PrimitiveMesh, xf: Transform3D) -> void:
		var a := mesh.get_mesh_arrays()
		var verts: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var norms: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		var nb := xf.basis.inverse().transposed()
		for k in verts.size():
			verts[k] = xf * verts[k]
			norms[k] = (nb * norms[k]).normalized()
		add(mat, verts, norms, a[Mesh.ARRAY_INDEX])

	func _tris(verts: PackedVector3Array, norms: PackedVector3Array, idx: PackedInt32Array, a: int, b: int, c: int) -> void:
		# Godot front faces wind clockwise.
		var face := (verts[b] - verts[a]).cross(verts[c] - verts[a])
		if face.dot(norms[a] + norms[b] + norms[c]) > 0.0:
			idx.append(a); idx.append(c); idx.append(b)
		else:
			idx.append(a); idx.append(b); idx.append(c)

	## Rows of points; closed wraps each row. Normals point away from the row centres (or ref).
	func grid(mat: String, rows: Array[PackedVector3Array], closed := true, xf := Transform3D.IDENTITY, ref := Vector3.INF) -> void:
		var w := rows[0].size()
		var r := rows.size()
		var verts := PackedVector3Array()
		var norms := PackedVector3Array()
		var idx := PackedInt32Array()
		var centre := PackedVector3Array()
		for row in rows:
			var c := Vector3.ZERO
			for p in row:
				c += p / w
			centre.append(c)
		for j in r:
			var mid := centre[j] if ref == Vector3.INF else ref
			for k in w:
				var kp := (k + 1) % w if closed else mini(k + 1, w - 1)
				var km := (k - 1 + w) % w if closed else maxi(k - 1, 0)
				var du := rows[j][kp] - rows[j][km]
				var dv := rows[mini(j + 1, r - 1)][k] - rows[maxi(j - 1, 0)][k]
				var nn := du.cross(dv)
				var out := rows[j][k] - mid
				if out.length_squared() < 1e-10:      # cap centre
					nn = rows[0][0] - centre[mini(2, r - 1)] if j == 0 else rows[r - 1][0] - centre[maxi(r - 3, 0)]
				elif nn.length_squared() < 1e-14:
					nn = out
				elif nn.dot(out) < 0.0:
					nn = -nn
				verts.append(xf * rows[j][k])
				norms.append((xf.basis * nn).normalized())
		for j in r - 1:
			for k in (w if closed else w - 1):
				var a := j * w + k
				var b := j * w + (k + 1) % w
				_tris(verts, norms, idx, a, b, a + w)
				_tris(verts, norms, idx, b, b + w, a + w)
		add(mat, verts, norms, idx)

	static func ring(sides: int, w: float, top: float, bot: float, e: float) -> PackedVector2Array:
		var out := PackedVector2Array()
		for k in sides:
			var a := TAU * k / sides
			var c := cos(a)
			var q := sin(a)
			out.append(Vector2(w * signf(c) * pow(absf(c), 2.0 / e),
				(top if q > 0.0 else bot) * signf(q) * pow(absf(q), 2.0 / e)))
		return out

	func _loft(mat: String, rings: Array[PackedVector3Array], mids: PackedVector3Array, xf: Transform3D) -> void:
		var cap0 := PackedVector3Array()
		var cap1 := PackedVector3Array()
		for k in rings[0].size():
			cap0.append(mids[0])
			cap1.append(mids[-1])
		rings.push_front(cap0)
		rings.append(cap1)
		grid(mat, rings, true, xf)

	## Sections along Z: [z, y, half_width, top, bottom, exponent, x_offset]. Ends are capped.
	func loft_z(mat: String, sec: Array, xf := Transform3D.IDENTITY, sides := 28) -> void:
		var rows: Array[PackedVector3Array] = []
		var mids := PackedVector3Array()
		for q: Array in sec:
			var ox: float = q[6] if q.size() > 6 else 0.0
			var row := PackedVector3Array()
			for p in ring(sides, q[2], q[3], q[4], q[5]):
				row.append(Vector3(p.x + ox, q[1] + p.y, q[0]))
			rows.append(row)
			mids.append(Vector3(ox, q[1], q[0]))
		_loft(mat, rows, mids, xf)

	## Sections along Y: [y, half_width, front(-z), back(+z), exponent, z_offset, x_offset].
	func loft_y(mat: String, sec: Array, xf := Transform3D.IDENTITY, sides := 24) -> void:
		var rows: Array[PackedVector3Array] = []
		var mids := PackedVector3Array()
		for q: Array in sec:
			var oz: float = q[5] if q.size() > 5 else 0.0
			var ox: float = q[6] if q.size() > 6 else 0.0
			var row := PackedVector3Array()
			for p in ring(sides, q[1], q[2], q[3], q[4]):
				row.append(Vector3(p.x + ox, q[0], -p.y + oz))
			rows.append(row)
			mids.append(Vector3(ox, q[0], oz))
		_loft(mat, rows, mids, xf)

	## Round pipe through points, smoothed with a cubic curve.
	func tube(mat: String, pts: Array, radius: float, sides := 10, end_radius := -1.0, smooth := 5) -> void:
		var path := PackedVector3Array()
		if pts.size() < 3:
			path = PackedVector3Array(pts)
		else:
			for j in pts.size() - 1:
				var a: Vector3 = pts[j]
				var p0: Vector3 = pts[maxi(j - 1, 0)]
				var p3: Vector3 = pts[mini(j + 2, pts.size() - 1)]
				for q in smooth:
					path.append(a.cubic_interpolate(pts[j + 1], p0, p3, float(q) / smooth))
			path.append(pts[-1])
		var rows: Array[PackedVector3Array] = []
		var side := Vector3.ZERO
		for j in path.size():
			var dir := (path[mini(j + 1, path.size() - 1)] - path[maxi(j - 1, 0)]).normalized()
			if side == Vector3.ZERO:
				side = dir.cross(Vector3.UP if absf(dir.y) < 0.9 else Vector3.RIGHT)
			side = (side - dir * side.dot(dir)).normalized()
			var other := dir.cross(side)
			var rad := radius if end_radius < 0.0 else lerpf(radius, end_radius, float(j) / (path.size() - 1))
			var row := PackedVector3Array()
			for k in sides:
				var a := TAU * k / sides
				row.append(path[j] + (side * cos(a) + other * sin(a)) * rad)
			rows.append(row)
		_loft(mat, rows, path, Transform3D.IDENTITY)

	## Surface of revolution about X. profile = [Vector2(x, radius)...].
	func lathe(mat: String, profile: Array, segs := 40, xf := Transform3D.IDENTITY) -> void:
		var centre := Vector2.ZERO
		for p: Vector2 in profile:
			centre += p / profile.size()
		var verts := PackedVector3Array()
		var norms := PackedVector3Array()
		var idx := PackedInt32Array()
		var w := profile.size()
		for j in segs + 1:
			var a := TAU * j / segs
			for k in w:
				var p: Vector2 = profile[k]
				var t: Vector2 = profile[mini(k + 1, w - 1)] - profile[maxi(k - 1, 0)]
				var q := Vector2(-t.y, t.x).normalized()
				if q.dot(p - centre) < 0.0:
					q = -q
				verts.append(xf * Vector3(p.x, p.y * cos(a), p.y * sin(a)))
				norms.append((xf.basis * Vector3(q.x, q.y * cos(a), q.y * sin(a))).normalized())
		for j in segs:
			for k in w - 1:
				var a := j * w + k
				_tris(verts, norms, idx, a, a + 1, a + w)
				_tris(verts, norms, idx, a + 1, a + w + 1, a + w)
		add(mat, verts, norms, idx)

	## Flat ring with thickness, for discs and sprockets.
	func disc(mat: String, x: float, r0: float, r1: float, thick := 0.0025) -> void:
		for q: float in [-1.0, 1.0]:
			var xx := x + q * thick
			lathe(mat, [Vector2(xx, r0), Vector2(xx + q * 0.0001, (r0 + r1) * 0.5), Vector2(xx, r1 - 0.001), Vector2(x, r1)], 40)

	## Box with rounded edges.
	func rbox(mat: String, size: Vector3, xf: Transform3D, e := 7.0) -> void:
		var q := size * 0.5
		var b := minf(minf(q.x, q.y), q.z) * 0.3
		loft_z(mat, [[-q.z, 0.0, q.x - b, q.y - b, q.y - b, e], [-q.z + b, 0.0, q.x, q.y, q.y, e],
			[q.z - b, 0.0, q.x, q.y, q.y, e], [q.z, 0.0, q.x - b, q.y - b, q.y - b, e]], xf, 24)

	func cyl(mat: String, a: Vector3, b: Vector3, r: float, r2 := -1.0, sides := 16) -> void:
		tube(mat, [a, b], r, sides, r2)

	func commit(into := Transform3D.IDENTITY) -> ArrayMesh:
		var mesh := ArrayMesh.new()
		for mat: String in v:
			var vv: PackedVector3Array = into * (v[mat] as PackedVector3Array)
			var nv: PackedVector3Array = Transform3D(into.basis, Vector3.ZERO) * (n[mat] as PackedVector3Array)
			var a := []
			a.resize(Mesh.ARRAY_MAX)
			a[Mesh.ARRAY_VERTEX] = vv
			a[Mesh.ARRAY_NORMAL] = nv
			a[Mesh.ARRAY_INDEX] = i[mat]
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
			mesh.surface_set_name(mesh.get_surface_count() - 1, mat)
		return mesh


static func _at(p: Vector3, e := Vector3.ZERO) -> Transform3D:
	return Transform3D(Basis.from_euler(e), p)


## ---- bike -----------------------------------------------------------------------------------

## Keys: Body, Fork, WheelF, WheelR, LightHead, LightBrake (meshes), fork_xf, anchors.
static func bike(engine: String) -> Dictionary:
	var sport := engine != "twin"
	var key := "sport" if sport else "roadster"
	if _cache.has(key):
		return _cache[key]
	var fork_xf := Transform3D(Basis(Vector3.RIGHT, RAKE), HEAD)
	var out := {
		"Body": _body(sport), "Fork": _fork(sport, fork_xf),
		"WheelF": _wheel(0.305, 0.060, true), "WheelR": _wheel(0.315, 0.092, false),
		"fork_xf": fork_xf,
	}
	var lamp := Kit.new()
	if sport:
		for q: float in [-1.0, 1.0]:
			lamp.loft_z("light_head", [[-0.812, 0.812, 0.026, 0.007, 0.007, 2.4, q * 0.055], [-0.785, 0.818, 0.045, 0.014, 0.014, 2.6, q * 0.078], [-0.72, 0.824, 0.04, 0.014, 0.014, 2.6, q * 0.10]])
	else:
		lamp.loft_z("light_head", [[-0.665, 0.90, 0.045, 0.045, 0.045, 2.0], [-0.655, 0.90, 0.074, 0.074, 0.074, 2.0], [-0.62, 0.90, 0.078, 0.078, 0.078, 2.0]])
	out["LightHead"] = lamp.commit()
	var tail := Kit.new()
	var tz := 0.892 if sport else 0.815
	var ty := 0.962 if sport else 0.785
	tail.loft_z("light_brake", [[tz - 0.03, ty, 0.055, 0.017, 0.017, 3.0], [tz, ty, 0.052, 0.015, 0.015, 3.0], [tz + 0.006, ty, 0.04, 0.009, 0.009, 3.0]])
	out["LightBrake"] = tail.commit()
	var grip := Vector3(0.300, 0.945, -0.330) if sport else Vector3(0.355, 1.042, -0.245)
	var peg := Vector3(0.195, 0.40, 0.27) if sport else Vector3(0.215, 0.36, 0.06)
	var flip := Vector3(-1, 1, 1)
	out["anchors"] = {"GripL": grip * flip, "GripR": grip, "PegL": peg * flip, "PegR": peg,
		"Seat": Vector3(0, 0.825, 0.30) if sport else Vector3(0, 0.765, 0.27)}
	_cache[key] = out
	return out


static func _wheel(r: float, half: float, front: bool) -> ArrayMesh:
	var k := Kit.new()
	var rim := r - half * 1.05
	var tyre: Array = [Vector2(-half * 0.82, rim)]
	for j in 13:
		var a := lerpf(-1.25, 1.25, j / 12.0)
		var crown := (cos(a) - cos(1.25)) / (1.0 - cos(1.25))
		tyre.append(Vector2(sin(a) / sin(1.25) * half, rim + (r - rim) * (0.28 + 0.72 * crown)))
	tyre.append(Vector2(half * 0.82, rim))
	k.lathe("rubber", tyre, 56)
	for j in 26:           # tread sipes
		for q: float in [-1.0, 1.0]:
			var turn := Basis(Vector3.RIGHT, TAU * (j + (0.5 if q > 0.0 else 0.0)) / 26.0)
			k.rbox("tread", Vector3(half * 0.7, 0.004, 0.007), Transform3D(turn * Basis(Vector3.BACK, -q * 0.62) * Basis(Vector3.UP, q * 0.6),
				turn * Vector3(q * half * 0.56, r - half * 0.185, 0)))
	var w := half * 0.80
	k.lathe("rim", [Vector2(-w, rim + 0.012), Vector2(-w, rim - 0.006), Vector2(-w * 0.7, rim - 0.016), Vector2(0, rim - 0.024),
		Vector2(w * 0.7, rim - 0.016), Vector2(w, rim - 0.006), Vector2(w, rim + 0.012)], 48)
	for q: float in [-1.0, 1.0]:
		k.lathe("paint_secondary", [Vector2(q * w, rim + 0.009), Vector2(q * (w + 0.0025), rim + 0.004), Vector2(q * w, rim - 0.001)], 48)
	for j in 5:            # paired cast spokes
		for q: float in [-0.17, 0.17]:
			var a := TAU * j / 5.0
			k.tube("rim", [Vector3(0, cos(a), sin(a)) * 0.032, Vector3(0, cos(a + q * 0.6), sin(a + q * 0.6)) * rim * 0.55,
				Vector3(0, cos(a + q), sin(a + q)) * (rim - 0.012)], 0.0135, 8, 0.010, 4)
	k.cyl("metal", Vector3(-half * 0.95, 0, 0), Vector3(half * 0.95, 0, 0), 0.036, -1.0, 20)
	k.cyl("dark_metal", Vector3(-half * 1.35, 0, 0), Vector3(half * 1.35, 0, 0), 0.014)
	var dr := 0.155 if front else 0.11
	for q: float in ([-1.0, 1.0] if front else [1.0]):
		k.disc("disc", q * half, dr * 0.70, dr)
		for j in 6:
			var a := TAU * j / 6.0
			k.cyl("dark_metal", Vector3(q * half, cos(a) * 0.03, sin(a) * 0.03), Vector3(q * half, cos(a + 0.2) * dr * 0.74, sin(a + 0.2) * dr * 0.74), 0.006, -1.0, 6)
	if not front:
		var sx := -half * 1.12
		k.disc("metal", sx, 0.055, 0.098, 0.003)
		for j in 5:
			var a := TAU * j / 5.0
			k.cyl("metal", Vector3(sx, 0, 0), Vector3(sx, cos(a) * 0.06, sin(a) * 0.06), 0.009, -1.0, 6)
	return k.commit()


## Built in bike space, then moved into the steering frame.
static func _fork(sport: bool, xf: Transform3D) -> ArrayMesh:
	var k := Kit.new()
	var axis := (HEAD - AXLE_F).normalized()
	for q: float in [-1.0, 1.0]:
		var bottom := AXLE_F + Vector3(q * 0.098, 0, 0)
		var top := bottom + axis * 0.66
		k.cyl("fork_tube" if sport else "dark_metal", bottom + axis * 0.27, top, 0.0265)
		k.cyl("chrome", bottom + axis * 0.05, bottom + axis * 0.29, 0.0205)
		k.rbox("dark_metal", Vector3(0.042, 0.10, 0.055), Transform3D(xf.basis, bottom + axis * 0.02))
		k.cyl("metal", top, top + axis * 0.012, 0.017)
		k.rbox("caliper", Vector3(0.042, 0.095, 0.045), Transform3D(xf.basis * Basis(Vector3.RIGHT, 0.5), AXLE_F + Vector3(q * 0.066, 0.06, 0.125)))
		k.tube("rubber", [AXLE_F + Vector3(q * 0.09, 0.10, 0.12), bottom + axis * 0.25 + Vector3(q * 0.02, 0, 0.05), top - axis * 0.12 + Vector3(-q * 0.02, 0, 0.03)], 0.0045, 6)
		k.rbox("paint_primary", Vector3(0.012, 0.15, 0.06), Transform3D(xf.basis, AXLE_F + axis * 0.215 + Vector3(q * 0.075, 0, 0.015)))
	for y: float in [0.42, 0.62]:
		k.rbox("dark_metal", Vector3(0.265, 0.026, 0.066), Transform3D(xf.basis, AXLE_F + axis * y))
	k.cyl("dark_metal", AXLE_F + Vector3(-0.105, 0, 0), AXLE_F + Vector3(0.105, 0, 0), 0.012)
	_guard(k, AXLE_F, 0.318, 0.074, 0.055, -0.75, 1.15)
	if sport:
		for q: float in [-1.0, 1.0]:
			var clip := AXLE_F + axis * 0.585 + Vector3(q * 0.098, 0, 0)
			var tip := Vector3(q * 0.365, 0.925, -0.305)
			k.cyl("dark_metal", clip, clip + axis * 0.035, 0.034)
			k.cyl("dark_metal", clip + axis * 0.015, tip, 0.0115)
			_grip(k, clip.lerp(tip, 0.50), tip, q)
	else:
		k.tube("chrome", [Vector3(-0.40, 1.03, -0.22), Vector3(-0.27, 1.06, -0.29), Vector3(-0.10, 0.99, -0.37), Vector3(0.10, 0.99, -0.37), Vector3(0.27, 1.06, -0.29), Vector3(0.40, 1.03, -0.22)], 0.0115)
		var crown := AXLE_F + axis * 0.64
		for q: float in [-1.0, 1.0]:
			k.cyl("dark_metal", crown + Vector3(q * 0.05, 0, 0), Vector3(q * 0.06, 0.99, -0.37), 0.016)
			_grip(k, Vector3(q * 0.30, 1.052, -0.275), Vector3(q * 0.405, 1.028, -0.217), q)
			k.loft_z("dark_metal", [[-0.03, 0, 0.03, 0.03, 0.03, 2.0], [0.0, 0, 0.038, 0.038, 0.038, 2.0], [0.02, 0, 0.038, 0.038, 0.038, 2.0]], _at(Vector3(q * 0.045, 1.02, -0.45), Vector3(-0.9, 0, 0)))
		k.loft_z("paint_primary", [[-0.635, 0.90, 0.083, 0.083, 0.083, 2.0], [-0.62, 0.90, 0.088, 0.088, 0.088, 2.0], [-0.55, 0.90, 0.08, 0.08, 0.08, 2.0], [-0.49, 0.90, 0.045, 0.045, 0.045, 2.0]])
		k.loft_z("chrome", [[-0.648, 0.90, 0.086, 0.086, 0.086, 2.0], [-0.640, 0.90, 0.092, 0.092, 0.092, 2.0], [-0.630, 0.90, 0.088, 0.088, 0.088, 2.0]])
	return k.commit(xf.affine_inverse())


## Curved mudguard over a wheel, from angle a0 (front) to a1 (rear).
static func _guard(k: Kit, c: Vector3, r: float, half: float, drop: float, a0: float, a1: float) -> void:
	var rows: Array[PackedVector3Array] = []
	for j in 15:
		var a := lerpf(a0, a1, j / 14.0)
		var taper := 1.0 - pow(absf(j / 7.0 - 1.0), 4.0) * 0.45
		var row := PackedVector3Array()
		for m in 9:
			var b := lerpf(-1.25, 1.25, m / 8.0)
			var rr := r - (1.0 - cos(b)) * drop
			row.append(c + Vector3(sin(b) * half * taper, cos(a) * rr, sin(a) * rr))
		rows.append(row)
	k.grid("paint_primary", rows, false, Transform3D.IDENTITY, c)


static func _grip(k: Kit, a: Vector3, b: Vector3, q: float) -> void:
	var fwd := Vector3(0, -0.005, -0.045)
	k.cyl("rubber", a, b, 0.0175)
	k.cyl("metal", b, b + (b - a).normalized() * 0.022, 0.017)
	k.tube("metal", [a + fwd * 0.4, a.lerp(b, 0.3) + fwd * 1.1, b + fwd * 1.25 + Vector3(q * 0.01, 0, 0)], 0.0055, 6)
	k.rbox("dark_metal", Vector3(0.03, 0.035, 0.04), _at(a))
	k.rbox("dark_metal", Vector3(0.04, 0.04, 0.045), _at(a.lerp(b, -0.12) + Vector3(0, 0.035, -0.035)))


static func _engine(k: Kit, sport: bool) -> void:
	k.rbox("engine", Vector3(0.30, 0.22, 0.40), _at(Vector3(0, 0.345, 0.0)), 5.0)
	k.rbox("dark_metal", Vector3(0.24, 0.10, 0.34), _at(Vector3(0, 0.215, 0.0)), 5.0)
	for q: float in [-1.0, 1.0]:
		var face := Basis(Vector3.UP, q * PI / 2)
		k.loft_z("metal", [[-0.022, 0, 0.085, 0.085, 0.085, 2.0], [0.004, 0, 0.098, 0.098, 0.098, 2.0], [0.022, 0, 0.088, 0.088, 0.088, 2.0]], Transform3D(face, Vector3(q * 0.162, 0.345, 0.085)))
		k.loft_z("dark_metal", [[-0.02, 0, 0.05, 0.05, 0.05, 2.0], [0.004, 0, 0.062, 0.062, 0.062, 2.0], [0.016, 0, 0.054, 0.054, 0.054, 2.0]], Transform3D(face, Vector3(q * 0.162, 0.33, -0.105)))
		for j in 6:
			var a := TAU * j / 6.0
			var p := Vector3(q * 0.17, 0.345 + cos(a) * 0.083, 0.085 + sin(a) * 0.083)
			k.cyl("chrome", p, p + Vector3(q * 0.014, 0, 0), 0.006, -1.0, 6)
	# Finned cylinders: a leaning inline block, or a V.
	for bank: Vector2 in ([Vector2(-0.42, 0.33)] if sport else [Vector2(-0.62, 0.17), Vector2(0.42, 0.17)]):
		var xf := _at(Vector3(0, 0.42, -0.06 if sport else 0.0), Vector3(bank.x, 0, 0))
		for j in 9:
			k.rbox("engine", Vector3(bank.y + 0.02, 0.009, 0.185), xf * _at(Vector3(0, 0.06 + j * 0.019, 0)), 5.0)
		k.rbox("dark_metal", Vector3(bank.y - 0.02, 0.19, 0.155), xf * _at(Vector3(0, 0.135, 0)), 4.0)
		k.rbox("metal", Vector3(bank.y, 0.06, 0.17), xf * _at(Vector3(0, 0.255, 0)), 4.0)


static func _body(sport: bool) -> ArrayMesh:
	var k := Kit.new()
	_engine(k, sport)
	for q: float in [-1.0, 1.0]:
		if sport:
			k.tube("frame", [Vector3(q * 0.05, 0.86, -0.38), Vector3(q * 0.155, 0.76, -0.22), Vector3(q * 0.165, 0.62, 0.06), Vector3(q * 0.13, 0.46, 0.21), Vector3(q * 0.12, 0.33, 0.22)], 0.030, 12)
		else:
			k.tube("frame", [Vector3(q * 0.03, 0.84, -0.38), Vector3(q * 0.09, 0.50, -0.31), Vector3(q * 0.12, 0.18, -0.20), Vector3(q * 0.12, 0.16, 0.18), Vector3(q * 0.12, 0.40, 0.27), Vector3(q * 0.10, 0.70, 0.24)], 0.0175)
			k.tube("frame", [Vector3(q * 0.03, 0.84, -0.36), Vector3(q * 0.08, 0.72, 0.0), Vector3(q * 0.11, 0.70, 0.30), Vector3(q * 0.10, 0.74, 0.62)], 0.0165)
			_shock(k, Vector3(q * 0.145, 0.345, 0.62), Vector3(q * 0.125, 0.71, 0.52))
		k.tube("frame", [Vector3(q * 0.09, 0.52, 0.24), Vector3(q * 0.10, 0.66, 0.42), Vector3(q * 0.06, 0.80 if sport else 0.72, 0.62)], 0.0125)
		k.tube("metal" if sport else "frame", [Vector3(q * 0.10, 0.40, 0.20), Vector3(q * 0.125, 0.385, 0.42), Vector3(q * 0.122, 0.317, 0.71)], 0.024, 12, 0.019)
		k.rbox("dark_metal", Vector3(0.012, 0.05, 0.07), _at(Vector3(q * 0.145, 0.316, 0.69)))
		var peg := Vector3(q * 0.15, 0.40, 0.27) if sport else Vector3(q * 0.17, 0.36, 0.06)
		k.cyl("rubber", peg, peg + Vector3(q * 0.085, 0.004, 0.0), 0.0125, -1.0, 10)
		k.tube("metal", [peg + Vector3(-q * 0.01, 0, 0), peg + Vector3(-q * 0.025, 0.10, -0.01), peg + Vector3(-q * 0.03, 0.17, 0.02)], 0.011, 8)
		k.tube("dark_metal", [peg + Vector3(0, -0.02, 0), peg + Vector3(q * 0.01, -0.035, -0.10), peg + Vector3(q * 0.04, -0.02, -0.14)], 0.006, 6)
		k.tube("rubber", [Vector3(q * 0.16, 0.90, -0.40), Vector3(q * 0.12, 0.82, -0.44), Vector3(q * 0.06, 0.72, -0.30), Vector3(q * 0.09, 0.56, -0.12)], 0.0045, 6)
	if sport:
		_shock(k, Vector3(0, 0.36, 0.27), Vector3(0, 0.66, 0.20))
	var cx := -0.103
	k.tube("chain", [Vector3(cx, 0.375, 0.10), Vector3(cx, 0.385, 0.40), Vector3(cx, 0.412, 0.69)], 0.008, 6)
	k.tube("chain", [Vector3(cx, 0.295, 0.10), Vector3(cx, 0.262, 0.40), Vector3(cx, 0.218, 0.69)], 0.008, 6)
	k.rbox("dark_metal", Vector3(0.028, 0.012, 0.36), _at(Vector3(cx, 0.43, 0.45), Vector3(-0.06, 0, 0)))
	if sport:
		_sport_skin(k)
	else:
		_roadster_skin(k)
	return k.commit()


static func _shock(k: Kit, a: Vector3, b: Vector3) -> void:
	k.cyl("chrome", a, b, 0.010)
	k.cyl("dark_metal", a.lerp(b, 0.62), b, 0.021)
	var dir := (b - a).normalized()
	var u := dir.cross(Vector3.RIGHT).normalized()
	var w := dir.cross(u)
	var pts: Array = []
	for j in 57:
		var ang := j * TAU / 8.0
		pts.append(a.lerp(b, 0.10 + 0.62 * j / 56.0) + (u * cos(ang) + w * sin(ang)) * 0.030)
	k.tube("spring", pts, 0.0052, 6, -1.0, 1)


static func _sport_skin(k: Kit) -> void:
	k.loft_z("paint_primary", [[-0.36, 0.885, 0.07, 0.035, 0.08, 2.6], [-0.33, 0.895, 0.125, 0.065, 0.12, 2.7], [-0.24, 0.90, 0.165, 0.092, 0.16, 2.6],
		[-0.12, 0.89, 0.175, 0.098, 0.17, 2.5], [0.0, 0.865, 0.155, 0.088, 0.16, 2.4], [0.08, 0.84, 0.115, 0.066, 0.13, 2.3], [0.14, 0.815, 0.085, 0.035, 0.09, 2.3], [0.155, 0.81, 0.06, 0.015, 0.05, 2.3]])
	k.loft_z("paint_secondary", [[-0.30, 0.903, 0.045, 0.082, 0.01, 2.2], [-0.24, 0.905, 0.05, 0.0905, 0.01, 2.2], [-0.12, 0.895, 0.052, 0.0965, 0.01, 2.2], [0.0, 0.87, 0.045, 0.0865, 0.01, 2.2], [0.06, 0.85, 0.035, 0.074, 0.01, 2.2]])
	k.loft_y("metal", [[0.985, 0.036, 0.036, 0.036, 2.0, -0.20], [0.997, 0.034, 0.034, 0.034, 2.0, -0.20], [1.001, 0.024, 0.024, 0.024, 2.0, -0.20]])
	k.loft_z("seat", [[0.12, 0.79, 0.06, 0.025, 0.03, 2.8], [0.17, 0.79, 0.09, 0.035, 0.04, 3.0], [0.30, 0.79, 0.135, 0.035, 0.05, 3.2], [0.44, 0.805, 0.145, 0.038, 0.05, 3.2], [0.50, 0.835, 0.13, 0.045, 0.05, 3.0], [0.52, 0.85, 0.10, 0.03, 0.04, 2.8]])
	k.loft_z("paint_primary", [[0.36, 0.755, 0.13, 0.03, 0.06, 2.8], [0.46, 0.80, 0.142, 0.06, 0.07, 2.8], [0.56, 0.86, 0.13, 0.065, 0.065, 2.7], [0.70, 0.91, 0.10, 0.055, 0.05, 2.7], [0.84, 0.95, 0.07, 0.036, 0.036, 2.8], [0.885, 0.962, 0.06, 0.022, 0.024, 2.8]])
	k.loft_z("paint_secondary", [[0.52, 0.905, 0.045, 0.012, 0.03, 2.4], [0.60, 0.925, 0.05, 0.014, 0.03, 2.4], [0.72, 0.955, 0.04, 0.0125, 0.03, 2.4], [0.84, 0.978, 0.022, 0.009, 0.02, 2.4]])
	# Nose, intake, screen.
	k.loft_z("paint_primary", [[-0.835, 0.79, 0.03, 0.012, 0.02, 2.4], [-0.80, 0.80, 0.10, 0.040, 0.045, 2.5], [-0.72, 0.825, 0.165, 0.065, 0.085, 2.5], [-0.62, 0.845, 0.20, 0.075, 0.13, 2.5], [-0.52, 0.85, 0.212, 0.06, 0.17, 2.6], [-0.44, 0.84, 0.21, 0.03, 0.19, 2.8]])
	k.loft_z("dark_metal", [[-0.822, 0.765, 0.05, 0.012, 0.012, 3.0], [-0.80, 0.765, 0.07, 0.015, 0.015, 3.0], [-0.76, 0.76, 0.07, 0.01, 0.01, 3.0]])
	var rows: Array[PackedVector3Array] = []
	for j in 9:
		var t := j / 8.0
		var half := lerpf(0.105, 0.135, sin(t * PI * 0.75)) * (1.0 - pow(t, 6.0) * 0.45)
		var row := PackedVector3Array()
		for m in 13:
			var b := lerpf(-1.0, 1.0, m / 12.0)
			row.append(Vector3(b * half, 0.875 + t * 0.175 - b * b * 0.055 * (0.6 + t * 0.4), -0.70 + t * 0.30 + b * b * 0.10))
		rows.append(row)
	k.grid("glass", rows, false, Transform3D.IDENTITY, Vector3(0, 0.80, -0.40))
	for q: float in [-1.0, 1.0]:
		k.loft_z("paint_primary", [[-0.60, 0.70, 0.010, 0.10, 0.06, 2.6, q * 0.180], [-0.50, 0.66, 0.017, 0.17, 0.15, 3.0, q * 0.205], [-0.36, 0.60, 0.019, 0.20, 0.22, 3.2, q * 0.212],
			[-0.20, 0.54, 0.018, 0.17, 0.25, 3.0, q * 0.205], [-0.05, 0.47, 0.015, 0.11, 0.21, 2.8, q * 0.192], [0.08, 0.38, 0.008, 0.05, 0.13, 2.4, q * 0.178]])
		k.loft_z("paint_secondary", [[-0.47, 0.60, 0.010, 0.022, 0.022, 2.4, q * 0.2165], [-0.36, 0.545, 0.010, 0.034, 0.034, 2.4, q * 0.2235], [-0.20, 0.47, 0.010, 0.034, 0.034, 2.4, q * 0.2160], [-0.06, 0.40, 0.009, 0.020, 0.020, 2.4, q * 0.2010]])
		var mirror := _at(Vector3(q * 0.325, 1.01, -0.57), Vector3(0, q * 0.15, 0))
		k.tube("dark_metal", [Vector3(q * 0.17, 0.90, -0.60), Vector3(q * 0.25, 0.985, -0.60), Vector3(q * 0.29, 1.0, -0.585)], 0.009, 8)
		k.loft_z("paint_primary", [[-0.05, 0, 0.02, 0.012, 0.012, 2.3], [-0.03, 0, 0.055, 0.028, 0.028, 2.4], [0.0, 0, 0.065, 0.034, 0.034, 2.6]], mirror)
		k.loft_z("chrome", [[0.001, 0, 0.058, 0.029, 0.029, 2.6], [0.005, 0, 0.056, 0.027, 0.027, 2.6]], mirror)
	k.loft_z("paint_primary", [[-0.42, 0.27, 0.07, 0.04, 0.03, 2.6], [-0.34, 0.24, 0.13, 0.06, 0.06, 2.8], [-0.10, 0.205, 0.155, 0.06, 0.06, 3.0], [0.12, 0.20, 0.145, 0.05, 0.05, 3.0], [0.28, 0.225, 0.10, 0.03, 0.03, 2.8]])
	k.rbox("dark_metal", Vector3(0.30, 0.24, 0.035), _at(Vector3(0, 0.56, -0.37), Vector3(0.2, 0, 0)))
	for j in 4:            # headers into one silencer
		var hx := -0.12 + 0.08 * j
		k.tube("exhaust", [Vector3(hx, 0.58, -0.22), Vector3(hx * 1.05, 0.50, -0.31), Vector3(hx * 0.8, 0.30, -0.27), Vector3(hx * 0.4 + 0.03, 0.17, -0.05), Vector3(0.06, 0.165, 0.10)], 0.0165, 10)
	k.tube("exhaust", [Vector3(0.06, 0.165, 0.10), Vector3(0.10, 0.19, 0.24), Vector3(0.17, 0.33, 0.36), Vector3(0.185, 0.41, 0.44)], 0.025, 12)
	_can(k, Vector3(0.188, 0.42, 0.45), Vector3(0.205, 0.545, 0.80), 0.054, "exhaust")
	_plate(k, Vector3(0, 0.76, 0.90))


static func _roadster_skin(k: Kit) -> void:
	k.loft_z("paint_primary", [[-0.36, 0.86, 0.045, 0.03, 0.045, 2.3], [-0.33, 0.865, 0.095, 0.06, 0.07, 2.3], [-0.24, 0.87, 0.14, 0.095, 0.10, 2.3],
		[-0.12, 0.865, 0.155, 0.10, 0.11, 2.3], [0.0, 0.84, 0.14, 0.085, 0.10, 2.2], [0.09, 0.81, 0.095, 0.055, 0.075, 2.2], [0.14, 0.79, 0.05, 0.02, 0.04, 2.2]])
	k.loft_y("chrome", [[0.958, 0.036, 0.036, 0.036, 2.0, -0.18], [0.972, 0.034, 0.034, 0.034, 2.0, -0.18], [0.977, 0.022, 0.022, 0.022, 2.0, -0.18]])
	for q: float in [-1.0, 1.0]:
		k.loft_z("paint_secondary", [[-0.27, 0.865, 0.012, 0.028, 0.028, 2.2, q * 0.128], [-0.18, 0.86, 0.012, 0.042, 0.042, 2.2, q * 0.146], [-0.08, 0.85, 0.012, 0.040, 0.040, 2.2, q * 0.146], [0.03, 0.83, 0.010, 0.018, 0.018, 2.2, q * 0.124]])
		k.loft_z("paint_primary", [[0.10, 0.60, 0.012, 0.05, 0.05, 2.6, q * 0.125], [0.18, 0.60, 0.02, 0.085, 0.085, 2.8, q * 0.135], [0.30, 0.61, 0.014, 0.06, 0.05, 2.6, q * 0.128]])
		k.tube("chrome", [Vector3(q * 0.25, 1.05, -0.29), Vector3(q * 0.29, 1.15, -0.31), Vector3(q * 0.33, 1.19, -0.31)], 0.005, 6)
		k.loft_z("chrome", [[-0.02, 0, 0.03, 0.03, 0.03, 2.0], [0.0, 0, 0.048, 0.048, 0.048, 2.0], [0.008, 0, 0.046, 0.046, 0.046, 2.0]], _at(Vector3(q * 0.35, 1.20, -0.30)))
		k.cyl("amber", Vector3(q * 0.10, 0.75, 0.74), Vector3(q * 0.15, 0.75, 0.74), 0.018)
		var drop := 0.085 if q > 0.0 else 0.0      # two silencers, both on the right
		var z := 0.40 if q > 0.0 else 0.0
		k.tube("chrome", [Vector3(0.05, 0.59, -0.20 + z), Vector3(0.13, 0.58, -0.30 + z), Vector3(0.175, 0.42, -0.30 + z), Vector3(0.19, 0.27 + drop, -0.12 + z * 0.9), Vector3(0.195, 0.25 + drop, 0.20 + z * 0.4)], 0.021, 12)
		_can(k, Vector3(0.196, 0.25 + drop, 0.20 + z * 0.4), Vector3(0.21, 0.285 + drop, 0.78), 0.040, "chrome")
	k.loft_z("seat", [[0.08, 0.735, 0.07, 0.03, 0.02, 2.8], [0.15, 0.735, 0.11, 0.04, 0.03, 3.0], [0.30, 0.725, 0.135, 0.04, 0.03, 3.2], [0.43, 0.74, 0.14, 0.055, 0.04, 3.2], [0.60, 0.76, 0.12, 0.052, 0.04, 3.0], [0.68, 0.765, 0.08, 0.03, 0.03, 2.8]])
	_guard(k, Vector3(0, 0.36, 0.66), 0.352, 0.112, 0.07, -0.55, 1.25)
	k.rbox("dark_metal", Vector3(0.05, 0.05, 0.14), _at(Vector3(0, 0.765, 0.72)))
	k.loft_z("engine", [[-0.05, 0, 0.05, 0.05, 0.05, 2.0], [0.0, 0, 0.07, 0.07, 0.07, 2.0], [0.02, 0, 0.055, 0.055, 0.055, 2.0]], Transform3D(Basis(Vector3.UP, PI / 2), Vector3(-0.14, 0.60, 0.0)))
	_plate(k, Vector3(0, 0.62, 1.0))


static func _can(k: Kit, a: Vector3, b: Vector3, r: float, mat: String) -> void:
	var dir := (b - a).normalized()
	k.cyl(mat, a, a + dir * 0.07, r * 0.55, r, 24)
	k.cyl(mat, a + dir * 0.07, b, r, -1.0, 24)
	k.cyl("dark_metal", b, b + dir * 0.02, r * 0.98, r * 0.7, 24)
	k.cyl("tread", b + dir * 0.015, b + dir * 0.024, r * 0.45)
	k.cyl("dark_metal", a.lerp(b, 0.45), a.lerp(b, 0.45) + dir * 0.02, r * 1.05, -1.0, 24)


static func _plate(k: Kit, p: Vector3) -> void:
	k.tube("dark_metal", [p + Vector3(0, 0.10, -0.13), p + Vector3(0, 0.05, -0.05), p], 0.012, 8)
	k.rbox("plate", Vector3(0.17, 0.11, 0.006), _at(p + Vector3(0, -0.02, 0.012), Vector3(-0.25, 0, 0)))


## ---- rider ----------------------------------------------------------------------------------

## Parts hang along -Y from their upper joint; forward is -Z.
static func rider() -> Dictionary:
	if _cache.has("rider"):
		return _cache["rider"]
	var out := {}
	var k := Kit.new()
	k.loft_y("leather", [[-0.10, 0.10, 0.09, 0.10, 2.4], [-0.05, 0.155, 0.115, 0.14, 2.5], [0.03, 0.165, 0.115, 0.135, 2.5], [0.10, 0.15, 0.105, 0.115, 2.4], [0.16, 0.12, 0.09, 0.10, 2.3]])
	k.loft_y("leather_accent", [[0.092, 0.150, 0.105, 0.115, 2.4], [0.105, 0.156, 0.111, 0.121, 2.4], [0.118, 0.148, 0.103, 0.113, 2.4]])
	out["pelvis"] = k.commit()

	k = Kit.new()
	k.loft_y("leather", [[0.02, 0.12, 0.09, 0.10, 2.3], [0.08, 0.146, 0.105, 0.11, 2.4], [0.18, 0.156, 0.112, 0.115, 2.4], [0.30, 0.176, 0.125, 0.128, 2.5], [0.40, 0.186, 0.118, 0.132, 2.6], [0.47, 0.172, 0.095, 0.12, 2.5], [0.52, 0.12, 0.075, 0.095, 2.3], [0.555, 0.07, 0.062, 0.07, 2.1]])
	k.loft_y("leather_accent", [[0.405, 0.1885, 0.119, 0.1345, 2.6], [0.43, 0.1865, 0.1135, 0.1315, 2.6], [0.47, 0.1745, 0.0975, 0.1225, 2.5], [0.515, 0.1285, 0.0795, 0.1005, 2.35], [0.53, 0.10, 0.07, 0.088, 2.3]])
	k.loft_y("leather_white", [[0.372, 0.1865, 0.1215, 0.1335, 2.6], [0.385, 0.1885, 0.1215, 0.135, 2.6], [0.400, 0.1885, 0.1205, 0.135, 2.6]])
	k.loft_y("leather_accent", [[0.10, 0.03, 0.01, 0.022, 2.6, 0.095], [0.16, 0.055, 0.01, 0.025, 2.8, 0.095], [0.30, 0.075, 0.01, 0.024, 2.8, 0.108], [0.36, 0.08, 0.01, 0.022, 2.8, 0.115]])
	k.loft_y("leather", [[0.38, 0.04, 0.02, 0.015, 2.3, 0.115], [0.44, 0.065, 0.02, 0.034, 2.4, 0.108], [0.49, 0.068, 0.02, 0.042, 2.4, 0.090], [0.525, 0.05, 0.02, 0.034, 2.3, 0.076], [0.54, 0.02, 0.01, 0.015, 2.2, 0.07]])
	out["chest"] = k.commit()

	k = Kit.new()
	k.loft_y("leather", [[-0.05, 0.076, 0.072, 0.076, 2.1], [0.0, 0.070, 0.066, 0.070, 2.1], [0.06, 0.064, 0.062, 0.064, 2.1]])
	_helmet(k)
	out["head"] = k.commit()

	k = Kit.new()
	var u := ARM.x
	k.loft_y("leather", [[-u - 0.02, 0.040, 0.042, 0.042, 2.1], [-u, 0.046, 0.046, 0.048, 2.1], [-u * 0.6, 0.051, 0.052, 0.053, 2.1], [-u * 0.25, 0.058, 0.060, 0.060, 2.1], [0.0, 0.062, 0.062, 0.064, 2.1], [0.045, 0.045, 0.045, 0.047, 2.1], [0.06, 0.02, 0.02, 0.02, 2.1]])
	k.loft_y("leather_accent", [[-u * 0.42, 0.052, 0.054, 0.054, 2.2], [-u * 0.30, 0.062, 0.063, 0.063, 2.2], [0.0, 0.066, 0.066, 0.068, 2.2], [0.045, 0.049, 0.049, 0.051, 2.2], [0.064, 0.02, 0.02, 0.02, 2.2]])
	out["upper_arm"] = k.commit()

	k = Kit.new()
	var f := ARM.y
	k.loft_y("leather", [[-f + 0.03, 0.031, 0.030, 0.030, 2.1], [-f * 0.55, 0.042, 0.043, 0.043, 2.1], [-f * 0.2, 0.048, 0.049, 0.049, 2.1], [0.0, 0.046, 0.046, 0.050, 2.1], [0.035, 0.03, 0.03, 0.034, 2.1]])
	k.loft_y("armour", [[-0.075, 0.022, 0.01, 0.010, 2.3, 0.040], [-0.03, 0.034, 0.01, 0.018, 2.4, 0.042], [0.015, 0.030, 0.01, 0.016, 2.4, 0.040], [0.035, 0.014, 0.01, 0.008, 2.3, 0.034]])
	k.loft_y("glove", [[-f - 0.01, 0.030, 0.032, 0.032, 2.3], [-f + 0.015, 0.034, 0.035, 0.035, 2.3], [-f + 0.07, 0.042, 0.043, 0.043, 2.2], [-f + 0.09, 0.040, 0.041, 0.041, 2.2]])
	k.loft_y("glove", [[-f - 0.092, 0.032, 0.026, 0.020, 3.0, -0.004], [-f - 0.075, 0.042, 0.036, 0.028, 3.0, -0.004], [-f - 0.035, 0.044, 0.036, 0.028, 2.8, -0.002], [-f, 0.034, 0.030, 0.026, 2.5]])
	for j in 4:            # curled fingers
		var fx := -0.031 + j * 0.0205
		k.tube("glove", [Vector3(fx, -f - 0.045, 0.026), Vector3(fx, -f - 0.092, 0.018), Vector3(fx, -f - 0.10, -0.018), Vector3(fx, -f - 0.070, -0.040)], 0.0115, 8)
	k.loft_y("armour", [[-f - 0.090, 0.034, 0.004, 0.010, 3.0, 0.026], [-f - 0.070, 0.038, 0.004, 0.012, 3.0, 0.028], [-f - 0.052, 0.034, 0.004, 0.008, 3.0, 0.026]])
	out["forearm"] = k.commit()

	k = Kit.new()
	var t := LEG.x
	k.loft_y("leather", [[-t - 0.03, 0.050, 0.055, 0.052, 2.1], [-t, 0.058, 0.064, 0.060, 2.1], [-t * 0.6, 0.067, 0.074, 0.070, 2.1], [-t * 0.25, 0.079, 0.088, 0.086, 2.1], [0.0, 0.084, 0.092, 0.096, 2.1], [0.05, 0.06, 0.07, 0.07, 2.1], [0.07, 0.03, 0.03, 0.03, 2.1]])
	k.loft_y("leather_accent", [[-t * 0.80, 0.0655, 0.040, 0.040, 2.4], [-t * 0.60, 0.0705, 0.036, 0.036, 2.4], [-t * 0.35, 0.0795, 0.026, 0.026, 2.4], [-t * 0.12, 0.0855, 0.012, 0.012, 2.4]])
	out["thigh"] = k.commit()

	k = Kit.new()
	var c := LEG.y
	k.loft_y("leather", [[-c * 0.6, 0.044, 0.046, 0.050, 2.1], [-c * 0.35, 0.053, 0.052, 0.064, 2.1], [-0.05, 0.057, 0.058, 0.060, 2.1], [0.0, 0.055, 0.060, 0.054, 2.1], [0.045, 0.036, 0.040, 0.034, 2.1]])
	k.loft_y("armour", [[-0.13, 0.024, 0.014, 0.01, 2.3, -0.045], [-0.07, 0.046, 0.024, 0.01, 2.4, -0.046], [0.0, 0.050, 0.026, 0.01, 2.4, -0.046], [0.045, 0.034, 0.018, 0.01, 2.4, -0.036]])
	k.loft_y("boot", [[-c - 0.02, 0.038, 0.042, 0.046, 2.3], [-c + 0.05, 0.043, 0.046, 0.050, 2.3], [-c * 0.62, 0.054, 0.052, 0.062, 2.2], [-c * 0.42, 0.060, 0.058, 0.072, 2.2], [-c * 0.40, 0.056, 0.054, 0.068, 2.2]])
	k.loft_y("leather_accent", [[-c * 0.80, 0.02, 0.012, 0.01, 2.4, -0.040], [-c * 0.65, 0.032, 0.016, 0.01, 2.6, -0.042], [-c * 0.48, 0.032, 0.014, 0.01, 2.6, -0.048], [-c * 0.44, 0.02, 0.01, 0.01, 2.6, -0.048]])
	out["shin"] = k.commit()

	k = Kit.new()
	k.loft_z("boot", [[-0.195, -0.050, 0.022, 0.014, 0.016, 2.4], [-0.175, -0.045, 0.038, 0.024, 0.026, 2.6], [-0.11, -0.035, 0.047, 0.036, 0.038, 2.7], [-0.03, -0.02, 0.043, 0.052, 0.052, 2.6], [0.045, -0.02, 0.040, 0.058, 0.052, 2.5], [0.075, -0.025, 0.028, 0.035, 0.042, 2.4]])
	k.loft_z("rubber", [[-0.196, -0.066, 0.03, 0.006, 0.008, 3.0], [-0.17, -0.070, 0.044, 0.007, 0.010, 3.0], [-0.06, -0.074, 0.046, 0.008, 0.010, 3.0], [0.02, -0.075, 0.040, 0.010, 0.013, 3.0], [0.078, -0.075, 0.034, 0.010, 0.013, 3.0]])
	k.loft_z("leather_accent", [[-0.13, -0.012, 0.022, 0.010, 0.01, 2.6], [-0.09, -0.004, 0.032, 0.014, 0.01, 2.6], [-0.05, 0.012, 0.030, 0.014, 0.01, 2.6]])
	out["foot"] = k.commit()

	k = Kit.new()
	k.cyl("weapon", Vector3(0, 0.10, 0), Vector3(0, -0.62, 0), 0.0165)
	k.cyl("weapon", Vector3(0, -0.60, 0), Vector3(0, -0.66, 0), 0.024, -1.0, 8)
	k.cyl("rubber", Vector3(0, 0.11, 0), Vector3(0, -0.08, 0), 0.0195)
	out["pipe"] = k.commit()

	k = Kit.new()
	var link := TorusMesh.new()
	link.inner_radius = 0.0125
	link.outer_radius = 0.0225
	link.rings = 14
	link.ring_segments = 8
	k.prim("weapon", link, Transform3D(Basis.from_scale(Vector3(1, 1.55, 1)) * Basis(Vector3.BACK, PI / 2), Vector3.ZERO))
	out["link"] = k.commit()
	_cache["rider"] = out
	return out


static func _shell(lat: float, lon: float, grow: float) -> Vector3:
	# lon 0 = forward (-Z).
	var y := sin(lat)
	var c := cos(lat)
	var p := Vector3(sin(lon) * c * 0.128, y * 0.142, -cos(lon) * c * 0.158)
	if y < 0.0:            # chin bar
		p.x *= 1.0 - 0.10 * y
		p.z *= 1.0 - 0.45 * y * maxf(0.0, cos(lon))
	return p * (1.0 + grow)


## Full-face helmet above the neck joint.
static func _helmet(k: Kit) -> void:
	var at := _at(Vector3(0, 0.152, -0.018))
	var rows: Array[PackedVector3Array] = []
	for j in 23:
		var row := PackedVector3Array()
		for q in 40:
			row.append(_shell(lerpf(-1.05, PI / 2, j / 22.0), TAU * q / 40.0, 0.0))
		rows.append(row)
	k.grid("helmet", rows, true, at, Vector3.ZERO)
	_patch(k, at, "rubber", Vector2(-0.29, 0.55), 0.0, 1.38, 0.008, 8)
	_patch(k, at, "visor", Vector2(-0.24, 0.50), 0.0, 1.30, 0.022, 8)
	_patch(k, at, "helmet_accent", Vector2(0.62, 1.56), 0.0, 0.35, 0.006, 10)
	_patch(k, at, "helmet_accent", Vector2(-0.10, 1.56), PI, 0.45, 0.006, 14)
	_patch(k, at, "rubber", Vector2(-0.70, -0.52), 0.0, 0.30, 0.008, 3)
	for q: float in [-1.0, 1.0]:
		k.cyl("dark_metal", at * Vector3(q * 0.120, 0.012, -0.035), at * Vector3(q * 0.138, 0.012, -0.035), 0.021, -1.0, 18)


static func _patch(k: Kit, at: Transform3D, mat: String, lat: Vector2, lon: float, spread: float, grow: float, nv: int) -> void:
	var rows: Array[PackedVector3Array] = []
	for j in nv + 1:
		var row := PackedVector3Array()
		for q in 25:
			var e := q / 12.0 - 1.0
			var la := lerpf(lat.x + e * e * 0.10, lat.y - e * e * 0.14, float(j) / nv)
			row.append(_shell(la, lon + e * spread, grow))
		rows.append(row)
	k.grid(mat, rows, false, at, Vector3.ZERO)
