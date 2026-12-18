extends SceneTree
## Checks the rival boost shares, the real-straight boost rule, the form roll and personalities, the seed option,
## and that the Final Boss is never randomised. (scripts/rival_driver.gd, scripts/driver_traits.gd, scripts/track_defs.gd)

var failures := 0
var game: Node
const DT := 1.0 / 60.0


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, what: String) -> void:
	print(("  PASS  " if ok else "  FAIL  ") + what)
	if not ok:
		failures += 1


func new_race(boss: bool, car_index: int, seed_value: int, level := 0, with_bot := true) -> Node:
	seed(seed_value)
	game.ai_seed = seed_value
	game.player_car = game.cars[car_index]
	game.level = level
	game.boss_race = boss
	var race: Node = load("res://scenes/race.tscn").instantiate()
	root.add_child(race)
	race.set_physics_process(false)
	if with_bot:
		race.autopilot = load("res://scripts/rival_driver.gd").new(race.player, 0.95, seed_value)  # seeded too, so repeat races are identical
	return race


## Drives a whole race by hand and writes down what the rivals did with their boost.
func run_race(race: Node, stop_when_player_finishes := true) -> Dictionary:
	var out := {"boost_frames": {}, "starts": [], "mistakes": {}, "first_mistake_time": 999.0, "max_boost_speed_ratio": 0.0,
		"finish_times": [], "frames": 0, "max_nitro_over_share": 0.0}
	var was := {}
	var frames := 0
	while frames < 60 * 400:
		# what each rival is about to decide: remember its straight length before the step
		race._physics_process(DT)
		frames += 1
		for i in race.drivers.size():
			var d = race.drivers[i]
			var c = d.car
			out.boost_frames[c.data.id] = out.boost_frames.get(c.data.id, 0) + (1 if c.boosting else 0)
			if d.boost_on and not was.get(c.data.id, false):
				out.starts.append({"id": c.data.id, "straight": d.clear_straight, "needed": float(d.traits.boost_straight), "tank": c.nitro / maxf(c.boost_share, 0.001), "need_tank": float(d.traits.boost_start)})
			was[c.data.id] = d.boost_on
			if c.boosting and not d.is_boss:
				out.max_boost_speed_ratio = maxf(out.max_boost_speed_ratio, c.speed / (c.top_speed * d.skill))
			out.max_nitro_over_share = maxf(out.max_nitro_over_share, c.nitro - c.boost_share)
			if d.mistake != "" and out.first_mistake_time == 999.0:
				out.first_mistake_time = minf(out.first_mistake_time, race.race_time)
			out.mistakes[c.data.id] = d.mistakes_made
		if race.player.finished and stop_when_player_finishes:
			break
		if race.cars.all(func(c): return c.finished):
			break
	out.frames = frames
	for c in race.standings():
		out.finish_times.append(snappedf(c.finish_time, 0.001) if c.finished else -1.0)
	return out


