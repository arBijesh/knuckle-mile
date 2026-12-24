class_name VehicleFlag
extends Node3D
## A small cloth flag on a metal pole for any bike, car, lorry or bus.
##
##   VehicleFlag.attach(vehicle, "sedan")     # once, after the vehicle's model exists
##
## Nothing else is required: the flag reads its own movement, so it also behaves while a bike slides
## or tumbles. set_motion() is optional and takes over while it keeps being called.
## All flags share one mesh and one material; each is a single draw call.
## Flag space: +Y along the pole, -Z toward the vehicle's nose.

const TEXTURE := "res://assets/textures/flags/tvk_flag.png"
const SHADER := "res://assets/shaders/flag_cloth.gdshader"
const MODELS := "res://assets/models/traffic/"
const SHADOW_RANGE := 28.0     ## metres from the camera
const DRAW_RANGE := 900.0      ## times the flag height: 0.30 m is drawn to 270 m
const MANUAL_HOLD := 0.25      ## seconds a set_motion() call stays in charge
const COLS := 32
const ROWS := 16
const SIDES := 8

## at: foot of the pole in the GLB's own metres (x right, y up, z back); out, back: lean in degrees;
## pole, flag: pole length and flag height in metres (the flag is always 3:2).
const PLACES := {
	"hatchback": [{"at": Vector3(0.70, 0.850, -1.55), "out": 6.0, "back": 8.0, "pole": 0.60, "flag": 0.26}],
	"sedan": [{"at": Vector3(0.74, 0.811, -1.75), "out": 5.0, "back": 12.0, "pole": 0.64, "flag": 0.30}],
	"muscle_sedan": [{"at": Vector3(0.76, 0.914, -1.90), "out": 5.0, "back": 12.0, "pole": 0.64, "flag": 0.30}],
	"muscle_wagon": [{"at": Vector3(0.50, 1.421, 1.30), "out": 8.0, "back": 10.0, "pole": 0.56, "flag": 0.30}],
	"suv": [{"at": Vector3(0.50, 1.754, 1.85), "out": 7.0, "back": 12.0, "pole": 0.56, "flag": 0.30}],
	"pickup_crew": [{"at": Vector3(0.66, 1.912, 0.30), "out": 6.0, "back": 10.0, "pole": 0.60, "flag": 0.31}],
	"pickup_work": [{"at": Vector3(0.66, 1.908, -0.25), "out": 6.0, "back": 10.0, "pole": 0.64, "flag": 0.31}],
	"van_panel": [{"at": Vector3(0.82, 2.383, -0.45), "out": 8.0, "back": 10.0, "pole": 0.70, "flag": 0.36}],
	"truck_box": [{"at": Vector3(1.00, 2.513, -2.70), "out": 7.0, "back": 8.0, "pole": 1.05, "flag": 0.45},
		{"at": Vector3(1.08, 3.304, 3.12), "out": 3.0, "back": 8.0, "pole": 0.85, "flag": 0.45}],
	"semi_van": [{"at": Vector3(1.10, 1.199, -9.95), "out": 5.0, "back": 8.0, "pole": 1.05, "flag": 0.45},
		{"at": Vector3(1.20, 4.088, 10.50), "out": 3.0, "back": 8.0, "pole": 0.85, "flag": 0.45}],
	"semi_tanker": [{"at": Vector3(1.10, 1.196, -7.74), "out": 5.0, "back": 8.0, "pole": 1.05, "flag": 0.45},
		{"at": Vector3(0.60, 3.218, 7.40), "out": 12.0, "back": 8.0, "pole": 0.85, "flag": 0.45}],
	"bus_school": [{"at": Vector3(0.95, 3.016, -1.90), "out": 5.0, "back": 8.0, "pole": 0.90, "flag": 0.45},
		{"at": Vector3(0.95, 3.016, 4.10), "out": 5.0, "back": 8.0, "pole": 0.85, "flag": 0.45}],
	"bus_coach": [{"at": Vector3(1.05, 3.476, -4.80), "out": 5.0, "back": 8.0, "pole": 0.90, "flag": 0.45},
		{"at": Vector3(1.05, 3.476, 5.70), "out": 5.0, "back": 8.0, "pole": 0.85, "flag": 0.45}],
	"police_car": [{"at": Vector3(0.74, 0.871, -1.75), "out": 5.0, "back": 12.0, "pole": 0.64, "flag": 0.30}],
	"police_interceptor": [{"at": Vector3(0.74, 0.873, -1.75), "out": 5.0, "back": 12.0, "pole": 0.64, "flag": 0.30}],
}
## Traffic's names for a kind, used when the model file cannot be recognised.
const ALIASES := {"hatch": "hatchback", "wagon": "muscle_wagon", "pickup": "pickup_crew", "van": "van_panel",
	"truck": "truck_box", "bus": "bus_coach", "police": "police_car", "semi": "semi_van"}
