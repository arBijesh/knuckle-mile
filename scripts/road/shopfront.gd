class_name Shopfront
extends RefCounted
## Builds Ironside's rows of three shops and what stands in front of them, from plain measurements.
## The front wall is the plane z = 0 with +Z towards the road; one shop is UNIT metres wide.
## Solid parts (road_shop.gdshader): UV = metres along and up, UV2 = (Part, shop number), alpha = shade under covers.
## Panes (road_shop_glass.gdshader): UV = metres inside the room behind, UV2 = (0 shop or 1 flat, shop number + 4 * window).

const UNIT := 5.5
const HALF := UNIT * 1.5
const DEEP := 10.0
const FASCIA := Vector2(3.12, 3.72) ## foot and head of the name board
enum Part {WALL, STONE, WOOD, SIGN, CLOTH, METAL, TILE, PLAIN, THING, LAMP}

## Shops of each row: [upper floors, door (0 left, 1 middle, 2 right), awning (0 none, 1 slope, 2 deep), windows a floor, crown, fire stairs]
const ROWS: Array[Array] = [
	[[1, 0, 1, 2, 0, 0], [1, 1, 0, 3, 1, 0], [1, 2, 2, 2, 2, 0]],
	[[2, 2, 0, 3, 1, 1], [1, 0, 1, 2, 0, 0], [1, 1, 1, 3, 1, 0]],
	[[1, 1, 2, 3, 2, 0], [2, 0, 0, 2, 0, 0], [2, 2, 1, 3, 1, 1]],
	[[1, 2, 0, 2, 1, 0], [1, 1, 1, 2, 2, 0], [2, 0, 0, 3, 0, 1]],
	[[2, 1, 1, 2, 2, 0], [1, 2, 0, 3, 0, 0], [1, 0, 0, 2, 1, 0]],
]
const THINGS: Array[String] = ["cafe", "fruit", "board", "planters", "tyres", "bags", "bench", "cycle"]


