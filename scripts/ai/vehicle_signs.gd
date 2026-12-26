class_name VehicleSigns
extends RefCounted
## Number plates and painted words on the vehicles made for the Indian roads. The models carry empty panels; here one small
## mesh with a picture a few millimetres in front of each panel is laid over them, so many lorries share one model.
## The numbers on the plates come from NumberPlates. The words come from the sign sheet "vehicles" in assets/textures/signs;
## while that sheet is missing the panels stay empty.

const SIGNS := "res://assets/textures/signs/"
const SHADER := "res://assets/shaders/road_sign.gdshader"
const OFF := 0.004             ## metres in front of the panel
const LINES: Array[String] = ["tail_horn", "tail_home", "tail_distance", "tail_work", "tail_again"]
const FAR := 130.0             ## metres, seen as long as their colour is
const LED := 1.6               ## glow of the destination boards

## What goes there, middle of the panel, the way it faces, room (width, height).
## "line0" to "line2" are different painted lines, "to" is where the bus goes, "plate" its number.
const PANELS := {
	"lorry": [
		["plate", Vector3(0.0, 0.62, -3.78), Vector3(0, 0, -1), Vector2(0.48, 0.12)],
		["plate", Vector3(0.70, 0.94, 3.71), Vector3(0, 0, 1), Vector2(0.33, 0.20)],
		["line0", Vector3(0.0, 1.512, 3.778), Vector3(0, 0, 1), Vector2(1.5, 0.30)],
		["line1", Vector3(-0.12, 0.945, 3.71), Vector3(0, 0, 1), Vector2(1.1, 0.22)],
		["line2", Vector3(0.0, 2.775, -3.525), Vector3(0, 0, -1), Vector2(1.5, 0.21)],
		["line1", Vector3(1.24, 1.512, 0.922), Vector3(1, 0, 0), Vector2(2.2, 0.33)],
		["line1", Vector3(-1.24, 1.512, 0.922), Vector3(-1, 0, 0), Vector2(2.2, 0.33)]],
	"auto_passenger": [
		["plate", Vector3(0.0, 0.60, -1.255), Vector3(0, 0.02, -1), Vector2(0.19, 0.09)],
		["plate", Vector3(0.0, 0.467, 1.3757), Vector3(0, 0.10, 1), Vector2(0.172, 0.086)],
		["auto_smile", Vector3(0.0, 0.847, 1.286), Vector3(0, 0.15, 0.99), Vector2(0.62, 0.104)],
		["auto_smile", Vector3(0.0, 1.626, -0.961), Vector3(0, -0.11, -0.99), Vector2(0.80, 0.090)]],
	"hatch_small": [
		["plate", Vector3(0.000, 0.455, -1.809), Vector3(0.000, 0.030, -1.000), Vector2(0.330, 0.081)],
		["plate", Vector3(0.000, 0.655, 1.759), Vector3(0.000, 0.100, 0.995), Vector2(0.330, 0.081)]],
	"saloon": [
		["plate", Vector3(0.000, 0.432, -2.139), Vector3(0.000, 0.000, -1.000), Vector2(0.388, 0.095)],
		["plate", Vector3(0.000, 0.665, 2.084), Vector3(0.000, -0.020, 1.000), Vector2(0.388, 0.095)]],
	"taxi": [
		["plate", Vector3(0.000, 0.432, -2.139), Vector3(0.000, 0.000, -1.000), Vector2(0.388, 0.095)],
		["plate", Vector3(0.000, 0.665, 2.084), Vector3(0.000, -0.020, 1.000), Vector2(0.388, 0.095)]],
	"truck_mini": [
		["plate", Vector3(0.000, 0.455, -1.863), Vector3(0.000, 0.000, -1.000), Vector2(0.330, 0.081)],
		["plate", Vector3(0.000, 0.470, 1.877), Vector3(0.000, 0.000, 1.000), Vector2(0.330, 0.081)],
		["line0", Vector3(0.000, 0.850, 1.891), Vector3(0.000, 0.000, 1.000), Vector2(1.160, 0.195)]],
	"bus_town": [
		["plate", Vector3(0.0, 0.50, -5.244), Vector3(0, 0, -1), Vector2(0.50, 0.11)],
		["plate", Vector3(0.0, 0.915, 5.188), Vector3(0, 0, 1), Vector2(0.50, 0.11)],
		["to", Vector3(0.0, 2.507, -5.01), Vector3(0, 0.17, -0.99), Vector2(1.576, 0.237)],
		["to", Vector3(-0.24, 2.48, 5.13), Vector3(0, 0.07, 1), Vector2(1.153, 0.184)],
		["to", Vector3(-1.191, 2.506, -0.56), Vector3(-1, 0.094, 0), Vector2(1.593, 0.154)],
		["to", Vector3(1.191, 2.506, -0.56), Vector3(1, 0.094, 0), Vector2(1.593, 0.154)],
		["tail_distance", Vector3(-0.30, 1.22, 5.182), Vector3(0, 0, 1), Vector2(0.913, 0.233)],
		["side", Vector3(-1.262, 1.17, 0.0), Vector3(-1, 0, 0), Vector2(2.553, 0.273)],
		["side", Vector3(1.262, 1.17, 0.0), Vector3(1, 0, 0), Vector2(2.553, 0.273)]],
}

