extends SceneTree
# Steps through the whole flyover one frame at a time and measures how much the camera jerks.
func _initialize() -> void:
	_run.call_deferred()

func check(ok: bool, what: String) -> void:
	print(("  PASS  " if ok else "  FAIL  ") + what)

func _run() -> void:
	await create_timer(0.5).timeout
	var game := root.get_node("Game")
	for driver in [12, 0]:
		game.player_car = game.cars[driver]
		game.boss_race = true
		var previous: int = current_scene.get_instance_id() if current_scene else 0
		change_scene_to_file("res://scenes/boss_intro.tscn")
		while current_scene == null or current_scene.get_instance_id() == previous:
			await process_frame
		var intro := current_scene
		intro.set_process(false)
		var flight: float = intro.total * 0.66
		var dt := 1.0 / 60.0
		var t := 0.0
		var last_dir := Vector3.ZERO
		var last_yaw := 0.0
		var last_speed := 0.0
		var max_turn := 0.0
		var max_change := 0.0
		var max_yaw := 0.0
		var n := 0
		while t < flight - dt:
			intro.clock = t
			intro._move_camera()
			var dir: Vector3 = -intro.camera.global_transform.basis.z
			var yaw := atan2(dir.x, dir.z)
			if n > 0:
				var speed := rad_to_deg(dir.angle_to(last_dir)) / dt
				max_turn = maxf(max_turn, speed)
				max_yaw = maxf(max_yaw, absf(rad_to_deg(wrapf(yaw - last_yaw, -PI, PI))) / dt)
				if n > 1:
					max_change = maxf(max_change, absf(speed - last_speed))
				last_speed = speed
			last_dir = dir
			last_yaw = yaw
			n += 1
			t += dt
		print("  INFO  %s: monologue %.1fs, flyover %.1fs | fastest the view turns %.2f deg/s | sideways (yaw) %.2f deg/s | biggest frame-to-frame change in turn speed %.2f deg/s" % [game.player_car.driver, intro.total, flight, max_turn, max_yaw, max_change])
		check(max_yaw < 1.0, "the camera never swings left or right")
		check(max_change < 2.0, "no sudden rotations")
	quit()