class Build:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var u2 := PackedVector2Array()
	var c := PackedColorArray()
	var unit: float = 0.0

	## Corners counter-clockwise as seen from outside.
	func quad(a: Vector3, b: Vector3, d: Vector3, e: Vector3, part: float, uvs: Array[Vector2] = [], tint := Color.WHITE) -> void:
		var f: Vector3 = (b - a).cross(d - a).normalized()
		var t: Array[Vector2] = uvs
		if t.is_empty():
			for p: Vector3 in [a, b, d, e]:
				t.append(Vector2(p.x + p.z, p.y) if absf(f.y) < 0.7 else Vector2(p.x, p.z))
		v.append_array(PackedVector3Array([a, d, b, a, e, d]))
		uv.append_array(PackedVector2Array([t[0], t[2], t[1], t[0], t[3], t[2]]))
		if part > 10.5: # keeps its own colour whatever colour the house is painted
			uv.resize(uv.size() - 6)
			for i: int in 6:
				uv.append(Vector2(tint.r, tint.g))
		for i: int in 6:
			n.append(f)
			u2.append(Vector2(part + (tint.b * 0.9 if part > 10.5 else 0.0), unit))
			c.append(tint)

	func front(x0: float, x1: float, y0: float, y1: float, z: float, part: float, tint := Color.WHITE) -> void:
		if x1 - x0 > 0.001 and y1 - y0 > 0.001:
			quad(Vector3(x0, y0, z), Vector3(x1, y0, z), Vector3(x1, y1, z), Vector3(x0, y1, z), part, [], tint)

	## A box without its back, which always meets a wall unless full is set.
	func box(x0: float, x1: float, y0: float, y1: float, z0: float, z1: float, part: float, tint := Color.WHITE, full := false) -> void:
		var p := func(x: float, y: float, z: float) -> Vector3: return Vector3(x, y, z)
		quad(p.call(x0, y0, z1), p.call(x1, y0, z1), p.call(x1, y1, z1), p.call(x0, y1, z1), part, [], tint)
		quad(p.call(x1, y0, z1), p.call(x1, y0, z0), p.call(x1, y1, z0), p.call(x1, y1, z1), part, [], tint)
		quad(p.call(x0, y0, z0), p.call(x0, y0, z1), p.call(x0, y1, z1), p.call(x0, y1, z0), part, [], tint)
		quad(p.call(x0, y1, z1), p.call(x1, y1, z1), p.call(x1, y1, z0), p.call(x0, y1, z0), part, [], tint)
		quad(p.call(x0, y0, z0), p.call(x1, y0, z0), p.call(x1, y0, z1), p.call(x0, y0, z1), part, [], tint)
		if full:
			quad(p.call(x1, y0, z0), p.call(x0, y0, z0), p.call(x0, y1, z0), p.call(x1, y1, z0), part, [], tint)

	func bar(a: Vector3, b: Vector3, w: float, part: float, tint := Color.WHITE) -> void:
		var d: Vector3 = (b - a).normalized()
		var s: Vector3 = d.cross(Vector3.UP if absf(d.y) < 0.95 else Vector3.RIGHT).normalized() * w * 0.5
		var t: Vector3 = d.cross(s)
		var o: Array[Vector3] = [s + t, -s + t, -s - t, s - t]
		for i: int in 4:
			var j: int = (i + 1) % 4
			quad(a + o[i], a + o[j], b + o[j], b + o[i], part, [], tint)

	## Round body from rings of (radius, height).
	func lathe(at: Vector3, prof: Array, part: float, tint := Color.WHITE, sides: int = 10, lay := Basis.IDENTITY) -> void:
		for k: int in prof.size() - 1:
			var p: Vector2 = prof[k]
			var q: Vector2 = prof[k + 1]
			var slope: float = (p.x - q.x) / maxf(absf(q.y - p.y), 0.001)
			for i: int in sides:
				var from: int = v.size()
				var r0 := Vector3(cos(TAU * i / sides), 0, -sin(TAU * i / sides))
				var r1 := Vector3(cos(TAU * (i + 1) / sides), 0, -sin(TAU * (i + 1) / sides))
				quad(at + lay * (r0 * p.x + Vector3(0, p.y, 0)), at + lay * (r1 * p.x + Vector3(0, p.y, 0)), at + lay * (r1 * q.x + Vector3(0, q.y, 0)), at + lay * (r0 * q.x + Vector3(0, q.y, 0)), part, [], tint)
				for w: int in 6:
					n[from + w] = lay * ((r1 if w in [1, 2, 5] else r0) + Vector3(0, clampf(slope, -4.0, 4.0), 0)).normalized()

	func add_to(m: ArrayMesh, mat: Material) -> void:
		var a: Array = []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = v
		a[Mesh.ARRAY_NORMAL] = n
		a[Mesh.ARRAY_TEX_UV] = uv
		a[Mesh.ARRAY_TEX_UV2] = u2
		a[Mesh.ARRAY_COLOR] = c
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		m.surface_set_material(m.get_surface_count() - 1, mat)


static func row(style: int, solid: Material, glass: Material) -> ArrayMesh:
	var b := Build.new()
	var g := Build.new()
	for i: int in 3:
		b.unit = i
		g.unit = i
		_shop(b, g, -HALF + UNIT * i, ROWS[style][i])
	var m := ArrayMesh.new()
	b.add_to(m, solid)
	g.add_to(m, glass)
	return m


## Height of the wall at the crown, so neighbours do not share one roof line.
static func _top(spec: Array) -> float:
	return 4.0 + 3.3 * int(spec[0]) + [0.55, 0.9, 0.35][int(spec[4])]


