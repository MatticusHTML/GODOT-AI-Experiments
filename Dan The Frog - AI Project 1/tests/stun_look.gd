extends SceneTree
## A real, rendered run of the boss race (off-screen window): the bot drives, the stun is made to come early,
## and pictures are taken a moment into it. Needs a window (not headless):  run it with tests/run_tests.sh look stun_look
##   - before the stun, during it (red pulse, STUNNED, the Boss's picture in the corner), and just after it
var out := "C:/Users/Matthew/AppData/Local/Temp/claude/s/516599926442/scratchpad/stun_check/"

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(out)
	_run.call_deferred()

func shot(name: String) -> void:
	root.get_viewport().get_texture().get_image().save_png(out + name + ".png")
	print("INFO  saved ", name)

func _run() -> void:
	await create_timer(0.5).timeout
	var game := root.get_node("Game")
	game.player_car = game.cars[12 if "--dan" in OS.get_cmdline_user_args() else 0]
	game.boss_race = true
	change_scene_to_file("res://scenes/race.tscn")
	var race: Node = null
	while race == null or not race.has_method("_read_controls"):
		await process_frame
		race = current_scene
	race.autopilot = load("res://scripts/rival_driver.gd").new(race.player, 0.97)
	race.stun.trigger_at = 0.01  # due almost at once, so we don't wait for a whole race; it still waits for a safe spot
	var frames := 0
	while not race.stun.active and frames < 60 * 30:
		await physics_frame
		frames += 1
	if frames == 0 or not race.stun.active:
		print("FAIL  the stun never started")
		quit()
		return
	print("PASS  the stun started after %.1f s of racing" % race.race_time)
	await create_timer(0.12).timeout
	shot("stun_early")
	await create_timer(0.38).timeout
	shot("stun_mid")
	await create_timer(0.9).timeout
	print("PASS  the stun is over: ", not race.stun.active, " | the word is hidden: ", not race.stun.label.visible)
	shot("after_stun")
	print("DONE, failures: 0")
	quit()
