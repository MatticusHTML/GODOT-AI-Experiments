extends SceneTree
## How often do both stuns happen? 20 seeded boss races with the bot driving, two different cars. Prints the spread.
func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	await create_timer(0.4).timeout
	var game := root.get_node("Game")
	var counts := {0: 0, 1: 0, 2: 0}
	var first_at := []
	var second_at := []
	var gaps := []
	for n in 20:
		var car_index: int = [0, 12][n % 2]
		seed(900 + n)
		game.ai_seed = 900 + n
		game.player_car = game.cars[car_index]
		game.boss_race = true
		var race: Node = load("res://scenes/race.tscn").instantiate()
		root.add_child(race)
		race.set_physics_process(false)
		race.autopilot = load("res://scripts/rival_driver.gd").new(race.player, 0.97, 900 + n)
		var times := []
		var progress := []
		var was := false
		var frames := 0
		while frames < 60 * 300 and not race.cars.all(func(c): return c.finished):
			race._physics_process(1.0 / 60.0)
			frames += 1
			if race.stun.active and not was:
				times.append(race.race_time)
				progress.append(race.stun.stunned_at_progress)
			was = race.stun.active
		counts[times.size()] += 1
		if progress.size() > 0: first_at.append(snappedf(progress[0], 0.01))
		if progress.size() > 1:
			second_at.append(snappedf(progress[1], 0.01))
			gaps.append(snappedf(times[1] - times[0] - 1.0, 0.1))
		race.free()
		await process_frame
	print("INFO  stuns per race over 20 races: ", counts)
	print("INFO  first stun at: ", first_at)
	print("INFO  second stun at: ", second_at)
	print("INFO  seconds between: ", gaps)
	quit()