static func _shop(b: Build, g: Build, x: float, spec: Array) -> void:
	var e: float = x + UNIT
	var top: float = _top(spec)
	var shade := Color(1, 1, 1, 0.45 if int(spec[2]) > 0 else 0.8)
	# side walls, roof and back
	b.quad(Vector3(e, 0, 0), Vector3(e, 0, -DEEP), Vector3(e, top, -DEEP), Vector3(e, top, 0), Part.PLAIN)
	b.quad(Vector3(x, 0, -DEEP), Vector3(x, 0, 0), Vector3(x, top, 0), Vector3(x, top, -DEEP), Part.PLAIN)
	b.quad(Vector3(x, top - 0.4, 0), Vector3(e, top - 0.4, 0), Vector3(e, top - 0.4, -DEEP), Vector3(x, top - 0.4, -DEEP), Part.PLAIN)

	# street level: piers, stall riser, windows, a door set back from the pavement
	var x0: float = x + 0.32
	var x1: float = e - 0.32
	for p: float in [x, e - 0.32]:
		b.box(p, p + 0.32, 0.0, 3.0, 0.0, 0.10, Part.WOOD, shade)
		b.box(p - 0.0, p + 0.32, 0.0, 0.42, 0.10, 0.15, Part.STONE, shade)
		b.box(p + 0.07, p + 0.25, 0.62, 2.72, 0.10, 0.115, Part.WOOD, shade)
		b.box(p, p + 0.32, 2.92, 3.86, 0.10, 0.30, Part.WOOD) # carved ends of the name board
	var door: float = [x0 + 0.05, x + UNIT * 0.5 - 0.62, x1 - 1.29][int(spec[1])]
	var bays: Array[Vector2] = []
	for w: Vector2 in [Vector2(x0, door), Vector2(door + 1.24, x1)]:
		if w.y - w.x > 0.4:
			bays.append(w)
	for w: Vector2 in bays:
		b.box(w.x, w.y, 0.0, 0.52, -0.3, 0.04, Part.TILE, shade)
		b.box(w.x, w.y, 0.52, 0.60, -0.3, 0.09, Part.STONE, shade)
		b.box(w.x, w.y, 2.36, 2.42, -0.06, 0.0, Part.WOOD, shade)
		b.box(w.x, w.y, 2.92, 3.02, -0.06, 0.02, Part.WOOD, shade)
		var panes: int = maxi(1, roundi((w.y - w.x) / 1.5))
		for k: int in panes + 1:
			var mx: float = clampf(lerpf(w.x, w.y, float(k) / panes), w.x + 0.03, w.y - 0.03)
			b.box(mx - 0.03, mx + 0.03, 0.60, 2.95, -0.06, 0.0, Part.WOOD, shade)
		_pane(g, Vector3(w.x, 0.60, -0.03), Vector3(w.y, 2.95, -0.03), x)
	var cave := Color(1, 1, 1, 0.3)
	b.quad(Vector3(door, 0.02, 0), Vector3(door + 1.24, 0.02, 0), Vector3(door + 1.24, 0.02, -0.9), Vector3(door, 0.02, -0.9), Part.TILE, [], cave)
	b.quad(Vector3(door, 2.95, -0.9), Vector3(door + 1.24, 2.95, -0.9), Vector3(door + 1.24, 2.95, 0), Vector3(door, 2.95, 0), Part.WOOD, [], cave)
	for sg: float in [-1.0, 1.0]: # the shop window turns the corner into the doorway
		var dx: float = door if sg < 0.0 else door + 1.24
		var p0 := Vector3(dx, 0.0, 0.0 if sg < 0.0 else -0.9)
		var p1 := Vector3(dx, 0.0, -0.9 if sg < 0.0 else 0.0)
		var lift: float = 0.6 if bays.size() == 2 or (int(spec[1]) == 0) == (sg > 0.0) else 2.95
		b.quad(p0, p1, p1 + Vector3(0, lift, 0), p0 + Vector3(0, lift, 0), Part.WOOD, [], cave)
		if lift < 1.0:
			g.quad(p0 + Vector3(0, 0.6, 0), p1 + Vector3(0, 0.6, 0), p1 + Vector3(0, 2.95, 0), p0 + Vector3(0, 2.95, 0), 0.0,
					[Vector2(dx - x, 0.6), Vector2(dx - x, 0.6), Vector2(dx - x, 2.95), Vector2(dx - x, 2.95)])
	for r: Array in [[door, door + 0.13, 0.0, 2.95], [door + 1.11, door + 1.24, 0.0, 2.95], [door + 0.13, door + 1.11, 0.0, 0.32], [door + 0.13, door + 1.11, 2.12, 2.24], [door + 0.13, door + 1.11, 2.83, 2.95]]:
		b.box(r[0], r[1], r[2], r[3], -0.95, -0.88, Part.WOOD, cave)
	b.box(door + 0.16, door + 0.20, 0.95, 1.35, -0.88, -0.83, Part.METAL, cave)
	_pane(g, Vector3(door + 0.13, 0.32, -0.91), Vector3(door + 1.11, 2.83, -0.91), x)

	# name board with its own lamps, and the awning below it
	b.box(x + 0.32, e - 0.32, FASCIA.x - 0.12, FASCIA.x, 0.0, 0.16, Part.WOOD)
	b.quad(Vector3(x + 0.32, FASCIA.x, 0.13), Vector3(e - 0.32, FASCIA.x, 0.13), Vector3(e - 0.32, FASCIA.y, 0.17), Vector3(x + 0.32, FASCIA.y, 0.17), Part.SIGN, [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])
	b.box(x + 0.20, e - 0.20, FASCIA.y, FASCIA.y + 0.08, 0.0, 0.26, Part.WOOD)
	b.box(x + 0.12, e - 0.12, FASCIA.y + 0.08, FASCIA.y + 0.15, 0.0, 0.34, Part.STONE)
	if int(spec[2]) != 1:
		for k: int in 3:
			var lx: float = x + UNIT * (0.2 + 0.3 * k)
			b.bar(Vector3(lx, 3.95, 0.05), Vector3(lx, 4.08, 0.42), 0.03, Part.METAL)
			b.bar(Vector3(lx, 4.08, 0.42), Vector3(lx, 3.98, 0.52), 0.03, Part.METAL)
			b.lathe(Vector3(lx, 3.84, 0.52), [Vector2(0.13, 0), Vector2(0.11, 0.07), Vector2(0.03, 0.15)], Part.METAL, Color.WHITE, 8)
			b.quad(Vector3(lx - 0.08, 3.85, 0.44), Vector3(lx + 0.08, 3.85, 0.44), Vector3(lx + 0.08, 3.85, 0.60), Vector3(lx - 0.08, 3.85, 0.60), Part.LAMP)
	if int(spec[2]) > 0:
		var out: float = 1.05 if int(spec[2]) == 1 else 1.45
		var hang: float = 2.42 if int(spec[2]) == 1 else 2.36
		var ax: float = x + 0.12
		var bx: float = e - 0.12
		var waves: int = 9
		for k: int in waves: # cloth sags a little between its ribs
			var u0: float = lerpf(ax, bx, float(k) / waves)
			var u1: float = lerpf(ax, bx, float(k + 1) / waves)
			var mid := Vector3((u0 + u1) * 0.5, (3.06 + hang) * 0.5 - 0.035, (0.16 + out) * 0.5)
			for h: Array in [[u0, mid.x], [mid.x, u1]]:
				var dip0: float = 0.0 if h[0] == u0 else 0.03
				var dip1: float = 0.03 if h[0] == u0 else 0.0
				var q: Array[Vector3] = [Vector3(h[0], hang - dip0, out), Vector3(h[1], hang - dip1, out), Vector3(h[1], 3.06, 0.16), Vector3(h[0], 3.06, 0.16)]
				b.quad(q[0], q[1], q[2], q[3], Part.CLOTH, [Vector2(h[0] - x, 0), Vector2(h[1] - x, 0), Vector2(h[1] - x, 1), Vector2(h[0] - x, 1)])
				b.quad(q[3] + Vector3(0, -0.02, 0), q[2] + Vector3(0, -0.02, 0), q[1] + Vector3(0, -0.02, 0), q[0] + Vector3(0, -0.02, 0), Part.CLOTH, [Vector2(h[0] - x, 1), Vector2(h[1] - x, 1), Vector2(h[1] - x, 0), Vector2(h[0] - x, 0)], Color(1, 1, 1, 0.35))
			b.quad(Vector3(u0, hang - 0.18, out), Vector3(mid.x, hang - 0.25, out), Vector3(mid.x, hang - 0.03, out), Vector3(u0, hang, out), Part.CLOTH, [Vector2(u0 - x, 0), Vector2(mid.x - x, 0), Vector2(mid.x - x, 0), Vector2(u0 - x, 0)])
			b.quad(Vector3(mid.x, hang - 0.25, out), Vector3(u1, hang - 0.18, out), Vector3(u1, hang, out), Vector3(mid.x, hang - 0.03, out), Part.CLOTH, [Vector2(mid.x - x, 0), Vector2(u1 - x, 0), Vector2(u1 - x, 0), Vector2(mid.x - x, 0)])
		for sg: float in [ax, bx]:
			b.bar(Vector3(sg, 2.55, 0.12), Vector3(sg, hang, out), 0.035, Part.METAL)

	# upper floors
	for f: int in int(spec[0]):
		var y: float = 4.0 + 3.3 * f
		var count: int = int(spec[3])
		var wide: float = 1.15 if count == 2 else 0.92
		var tall: float = 1.75
		var from: float = x
		b.front(x, e, 3.7 if f == 0 else y, y + 0.75, 0.0, Part.WALL)
		b.front(x, e, y + 0.75 + tall, y + 3.3, 0.0, Part.WALL)
		for k: int in count:
			var mid: float = x + UNIT * (k + 0.5) / count
			b.front(from, mid - wide * 0.5, y + 0.75, y + 0.75 + tall, 0.0, Part.WALL)
			from = mid + wide * 0.5
			_window(b, g, mid, wide, y + 0.75, tall, f * 3 + k)
		b.front(from, e, y + 0.75, y + 0.75 + tall, 0.0, Part.WALL)
		if f > 0:
			b.box(x, e, y - 0.06, y + 0.10, 0.0, 0.07, Part.STONE)
	if int(spec[5]) == 1:
		_fire_stairs(b, x + 0.5, x + UNIT - 0.5, int(spec[0]))
	elif int(spec[3]) == 2: # an air conditioner under one window
		b.box(x + UNIT * 0.25 - 0.36, x + UNIT * 0.25 + 0.36, 4.86, 5.28, -0.1, 0.42, Part.THING, Color(0.50, 0.50, 0.47))
		b.front(x + UNIT * 0.25 - 0.30, x + UNIT * 0.25 + 0.30, 4.91, 5.23, 0.425, Part.THING, Color(0.16, 0.16, 0.16))
	b.lathe(Vector3(e - 0.14, 0.2, 0.17), [Vector2(0.05, 0), Vector2(0.05, top - 1.0), Vector2(0.10, top - 0.9), Vector2(0.10, top - 0.7)], Part.METAL, Color.WHITE, 6)

	# crown
	var roof: float = 4.0 + 3.3 * int(spec[0])
	b.front(x, e, roof, top, 0.0, Part.WALL)
	match int(spec[4]):
		0:
			b.box(x, e, top - 0.24, top - 0.10, 0.0, 0.16, Part.STONE)
			b.box(x, e, top - 0.10, top, -0.25, 0.26, Part.STONE)
		1:
			for k: int in 14:
				var bx: float = x + 0.12 + k * (UNIT - 0.24) / 13.0
				b.box(bx - 0.06, bx + 0.06, top - 0.46, top - 0.22, 0.0, 0.26, Part.STONE)
			b.box(x, e, top - 0.56, top - 0.46, 0.0, 0.10, Part.STONE)
			b.box(x, e, top - 0.22, top - 0.08, 0.0, 0.38, Part.STONE)
			b.box(x, e, top - 0.08, top, -0.25, 0.46, Part.STONE)
		2:
			b.box(x, e, top - 0.10, top, -0.25, 0.08, Part.STONE)
			b.front(x + 1.5, e - 1.5, top, top + 0.55, 0.0, Part.WALL)
			b.box(x + 1.4, e - 1.4, top + 0.55, top + 0.65, -0.25, 0.10, Part.STONE)
			b.quad(Vector3(e - 1.5, top, 0), Vector3(e - 1.5, top, -0.25), Vector3(e - 1.5, top + 0.55, -0.25), Vector3(e - 1.5, top + 0.55, 0), Part.WALL)
			b.quad(Vector3(x + 1.5, top, -0.25), Vector3(x + 1.5, top, 0), Vector3(x + 1.5, top + 0.55, 0), Vector3(x + 1.5, top + 0.55, -0.25), Part.WALL)


