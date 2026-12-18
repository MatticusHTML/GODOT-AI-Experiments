extends SceneTree
# Sends real keyboard and gamepad events into a race and checks the car responds.

func _initialize() -> void:
	_run.call_deferred()


func frames(n: int) -> void:
	for i in n:
		await physics_frame


func key(code: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	e.pressed = down
	Input.parse_input_event(e)
	Input.flush_buffered_events()


func check(ok: bool, what: String) -> void:
	print(("  PASS  " if ok else "  FAIL  ") + what)


func _run() -> void:
	await frames(5)
	change_scene_to_file("res://scenes/race.tscn")
	await frames(10)
	var race := current_scene
	var car = race.player
	key(KEY_W, true)
	await frames(60)
	check(absf(car.speed) < 0.1, "car is held still during the countdown")
	await frames(330)
	check(car.speed > 25.0, "W accelerates")
	for pair in [[KEY_A, 1.0, "A steers left"], [KEY_D, -1.0, "D steers right"],
			[KEY_LEFT, 1.0, "Left arrow steers left"], [KEY_RIGHT, -1.0, "Right arrow steers right"]]:
		car.place(race.track, car.index, 0.0)
		car.speed = 30.0
		var before: float = car.yaw
		key(pair[0], true)
		await frames(8)
		key(pair[0], false)
		check(wrapf(car.yaw - before, -PI, PI) * pair[1] > 0.02, pair[2])
	car.place(race.track, car.index, 0.0)
	car.speed = 40.0
	key(KEY_SPACE, true)
	await frames(15)
	check(car.boosting and car.nitro < 0.97, "Space fires the boost")
	key(KEY_SPACE, false)
	key(KEY_W, false)
	car.speed = 50.0
	key(KEY_DOWN, true)
	await frames(30)
	check(car.speed < 35.0, "Down arrow brakes")
	key(KEY_DOWN, false)
	car.yaw += 2.5
	await frames(2)
	key(KEY_R, true)
	await frames(4)
	key(KEY_R, false)
	check(cos(car.yaw - race.track.heading_at(car.index)) > 0.9, "R resets the car facing forward")
	car.speed = 5.0
	var trigger := InputEventJoypadMotion.new()
	trigger.axis = JOY_AXIS_TRIGGER_RIGHT
	trigger.axis_value = 1.0
	Input.parse_input_event(trigger)
	Input.flush_buffered_events()
	await frames(90)
	check(car.speed > 20.0, "gamepad right trigger accelerates")
	quit()
