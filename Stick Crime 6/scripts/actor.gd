class_name Actor
extends CharacterBody3D
## Anyone on foot: you, your partner, locals, deputies. Moving, health, getting hurt and bleeding, fighting.
## Subclasses fill in `think()` and set move_wish / running / facing / aim_point.

signal died(actor: Actor)

const GRAVITY := 22.0
const WATER_Y := 0.0

var display_name := "Local"
var speaker := ""                 # which voice they use (see data/dialogue.json)
var team := "civ"                 # player, partner, civ, cast, cop
var max_health := 100.0
var health := 100.0
var dead := false
var body: Stickman
var look := {}
var weapons: Array[String] = ["fists"]
var weapon := "fists"
var ammo := {}                    # weapon id -> rounds left
var walk_speed := 2.6
var run_speed := 6.5
var strength := 1.0               # melee damage multiplier (the gym raises yours)
var world: Node                   # the world script, set when spawned

var move_wish := Vector3.ZERO     # where they want to go (flat, length 0..1)
var running := false
var want_jump := false
var facing := 0.0                 # yaw in radians; the body faces -Z rotated by this
var aim_point := Vector3.ZERO     # what guns shoot at
var aiming := false

var knock := Vector3.ZERO
var in_water := false
var in_car: Node3D = null
var last_attacker: Node = null
var attack_cool := 0.0
var _attack_anim := -1.0
var _anim_len := 0.3
var _drip := 0.0
var _pool: Node3D
var _dead_time := 0.0
var _was_in_water := false
var _rag_t := 0.0                 # how long they've been a ragdoll (they get up after a while if alive)


func setup(p_look: Dictionary, p_name := "Local") -> void:
	look = p_look
	display_name = p_name
	collision_layer = 2
	collision_mask = 1 | 2 | 4
	var shape := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	var s: float = look.get("size", 1.0)
	cap.radius = 0.3 * s
	cap.height = 1.85 * s
	shape.shape = cap
	shape.position.y = 0.925 * s
	add_child(shape)
	body = Stickman.new()
	add_child(body)
	body.build(look)
	add_to_group("damageable")
	add_to_group("actors")
	floor_snap_length = 0.4
	floor_max_angle = deg_to_rad(50)
	health = max_health


func get_display_name() -> String:
	return display_name


func chest() -> Vector3:
	return global_position + Vector3(0, 1.25 * look.get("size", 1.0), 0)


func forward() -> Vector3:
	return Vector3(-sin(facing), 0, -cos(facing))


func think(_delta: float) -> void:
	pass


func _physics_process(delta: float) -> void:
	if in_car != null:
		return
	attack_cool = maxf(0.0, attack_cool - delta)
	if body.ragdolling:
		_follow_ragdoll(delta)
		return
	if dead:
		_dead_time += delta
		velocity.x = move_toward(velocity.x, 0.0, delta * 8.0)
		velocity.z = move_toward(velocity.z, 0.0, delta * 8.0)
		velocity.y -= GRAVITY * delta
		move_and_slide()
		return
	think(delta)
	in_water = global_position.y < WATER_Y - 0.25
	if in_water != _was_in_water and in_water:
		Audio.play_at("splash", global_position, -6.0)
		Fx.splash(global_position + Vector3.UP * 1.3)
	_was_in_water = in_water
	var speed := run_speed if running else walk_speed
	if in_water:
		speed *= 0.45
	var wish := move_wish
	if wish.length() > 1.0:
		wish = wish.normalized()
	var target := wish * speed
	var accel := 30.0 if is_on_floor() else 6.0
	velocity.x = move_toward(velocity.x, target.x, accel * delta)
	velocity.z = move_toward(velocity.z, target.z, accel * delta)
	if knock.length() > 0.1:
		velocity.x = knock.x
		velocity.z = knock.z
		if knock.y > 0.0:
			velocity.y = knock.y
			knock.y = 0.0
		knock = knock.move_toward(Vector3.ZERO, delta * 14.0)
	if is_on_floor():
		if want_jump and not in_water:
			velocity.y = 7.5
			Audio.play_at("swing", global_position, -14.0, 0.6)
	else:
		velocity.y -= GRAVITY * delta
	want_jump = false
	move_and_slide()
	# turn to face where they go (or where they aim)
	if aiming:
		var to := aim_point - global_position
		if Vector2(to.x, to.z).length() > 0.3:
			facing = atan2(-to.x, -to.z)
	elif Vector2(velocity.x, velocity.z).length() > 0.4 and knock.length() < 0.5:
		var want := atan2(-velocity.x, -velocity.z)
		facing = lerp_angle(facing, want, minf(1.0, delta * 12.0))
	body.rotation.y = facing
	_animate(delta)
	# bleeding: drops on the ground while badly hurt
	if health < max_health * 0.35:
		_drip -= delta
		if _drip <= 0.0:
			_drip = 0.5 if Vector2(velocity.x, velocity.z).length() > 1.0 else 1.6
			Fx.splat(global_position + Vector3(randf_range(-0.3, 0.3), 0, randf_range(-0.3, 0.3)), randf_range(0.05, 0.12))
	if global_position.y < -30.0:
		take_damage(9999.0, global_position, null)