static func _pane(g: Build, a: Vector3, d: Vector3, x: float) -> void:
	g.quad(a, Vector3(d.x, a.y, a.z), d, Vector3(a.x, d.y, a.z), 0.0, [Vector2(a.x - x, a.y), Vector2(d.x - x, a.y), Vector2(d.x - x, d.y), Vector2(a.x - x, d.y)])


static func _window(b: Build, g: Build, mid: float, wide: float, y: float, tall: float, number: int) -> void:
	const IN := -0.16
	var l: float = mid - wide * 0.5
	var r: float = mid + wide * 0.5
	var top: float = y + tall
	var dim := Color(1, 1, 1, 0.6)
	b.quad(Vector3(l, y, 0), Vector3(l, y, IN), Vector3(l, top, IN), Vector3(l, top, 0), Part.WALL, [], dim)
	b.quad(Vector3(r, y, IN), Vector3(r, y, 0), Vector3(r, top, 0), Vector3(r, top, IN), Part.WALL, [], dim)
	b.quad(Vector3(l, top, IN), Vector3(r, top, IN), Vector3(r, top, 0), Vector3(l, top, 0), Part.WALL, [], dim)
	b.box(l - 0.10, r + 0.10, y - 0.10, y, IN, 0.10, Part.STONE)
	b.box(l - 0.14, r + 0.14, top, top + 0.22, 0.0, 0.05, Part.STONE)
	for s: Array in [[l, l + 0.05, y, top], [r - 0.05, r, y, top], [l, r, y, y + 0.07], [l, r, top - 0.05, top], [l, r, y + tall * 0.5 - 0.03, y + tall * 0.5 + 0.03]]:
		b.box(s[0], s[1], s[2], s[3], IN, IN + 0.05, Part.WOOD, Color(1, 1, 1, 0.7))
	var from: int = g.u2.size()
	g.quad(Vector3(l, y, IN), Vector3(r, y, IN), Vector3(r, top, IN), Vector3(l, top, IN), 1.0,
			[Vector2(1.5 - wide * 0.5, 0.75), Vector2(1.5 + wide * 0.5, 0.75), Vector2(1.5 + wide * 0.5, 0.75 + tall), Vector2(1.5 - wide * 0.5, 0.75 + tall)])
	for i: int in 6:
		g.u2[from + i] = Vector2(1.0, g.unit + 4.0 * number)


