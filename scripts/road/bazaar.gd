class_name Bazaar
extends RefCounted
## Pieces that turn the plain blocks of Allangadi into a bazaar street, built from plain measurements: a row of small open
## shops along the foot of every block, sunshades, balconies and black roof tanks above, strings of small bulbs over the
## street, and stalls. town.gd places them. Same axes and parts as shopfront.gd: z = 0 is the front wall, +Z the road.

const UNIT := Shopfront.UNIT
const HALF := UNIT * 0.5
const OUT := 0.45 ## the small shops stand this far in front of the wall of their block
const SLAB := 0.75 ## how far the concrete shade over their boards reaches out
const GOODS := 10.0 ## part of road_shop.gdshader: lit by a bulb of its own at height UV.x, UV.y metres out
const FRONTS := 3 ## kinds of small shop
const WALL := 0.33 ## the cornice of a block reaches this far past its wall
## Scanned blocks: [upper floors, sunshades of one floor as (middle, width), height]. Their floors are 3 m apart.
const BLOCKS: Dictionary[String, Array] = {
	"block_a": [3, [Vector2(-6, 1.9), Vector2(-3, 1.9), Vector2(0, 1.9), Vector2(3, 1.9), Vector2(6, 1.9)], 13.5],
	"block_b": [5, [Vector2(-9, 1.0), Vector2(-6, 2.5), Vector2(-3, 1.0), Vector2(0, 2.5), Vector2(3, 1.0), Vector2(6, 2.5), Vector2(9, 1.0)], 19.5],
	"block_c": [4, [Vector2(-4.5, 1.0), Vector2(-1.5, 2.5), Vector2(1.5, 1.0), Vector2(4.5, 2.5)], 16.5],
	"block_d": [2, [Vector2(-7.5, 1.0), Vector2(-4.5, 1.9), Vector2(-1.5, 1.0), Vector2(1.5, 1.9), Vector2(4.5, 1.0), Vector2(7.5, 1.9)], 10.5],
}


# ---------------------------------------------------------------- walls

## Sunshades, balconies, pipes and roof tanks of one block; its instance is the block's own, moved out to the wall.
static func dress(id: String, solid: Material) -> ArrayMesh:
	var b := Shopfront.Build.new()
	var floors: int = BLOCKS[id][0]
	var shades: Array = BLOCKS[id][1]
	var high: float = BLOCKS[id][2]
	for f: int in floors:
		var y: float = 4.32 + 3.0 * f
		for i: int in shades.size():
			var w: Vector2 = shades[i]
			_shade(b, w.x, w.y + 0.3, y + 1.72, 0.58)
			if w.y > 1.5 and (i / 2 + f) % 3 != 1:
				_balcony(b, w.x, w.y + 0.5, y - 0.22, (i + f) % 2 == 0, i + f * 5)
			elif (i * 2 + f) % 5 == 1: # air conditioner under the window
				b.box(w.x - 0.40, w.x + 0.40, y - 0.70, y - 0.16, 0.0, 0.36, Shopfront.Part.THING, Color(0.62, 0.62, 0.60))
				b.front(w.x - 0.30, w.x + 0.12, y - 0.64, y - 0.22, 0.365, Shopfront.Part.THING, Color(0.10, 0.10, 0.10))
	var end: float = (shades[-1] as Vector2).x + (shades[-1] as Vector2).y * 0.5 + 0.42
	for x: float in [-end, end - 0.2, ((shades[0] as Vector2).x + (shades[1] as Vector2).x) * 0.5]: # rain and waste pipes
		b.bar(Vector3(x, 3.2, 0.09), Vector3(x, high - 0.8, 0.09), 0.10, Shopfront.Part.THING, Color(0.46, 0.46, 0.47))
	_tanks(b, -end * 0.45, high - 0.7, -1.5, 0.0)
	if floors > 2:
		_tanks(b, end * 0.55, high - 0.7, -2.1, 0.25)
	return _mesh(b, solid)


