extends SceneTree
## Works out the collision shapes of all town models ahead of time, so houses can break without a hitch while you play.
## Run it again after changing a model:  Godot --headless --path . -s tools/bake_shapes.gd
func _process(_d: float) -> bool:
	for f in DirAccess.get_files_at("res://assets/town/models"):
		if not f.ends_with(".glb"):
			continue
		var scene: Node = load("res://assets/town/models/" + f).instantiate()
		var r := Resource.new()
		var parts := []
		for c in scene.find_children("*", "MeshInstance3D", true, false):
			var nm := String(c.name)
			if nm == "Whole" or nm == "Base":
				r.set_meta(nm.to_lower(), c.mesh.create_trimesh_shape())
			elif nm.begins_with("C_"):
				parts.append(c.mesh.create_convex_shape(true, false))
		r.set_meta("parts", parts)
		ResourceSaver.save(r, "res://assets/town/shapes/%s.res" % f.get_basename(), ResourceSaver.FLAG_COMPRESS)
		scene.free()
	print("SHAPES DONE")
	return true