static var _signs: Dictionary = {}
static var _sheet := Vector2.ONE
static var _read := false
static var _mats: Array[Material] = []


## Hangs the lettering on a vehicle. pick chooses the lines, venue the bus route.
static func add(root: Node3D, kind: String, venue: String, pick: int) -> void:
	if not PANELS.has(kind):
		NumberPlates.dress(root, kind, NumberPlates.of_vehicle(0, pick, kind))
		return
	var m := MeshInstance3D.new()
	m.name = "Lettering"
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.visibility_range_end = FAR
	m.mesh = mesh(kind, venue, pick)
	root.add_child(m)
	root.set_meta("lettering", [m, kind, venue, pick])
	NumberPlates.dress(root, kind, NumberPlates.of_vehicle(0, pick, kind))


## Words and plates over a dent go with the panel. dents: Array of VehicleDamage.Dent, empty for a whole vehicle.
static func bend(root: Node3D, dents: Array) -> void:
	if not root.has_meta("lettering"):
		return
	var l: Array = root.get_meta("lettering")
	(l[0] as MeshInstance3D).mesh = mesh(l[1], l[2], l[3], dents)


static func mesh(kind: String, venue: String, pick: int, dents: Array = []) -> ArrayMesh:
	_load()
	var made: Array[Array] = [[], []]           # plates, words: each [middle, facing, size, picture, glow]
	for p: Array in PANELS[kind]:
		if dents.any(func(d: Variant) -> bool: return d.found and (d.box() as AABB).intersects(_box(p))):
			continue
		var what: String = p[0]
		var room: Vector2 = p[3]
		if what == "plate":
			var size: Vector2 = NumberPlates.fit(room)
			made[0].append([p[1], p[2], size, Rect2(0.0, 0.0, 1.0, 1.0), size.x / size.y])
			continue
		if what.begins_with("line"):
			what = LINES[posmod(pick + int(what.right(1)), LINES.size())]
		elif what == "to":
			what = "bus_" + venue
		elif what == "side":
			what = "bus_side" if venue == "ironside" else ""      # it names the bazaar
		if not _signs.has(what):
			continue
		var s: Dictionary = _signs[what]
		var px: Array = s["px"]
		made[1].append([p[1], p[2], _fit(Vector2(s["size"][0], s["size"][1]), room),
				Rect2(Vector2(px[0], px[1]) / _sheet, Vector2(px[2], px[3]) / _sheet).grow(-0.0003), LED if p[0] == "to" else 0.0])
	var out := ArrayMesh.new()
	for i: int in 2:
		if not made[i].is_empty():
			out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _quads(made[i]))
			out.surface_set_material(out.get_surface_count() - 1, _mats[i])
	return out


## The largest size of this shape that fits into the panel.
static func _fit(shape: Vector2, room: Vector2) -> Vector2:
	return shape * minf(room.x / shape.x, room.y / shape.y)


static func _box(p: Array) -> AABB:
	var along: Vector3 = Vector3.UP.cross(p[2]).normalized().abs() * (p[3] as Vector2).x * 0.3     # its middle part
	var half := along + Vector3(0.02, (p[3] as Vector2).y * 0.1, 0.02)
	return AABB((p[1] as Vector3) - half, half * 2.0)


static func _quads(list: Array) -> Array:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var t := PackedFloat32Array()
	var uv := PackedVector2Array()
	var u2 := PackedVector2Array()
	var c := PackedColorArray()
	var idx := PackedInt32Array()
	for e: Array in list:
		var out: Vector3 = (e[1] as Vector3).normalized()
		var right: Vector3 = Vector3.UP.cross(out).normalized()
		var up: Vector3 = out.cross(right)
		var half: Vector2 = (e[2] as Vector2) * 0.5
		var r: Rect2 = e[3]
		var first: int = v.size()
		for q: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			v.append((e[0] as Vector3) + out * OFF + right * q.x * half.x + up * q.y * half.y)
			n.append(out)
			t.append_array(PackedFloat32Array([right.x, right.y, right.z, 1.0]))
			uv.append(r.position + r.size * Vector2(q.x * 0.5 + 0.5, 0.5 - q.y * 0.5))
			u2.append(Vector2(e[4], 0.0))
			c.append(Color.WHITE)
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
	return a


static func _load() -> void:
	if _read:
		return
	_read = true
	_mats = [NumberPlates.material(), null]
	var sheet := SIGNS + "signs_vehicles_color.webp"
	if not ResourceLoader.exists(sheet) or not ResourceLoader.exists(SHADER) or not FileAccess.file_exists(SIGNS + "signs.json"):
		return
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(SIGNS + "signs.json"))
	if not d is Dictionary:
		return
	_signs = d["signs"]
	_sheet = Vector2(d["sheets"]["vehicles"][0], d["sheets"]["vehicles"][1])
	var m := ShaderMaterial.new()
	m.shader = load(SHADER)
	m.set_shader_parameter("color_tex", load(sheet))
	m.set_shader_parameter("surf_tex", load(SIGNS + "signs_vehicles_surf.png"))
	_mats[1] = m