func _run() -> void:
	await create_timer(0.4).timeout
	game = root.get_node("Game")
	var defs = load("res://scripts/track_defs.gd")
	var traits = load("res://scripts/driver_traits.gd")
	var rd_script = load("res://scripts/rival_driver.gd")
	var car_script = load("res://scripts/car.gd")

	print("-- the named numbers")
	check(is_equal_approx(defs.RIVAL_BOOST_SHARE, 0.667), "RIVAL_BOOST_SHARE = 0.667 (two thirds of yours)")
	check(is_equal_approx(defs.BOSS_BOOST_SHARE, 1.0), "BOSS_BOOST_SHARE = 1.0 (the same as yours)")
	check(is_equal_approx(defs.BOSS.boss_boost_share, defs.BOSS_BOOST_SHARE), "the Boss entry follows BOSS_BOOST_SHARE")
	check(is_equal_approx(car_script.BOOST_TOP_MULT, 1.22) and is_equal_approx(car_script.BOOST_DRAIN, 0.38), "the car's boost physics are named numbers, same values as before")

	print("-- tank sizes in a real race")
	var r1 := new_race(false, 0, 5)
	check(is_equal_approx(r1.player.boost_share, 1.0) and is_equal_approx(r1.player.nitro, 1.0), "you: a full normal tank")
	var all_two_thirds := true
	for i in range(1, r1.cars.size()):
		all_two_thirds = all_two_thirds and is_equal_approx(r1.cars[i].boost_share, 0.667) and is_equal_approx(r1.cars[i].nitro, 0.667)
	check(all_two_thirds, "all three rivals: a tank of 0.667, starting full")
	r1.free()
	await process_frame
	var rb := new_race(true, 0, 6)
	check(is_equal_approx(rb.cars[1].boost_share, 1.0) and is_equal_approx(rb.cars[1].nitro, 1.0), "the Final Boss: a full tank of 1.0, the same as yours")
	check(is_equal_approx(rb.player.boost_share, 1.0), "and yours is unchanged")
	rb.free()
	await process_frame

	print("-- form roll and personalities (no race needed)")
	check(traits.ROSTER.size() == game.cars.size(), "every one of the %d drivers has a personality" % game.cars.size())
	var all_known := true
	for id in traits.ROSTER:
		all_known = all_known and traits.ARCHETYPES.has(traits.ROSTER[id])
	check(all_known, "and every personality named exists")
	var lowest := 9.0
	var highest := -9.0
	var worst_pace := 0.0
	var archetype_count := {}
	for data: Dictionary in game.cars:
		for s in 150:
			var c = car_script.new()
			c.data = data
			var d = rd_script.new(c, 0.9, 1000 + s)
			lowest = minf(lowest, d.form)
			highest = maxf(highest, d.form)
			worst_pace = maxf(worst_pace, absf(d.skill / 0.9 - 1.0))
			c.free()
		var t: Dictionary = traits.traits_for(data)
		archetype_count[t.archetype] = archetype_count.get(t.archetype, 0) + 1
	print("  INFO  form rolls ranged from %+.3f to %+.3f; the biggest total pace change was %.3f; personalities: %s" % [lowest, highest, worst_pace, archetype_count])
	check(lowest >= -traits.FORM_MAX - 1e-6 and highest <= traits.FORM_MAX + 1e-6, "form never goes beyond plus or minus 4 %")
	check(worst_pace <= traits.PACE_MAX + 1e-6, "form + personality never changes a driver's pace by more than 5 %")
	check(lowest < -0.02 and highest > 0.02, "but days really do differ: good and bad days both happen")

	print("-- the Boss and a bot are never randomised")
	var bc = car_script.new()
	bc.data = defs.BOSS_DATA if "BOSS_DATA" in defs else {"id": "final_boss", "boss": true, "speed": 10, "handling": 9}
	var boss_a = rd_script.new(bc, 0.985, 1)
	var boss_b = rd_script.new(bc, 0.985, 2)
	check(boss_a.form == 0.0 and is_equal_approx(boss_a.skill, 0.985) and is_equal_approx(boss_b.skill, 0.985), "the Boss: no form roll, exactly his base pace, whatever the seed")
	check(boss_a.mistake_timer > 1.0e8, "the Boss never makes a mistake")
	var pc = car_script.new()
	pc.data = game.cars[0]
	pc.is_player = true
	var bot = rd_script.new(pc, 0.95, 3)
	check(bot.form == 0.0 and is_equal_approx(bot.skill, 0.95) and bot.mistake_timer > 1.0e8, "a bot driving your car: exact pace, no form, no mistakes")

	print("-- the seed option")
	var same_a = rd_script.new(_fake(game.cars[5]), 0.9, 77)
	var same_b = rd_script.new(_fake(game.cars[5]), 0.9, 77)
	check(same_a.form == same_b.form and same_a.mistake_timer == same_b.mistake_timer, "same seed, same driver: the same form and the same mistake schedule")
	var differs := 0
	for s in 40:
		if rd_script.new(_fake(game.cars[5]), 0.9, 100 + s).form != same_a.form:
			differs += 1
	check(differs >= 35, "different seeds give different luck (%d of 40 differ)" % differs)
	var x := new_race(false, 0, 31, 0)
	var rx := run_race(x, false)
	x.free()
	await process_frame
	var y := new_race(false, 0, 31, 0)
	var ry := run_race(y, false)
	y.free()
	await process_frame
	check(rx.finish_times == ry.finish_times, "two whole races with the same seed finish with identical times: %s" % [rx.finish_times])
	var z := new_race(false, 0, 32, 0)
	var rz := run_race(z, false)
	z.free()
	await process_frame
	check(rz.finish_times != rx.finish_times, "and a different seed gives a different race")

	print("-- rivals really boost now, on real straights, and it really makes them faster")
	var total_boost := 0.0
	var starts_ok := true
	var any_speed_gain := false
	var tank_ok := true
	var count := 0
	for level in 3:
		for s in 4:
			var race := new_race(false, 0, 200 + level * 10 + s, level)
			var res := run_race(race, true)
			race.free()
			await process_frame
			for id in res.boost_frames:
				total_boost += res.boost_frames[id] * DT
				count += 1
			for st in res.starts:
				starts_ok = starts_ok and st.straight >= st.needed - 0.5 and st.tank >= st.need_tank - 0.02
			any_speed_gain = any_speed_gain or res.max_boost_speed_ratio > 1.04
			tank_ok = tank_ok and res.max_nitro_over_share <= 1e-4
	var per_rival := total_boost / maxf(count, 1)
	print("  INFO  rivals boosted %.1f seconds each per race on average (12 races, 3 tracks)" % per_rival)
	check(per_rival > 1.0, "rivals use their boost (more than 1 second each, per race)")
	check(per_rival < 12.0, "but not endlessly (their tank is two thirds of yours)")
	check(starts_ok, "every boost started on a real straight (the driver's own minimum) with enough tank")
	check(any_speed_gain, "while boosting, rivals go clearly faster than their normal top pace")
	check(tank_ok, "no rival ever held more than its own tank")

	print("-- the Final Boss uses his full tank")
	var boss_race := new_race(true, 0, 55)
	var rbr := run_race(boss_race, false)
	var boss_boost_s: float = rbr.boost_frames.get("final_boss", 0) * DT
	var boss_starts: int = rbr.starts.filter(func(s): return s.id == "final_boss").size()
	print("  INFO  the Boss boosted %.1f s in %d bursts; his driver form %.3f, mistakes %d" % [boss_boost_s, boss_starts, boss_race.drivers[0].form, boss_race.drivers[0].mistakes_made])
	check(boss_starts >= 3, "he boosts several times in a race (%d bursts)" % boss_starts)
	check(boss_race.drivers[0].form == 0.0 and boss_race.drivers[0].mistakes_made == 0, "he made no mistakes and had no form roll")
	check(rbr.max_nitro_over_share <= 1e-4, "his tank never goes above 1.0")
	boss_race.free()
	await process_frame

	print("-- mistakes: visible, never in the first seconds, never silly")
	var total_mistakes := 0
	var races_run := 0
	var earliest := 999.0
	var max_one_driver := 0
	for s in 10:
		var race := new_race(false, 0, 300 + s, 1)
		var res := run_race(race, true)
		race.free()
		await process_frame
		races_run += 1
		earliest = minf(earliest, res.first_mistake_time)
		for id in res.mistakes:
			total_mistakes += res.mistakes[id]
			max_one_driver = maxi(max_one_driver, res.mistakes[id])
	print("  INFO  %d mistakes in %d races (%.1f per race for 3 rivals); the most by one driver in one race: %d; earliest at %.1f s" % [total_mistakes, races_run, float(total_mistakes) / races_run, max_one_driver, earliest])
	check(total_mistakes > 0, "rivals do slip now and then")
	check(max_one_driver <= 6, "but nobody slips more than 6 times in a race")
	check(earliest >= 7.0, "and never in the first 7 seconds")

	print("-- results still come out right")
	var rr := new_race(false, 0, 90, 2)
	run_race(rr, false)
	var order: Array = rr.standings()
	var sorted_ok := true
	for i in range(1, order.size()):
		sorted_ok = sorted_ok and order[i - 1].finished and (not order[i].finished or order[i - 1].finish_time <= order[i].finish_time)
	check(sorted_ok, "the standings are in finishing order")
	check(rr.cars.all(func(c): return c.finished), "every car finished")
	rr.free()

	print("DONE, failures: ", failures)
	quit()


func _fake(data: Dictionary) -> Node:
	var c = load("res://scripts/car.gd").new()
	c.data = data
	return c
