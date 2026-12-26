class_name IndiaProps
extends RefCounted
## Roadside things of the Indian roads that are built in code: painted beach boats, a tea stall, salt heaps, stacked
## boulders (from the scanned rocks), and the two bridges of the hill roads. Scenery asks for them by kind.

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
	sh.box(Vector3(0, -0.25, 0), Vector3(3.5, 0.62, 2.6), Color(0.46, 0.42, 0.37))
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
	sh.box(Vector3(0, 2.98, 1.76), Vector3(2.7, 0.58, 0.04), WOOD.darkened(0.2)) # stands on the front edge of the roof
	sh.box(Vector3(0, 2.98, 1.785), Vector3(2.6, 0.50, 0.012), Color(0.86, 0.70, 0.20))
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
			sh.beam(Vector3(x, -0.3, z), Vector3(x, 0.42, z), 0.06, WOOD.darkened(0.1))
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


# ---------------------------------------------------------------- bridges over the road

## Old railway bridge of cut stone: a wide arch over the road, smaller ones carrying on to the slopes.
## The first piers stand where the obstacles are (x = half). ground(x) gives the land below the road plane there.
static func stone_arch(sh: RoadShape, half: float, ground: Callable) -> void:
	var rg := RandomNumberGenerator.new()
	rg.seed = 77 + int(half * 10.0)
	const DECK := 8.3
	const DEEP := 1.7 ## half the width of the bridge
	const RING := 0.62
	const PIER := 1.7
	const SIDE := 6.4 ## span of a side arch
	var arches: Array[Vector3] = [Vector3(0.0, half - 0.45, 2.1)] # middle, half span, height where the curve begins
	var ends: Array[float] = [-half - PIER + 0.45, half + PIER - 0.45]
	for sg: int in 2:
		for i: int in 3:
			var out: float = 1.0 if sg == 1 else -1.0
			if float(ground.call(ends[sg])) > DECK - 1.0:
				break
			arches.append(Vector3(ends[sg] + out * SIDE * 0.5, SIDE * 0.5, 4.0))
			ends[sg] += out * (SIDE + PIER)
	var crown: Array[float] = []
	for a: Vector3 in arches:
		crown.append(4.9 if a.x == 0.0 else 3.2) # height of the curve
	var stone := Color(0.50, 0.44, 0.38)
	var open := func(x: float, y: float, grow: float) -> bool: # inside one of the arches
		for i: int in arches.size():
			var a: Vector3 = arches[i]
			var dx: float = absf(x - a.x) / (a.y + grow)
			if dx < 1.0 and y < a.z + (crown[i] + grow) * sqrt(1.0 - dx * dx):
				return true
		return false
	var deep: float = 0.0
	for i: int in 24:
		deep = minf(deep, float(ground.call(lerpf(ends[0], ends[1], i / 23.0))))
	deep = maxf(deep - 1.5, -22.0)
	for sg: float in [-1.0, 1.0]: # both faces, course by course
		var y: float = DECK
		while y > deep:
			var h: float = rg.randf_range(0.30, 0.42)
			y -= h
			var x: float = ends[0]
			while x < ends[1]:
				var w: float = minf(rg.randf_range(0.45, 0.95), ends[1] - x)
				var mid: float = x + w * 0.5
				if y + h > float(ground.call(mid)) - 1.5 and not open.call(mid, y + h * 0.5, RING * 0.5):
					var c: Color = stone.lerp(Color(0.56, 0.36, 0.27), rg.randf() * 0.45).darkened(rg.randf() * 0.22)
					if y > DECK - 1.0:
						c = c.darkened(0.12) # soot and rain below the edge
					var z: float = sg * (DEEP + rg.randf_range(0.0, 0.035))
					var tip := Vector3(rg.randf_range(-0.07, 0.07), rg.randf_range(-0.07, 0.07), sg).normalized()
					var p: Array[Vector3] = [Vector3(x + 0.012, y + 0.012, z), Vector3(x + w - 0.012, y + 0.012, z), Vector3(x + w - 0.012, y + h - 0.012, z), Vector3(x + 0.012, y + h - 0.012, z)]
					if sg < 0.0:
						p.reverse()
					sh.tri(p[0], p[1], p[2], c, 0.0, 0.0, tip, tip, tip)
					sh.tri(p[0], p[2], p[3], c, 0.0, 0.0, tip, tip, tip)
				x += w
	var mortar := Color(0.27, 0.23, 0.20)
	var cut: float = ends[0]
	while cut < ends[1] - 0.01: # the dark joints: one plain wall just behind the stones, in upright strips
		var to: float = minf(cut + 0.4, ends[1])
		var low: Array[float] = []
		for x: float in [cut, to]:
			var foot: float = maxf(float(ground.call(x)) - 1.5, -22.0)
			for i: int in arches.size():
				var dx: float = absf(x - arches[i].x) / (arches[i].y + 0.1)
				if dx < 1.0:
					foot = arches[i].z + (crown[i] + 0.1) * sqrt(1.0 - dx * dx)
			low.append(foot)
		for sg: float in [-1.0, 1.0]:
			var p: Array[Vector3] = [Vector3(cut, low[0], sg * (DEEP - 0.01)), Vector3(to, low[1], sg * (DEEP - 0.01)), Vector3(to, DECK, sg * (DEEP - 0.01)), Vector3(cut, DECK, sg * (DEEP - 0.01))]
			if sg < 0.0:
				p.reverse()
			sh.quad(p[0], p[1], p[2], p[3], mortar)
		cut = to
	for i: int in arches.size(): # ring stones, the vault and the inner faces of the piers
		var a: Vector3 = arches[i]
		var parts: int = 34 if i == 0 else 20
		var foot_l: float = maxf(float(ground.call(a.x - a.y)) - 1.5, -22.0)
		var foot_r: float = maxf(float(ground.call(a.x + a.y)) - 1.5, -22.0)
		var rim: Array[Vector2] = [Vector2(a.x + a.y, foot_r)]
		for k: int in parts + 1:
			var t: float = PI * k / parts
			rim.append(Vector2(a.x + cos(t) * a.y, a.z + sin(t) * crown[i]))
		rim.append(Vector2(a.x - a.y, foot_l))
		for k: int in rim.size() - 1:
			var p: Vector2 = rim[k]
			var q: Vector2 = rim[k + 1]
			var c: Color = stone.darkened(0.18 + rg.randf() * 0.14)
			sh.quad(Vector3(p.x, p.y, -DEEP), Vector3(p.x, p.y, DEEP), Vector3(q.x, q.y, DEEP), Vector3(q.x, q.y, -DEEP), c)
		for k: int in parts:
			var t: float = PI * (k + 0.5) / parts
			var out := Vector2(cos(t) * crown[i], sin(t) * a.y).normalized()
			var at := Vector2(a.x + cos(t) * a.y, a.z + sin(t) * crown[i]) + out * RING * 0.5
			var long: float = (rim[k + 2] - rim[k + 1]).length() - 0.025
			for sg: float in [-1.0, 1.0]:
				sh.box(Vector3(at.x, at.y, sg * (DEEP - 0.05)), Vector3(RING * rg.randf_range(0.94, 1.05), long, 0.26), stone.lightened(0.06 + rg.randf() * 0.12),
						0.0, 0.0, Basis(Vector3.BACK, out.angle()))
	var wide: float = ends[1] - ends[0]
	var mid: float = (ends[0] + ends[1]) * 0.5
	sh.box(Vector3(mid, DECK - 0.02, 0), Vector3(wide, 0.05, DEEP * 2.0), Color(0.36, 0.33, 0.30))
	for sg: float in [-1.0, 1.0]:
		sh.quad(Vector3(ends[1] if sg > 0.0 else ends[0], -22.0, sg * DEEP), Vector3(ends[1] if sg > 0.0 else ends[0], -22.0, -sg * DEEP),
				Vector3(ends[1] if sg > 0.0 else ends[0], DECK, -sg * DEEP), Vector3(ends[1] if sg > 0.0 else ends[0], DECK, sg * DEEP), stone.darkened(0.1))
		var x: float = ends[0]
		while x < ends[1] - 0.2: # string course and parapet
			var w: float = minf(rg.randf_range(0.8, 1.3), ends[1] - x)
			sh.box(Vector3(x + w * 0.5, DECK + 0.02, sg * (DEEP + 0.06)), Vector3(w - 0.02, 0.22, 0.36), stone.lightened(rg.randf() * 0.10))
			sh.box(Vector3(x + w * 0.5, DECK + 0.43, sg * (DEEP - 0.04)), Vector3(w - 0.02, 0.62, 0.30), stone.lerp(Color(0.56, 0.36, 0.27), rg.randf() * 0.3).darkened(rg.randf() * 0.15))
			sh.box(Vector3(x + w * 0.5, DECK + 0.80, sg * (DEEP - 0.04)), Vector3(w - 0.015, 0.13, 0.42), stone.lightened(0.05 + rg.randf() * 0.10))
			x += w


