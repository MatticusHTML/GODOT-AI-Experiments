extends SceneTree
## Checks the Final Boss's STUN move: two stuns per boss race (scripts/boss_stun.gd, numbers in scripts/track_defs.gd).
## Races are stepped by hand, with a bot driving the player's car, so this runs in a few seconds.

var failures := 0
var game: Node
const DT := 1.0 / 60.0


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, what: String) -> void:
	print(("  PASS  " if ok else "  FAIL  ") + what)
	if not ok:
		failures += 1


func new_race(boss: bool, car_index: int, seed_value: int, level := 0) -> Node:
	seed(seed_value)
	game.ai_seed = seed_value
	game.player_car = game.cars[car_index]
	game.level = level
	game.boss_race = boss
	var race: Node = load("res://scenes/race.tscn").instantiate()
	root.add_child(race)
	race.set_physics_process(false)  # we step it ourselves
	race.autopilot = load("res://scripts/rival_driver.gd").new(race.player, 0.97, seed_value)
	return race


## Runs a whole boss race and writes down what the stun did.
func run_boss_race(race: Node) -> Dictionary:
	var stun = race.stun
	var out := {"stuns": [], "starts": 0, "active_frames": 0, "bad_controls": 0, "start_progress": -1.0, "safe_at_start": false, "boss_min_speed": 999.0,
		"active_during_countdown": false, "controls_back": false, "frames_after": 0, "label_ok": true, "player_speed_start": 0.0, "player_speed_end": 0.0}
	var was := false
	var frames := 0
	while frames < 60 * 300 and not race.cars.all(func(c): return c.finished):
		var safe_before: bool = stun.is_safe_spot()
		race._physics_process(DT)
		frames += 1
		if race.state == race.State.COUNTDOWN and stun.active:
			out.active_during_countdown = true
		if stun.active:
			out.active_frames += 1
			var p = race.player
			if p.throttle != 0.0 or p.brake != 0.0 or p.steer != 0.0 or p.nitro_held:
				out.bad_controls += 1
			out.boss_min_speed = minf(out.boss_min_speed, race.cars[1].speed)
			out.label_ok = out.label_ok and stun.label.visible and stun.label.text == "STUNNED"
			if not was:
				out.starts += 1
				if out.starts == 1:
					out.start_progress = stun.stunned_at_progress
					out.safe_at_start = safe_before
					out.player_speed_start = p.speed
				out.stuns.append({"progress": stun.stunned_at_progress, "safe": safe_before, "t": race.race_time, "frames": 0, "taunt": stun.taunt_path})
			out.stuns.back().frames += 1
			out.player_speed_end = p.speed
		elif was:
			out.frames_after = 1
		elif out.frames_after > 0 and out.frames_after < 40:
			out.frames_after += 1
			if race.player.throttle > 0.0:
				out.controls_back = true  # the bot's input works again after the stun
		if not stun.active and not stun.label.visible:
			pass
		elif not stun.active and stun.label.visible:
			out.label_ok = false  # the word must go away with the stun
		was = stun.active
	return out


func has_script(node: Node, file: String) -> bool:
	for child in node.find_children("*", "", true, false):
		if child.get_script() != null and child.get_script().resource_path.ends_with(file):
			return true
	return false


func no_text_anywhere(node: Node, fragment: String) -> bool:
	if node is Label and String(node.text).contains(fragment):
		return false
	for child in node.get_children():
		if not no_text_anywhere(child, fragment):
			return false
	return true


