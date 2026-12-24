extends SceneTree
## Stores the body geometry of every traffic model for VehicleDamage, which must never read it back from the GPU.
##   godot --headless --path . --script res://scripts/ai/bake_dent_data.gd
## Run again whenever a model in assets/models/traffic changes.

const Damage := preload("res://scripts/ai/vehicle_damage.gd")


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(Damage.DATA_DIR))
	for file: String in DirAccess.get_files_at("res://assets/models/traffic"):
		if not file.ends_with(".glb") or file.begins_with("police"):
			continue
		var root: Node = (load("res://assets/models/traffic/" + file) as PackedScene).instantiate()
		var hulls: Dictionary = {}
		var verts: int = 0
		for m: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
			if not m.name in Damage.HULLS:
				continue
			var list: Array = []
			for q: int in m.mesh.get_surface_count():
				var a: Array = m.mesh.surface_get_arrays(q)
				verts += (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
				list.append(a)
			hulls[String(m.name)] = list
		var r := Resource.new()
		r.set_meta("hulls", hulls)
		var err: int = ResourceSaver.save(r, "%s/%s.res" % [Damage.DATA_DIR, file.get_basename()], ResourceSaver.FLAG_COMPRESS)
		print("%s: %s, %d vertices, error %d" % [file, hulls.keys(), verts, err])
		root.free()
	quit()
