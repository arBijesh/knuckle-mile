class_name IndiaProps
extends RefCounted
## Roadside things of the Indian roads that are built in code: painted beach boats, a tea stall, salt heaps and stacked
## boulders (from the scanned rocks). Scenery asks for them by kind.

const KINDS: Array[String] = ["boat", "tea_stall", "salt_heap", "boulder_stack", "boulder_hill"]
const WOOD := Color(0.44, 0.35, 0.27)


## The kind as Scenery._variants() wants it: [{lods, ends, shadow, tinted}].
static func variants(kind: String, sc: Scenery, prop_mat: ShaderMaterial) -> Array:
	var out: Array = []
	match kind:
		"boat":
			for i: int in 3:
				out.append(_one(_boat(i).mesh(prop_mat)))
		"tea_stall":
			out.append(_one(_stall().mesh(prop_mat)))
		"salt_heap":
			var white: ShaderMaterial = prop_mat.duplicate() as ShaderMaterial
			white.set_shader_parameter("grime", 0.12)
			for i: int in 2:
				out.append(_one(_salt(i).mesh(white)))
		"boulder_stack", "boulder_hill":
			out = _boulders(sc._variants("rock"), kind == "boulder_hill")
	return out


static func _one(m: Mesh) -> Dictionary:
	return {"lods": [m], "ends": [], "shadow": 0, "tinted": true}


# ---------------------------------------------------------------- beach and salt works

## Open wooden beach boat, 7.6 m, prow towards +Z: raised ends, three bands of paint, planks to sit on, a net heap.
static func _boat(paint: int) -> RoadShape:
	var sh := RoadShape.new()
	var low: Color = [Color(0.16, 0.34, 0.55), Color(0.62, 0.17, 0.13), Color(0.13, 0.42, 0.36)][paint]
	var band: Color = [Color(0.90, 0.72, 0.16), Color(0.86, 0.85, 0.80), Color(0.86, 0.36, 0.14)][paint]
	var top: Color = [Color(0.80, 0.79, 0.74), Color(0.18, 0.44, 0.60), Color(0.88, 0.74, 0.22)][paint]
	const N := 22
	const M := 7
	for inner: bool in [false, true]:
		var grid: Array = []
		for i: int in N + 1:
			var u: float = float(i) / N * 2.0 - 1.0
			var z: float = u * 3.8
			var half: float = 0.92 * pow(maxf(1.0 - pow(absf(u), 2.4 if u > 0.0 else 3.2), 0.0), 0.75) + 0.03
			var keel: float = 0.42 * pow(absf(u), 5.0)
			var rim: float = 0.80 + 0.75 * pow(maxf(u, 0.0), 2.6) + 0.34 * pow(maxf(-u, 0.0), 2.6)
			if inner:
				half = maxf(half - 0.06, 0.012)
				keel += 0.10
			for e: int in 2:
				var row: Array[Vector3] = []
				for k: int in M + 1:
					var a: float = float(k) / M
					row.append(Vector3((1.0 if e == 1 else -1.0) * half * pow(a, 0.48), lerpf(keel, rim, pow(a, 1.7)), z))
				grid.append(row)
		for i: int in N:
			for e: int in 2:
				var p: Array = grid[i * 2 + e]
				var q: Array = grid[i * 2 + 2 + e]
				for k: int in M:
					var col: Color = WOOD.darkened(0.25 - 0.05 * (k % 3))
					if not inner:
						col = top if k >= M - 1 else (band if k == M - 2 else low)
					var c: Array[Vector3] = [p[k], q[k], q[k + 1], p[k + 1]]
					if (e == 1) != inner: # inside and outside, left and right, wind the other way round
						c = [p[k], p[k + 1], q[k + 1], q[k]]
					var n: Array[Vector3] = []
					for w: Vector2i in ([Vector2i(i, k), Vector2i(i, k + 1), Vector2i(i + 1, k + 1), Vector2i(i + 1, k)] if (e == 1) != inner
							else [Vector2i(i, k), Vector2i(i + 1, k), Vector2i(i + 1, k + 1), Vector2i(i, k + 1)]):
						var up: Vector3 = grid[w.x * 2 + e][mini(w.y + 1, M)] - grid[w.x * 2 + e][maxi(w.y - 1, 0)]
						var on: Vector3 = grid[mini(w.x + 1, N) * 2 + e][w.y] - grid[maxi(w.x - 1, 0) * 2 + e][w.y]
						n.append(up.cross(on).normalized() * (1.0 if (e == 1) != inner else -1.0))
					sh.tri(c[0], c[1], c[2], col, 0.0, 0.0, n[0], n[1], n[2])
					sh.tri(c[0], c[2], c[3], col, 0.0, 0.0, n[0], n[2], n[3])
		if not inner:
			for i: int in N: # rubbing strake along the rim
				for e: int in 2:
					sh.beam((grid[i * 2 + e] as Array)[M], (grid[i * 2 + 2 + e] as Array)[M], 0.085, low.darkened(0.25))
	for z: float in [-2.3, -0.9, 0.6, 2.0]:
		var half: float = 0.92 * pow(1.0 - pow(absf(z) / 3.8, 2.6), 0.75)
		sh.box(Vector3(0, 0.62, z), Vector3(half * 1.88, 0.05, 0.26), WOOD.lightened(0.12))
	sh.box(Vector3(0, 1.32, 3.72), Vector3(0.09, 0.75, 0.16), low.darkened(0.2), 0.0, 0.0, Basis(Vector3.RIGHT, 0.35))
	var net: Array[Color] = [Color(0.16, 0.36, 0.34), Color(0.20, 0.30, 0.46), Color(0.42, 0.24, 0.16)]
	_heap(sh, Vector3(0, 0.42, -0.15), Vector3(0.62, 0.42, 0.62), net[paint], 11 + paint, 0.2)
	for i: int in 3:
		sh.tube(Vector3(-0.28 + i * 0.16, 0.70, -2.9), Vector3(-0.16 + i * 0.12, 0.74 + i * 0.03, 1.9), 0.035, 0.03, 7, WOOD.lightened(0.1 * i))
	return sh


