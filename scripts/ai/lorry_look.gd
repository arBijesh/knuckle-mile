class_name LorryLook
extends RefCounted
## The painted lorry's two paint sheets, and its lettering sheet. Shapes, shade and dirt are shared; only the picture changes.
##   LorryLook.dress(node, v.paint % 2)      in Traffic._new_node and Traffic._take, when the kind is "lorry"
##   LorryLook.letter(node, texture)         once the signs exist; the layout is lorry_sign_layout.json

const SHEET_B := "res://assets/models/traffic/lorry_paint_b%s.jpg"
const TAILS: Array[String] = ["", "_lod1", "_lod2"]
static var _made: Dictionary = {}


## sheet 0 is the paint inside the model, sheet 1 the second one. Safe to call again on a pooled or dented lorry.
static func dress(root: Node3D, sheet: int) -> int:
	var done := 0
	for m: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		for q: int in m.mesh.get_surface_count():
			var own := m.mesh.surface_get_material(q) as BaseMaterial3D
			if own != null and own.resource_name == "Livery":
				m.set_surface_override_material(q, _second(own) if sheet == 1 else null)
				done += 1
	return done


static func letter(root: Node3D, sheet: Texture2D) -> int:
	var done := 0
	for m: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		for q: int in m.mesh.get_surface_count():
			var own := m.mesh.surface_get_material(q) as BaseMaterial3D
			if own != null and own.resource_name == "Sign":
				m.set_surface_override_material(q, _swap(own, sheet, "sign%d" % sheet.get_instance_id()))
				done += 1
	return done


static func _second(own: BaseMaterial3D) -> Material:
	var wide: int = own.albedo_texture.get_width() if own.albedo_texture != null else 2048
	return _swap(own, load(SHEET_B % TAILS[0 if wide > 1024 else (1 if wide > 512 else 2)]) as Texture2D, "b")


static func _swap(own: BaseMaterial3D, picture: Texture2D, key: String) -> Material:
	var id := key + (own.resource_path if own.resource_path != "" else str(own.get_instance_id()))     # stays the same from race to race
	if not _made.has(id):
		var m := own.duplicate() as BaseMaterial3D
		m.albedo_texture = picture
		_made[id] = m
	return _made[id]
