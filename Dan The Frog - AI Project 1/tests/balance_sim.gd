extends SceneTree
## Balance simulator. Runs many seeded races with a driving bot in the player's car and reports how they go.
## Same seed = same luck, so "before" and "after" a balance change can be compared fairly.
##
##   godot --headless --path <project> -s tests/balance_sim.gd -- track=0 races=30 skills=0.90,0.95,0.99 cars=12,0,7 label=before out=result.json
##
##   track  = 0, 1, 2 (races 1 to 3) or boss
##   cars   = positions in cars.json of the player's car: 12 = Dan (9/9/9, fast), 0 = Kaz (8/7/8, mid), 7 = Moose (6/6/5, slow)
##   skills = how well the bot drives (its pace), e.g. 0.90 decent, 0.95 good, 0.99 very good
##   rivals=old = races 1 to 3 rivals behave as they did before the rework (no boost, no form roll, no mistakes, the old random +-3 % pace roll),
##                so a change can be measured on its own with the same bot
##   tier=1      = the player has the Garage engine tier from beating one boss (+2 % top speed and acceleration); default 0
##   boss_skill  = try a different pace for the Final Boss (e.g. 0.97); rival_scale = multiply the three rivals' pace (e.g. 0.97)
## Each race is stepped by calling the race's own physics function in a loop, with no window and no waiting.

var cfg := {"track": "0", "races": "30", "skills": "0.90,0.95,0.99", "cars": "12,0,7", "label": "run", "out": "", "seed0": "1000", "boss_skill": "", "rival_scale": "", "rivals": "new", "tier": "0"}


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		var kv := arg.split("=", true, 1)
		if kv.size() == 2:
			cfg[kv[0]] = kv[1]
	_run.call_deferred()


func _run() -> void:
	await create_timer(0.3).timeout  # let the autoloads (Game, Settings...) finish loading
	var game := root.get_node("Game")
	var boss: bool = cfg.track == "boss"
	var track_level := 0 if boss else int(cfg.track)
	var results := []
	var started := Time.get_ticks_msec()
	for car_index in String(cfg.cars).split(","):
		for skill_text in String(cfg.skills).split(","):
			var skill := float(skill_text)
			var tally := {"car": int(car_index), "bot_skill": skill, "races": 0, "wins": 0, "pos_sum": 0.0, "time_sum": 0.0,
				"margin_sum": 0.0, "margin_list": [], "rival_best_sum": 0.0, "boss_boost_s": 0.0, "positions": [0, 0, 0, 0, 0]}
			for n in int(cfg.races):
				var one := await _one_race(game, int(car_index), skill, track_level, boss, int(cfg.seed0) + n)
				tally.races += 1
				tally.wins += 1 if one.position == 1 else 0
				tally.pos_sum += one.position
				tally.time_sum += one.time
				tally.margin_sum += one.margin
				tally.margin_list.append(snappedf(one.margin, 0.01))
				tally.rival_best_sum += one.rival_best
				tally.boss_boost_s += one.rival_boost_s
				tally.positions[one.position] += 1
			var r := tally.races as float
			var row := {
				"label": cfg.label, "track": cfg.track, "car": tally.car, "car_name": game.cars[tally.car].driver, "bot_skill": skill,
				"races": tally.races, "win_rate": snappedf(tally.wins / r, 0.001), "avg_position": snappedf(tally.pos_sum / r, 0.01),
				"avg_player_time": snappedf(tally.time_sum / r, 0.01), "avg_margin_to_best_rival": snappedf(tally.margin_sum / r, 0.01),
				"avg_rival_boost_s_per_race": snappedf(tally.boss_boost_s / r, 0.01), "position_counts": tally.positions.slice(1),
				"margins": tally.margin_list,
			}
			results.append(row)
			print("RESULT  track %s  %-12s bot %.2f  win %3d%%  avg pos %.2f  margin to best rival %+6.2fs  rival boost %.1fs/race  positions %s" % [
				cfg.track, row.car_name, skill, row.win_rate * 100.0, row.avg_position, row.avg_margin_to_best_rival, row.avg_rival_boost_s_per_race, row.position_counts])
	if cfg.out != "":
		var f := FileAccess.open(cfg.out, FileAccess.WRITE)
		f.store_string(JSON.stringify(results, " "))
		f.close()
	print("DONE, failures: 0   (%d races in %.0f s)" % [results.size() * int(cfg.races), (Time.get_ticks_msec() - started) / 1000.0])
	quit()