## The same for a row of three shops from shopfront.gd, in one mesh with it. Its outside stairs go, their landings stay as balconies.
static func dress_row(style: int, solid: Material, glass: Material) -> ArrayMesh:
	var src: ArrayMesh = Shopfront.row(style, solid, glass)
	var old: Array = src.surface_get_arrays(0)
	var b := Shopfront.Build.new()
	var v: PackedVector3Array = old[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = old[Mesh.ARRAY_NORMAL]
	var uv: PackedVector2Array = old[Mesh.ARRAY_TEX_UV]
	var u2: PackedVector2Array = old[Mesh.ARRAY_TEX_UV2]
	var c: PackedColorArray = old[Mesh.ARRAY_COLOR]
	for i: int in range(0, v.size(), 3):
		var flight: bool = roundi(u2[i].x) == Shopfront.Part.METAL
		for k: int in 3:
			flight = flight and v[i + k].y > 4.4 and v[i + k].z > 0.3 and v[i + k].z < 0.9
		if flight:
			continue
		for k: int in 3:
			b.v.append(v[i + k])
			b.n.append(n[i + k])
			b.uv.append(uv[i + k])
			b.u2.append(u2[i + k])
			b.c.append(c[i + k])
	for i: int in 3:
		var spec: Array = Shopfront.ROWS[style][i]
		var x: float = -Shopfront.HALF + UNIT * i
		var count: int = spec[3]
		b.unit = i
		for f: int in int(spec[0]):
			for k: int in count:
				_shade(b, x + UNIT * (k + 0.5) / count, (1.15 if count == 2 else 0.92) + 0.4, 4.0 + 3.3 * f + 2.73, 0.55)
		if i != (style + 1) % 3:
			_tanks(b, x + UNIT * 0.5, Shopfront._top(spec) - 0.4, -1.7, 0.2 * i)
	var m := ArrayMesh.new()
	b.add_to(m, solid)
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, src.surface_get_arrays(1))
	m.surface_set_material(1, glass)
	return m


## Height of the lowest wall of a row, for things hung from it.
static func row_top(style: int) -> float:
	return (Shopfront.ROWS[style] as Array).map(func(spec: Array) -> float: return Shopfront._top(spec)).min()


## Thin concrete slab over a window, falling a little to the front.
static func _shade(b: Shopfront.Build, x: float, wide: float, y: float, out: float) -> void:
	var l: float = x - wide * 0.5
	var r: float = x + wide * 0.5
	var p: Array[Vector3] = [Vector3(l, y - 0.05, out), Vector3(r, y - 0.05, out), Vector3(r, y + 0.02, out), Vector3(l, y + 0.02, out),
			Vector3(l, y, 0), Vector3(r, y, 0), Vector3(r, y + 0.10, 0), Vector3(l, y + 0.10, 0)]
	for q: Array in [[0, 1, 2, 3], [3, 2, 6, 7], [4, 5, 1, 0], [1, 5, 6, 2], [4, 0, 3, 7]]:
		b.quad(p[q[0]], p[q[1]], p[q[2]], p[q[3]], Shopfront.Part.STONE)


## Balcony with a low wall or an iron railing, sometimes with washing over it.
static func _balcony(b: Shopfront.Build, x: float, wide: float, y: float, walled: bool, pick: int) -> void:
	const DEEP := 0.95
	var l: float = x - wide * 0.5
	var r: float = x + wide * 0.5
	b.box(l, r, y - 0.12, y, 0.0, DEEP, Shopfront.Part.STONE)
	if walled:
		b.box(l, r, y, y + 0.72, DEEP - 0.09, DEEP - 0.01, Shopfront.Part.WALL, Color.WHITE, true)
		for sg: float in [l, r - 0.08]:
			b.box(sg, sg + 0.08, y, y + 0.72, 0.0, DEEP - 0.09, Shopfront.Part.WALL)
		b.box(l - 0.03, r + 0.03, y + 0.72, y + 0.79, DEEP - 0.14, DEEP + 0.04, Shopfront.Part.STONE, Color.WHITE, true)
		return
	for h: float in [0.10, 0.92]:
		b.bar(Vector3(l, y + h, DEEP - 0.04), Vector3(r, y + h, DEEP - 0.04), 0.04, Shopfront.Part.METAL)
		for sg: float in [l + 0.02, r - 0.02]:
			b.bar(Vector3(sg, y + h, 0.0), Vector3(sg, y + h, DEEP - 0.04), 0.04, Shopfront.Part.METAL)
	var posts: int = int(wide / 0.17)
	for k: int in posts + 1:
		var px: float = lerpf(l + 0.02, r - 0.02, float(k) / posts)
		b.front(px - 0.011, px + 0.011, y, y + 0.92, DEEP - 0.04, Shopfront.Part.METAL)
	var cloth: Array[Color] = [Color(0.62, 0.20, 0.16), Color(0.70, 0.66, 0.58), Color(0.16, 0.30, 0.55), Color(0.66, 0.46, 0.12), Color(0.20, 0.42, 0.30)]
	for k: int in pick % 4: # washing
		var x0: float = l + 0.15 + k * wide * 0.3
		var low: float = y + 0.92 - 0.45 - 0.17 * ((pick + k) % 3)
		b.front(x0, x0 + wide * 0.22, low, y + 0.95, DEEP - 0.01, Shopfront.Part.THING, cloth[(pick + k * 2) % 5])


