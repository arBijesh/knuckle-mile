class_name RoadShape
extends RefCounted
## Collects triangles for painted metal, timber and board work.

var v := PackedVector3Array()
var n := PackedVector3Array()
var c := PackedColorArray()
var u2 := PackedVector2Array()


## Counter-clockwise corners seen from outside.
func tri(a: Vector3, b: Vector3, d: Vector3, col: Color, em: float = 0.0, metal: float = 0.0,
		na: Vector3 = Vector3.ZERO, nb: Vector3 = Vector3.ZERO, nd: Vector3 = Vector3.ZERO) -> void:
	var f: Vector3 = (b - a).cross(d - a).normalized()
	v.append_array(PackedVector3Array([a, d, b]))
	n.append_array(PackedVector3Array([na if na != Vector3.ZERO else f, nd if nd != Vector3.ZERO else f, nb if nb != Vector3.ZERO else f]))
	c.append_array(PackedColorArray([col, col, col]))
	var e := Vector2(em, metal)
	u2.append_array(PackedVector2Array([e, e, e]))


func quad(a: Vector3, b: Vector3, d: Vector3, e: Vector3, col: Color, em: float = 0.0, metal: float = 0.0) -> void:
	tri(a, b, d, col, em, metal)
	tri(a, d, e, col, em, metal)


func box(centre: Vector3, size: Vector3, col: Color, em: float = 0.0, metal: float = 0.0, b: Basis = Basis.IDENTITY) -> void:
	var h: Vector3 = size * 0.5
	var p: Array[Vector3] = []
	for i: int in 8:
		p.append(centre + b * Vector3(h.x if i & 1 else -h.x, h.y if i & 2 else -h.y, h.z if i & 4 else -h.z))
	quad(p[4], p[5], p[7], p[6], col, em, metal)
	quad(p[1], p[0], p[2], p[3], col, em, metal)
	quad(p[5], p[1], p[3], p[7], col, em, metal)
	quad(p[0], p[4], p[6], p[2], col, em, metal)
	quad(p[6], p[7], p[3], p[2], col, em, metal)
	quad(p[0], p[1], p[5], p[4], col, em, metal)


## A straight square bar between two points.
func beam(a: Vector3, b: Vector3, w: float, col: Color, metal: float = 0.0) -> void:
	var d: Vector3 = b - a
	if d.length() < 0.001:
		return
	var up: Vector3 = Vector3.UP if absf(d.normalized().y) < 0.95 else Vector3.RIGHT
	box((a + b) * 0.5, Vector3(w, w, d.length()), col, 0.0, metal, Basis.looking_at(d, up))


func tube(a: Vector3, b: Vector3, r0: float, r1: float, sides: int, col: Color, metal: float = 0.0, em: float = 0.0, caps: bool = true) -> void:
	var d: Vector3 = (b - a).normalized()
	var s: Vector3 = d.cross(Vector3.UP if absf(d.y) < 0.95 else Vector3.RIGHT).normalized()
	var t: Vector3 = d.cross(s)
	for i: int in sides:
		var a0: float = TAU * i / sides
		var a1: float = TAU * (i + 1) / sides
		var n0: Vector3 = s * cos(a0) + t * sin(a0)
		var n1: Vector3 = s * cos(a1) + t * sin(a1)
		tri(a + n0 * r0, a + n1 * r0, b + n1 * r1, col, em, metal, n0, n1, n1)
		tri(a + n0 * r0, b + n1 * r1, b + n0 * r1, col, em, metal, n0, n1, n0)
		if caps:
			tri(b, b + n0 * r1, b + n1 * r1, col, em, metal, d, d, d)
			tri(a, a + n1 * r0, a + n0 * r0, col, em, metal, -d, -d, -d)


## Square lattice mast: four chords with zig-zag bracing. side is any axis across it.
func truss(a: Vector3, b: Vector3, w: float, bays: int, bar: float, col: Color, side: Vector3) -> void:
	var d: Vector3 = (b - a).normalized()
	var t: Vector3 = d.cross(side).normalized()
	var off: Array[Vector3] = [side + t, side - t, -side - t, -side + t]
	for o: Vector3 in off:
		beam(a + o * w * 0.5, b + o * w * 0.5, bar, col, 0.6)
	for i: int in bays:
		var p0: Vector3 = a.lerp(b, float(i) / bays)
		var p1: Vector3 = a.lerp(b, float(i + 1) / bays)
		for k: int in 4:
			var o0: Vector3 = off[k] * w * 0.5
			var o1: Vector3 = off[(k + 1) % 4] * w * 0.5
			beam(p0 + o0, p1 + o1, bar * 0.55, col, 0.6)
			beam(p1 + o0, p1 + o1, bar * 0.55, col, 0.6)


func mesh(solid: Material) -> ArrayMesh:
	var m := ArrayMesh.new()
	if v.is_empty():
		return m
	var a: Array = []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = n
	a[Mesh.ARRAY_COLOR] = c
	a[Mesh.ARRAY_TEX_UV2] = u2
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	m.surface_set_material(0, solid)
	return m
