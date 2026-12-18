extends SceneTree
# Checks that each race loads its own world, finishes, and keeps its world on retry.

var failures := 0
var game: Node


func _initialize() -> void:
	seed(6)
	_run.call_deferred()


func frames(n: int) -> void:
	for i in n:
		await process_frame
		await physics_frame


func check(ok: bool, what: String) -> void:
	print(("  PASS  " if ok else "  FAIL  ") + what)
	if not ok:
		failures += 1


func wait_for_new_scene(previous: int) -> Node:
	while current_scene == null or current_scene.get_instance_id() == previous:
		await process_frame
	await frames(5)
	return current_scene


func shaders_in(node: Node) -> Dictionary:
	var found := {}
	for child in node.find_children("*", "GeometryInstance3D", true, false):
		var mats: Array = [child.material_override]
		if child is MeshInstance3D and child.mesh is PrimitiveMesh:
			mats.append(child.mesh.material)
		if child is MultiMeshInstance3D and child.multimesh.mesh is PrimitiveMesh:
			mats.append(child.multimesh.mesh.material)
		for m in mats:
			if m is ShaderMaterial:
				found[m.shader.resource_path.get_file().get_basename()] = true
	return found


func is_right_world(race: Node, level: int) -> void:
	var s := shaders_in(race.track)
	var env: Environment = race.get_child(0).environment
	match level:
		0:
			check(race.track.def.name == "Neon Harbor", "race 1 is Neon Harbor")
			check(s.has("building") and s.has("road"), "  city towers and city road are there")
			check(not s.has("boardwalk") and not s.has("rainbow_road"), "  nothing from the other worlds")
		1:
			check(race.track.def.name == "Ribbit Bayou", "race 2 is Ribbit Bayou")
			check(s.has("boardwalk") and s.has("swamp_water") and s.has("mushroom_cap") and s.has("firefly"), "  boardwalk, water, mushrooms and fireflies are there")
			check(not s.has("building") and not s.has("rainbow_road"), "  no city towers, no rainbow road")
		2:
			check(race.track.def.name == "Frogstar Highway", "race 3 is Frogstar Highway")
			check(s.has("rainbow_road") and s.has("rainbow_rail") and s.has("crystal") and s.has("shooting_star"), "  rainbow road, rainbow rails, crystals and shooting stars are there")
			check(env.background_mode == Environment.BG_SKY and not env.fog_enabled, "  space sky, no fog")
			check(not s.has("building") and not s.has("boardwalk"), "  no city towers, no boardwalk")


func _run() -> void:
	await frames(5)
	game = root.get_node("Game")
	game.player_car = game.cars[12]
	root.get_node("Settings").trail_mode = 2
	for level in 3:
		game.level = level
		var previous: int = current_scene.get_instance_id() if current_scene else 0
		change_scene_to_file("res://scenes/race.tscn")
		var race: Node = await wait_for_new_scene(previous)
		is_right_world(race, level)
		# Lose on purpose by crawling, then press Retry and make sure the world comes back.
		race.autopilot = load("res://scripts/rival_driver.gd").new(race.player, 0.4)
		var n := 0
		while race.state != 2 and n < 60 * 400:
			await physics_frame
			n += 1
		check(race.state == 2, "  race finishes and the results screen appears")
		await frames(5)
		previous = race.get_instance_id()
		for b in race.find_children("*", "Button", true, false):
			if b.text == "RETRY RACE":
				b.pressed.emit()
				break
		race = await wait_for_new_scene(previous)
		check(game.level == level, "  retry stays on race %d" % (level + 1))
		is_right_world(race, level)
	print("DONE, failures: ", failures)
	quit()
