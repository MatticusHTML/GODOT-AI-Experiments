extends SceneTree
## Where does each launcher land? Run with the launcher's flags after "--", e.g.  -- --victory --dan
## (the same flags Play.bat's variants pass: "Try Final Boss.bat" = --victory, "... as Dan.bat" = --victory --dan, "Try Boost Effects.bat" = --boost-lab)
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func check(ok: bool, what: String) -> void:
	print(("  PASS  " if ok else "  FAIL  ") + what)
	if not ok:
		failures += 1

func script_name() -> String:
	return current_scene.get_script().resource_path.get_file() if current_scene and current_scene.get_script() else "?"

func _run() -> void:
	await create_timer(0.5).timeout
	var args := OS.get_cmdline_user_args()
	var game := root.get_node("Game")
	change_scene_to_file("res://scenes/main_menu.tscn")
	await create_timer(4.0).timeout
	print("INFO  flags: ", args, " | landed on: ", script_name())
	if "--banter" in args:
		check(script_name() == "race.gd", "Try Banter.bat opens a race")
		var banter := root.get_node("Banter")
		check(banter.debug, "with the short-gap banter mode on")
		var want := "kaz"   # Kaz Mori when no --driver= is given
		for arg in args:
			if arg.begins_with("--driver="):
				want = arg.trim_prefix("--driver=")
		check(String(game.player_car.driver).to_lower().begins_with(want), "you are %s" % game.player_car.driver)
		check(game.boss_race == ("--boss" in args), "boss race: %s" % str(game.boss_race))
		await create_timer(3.0).timeout
		check(banter.in_race and banter.lines_this_race >= 1, "and the grid banter has started (%d line(s) so far)" % banter.lines_this_race)
	elif "--boost-lab" in args:
		check(script_name() == "free_drive.gd" and game.boost_lab, "opens Free Drive with the boost effect switcher")
	elif "--victory" in args:
		check(script_name() == "win_screen.gd", "opens the victory screen")
		var found := false
		for b in current_scene.find_children("*", "Button", true, false):
			found = found or (b.text == "FINAL CHALLENGER!" and b.visible)
		check(found, "with the FINAL CHALLENGER! button showing")
		check(("--dan" in args) == (game.player_car.id == "kaeru"), "the player's driver is %s" % game.player_car.driver)
		# press the button and start the boss race, then let a bot drive it for a few seconds
		for b in current_scene.find_children("*", "Button", true, false):
			if b.text == "FINAL CHALLENGER!":
				b.pressed.emit()
		await create_timer(6.0).timeout
		print("INFO  after the button: ", script_name())
	else:
		check(script_name() == "main_menu.gd", "plain launch: the main menu")
	print("DONE, failures: ", failures)
	quit()