## Raked salt: a cone, or a long bank with round ends.
static func _salt(i: int) -> RoadShape:
	var sh := RoadShape.new()
	_heap(sh, Vector3(0, -0.12, 0), Vector3(2.3, 1.75, 2.2) if i == 0 else Vector3(4.6, 1.6, 2.1), Color(0.90, 0.90, 0.885), 5 + i, 0.17)
	return sh


## A lumpy mound: size is half width, height, half depth. The slope is straight with a rounded top, as loose stuff lies.
static func _heap(sh: RoadShape, at: Vector3, size: Vector3, col: Color, sd: int, lumps: float) -> void:
	var rg := RandomNumberGenerator.new()
	rg.seed = sd
	const SIDES := 22
	const RINGS := 7
	var bank: float = size.x - size.z if size.x > size.z * 1.4 else 0.0
	var pts: Array = []
	for r: int in RINGS + 1:
		var row: Array[Vector3] = []
		var t: float = float(r) / RINGS # 0 at the foot
		for i: int in SIDES:
			var a: float = TAU * i / SIDES
			var k: float = (1.0 - t) * (1.0 + rg.randf_range(-lumps, lumps) * (1.0 - t))
			var ridge: float = signf(cos(a)) * bank * minf(absf(cos(a)) * 4.0, 1.0) # a bank is a cone pulled apart along x
			var high: float = size.y * (1.0 + 0.13 * sin(ridge * 1.7 + sd) * signf(bank)) # tipped load by load, so the top is never level
			row.append(at + Vector3(cos(a) * (size.x - bank) * k + ridge, high * (1.0 - pow(1.0 - t, 1.15)) - high * 0.14 * t * t * t, sin(a) * size.z * k))
		pts.append(row)
	for r: int in RINGS:
		for i: int in SIDES:
			var j: int = (i + 1) % SIDES
			var a: Vector3 = pts[r][i]
			var b: Vector3 = pts[r][j]
			var c: Vector3 = pts[r + 1][j]
			var d: Vector3 = pts[r + 1][i]
			var n: Array[Vector3] = []
			for p: Vector3 in [a, b, c, d]: # rounded shading, measured from the ridge line
				var o: Vector3 = p - at
				var flat := Vector3(o.x - clampf(o.x, -bank, bank), 0.0, o.z)
				n.append((flat.normalized() * size.y + Vector3.UP * (size.z + smoothstep(0.6, 1.0, o.y / size.y) * size.y * 4.0)).normalized())
			var tone: Color = col.darkened(rg.randf() * 0.05)
			sh.tri(a, c, b, tone, 0.0, 0.0, n[0], n[2], n[1])
			sh.tri(a, d, c, tone, 0.0, 0.0, n[0], n[3], n[2])


