class_name Npc
extends Actor
## Everyone who is not you. role: "civ" (wanders), "cast" (stays at their spot, talks, runs a shop),
## "cop" (comes after you when you have heat), "partner" (follows you, fights with you, rides along).

var role := "civ"
var cast_id := ""
var shop := ""
var gym := false
var home := Vector3.ZERO
var home_facing := 0.0
var brave := false
var island := 0
var mode := "idle"           # idle wander flee fight cower downed
var target: Node3D = null
var goal := Vector3.ZERO
var timer := 0.0
var _stuck := 0.0
var _scream_cool := 0.0
var _downed_t := 0.0
var _barked_fight := false
var _wake_dist := 0.0


func get_display_name() -> String:
	if role == "cast" or role == "partner":
		return Talk.display_name(cast_id)
	if role == "cop":
		return "Deputy"
	return display_name


func think(delta: float) -> void:
	timer -= delta
	_scream_cool = maxf(0.0, _scream_cool - delta)
	aiming = false
	running = false
	match role:
		"partner":
			_think_partner(delta)
			return
		"cop":
			_think_cop(delta)
			return
	match mode:
		"idle":
			move_wish = Vector3.ZERO
			if role == "cast":
				_idle_at_home()
			elif timer <= 0.0:
				_pick_wander()
		"wander":
			if _walk_to(goal, false, delta) or timer <= 0.0:
				mode = "idle"
				timer = randf_range(2.0, 7.0)
		"flee":
			var from := target.global_position if is_instance_valid(target) else global_position - forward()
			var away := global_position - from
			away.y = 0.0
			move_wish = away.normalized() if away.length() > 0.1 else forward()
			running = true
			# do not run into the sea
			var ahead := global_position + move_wish * 4.0
			if MapData.island_at(ahead.x, ahead.z, 6.0) < 0:
				move_wish = move_wish.rotated(Vector3.UP, PI * 0.5)
			if timer <= 0.0:
				_calm_down()
		"fight":
			_fight(delta)
		"cower":
			move_wish = Vector3.ZERO
			body.face_mood = 2
			if timer <= 0.0:
				body.face_mood = 0
				_calm_down()


func _calm_down() -> void:
	target = null
	if role == "cast":
		mode = "idle"
	else:
		_pick_wander()


func _idle_at_home() -> void:
	var to_home := home - global_position
	to_home.y = 0.0
	if to_home.length() > 1.2:
		move_wish = to_home.normalized()
		running = to_home.length() > 10.0
		return
	move_wish = Vector3.ZERO
	var p: Node3D = world.player if world else null
	if p and p.global_position.distance_to(global_position) < 7.0:
		var tp := p.global_position - global_position
		facing = lerp_angle(facing, atan2(-tp.x, -tp.z), 0.1)
	else:
		facing = lerp_angle(facing, home_facing, 0.05)


func _pick_wander() -> void:
	var isl: Dictionary = MapData.ISLANDS[island]
	for tries in 8:
		var a := randf() * TAU
		var r := sqrt(randf()) * 0.82
		var g := Vector3(isl["c"].x + cos(a) * isl["rx"] * r, MapData.TOP, isl["c"].y + sin(a) * isl["rz"] * r)
		if g.distance_to(global_position) < 70.0 or tries == 7:
			goal = g
			break
	mode = "wander"
	timer = 40.0


func _walk_to(where: Vector3, run: bool, delta: float) -> bool:
	var to := where - global_position
	to.y = 0.0
	if to.length() < 1.5:
		move_wish = Vector3.ZERO
		return true
	move_wish = to.normalized()
	running = run
	# stuck against a wall? slide sideways for a bit, then give up
	if Vector2(velocity.x, velocity.z).length() < 0.4:
		_stuck += delta
		if _stuck > 1.5:
			move_wish = move_wish.rotated(Vector3.UP, PI * 0.5 * (1 if randf() > 0.5 else -1))
		if _stuck > 4.0:
			_stuck = 0.0
			return true
	else:
		_stuck = 0.0
	return false


func _fight(delta: float) -> void:
	if not is_instance_valid(target) or (target.has_method("is_dead") and target.is_dead()) or (target is Actor and (target as Actor).in_car != null and role != "cop"):
		_calm_down()
		return
	var info := Weapons.get_info(weapon)
	var tp := target.global_position
	if target is Actor:
		tp = (target as Actor).chest()
	var to := target.global_position - global_position
	to.y = 0.0
	var d := to.length()
	if info["kind"] == "gun" and ammo.get(weapon, 0) > 0:
		aim_point = tp + Vector3(randf_range(-0.4, 0.4), randf_range(-0.3, 0.3), randf_range(-0.4, 0.4))
		if d > 18.0:
			move_wish = to.normalized()
			running = true
		elif d < 5.0:
			move_wish = -to.normalized() * 0.6
		else:
			move_wish = Vector3.ZERO
		aiming = true
		if d < 40.0 and randf() < delta * 2.0:
			attack()
	else:
		if d > info["reach"] * 0.8:
			move_wish = to.normalized()
			running = true
		else:
			move_wish = Vector3.ZERO
			facing = atan2(-to.x, -to.z)
			if attack_cool <= 0.0 and randf() < delta * 3.0:
				attack()
	if d > 60.0:
		_calm_down()


