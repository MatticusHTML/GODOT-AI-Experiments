extends SceneTree
## Pictures of Byte's face screen on the roster, squad select and radio, and Zuzu's roster card. Needs a window.
func _initialize() -> void:
	_run.call_deferred()


func shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OS.get_environment("PICTURES") + "/" + name + ".png")


func _run() -> void:
	await create_timer(0.5).timeout
	var game := root.get_node("Game")
	game.unlocked = 2
	game.set_squad("zuzu", ["pixel", "rhys", "typo"])
	change_scene_to_file("res://scenes/roster.tscn")
	await create_timer(1.0).timeout
	for id in ["pixel", "zuzu"]:
		current_scene._select(id)
		await create_timer(1.0).timeout
		await shot("by_roster_" + id)
	change_scene_to_file("res://scenes/squad_select.tscn")
	await create_timer(1.5).timeout
	await shot("by_squad")
	game.mission_id = 1
	change_scene_to_file("res://scenes/mission.tscn")
	await create_timer(0.3).timeout
	var ms := current_scene
	ms.autopilot = true
	ms.god = true
	ms.banter_t = 0.0
	var n := 0
	var got := 0
	while got < 3 and n < 6000:
		await process_frame
		n += 1
		if ms.comm.current.has("talk") and ms.comm.talk_t > 1.6 and ms.comm.current.talk == got:
			await shot("by_radio_%d" % got)
			got += 1
	quit()
