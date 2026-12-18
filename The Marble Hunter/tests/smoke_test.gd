extends SceneTree
## Headless smoke test of the whole match. Run it like this:
##   Godot --headless --fixed-fps 120 --path . -s tests/smoke_test.gd -- still
##   Godot --headless --fixed-fps 120 --path . -s tests/smoke_test.gd -- bot
## "still": the player never moves, so the monster should catch it and the game ends.
## "bot":   the player runs away by itself like the other marbles.
## Exit code 0 = all checks passed.

# No "Game" or "Monster" type names in this file: with -s, Godot compiles the test before the
# "Sound" autoload exists, and naming those classes would compile the game scripts too early.
var game
var State: Dictionary
var mode := "still"
var t := 0.0
var max_time := 240.0
var intact_start := 0
var first_break := -1.0
var seized_times: Array[float] = []
var npc_dead: Dictionary = {}
var states_seen := {}
var over_time := -1.0
var finished := false


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		mode = args[0]
	if args.size() > 1:
		max_time = float(args[1])
	State = load("res://scripts/monster.gd").State
	game = (load("res://scenes/game.tscn") as PackedScene).instantiate()
	game.save_path = "user://marble_hunter_test.cfg"   # keep test scores out of the real best time
	root.add_child(game)


func _process(delta: float) -> bool:
	if finished:
		return true
	if intact_start == 0:
		# First frame: the game has run its _ready() by now, so the world and marbles exist.
		if game.player == null:
			return false
		game.player.autopilot = mode == "bot"
		intact_start = get_nodes_in_group("intact").size()
		print("TEST mode=%s  pieces=%d  marbles=%d" % [mode, intact_start, game.alive_marbles().size()])
	t += delta
	var m = game.monster
	if not states_seen.has(m.state):
		states_seen[m.state] = t
		print("  t=%6.2f  monster state -> %s" % [t, State.keys()[m.state]])
	if first_break < 0.0 and get_nodes_in_group("debris").size() > 0:
		first_break = t
		print("  t=%6.2f  first piece broke" % t)
	for i in game.npcs.size():
		if not game.npcs[i].alive and not npc_dead.has(i):
			npc_dead[i] = t
			print("  t=%6.2f  npc marble %d caught" % [t, i])
	if game.player_dead and over_time < 0.0 and not game.over:
		pass
	if game.over and over_time < 0.0:
		over_time = t
		print("  t=%6.2f  game over screen (survived %.1f s)" % [t, game.elapsed])
	if game.over and t > over_time + 0.5:
		return _finish()
	if t > max_time:
		return _finish()
	return false


func _finish() -> bool:
	finished = true
	var fails: Array[String] = []
	var debris := get_nodes_in_group("debris").size()
	var intact := get_nodes_in_group("intact").size()
	print("RESULT  pieces broken=%d of %d  npcs caught=%d  survived=%.1fs  game over=%s" % [debris, intact_start, npc_dead.size(), game.elapsed, str(game.over)])
	if intact_start < 400:
		fails.append("expected at least 400 breakable pieces")
	if first_break < 0.0:
		fails.append("the monster never broke anything")
	if seized_times.is_empty() and npc_dead.is_empty() and not game.player_dead:
		fails.append("the monster never caught a marble")
	if mode == "still":
		if not game.over:
			fails.append("a standing still player was not caught in time")
		if not states_seen.has(State.CRUSH) or not states_seen.has(State.LAUGH):
			fails.append("never saw the crush and laugh states")
	if fails.is_empty():
		print("ALL CHECKS PASSED")
	else:
		for f in fails:
			print("FAIL: " + f)
	quit(0 if fails.is_empty() else 1)
	return true