const BIKE_KINDS: Array[String] = ["bike", "player", "rival", "police_bike", "officer"]
const BIKE_POLE := 0.62
const BIKE_FLAG := 0.22

## World wind in m/s for every flag that is not given its own by set_motion().
static var world_wind := Vector3(1.6, 0.0, 0.9)
## Flag stickers on tanks and doors. Off by default; set before attaching, or call add_decals().
static var decals_enabled := false

static var _mesh: ArrayMesh
static var _material: ShaderMaterial
static var _picture: Texture2D
static var _tails: Dictionary = {}      # bike model -> Vector3 mount
static var _eye := Vector3.ZERO
static var _eye_frame := -1

var flag_height := 0.30
var pole_length := 0.6
var is_bike := false
var vehicle: Node3D

var _body: MeshInstance3D
var _twin: VehicleFlag          # second flag at the tail of long vehicles
var _seed := 0.0
var _dust := 0.1
var _velocity := Vector3.ZERO
var _air := Vector3.ZERO        # world airflow over the cloth
var _air_slow := Vector3.ZERO   # the same, later: the free end follows this one
var _last := Vector3.ZERO
var _has_last := false
var _pending := 0.0
var _count := 0
var _manual := 0.0
var _speed := 0.0
var _yaw_rate := 0.0
var _wind := Vector3.ZERO
var _sent_air := Vector4.INF
var _sent_form := Vector4.INF
var _sent_ground := Vector4.INF


## Puts a flag on a vehicle, or returns the one it already has. kind is a model name from
## assets/models/traffic ("sedan"), one of Traffic.KINDS ("hatch"), or "bike".
## Bikes need their BikeVisual first; after a visual is rebuilt just call this again.
static func attach(p_vehicle: Node3D, kind: String) -> VehicleFlag:
	if p_vehicle == null:
		return null
	if p_vehicle.has_meta(&"vehicle_flag"):
		var old: Variant = p_vehicle.get_meta(&"vehicle_flag")
		if is_instance_valid(old) and p_vehicle.is_ancestor_of(old as Node):
			return old as VehicleFlag
	var made: VehicleFlag
	var sprung := p_vehicle.find_child("Sprung", true, false) as Node3D
	if sprung != null or kind in BIKE_KINDS:
		made = _attach_bike(p_vehicle, sprung if sprung != null else p_vehicle)
	else:
		made = _attach_car(p_vehicle, kind)
	p_vehicle.set_meta(&"vehicle_flag", made)
	if decals_enabled:
		add_decals(p_vehicle, kind)
	return made


## Optional. speed_mps is forward speed, yaw_rate in rad/s is positive when turning right,
## wind is the world wind in m/s. Holds for 0.25 s after the last call.
func set_motion(speed_mps: float, yaw_rate: float, wind := Vector3.ZERO) -> void:
	_speed = speed_mps
	_yaw_rate = yaw_rate
	_wind = wind
	_manual = MANUAL_HOLD
	if _twin != null:
		_twin.set_motion(speed_mps, yaw_rate, wind)


