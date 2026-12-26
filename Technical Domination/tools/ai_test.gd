extends Node3D
## Test tool: the AI plays against itself without a window, to find bugs and check the balance.
## godot --headless --fixed-fps 30 res://tools/ai_test.tscn -- <seed> <verbose 0/1> <blue side: attack/defend>

func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	seed(int(a[0]))
	var loud := a.size() > 1 and a[1] == "1"
	var b := Battle.new()
	add_child(b)
	var side: String = a[2] if a.size() > 2 else "attack"
	b.setup(side, true, int(a[3]) if a.size() > 3 else 1)
	b.commander.use_habits = false
	b.message.connect(func(t: String, _c: Color) -> void:
		if loud: print("%5.1f  %s" % [b.time, t]))
	b.thought.connect(func(t: String) -> void:
		if loud: print("%5.1f    (red thinks) %s" % [b.time, t]))
	b.round_over.connect(func(won: bool, why: String) -> void:
		print("seed %s  %s  %s  time %.0f  alive %d:%d  stage %s  %s" % [a[0], "BLUE %s wins" % side if won else "RED wins", why, b.time, b.alive(0).size(), b.alive(1).size(), "", " ".join(b.deaths)])
		get_tree().quit())
	if loud:
		print("Blocked: ", "\n  ".join(b.house.blocked_openings()))
	b.begin()
	b.start_action()
