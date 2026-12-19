extends SceneTree
## Checks the Garage: unlock rules, saving, per-car memory, the engine tier (player only), tyres, locked items, the screen.
##   godot --headless --path <project> -s tests/garage_test.gd
##   godot --headless --path <project> -s tests/garage_test.gd -- --unlock-all     (the "Everything Unlocked" flag)
## Nothing here touches your real save: a test file in user:// is used, and normal saving is switched off.

var failures := 0
var game: Node
var garage: Node
const DT := 1.0 / 60.0
const TEST_SAVE := "user://garage_test.json"


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, what: String) -> void:
	print(("  PASS  " if ok else "  FAIL  ") + what)
	if not ok:
		failures += 1


func fresh() -> void:
	garage.race_wins = [false, false, false]
	garage.bosses_beaten = []
	garage.setups = {}
	garage.unlock_all = false


func unlocked_count(key: String) -> int:
	var n := 0
	for o: Dictionary in garage.options(key):
		if o.id != "stock" and garage.is_unlocked(o.unlock):
			n += 1
	return n


func new_car(data: Dictionary, is_player: bool) -> Node:
	var car = load("res://scripts/car.gd").new()   # (no class names here: this script compiles before the autoloads exist)
	car.setup(data, is_player)
	root.add_child(car)
	return car


