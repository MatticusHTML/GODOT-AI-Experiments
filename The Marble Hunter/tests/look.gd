extends SceneTree
## Takes pictures: godot -s tests/look.gd -- menu | town | match   (saved in user://look/)
var n := 0
var what := "menu"
var node
var cam: Camera3D
var plan := []
func _process(_d: float) -> bool:
	n += 1
	var o = root.get_node("Options")
	if n == 1:
		var a := OS.get_cmdline_user_args()
		if a.size() > 0: what = a[0]
		o.path = "user://test_options.cfg"
		if what == "menu":
			node = load("res://scenes/main_menu.tscn").instantiate()
			root.add_child(node)
			plan = [[60, "intro1"], [230, "intro2"], [420, "intro3"], [700, "menu"], [760, "select"], [860, "magic"], [905, "magic2"], [960, "options"]]
		else:
			o.beta = a.size() > 1 and a[1] == "beta"
			node = load("res://scenes/game.tscn").instantiate()
			node.save_path = "user://test.cfg"
			root.add_child(node)
			plan = [[5, "open1"], [70, "open2"], [170, "open3"], [300, "play1"], [380, "play2"]] if what == "match" else []
			if what == "town":
				var k := 20
				for v in ["top", "north", "square", "street", "houses", "manor", "church", "hill", "edge"]:
					plan.append([k + 8, v]); k += 14
	if what == "menu":
		if n == 702: node._show_select(false)
		if n == 730: node._pick(1)
		if n == 780: node._start_magic()
		if n == 925: node.page = 1; node._show_menu(false); node._open(load("res://scripts/ui.gd").options(node, node._closed))
	elif what == "town":
		if n == 12:
			node.get_tree().paused = true
			node.process_mode = Node.PROCESS_MODE_ALWAYS
			node.set_process(false); node.set_physics_process(false)
			node.hud.visible = false
			for b in node.babies: b.visible = false
			node.cam.set_process(false)
			cam = node.cam.cam
			cam.fov = 60
		var V := {"top": [Vector3(0, 150, 95), Vector3(0, 0, 6)], "north": [Vector3(-10, 34, 100), Vector3(0, 0, 0)], "square": [Vector3(22, 9, 30), Vector3(-2, 2, 0)], "street": [Vector3(-10, 3, 46), Vector3(-4, 3, 0)], "houses": [Vector3(-34, 8, 30), Vector3(-62, 2, -6)], "manor": [Vector3(50, 9, -32), Vector3(78, 5, -66)], "church": [Vector3(-45, 5, -8), Vector3(-66, 6, -40)], "hill": [Vector3(40, 9, 46), Vector3(70, 3, 20)], "edge": [Vector3(60, 4, 0), Vector3(104, 5, -10)]}
		for i in plan.size():
			if n >= plan[i][0] - 13 and n <= plan[i][0]:
				var q = V[plan[i][1]]
				var p: Vector3 = q[0]
				p.y += node.ground_at(p.x, p.z)
				cam.global_position = p; cam.look_at(q[1])
	elif what == "match" and n == 200:
		node.player.autopilot = true
	for p in plan:
		if p[0] == n:
			root.get_texture().get_image().save_jpg(OS.get_environment("LOOK_DIR") + "/%s_%s.jpg" % [what + ("beta" if o.beta else ""), p[1]], 0.9)
	if n > plan[-1][0] + 2:
		print("LOOK DONE")
		return true
	return false