func _run() -> void:
	await create_timer(0.4).timeout
	game = root.get_node("Game")
	var defs = load("res://scripts/track_defs.gd")
	var lines: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/data/boss_stun.json"))

	print("-- the numbers")
	check(defs.STUNS_PER_RACE == 2, "STUNS_PER_RACE is 2 (track_defs.gd)")
	check(is_equal_approx(defs.STUN_DURATION, 1.0), "STUN_DURATION is 1.0 second (track_defs.gd)")
	check(defs.STUN_WINDOWS[0] == Vector2(0.25, 0.45) and defs.STUN_WINDOWS[1] == Vector2(0.55, 0.75), "stun 1 is due at 25 to 45 % of the race, stun 2 at 55 to 75 %")
	check(defs.STUN_NEVER_BEFORE == 0.15 and defs.STUN_NEVER_AFTER == 0.85 and defs.STUN_MIN_GAP == 15.0, "never in the first 15 % or after 85 %, at least 15 s between them")
	check(lines.generic.size() == 5 and lines.dan.size() == 2, "five generic taunts and two for Dan")
	for path: String in lines.generic + lines.dan:
		check(ResourceLoader.exists(path), "  clip exists: " + path.get_file())

	print("-- normal races and Free Drive have no stun")
	var normal := new_race(false, 0, 3)
	check(normal.stun == null, "race 1: no stun")
	check(not has_script(normal, "boss_stun.gd") and not has_script(normal, "boss_rumble.gd"), "race 1: no boss pieces at all")
	for _i in 600:
		normal._physics_process(DT)
	check(true, "race 1 ran 10 seconds without trouble")
	normal.free()
	await process_frame
	game.boss_race = false
	change_scene_to_file("res://scenes/free_drive.tscn")
	for _i in 20:
		await process_frame
	check(current_scene != null and not has_script(current_scene, "boss_stun.gd"), "Free Drive: no stun")

	print("-- one boss race, looked at closely")
	var race := new_race(true, 0, 11)
	check(race.stun != null and race.stun.enabled, "boss race: the stun is set up")
	check(no_text_anywhere(race, "BOSS BOOST"), "the BOSS BOOST! text is gone")
	check(race.stun.label.text == "STUNNED" and not race.stun.label.visible, "the word STUNNED is hidden until it happens, and says only that")
	check(race.stun.triggers.size() == 2 and race.stun.triggers[0] >= 0.25 and race.stun.triggers[0] <= 0.45 and race.stun.triggers[1] >= 0.55 and race.stun.triggers[1] <= 0.75,
			"the two due moments were picked inside their own windows (%s)" % str(race.stun.triggers))
	var r := run_boss_race(race)
	check(r.starts == 2, "the Boss stunned you exactly twice (%d)" % r.starts)
	var each_second: bool = r.stuns.size() == 2 and r.stuns.all(func(s): return s.frames >= 59 and s.frames <= 61)
	check(each_second, "each stun lasted 1.0 second (frames: %s at 60 per second)" % str(r.stuns.map(func(s): return s.frames)))
	check(r.bad_controls == 0, "your throttle, brake, steering and boost were all ignored the whole time, in both")
	check(r.controls_back, "and they work again right after")
	if r.stuns.size() == 2:
		var a: Dictionary = r.stuns[0]
		var b: Dictionary = r.stuns[1]
		check(a.progress >= 0.25 and a.progress < 0.85 and b.progress >= 0.55 and b.progress <= 0.85, "legal moments: %.0f %% and %.0f %% of the way" % [a.progress * 100.0, b.progress * 100.0])
		check(a.progress >= 0.15 and b.progress > a.progress, "never in the first 15 %, and the second comes after the first")
		check(b.t - a.t - 1.0 >= 15.0, "at least 15 s between them (%.1f s from the end of one to the start of the next)" % (b.t - a.t - 1.0))
		check(a.safe and b.safe, "each only on a safe stretch of road")
		check(a.taunt != b.taunt, "the two taunts in one race are different (%s, %s)" % [a.taunt.get_file(), b.taunt.get_file()])
		check(lines.generic.has(a.taunt) and lines.generic.has(b.taunt), "a driver who is not Dan got generic taunts")
	check(r.player_speed_start > 20.0 and r.player_speed_end > 0.0, "the car rolled on with its momentum (%.0f m/s at the first stun)" % r.player_speed_start)
	check(r.boss_min_speed > 30.0, "the Boss himself was not slowed (his slowest speed during them: %.0f m/s)" % r.boss_min_speed)
	check(not r.active_during_countdown, "never during the countdown")
	check(r.label_ok, "the word STUNNED showed during them, and went away with them")
	var last_taunt_of_race: String = race.stun.taunt_path
	race.free()
	await process_frame

	print("-- a retry: stuns twice again, and the first taunt differs from the last one before")
	var retry := new_race(true, 0, 12)
	var r2 := run_boss_race(retry)
	check(r2.starts == 2, "the retry also had two stuns (%d)" % r2.starts)
	check(retry.stun.taunt_paths.size() == 2 and retry.stun.taunt_paths[0] != last_taunt_of_race and retry.stun.taunt_paths[0] != retry.stun.taunt_paths[1],
			"and no taunt twice in a row, even across the retry")
	retry.free()
	await process_frame

	print("-- the right taunts for the right driver")
	var sequence: Array[String] = []
	var only_generic := true
	for n in 6:
		var rc := new_race(true, 0, 20 + n)
		run_boss_race(rc)
		for path: String in rc.stun.taunt_paths:
			sequence.append(path)
			only_generic = only_generic and lines.generic.has(path)
		rc.free()
		await process_frame
	check(only_generic, "six races as Kaz: only generic lines (%d taunts heard, %d different)" % [sequence.size(), sequence.duplicate().reduce(func(acc, p): acc[p] = true; return acc, {}).size()])
	var back_to_back := false
	for k in range(1, sequence.size()):
		back_to_back = back_to_back or sequence[k] == sequence[k - 1]
	check(not back_to_back, "never the same line twice in a row")
	var dan_sequence: Array[String] = []
	var dan_two_each := true
	for n in 4:
		var rd := new_race(true, 12, 40 + n)  # 12 = Dan The Frog
		run_boss_race(rd)
		dan_two_each = dan_two_each and rd.stun.taunt_paths.size() == 2 and rd.stun.taunt_paths[0] != rd.stun.taunt_paths[1]
		dan_sequence.append_array(rd.stun.taunt_paths)
		rd.free()
		await process_frame
	check(dan_sequence.size() == 8 and dan_sequence.all(func(p): return lines.dan.has(p)), "four races as Dan: only the two frog lines (8 taunts)")
	check(dan_two_each, "and in each race he heard BOTH frog lines, one per stun")
	var dan_alternates := true
	for k in range(1, dan_sequence.size()):
		dan_alternates = dan_alternates and dan_sequence[k] != dan_sequence[k - 1]
	check(dan_alternates, "and they always alternate, never repeating back to back")

	print("-- the safe-spot rule, directly")
	var rs := new_race(true, 0, 60)
	rs.stun.enabled = false
	for _i in 240:
		rs._physics_process(DT)  # past the countdown
	var track = rs.track  # (no class names in type annotations: they compile before the autoloads exist)
	var player = rs.player
	var start_index: int = load("res://scripts/track.gd").START_INDEX
	player.place(track, start_index + 20, 0.0)
	player.speed = 60.0
	check(rs.stun.is_safe_spot(), "on the long start straight, in the middle of the road: safe")
	player.place(track, start_index + 20, track.half_width - 1.0)
	player.speed = 60.0
	check(not rs.stun.is_safe_spot(), "next to a wall: not safe")
	player.place(track, start_index + 20, 0.0)
	player.speed = 5.0
	check(not rs.stun.is_safe_spot(), "crawling: not safe")
	var corner := start_index + 20
	while corner < track.count() - 1 and track.curvature[corner] < 0.0005:
		corner += 1
	player.place(track, corner - 30, 0.0)  # about 60 m before the first corner
	player.speed = 70.0
	check(not rs.stun.is_safe_spot(), "70 m/s, a corner about 60 m ahead: not safe")
	player.place(track, track.finish_index - 40, 0.0)
	player.speed = 60.0
	check(not rs.stun.is_safe_spot(), "right before the finish line: not safe")
	rs.free()
	await process_frame

	print("-- it waits for a safe spot, and never after 85 %")
	var late := new_race(true, 0, 70)
	late.stun.triggers.assign([0.99, 0.99])  # "due" only after the allowed window
	var rl := run_boss_race(late)
	check(rl.starts == 0, "stuns that only become due after 85 % never happen")
	late.free()
	await process_frame
	var early := new_race(true, 0, 71)
	early.stun.triggers.assign([0.05, 0.06])  # both "due" at once: still never before 15 %, and still 15 s apart
	var re := run_boss_race(early)
	check(re.starts == 2 and re.start_progress >= 0.15, "due at once: the first still waited until %.0f %% (never before 15 %%)" % (re.start_progress * 100.0))
	check(re.stuns.size() == 2 and re.stuns[1].t - re.stuns[0].t - 1.0 >= 15.0, "and the second still waited 15 s after the first (%.1f s)" % (re.stuns[1].t - re.stuns[0].t - 1.0))
	early.free()

	print("DONE, failures: ", failures)
	quit()