# ------------------------------------------------------------------ deputies

func _think_cop(delta: float) -> void:
	var heat: int = world.heat if world else 0
	if heat <= 0:
		if mode == "fight":
			target = null
			mode = "idle"
			timer = 2.0
		if cast_id == "deputy":
			_idle_at_home()
		elif mode != "wander" or _walk_to(goal, false, delta):
			_pick_wander()
			_walk_to(goal, false, delta)
		return
	var p: Actor = world.player
	if p == null or p.dead:
		move_wish = Vector3.ZERO
		return
	var chase: Node3D = p.in_car if p.in_car else p
	if global_position.distance_to(chase.global_position) > 70.0 and cast_id == "deputy":
		_idle_at_home()
		return
	target = chase
	mode = "fight"
	if not _barked_fight and randf() < 0.5:
		_barked_fight = true
		Talk.say("deputy", "alert", self)
	if chase is Car:
		# you are driving: shoot at the car, or run at it
		var to := chase.global_position - global_position
		to.y = 0
		aim_point = chase.global_position + Vector3.UP
		if Weapons.get_info(weapon)["kind"] == "gun" and to.length() < 35.0:
			aiming = true
			move_wish = Vector3.ZERO
			if randf() < delta * 1.6:
				attack()
		else:
			move_wish = to.normalized()
			running = true
		return
	_fight(delta)


# ------------------------------------------------------------------ partner

func _think_partner(delta: float) -> void:
	var p: Actor = world.player if world else null
	if p == null:
		return
	if mode == "downed":
		move_wish = Vector3.ZERO
		_downed_t -= delta
		if _downed_t <= 0.0:
			mode = "idle"
			health = max_health * 0.6
			body.state = "idle"
			Talk.say(cast_id, "greet", null, true)
		return
	if p.dead:
		move_wish = Vector3.ZERO
		return
	# rides along
	if p.in_car != null:
		var car: Car = p.in_car
		if in_car == null:
			if car.passenger == null and not car.wrecked:
				var d := global_position.distance_to(car.global_position)
				if d < 3.6 or d > 40.0:
					car.seat_passenger(self)
				else:
					_walk_to(car.global_position, true, delta)
		return
	# a fight going on?
	var foe: Node3D = world.partner_foe(self) if world else null
	if foe:
		if target != foe:
			target = foe
			if randf() < 0.6:
				Talk.say(cast_id, "fight", null)
		_fight(delta)
		return
	target = null
	var d2 := Vector2(p.global_position.x - global_position.x, p.global_position.z - global_position.z).length()
	if d2 > 70.0:
		global_position = p.global_position - p.forward() * 2.0 + Vector3.UP * 0.5
		velocity = Vector3.ZERO
		return
	# keep a spot at your right shoulder, a step ahead, so she stays out of the camera's way
	var right := p.forward().cross(Vector3.UP).normalized()
	var spot := p.global_position + right * 1.8 + p.forward() * 0.4
	var to := spot - global_position
	to.y = 0.0
	if to.length() > 1.0:
		move_wish = to.normalized()
		running = to.length() > 6.0 or p.running
	else:
		move_wish = Vector3.ZERO
		facing = lerp_angle(facing, p.facing, minf(1.0, delta * 4.0))


# ------------------------------------------------------------------ reacting

func on_hurt(_amount: float, attacker: Node) -> void:
	if world:
		world.violence(attacker, self)
	if not is_instance_valid(attacker) or attacker == self:
		return
	var who: Node3D = attacker as Node3D
	if attacker is Car and (attacker as Car).driver:
		who = (attacker as Car).driver
	match role:
		"partner":
			if _scream_cool <= 0.0:
				_scream_cool = 4.0
				Talk.say(cast_id, "hurt", null)
		"cop":
			target = who
		_:
			if brave and health > max_health * 0.3:
				mode = "fight"
				target = who
				body.face_mood = 1
			else:
				mode = "flee"
				target = who
				timer = randf_range(6.0, 10.0)
				body.face_mood = 2
				if _scream_cool <= 0.0:
					_scream_cool = 5.0
					var group := "panic"
					Talk.say(speaker, group, self)


func scare(from: Vector3) -> void:
	## Gunfire or a fight nearby: run (or join in, if brave and it is aimed at us).
	if dead or role == "partner" or role == "cop" or mode == "fight" or mode == "cower":
		return
	if mode != "flee" and _scream_cool <= 0.0 and randf() < 0.35:
		_scream_cool = 6.0
		if Talk.has_lines(speaker, "panic"):
			Talk.say(speaker, "panic", self)
	mode = "flee"
	target = null
	timer = randf_range(5.0, 9.0)
	body.face_mood = 2
	var away := global_position - from
	away.y = 0
	goal = global_position + away.normalized() * 30.0
	# flee uses target position; with no target it runs forward, so face away first
	facing = atan2(-away.x, -away.z)


func on_got_up() -> void:
	if mode == "downed":
		body.state = "lie"


func die() -> void:
	if role == "partner":
		if mode == "downed":
			return
		mode = "downed"
		_downed_t = 10.0
		health = 1.0
		body.state = "lie"
		Talk.say(cast_id, "hurt", null, true)
		return
	super.die()
	if world:
		world.npc_died(self)