## Flag stickers: both sides of a bike's tank or of a car's front doors. Returns the decals.
static func add_decals(p_vehicle: Node3D, kind: String) -> Array[Decal]:
	var out: Array[Decal] = []
	var parent := p_vehicle
	var at := Vector3.ZERO
	var tall := 0.10
	var deep := 0.12
	var sprung := p_vehicle.find_child("Sprung", true, false) as Node3D
	if sprung != null or kind in BIKE_KINDS:
		parent = sprung if sprung != null else p_vehicle
		var seat := parent.find_child("Seat", true, false) as Node3D
		var s := _relative(seat, parent).origin if seat != null else Vector3(0.0, 0.8, 0.28)
		at = Vector3(0.13, s.y + 0.075, s.z - 0.44)
	else:
		var box := _bounds(p_vehicle, Transform3D.IDENTITY)
		at = Vector3(box.end.x - 0.12, box.position.y + minf(box.size.y * 0.43, 1.2), box.get_center().z - box.size.z * 0.02)
		tall = 0.26
		deep = 0.5
	for side: float in [-1.0, 1.0]:
		var d := Decal.new()
		d.name = "FlagDecalL" if side < 0.0 else "FlagDecalR"
		d.texture_albedo = _flag_picture()
		d.size = Vector3(tall * 1.5, deep, tall)
		# Decals print along -Y; both sides read the right way round.
		d.transform = Transform3D(Basis(Vector3(0, 0, -side), Vector3(side, 0, 0), Vector3(0, -1, 0)),
			Vector3(at.x * side, at.y, at.z))
		d.normal_fade = 0.35
		d.distance_fade_enabled = true
		d.distance_fade_begin = 45.0
		d.distance_fade_length = 15.0
		parent.add_child(d)
		out.append(d)
	return out


## ---- placement ------------------------------------------------------------------------------

static func _attach_car(p_vehicle: Node3D, kind: String) -> VehicleFlag:
	var id := kind
	var model := _find_model(p_vehicle)
	var frame := Transform3D.IDENTITY
	if model != null:
		id = model.scene_file_path.get_file().get_basename().get_slice("_lod", 0)
		frame = _relative(model, p_vehicle)
	elif not PLACES.has(id):
		id = ALIASES.get(id, id)
	var spots: Array = []
	if model != null and PLACES.has(id):
		spots = PLACES[id]
	else:
		spots = [_guess_place(p_vehicle)]
		frame = Transform3D.IDENTITY
	var first: VehicleFlag = null
	for spot: Dictionary in spots:
		var f := VehicleFlag.new()
		f.name = "VehicleFlag" if first == null else "VehicleFlagRear"
		f.vehicle = p_vehicle
		f.pole_length = spot["pole"]
		f.flag_height = spot["flag"]
		var lean := Basis(Vector3.BACK, -deg_to_rad(float(spot["out"]))) * Basis(Vector3.RIGHT, deg_to_rad(float(spot["back"])))
		f.transform = Transform3D(frame.basis.orthonormalized() * lean, frame * (spot["at"] as Vector3))
		p_vehicle.add_child(f)
		if first == null:
			first = f
		else:
			first._twin = f
	return first


## Unknown vehicle: a pole on the roof edge, found from the real surface of its meshes.
static func _guess_place(p_vehicle: Node3D) -> Dictionary:
	var box := _bounds(p_vehicle, Transform3D.IDENTITY)
	if box.size == Vector3.ZERO:
		box = AABB(Vector3(-0.9, 0.0, -2.3), Vector3(1.8, 1.45, 4.6))
	var big := clampf(box.size.y / 1.5, 0.9, 2.1)
	var top := box.end.y - 0.04
	var c := box.get_center()
	var edge := 0.0
	for mi in _meshes(p_vehicle):
		for p in _points(mi, _relative(mi, p_vehicle)):
			if p.y > top - 0.05 and absf(p.z - c.z) < box.size.z * 0.12:
				edge = maxf(edge, p.x)
	if edge < box.size.x * 0.2:
		edge = box.size.x * 0.36
	return {"at": Vector3(edge - 0.05, top, c.z), "out": 4.0, "back": 6.0, "pole": 0.60 * minf(big, 1.6), "flag": 0.30 * minf(big, 1.5)}


static func _attach_bike(p_vehicle: Node3D, holder: Node3D) -> VehicleFlag:
	var f := VehicleFlag.new()
	f.name = "VehicleFlag"
	f.vehicle = p_vehicle
	f.is_bike = true
	f.pole_length = BIKE_POLE
	f.flag_height = BIKE_FLAG
	var lean := Basis(Vector3.BACK, deg_to_rad(14.0)) * Basis(Vector3.RIGHT, deg_to_rad(14.0))
	f.transform = Transform3D(lean, _tail_mount(p_vehicle, holder))
	holder.add_child(f)
	return f


