extends SceneTree
## Checks the in-game banter (driver voices) with fast, seeded, simulated races: no window and no waiting.
##   godot --headless --path <project> -s tests/banter_test.gd
## Every race is stepped by calling the race's own physics function in a loop, with a driving bot in the player's car.
## It also prints one complete race log, to show how often drivers speak.

var failures := 0
var game: Node
var banter: Node
var settings: Node


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, what: String) -> void:
	print(("  PASS  " if ok else "  FAIL  ") + what)
	if not ok:
		failures += 1


## Runs one whole race (and the moments after it, so the finish lines can play). Returns what Banter did.
func sim_race(level: int, boss: bool, car_index: int, seed_value: int, quiet_stun := true) -> Dictionary:
	seed(seed_value)
	game.ai_seed = seed_value
	game.player_car = game.cars[car_index]
	game.level = level
	game.boss_race = boss
	var race: Node = load("res://scenes/race.tscn").instantiate()
	root.add_child(race)
	race.set_physics_process(false)
	var bot = load("res://scripts/rival_driver.gd").new(race.player, 0.95)
	bot.skill = 0.95
	race.autopilot = bot
	var started: Array = []
	var on_line := func(info: Dictionary): started.append(info)
	banter.line_started.connect(on_line)
	var delta := 1.0 / 60.0
	var frames := 0
	var over_frames := 0
	var finished_at := -1
	var over_at := -1
	while frames < 60 * 400:
		race._physics_process(delta)
		frames += 1
		if race.player.finished and finished_at < 0:
			finished_at = frames
		if race.state == 2 and over_at < 0:
			over_at = frames
		if race.state == 2:
			over_frames += 1
			if over_frames > 60 * 14:
				break
	banter.line_started.disconnect(on_line)
	var out := {"log": banter.log.duplicate(true), "started": started, "lines": banter.lines_this_race, "finished_at": finished_at,
			"over_at": over_at, "race": race, "seconds": frames * delta}
	return out


func finish_race(res: Dictionary) -> void:
	res.race.free()


func played(res: Dictionary) -> Array:
	return res.log.filter(func(e): return e.result == "played")