# ---------------------------------------------------------------- tea stall

## 3.4 x 2.5 m, open side towards +Z: tin roof on poles, painted counter, stove, jars, glasses, a bench in front.
## The board over the front is left plain for the sign sheet: 2.6 x 0.5 m, front face middle at (0, 2.98, 1.80).
static func _stall() -> RoadShape:
	var sh := RoadShape.new()
	var tin := Color(0.50, 0.49, 0.47)
	var blue := Color(0.20, 0.47, 0.52)
	var steel := Color(0.70, 0.70, 0.68)
	sh.box(Vector3(0, -0.42, 0), Vector3(3.5, 0.96, 2.6), Color(0.46, 0.42, 0.37))
	for x: float in [-1.6, 1.6]:
		sh.tube(Vector3(x, 0, 1.15), Vector3(x, 2.62, 1.15), 0.055, 0.045, 8, WOOD)
		sh.tube(Vector3(x, 0, -1.15), Vector3(x, 2.14, -1.15), 0.055, 0.045, 8, WOOD)
		sh.beam(Vector3(x, 2.58, 1.6), Vector3(x, 2.06, -1.4), 0.07, WOOD.darkened(0.1))
	for z: float in [-1.15, 1.15]:
		var y: float = 2.31 + z * 0.173 + 0.05
		sh.beam(Vector3(-1.8, y, z), Vector3(1.8, y, z), 0.07, WOOD.darkened(0.1))
	const RIBS := 72 # corrugated sheets, seen from above and below
	for i: int in RIBS:
		var x0: float = lerpf(-1.95, 1.95, float(i) / RIBS)
		var x1: float = lerpf(-1.95, 1.95, float(i + 1) / RIBS)
		var y0: float = 0.022 * sin(i * TAU / 6.0)
		var y1: float = 0.022 * sin((i + 1) * TAU / 6.0)
		var c: Color = tin.lerp(Color(0.42, 0.27, 0.18), 0.55 if (i / 14) % 3 == 1 else 0.12)
		var f0 := Vector3(x0, 2.68 + y0, 1.85)
		var f1 := Vector3(x1, 2.68 + y1, 1.85)
		var b0 := Vector3(x0, 2.07 + y0, -1.6)
		var b1 := Vector3(x1, 2.07 + y1, -1.6)
		sh.quad(f0, f1, b1, b0, c, 0.0, 0.25)
		sh.quad(f0, b0, b1, f1, c.darkened(0.35), 0.0, 0.1)
	for i: int in 13: # plank walls, painted once
		var c: Color = blue.lerp(WOOD, 0.35 + 0.3 * absf(sin(i * 5.1)))
		sh.box(Vector3(-1.5 + i * 0.25, 1.05, -1.18), Vector3(0.235, 2.1, 0.035), c)
	for sg: float in [-1.0, 1.0]:
		for i: int in 8:
			sh.box(Vector3(sg * 1.62, 0.55, -0.98 + i * 0.25), Vector3(0.035, 1.1, 0.235), blue.lerp(WOOD, 0.35 + 0.3 * absf(sin(i * 3.7 + sg))))
	sh.box(Vector3(-0.35, 0.46, 0.92), Vector3(2.3, 0.92, 0.06), blue) # counter
	for i: int in 3:
		sh.box(Vector3(-1.1 + i * 0.75, 0.47, 0.955), Vector3(0.62, 0.66, 0.012), Color(0.85, 0.72, 0.28))
	sh.box(Vector3(-0.35, 0.95, 0.70), Vector3(2.4, 0.05, 0.62), WOOD.lightened(0.15))
	sh.box(Vector3(0, 3.08, 1.76), Vector3(2.52, 0.80, 0.04), WOOD.darkened(0.2)) # stands on the front edge of the roof
	sh.box(Vector3(0, 3.08, 1.785), Vector3(2.4, 0.70, 0.012), Color(0.86, 0.70, 0.20))
	for x: float in [-1.0, 1.0]:
		sh.beam(Vector3(x, 3.05, 1.73), Vector3(x, 2.55, 1.05), 0.04, WOOD.darkened(0.2))
	sh.box(Vector3(0.45, 1.12, 0.66), Vector3(0.46, 0.30, 0.42), Color(0.24, 0.23, 0.22), 0.0, 0.4) # stove and boiler
	sh.tube(Vector3(0.45, 1.27, 0.66), Vector3(0.45, 1.62, 0.66), 0.17, 0.17, 16, Color(0.72, 0.55, 0.28), 0.8)
	sh.tube(Vector3(0.45, 1.62, 0.66), Vector3(0.45, 1.72, 0.66), 0.17, 0.05, 16, Color(0.72, 0.55, 0.28), 0.8)
	sh.tube(Vector3(0.62, 1.36, 0.66), Vector3(0.74, 1.34, 0.70), 0.02, 0.02, 6, steel, 0.8)
	var sweets: Array[Color] = [Color(0.74, 0.45, 0.20), Color(0.86, 0.72, 0.46), Color(0.62, 0.22, 0.16), Color(0.82, 0.58, 0.24)]
	for i: int in 4: # jars with lids
		var p := Vector3(-1.32 + i * 0.27, 0.975, 0.62 + 0.05 * (i % 2))
		sh.tube(p, p + Vector3(0, 0.20, 0), 0.10, 0.10, 12, sweets[i])
		sh.tube(p + Vector3(0, 0.20, 0), p + Vector3(0, 0.27, 0), 0.10, 0.08, 12, Color(0.72, 0.74, 0.72), 0.2)
		sh.tube(p + Vector3(0, 0.27, 0), p + Vector3(0, 0.31, 0), 0.085, 0.085, 12, Color(0.75, 0.18, 0.14), 0.1)
	for i: int in 8: # tea glasses
		var p := Vector3(-0.22 + (i % 4) * 0.085, 0.975, 0.56 + (i / 4) * 0.09)
		sh.tube(p, p + Vector3(0, 0.10, 0), 0.026, 0.034, 8, Color(0.62, 0.42, 0.26) if i < 3 else Color(0.76, 0.80, 0.80), 0.1)
	for i: int in 9: # strips of small packets from the front beam
		var x: float = -1.4 + i * 0.14 if i < 5 else 0.85 + (i - 5) * 0.14
		var c: Color = [Color(0.76, 0.20, 0.16), Color(0.20, 0.46, 0.30), Color(0.84, 0.66, 0.18)][i % 3]
		for k: int in 6:
			sh.box(Vector3(x, 2.30 - k * 0.13, 1.17), Vector3(0.095, 0.115, 0.012), c.darkened(0.12 * (k % 2)), 0.0, 0.0, Basis(Vector3.UP, sin(i * 3.0 + k) * 0.25))
	sh.tube(Vector3(1.2, 0.06, 0.75), Vector3(1.2, 0.50, 0.75), 0.17, 0.20, 14, Color(0.64, 0.30, 0.18)) # water pot
	sh.tube(Vector3(1.2, 0.50, 0.75), Vector3(1.2, 0.62, 0.75), 0.20, 0.09, 14, Color(0.64, 0.30, 0.18))
	sh.box(Vector3(-0.3, 0.44, 2.05), Vector3(2.1, 0.05, 0.30), WOOD.lightened(0.05)) # bench
	for x: float in [-1.15, 0.55]:
		for z: float in [1.95, 2.15]:
			sh.beam(Vector3(x, -0.9, z), Vector3(x, 0.42, z), 0.06, WOOD.darkened(0.1))
	return sh