func _animate(delta: float) -> void:
	var hs := Vector2(velocity.x, velocity.z).length()
	body.speed = hs
	if knock.length() > 3.0 or (not is_on_floor() and velocity.y < -6.0):
		body.state = "flail"
	elif in_water:
		body.state = "wade" if hs > 0.3 else "wade"
	elif hs > 4.2:
		body.state = "run"
	elif hs > 0.3:
		body.state = "walk"
	elif body.state != "workout" and body.state != "lie" and body.state != "talk":
		body.state = "idle"
	body.aiming = aiming
	body.attack_kind = Weapons.get_info(weapon)["anim"]
	body.attack_len = _anim_len
	if _attack_anim >= 0.0:
		_attack_anim += delta / _anim_len
		body.attack_t = minf(_attack_anim, 1.0)
		if _attack_anim >= 1.0:
			_attack_anim = -1.0
			body.attack_t = -1.0


# ------------------------------------------------------------------ weapons

func give_weapon(id: String, rounds := -1) -> void:
	if not weapons.has(id):
		weapons.append(id)
		weapons.sort_custom(func(a, b): return Weapons.ORDER.find(a) < Weapons.ORDER.find(b))
	var info := Weapons.get_info(id)
	if info["kind"] == "gun":
		ammo[id] = ammo.get(id, 0) + (rounds if rounds >= 0 else int(info["clip"]) * 3)


func equip(id: String) -> void:
	if not weapons.has(id):
		return
	weapon = id
	body.set_weapon(id)


func attack() -> bool:
	## Swing or fire the current weapon once. Returns true if something happened.
	if dead or attack_cool > 0.0:
		return false
	var info := Weapons.get_info(weapon)
	attack_cool = info["rate"]
	if info["kind"] == "melee":
		_attack_anim = 0.0
		_anim_len = info["rate"] * 0.85
		Audio.play_at("swing", global_position + Vector3.UP, -8.0, 1.3 if weapon == "fists" else 0.9)
		get_tree().create_timer(_anim_len * 0.45).timeout.connect(_melee_hit.bind(info))
		return true
	if ammo.get(weapon, 0) <= 0:
		Audio.play_at("empty", global_position + Vector3.UP, -4.0)
		attack_cool = 0.3
		return false
	ammo[weapon] -= 1
	_attack_anim = 0.0
	_anim_len = 0.15
	var muzzle := body.hand_r.global_position + forward() * 0.35
	Audio.play_at(info["sound"], muzzle, 2.0)
	Fx.flash(muzzle)
	for i in int(info["pellets"]):
		_fire_ray(muzzle, info)
	if world:
		world.noise(global_position, 45.0, self)
	return true


func _fire_ray(muzzle: Vector3, info: Dictionary) -> void:
	var from := muzzle
	var dir := (aim_point - from).normalized()
	if dir.length() < 0.5:
		dir = forward()
	var spread := deg_to_rad(info["spread"] * (1.0 if aiming else 2.2))
	dir = dir.rotated(Vector3.UP, randf_range(-spread, spread))
	var side := dir.cross(Vector3.UP).normalized()
	if side.length() > 0.1:
		dir = dir.rotated(side, randf_range(-spread, spread) * 0.6)
	var to := from + dir * float(info["range"])
	var q := PhysicsRayQueryParameters3D.create(from, to, 1 | 2 | 4 | 8)
	q.exclude = [get_rid()]
	if in_car:
		q.exclude.append(in_car.get_rid())
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit:
		to = hit.position
		var c: Object = hit.collider
		if c.has_method("take_damage"):
			var dmg: float = info["damage"]
			if c is Actor and hit.position.y - (c as Actor).global_position.y > 1.5 * (c as Actor).look.get("size", 1.0):
				dmg *= 2.2          # head shot
			c.take_damage(dmg, from, self, info["bleed"], info["knock"], hit.position)
		elif c is Car:
			(c as Car).take_hit(info["damage"] * 0.6, hit.position, self)
		else:
			Fx.dust(hit.position, hit.normal)
	Fx.tracer(from, to)


