extends SceneTree
## Plays a whole match without a window and checks it. Run it like this:
##   Godot --headless --fixed-fps 60 --path . -s tests/smoke_test.gd -- still
##   Godot --headless --fixed-fps 60 --path . -s tests/smoke_test.gd -- bot beta 7
## still = the player never moves, so a baby has to catch it.   bot = the player runs away by itself, like the other marbles.
## long  = nobody can be caught: checks that babies two and three arrive at 1:00 and 2:00, and that every attack is used.
## Second word: town (the main map) or beta. Third: a number for the dice. Exit code 0 = all checks passed.

# No game class names in this file: with -s, Godot compiles the test before the autoloads exist.
var game
var opt
var mode := "still"
var frames := 0
var arrive := []
var caught := []
var over_at := -1.0
var grounded_bad := 0
var worst := 0.0
var t0 := 0
var max_debris := 0
var dazes := 0
var fails: Array[String] = []


func _process(_delta: float) -> bool:
	frames += 1
	if frames == 1:
		var a := OS.get_cmdline_user_args()
		mode = a[0] if a.size() > 0 else "still"
		seed(int(a[2]) if a.size() > 2 else 1)
		opt = root.get_node("Options")
		opt.path = "user://test_options.cfg"          # keep test settings and scores away from the real ones
		opt.beta = a.size() > 1 and a[1] == "beta"
		opt.marble = randi() % 8
		opt.pick_rivals()
		game = load("res://scenes/game.tscn").instantiate()
		game.save_path = "user://test.cfg"
		root.add_child(game)
		t0 = Time.get_ticks_msec()
		return false
	if frames == 2:
		if game.alive_marbles().size() != 4: fails.append("there should be 4 marbles")
		var kinds := {}
		for m in game.alive_marbles(): kinds[m.kind] = 1
		if kinds.size() != 4: fails.append("the marbles should all be different")
	if game.intro_t <= 0.0 and mode != "still":
		game.player.autopilot = true
	if mode == "long":
		for m in game.alive_marbles():
			m.safe = maxf(m.safe, 0.0)
		for b in game.babies:
			if b.state == 4 and b.state_t > 0.2: b.set_state(8)       # grab misses
			if b.state == 14 and b.state_t > 0.68: b.set_state(8)
	while arrive.size() < game.babies.size():
		arrive.append(snappedf(game.elapsed, 0.1))
	for m in game.alive_marbles():
		if m.dazed > 1.13: dazes += 1
		var p: Vector3 = m.global_position
		var low: float = p.y - game.ground_at(p.x, p.z)
		worst = minf(worst, low)
		if maxf(absf(p.x), absf(p.z)) > game.arena + 3.0: grounded_bad += 1
	for m in game.npcs:
		if not m.alive and not caught.any(func(q): return q[0] == m):
			caught.append([m, snappedf(game.elapsed, 0.1)])
	max_debris = maxi(max_debris, game._debris.size())
	if game.over and over_at < 0.0: over_at = game.elapsed
	if (game.over and game.hud.over_panel != null) or game.elapsed > (150.0 if mode == "long" else 400.0) or frames > 60 * 420:
		return _finish()
	return false


func _finish() -> bool:
	var attacks := {}
	for b in game.babies:
		for k in b.log_attacks: attacks[k] = attacks.get(k, 0) + b.log_attacks[k]
	if mode == "still" and over_at < 0.0: fails.append("a marble that never moves should be caught")
	if arrive.size() > 1 and absf(arrive[1] - 60.0) > 0.3: fails.append("baby two should come at 1:00")
	if arrive.size() > 2 and absf(arrive[2] - 120.0) > 0.3: fails.append("baby three should come at 2:00")
	if mode == "long":
		if arrive.size() != 3: fails.append("three babies should be awake after 2:30")
		for k in ["grab", "pound", "sweep", "leap", "throw", "crawl"]:
			if not attacks.has(k): fails.append("attack never used: " + k)
	if game.babies.size() > 3: fails.append("never more than three babies")
	var who := {}
	for b in game.babies: who[b.who] = 1
	if who.size() != game.babies.size(): fails.append("every baby should be a different one")
	if worst < -0.6: fails.append("a marble sank into the ground (%.2f)" % worst)
	if grounded_bad > 0: fails.append("a marble left the map")
	if game.broken < 10: fails.append("almost nothing broke")
	print("RESULT %s %s survived %.1f  babies at %s  rivals eaten at %s  attacks %s  dazes %d  broken %d  debris max %d  lowest %.2f  %.0f s real" % [mode, "beta" if opt.beta else "town", game.elapsed, arrive, caught.map(func(q): return q[1]), attacks, dazes, game.broken, max_debris, worst, (Time.get_ticks_msec() - t0) / 1000.0])
	for f in fails: print("  FAIL: ", f)
	print("ALL CHECKS PASSED" if fails.is_empty() else "%d CHECKS FAILED" % fails.size())
	quit(0 if fails.is_empty() else 1)
	return true