# ---------------------------------------------------------------- boulders

## Scanned rocks piled up: a stack to stand by the road, or a whole hill of them for the distance.
static func _boulders(rocks: Array, hill: bool) -> Array:
	if rocks.is_empty():
		return []
	var out: Array = []
	var rg := RandomNumberGenerator.new()
	rg.seed = 63
	for v: int in 3:
		var piles: Array[Transform3D] = [] # where each rock goes when it is a ball of radius 1
		if hill:
			for i: int in 17:
				var h: float = pow(rg.randf(), 1.4)
				var a: float = i * 2.4 + rg.randf_range(-0.4, 0.4)
				var r: float = (1.0 - h) * rg.randf_range(2.2, 4.2)
				var k: float = rg.randf_range(1.0, 1.9) * (1.0 - h * 0.35)
				piles.append(Transform3D(_turn(rg, 0.5).scaled_local(Vector3(k, k * 0.85, k)), Vector3(cos(a) * r * 1.3, h * 2.6, sin(a) * r)))
		else:
			var base: int = 3 + v % 2
			for i: int in base:
				var a: float = TAU * i / base + rg.randf_range(-0.3, 0.3)
				var k: float = rg.randf_range(0.8, 1.15)
				piles.append(Transform3D(_turn(rg, 0.35).scaled_local(Vector3(k * 1.1, k * 0.8, k)), Vector3(cos(a) * 1.05, 0.35, sin(a) * 1.05)))
			piles.append(Transform3D(_turn(rg, 0.25).scaled_local(Vector3(1.15, 0.85, 1.0)), Vector3(rg.randf_range(-0.2, 0.2), 1.62, rg.randf_range(-0.2, 0.2))))
			if v != 1:
				piles.append(Transform3D(_turn(rg, 0.25).scaled_local(Vector3(0.62, 0.55, 0.6)), Vector3(rg.randf_range(-0.2, 0.2), 2.78, rg.randf_range(-0.15, 0.15))))
		var lods: Array = []
		for l: int in ([2] if hill else [0, 1, 2]):
			var st := SurfaceTool.new()
			var src: Mesh = rocks[0]["lods"][l] # the only scan that is closed all round
			var box: AABB = src.get_aabb()
			var fit := Transform3D(Basis.from_scale(Vector3.ONE * 2.0 / box.size), -box.get_center() * 2.0 / box.size)
			for pile: Transform3D in piles:
				st.append_from(src, 0, pile * fit)
			var m: ArrayMesh = st.commit()
			m.surface_set_material(0, src.surface_get_material(0))
			lods.append(m)
		out.append({"lods": lods, "ends": [] if hill else [34.0, 120.0], "shadow": -1 if hill else 2, "tinted": false})
	return out


static func _turn(rg: RandomNumberGenerator, tip: float) -> Basis:
	return Basis(Vector3.UP, rg.randf() * TAU) * Basis(Vector3.RIGHT, rg.randf_range(-tip, tip))
