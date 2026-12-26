class_name NumberPlates
extends RefCounted
## Number plates of Tamil Nadu: TN, district 01 to 99, one or two letters (never I or O), four digits.
## Every bike and vehicle has its own number, worked out from the rider's name or its place in the traffic, so it stays the
## same all race long and needs no turn of the dice that decide the race. One shader draws them all from one small sheet of
## letters. The models carry empty panels: tools/modeling/plates_tn.py takes stamped letters off a bike and prints its line here.

const PLAYER := "TN 74 BD 2181"
const PATTERN := "^TN (0[1-9]|[1-9][0-9]) [A-HJ-NP-Z]{1,2} [0-9]{4}$"
const LETTERS := "ABCDEFGHJKLMNPQRSTUVWXYZ"
const SHADER := "res://assets/shaders/number_plate.gdshader"
const SHEET := "res://assets/textures/plate_letters.png"
const NOISE := "res://assets/shaders/fx_noise.png"
## White plates. All other vehicles carry goods or paying passengers and have yellow ones.
const PRIVATE: Array[String] = ["hatchback", "suv", "sedan", "hatch_small", "saloon", "police_car", "police_interceptor"]
const BOUGHT_SHAPE := 4.7      ## width over height of the plates on the bought models
const FAR := 42.0              ## metres, a bike's number is not drawn beyond
const OFF := 0.0011            ## metres in front of the panel
const CORNER := 0.008

## Where the plate of each bike is, in metres of the model: part that carries it, middle of its face, the way it faces, size.
const PLACES := {
	"km_adventure": ["Body", Vector3(0.0, 0.6403, 1.0530), Vector3(0.0, 0.3011, 0.9536), Vector2(0.200, 0.100)],
	"km_classic": ["Body", Vector3(0.0, 0.4683, 1.0793), Vector3(0.0, 0.2620, 0.9651), Vector2(0.200, 0.100)],
	"km_cruiser": ["Swing", Vector3(0.0, 0.3858, 1.2000), Vector3(0.0, 0.2496, 0.9684), Vector2(0.200, 0.100)],
	"km_naked": ["Body", Vector3(0.0, 0.6604, 0.8911), Vector3(0.0, 0.3324, 0.9431), Vector2(0.200, 0.100)],
	"km_sport": ["Body", Vector3(0.0, 0.7154, 0.9730), Vector3(0.0, 0.3312, 0.9435), Vector2(0.200, 0.100)],
	"km_suzhal": ["Body", Vector3(0.0, 0.6904, 0.8691), Vector3(0.0, 0.3309, 0.9437), Vector2(0.200, 0.100)],
	# of build 6.5
	"km_commuter": ["Body", Vector3(0.0, 0.6004, 1.0412), Vector3(0.0, 0.2961, 0.9552), Vector2(0.200, 0.100)],
	"km_cafe": ["Body", Vector3(0.0, 0.5204, 1.0712), Vector3(0.0, 0.3419, 0.9397), Vector2(0.200, 0.100)],
	"km_scooter": ["Body", Vector3(0.0, 0.3723, 0.9733), Vector3(0.0, 0.2220, 0.9750), Vector2(0.200, 0.100)],
}

static var _mat: ShaderMaterial


## ---- numbers --------------------------------------------------------------------------------

static func of_bike(b: BikeBase) -> String:
	if b.is_player or b.rider_name in ["", "You"]:      # the garage shows his bike too
		return PLAYER
	var twin: int = 0              # officers may share a name
	if b.get_parent() != null:
		for o: Node in b.get_parent().get_children():
			if o == b:
				break
			if o is BikeBase and (o as BikeBase).rider_name == b.rider_name:
				twin += 1
	return _make("%s/%d" % [b.rider_name, twin], String(b.stats.get("id", "")) == "patrol")


## race: any number that belongs to this race; i: which of its vehicles.
static func of_vehicle(race: int, i: int, kind: String) -> String:
	return _make("%d/%d/%s" % [race, i, kind], kind.begins_with("police"))


static func _make(from: String, police: bool) -> String:
	var rng := RandomNumberGenerator.new()
	rng.seed = from.hash()
	var series: String = "G" if police else LETTERS[rng.randi() % LETTERS.length()]      # G as on government vehicles
	if not police and rng.randf() < 0.85:
		series += LETTERS[rng.randi() % LETTERS.length()]
	var out: String = "TN %02d %s %04d" % [1 + rng.randi() % 99, series, 1 + rng.randi() % 9999]
	return out if out != PLAYER else _make(from + "+", police)


## The number as the shader reads it.
static func pack(number: String, yellow: bool = false, shape: float = 0.0) -> Vector4:
	var p: PackedStringArray = number.split(" ")
	var code: int = p[1].to_int()
	for i: int in p[2].length():
		code += 100 * (p[2].unicode_at(i) - 64) * (27 if i == 1 else 1)
	return Vector4(code, p[3].to_int(), 1.0 if yellow else 0.0, shape)


static func unpack(v: Vector4) -> String:
	var code: int = roundi(v.x)
	var second: String = char(64 + code / 2700) if code >= 2700 else ""
	return "TN %02d %s%s %04d" % [code % 100, char(64 + (code / 100) % 27), second, roundi(v.y)]