## Two black water tanks on a brick stand.
static func _tanks(b: Shopfront.Build, x: float, y: float, z: float, turn: float) -> void:
	var black := Color(0.020, 0.021, 0.023)
	b.box(x - 0.8, x + 1.7, y, y + 0.75, z - 0.7, z + 0.7, Shopfront.Part.STONE, Color.WHITE, true)
	for t: Vector3 in [Vector3(0.0, 0.62, 1.0), Vector3(1.15, 0.50, 0.85)]:
		b.lathe(Vector3(x + t.x, y + 0.75, z + turn * t.x), [Vector2(0.97, 0.0), Vector2(1.0, 0.30), Vector2(0.94, 0.34), Vector2(1.0, 0.38), Vector2(1.0, 0.72), Vector2(0.94, 0.76),
				Vector2(1.0, 0.80), Vector2(0.98, 1.10), Vector2(0.50, 1.34), Vector2(0.34, 1.36), Vector2(0.34, 1.46), Vector2(0.0, 1.47)].map(
				func(p: Vector2) -> Vector2: return Vector2(p.x * t.y, p.y * t.z)), Shopfront.Part.THING, black, 12)


# ---------------------------------------------------------------- small shops along the foot of a block

## One shop, UNIT wide and centred on x = 0: 0 under a cloth awning, 1 plain, 2 narrow beside the stairs to the flats.
static func front(style: int, solid: Material, glass: Material) -> ArrayMesh:
	var b := Shopfront.Build.new()
	var g := Shopfront.Build.new()
	var shade := Color(1, 1, 1, 0.5 if style == 0 else 0.7)
	var cave := Color(1, 1, 1, 0.35)
	var from: float = -HALF + 0.20
	var to: float = HALF - 0.20
	if style == 2:
		from = -HALF + 1.55
		b.box(-HALF + 1.15, from, -0.6, 3.0, -OUT, 0.06, Shopfront.Part.WALL, shade)
		b.box(-HALF + 0.2, -HALF + 1.15, -0.6, 0.18, -0.5, 0.30, Shopfront.Part.STONE, shade)
		b.front(-HALF + 0.2, -HALF + 1.15, 0.18, 2.35, -0.36, Shopfront.Part.WOOD, cave) # painted door in two leaves
		b.front(-HALF + 0.665, -HALF + 0.685, 0.18, 2.35, -0.35, Shopfront.Part.METAL, cave)
		b.box(-HALF + 0.2, -HALF + 1.15, 2.35, 3.0, -0.36, 0.0, Shopfront.Part.WALL, shade)
		b.box(-HALF + 1.20, -HALF + 1.45, 1.45, 1.85, 0.06, 0.18, Shopfront.Part.THING, Color(0.35, 0.35, 0.33)) # meter
	for p: float in [-HALF, HALF - 0.20]:
		b.box(p, p + 0.20, -0.6, 3.0, -OUT, 0.06, Shopfront.Part.WALL, shade)
	b.box(from, to, -0.6, 0.18, -0.3, 0.32, Shopfront.Part.STONE, shade)
	b.box(from, to, 2.68, 3.0, -0.3, 0.10, Shopfront.Part.METAL, shade) # case of the roller shutter
	for sg: float in [from, to - 0.05]:
		b.box(sg, sg + 0.05, 0.18, 2.68, -0.06, 0.02, Shopfront.Part.METAL, shade)
	Shopfront._pane(g, Vector3(from, 0.18, -0.03), Vector3(to, 2.68, -0.03), -HALF)

	# name board, tube lights above it, concrete shade over the whole
	b.box(-HALF + 0.12, HALF - 0.12, 2.99, 3.76, -OUT, 0.10, Shopfront.Part.METAL)
	b.quad(Vector3(-HALF + 0.18, 3.05, 0.13), Vector3(HALF - 0.18, 3.05, 0.13), Vector3(HALF - 0.18, 3.71, 0.17), Vector3(-HALF + 0.18, 3.71, 0.17),
			Shopfront.Part.SIGN, [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])
	for x: float in ([-1.3, 1.3] if style != 1 else [0.0]):
		b.box(x - 0.6, x + 0.6, 3.78, 3.82, 0.30, 0.36, Shopfront.Part.LAMP, Color.WHITE, true)
	b.box(-HALF, HALF, 3.86, 3.95, -OUT, SLAB, Shopfront.Part.STONE)
	if style == 0: # cloth on a pipe frame, sagging between its ribs
		const WAVES := 5
		for k: int in WAVES * 2:
			var x0: float = lerpf(-HALF + 0.1, HALF - 0.1, k / (WAVES * 2.0))
			var x1: float = lerpf(-HALF + 0.1, HALF - 0.1, (k + 1) / (WAVES * 2.0))
			var d0: float = 0.05 * (k % 2)
			var d1: float = 0.05 * ((k + 1) % 2)
			var q: Array[Vector3] = [Vector3(x0, 2.42 - d0, 1.35), Vector3(x1, 2.42 - d1, 1.35), Vector3(x1, 2.98, 0.14), Vector3(x0, 2.98, 0.14)]
			var t: Array[Vector2] = [Vector2(x0 + HALF, 0), Vector2(x1 + HALF, 0), Vector2(x1 + HALF, 1), Vector2(x0 + HALF, 1)]
			b.quad(q[0], q[1], q[2], q[3], Shopfront.Part.CLOTH, t)
			b.quad(q[3], q[2], q[1], q[0], Shopfront.Part.CLOTH, [t[3], t[2], t[1], t[0]], cave)
			b.quad(q[0] - Vector3(0, 0.20, 0), q[1] - Vector3(0, 0.20, 0), q[1], q[0], Shopfront.Part.CLOTH, [t[0], t[1], t[1], t[0]])
		for sg: float in [-HALF + 0.1, HALF - 0.1]:
			b.bar(Vector3(sg, 2.40, 0.06), Vector3(sg, 2.40, 1.35), 0.035, Shopfront.Part.METAL)
	var m := ArrayMesh.new()
	b.add_to(m, solid)
	g.add_to(m, glass)
	return m


