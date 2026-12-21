extends SceneTree
## Screenshots of the squad select screen, the new HUD and the squad radio (needs a window; run it off-screen).
## Saves to the PICTURES folder.

var pictures_dir := OS.get_environment("PICTURES")


func _initialize() -> void:
	_run.call_deferred()


func shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png("%s/%s.png" % [pictures_dir, name])
	print("INFO  saved ", name)


func jump(ms: Node, to: float) -> void:
	while ms.ev_i < ms.events.size() and ms.events[ms.ev_i].at < to:
		ms.ev_i += 1
	ms.rail.position.z -= to - ms.dist     # the world moves with it, so scenery and path stay lined up
	ms.dist = to


func _run() -> void:
	await create_timer(0.5).timeout
	var game := root.get_node("Game")
	game.unlocked = 2
	game.set_squad("juno", ["ines", "pixel", "ozzo"])
	game.mission_id = 1
	change_scene_to_file("res://scenes/squad_select.tscn")
	await create_timer(1.0).timeout
	var sq := current_scene
	sq.set_active(0)
	sq.pick("rhys")
	await create_timer(0.3).timeout
	sq.pick("zuzu")
	sq.pick("ylva")
	sq.tiles["vexra"].grab_focus()
	await create_timer(2.0).timeout
	await shot("squad_select_1")
	sq.pick("selk")
	sq.tiles["grek"].grab_focus()
	await create_timer(2.5).timeout
	await shot("squad_select_2")
	sq.launch()

	await create_timer(0.5).timeout
	var ms := current_scene
	ms.autopilot = true
	ms.god = true
	await create_timer(2.2).timeout
	await shot("hud_radio_start")
	ms.autopilot = false
	jump(ms, 2380.0)
	await create_timer(4.0).timeout
	await shot("hud_chase")
	ms.shield = ms.max_shield * 0.3
	ms.god = false
	ms._hurt(0.1)
	ms.god = true
	await create_timer(5.5).timeout
	await shot("hud_low_shield")
	jump(ms, 7290.0)
	await create_timer(9.0).timeout
	await shot("hud_boss")
	print("DONE")
	quit()