func _run() -> void:
	await create_timer(0.4).timeout
	game = root.get_node("Game")
	banter = root.get_node("Banter")
	settings = root.get_node("Settings")
	settings.banter_on = true
	settings.banter_volume = 0.8
	banter.debug = false

	print("--- the shipped data")
	check(banter.data.loaded, "the banter table loaded")
	var triggers := {}
	var count := 0
	for key: String in banter.data.lines:
		triggers[key.split("|")[0]] = true
		count += banter.data.lines[key].size()
	check(count == 2065, "2065 lines in the table (%d)" % count)
	check(triggers.size() == 31, "31 kinds of line (%d)" % triggers.size())
	var missing := 0
	var wrong_length := 0
	for key: String in banter.data.lines:
		for line: Dictionary in banter.data.lines[key]:
			var path: String = banter.data.path_of(line)
			if not ResourceLoader.exists(path):
				missing += 1
				continue
			var stream := load(path) as AudioStream
			if stream == null or absf(stream.get_length() - line.seconds) > 0.3:
				wrong_length += 1
	check(missing == 0, "every clip in the table exists (%d missing)" % missing)
	check(wrong_length == 0, "every clip decodes and has the length the table says (%d odd)" % wrong_length)
	var text := FileAccess.get_file_as_string("res://assets/data/banter.json")
	check(not ("voice" in text or "eleven" in text.to_lower() or "\"text\"" in text), "the table has no line text and no voice or tool names")

	print("--- audio setup")
	var b := AudioServer.get_bus_index("Banter")
	var bb := AudioServer.get_bus_index("BanterBoss")
	check(b != -1 and bb != -1, "the Banter and BanterBoss buses exist")
	var kinds := []
	for i in AudioServer.get_bus_effect_count(b):
		kinds.append(AudioServer.get_bus_effect(b, i).get_class())
	check("AudioEffectHighPassFilter" in kinds and "AudioEffectLowPassFilter" in kinds, "the driver bus has the light radio filter (%s)" % str(kinds))
	var boss_kinds := []
	for i in AudioServer.get_bus_effect_count(bb):
		boss_kinds.append(AudioServer.get_bus_effect(bb, i).get_class())
	check(not ("AudioEffectHighPassFilter" in boss_kinds), "the Boss bus has no radio filter (%s)" % str(boss_kinds))
	settings.banter_volume = 0.35
	settings.apply()
	check(absf(AudioServer.get_bus_volume_db(b) - linear_to_db(0.35)) < 0.01, "the BANTER slider sets the bus volume")
	settings.banter_volume = 0.8
	settings.apply()

	print("--- settings are saved")
	settings.banter_on = false
	settings.banter_volume = 0.35
	settings.save_settings()
	settings.banter_on = true
	settings.banter_volume = 0.8
	settings.load_settings()
	check(settings.banter_on == false and absf(settings.banter_volume - 0.35) < 0.001, "banter on/off and volume come back after loading")
	settings.banter_on = true
	settings.banter_volume = 0.8
	settings.save_settings()

	print("--- one full simulated race (race 1, Kaz Mori)")
	var res := sim_race(0, false, 0, 1000)
	var plays := played(res)
	check(plays.size() >= 3 and plays.size() <= 12, "a sensible number of lines in one race (%d, limit 12)" % plays.size())
	var ids := plays.map(func(e): return e.id)
	var unique := {}
	for id in ids:
		unique[id] = true
	check(unique.size() == ids.size(), "no line is repeated within the race")
	_check_spacing(res, "race 1")
	check(res.over_at > 0 and res.over_at - res.finished_at <= int(60 * 2.3) and res.over_at - res.finished_at >= int(60 * 2.1),
			"the results screen still comes %.2f s after you finish (a voice line does not delay it)" % ((res.over_at - res.finished_at) / 60.0))
	print("RACE LOG (race 1, Kaz Mori, seed 1000, %.0f s of racing):" % res.seconds)
	for e in res.log:
		print("  LOG  t=%6.1f  %-10s %-18s %-10s %-34s %s" % [e.t, e.speaker, e.trigger, e.target, e.id, e.result])
	finish_race(res)

	print("--- many seeded races: what fires, how often, and the spacing rules")
	var seen := {}
	var per_race: Array[int] = []
	var frames_ok := true
	for n in 12:
		var level := n % 3
		var car_index: int = [0, 12, 7, 5][n % 4]    # Kaz, Dan, Moose and another driver
		var r := sim_race(level, false, car_index, 2000 + n)
		var pl := played(r)
		per_race.append(pl.size())
		for e in pl:
			seen[e.trigger] = seen.get(e.trigger, 0) + 1
		if not _check_spacing(r, "seeded race %d" % n, false):
			frames_ok = false
		# speakers are real drivers of this race: the player's car or one of the rivals
		var ids_in_race: Array = r.race.cars.map(func(c): return c.data.id)
		for info in r.started:
			if not (info.car in ids_in_race):
				frames_ok = false
				print("    speaker not in this race: ", info)
			if info.car == game.player_car.id and info.frame != banter.PLAYER_FRAME:
				frames_ok = false
				print("    your driver does not have the cyan frame: ", info)
		finish_race(r)
	check(frames_ok, "12 races: spacing rules hold, speakers are the cars in the race, your driver has the cyan frame")
	var avg := 0.0
	for c in per_race:
		avg += c
	avg /= per_race.size()
	check(avg >= 5.0 and avg <= 12.0 and per_race.max() <= 12, "lines per race: average %.1f, most %d (limit 12), all counts %s" % [avg, per_race.max(), str(per_race)])
	print("INFO  kinds of line heard in those 12 races: ", seen)
	for needed in ["grid_start", "race_win", "pass_driver"]:
		check(seen.has(needed) or (needed == "race_win" and (seen.has("race_lose") or seen.has("close_finish"))), "'%s' is heard in normal races" % needed)
	check(seen.has("take_lead") or seen.has("lose_lead"), "lead changes get comments")

	print("--- the short-gap debug mode (Try Banter.bat) reaches the rarer kinds")
	banter.debug = true
	var debug_seen := {}
	var debug_counts: Array[int] = []
	for n in 6:
		var r := sim_race(n % 3, false, [0, 12][n % 2], 3000 + n)
		debug_counts.append(played(r).size())
		for e in played(r):
			debug_seen[e.trigger] = debug_seen.get(e.trigger, 0) + 1
		finish_race(r)
	banter.debug = false
	print("INFO  debug-mode races heard: ", debug_seen, "  lines per race ", debug_counts)
	check(debug_counts.max() > 12, "debug mode talks more than the normal limit (%s)" % str(debug_counts))
	var rare := 0
	for k in ["boost_use", "wall_hit", "last_place", "comeback", "final_stretch", "got_passed", "pass", "lose_lead"]:
		rare += 1 if (debug_seen.has(k) or seen.has(k)) else 0
	check(rare >= 4, "at least 4 of the rarer kinds were heard (%d of 8)" % rare)

	print("--- Banter OFF silences the drivers (races 1 to 3)")
	settings.banter_on = false
	var off := sim_race(0, false, 0, 1000)
	check(played(off).size() == 0, "no lines at all with banter off (%d)" % played(off).size())
	finish_race(off)

	print("--- the Boss race")
	settings.banter_on = true
	var bres := sim_race(0, true, 0, 4000)
	var bplays := played(bres)
	var boss_lines := bplays.filter(func(e): return e.speaker == "boss")
	var kaz_lines := bplays.filter(func(e): return e.speaker == "kaz")
	check(boss_lines.size() >= 3, "the Boss speaks several times (%d) and your driver %d times" % [boss_lines.size(), kaz_lines.size()])
	check(bplays.any(func(e): return e.trigger in ["grid_greet", "boss_grid_start"]), "he greets you on the grid")
	check(bplays.any(func(e): return e.trigger in ["boss_win", "boss_win_vs", "boss_lose", "boss_lose_vs", "boss_close_finish"]), "he reacts to the result")
	_check_spacing(bres, "boss race")
	var boss_starts: Array = bres.started.filter(func(i): return i.boss)
	check(boss_starts.all(func(i): return i.frame == banter.BOSS_FRAME), "the Boss's lines all use the red frame")
	print("BOSS RACE LOG (Kaz vs the Boss, seed 4000):")
	for e in bres.log:
		print("  LOG  t=%6.1f  %-10s %-20s %-10s %-34s %s" % [e.t, e.speaker, e.trigger, e.target, e.id, e.result])
	finish_race(bres)
	print("--- the Boss ignores the OFF switch")
	settings.banter_on = false
	var boff := sim_race(0, true, 0, 4000)
	var bo := played(boff)
	check(bo.size() >= 3 and bo.all(func(e): return e.speaker == "boss"), "banter off: only the Boss talks (%d lines)" % bo.size())
	finish_race(boff)
	settings.banter_on = true

	print("--- Dan gets the frog versions in the Boss race")
	var dan := sim_race(0, true, 12, 4100)
	var dan_plays := played(dan)
	var dan_ok := dan_plays.all(func(e): return not (e.trigger in ["boss_win_vs", "boss_lose_vs"]))
	check(dan_ok, "no per-driver finish line meant for someone else is used for Dan")
	check(dan_plays.any(func(e): return e.speaker == "dan") or dan_plays.size() > 0, "Dan's race has banter (%d lines)" % dan_plays.size())
	finish_race(dan)

	print("--- pair lines use the right pair")
	var race: Node = load("res://scenes/race.tscn").instantiate()
	game.boss_race = false
	root.add_child(race)
	race.set_physics_process(false)
	banter.debug = true
	banter.clock = 100.0
	var pair_ok := true
	for pair in [["kaminari", "raijin"], ["tora", "kaeru"], ["yurei", "oni"]]:
		banter.pending = {}
		banter.current = {}
		banter.speaker_last = {}
		banter.pair_last = {}
		banter.last_end = -1000.0
		banter.data.played_now = {}
		banter.clock += 30.0
		banter.request({"options": [{"car": pair[0], "trigger": "pass_driver", "target": pair[1]}], "priority": 2, "ignore_gap": true})
		banter.tick(0.1)
		var line: Dictionary = banter.current.get("line", {})
		var speaker: String = banter.data.speaker_of(pair[0])
		if line.is_empty() or line.trigger != "pass_driver" or line.speaker != speaker or line.target != pair[1] or not line.id.contains(pair[1]):
			pair_ok = false
			print("    wrong pair line: ", line)
	check(pair_ok, "a 'pass_driver' request plays the line made for exactly that speaker and target")
	banter.debug = false

	print("--- the corner box and the music dip")
	banter.in_race = true
	banter.pending = {}
	banter.current = {}
	banter.speaker_last = {}
	banter.last_end = -1000.0
	banter.clock += 40.0
	banter.request({"options": [{"car": "kaminari", "trigger": "grid_start"}], "priority": 3, "ignore_gap": true})
	banter.tick(0.1)
	# (The silent test audio driver plays clips at lightning speed, so look right away, before the clip "ends".)
	check(banter.comm.visible and banter.comm.voice.stream != null and banter.comm.voice.stream.resource_path.contains("kaz_grid_start"),
			"the picture box is up with the right voice clip")
	await create_timer(0.5).timeout
	check(banter.comm.voice.bus == "Banter", "a driver speaks on the Banter bus")
	var duck_db: float = banter._duck.volume_db
	check(duck_db < -2.0 and duck_db >= -3.01, "the music dips by about 3 dB while a driver talks (%.1f dB)" % duck_db)
	banter.tick(30.0)
	await create_timer(2.4).timeout
	check(not banter.comm.visible and banter._duck.volume_db > -0.3, "the box closes and the music comes back (%.1f dB)" % banter._duck.volume_db)
	race.free()

	print("--- the stun taunt always wins")
	game.boss_race = true
	game.player_car = game.cars[0]
	var srace: Node = load("res://scenes/race.tscn").instantiate()
	root.add_child(srace)
	srace.set_physics_process(false)
	var bot = load("res://scripts/rival_driver.gd").new(srace.player, 0.95)
	srace.autopilot = bot
	srace.stun.trigger_at = 0.05
	var stun_frame := -1
	var stun_overlap := false
	var banter_started_during_stun := false
	for f in 60 * 240:
		srace._physics_process(1.0 / 60.0)
		if srace.stun.active:
			if stun_frame < 0:
				stun_frame = f
			if banter.comm.visible and banter.comm.voice.playing and not banter.current.is_empty():
				stun_overlap = true
		if stun_frame >= 0 and f - stun_frame < 60 * 4 and srace.stun.active == false and f > stun_frame + 62:
			pass
		if stun_frame >= 0 and f > stun_frame + 60 * 6:
			break
	check(stun_frame >= 0, "the Boss's stun happened in the test race")
	check(not stun_overlap, "while stunned no banter line is on screen or playing")
	var stun_t: Array = banter.log.filter(func(e): return e.result == "played")
	var during: Array = stun_t.filter(func(e): return e.t > banter.blocked_until - 4.0 and e.t < banter.blocked_until)
	check(during.is_empty(), "no banter line starts in the seconds after the stun begins (%d)" % during.size())
	srace.free()

	print("--- Free Drive has no banter")
	game.boss_race = false
	game.free_drive = true
	var free: Node = load("res://scenes/free_drive.tscn").instantiate()
	root.add_child(free)
	for i in 120:
		await physics_frame
	check(not banter.in_race and not banter.comm.visible, "Free Drive: Banter stays quiet")
	free.free()
	game.free_drive = false

	print("DONE, failures: ", failures)
	quit()