# ---------------------------------------------------------------- small bulbs

## Bulbs on a wire for road_bulbs.gdshader. kind 0: over the street, x from -1 to 1, ends at y = 1, middle at y = 0;
## 1: the same with coloured bulbs; 2: loops along the shade of a small shop, in metres.
static func bulbs(kind: int, mat: Material) -> ArrayMesh:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var u2 := PackedVector2Array()
	var c := PackedColorArray()
	var idx := PackedInt32Array()
	var curve := func(u: float) -> Vector3:
		if kind < 2:
			return Vector3(u * 2.0 - 1.0, pow(u * 2.0 - 1.0, 2.0), 0.0)
		return Vector3((u - 0.5) * UNIT, 3.84 - 0.22 * (1.0 - pow(fposmod(u * 4.0, 1.0) * 2.0 - 1.0, 2.0)), SLAB + 0.03)
	var steps: int = 16 if kind < 2 else 12
	for i: int in steps + 1:
		var u: float = float(i) / steps
		var way: Vector3 = (curve.call(minf(u + 0.02, 1.0)) - curve.call(maxf(u - 0.02, 0.0))).normalized()
		for e: float in [-1.0, 1.0]:
			v.append(curve.call(u))
			n.append(way)
			uv.append(Vector2(e, 0.0))
			u2.append(Vector2.ZERO)
			c.append(Color.WHITE)
		if i > 0:
			var q: int = i * 2
			idx.append_array(PackedInt32Array([q - 2, q - 1, q, q - 1, q + 1, q]))
	var cols: Array[Color] = [Color(1.0, 0.62, 0.26)]
	if kind == 1:
		cols = [Color(1.0, 0.55, 0.16), Color(1.0, 0.10, 0.06), Color(0.10, 0.85, 0.22), Color(0.14, 0.32, 1.0), Color(1.0, 0.16, 0.50)]
	var many: int = 58 if kind < 2 else 22
	for i: int in many:
		var from: int = v.size()
		for q: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			v.append(curve.call((i + 0.5) / many))
			n.append(Vector3.UP)
			uv.append(q)
			u2.append(Vector2(1.0, fposmod(i * 0.618, 1.0)))
			c.append(cols[i % cols.size()])
		idx.append_array(PackedInt32Array([from, from + 1, from + 2, from, from + 2, from + 3]))
	var a: Array = []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = n
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_TEX_UV2] = u2
	a[Mesh.ARRAY_COLOR] = c
	a[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	m.surface_set_material(0, mat)
	return m


# ---------------------------------------------------------------- stalls

const STALLS: Array[String] = ["fruit_cart", "flower_cart", "tea"]
const STALL_Z := 2.1 ## middle of a stall in front of the shop wall
const STALL_R: Array[float] = [0.85, 0.85, 1.7]
const TEA_BOARD := Vector3(0, 3.08, STALL_Z + 1.80)


## A stall in front of a closed shop, standing on y = 0. Everything on it is lit by its own bulb, no real light.
static func stall(kind: String, solid: Material) -> ArrayMesh:
	var b := Shopfront.Build.new()
	if kind == "tea": # the tea stall of the country roads
		var sh: RoadShape = IndiaProps._stall()
		var lamp := Vector2(1.95, STALL_Z + 0.9)
		for i: int in sh.v.size():
			b.v.append(sh.v[i] + Vector3(0, 0, STALL_Z))
			b.n.append(sh.n[i])
			b.c.append(sh.c[i].srgb_to_linear())
			b.uv.append(lamp)
			b.u2.append(Vector2(GOODS, 0.0))
		_bulb(b, Vector3(0.0, 1.95, STALL_Z + 0.9))
		return _mesh(b, solid)
	var wood := Color(0.17, 0.085, 0.040)
	var iron := Color(0.05, 0.05, 0.055)
	var z: float = STALL_Z
	var paint: Color = Color(0.05, 0.22, 0.36) if kind == "fruit_cart" else Color(0.42, 0.10, 0.06)
	b.box(-0.90, 0.90, 0.80, 0.87, z - 0.50, z + 0.50, GOODS, wood, true)
	for s: float in [-0.50, 0.47]:
		b.box(-0.90, 0.90, 0.78, 1.00, z + s, z + s + 0.03, GOODS, paint, true)
	for s: float in [-0.90, 0.87]:
		b.box(s, s + 0.03, 0.78, 1.00, z - 0.47, z + 0.47, GOODS, paint, true)
	for wx: float in [-0.56, 0.56]: # four bicycle wheels
		for wz: float in [z - 0.42, z + 0.42]:
			b.lathe(Vector3(wx, 0.34, wz - 0.02), [Vector2(0.27, 0.0), Vector2(0.33, 0.0), Vector2(0.33, 0.04), Vector2(0.27, 0.04), Vector2(0.27, 0.0)], GOODS, iron, 14, Basis(Vector3.RIGHT, PI * 0.5))
			for k: int in 6:
				var d := Vector3(cos(PI * k / 6.0), sin(PI * k / 6.0), 0.0) * 0.28
				b.bar(Vector3(wx, 0.34, wz) - d, Vector3(wx, 0.34, wz) + d, 0.012, GOODS, Color(0.35, 0.35, 0.35))
			b.bar(Vector3(wx, 0.34, wz), Vector3(wx, 0.80, wz), 0.05, GOODS, iron)
	for px: float in [-0.86, 0.86]:
		b.bar(Vector3(px, 0.85, z - 0.46), Vector3(px, 2.08, z - 0.46), 0.04, GOODS, wood)
		b.bar(Vector3(px, 0.85, z + 0.46), Vector3(px, 2.26, z + 0.46), 0.04, GOODS, wood)
	var sheet: Color = Color(0.05, 0.16, 0.46) if kind == "fruit_cart" else Color(0.55, 0.38, 0.06)
	for k: int in 6: # plastic sheet, slack between the poles
		var x0: float = lerpf(-1.05, 1.05, k / 6.0)
		var x1: float = lerpf(-1.05, 1.05, (k + 1) / 6.0)
		var y0: float = -0.07 * sin(PI * k / 6.0)
		var y1: float = -0.07 * sin(PI * (k + 1) / 6.0)
		var q: Array[Vector3] = [Vector3(x0, 2.28 + y0, z + 0.72), Vector3(x1, 2.28 + y1, z + 0.72), Vector3(x1, 2.08 + y1, z - 0.66), Vector3(x0, 2.08 + y0, z - 0.66)]
		b.quad(q[0], q[1], q[2], q[3], GOODS, [], sheet)
		b.quad(q[3], q[2], q[1], q[0], GOODS, [], sheet)
		b.quad(q[0] - Vector3(0, 0.16, 0), q[1] - Vector3(0, 0.16, 0), q[1], q[0], GOODS, [], sheet)
	var ball := [Vector2(0.62, -0.5), Vector2(1.0, 0.1), Vector2(0.62, 0.75), Vector2(0.0, 1.0)]
	if kind == "fruit_cart":
		var cols: Array[Color] = [Color(0.66, 0.24, 0.03), Color(0.24, 0.36, 0.08), Color(0.46, 0.05, 0.04), Color(0.66, 0.50, 0.06)]
		for h: int in 4:
			for k: int in 17: # three layers: 9, 6 and 2
				var layer: int = 0 if k < 9 else (1 if k < 15 else 2)
				var a: float = TAU * k / [8.0, 6.0, 2.0][layer] + h
				var r: float = [0.145, 0.085, 0.045][layer] if k != 8 else 0.0
				b.lathe(Vector3(-0.66 + h * 0.44 + cos(a) * r, 0.93 + layer * 0.085, z + 0.10 + sin(a) * r * 1.5), ball.map(func(p: Vector2) -> Vector2: return p * 0.056),
						GOODS, cols[h].darkened(0.08 * (k % 3)), 7)
		for h: int in 3: # bunches of bananas from the front pole
			var top := Vector3(-0.6 + h * 0.6, 2.06, z + 0.44)
			b.bar(Vector3(top.x, 2.24, top.z), top - Vector3(0, 0.30, 0), 0.02, GOODS, Color(0.16, 0.20, 0.05))
			for k: int in 15:
				var a: float = k * 2.4
				var at: Vector3 = top - Vector3(0, 0.02 * k, 0)
				var side := Vector3(cos(a), 0, sin(a))
				b.bar(at, at + side * 0.09 + Vector3(0, 0.015, 0), 0.034, GOODS, Color(0.66, 0.46, 0.05))
				b.bar(at + side * 0.09 + Vector3(0, 0.015, 0), at + side * 0.12 + Vector3(0, 0.09, 0), 0.028, GOODS, Color(0.60, 0.44, 0.06))
	else:
		var cols: Array[Color] = [Color(0.80, 0.34, 0.02), Color(0.78, 0.74, 0.62), Color(0.62, 0.05, 0.10), Color(0.80, 0.56, 0.04)]
		for h: int in 4: # baskets heaped with blossoms
			var at := Vector3(-0.64 + h * 0.43, 0.87, z + 0.08)
			b.lathe(at, [Vector2(0.15, 0.0), Vector2(0.20, 0.12), Vector2(0.18, 0.12)], GOODS, Color(0.30, 0.19, 0.08), 12)
			for k: int in 26:
				var r: float = 0.175 * sqrt((k + 0.5) / 26.0)
				b.lathe(at + Vector3(cos(k * 2.4) * r, 0.23 - r * 0.62, sin(k * 2.4) * r), ball.map(func(p: Vector2) -> Vector2: return p * 0.036), GOODS, cols[h].darkened(0.10 * (k % 3)), 5)
		for h: int in 9: # garlands along the front
			for k: int in 11 + (h * 5) % 4:
				b.lathe(Vector3(-0.80 + h * 0.20, 2.20 - k * 0.062, z + 0.48), ball.map(func(p: Vector2) -> Vector2: return p * 0.034), GOODS, cols[(h + (1 if k % 5 == 4 else 0)) % 4].darkened(0.08 * (k % 2)), 5)
	b.box(0.62, 0.84, 0.87, 1.02, z - 0.34, z - 0.12, GOODS, Color(0.45, 0.45, 0.44), true) # scales
	b.lathe(Vector3(0.73, 1.02, z - 0.23), [Vector2(0.05, 0.0), Vector2(0.14, 0.05), Vector2(0.13, 0.05), Vector2(0.0, 0.02)], GOODS, Color(0.55, 0.55, 0.53), 12)
	for i: int in b.v.size():
		b.uv[i] = Vector2(1.90, z + 0.05)
	_bulb(b, Vector3(0.0, 1.90, z + 0.05))
	return _mesh(b, solid)


static func _bulb(b: Shopfront.Build, at: Vector3) -> void:
	b.lathe(at, [Vector2(0.0, -0.05), Vector2(0.04, -0.03), Vector2(0.045, 0.01), Vector2(0.02, 0.05)], Shopfront.Part.LAMP, Color.WHITE, 8)
	b.bar(at + Vector3(0, 0.05, 0), at + Vector3(0, 0.24, 0), 0.012, Shopfront.Part.METAL)


static func _mesh(b: Shopfront.Build, solid: Material) -> ArrayMesh:
	var m := ArrayMesh.new()
	b.add_to(m, solid)
	return m