func _melee_hit(info: Dictionary) -> void:
	if dead or not is_inside_tree():
		return
	var reach: float = info["reach"]
	var me := global_position
	var fwd := forward()
	var landed := false
	for n in get_tree().get_nodes_in_group("damageable"):
		if n == self or not is_instance_valid(n):
			continue
		var node := n as Node3D
		if node.has_method("is_dead") and node.is_dead():
			continue
		var to: Vector3 = node.global_position - me
		to.y = 0.0
		var d := to.length()
		var r := reach + (1.2 if node is Car else 0.3)
		if d > r:
			continue
		if d > 0.3 and rad_to_deg(fwd.angle_to(to.normalized())) > info["arc"] * 0.5:
			continue
		var dmg: float = info["damage"] * strength
		if node is Car:
			(node as Car).take_hit(dmg * 0.5, node.global_position + Vector3.UP, self)
		else:
			node.take_damage(dmg, me, self, info["bleed"], info["knock"] * (0.7 + strength * 0.3), node.global_position + Vector3.UP * 1.2)
		landed = true
	if landed:
		Audio.play_at(info["sound"], me + fwd + Vector3.UP, 0.0)
		if world:
			world.noise(me, 15.0, self)


func is_dead() -> bool:
	return dead


# ------------------------------------------------------------------ getting hurt

func take_damage(amount: float, from: Vector3, attacker: Node, bleed := 1.0, knock_force := 2.0, hit_pos := Vector3.INF) -> void:
	if dead:
		return
	health -= amount
	last_attacker = attacker
	if hit_pos == Vector3.INF:
		hit_pos = chest()
	var dir := hit_pos - from
	dir.y = 0.0
	dir = dir.normalized() if dir.length() > 0.01 else -forward()
	Fx.blood(hit_pos, dir, bleed * clampf(amount / 15.0, 0.5, 2.5))
	if randf() < 0.35 + bleed * 0.25:
		body.add_wound()
	body.flinch()
	knock = dir * knock_force + Vector3(0, knock_force * 0.25, 0)
	Audio.play_at("hit", hit_pos, -6.0, randf_range(0.85, 1.15))
	on_hurt(amount, attacker)
	if health <= 0.0:
		die()


func on_hurt(_amount: float, _attacker: Node) -> void:
	pass


func die() -> void:
	if dead:
		return
	dead = true
	health = 0.0
	body.state = "dead"
	body.aiming = false
	body.attack_t = -1.0
	collision_layer = 0
	collision_mask = 1
	remove_from_group("damageable")
	if Game.blood:
		get_tree().create_timer(0.6).timeout.connect(func():
			if is_instance_valid(self) and is_inside_tree():
				_pool = Fx.splat(global_position + forward() * -0.6, 0.2, 1.0 * look.get("size", 1.0)))
	died.emit(self)


# ------------------------------------------------------------------ ragdoll

## Go limp and fly: hit by a car, blown up. The physics bones take over; this body (and the camera, for you)
## follows the hips. If still alive they get back up once they stop tumbling.
func ragdoll(vel: Vector3) -> void:
	if in_car != null or not is_inside_tree():
		return
	knock = Vector3.ZERO
	velocity = Vector3.ZERO
	aiming = false
	attack_cool = 0.6
	_attack_anim = -1.0
	body.attack_t = -1.0
	collision_layer = 0
	collision_mask = 0
	_rag_t = 0.0
	var spin := Vector3(randf_range(-6, 6), randf_range(-3, 3), randf_range(-6, 6))
	body.ragdoll(vel, spin)


func _ground_under(p: Vector3) -> Vector3:
	var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 0.6, p + Vector3.DOWN * 4.0, 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit:
		return hit.position
	return Vector3(p.x, maxf(p.y - 0.2, WATER_Y - 1.2), p.z)


func _follow_ragdoll(delta: float) -> void:
	_rag_t += delta
	if dead:
		_dead_time += delta
	var c := body.ragdoll_center()
	# keep the (invisible) capsule under the hips; the physics bones live in the world and don't move with it
	var g := _ground_under(c)
	global_position = Vector3(c.x, maxf(minf(g.y, c.y), -30.0), c.z)
	if dead:
		return
	var settled := _rag_t > 2.2 and body.ragdoll_speed() < 1.2
	if settled or _rag_t > 7.0:
		_get_up()


func _get_up() -> void:
	var c := body.ragdoll_center()
	facing = body.ragdoll_yaw(facing)
	body.end_ragdoll()
	global_position = _ground_under(c) + Vector3.UP * 0.05
	body.rotation.y = facing
	body.state = "idle"
	collision_layer = 2
	collision_mask = 1 | 2 | 4
	velocity = Vector3.ZERO
	knock = Vector3.ZERO
	on_got_up()


func on_got_up() -> void:
	pass


# ------------------------------------------------------------------ cars

func enter_car(car: Node3D) -> void:
	in_car = car
	visible = false
	collision_layer = 0
	collision_mask = 0
	velocity = Vector3.ZERO
	aiming = false


func exit_car(at: Vector3) -> void:
	in_car = null
	visible = true
	collision_layer = 2
	collision_mask = 1 | 2 | 4
	global_position = at
	velocity = Vector3.ZERO