static func material() -> ShaderMaterial:
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = load(SHADER)
		_mat.set_shader_parameter("letters_tex", load(SHEET))
		_mat.set_shader_parameter("noise_tex", load(NOISE))
		_mat.resource_name = "NumberPlate"
	return _mat


## ---- bikes ----------------------------------------------------------------------------------

## Hangs the number on a bike that has just been built.
static func hang(v: BikeVisual) -> void:
	v.remove_meta("number_plate")
	var place: Array = PLACES.get(v._model, [])
	if place.is_empty() or not v._node.has(place[0]):
		if v.using_glb_bike:
			push_warning("NumberPlates: no place for a plate on %s" % v._model)
		return
	var part: Node3D = v._node[place[0]]
	var rest: Transform3D = part.transform
	var over: Node = part.get_parent()
	while over is Node3D and over != v._sprung:
		rest = (over as Node3D).transform * rest
		over = over.get_parent()
	var m := MeshInstance3D.new()
	m.name = "NumberPlate"
	m.mesh = ArrayMesh.new()
	_panel(m.mesh, of_bike(v.bike), rest.affine_inverse(), place)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.visibility_range_end = FAR
	part.add_child(m)
	v.set_meta("number_plate", m)


static func on_bike(v: BikeVisual) -> MeshInstance3D:
	return v.get_meta("number_plate") if v.has_meta("number_plate") else null


## The plate was torn off, or is back on a repaired bike.
static func show_on(v: BikeVisual, on: bool) -> void:
	if on_bike(v) != null:
		on_bike(v).visible = on


## The torn-off piece with its number on it. mats gets one more material.
static func with_number(v: BikeVisual, piece: MeshInstance3D, mats: Array[Material]) -> Mesh:
	var from: MeshInstance3D = on_bike(v)
	if from == null:
		return piece.mesh
	var out := ArrayMesh.new()
	for i: int in piece.mesh.get_surface_count():
		var flags: int = (piece.mesh as ArrayMesh).surface_get_format(i) & Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, piece.mesh.surface_get_arrays(i), [], {}, flags)
	var a: Array = from.mesh.surface_get_arrays(0)
	var pts: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	for i: int in pts.size():
		pts[i] -= piece.position
	a[Mesh.ARRAY_VERTEX] = pts
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, _FLAGS)
	mats.append(material())
	return out


const _FLAGS := Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT

## A thin face with round corners just in front of the model's own panel. The number is in the mesh, so it stays with the piece.
static func _panel(mesh: ArrayMesh, number: String, into: Transform3D, place: Array) -> void:
	var out: Vector3 = (place[2] as Vector3).normalized()
	var right: Vector3 = Vector3.UP.cross(out).normalized()
	var up: Vector3 = out.cross(right)
	var half: Vector2 = (place[3] as Vector2) * 0.5
	var no: Vector4 = pack(number)
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var u2 := PackedVector2Array()
	var c := PackedFloat32Array()
	var idx := PackedInt32Array()
	for side: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(-1, -1), Vector2(1, -1)]:
		for k: int in 3:
			var turn: float = side.angle() + (k - 1) * PI * 0.25
			var q: Vector2 = side * (half - Vector2.ONE * CORNER) + Vector2.from_angle(turn) * CORNER
			v.append(into * ((place[1] as Vector3) + out * OFF + right * q.x + up * q.y))
			n.append(into.basis * out)
			uv.append(Vector2(0.5 + q.x / half.x * 0.5, 0.5 - q.y / half.y * 0.5))
			u2.append(Vector2(half.x / half.y, 0.0))
			c.append_array([no.x, no.y, no.z, no.w])
	for i: int in range(1, v.size() - 1):
		idx.append_array([0, i + 1, i])
	var a: Array = []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = n
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_TEX_UV2] = u2
	a[Mesh.ARRAY_CUSTOM0] = c
	a[Mesh.ARRAY_INDEX] = idx
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, _FLAGS)
	mesh.surface_set_material(0, material())


## ---- traffic --------------------------------------------------------------------------------

## Gives a vehicle its number, front and rear. Vehicles are used again, so this is called each time one comes into view.
static func dress(root: Node3D, kind: String, number: String) -> void:
	if not root.has_meta("plates"):
		var found: Array = []          # [mesh instance, shape]: the shape is 0 where the mesh knows it itself
		for m: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
			if m.name == &"Lettering":
				found.append([m, 0.0])
			elif not VehicleSigns.PANELS.has(kind):
				for q: int in m.mesh.get_surface_count():
					var own: Material = m.mesh.surface_get_material(q)
					if own != null and own.resource_name.begins_with("Plate"):
						m.set_surface_override_material(q, material())
						found.append([m, BOUGHT_SHAPE])
		root.set_meta("plates", found)
	root.set_meta("number", number)
	for e: Array in root.get_meta("plates"):
		(e[0] as MeshInstance3D).set_instance_shader_parameter(&"plate_no", pack(number, not kind in PRIVATE, e[1]))


## Size of the plate that fits into a panel: the long plate of cars and buses, or the one with two lines.
static func fit(room: Vector2) -> Vector2:
	var shape: float = room.x / room.y
	shape = clampf(shape, 4.0, 4.7) if shape > 3.0 else clampf(shape, 1.6, 2.0)
	return Vector2(shape, 1.0) * minf(room.x / shape, room.y)
