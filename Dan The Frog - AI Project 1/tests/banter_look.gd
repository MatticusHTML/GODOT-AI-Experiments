extends SceneTree
## Takes real pictures (needs a window) of the banter corner box in a race, in the Boss race, and of the settings screen.
## The pictures go to the folder in the PICTURES environment variable.

var pictures_dir := OS.get_environment("PICTURES")
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func shot(name: String) -> void:
	await process_frame
	root.get_texture().get_image().save_png("%s/%s.png" % [pictures_dir, name])
	print("INFO  saved ", name)


func wait_for_line(banter: Node, want_boss: bool, seconds: float) -> bool:
	var waited := 0.0
	while waited < seconds:
		await physics_frame
		waited += 1.0 / 60.0
		if not banter.current.is_empty() and banter.current.boss == want_boss:
			return true
	return false


func _run() -> void:
	await create_timer(0.4).timeout
	var game := root.get_node("Game")
	var banter := root.get_node("Banter")
	banter.debug = true
	root.get_node("Settings").banter_on = true
	# 1. a normal race with Dan at the wheel
	game.player_car = game.cars[12]
	game.boss_race = false
	game.level = 0
	game.ai_seed = 42
	var race: Node = load("res://scenes/race.tscn").instantiate()
	root.add_child(race)
	race.autopilot = load("res://scripts/rival_driver.gd").new(race.player, 0.95)
	var ok := await wait_for_line(banter, false, 30.0)
	print(("  PASS  " if ok else "  FAIL  ") + "a driver line started in the race")
	if not ok:
		failures += 1
	await create_timer(0.8).timeout
	await shot("race_comm_box")
	print("INFO  who: ", banter.log.back() if not banter.log.is_empty() else "nothing")
	race.queue_free()
	await create_timer(0.3).timeout
	# 2. the Boss race
	game.boss_race = true
	game.player_car = game.cars[0]
	var brace: Node = load("res://scenes/race.tscn").instantiate()
	root.add_child(brace)
	brace.autopilot = load("res://scripts/rival_driver.gd").new(brace.player, 0.95)
	var ok2 := await wait_for_line(banter, true, 40.0)
	print(("  PASS  " if ok2 else "  FAIL  ") + "a Boss line started in the Boss race")
	if not ok2:
		failures += 1
	await create_timer(0.8).timeout
	await shot("boss_comm_box")
	brace.queue_free()
	await create_timer(0.3).timeout
	# 3. the settings screen
	game.boss_race = false
	var settings_scene: Node = load("res://scenes/settings.tscn").instantiate()
	root.add_child(settings_scene)
	await create_timer(1.0).timeout
	await shot("settings_screen")
	print("DONE, failures: ", failures)
	quit()
