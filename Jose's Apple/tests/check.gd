extends SceneTree
## Quick check that apples fall, land on the grass and grow back:  godot --headless -s tests/check.gd
func _initialize() -> void:
	var main: Node3D = load("res://scenes/%s.tscn" % (OS.get_environment("SCENE") if OS.has_environment("SCENE") else "land")).instantiate()
	root.add_child(main)
	Engine.time_scale = 4.0
	Engine.physics_ticks_per_second = 240
	await create_timer(1.0).timeout
	var total: int = main.apples.size()
	main.shake_tree(20)
	await create_timer(6.0).timeout
	var gone: int = main.apples.filter(func(a: Dictionary) -> bool: return not a.on).size()
	var lost := 0
	var loose := 0
	for c in main.get_children():
		if c is RigidBody3D:
			loose += 1
			if c.position.y < main.ground_height(c.position.x, c.position.z) - 0.1:
				lost += 1
	await create_timer(45.0).timeout
	var back: int = main.apples.filter(func(a: Dictionary) -> bool: return a.on).size()
	print("CHECK apples %d, dropped %d, loose on the ground %d, fell through %d, on the tree later %d" % [total, gone, loose, lost, back])
	print("CHECK ", "PASS" if total > 100 and gone >= 15 and lost == 0 and back > total - 40 else "FAIL")
	quit()