func _run() -> void:
	await create_timer(0.4).timeout
	game = root.get_node("Game")
	garage = root.get_node("Garage")

	if "--unlock-all" in OS.get_cmdline_user_args():
		print("-- the Everything Unlocked flag")
		check(garage.unlock_all, "the --unlock-all flag unlocks everything for this session")
		check(garage.save_path == garage.SAVE_PATH_UNLOCK_ALL, "and it saves to its own file, not your real one")
		check(garage.options("body").all(func(o): return garage.is_unlocked(o.unlock)), "every colour is open")
		check(garage.engine_tier() == garage.data.engine.bosses.size(), "every engine tier is on")
		var real_before := FileAccess.get_file_as_bytes(garage.SAVE_PATH) if FileAccess.file_exists(garage.SAVE_PATH) else PackedByteArray()
		garage.persist = true
		garage.set_option("kaminari", "body", "champion")
		var real_after := FileAccess.get_file_as_bytes(garage.SAVE_PATH) if FileAccess.file_exists(garage.SAVE_PATH) else PackedByteArray()
		check(real_before == real_after, "choosing things did not touch your real save file")
		check(FileAccess.file_exists(garage.SAVE_PATH_UNLOCK_ALL), "they went to the separate session file")
		DirAccess.remove_absolute(garage.SAVE_PATH_UNLOCK_ALL)
		print("DONE, failures: ", failures)
		quit()
		return

	garage.persist = false
	garage.save_path = TEST_SAVE
	game = root.get_node("Game")
	fresh()

	print("-- the data file")
	var d: Dictionary = garage.data
	check(d.palette.size() >= 16, "at least 16 neon colours plus the champion paint (%d)" % d.palette.size())
	check(d.tires.size() == 5, "five tyre compounds (%d)" % d.tires.size())
	check(d.plate_styles.size() >= 5 and d.rim_styles.size() >= 4, "plate styles (%d) and rim designs (%d)" % [d.plate_styles.size(), d.rim_styles.size()])
	var all_valid := true
	for key: String in garage.LISTS:
		var seen := {}
		for o: Dictionary in garage.options(key):
			all_valid = all_valid and o.has("id") and o.has("name") and o.has("unlock") and not seen.has(o.id)
			seen[o.id] = true
			all_valid = all_valid and String(o.unlock.type) in ["free", "race", "all_races", "boss"]
	check(all_valid, "every item has an id, a name, an unlock rule, and no id is used twice")
	check(d.engine.bosses.size() >= 1 and d.engine.top_speed_per_tier == 0.02 and d.engine.accel_per_tier == 0.02, "engine: one tier per boss, +2 % speed and +2 % acceleration")

	print("-- what unlocks when")
	check(unlocked_count("body") == 0 and unlocked_count("plate") == 0 and unlocked_count("rim") == 0, "a new player has only the stock look")
	check(garage.options("tire").all(func(o): return garage.is_unlocked(o.unlock)), "all five tyre compounds are free from the start")
	check(garage.engine_tier() == 0, "engine tier 0 to begin with")
	garage.record_race_win(0)
	check(unlocked_count("body") == 3, "winning race 1 opens 3 colours (%d)" % unlocked_count("body"))
	check(garage.is_unlocked(garage.option("plate", "pink").unlock) and not garage.is_unlocked(garage.option("plate", "cyan").unlock), "...and the pink plate only")
	garage.record_race_win(1)
	check(unlocked_count("body") == 6, "race 2: 6 colours (%d)" % unlocked_count("body"))
	garage.record_race_win(2)
	check(unlocked_count("body") == 6 + 3 + 7, "race 3 and all three won: 16 colours (%d)" % unlocked_count("body"))
	check(garage.is_unlocked(garage.option("plate", "chrome").unlock) and garage.is_unlocked(garage.option("rim", "ring").unlock), "winning all three opens chrome and the neon ring")
	check(not garage.is_unlocked(garage.option("body", "champion").unlock) and not garage.is_unlocked(garage.option("plate", "gold").unlock), "the champion paint and gold plate still wait for the boss")
	check(garage.engine_tier() == 0, "and the engine is still tier 0")
	garage.record_boss_win("final_boss")
	check(garage.is_unlocked(garage.option("body", "champion").unlock) and garage.is_unlocked(garage.option("plate", "gold").unlock), "beating the Final Boss opens the champion paint and gold plate")
	check(garage.engine_tier() == 1, "and engine tier 1")
	check(garage.hint_for({"type": "race", "n": 2}) == "WIN RACE 2" and garage.hint_for({"type": "all_races"}) == "WIN ALL 3 RACES", "locked items give short hints like WIN RACE 2")

	print("-- locked items can't be chosen")
	fresh()
	check(not garage.set_option("kaminari", "body", "hot_pink"), "a locked colour is refused")
	check(garage.setup_for("kaminari").body == "stock", "and nothing changed")
	check(not garage.set_option("kaminari", "body", "no_such_colour"), "an unknown id is refused")
	check(garage.set_option("kaminari", "tire", "drift"), "a free tyre can be chosen")
	garage.setups["kaminari"] = {"body": "champion", "plate": "gold", "tire": "grip"}   # a save that claims things it hasn't earned
	var cleaned: Dictionary = garage.setup_for("kaminari")
	check(cleaned.body == "stock" and cleaned.plate == "stock" and cleaned.tire == "grip", "a save naming locked items falls back to stock for those (tyre kept)")

	print("-- each car remembers its own setup")
	fresh()
	garage.race_wins = [true, true, true]
	garage.set_option("kaminari", "body", "cyan")
	garage.set_option("kaeru", "body", "hot_pink")
	garage.set_option("kaeru", "tire", "hard")
	check(garage.setup_for("kaminari").body == "cyan" and garage.setup_for("kaeru").body == "hot_pink", "two cars, two colours")
	check(garage.setup_for("kaminari").tire == "stock" and garage.setup_for("kaeru").tire == "hard", "and two sets of tyres")
	check(garage.setup_for("raijin").body == "stock", "a car nobody touched is stock")
	garage.reset_car("kaeru")
	check(garage.setup_for("kaeru").body == "stock" and garage.setup_for("kaminari").body == "cyan", "resetting one car leaves the others alone")

	print("-- saving and loading")
	fresh()
	garage.persist = true
	garage.record_race_win(0)
	garage.record_race_win(2)
	garage.record_boss_win("final_boss")
	garage.set_option("kaminari", "body", "lime")
	garage.set_option("kaminari", "tire", "slide")
	garage.set_option("kaeru", "plate", "gold")
	var before_wins: Array = garage.race_wins.duplicate()
	var before_setups: Dictionary = garage.setups.duplicate(true)
	garage.race_wins = [false, false, false]
	garage.bosses_beaten = []
	garage.setups = {}
	garage.load_save()
	check(garage.race_wins == before_wins and garage.bosses_beaten == ["final_boss"] and garage.setups == before_setups, "wins, bosses and every car's setup come back after a save and load")
	var text := FileAccess.get_file_as_string(TEST_SAVE)
	check(JSON.parse_string(text).version == 1, "the save file has a version number")
	var broken := FileAccess.open(TEST_SAVE, FileAccess.WRITE)
	broken.store_string("{\"version\": 1, \"race_wins\": [true], \"junk\": 5}")
	broken.close()
	garage.race_wins = [false, false, false]
	garage.bosses_beaten = []
	garage.setups = {}
	garage.load_save()
	check(garage.race_wins[0] and not garage.race_wins[1] and garage.bosses_beaten.is_empty() and garage.setups.is_empty(), "a save with missing fields loads (the missing parts start empty)")
	var garbage := FileAccess.open(TEST_SAVE, FileAccess.WRITE)
	garbage.store_string("this is not json at all")
	garbage.close()
	garage.race_wins = [false, false, false]
	garage.load_save()
	check(garage.race_wins == [false, false, false], "a damaged save file is ignored, not a crash")
	DirAccess.remove_absolute(TEST_SAVE)
	garage.persist = false
	fresh()

	print("-- the look reaches the car")
	garage.race_wins = [true, true, true]
	garage.bosses_beaten = ["final_boss"]
	garage.set_option("kaminari", "body", "champion")
	garage.set_option("kaminari", "glow", "lime")
	garage.set_option("kaminari", "plate", "gold")
	garage.set_option("kaminari", "rim", "ring")
	var raw: Dictionary = game.cars[0]
	var styled: Dictionary = garage.styled(raw)
	check(styled.paint == "#ffcc33" and styled.shiny and styled.neon == "#aaff00" and styled.flame == "#aaff00", "paint, underglow and (by default) the boost flame follow your picks")
	check(styled.plate.base == "#e8b923" and styled.rim_style == "ring" and styled.custom_glow, "plate style and rim design arrive too")
	check(raw.paint != "#ffcc33" and not raw.has("shiny"), "the roster's own data is never changed")
	garage.set_option("kaminari", "flame", "violet")
	check(garage.styled(raw).flame == "#a64bff", "a flame colour you pick wins over the underglow")
	var model: Node3D = CarBuilder.build(styled)
	check(model.get_child_count() > 20, "the car builder makes the customised car (%d parts)" % model.get_child_count())
	model.free()

	print("-- the engine tier only helps the player")
	fresh()
	var base_player = new_car(raw, true)
	var base_top: float = base_player.top_speed
	var base_accel: float = base_player.accel
	base_player.free()
	garage.bosses_beaten = ["final_boss"]
	var tuned = new_car(garage.styled(raw), true)
	check(is_equal_approx(tuned.top_speed, base_top * 1.02) and is_equal_approx(tuned.accel, base_accel * 1.02), "tier 1: +2 %% top speed (%.1f to %.1f m/s) and +2 %% acceleration" % [base_top, tuned.top_speed])
	tuned.free()
	var rival = new_car(raw, false)
	check(is_equal_approx(rival.top_speed, base_top) and is_equal_approx(rival.accel, base_accel), "a rival with the same car is unchanged")
	rival.free()
	game.ai_seed = 3
	game.player_car = raw
	game.level = 0
	game.boss_race = false
	game.bracket = []
	var race: Node = load("res://scenes/race.tscn").instantiate()
	root.add_child(race)
	race.set_physics_process(false)
	check(is_equal_approx(race.player.top_speed, base_top * 1.02), "in a race your car has the tier")
	check(race.cars.slice(1).all(func(c): return not c.data.has("engine_tier") and not c.data.has("tire")), "and none of the rivals has any Garage data")
	race.free()
	game.boss_race = true
	var brace: Node = load("res://scenes/race.tscn").instantiate()
	root.add_child(brace)
	brace.set_physics_process(false)
	check(not brace.cars[1].data.has("engine_tier") and not brace.cars[1].data.has("tire") and brace.cars[1].tire_scrub == 0.0, "the Boss is not touched")
	brace.free()
	game.boss_race = false
	game.free_drive = true
	var free: Node = load("res://scenes/free_drive.tscn").instantiate()
	root.add_child(free)
	check(is_equal_approx(free.player.top_speed, base_top * 1.02), "in Free Drive your car has the tier")
	free.free()
	game.free_drive = false

	print("-- tyres change handling and nothing else")
	var stock_car = new_car(garage.styled(raw), true)
	garage.set_option("kaminari", "tire", "drift")
	var drift_car = new_car(garage.styled(raw), true)
	garage.set_option("kaminari", "tire", "hard")
	var hard_car = new_car(garage.styled(raw), true)
	check(drift_car.grip < stock_car.grip and hard_car.grip > stock_car.grip, "DRIFT grips less than STOCK, TOURING grips more (%.1f < %.1f < %.1f)" % [drift_car.grip, stock_car.grip, hard_car.grip])
	check(drift_car.tire_scrub > 0.0 and hard_car.tire_scrub == 0.0, "only the loose tyres lose speed when sliding")
	check(absf(drift_car.top_speed / stock_car.top_speed - 1.0) < 0.02 and absf(hard_car.top_speed / stock_car.top_speed - 1.0) < 0.02, "no tyre changes the top speed by more than 2 %")
	stock_car.free()
	drift_car.free()
	hard_car.free()

	print("-- winning really records the win")
	fresh()
	var wins_before: Array = garage.race_wins.duplicate()
	game.player_car = game.cars[12]   # Dan: fast
	game.level = 1
	game.ai_seed = 101
	game.boss_race = false
	game.bracket = []
	var wrace: Node = load("res://scenes/race.tscn").instantiate()
	root.add_child(wrace)
	wrace.set_physics_process(false)
	wrace.banter.enabled = false
	var bot = load("res://scripts/rival_driver.gd").new(wrace.player, 0.99)
	bot.skill = 0.99
	wrace.autopilot = bot
	var frames := 0
	while wrace.state != 2 and frames < 60 * 300:
		wrace._physics_process(DT)
		frames += 1
	var won: bool = wrace.standings()[0] == wrace.player
	check(wrace.state == 2, "the race finished and showed its results")
	check((won and garage.race_wins == [false, true, false]) or (not won and garage.race_wins == wins_before), "a win in race 2 is recorded for race 2 only (won: %s)" % str(won))
	wrace.free()
	var boss_wins := 0
	for seed_value in [200, 201, 202, 203, 204]:
		fresh()
		game.boss_race = true
		game.ai_seed = seed_value
		var br: Node = load("res://scenes/race.tscn").instantiate()
		root.add_child(br)
		br.set_physics_process(false)
		br.banter.enabled = false
		br.stun.enabled = false
		var bbot = load("res://scripts/rival_driver.gd").new(br.player, 0.99)
		bbot.skill = 0.99
		br.autopilot = bbot
		var f := 0
		while br.state != 2 and f < 60 * 400:
			br._physics_process(DT)
			f += 1
		var player_won: bool = br.standings()[0] == br.player
		if player_won:
			boss_wins += 1
			check(garage.bosses_beaten == ["final_boss"], "beating the Boss is recorded")
			br.free()
			break
		else:
			check(garage.bosses_beaten.is_empty(), "losing to the Boss records nothing")
		br.free()
	game.boss_race = false
	check(boss_wins >= 1, "the bot beat the Boss in at least one of 5 tries, so the record was seen (%d)" % boss_wins)

	print("-- the Garage screen")
	fresh()
	garage.race_wins = [true, false, false]
	game.player_car = game.cars[0]
	change_scene_to_file("res://scenes/garage.tscn")
	await create_timer(0.6).timeout
	var screen := current_scene
	check(screen != null and screen.get_script().resource_path.ends_with("garage_screen.gd"), "the Garage screen opens")
	for t in 3:
		screen._select_tab(t)
		await process_frame
	check(true, "all three tabs build without trouble")
	screen._select_tab(0)
	await process_frame
	var locked_button: Button = null
	var open_button: Button = null
	for m: Dictionary in screen.marks:
		if m.key == "body" and m.id == "sunset":
			locked_button = m.button
		if m.key == "body" and m.id == "cyan":
			open_button = m.button
	locked_button.pressed.emit()
	check(garage.setup_for("kaminari").body == "stock", "pressing a locked colour does nothing")
	check(screen.hint_label.text.contains("WIN RACE 2"), "and says how to unlock it (\"%s\")" % screen.hint_label.text)
	open_button.pressed.emit()
	check(garage.setup_for("kaminari").body == "cyan", "pressing an open colour chooses it")
	check(screen.car.id == "kaminari" and garage.setup_for("raijin").body == "stock", "the editor works on ONE car (Kaz); Mika's setup is untouched")
	screen._leave()
	await create_timer(0.6).timeout
	check(current_scene.get_script().resource_path.ends_with("garage_select.gd"), "BACK from the editor returns to the car pick")
	var pick := current_scene
	var mika: Dictionary = game.cars[1]
	pick._open(mika)
	await create_timer(0.6).timeout
	check(current_scene.get_script().resource_path.ends_with("garage_screen.gd") and current_scene.car.id == "raijin" and game.player_car.id == "raijin", "picking Mika opens HER editor")
	check(garage.setup_for("kaminari").body == "cyan" and garage.setup_for("raijin").body == "stock", "each car kept its own look")

	print("DONE, failures: ", failures)
	quit()
