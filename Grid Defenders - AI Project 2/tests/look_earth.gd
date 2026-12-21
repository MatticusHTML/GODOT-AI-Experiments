extends SceneTree
## Screenshots of Earth's scenery along Mission 1 (needs a window; run it off-screen). Saves to the PICTURES folder.
## Also prints how much the scenery costs to draw.

var pictures_dir := OS.get_environment("PICTURES")


func _initialize() -> void:
	_run.call_deferred()


func shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png("%s/%s.png" % [pictures_dir, name])
	print("INFO  saved %s  draw calls %d  triangles %d  fps %d" % [name,
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME), Engine.get_frames_per_second()])


func jump(ms: Node, to: float) -> void:
	while ms.ev_i < ms.events.size() and ms.events[ms.ev_i].at < to:
		ms.ev_i += 1
	ms.rail.position.z -= to - ms.dist     # the world moves with it, so scenery and path stay lined up
	ms.dist = to


func _run() -> void:
	await create_timer(0.4).timeout
	var game := root.get_node("Game")
	game.unlocked = 2
	game.set_squad("juno", ["ines", "pixel", "ylva"])
	game.mission_id = 1
	change_scene_to_file("res://scenes/mission.tscn")
	await create_timer(0.3).timeout
	var ms := current_scene
	ms.god = true
	await create_timer(1.5).timeout
	await shot("earth_takeoff_a")
	await create_timer(3.0).timeout
	await shot("earth_takeoff_b")
	while ms.in_intro:
		await create_timer(0.2).timeout
	ms.autopilot = true
	await create_timer(3.0).timeout
	await shot("earth_start")
	# find a stretch of countryside, a town and a city by asking the scenery
	var spots := {"country": -1.0, "town": -1.0, "city": -1.0}
	var d := 400.0
	while d < 7000.0:
		var t: float = ms.scenery.town_at(-d - 250.0)
		if t < 0.1 and spots.country < 0:
			spots.country = d
		elif t > 0.45 and t < 0.7 and spots.town < 0:
			spots.town = d
		elif t > 0.85 and spots.city < 0:
			spots.city = d
		d += 60.0
	print("INFO  spots ", spots)
	for k in spots:
		if spots[k] < 0:
			continue
		jump(ms, spots[k])
		await create_timer(5.0).timeout
		await shot("earth_" + k)
		# a look to the side and down from high up
		paused = true
		ms.hud.visible = false
		ms.cam.global_position = ms.player.global_position + Vector3(-30, 60, 60)
		ms.cam.look_at(ms.player.global_position + Vector3(40, -10, -160), Vector3.UP)
		await create_timer(0.3).timeout
		await shot("earth_" + k + "_high")
		ms.hud.visible = true
		paused = false
	print("INFO  chunks built %d, live %d" % [ms.scenery.built, ms.scenery.chunks.size()])
	print("DONE")
	quit()
