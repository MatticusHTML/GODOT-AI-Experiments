class_name Player
extends Actor
## You. Reads the keyboard / mouse / pad, runs the camera, eats and drinks, drives.

var money := 500
var hunger := 85.0
var thirst := 80.0
var stamina := 100.0
var max_stamina := 100.0
var energy := 0.0              # seconds of boosted stamina from energy drinks
var drunk := 0.0               # seconds of wobble
var activity := ""             # "", "workout", "lie"
var activity_t := 0.0
var controls_locked := false   # shop menus, dialogue, death screen
var cam_yaw := 0.0
var cam_pitch := -0.25
var rig: Node3D
var arm: SpringArm3D
var cam: Camera3D
var _exhausted := false
var _starve_tick := 0.0
var _mouse_idle := 0.0
var _hurt_flash := 0.0


func _ready() -> void:
	team = "player"
	speaker = "dusty"
	walk_speed = 3.0
	run_speed = 8.2
	rig = Node3D.new()
	rig.top_level = true
	add_child(rig)
	arm = SpringArm3D.new()
	arm.collision_mask = 1
	arm.spring_length = 4.2
	arm.margin = 0.3
	rig.add_child(arm)
	cam = Camera3D.new()
	cam.fov = 70.0
	cam.far = 1400.0
	cam.near = 0.08
	arm.add_child(cam)
	cam.current = true


func _unhandled_input(event: InputEvent) -> void:
	if controls_locked or get_tree().paused:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var s := 0.0025 * Game.mouse_sens * (0.55 if aiming else 1.0)
		cam_yaw -= event.relative.x * s
		cam_pitch -= event.relative.y * s * (-1.0 if Game.invert_y else 1.0)
		cam_pitch = clampf(cam_pitch, -1.3, 0.75)
		_mouse_idle = 0.0
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_cycle_weapon(1)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_cycle_weapon(-1)
	elif event.is_action_pressed("reload"):
		pass
	for i in 6:
		if event.is_action_pressed("weapon_%d" % (i + 1)):
			var id: String = Weapons.ORDER[i]
			if weapons.has(id):
				equip(id)
				Audio.play("ui", -6.0)
	if event.is_action_pressed("vehicle"):
		if world:
			world.player_vehicle_key()
	if event.is_action_pressed("partner_talk") and world and world.partner:
		Talk.say(world.partner.cast_id, "chat", null)
	if event.is_action_pressed("horn") and in_car:
		Audio.play_at("horn", in_car.global_position, 0.0)
		if world:
			world.noise(in_car.global_position, 25.0, null)


func _cycle_weapon(dir: int) -> void:
	if in_car:
		return
	var i := weapons.find(weapon)
	equip(weapons[(i + dir + weapons.size()) % weapons.size()])
	Audio.play("ui", -8.0)


func think(delta: float) -> void:
	move_wish = Vector3.ZERO
	running = false
	aiming = false
	if controls_locked:
		return
	# right stick look on a pad
	var look := Vector2(Input.get_joy_axis(0, JOY_AXIS_RIGHT_X), Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y))
	if look.length() > 0.15:
		cam_yaw -= look.x * delta * 2.6 * Game.mouse_sens
		cam_pitch = clampf(cam_pitch - look.y * delta * 2.0 * Game.mouse_sens, -1.3, 0.75)
	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	if drunk > 0.0:
		input += Vector2(sin(Time.get_ticks_msec() * 0.0017), cos(Time.get_ticks_msec() * 0.0013)) * minf(drunk / 60.0, 0.6) * (0.4 if input.length() > 0.1 else 0.0)
	if activity != "":
		if input.length() > 0.3 or Input.is_action_just_pressed("jump"):
			stop_activity()
		else:
			return
	var fwd := Vector3(-sin(cam_yaw), 0, -cos(cam_yaw))
	var right := Vector3(cos(cam_yaw), 0, -sin(cam_yaw))
	move_wish = (right * input.x - fwd * input.y)
	if move_wish.length() > 1.0:
		move_wish = move_wish.normalized()
	var want_run := Input.is_action_pressed("sprint") and input.length() > 0.2
	if want_run and not _exhausted:
		running = true
		stamina -= delta * (6.0 if energy > 0.0 else 14.0)
		if stamina <= 0.0:
			stamina = 0.0
			_exhausted = true
	else:
		stamina = minf(max_stamina, stamina + delta * (35.0 if energy > 0.0 else 18.0))
		if stamina > 25.0:
			_exhausted = false
	if Input.is_action_just_pressed("jump"):
		want_jump = true
	aiming = Input.is_action_pressed("aim") and Weapons.get_info(weapon)["kind"] == "gun"
	aim_point = _camera_target()
	var info := Weapons.get_info(weapon)
	var fire := Input.is_action_pressed("attack") if info.get("auto", false) else Input.is_action_just_pressed("attack")
	if fire and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		if info["kind"] == "melee":
			facing = cam_yaw
		elif not aiming:
			var to := aim_point - global_position
			facing = atan2(-to.x, -to.z)
		if attack() and info["kind"] == "gun" and world:
			world.player_fired()


func _camera_target() -> Vector3:
	if cam == null:
		return global_position + forward() * 20.0
	var from := cam.global_position
	var dir := -cam.global_basis.z
	var q := PhysicsRayQueryParameters3D.create(from, from + dir * 250.0, 1 | 2 | 4 | 8)
	q.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit:
		return hit.position
	return from + dir * 250.0


