extends SceneTree
## Screenshots of the takeoff cutscenes and the two enemy factions in action (needs a window; run it off-screen).
## Saves to the PICTURES folder.

var pictures_dir := OS.get_environment("PICTURES")


func _initialize() -> void:
	_run.call_deferred()


func shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png("%s/%s.png" % [pictures_dir, name])
	print("INFO  saved ", name)


func jump(ms: Node, to: float) -> void:
	# skip ahead in a mission without spawning everything we skipped
	while ms.ev_i < ms.events.size() and ms.events[ms.ev_i].at < to:
		ms.ev_i += 1
	ms.rail.position.z -= to - ms.dist     # the world moves with it, so scenery and path stay lined up
	ms.dist = to


func _run() -> void:
	await create_timer(0.5).timeout
	var game := root.get_node("Game")
	game.unlocked = 2
	game.set_squad("rhys", ["ines", "pixel", "zuzu"])
	for m in [1, 2]:
		game.mission_id = m
		change_scene_to_file("res://scenes/mission.tscn")
		await create_timer(0.3).timeout
		var ms := current_scene
		ms.god = true
		await create_timer(1.6).timeout
		await shot("m%d_takeoff_a" % m)
		await create_timer(2.6).timeout
		await shot("m%d_takeoff_b" % m)
		await create_timer(2.4).timeout
		await shot("m%d_takeoff_c" % m)
		while ms.in_intro:
			await create_timer(0.2).timeout
		ms.autopilot = true
		var stops := [[420.0, 4.0, "swarm"], [900.0, 4.5, "ground"], [1150.0, 5.0, "turrets"],
			[2650.0 if m == 1 else 2800.0, 6.0, "carrier"], [4050.0 if m == 1 else 3500.0, 5.0, "heavy"],
			[1600.0 if m == 1 else 1700.0, 4.5, "pillars_gate"]]
		for s in stops:
			jump(ms, s[0] - 20.0)
			await create_timer(s[1]).timeout
			await shot("m%d_%s" % [m, s[2]])
		jump(ms, 7290.0 if m == 1 else 7990.0)
		await create_timer(8.0).timeout
		await shot("m%d_boss" % m)
	print("DONE")
	quit()