## Left flank of the tail, just ahead of the brake light, touching the bodywork.
static func _tail_mount(p_vehicle: Node3D, holder: Node3D) -> Vector3:
	var given := holder.find_child("FlagMount", true, false) as Node3D
	if given != null and given.get_parent() != holder:
		return _relative(given, holder).origin     # placed by the bike's own model file
	var lamp := holder.find_child("LightBrake", true, false) as Node3D
	var body := holder.find_child("Body", true, false) as Node3D
	var box := AABB()
	if lamp != null:
		box = _bounds(lamp, _relative(lamp, holder))
	if box.size == Vector3.ZERO:
		box = _bounds(holder, Transform3D.IDENTITY)
		if box.size == Vector3.ZERO:
			return Vector3(-0.12, 0.82, 0.72)
		box = AABB(Vector3(-0.05, box.position.y + box.size.y * 0.75, box.end.z - 0.22), Vector3(0.1, 0.04, 0.05))
	var key := "%s|%.3v" % [_model_key(p_vehicle, holder), box.position]
	if _tails.has(key):
		return _tails[key]
	var want := Vector3(-0.09, box.get_center().y - 0.03, box.position.z - 0.11)
	var wide := 0.0
	if body != null:
		for mi in _meshes(body):
			for p in _points(mi, _relative(mi, holder)):
				if absf(p.z - want.z) < 0.035 and absf(p.y - want.y) < 0.05 and p.x < 0.0:
					wide = maxf(wide, -p.x)
	if wide > 0.02 and wide < 0.22:
		want.x = -wide - 0.008
	_tails[key] = want
	return want


static func _model_key(p_vehicle: Node3D, holder: Node3D) -> String:
	for c in holder.get_children():
		if c.scene_file_path != "":
			return c.scene_file_path
	var stats: Variant = p_vehicle.get("stats")
	return String((stats as Dictionary).get("engine", "")) if stats is Dictionary else ""


static func _find_model(n: Node) -> Node3D:
	if n is Node3D and n.scene_file_path.begins_with(MODELS):
		return n as Node3D
	for c in n.get_children():
		var hit := _find_model(c)
		if hit != null:
			return hit
	return null


static func _relative(n: Node3D, root: Node3D) -> Transform3D:
	var out := Transform3D.IDENTITY
	var at: Node = n
	while at != null and at != root:
		if at is Node3D:
			out = (at as Node3D).transform * out
		at = at.get_parent()
	return out


static func _bounds(n: Node, xf: Transform3D) -> AABB:
	var out := AABB()
	if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
		out = xf * (n as MeshInstance3D).get_aabb()
	for c in n.get_children():
		if c is Node3D and not c is VehicleFlag:
			var b := _bounds(c, xf * (c as Node3D).transform)
			if b.size != Vector3.ZERO:
				out = b if out.size == Vector3.ZERO else out.merge(b)
	return out


static func _meshes(n: Node) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
		out.append(n as MeshInstance3D)
	for c in n.get_children():
		if not c is VehicleFlag:
			out.append_array(_meshes(c))
	return out


static func _points(mi: MeshInstance3D, xf: Transform3D) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in mi.mesh.get_surface_count():
		out.append_array(xf * (mi.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX] as PackedVector3Array))
	return out


## ---- motion ---------------------------------------------------------------------------------

func _ready() -> void:
	if _mesh == null:
		_mesh = _build_mesh()
	if _material == null:
		_material = _build_material()
	var id := vehicle.get_instance_id() if vehicle != null else get_instance_id()
	_seed = float(hash(id + int(position.z * 100.0)) % 6283) * 0.001
	_dust = 0.1 + 0.4 * fposmod(_seed * 1.618, 1.0)
	_body = MeshInstance3D.new()
	_body.name = "Cloth"
	_body.mesh = _mesh
	_body.material_override = _material
	var reach := flag_height * 1.6
	_body.custom_aabb = AABB(Vector3(-reach, -0.02, -reach), Vector3(reach * 2.0, pole_length + 0.06, reach * 2.0))
	_body.visibility_range_end = clampf(flag_height * DRAW_RANGE, 160.0, 420.0)
	_body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_body.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(_body)
	_count = int(_seed * 1000.0)
	_settle()
	_send()


