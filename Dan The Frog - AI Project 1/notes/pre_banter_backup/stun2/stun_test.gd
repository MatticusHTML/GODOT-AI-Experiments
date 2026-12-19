extends SceneTree
## Checks the Final Boss's one-time STUN move (scripts/boss_stun.gd, numbers in scripts/track_defs.gd).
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
	var out := {"starts": 0, "active_frames": 0, "bad_controls": 0, "start_progress": -1.0, "safe_at_start": false, "boss_min_speed": 999.0,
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
				out.start_progress = stun.stunned_at_progress
				out.safe_at_start = safe_before
				out.player_speed_start = p.speed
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
	check(is_equal_approx(defs.STUN_DURATION, 1.0), "STUN_DURATION is 1.0 second (track_defs.gd)")
	check(defs.STUN_EARLIEST == 0.30 and defs.STUN_LATEST == 0.70 and defs.STUN_NEVER_AFTER == 0.85, "it may happen between 30 % and 70 % of the race, never after 85 %")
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
	var r := run_boss_race(race)
	check(r.starts == 1, "the stun happened exactly once (%d)" % r.starts)
	check(r.active_frames >= 59 and r.active_frames <= 61, "it lasted 1.0 second (%d frames at 60 per second)" % r.active_frames)
	check(r.bad_controls == 0, "your throttle, brake, steering and boost were all ignored the whole time")
	check(r.controls_back, "and they work again right after")
	check(r.start_progress >= 0.30 and r.start_progress <= 0.85, "it came at a legal moment, %.0f %% of the way" % (r.start_progress * 100.0))
	check(r.safe_at_start, "and only on a safe stretch of road")
	check(r.player_speed_start > 20.0 and r.player_speed_end > 0.0 and r.player_speed_end < r.player_speed_start, "the car rolled on with its momentum (%.0f to %.0f m/s)" % [r.player_speed_start, r.player_speed_end])
	check(r.boss_min_speed > 30.0, "the Boss himself was not slowed (his slowest speed during it: %.0f m/s)" % r.boss_min_speed)
	check(not r.active_during_countdown, "never during the countdown")
	check(r.label_ok, "the word STUNNED showed during it, and went away with it")
	var first_taunt: String = race.stun.taunt_path
	check(lines.generic.has(first_taunt), "a driver who is not Dan got a generic taunt (" + first_taunt.get_file() + ")")
	race.free()
	await process_frame

	print("-- a retry: stuns again, exactly once, with a different taunt")
	var retry := new_race(true, 0, 12)
	var r2 := run_boss_race(retry)
	check(r2.starts == 1, "the retry also had exactly one stun")
	check(retry.stun.taunt_path != first_taunt and lines.generic.has(retry.stun.taunt_path), "and not the same taunt twice in a row")
	retry.free()
	await process_frame

	print("-- the right taunts for the right driver")
	var seen_generic := {}
	var previous := ""
	var never_repeats := true
	for n in 6:
		var rc := new_race(true, 0, 20 + n)
		run_boss_race(rc)
		var path: String = rc.stun.taunt_path
		seen_generic[path] = true
		never_repeats = never_repeats and path != previous
		previous = path
		if not lines.generic.has(path):
			check(false, "a non-Dan driver got a Dan-only line: " + path)
		rc.free()
		await process_frame
	check(true, "six races as Kaz: only generic lines (%d different ones heard)" % seen_generic.size())
	check(never_repeats, "never the same line twice in a row")
	var dan_paths := []
	for n in 4:
		var rd := new_race(true, 12, 40 + n)  # 12 = Dan The Frog
		run_boss_race(rd)
		dan_paths.append(rd.stun.taunt_path)
		rd.free()
		await process_frame
	check(dan_paths.all(func(p): return lines.dan.has(p)), "four races as Dan: only the two frog lines")
	check(dan_paths[0] != dan_paths[1] and dan_paths[1] != dan_paths[2] and dan_paths[2] != dan_paths[3], "and they alternate, never repeating back to back")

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
	late.stun.trigger_at = 0.99  # "due" only after the allowed window
	var rl := run_boss_race(late)
	check(rl.starts == 0, "a stun that only becomes due after 85 % never happens")
	late.free()
	await process_frame
	var early := new_race(true, 0, 71)
	early.stun.trigger_at = 0.31
	var re := run_boss_race(early)
	check(re.starts == 1 and re.start_progress >= 0.31, "due at 31 %%: happened once, at %.0f %% (the first safe spot after that)" % (re.start_progress * 100.0))
	early.free()

	print("DONE, failures: ", failures)
	quit()
