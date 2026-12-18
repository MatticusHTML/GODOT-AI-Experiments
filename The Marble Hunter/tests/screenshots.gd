extends SceneTree
## Takes a handful of screenshots of the real game (needs a window, not headless):
##   Godot --fixed-fps 60 --path . -s tests/screenshots.gd
## Pictures are saved into user://shots (the path is printed at the end).

# Untyped on purpose: see the note at the top of smoke_test.gd.
var game
var State: Dictionary
var t := 0.0
var step := 0
var wait := 0.0
var out_dir := ""
var states_shot := {}


func _initialize() -> void:
	State = load("res://scripts/monster.gd").State
	game = (load("res://scenes/game.tscn") as PackedScene).instantiate()
	game.save_path = "user://marble_hunter_test.cfg"   # keep test scores out of the real best time
	root.add_child(game)
	out_dir = ProjectSettings.globalize_path("user://shots")
	DirAccess.make_dir_recursive_absolute(out_dir)


func _shot(label: String) -> void:
	var img := root.get_texture().get_image()
	var path := "%s/%s.png" % [out_dir, label]
	img.save_png(path)
	print("saved ", path)


func _process(delta: float) -> bool:
	if game.player == null:
		return false   # wait until the game has run its _ready()
	t += delta
	var m = game.monster
	match step:
		0:
			if t > 1.0:
				_shot("01_start_player_view")
				step = 1
		1:
			# Put the monster in the middle of a row of houses, walking through them.
			m.position = Vector3(30.0, 0.0, -22.0)
			m.heading = deg_to_rad(180.0)
			m.rotation.y = m.heading
			m._set_state(State.HUNT)
			game.player.global_position = Vector3(32.0, 0.6, 8.0)
			game.player.linear_velocity = Vector3.ZERO
			game.cam.yaw = 0.0
			wait = t + 2.5
			step = 2
		2:
			if t > wait:
				_shot("02_monster_smashing_houses")
				wait = t + 1.5
				step = 3
		3:
			if t > wait:
				_shot("03_monster_closer")
				# Now put it right behind the standing player so it grabs.
				m.position = game.player.global_position + Vector3(0.0, 0.0, -12.0)
				m.heading = 0.0
				m.rotation.y = 0.0
				m._set_state(State.HUNT)
				step = 4
		4:
			var key: int = m.state
			if key in [State.WINDUP, State.LIFT, State.CRUSH, State.LAUGH] and not states_shot.has(key) and (key != State.LAUGH or m.state_t > 1.2):
				states_shot[key] = true
				_shot("04_state_%s" % State.keys()[key].to_lower())
			if states_shot.size() >= 4 or t > 40.0:
				if game.over or t > 40.0:
					_shot("05_end")
					print("DONE")
					quit(0)
					return true
	return false
