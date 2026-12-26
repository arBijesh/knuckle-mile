class_name RoadSigns
extends RefCounted
## Puts pictures from the sign sheets on boards. Collect any number of boards in one RoadSigns.Batch per chunk of road
## and it becomes one mesh with at most one surface per sheet, instead of one text object per word.
##   var b := RoadSigns.Batch.new()
##   b.add("ad_tyre", Transform3D(Basis.IDENTITY, Vector3(0, 4.15, 0.11)))      # centre of the face, +Z towards the reader
##   var mesh: ArrayMesh = b.mesh()
## Sizes in metres come from signs.json, so nothing is ever stretched.

const ROOT := "res://assets/textures/signs/"
const FINISH := &"finish_sign" ## group of the finish board's node, see mark_finish()
const EDGE := 0.0004 ## a hair inside the picture, so the free strip round it never shows

static var _signs: Dictionary = {}
static var _sheets: Dictionary = {}
static var _mats: Dictionary[String, ShaderMaterial] = {}


static func _load() -> void:
	if not _signs.is_empty():
		return
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(ROOT + "signs.json"))
	if d is Dictionary:
		_signs = d["signs"]
		_sheets = d["sheets"]
	else:
		push_error("RoadSigns: signs.json is missing (add *.json to the export filter)")


## The finish board is a plain mesh without a Label3D, so race.gd cannot find it by its text. Call mark_finish() on the node
## that carries line_finish, and hide_finish() in _open_road() (free roam) beside the present Label3D search.
static func mark_finish(node: Node3D) -> void:
	node.add_to_group(FINISH)


static func hide_finish(tree: SceneTree) -> void:
	for n: Node in tree.get_nodes_in_group(FINISH):
		(n as Node3D).visible = false


static func has(id: String) -> bool:
	_load()
	return _signs.has(id)


static func size_of(id: String) -> Vector2:
	_load()
	if not _signs.has(id):
		return Vector2.ZERO
	return Vector2(_signs[id]["size"][0], _signs[id]["size"][1])


## Left, top, width and height of the picture as shares of its sheet.
static func uv_of(id: String) -> Rect2:
	_load()
	if not _signs.has(id):
		return Rect2()
	var p: Array = _signs[id]["px"]
	var s: Array = _sheets[_signs[id]["sheet"]]
	return Rect2(float(p[0]) / float(s[0]), float(p[1]) / float(s[1]), float(p[2]) / float(s[0]), float(p[3]) / float(s[1])).grow(-EDGE * 0.5)


static func sheet_of(id: String) -> String:
	_load()
	return String(_signs[id]["sheet"]) if _signs.has(id) else ""


static func material(sheet: String) -> ShaderMaterial:
	if not _mats.has(sheet):
		var m := ShaderMaterial.new()
		m.shader = load("res://assets/shaders/road_sign.gdshader")
		m.set_shader_parameter("color_tex", load(ROOT + "signs_%s_color.webp" % sheet))
		m.set_shader_parameter("surf_tex", load(ROOT + "signs_%s_surf.png" % sheet))
		m.set_shader_parameter("cut", sheet == "road" or sheet == "walls")
		_mats[sheet] = m
	return _mats[sheet]


class Batch:
	var _parts: Dictionary[String, Array] = {}

	## xf: centre of the face, +Z towards the reader. lit: 0 by day, about 1.5 for a board lit from inside at night.
	## flood: light on any painted board from lamps at its foot, half as strong at the top; about 0.4 at night.
	func add(id: String, xf: Transform3D, lit: float = 0.0, tint: Color = Color.WHITE, flood: float = 0.0) -> void:
		if not RoadSigns.has(id):
			push_warning("RoadSigns: no sign '%s'" % id)
			return
		var sheet: String = RoadSigns.sheet_of(id)
		if not _parts.has(sheet):
			_parts[sheet] = []
		_parts[sheet].append([id, xf, lit, tint, flood])

	## A number laid over a stone or board, digit by digit. height in metres.
	func number(text: String, xf: Transform3D, height: float, dark: bool = true, lit: float = 0.0, tint: Color = Color.WHITE) -> void:
		var step: float = height * 0.60
		var x: float = -step * (text.length() - 1) * 0.5
		for ch: String in text:
			var id: String = "num_%s_%s" % ["dark" if dark else "light", "of" if ch == "/" else ch]
			var k: float = height / 0.18
			add(id, xf * Transform3D(Basis.IDENTITY.scaled(Vector3(k, k, 1.0)), Vector3(x, 0, 0)), lit, tint)
			x += step

	## Bend board number i of count (any count up to 99): the yellow board with "i/count" laid 4 mm in front of it.
	func bend(i: int, count: int, xf: Transform3D, lit: float = 0.0, tint: Color = Color.WHITE) -> void:
		add("bend", xf, lit, tint)
		var text: String = "%d/%d" % [i, count]
		number(text, xf * Transform3D(Basis.IDENTITY, Vector3(0.0, -0.095, 0.004)), minf(0.30, 0.76 / (0.60 * text.length())), true, lit, tint)

	## into: a mesh that gets the boards as further surfaces, so a frame and its board stay one node.
	func mesh(into: ArrayMesh = null) -> ArrayMesh:
		var out: ArrayMesh = into if into != null else ArrayMesh.new()
		for sheet: String in _parts:
			var v := PackedVector3Array()
			var n := PackedVector3Array()
			var t := PackedFloat32Array()
			var uv := PackedVector2Array()
			var u2 := PackedVector2Array()
			var c := PackedColorArray()
			var idx := PackedInt32Array()
			for e: Array in _parts[sheet]:
				var h: Vector2 = RoadSigns.size_of(e[0]) * 0.5
				var r: Rect2 = RoadSigns.uv_of(e[0])
				var xf: Transform3D = e[1]
				var nn: Vector3 = xf.basis.z.normalized()
				var tt: Vector3 = xf.basis.x.normalized()
				var first: int = v.size()
				for q: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
					v.append(xf * Vector3(q.x * h.x, q.y * h.y, 0.0))
					n.append(nn)
					t.append_array(PackedFloat32Array([tt.x, tt.y, tt.z, 1.0]))
					uv.append(r.position + r.size * Vector2(q.x * 0.5 + 0.5, 0.5 - q.y * 0.5))
					u2.append(Vector2(e[2], float(e[4]) * (0.75 - q.y * 0.25)))
					c.append(e[3])
				idx.append_array(PackedInt32Array([first, first + 2, first + 1, first, first + 3, first + 2]))
			var a: Array = []
			a.resize(Mesh.ARRAY_MAX)
			a[Mesh.ARRAY_VERTEX] = v
			a[Mesh.ARRAY_NORMAL] = n
			a[Mesh.ARRAY_TANGENT] = t
			a[Mesh.ARRAY_TEX_UV] = uv
			a[Mesh.ARRAY_TEX_UV2] = u2
			a[Mesh.ARRAY_COLOR] = c
			a[Mesh.ARRAY_INDEX] = idx
			out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
			out.surface_set_material(out.get_surface_count() - 1, RoadSigns.material(sheet))
		return out