static func _fire_stairs(b: Build, x0: float, x1: float, floors: int) -> void:
	for f: int in floors:
		var y: float = 4.55 + 3.3 * f
		b.box(x0, x1, y, y + 0.05, 0.0, 1.0, Part.METAL, Color.WHITE)
		for h: float in [0.5, 1.0]:
			b.bar(Vector3(x0, y + h, 0.98), Vector3(x1, y + h, 0.98), 0.035, Part.METAL)
			b.bar(Vector3(x0, y + h, 0.0), Vector3(x0, y + h, 0.98), 0.035, Part.METAL)
			b.bar(Vector3(x1, y + h, 0.0), Vector3(x1, y + h, 0.98), 0.035, Part.METAL)
		var posts: int = 14
		for k: int in posts + 1:
			var px: float = lerpf(x0, x1, float(k) / posts)
			b.bar(Vector3(px, y, 0.98), Vector3(px, y + 1.0, 0.98), 0.018, Part.METAL)
		if f + 1 < floors: # a flight up to the next landing
			for z: float in [0.35, 0.85]:
				b.bar(Vector3(x0 + 0.5, y, z), Vector3(x1 - 0.5, y + 3.3, z), 0.06, Part.METAL)
			for k: int in 11:
				var t: float = (k + 0.5) / 11.0
				b.box(lerpf(x0 + 0.5, x1 - 0.5, t) - 0.10, lerpf(x0 + 0.5, x1 - 0.5, t) + 0.10, y + 3.3 * t, y + 3.3 * t + 0.03, 0.35, 0.85, Part.METAL, Color.WHITE, true)