## Start from calm air instead of easing in from nothing.
func _settle() -> void:
	_velocity = Vector3.ZERO
	_air = world_wind
	_air_slow = _air
	_has_last = false


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		_has_last = false
		return
	_pending += delta
	_manual -= delta
	_count += 1
	var dist := _eye_distance()
	var every := 1 if dist < 45.0 else (3 if dist < 110.0 else 8)
	if _count % every != 0:
		return
	var dt := _pending
	_pending = 0.0
	var near := dist < SHADOW_RANGE
	if near != (_body.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON):
		_body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if near else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_move(dt)
	_send()


func _move(dt: float) -> void:
	var here := global_position
	var wind := world_wind
	if _manual > 0.0:
		_velocity = -vehicle.global_basis.z.normalized() * _speed if vehicle != null else Vector3.ZERO
		wind = _wind
	elif _has_last and dt > 0.0:
		var v := (here - _last) / dt
		if v.length_squared() < 16900.0:      # faster than 130 m/s means it was put somewhere else
			_velocity = _velocity.lerp(v, 1.0 - exp(-dt / 0.10))
	_last = here
	_has_last = true
	var want := wind - _velocity
	_air = _air.lerp(want, 1.0 - exp(-dt / 0.10))
	_air_slow = _air_slow.lerp(want, 1.0 - exp(-dt / 0.38))


func _send() -> void:
	var to_local := global_basis.orthonormalized().transposed()
	var a := to_local * _air
	var late := to_local * _air_slow
	if is_bike and a.z < 0.3 * absf(a.x):
		a.z = 0.3 * absf(a.x) + 0.1            # a following breeze never wraps the cloth round the rider
	var curl := 0.0
	if Vector2(a.x, a.z).length() > 2.0 and Vector2(late.x, late.z).length() > 2.0:
		curl = wrapf(atan2(late.x, late.z) - atan2(a.x, a.z), -PI, PI) * 1.4
	if _manual > 0.0:
		curl += _yaw_rate * 0.35
	var air := Vector4(a.x, a.y, a.z, _seed)
	if not air.is_equal_approx(_sent_air) and air.distance_squared_to(_sent_air) > 0.0004:
		_sent_air = air
		_body.set_instance_shader_parameter(&"air", air)
	var form := Vector4(flag_height, pole_length, clampf(curl, -0.7, 0.7), _dust)
	if form.distance_squared_to(_sent_form) > 0.00001 or _sent_form == Vector4.INF:
		_sent_form = form
		_body.set_instance_shader_parameter(&"form", form)
	# The road under a bike, or the panel a car's pole stands on.
	var up := Vector3.UP
	var gap := -0.012
	if vehicle != null:
		up = vehicle.global_basis.y.normalized()
		if is_bike:
			gap = up.dot(global_position - vehicle.global_position)
	var n := to_local * up
	var plane := Vector4(n.x, n.y, n.z, gap)
	if plane.distance_squared_to(_sent_ground) > 0.00002 or _sent_ground == Vector4.INF:
		_sent_ground = plane
		_body.set_instance_shader_parameter(&"ground", plane)


func _eye_distance() -> float:
	var frame := Engine.get_process_frames()
	if frame != _eye_frame:
		_eye_frame = frame
		var cam := get_viewport().get_camera_3d()
		if cam != null:
			_eye = cam.global_position
	return global_position.distance_to(_eye)


## ---- shared mesh and material ---------------------------------------------------------------

static func _build_material() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(SHADER) as Shader
	m.set_shader_parameter(&"flag_tex", _flag_picture())
	return m


## The picture with mipmaps, whatever the import settings are. The pixels are not altered.
static func _flag_picture() -> Texture2D:
	if _picture != null:
		return _picture
	var tex: Texture2D = load(TEXTURE) as Texture2D if ResourceLoader.exists(TEXTURE) else null
	if tex == null:
		push_warning("VehicleFlag: %s is missing, the cloth stays plain" % TEXTURE)
		return null
	_picture = tex
	var img := tex.get_image()
	if img != null and not img.has_mipmaps() and not img.is_compressed():
		img.generate_mipmaps()
		_picture = ImageTexture.create_from_image(img)
	return _picture


