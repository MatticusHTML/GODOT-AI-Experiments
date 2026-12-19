extends SceneTree
## Prints the real properties, methods, signals and enums of Godot classes, so demos use names that exist in this Godot.
##   godot --headless --path . -s tests/apidump.gd -- TwoBoneIK3D Trail3D
func _initialize() -> void:
	for c in OS.get_cmdline_user_args():
		if not ClassDB.class_exists(c):
			print("=== ", c, " DOES NOT EXIST")
			continue
		print("=== ", c, "  (", ClassDB.get_parent_class(c), ")")
		var props := []
		for p in ClassDB.class_get_property_list(c, true):
			props.append("%s:%s" % [p.name, p.type])
		print("props: ", props)
		var ms := []
		for m in ClassDB.class_get_method_list(c, true):
			if not String(m.name).begins_with("_"):
				var args := []
				for a in m.args:
					args.append("%s:%s" % [a.name, a.type])
				ms.append("%s(%s)" % [m.name, ", ".join(args)])
		print("methods: ", ms)
		var sg := []
		for s in ClassDB.class_get_signal_list(c, true):
			var args := []
			for a in s.args:
				args.append("%s:%s" % [a.name, a.type])
			sg.append("%s(%s)" % [s.name, ", ".join(args)])
		print("signals: ", sg)
		for e in ClassDB.class_get_enum_list(c, true):
			print("enum ", e, ClassDB.class_get_enum_constants(c, e))
	quit()
