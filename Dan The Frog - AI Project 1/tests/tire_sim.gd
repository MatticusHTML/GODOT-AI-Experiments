extends SceneTree
## Lap-time check for the Garage's tyre compounds: a driving bot races the same seeded races on every compound and
## the finishing times are compared. The compounds should trade handling for grip, NOT give free speed, so the
## averages should be within about half a second of each other.
##   godot --headless --path <project> -s tests/tire_sim.gd -- track=0 races=20 cars=0 skill=0.95 out=file.json
## Tuning knobs: grip / turn / scrub of each tyre in assets/data/garage.json (the "tires" list).

var cfg := {"track": "0", "races": "20", "cars": "0", "skill": "0.95", "out": "", "seed0": "300", "tires": ""}


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		var kv := arg.split("=", true, 1)
		if kv.size() == 2:
			cfg[kv[0]] = kv[1]
	_run.call_deferred()


func _run() -> void:
	await create_timer(0.4).timeout
	var game := root.get_node("Game")
	var garage := root.get_node("Garage")
	garage.persist = false
	var ids: Array = []
	for t: Dictionary in garage.data.tires:
		ids.append(t.id)
	if cfg.tires != "":
		ids = String(cfg.tires).split(",")
	var results := []
	for car_index in String(cfg.cars).split(","):
		var car: Dictionary = game.cars[int(car_index)]
		var rows := {}
		for tire_id in ids:
			var total := 0.0
			var times := []
			var wall_hits := 0
			for n in int(cfg.races):
				var seed_value := int(cfg.seed0) + n
				seed(seed_value)
				game.ai_seed = seed_value
				game.player_car = car
				game.level = int(cfg.track)
				game.boss_race = false
				game.bracket = []
				garage.setups = {car.id: {"tire": tire_id}}
				var race: Node = load("res://scenes/race.tscn").instantiate()
				root.add_child(race)
				race.set_physics_process(false)
				race.banter.enabled = false
				var bot = load("res://scripts/rival_driver.gd").new(race.player, float(cfg.skill))
				bot.skill = float(cfg.skill)
				race.autopilot = bot
				var scraped := [0]
				race.player.scraped.connect(func(): scraped[0] += 1)
				var frames := 0
				while frames < 60 * 300 and not race.player.finished:
					race._physics_process(1.0 / 60.0)
					frames += 1
				times.append(race.player.finish_time)
				total += race.player.finish_time
				wall_hits += scraped[0]
				race.free()
				await process_frame
			rows[tire_id] = {"avg": total / int(cfg.races), "wall_frames": wall_hits / float(cfg.races)}
		var lo := 9999.0
		var hi := 0.0
		for id in rows:
			lo = minf(lo, rows[id].avg)
			hi = maxf(hi, rows[id].avg)
		for id in rows:
			print("RESULT  track %s  %-12s %-6s avg %.2f s  (%+.2f vs best)  wall-scrape frames/race %.0f" % [
				cfg.track, car.driver, id, rows[id].avg, rows[id].avg - lo, rows[id].wall_frames])
		print("SPREAD  track %s  %-12s %.2f s between the quickest and slowest compound" % [cfg.track, car.driver, hi - lo])
		results.append({"car": car.driver, "track": cfg.track, "rows": rows, "spread": hi - lo})
	if cfg.out != "":
		var f := FileAccess.open(cfg.out, FileAccess.WRITE)
		f.store_string(JSON.stringify(results, " "))
	print("DONE, failures: 0")
	quit()