func _process(delta: float) -> void:
	_update_needs(delta)
	_update_camera(delta)
	if in_car and not controls_locked:
		var car: Car = in_car
		var t := Input.get_axis("move_back", "move_forward")
		var s := Input.get_axis("move_left", "move_right")
		if drunk > 0.0:
			s += sin(Time.get_ticks_msec() * 0.0021) * minf(drunk / 80.0, 0.35)
		car.throttle = t
		car.steer = s
		car.handbrake = Input.is_action_pressed("handbrake")
	elif in_car:
		var car2: Car = in_car
		car2.throttle = 0.0
		car2.steer = 0.0
		car2.handbrake = true


func _update_needs(delta: float) -> void:
	if dead:
		return
	energy = maxf(0.0, energy - delta)
	drunk = maxf(0.0, drunk - delta)
	_hurt_flash = maxf(0.0, _hurt_flash - delta)
	var thirst_rate := 100.0 / 420.0 * (1.8 if running else 1.0)
	var hunger_rate := 100.0 / 600.0 * (1.4 if running else 1.0)
	if activity == "workout":
		thirst_rate *= 3.0
		hunger_rate *= 2.0
	thirst = maxf(0.0, thirst - delta * thirst_rate)
	hunger = maxf(0.0, hunger - delta * hunger_rate)
	if hunger <= 0.0 or thirst <= 0.0:
		_starve_tick += delta
		if _starve_tick > 1.0:
			_starve_tick = 0.0
			health -= 1.5
			if health <= 0.0:
				take_damage(5.0, global_position, null, 0.0, 0.0)
	elif hunger > 40.0 and thirst > 40.0 and health < max_health:
		health = minf(max_health, health + delta * (4.0 if activity == "lie" else 0.7))
	if activity != "":
		activity_t -= delta
		if activity == "workout" and activity_t <= 0.0:
			_finish_workout()


func _update_camera(delta: float) -> void:
	if rig == null:
		return
	_mouse_idle += delta
	var follow: Node3D = in_car if in_car else self
	var target_pos := follow.global_position + Vector3.UP * (1.6 if in_car == null else 1.9)
	rig.global_position = rig.global_position.lerp(target_pos, minf(1.0, delta * 14.0)) if rig.global_position.distance_to(target_pos) < 20.0 else target_pos
	var length := 4.2
	var shoulder := 0.55
	if in_car:
		length = 8.5
		shoulder = 0.0
		var car: Car = in_car
		if _mouse_idle > 1.2 and absf(car.speed()) > 3.0:
			var behind := atan2(car.global_basis.z.x, car.global_basis.z.z)
			if car.speed() < 0.0:
				behind += PI
			cam_yaw = lerp_angle(cam_yaw, behind, minf(1.0, delta * 2.0))
			cam_pitch = lerpf(cam_pitch, -0.22, minf(1.0, delta * 1.5))
	elif aiming:
		length = 1.9
		shoulder = 0.75
	arm.spring_length = lerpf(arm.spring_length, length, minf(1.0, delta * 10.0))
	arm.position.x = lerpf(arm.position.x, shoulder, minf(1.0, delta * 10.0))
	rig.rotation = Vector3(cam_pitch, cam_yaw, 0)
	var roll := 0.0
	if drunk > 0.0:
		roll = sin(Time.get_ticks_msec() * 0.0015) * minf(drunk / 50.0, 0.12)
	cam.rotation.z = roll
	cam.fov = lerpf(cam.fov, 58.0 if aiming else (70.0 + (clampf(absf((in_car as Car).speed()) - 15.0, 0.0, 20.0) * 0.5 if in_car else 0.0)), minf(1.0, delta * 8.0))


# ------------------------------------------------------------------ activities

func start_workout() -> void:
	if in_car or activity != "":
		return
	activity = "workout"
	activity_t = 4.0
	body.state = "workout"
	move_wish = Vector3.ZERO
	Audio.play_at("gym", global_position, -2.0)
	Talk.say("tank", "gym", world.cast_node("tank") if world else null)


func _finish_workout() -> void:
	activity = ""
	body.state = "idle"
	var before := strength
	strength = minf(2.0, strength + 0.08)
	max_stamina = minf(200.0, max_stamina + 6.0)
	stamina = max_stamina
	Talk.say("dusty", "gym", null)
	if world:
		world.hud.notify("Strength %d%%  (+%d)   Stamina %d" % [int(strength * 100), int(round((strength - before) * 100)), int(max_stamina)])


func lie_down() -> void:
	if in_car or activity != "":
		return
	activity = "lie"
	activity_t = 9999.0
	body.state = "lie"
	if world:
		world.hud.notify("Sunbathing. You heal while you lie here. Move to get up.")


func stop_activity() -> void:
	activity = ""
	body.state = "idle"


func on_hurt(amount: float, attacker: Node) -> void:
	_hurt_flash = 0.4
	if activity != "":
		stop_activity()
	if world:
		world.player_hurt(amount, attacker)
	if randf() < 0.25:
		Talk.say("dusty", "hurt", null)


func hurt_flash() -> float:
	return _hurt_flash