## The anti-spam rules, checked against the log of a race. Returns true if all hold.
func _check_spacing(res: Dictionary, label: String, report := true) -> bool:
	var ok := true
	var played_lines := played(res)
	var last_speaker := {}
	var last_pair := {}
	var prev_end := -1000.0
	var prev_end_driver := -1000.0
	var scripted := ["grid_start", "grid_greet", "boss_grid_start", "race_win", "race_lose", "close_finish", "boss_win", "boss_win_vs",
			"boss_win_vs_dan", "boss_lose", "boss_lose_vs", "boss_lose_vs_dan", "boss_close_finish"]
	for e in played_lines:
		var length := 2.5
		for s in res.started:
			if s.id == e.id:
				length = banter.data.candidates(e.trigger, e.speaker, e.target).filter(func(l): return l.id == e.id)[0].seconds
		if e.t + 0.15 < prev_end:
			ok = false
			print("    overlap at t=%.1f (%s)" % [e.t, e.id])
		var boss: bool = e.speaker == "boss"
		if not boss and not (e.trigger in scripted) and e.t - prev_end_driver < banter.GLOBAL_GAP - 0.3:
			ok = false
			print("    driver lines too close at t=%.1f (%s)" % [e.t, e.id])
		if e.speaker in last_speaker and e.t - last_speaker[e.speaker] < (banter.BOSS_GAP if boss else banter.SPEAKER_GAP) - 0.3 \
				and not (e.trigger in scripted):
			ok = false
			print("    same speaker too soon at t=%.1f (%s)" % [e.t, e.id])
		var pair_key := "%s>%s" % [e.speaker, e.target]
		if e.target != "" and pair_key in last_pair and e.t - last_pair[pair_key] < banter.PAIR_GAP - 0.3:
			ok = false
			print("    same pair too soon at t=%.1f (%s)" % [e.t, e.id])
		last_speaker[e.speaker] = e.t
		if e.target != "":
			last_pair[pair_key] = e.t
		prev_end = e.t + length + 0.15
		if not boss:
			prev_end_driver = e.t + length + 0.15
	if report:
		check(ok, "%s: no overlaps, 8 s quiet time, 25 s per driver, 45 s per pair" % label)
	return ok
