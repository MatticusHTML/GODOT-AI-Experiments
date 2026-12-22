extends SceneTree
## How fast the overhauled levels run, uncapped. MISSION=1|2, AT=600,1500 (where to start, meters), SECS=6 for each spot.
func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var mission := int(OS.get_environment("MISSION")) if OS.get_environment("MISSION") != "" else 1
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var game := root.get_node("Game")
	game.unlocked = 2
	game.set_squad("rhys", ["zuzu", "pixel", "juno"])
	game.mission_id = mission
	var t0 := Time.get_ticks_msec()
	change_scene_to_file("res://scenes/mission.tscn")
	await process_frame
	await process_frame
	print("SPEED load %d ms" % (Time.get_ticks_msec() - t0))
	var ms: Node = current_scene
	ms.god = true
	ms.intro.skip()
	await physics_frame
	await physics_frame
	ms.autopilot = true
	for a in (OS.get_environment("AT") if OS.get_environment("AT") != "" else "600,1500,2900,3900,5700").split(","):
		var to := float(a)
		while ms.ev_i < ms.events.size() and ms.events[ms.ev_i].at < to:
			ms.ev_i += 1
		ms.rail.position.z -= to - ms.dist
		ms.dist = to
		ms._advance(0.0)
		if ms.scenery and ms.scenery.has_method("fill_now"):
			ms.scenery.fill_now()
		for k in 30:
			await process_frame
		var all: Array = []
		var end := Time.get_ticks_msec() + int(1000.0 * (float(OS.get_environment("SECS")) if OS.get_environment("SECS") != "" else 6.0))
		while Time.get_ticks_msec() < end:
			var b := Time.get_ticks_usec()
			await process_frame
			all.append((Time.get_ticks_usec() - b) / 1000.0)
			if ms.gun and ms.wreck and ms.scenery.has_method("film_target"):
				var from: Vector3 = ms.player.global_position
				for s in ms.gun.step(all[-1] / 1000.0, true, ms.fire_gap):
					ms._fire_weapon(ms.gun, s, (ms.scenery.film_target(from) - from).normalized(), "player")
		all.sort()
		var sum := 0.0
		for x in all:
			sum += x
		print("SPEED at %5d m: %5.0f fps average, 99%% of frames under %4.1f ms, worst %4.1f ms, draw calls %d, triangles %.1f M" % [to, all.size() / sum * 1000.0,
			all[int(all.size() * 0.99)], all[-1], Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1e6])
	quit()
