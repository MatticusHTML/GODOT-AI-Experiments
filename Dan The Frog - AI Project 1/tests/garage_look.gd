extends SceneTree
## Real pictures (needs a window) of the Garage tabs, car select and a race with a customised car.
## The pictures go to the folder in the PICTURES environment variable. Uses a throw-away save: nothing is written.

var pictures_dir := OS.get_environment("PICTURES")


func _initialize() -> void:
	_run.call_deferred()


func shot(name: String) -> void:
	await process_frame
	root.get_viewport().get_texture().get_image().save_png("%s/%s.png" % [pictures_dir, name])
	print("INFO  saved ", name)


func _run() -> void:
	await create_timer(0.4).timeout
	var game := root.get_node("Game")
	var garage := root.get_node("Garage")
	garage.persist = false
	game.player_car = game.cars[12]   # Dan The Frog

	# 1. Nothing won yet: locked items are greyed with a hint.
	change_scene_to_file("res://scenes/garage.tscn")
	await create_timer(1.2).timeout
	var screen := current_scene
	screen._look_at("body", garage.option("body", "sunset"), false)
	await shot("garage_1_paint_nothing_won")

	# 2. Races 1 and 2 won, some choices made.
	garage.race_wins = [true, true, false]
	garage.set_option("kaeru", "body", "hot_pink")
	garage.set_option("kaeru", "glow", "cyan")
	garage.set_option("kaeru", "flame", "violet")
	garage.set_option("kaeru", "plate", "pink")
	garage.set_option("kaeru", "tire", "drift")
	garage.set_option("kaeru", "rim", "turbine")
	garage.set_option("kaeru", "rim_color", "lime")
	screen._select_tab(0)
	await create_timer(0.8).timeout
	await shot("garage_2_paint_two_races_won")
	screen._select_tab(1)
	await create_timer(0.8).timeout
	screen._look_at("tire", garage.option("tire", "drift"), true)
	await shot("garage_3_wheels")
	screen._select_tab(2)
	await create_timer(0.8).timeout
	await shot("garage_4_engine_locked")

	# 3. Everything won, champion paint and gold plate, a few more choices.
	garage.race_wins = [true, true, true]
	garage.bosses_beaten = ["final_boss"]
	garage.set_option("kaeru", "body", "champion")
	garage.set_option("kaeru", "plate", "gold")
	garage.set_option("kaeru", "rim", "ring")
	screen._select_tab(2)
	await create_timer(0.8).timeout
	await shot("garage_5_engine_tier1")
	screen._select_tab(0)
	await create_timer(0.8).timeout
	await shot("garage_6_paint_champion")

	# 4. Car select shows the customised car.
	change_scene_to_file("res://scenes/car_select.tscn")
	await create_timer(1.2).timeout
	await shot("car_select_customised")

	# 5. A race with the customised car: the car from behind, on the grid.
	game.boss_race = false
	game.level = 0
	game.ai_seed = 5
	garage.set_option("kaeru", "body", "hot_pink")
	garage.set_option("kaeru", "plate", "pink")
	change_scene_to_file("res://scenes/race.tscn")
	await create_timer(2.0).timeout
	await shot("race_customised_grid")
	var race := current_scene
	race.autopilot = load("res://scripts/rival_driver.gd").new(race.player, 0.95)
	await create_timer(7.0).timeout
	await shot("race_customised_driving")
	print("DONE, failures: 0")
	quit()