## What stands outside a shop: drawn from the wall outwards, centred on the shop.
static func thing(kind: String, solid: Material) -> ArrayMesh:
	var b := Build.new()
	var wood := Color(0.36, 0.22, 0.11)
	var iron := Color(0.05, 0.05, 0.055)
	match kind:
		"cafe":
			for t: float in [-1.35, 1.2]:
				b.lathe(Vector3(t, 0, 1.15), [Vector2(0.22, 0), Vector2(0.20, 0.03), Vector2(0.03, 0.06), Vector2(0.03, 0.70), Vector2(0.33, 0.72), Vector2(0.33, 0.75), Vector2(0.0, 0.75)], Part.THING, iron, 12)
				b.lathe(Vector3(t + 0.08, 0.75, 1.1), [Vector2(0.04, 0), Vector2(0.045, 0.10), Vector2(0.0, 0.10)], Part.THING, Color(0.6, 0.58, 0.52), 8)
				for sg: float in [-1.0, 1.0]:
					var cx: float = t + sg * 0.58
					b.box(cx - 0.19, cx + 0.19, 0.43, 0.46, 0.96, 1.34, Part.THING, wood, true)
					for k: Vector2 in [Vector2(-0.17, 0.98), Vector2(0.17, 0.98), Vector2(-0.17, 1.32), Vector2(0.17, 1.32)]:
						b.bar(Vector3(cx + k.x * 1.15, 0, k.y), Vector3(cx + k.x, 0.88 if k.x * sg > 0.0 else 0.44, k.y), 0.025, Part.THING, iron)
					for h: float in [0.62, 0.74, 0.86]:
						b.box(cx + sg * 0.17 - 0.012, cx + sg * 0.17 + 0.012, h - 0.04, h + 0.02, 0.97, 1.33, Part.THING, wood, true)
		"fruit":
			var cols: Array[Color] = [Color(0.62, 0.17, 0.03), Color(0.50, 0.03, 0.02), Color(0.64, 0.46, 0.05), Color(0.16, 0.32, 0.05), Color(0.55, 0.30, 0.03), Color(0.30, 0.04, 0.09)]
			for i: int in 6:
				var cx: float = -1.75 + i * 0.7
				for step: int in 2:
					var y: float = 0.42 + step * 0.30
					var z: float = 0.92 - step * 0.42
					var tilt := Basis(Vector3.RIGHT, 0.32)
					b.box(cx - 0.31, cx + 0.31, y, y + 0.16, z - 0.20, z + 0.20, Part.THING, wood)
					for k: int in 24:
						var at := Vector3(cx - 0.25 + (k % 6) * 0.10, y + 0.16 + 0.02 * ((k * 7) % 3), z - 0.15 + int(k / 6.0) * 0.10)
						b.lathe(at, [Vector2(0.052, -0.01), Vector2(0.040, 0.035), Vector2(0.0, 0.052)], Part.THING, cols[(i + step * 2) % 6].darkened(0.06 * (k % 4)), 6, tilt)
			b.box(-2.1, 2.1, 0.0, 0.42, 0.30, 1.05, Part.THING, Color(0.20, 0.13, 0.07))
		"board":
			for sg: float in [-1.0, 1.0]:
				var q: Array[Vector3] = [Vector3(1.0, 0.0, 1.35 + sg * 0.26), Vector3(1.62, 0.0, 1.35 + sg * 0.26), Vector3(1.62, 1.05, 1.35), Vector3(1.0, 1.05, 1.35)]
				if sg < 0.0:
					q = [q[1], q[0], q[3], q[2]]
				b.quad(q[0], q[1], q[2], q[3], Part.THING, [], Color(0.045, 0.05, 0.048))
				for e: int in 4:
					b.bar(q[e], q[(e + 1) % 4], 0.05, Part.THING, wood)
				for k: int in 6:
					var w: float = 0.40 - 0.09 * ((k * 5) % 3)
					var at: Vector3 = q[0].lerp(q[3], 0.86 - k * 0.12) + (q[1] - q[0]).normalized() * (0.31 - w * 0.5)
					var along: Vector3 = (q[1] - q[0]).normalized()
					var off: Vector3 = (q[1] - q[0]).cross(q[3] - q[0]).normalized() * 0.008
					b.quad(at + off, at + off + along * w, at + off + along * w + (q[3] - q[0]).normalized() * 0.035, at + off + (q[3] - q[0]).normalized() * 0.035, Part.THING, [], Color(0.66, 0.62, 0.50))
		"planters":
			for sg: float in [-1.0, 1.0]:
				b.box(sg * 2.2 - 0.3, sg * 2.2 + 0.3, 0.0, 0.48, 0.35, 0.95, Part.THING, Color(0.20, 0.19, 0.18), true)
				for k: int in 70: # leaves
					var a: float = k * 2.4
					var rr: float = 0.32 * sqrt(fposmod(k * 0.618, 1.0))
					var at := Vector3(sg * 2.2 + cos(a) * rr, 0.50 + 0.62 * fposmod(k * 0.377, 1.0) * (1.15 - rr * 1.6), 0.65 + sin(a) * rr)
					var d := Vector3(cos(a) * 0.12, 0.10, sin(a) * 0.12)
					var s := Vector3(-sin(a), 0.3, cos(a)) * 0.05
					var leaf := Color(0.05, 0.13 + 0.09 * fposmod(k * 0.27, 1.0), 0.035)
					b.quad(at - s, at + d * 0.5 - s * 0.4, at + d, at + s, Part.THING, [], leaf)
					b.quad(at + s, at + d, at + d * 0.5 - s * 0.4, at - s, Part.THING, [], leaf)
		"tyres":
			for t: Vector3 in [Vector3(-2.0, 5, 0.6), Vector3(-1.35, 3, 0.75), Vector3(1.9, 4, 0.6)]:
				for k: int in int(t.y):
					b.lathe(Vector3(t.x + 0.03 * (k % 2), k * 0.21, t.z), [Vector2(0.19, 0.03), Vector2(0.24, 0.0), Vector2(0.31, 0.03), Vector2(0.33, 0.10), Vector2(0.31, 0.18), Vector2(0.24, 0.21), Vector2(0.18, 0.18), Vector2(0.16, 0.06)], Part.THING, Color(0.028, 0.028, 0.03), 16)
		"bags":
			for t: Vector4 in [Vector4(-2.1, 0, 0.55, 1.0), Vector4(-1.62, 0, 0.72, 0.85), Vector4(-1.9, 0.0, 1.05, 0.75), Vector4(-1.85, 0.38, 0.62, 0.7)]:
				b.lathe(Vector3(t.x, t.y, t.z), [Vector2(0.20, 0), Vector2(0.30, 0.10), Vector2(0.31, 0.26), Vector2(0.20, 0.44), Vector2(0.05, 0.53), Vector2(0.09, 0.62)].map(func(p: Vector2) -> Vector2: return p * t.w), Part.THING, Color(0.022, 0.024, 0.026), 9)
			b.box(-1.3, -0.75, 0.0, 0.38, 0.45, 0.85, Part.THING, Color(0.42, 0.31, 0.19), true)
			b.box(-1.22, -0.80, 0.38, 0.64, 0.48, 0.80, Part.THING, Color(0.38, 0.28, 0.17), true)
		"bench":
			for k: int in 4:
				b.box(-0.9, 0.9, 0.43, 0.46, 0.36 + k * 0.115, 0.46 + k * 0.115, Part.THING, wood, true)
			for k: int in 3:
				b.box(-0.9, 0.9, 0.56 + k * 0.13, 0.66 + k * 0.13, 0.27, 0.30, Part.THING, wood, true)
			for sg: float in [-0.75, 0.75]:
				b.bar(Vector3(sg, 0, 0.80), Vector3(sg, 0.45, 0.76), 0.045, Part.THING, iron)
				b.bar(Vector3(sg, 0, 0.34), Vector3(sg, 0.92, 0.25), 0.045, Part.THING, iron)
				b.bar(Vector3(sg, 0.42, 0.30), Vector3(sg, 0.42, 0.80), 0.045, Part.THING, iron)
		"cycle":
			var paint := Color(0.12, 0.28, 0.33)
			for wx: float in [0.35, 1.40]:
				for i: int in 20:
					var a := Vector3(wx + cos(TAU * i / 20.0) * 0.33, 0.34 + sin(TAU * i / 20.0) * 0.33, 0.45)
					var e := Vector3(wx + cos(TAU * (i + 1) / 20.0) * 0.33, 0.34 + sin(TAU * (i + 1) / 20.0) * 0.33, 0.45)
					b.bar(a, e, 0.035, Part.THING, iron)
					if i % 2 == 0:
						b.bar(Vector3(wx, 0.34, 0.45), a, 0.006, Part.THING, Color(0.5, 0.5, 0.5))
			var hub := Vector3(0.82, 0.30, 0.45)
			var seat := Vector3(0.70, 0.80, 0.45)
			var head := Vector3(1.22, 0.84, 0.45)
			for l: Array in [[hub, seat], [hub, head], [seat + Vector3(0.02, -0.06, 0), head], [Vector3(0.35, 0.34, 0.45), hub], [Vector3(0.35, 0.34, 0.45), seat], [head, Vector3(1.40, 0.34, 0.45)], [head, head + Vector3(-0.04, 0.16, 0)]]:
				b.bar(l[0], l[1], 0.032, Part.THING, paint)
			b.box(0.56, 0.82, 0.86, 0.91, 0.38, 0.52, Part.THING, iron, true)
			b.bar(seat, seat + Vector3(-0.01, 0.08, 0), 0.028, Part.THING, Color(0.5, 0.5, 0.5))
			b.bar(head + Vector3(-0.04, 0.16, -0.26), head + Vector3(-0.04, 0.16, 0.26), 0.028, Part.THING, iron)
			for px: float in [0.15, 1.6]:
				b.bar(Vector3(px, 0, 0.62), Vector3(px, 0.8, 0.62), 0.05, Part.THING, Color(0.45, 0.45, 0.45))
			b.bar(Vector3(0.15, 0.8, 0.62), Vector3(1.6, 0.8, 0.62), 0.05, Part.THING, Color(0.45, 0.45, 0.45))
	var m := ArrayMesh.new()
	b.add_to(m, solid)
	return m
