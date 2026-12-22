extends SceneTree
## Records the sound of a match so its loudness can be measured (tools/measure_match.py runs this).
## First 10 s: the menu. Then a match: scream, chase. LOUD_START = the time the match begins at, LOUD_SCREAM = 0, 1 or 2.
var n := 0
var t := 0.0
var game
var menu
var jumps := 0.0
func _process(d: float) -> bool:
	n += 1; t += d
	var o = root.get_node("Options")
	if n == 1:
		o.path = "user://test_options.cfg"; o.scream = int(OS.get_environment("LOUD_SCREAM")); o.master = 0.8; o.music = 0.8; o.effects = 0.8; o.quality = 0; o.beta = OS.get_environment("LOUD_MAP") == "beta"; o.pick_rivals(); o.apply(); seed(int(OS.get_environment("LOUD_SEED")))
		menu = load("res://scenes/main_menu.tscn").instantiate(); root.add_child(menu)
	if t > 10.0 and game == null:
		menu.free(); root.get_node("Sound").music(false, 0.1)
		game = load("res://scenes/game.tscn").instantiate(); game.save_path = "user://t.cfg"; root.add_child(game)
		game.elapsed = float(OS.get_environment("LOUD_START"))
	if game != null:
		if game.intro_t <= 0.0 and game.player.alive:
			game.player.autopilot = true
			jumps += d
			if jumps > 3.0: jumps = 0.0; game.player.jump()
		if t > 60.0 or (game.over and game.hud.over_panel != null and t > 55.0):
			print("PLAYED ", root.get_node("Sound").played); print("DONE"); quit(); return true
	return false