## Plain concrete water channel carried over the road on square legs, stained by years of small leaks.
static func channel_bridge(sh: RoadShape, half: float, ground: Callable) -> void:
	var rg := RandomNumberGenerator.new()
	rg.seed = 41 + int(half * 10.0)
	var grey := Color(0.56, 0.55, 0.52)
	var moss := Color(0.25, 0.28, 0.20)
	var legs: Array[float] = [-half, half]
	for sg: float in [-1.0, 1.0]: # on over the slopes until the land comes up to it
		var x: float = sg * half
		for i: int in 3:
			if float(ground.call(x)) > 5.6:
				break
			x += sg * 7.5
			legs.append(x)
	var lo: float = (legs.min() as float) - 0.9
	var hi: float = (legs.max() as float) + 0.9
	for x: float in legs:
		var foot: float = minf(float(ground.call(x)), 0.0) - 1.2
		for z: float in [-0.62, 0.62]:
			sh.box(Vector3(x, (foot + 5.9) * 0.5, z), Vector3(0.42, 5.9 - foot, 0.42), grey.darkened(rg.randf() * 0.1))
		sh.box(Vector3(x, 5.72, 0), Vector3(0.62, 0.46, 1.95), grey.darkened(0.08))
		sh.box(Vector3(x, foot + 1.25, 0), Vector3(0.9, 0.5, 2.1), grey.darkened(0.2))
	var x: float = lo
	while x < hi - 0.05: # the trough in cast lengths of 2.5 m, each a slightly different grey
		var w: float = minf(2.5, hi - x)
		var c: Color = grey.darkened(rg.randf() * 0.12)
		var mid: float = x + w * 0.5
		sh.box(Vector3(mid, 6.06, 0), Vector3(w - 0.02, 0.22, 1.7), c)
		for sg: float in [-1.0, 1.0]:
			sh.box(Vector3(mid, 6.62, sg * 0.77), Vector3(w - 0.02, 0.92, 0.16), c)
			sh.box(Vector3(mid, 7.10, sg * 0.77), Vector3(w - 0.02, 0.12, 0.30), c.lightened(0.06))
			sh.box(Vector3(x + 0.12, 6.62, sg * 0.88), Vector3(0.20, 0.96, 0.10), c.darkened(0.05))
			for i: int in 3: # leaks run down from the joints and the rim
				var wd: float = rg.randf_range(0.06, 0.28)
				var long: float = rg.randf_range(0.3, 0.9)
				var at: float = x + rg.randf_range(0.2, w - 0.2) if i > 0 else x + 0.28
				var z: float = sg * 0.853
				var p: Array[Vector3] = [Vector3(at - wd * 0.3, 7.02 - long, z), Vector3(at + wd * 0.3, 7.02 - long, z), Vector3(at + wd, 7.02, z), Vector3(at - wd, 7.02, z)]
				if sg < 0.0:
					p.reverse()
				sh.quad(p[0], p[1], p[2], p[3], c.lerp(moss, rg.randf_range(0.35, 0.8)))
		sh.box(Vector3(mid, 6.80, 0), Vector3(w, 0.02, 1.4), Color(0.10, 0.14, 0.14), 0.0, 0.6)
		x += w
