extends SceneTree
## The older looks still start and fly: run with  -- --old-land  or  -- --earth=A|B|C.
func _initialize() -> void:
	_run.call_deferred()
func _run() -> void:
	var game := root.get_node("Game")
	for mi in [1, 2]:
		game.unlocked = 2
		game.set_squad("rhys", ["zuzu", "pixel", "juno"])
		game.mission_id = mi
		change_scene_to_file("res://scenes/mission.tscn")
		await create_timer(0.3).timeout
		var ms: Node = current_scene
		for i in 1500:
			await physics_frame
		print("OLD LOOK mission %d: new_look %s, flown %.0f m, wreck %s" % [mi, ms.new_look, ms.dist, ms.wreck != null])
	quit()
