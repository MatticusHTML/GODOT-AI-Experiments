extends SceneTree
## Rendered screenshots (needs a window; run it off-screen). Saves to the PICTURES folder.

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
	ms.dist = to


func _run() -> void:
	await create_timer(0.5).timeout
	var game := root.get_node("Game")
	game.unlocked = 2
	var names := ["1_command_deck", "2_arcade_blast", "3_hangar_bay", "4_deep_space"]
	change_scene_to_file("res://scenes/main_menu.tscn")
	await create_timer(0.6).timeout
	for i in 4:
		current_scene._show_style(i)
		await create_timer(1.6).timeout
		await shot("menu_" + names[i])
	current_scene._show_style(0)
	change_scene_to_file("res://scenes/roster.tscn")
	await create_timer(1.0).timeout
	await shot("roster")
	change_scene_to_file("res://scenes/briefing.tscn")
	await create_timer(1.0).timeout
	await shot("briefing")

	for m in [1, 2]:
		game.mission_id = m
		change_scene_to_file("res://scenes/mission.tscn")
		await create_timer(0.5).timeout
		var ms := current_scene
		ms.autopilot = true
		ms.god = true
		await create_timer(5.0).timeout
		await shot("mission%d_start" % m)
		jump(ms, 1350.0 if m == 1 else 880.0)
		await create_timer(7.0).timeout
		await shot("mission%d_action" % m)
		jump(ms, 2380.0 if m == 1 else 1690.0)
		await create_timer(4.0).timeout
		await shot("mission%d_chase" % m)
		jump(ms, 7290.0 if m == 1 else 7990.0)
		await create_timer(9.0).timeout
		await shot("mission%d_boss" % m)

	game.mission_id = 0
	change_scene_to_file("res://scenes/free_fly.tscn")
	await create_timer(0.5).timeout
	current_scene.autopilot = true
	await create_timer(8.0).timeout
	await shot("free_fly")
	print("DONE")
	quit()