static func _build_mesh() -> ArrayMesh:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var kinds := PackedVector2Array()
	for r in ROWS + 1:
		for c in COLS + 1:
			var uv := Vector2(float(c) / COLS, float(r) / ROWS)
			verts.append(Vector3(0.0, -uv.y, uv.x))
			norms.append(Vector3.LEFT)
			uvs.append(uv)
			kinds.append(Vector2.ZERO)
	# Lathe profiles: [radius, height, part, hangs from the top, image v]
	var foot: Array = [[0.0, 0.0, 3], [0.021, 0.0, 3], [0.021, 0.006, 3], [0.0165, 0.0115, 3], [0.0125, 0.012, 2],
		[0.0125, 0.017, 2], [0.0080, 0.019, 2], [0.0080, 0.046, 2], [0.0062, 0.048, 2], [0.0032, 0.049, 2]]
	var rod: Array = [[0.0032, 0.040, 2, 0], [0.0031, 0.16, 2, 0], [0.0030, -0.24, 2, 1], [0.0028, -0.12, 2, 1], [0.0027, 0.0, 2, 1]]
	var ball: Array = [[0.0027, -0.004, 2, 1], [0.0055, -0.001, 2, 1], [0.0070, 0.005, 2, 1], [0.0055, 0.011, 2, 1], [0.0, 0.013, 2, 1]]
	var sleeve: Array = []
	for i in 7:
		sleeve.append([0.0052, -0.012, 1, 1, i / 6.0])
	var levels: Array[PackedInt32Array] = []
	for level in 4:
		levels.append(PackedInt32Array())
	for level in 4:
		var step := 1 << level
		for r in range(0, ROWS, step):
			for c in range(0, COLS, step):
				var a := r * (COLS + 1) + c
				var b := a + step
				var d := a + step * (COLS + 1)
				var e := d + step
				# Clockwise seen from -X, where the pole is on the viewer's left.
				levels[level].append_array(PackedInt32Array([a, b, e, a, e, d]))
	for part: Array in [foot, rod, ball, sleeve]:
		_lathe(part, verts, norms, uvs, kinds, levels, part != rod and part != sleeve)
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_TEX_UV2] = kinds
	arrays[Mesh.ARRAY_INDEX] = levels[0]
	var mesh := ArrayMesh.new()
	# Keys are the error in metres of each coarser index list; the engine picks by size on screen.
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {0.006: levels[1], 0.018: levels[2], 0.05: levels[3]})
	return mesh


## Small parts are left out of the two coarsest levels.
static func _lathe(rows: Array, verts: PackedVector3Array, norms: PackedVector3Array, uvs: PackedVector2Array,
		kinds: PackedVector2Array, levels: Array[PackedInt32Array], small: bool) -> void:
	var base := verts.size()
	for r in rows.size():
		var q: Array = rows[r]
		var p0: Array = rows[maxi(r - 1, 0)]
		var p1: Array = rows[mini(r + 1, rows.size() - 1)]
		var slope := Vector2(float(p1[1]) - float(p0[1]), float(p0[0]) - float(p1[0]))
		if not small:
			slope = Vector2(1.0, 0.0)
		slope = slope.normalized() if slope.length() > 1e-6 else Vector2(1.0, 0.0)
		for k in SIDES:
			var a := TAU * k / SIDES
			var round_dir := Vector3(cos(a), 0.0, sin(a))
			verts.append(round_dir * float(q[0]) + Vector3(0.0, float(q[1]), 0.0))
			norms.append((round_dir * slope.x + Vector3.UP * slope.y).normalized())
			uvs.append(Vector2(0.0, float(q[4]) if q.size() > 4 else 0.0))
			kinds.append(Vector2(float(q[2]), float(q[3]) if q.size() > 3 else 0.0))
	for level in 4:
		if small and level > 1:
			continue
		var step := 1 if level == 0 else 2
		for r in rows.size() - 1:
			for k in range(0, SIDES, step):
				var a := base + r * SIDES + k
				var b := base + r * SIDES + (k + step) % SIDES
				levels[level].append_array(PackedInt32Array([a, b, b + SIDES, a, b + SIDES, a + SIDES]))