## One whole race. Returns the bot's finishing position, its time, and how far ahead of the best rival it finished
## (positive = the bot was faster than the best rival; for the boss race the best rival is the Final Boss).
func _one_race(game: Node, car_index: int, skill: float, level: int, boss: bool, seed_value: int) -> Dictionary:
	seed(seed_value)
	if "ai_seed" in game:
		game.ai_seed = seed_value
	game.player_car = game.cars[car_index]
	game.level = level
	game.boss_race = boss
	game.bracket = []   # a fresh group of rivals for every simulated race (as before the bracket existed)
	var garage := root.get_node("Garage")
	garage.persist = false                      # the simulator never writes a save
	garage.setups = {}                          # stock look and tyres
	garage.race_wins = [false, false, false]
	garage.bosses_beaten = ["final_boss"] if int(cfg.tier) >= 1 else []   # tier=1: the player's engine upgrade is on
	var race: Node = load("res://scenes/race.tscn").instantiate()
	root.add_child(race)
	race.set_physics_process(false)  # we step it ourselves below
	if boss and cfg.boss_skill != "":
		race.drivers[0].skill = float(cfg.boss_skill)  # the Boss has no random roll, so this is exactly his pace
	if not boss and cfg.rivals == "old":
		var base: float = load("res://scripts/track_defs.gd").LEVELS[level].rival_skill
		for d in race.drivers:
			d.skill = base * d.rng.randf_range(0.965, 1.03)   # the old pace roll
			d.mistake_timer = 1.0e9                            # no slips
			d.car.boost_share = 0.0                            # no boost at all
			d.car.nitro = 0.0
	if not boss and cfg.rival_scale != "":
		for d in race.drivers:
			d.skill *= float(cfg.rival_scale)  # e.g. 0.97 = every rival 3 % slower; each keeps its own form and personality
	var bot = load("res://scripts/rival_driver.gd").new(race.player, skill)
	bot.skill = skill  # an exact pace for the bot (older versions multiplied it by a small random roll)
	race.autopilot = bot
	var rival_boost_s := 0.0
	var frames := 0
	var delta := 1.0 / 60.0
	var wait_after := 0
	while frames < 60 * 420:
		race._physics_process(delta)
		frames += 1
		for c in race.cars:
			if not c.is_player and c.boosting:
				rival_boost_s += delta
		if race.player.finished:
			wait_after += 1
			# the boss race also needs his time, so give him up to a minute to cross the line
			if not boss or race.cars.all(func(c): return c.finished) or wait_after > 60 * 60:
				break
	var place := 1
	var best_finish := 9999.0   # the earliest finish time among the rivals that have already crossed the line
	var best_eta := 9999.0      # for rivals still racing: seconds until they would finish at their current speed
	var length: float = race.track.race_length()
	for c in race.cars:
		if c.is_player:
			continue
		if c.finished:
			best_finish = minf(best_finish, c.finish_time)
			if c.finish_time < race.player.finish_time:
				place += 1
		else:
			best_eta = minf(best_eta, (length - c.distance) / maxf(c.speed, 20.0))
	# margin: seconds ahead of the best rival (positive), or behind the one who beat the bot (negative)
	var margin: float = best_eta
	var rival_best: float = race.player.finish_time + best_eta
	if best_finish < 9000.0 and best_finish <= race.player.finish_time:
		margin = best_finish - race.player.finish_time
		rival_best = best_finish
	elif best_finish < 9000.0:
		margin = best_finish - race.player.finish_time  # the rival crossed after the bot: positive lead
		rival_best = best_finish
	var out := {"position": place, "time": race.player.finish_time, "rival_best": rival_best, "margin": margin, "rival_boost_s": rival_boost_s}
	race.free()
	await process_frame
	return out
