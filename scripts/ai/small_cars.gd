class_name SmallCars
extends RefCounted
## Colours and loads of the small Indian vehicles: family hatchback, old saloon (private car and taxi) and mini goods truck.
## Their models (tools/modeling/veh_small.py) are baked with white paint. dress() colours one and picks its load:
##   SmallCars.dress(node, kind, v.paint)      in Traffic._new_node and Traffic._take

const SHADER := "res://assets/shaders/veh_coat.gdshader"
## Kinds that share a model with another name.
const MODEL := {"saloon": "saloon_old", "taxi": "saloon_old"}
const LOADS := 4               ## truck_mini: sacks, crates, water cans, pipes
const WHITE := Color(0.80, 0.80, 0.78)
const SILVER := Color(0.50, 0.51, 0.53)
const RED := Color(0.40, 0.030, 0.026)
const BLUE := Color(0.030, 0.085, 0.27)
const CREAM := Color(0.74, 0.66, 0.47)
const BLACK := Color(0.012, 0.012, 0.014)
const YELLOW := Color(0.90, 0.60, 0.030)
const SKY := Color(0.20, 0.40, 0.52)
const LEAF := Color(0.10, 0.27, 0.15)
## One colour for each of the ten numbers in Vehicle.paint.
const PAINT := {
	"hatch_small": [WHITE, SILVER, RED, WHITE, BLUE, SILVER, WHITE, RED, BLUE, WHITE],
	"saloon": [CREAM, CREAM, CREAM, CREAM, CREAM, CREAM, CREAM, CREAM, CREAM, CREAM],
	"taxi": [BLACK, BLACK, BLACK, BLACK, BLACK, BLACK, BLACK, BLACK, BLACK, BLACK],
	"truck_mini": [WHITE, SKY, WHITE, YELLOW, WHITE, CREAM, SKY, WHITE, LEAF, WHITE],
}
const ROOF := {"taxi": YELLOW}
const ROOF_FROM := 1.44        ## metres, along the tops of the taxi's windows
## Number plates: white on private cars, yellow on hired and goods vehicles.
const PRIVATE: Array[String] = ["hatch_small", "saloon"]

static var _made: Dictionary = {}


static func model(kind: String) -> String:
	return MODEL.get(kind, kind)


static func colour(kind: String, paint: int) -> Color:
	var list: Array = PAINT[kind]
	return list[posmod(paint, list.size())]


## Safe to call again on a pooled or dented vehicle.
static func dress(root: Node3D, kind: String, paint: int) -> void:
	if not PAINT.has(kind):
		return
	var body: Color = colour(kind, paint)
	var roof: Color = ROOF.get(kind, body)
	for m: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		var part: String = m.name
		if part.begins_with("Load_"):
			m.visible = int(part.get_slice("_", 1)) == posmod(paint, LOADS)
		elif part == "Carrier":
			m.visible = kind == "taxi"
		for q: int in m.mesh.get_surface_count():
			var own := m.mesh.surface_get_material(q) as BaseMaterial3D
			if own != null and own.resource_name == "Coat":
				m.set_surface_override_material(q, _coat(own, body, roof))
	root.set_meta("coat", body)


static func _coat(own: BaseMaterial3D, body: Color, roof: Color) -> Material:
	var key: String = "%s %s %s" % [own.albedo_texture.resource_path, body.to_html(), roof.to_html()]
	if not _made.has(key):
		var m := ShaderMaterial.new()
		m.shader = load(SHADER)
		m.set_shader_parameter("color_tex", own.albedo_texture)
		m.set_shader_parameter("surf_tex", own.roughness_texture)
		m.set_shader_parameter("normal_tex", own.normal_texture)
		m.set_shader_parameter("body", body)
		m.set_shader_parameter("roof", roof)
		m.set_shader_parameter("roof_from", ROOF_FROM)
		m.set_shader_parameter("flake", 0.35 if body in [SILVER, BLUE, RED] else 0.0)
		m.resource_name = "Coat"
		_made[key] = m
	return _made[key]
