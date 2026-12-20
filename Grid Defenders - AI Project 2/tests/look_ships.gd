extends SceneTree
## Close-up pictures of Redline, Byte and Static in the real game, for comparing looks (before / after a change).
## Needs a window (run it off-screen). Saves to the PICTURES folder with the PREFIX environment variable in front.

var pictures_dir := OS.get_environment("PICTURES")
var prefix := OS.get_environment("PREFIX")


func _initialize() -> void:
	_run.call_deferred()


func shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png("%s/%s%s.png" % [pictures_dir, prefix, name])
	print("INFO  saved ", prefix, name)


## Freeze the game and put the camera at `offset` from a ship (in rail space), looking at it.
func close_up(ms: Node, ship: Node3D, offset: Vector3, name: String) -> void:
	paused = true
	ms.hud.visible = false
	ms.comm.visible = false
	var target := ship.global_position
	ms.cam.global_position = target + offset
	ms.cam.look_at(target, Vector3.UP)
	ms.cam.fov = 40.0
	await create_timer(0.3).timeout
	await shot(name)
	ms.cam.fov = 70.0
	ms.hud.visible = true
	ms.comm.visible = true
	paused = false


func _run() -> void:
	await create_timer(0.4).timeout
	var game := root.get_node("Game")
	game.unlocked = 2
	game.set_squad("rhys", ["pixel", "tomas", "ines"])
	for m in [2, 1]:
		game.mission_id = m
		change_scene_to_file("res://scenes/mission.tscn")
		await create_timer(0.3).timeout
		var ms := current_scene
		ms.god = true
		ms.intro.skip()
		await create_timer(1.0).timeout
		ms.autopilot = true
		await create_timer(5.0).timeout
		if m == 2:
			await close_up(ms, ms.player_ship, Vector3(5.5, 2.2, -6.5), "redline")
			await close_up(ms, ms.wingmen[0].node, Vector3(-3.5, 1.4, -5.0), "byte")
			await close_up(ms, ms.wingmen[1].node, Vector3(4.5, 2.5, -5.5), "static")
			await close_up(ms, ms.player_ship, Vector3(-4.0, 3.5, 6.0), "redline_back")
		await create_timer(3.0).timeout
		await shot("m%d_flight" % m)
	print("DONE")
	quit()
