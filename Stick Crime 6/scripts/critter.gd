class_name Critter
extends CharacterBody3D
## Little stick creatures: crabs, flamingos, iguanas, gators (they bite), pelicans (fly), dolphins (jump).

var kind := "crab"
var health := 20.0
var dead := false
var home := Vector3.ZERO
var world: Node
var _goal := Vector3.ZERO
var _t := 0.0
var _phase := randf() * TAU
var _vis: Node3D
var _legs: Array[Node3D] = []
var _wings: Array[Node3D] = []
var _bite_cool := 0.0
var _speed := 1.0
var _flee := 0.0

const B := Color(0.06, 0.06, 0.07)


func setup(p_kind: String, at: Vector3) -> void:
	kind = p_kind
	home = at
	position = at
	collision_layer = 8
	collision_mask = 1
	add_to_group("damageable")
	_vis = Node3D.new()
	add_child(_vis)
	var r := 0.3
	var h := 0.3
	match kind:
		"crab":
			health = 8.0
			_speed = 1.6
			Stickman.ball(0.16, Color(0.9, 0.25, 0.15), _vis, Vector3(0, 0.18, 0)).scale = Vector3(1.3, 0.6, 1)
			for side in [-1.0, 1.0]:
				for k in 3:
					var leg := Node3D.new()
					leg.position = Vector3(side * 0.15, 0.18, -0.08 + k * 0.08)
					_vis.add_child(leg)
					Stickman.cyl(0.012, 0.22, B, leg, Vector3(side * 0.08, -0.05, 0)).rotation.z = side * 1.0
					_legs.append(leg)
				var claw := Stickman.ball(0.06, Color(0.95, 0.3, 0.2), _vis, Vector3(side * 0.16, 0.2, -0.17))
				claw.scale = Vector3(1, 0.7, 1.4)
			Stickman.ball(0.025, B, _vis, Vector3(-0.05, 0.3, -0.12))
			Stickman.ball(0.025, B, _vis, Vector3(0.05, 0.3, -0.12))
			r = 0.2
			h = 0.25
		"flamingo":
			health = 18.0
			_speed = 1.0
			var pink := Color(1.0, 0.5, 0.65)
			Stickman.ball(0.22, pink, _vis, Vector3(0, 1.0, 0)).scale = Vector3(0.8, 0.75, 1.3)
			var neck := Stickman.cyl(0.03, 0.55, pink, _vis, Vector3(0, 1.3, -0.25))
			neck.rotation.x = 0.35
			Stickman.ball(0.08, pink, _vis, Vector3(0, 1.58, -0.33))
			var beak := Stickman.cyl(0.025, 0.14, B, _vis, Vector3(0, 1.53, -0.43), 0.01)
			beak.rotation.x = 1.9
			Stickman.ball(0.018, B, _vis, Vector3(0.05, 1.61, -0.37))
			for side in [-0.06, 0.06]:
				var leg2 := Node3D.new()
				leg2.position = Vector3(side, 0.85, 0)
				_vis.add_child(leg2)
				Stickman.cyl(0.015, 0.85, pink.darkened(0.2), leg2, Vector3(0, -0.42, 0))
				_legs.append(leg2)
			r = 0.25
			h = 1.6
		"iguana":
			health = 10.0
			_speed = 3.5
			var g := Color(0.35, 0.6, 0.3)
			Stickman.box(Vector3(0.18, 0.12, 0.6), g, _vis, Vector3(0, 0.12, 0))
			Stickman.box(Vector3(0.14, 0.1, 0.18), g, _vis, Vector3(0, 0.15, -0.36))
			var tail := Stickman.cyl(0.04, 0.7, g.darkened(0.2), _vis, Vector3(0, 0.08, 0.6), 0.01)
			tail.rotation.x = PI / 2
			for z in [-0.2, 0.2]:
				for side in [-1.0, 1.0]:
					Stickman.cyl(0.015, 0.18, B, _vis, Vector3(side * 0.12, 0.06, z)).rotation.z = side * 1.2
			r = 0.2
			h = 0.25
		"gator":
			health = 90.0
			_speed = 1.2
			var gg := Color(0.22, 0.35, 0.18)
			Stickman.box(Vector3(0.6, 0.35, 1.6), gg, _vis, Vector3(0, 0.25, 0))
			Stickman.box(Vector3(0.4, 0.22, 0.9), gg, _vis, Vector3(0, 0.22, -1.2))
			Stickman.box(Vector3(0.36, 0.06, 0.85), Color(0.95, 0.95, 0.9), _vis, Vector3(0, 0.12, -1.22))
			var tail2 := Stickman.cyl(0.18, 1.6, gg, _vis, Vector3(0, 0.2, 1.5), 0.02)
			tail2.rotation.x = PI / 2
			Stickman.ball(0.05, Color(1, 0.9, 0.2), _vis, Vector3(-0.14, 0.4, -0.95))
			Stickman.ball(0.05, Color(1, 0.9, 0.2), _vis, Vector3(0.14, 0.4, -0.95))
			for z in [-0.5, 0.5]:
				for side in [-1.0, 1.0]:
					var leg3 := Node3D.new()
					leg3.position = Vector3(side * 0.3, 0.2, z)
					_vis.add_child(leg3)
					Stickman.cyl(0.05, 0.3, gg, leg3, Vector3(side * 0.1, -0.08, 0)).rotation.z = side * 1.1
					_legs.append(leg3)
			r = 0.45
			h = 0.5
		"pelican":
			health = 10.0
			_speed = 7.0
			var w := Color(0.92, 0.92, 0.9)
			Stickman.ball(0.25, w, _vis, Vector3.ZERO).scale = Vector3(0.8, 0.8, 1.4)
			Stickman.ball(0.12, w, _vis, Vector3(0, 0.15, -0.38))
			Stickman.box(Vector3(0.08, 0.1, 0.45), Color(1, 0.75, 0.3), _vis, Vector3(0, 0.08, -0.62))
			for side in [-1.0, 1.0]:
				var wing := Node3D.new()
				wing.position = Vector3(side * 0.15, 0.05, 0)
				_vis.add_child(wing)
				Stickman.box(Vector3(1.0, 0.04, 0.38), w.darkened(0.1), wing, Vector3(side * 0.5, 0, 0))
				_wings.append(wing)
			r = 0.4
			h = 0.4
		"dolphin":
			health = 9999.0
			var gray := Color(0.5, 0.58, 0.68)
			Stickman.ball(0.4, gray, _vis, Vector3.ZERO).scale = Vector3(0.8, 0.8, 2.6)
			Stickman.box(Vector3(0.05, 0.4, 0.3), gray, _vis, Vector3(0, 0.4, 0.1)).rotation.x = -0.4
			Stickman.box(Vector3(0.7, 0.05, 0.25), gray, _vis, Vector3(0, 0, 1.05))
			Stickman.ball(0.04, B, _vis, Vector3(0.15, 0.1, -0.7))
			collision_layer = 0
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = r
	cap.height = maxf(h, r * 2.0)
	cs.shape = cap
	cs.position.y = cap.height * 0.5
	if kind == "pelican" or kind == "dolphin":
		cs.position.y = 0.0
	add_child(cs)
	_goal = at


func is_dead() -> bool:
	return dead


func take_damage(amount: float, from: Vector3, attacker: Node, bleed := 1.0, _knock := 2.0, hit_pos := Vector3.INF) -> void:
	if dead:
		return
	health -= amount
	if hit_pos == Vector3.INF:
		hit_pos = global_position + Vector3.UP * 0.3
	var dir := (hit_pos - from)
	dir.y = 0
	Fx.blood(hit_pos, dir.normalized(), 0.6 * bleed)
	if kind in ["flamingo", "pelican"]:
		Audio.play_at("squawk", global_position, -2.0)
	elif kind == "gator":
		Audio.play_at("hiss", global_position, 0.0)
	_flee = 6.0
	if world and attacker == world.player:
		world.noise(global_position, 12.0, attacker)
	if health <= 0.0:
		dead = true
		remove_from_group("damageable")
		_vis.rotation.z = PI
		_vis.position.y = 0.25 if kind != "gator" else 0.5
		collision_layer = 0
		if kind == "pelican":
			_vis.rotation.z = PI * 0.5


func _physics_process(delta: float) -> void:
	if dead:
		if kind == "pelican" and global_position.y > MapData.TOP:
			global_position.y -= delta * 9.0
		elif not is_on_floor() and kind != "dolphin" and kind != "pelican":
			velocity.y -= 20.0 * delta
			velocity.x = 0
			velocity.z = 0
			move_and_slide()
		return
	_t += delta
	_phase += delta
	_bite_cool = maxf(0.0, _bite_cool - delta)
	_flee = maxf(0.0, _flee - delta)
	match kind:
		"pelican":
			var rad := 18.0
			var a := _phase * 0.35
			global_position = home + Vector3(cos(a) * rad, 9.0 + sin(_phase * 0.7) * 2.0, sin(a) * rad)
			_vis.rotation.y = -a
			for i in _wings.size():
				_wings[i].rotation.z = sin(_phase * 6.0) * 0.5 * (1 if i == 0 else -1)
			return
		"dolphin":
			var cycle := fmod(_phase, 7.0)
			var jump := clampf(cycle / 1.4, 0.0, 1.0)
			var x := home.x + sin(_phase * 0.12) * 40.0
			global_position = Vector3(x, -0.6 + sin(jump * PI) * 2.6 - (0.0 if cycle < 1.4 else 1.0), home.z + cos(_phase * 0.1) * 15.0)
			_vis.rotation.x = lerpf(0.8, -0.8, jump)
			_vis.rotation.y = PI / 2 if cos(_phase * 0.12) > 0 else -PI / 2
			visible = cycle < 1.6
			return
	var p: Node3D = world.player if world else null
	var wish := Vector3.ZERO
	var spd := _speed
	if p and kind == "gator" and not p.dead and p.in_car == null and p.global_position.distance_to(global_position) < 8.0:
		var to := p.global_position - global_position
		to.y = 0
		wish = to.normalized()
		spd = 4.5
		if to.length() < 1.6 and _bite_cool <= 0.0:
			_bite_cool = 1.5
			Audio.play_at("hiss", global_position, 2.0, 1.3)
			p.take_damage(14.0, global_position, self, 1.2, 4.0)
	elif p and (_flee > 0.0 or (p.global_position.distance_to(global_position) < 3.0 and kind != "gator")):
		var away := global_position - p.global_position
		away.y = 0
		wish = away.normalized()
		spd = _speed * 2.5
	else:
		var to2 := _goal - global_position
		to2.y = 0
		if to2.length() < 0.4 or _t > 8.0:
			_t = 0.0
			_goal = home + Vector3(randf_range(-6, 6), 0, randf_range(-6, 6))
			if kind == "flamingo" and randf() < 0.5:
				_goal = global_position
		wish = to2.normalized() if to2.length() > 0.4 else Vector3.ZERO
	velocity.x = wish.x * spd
	velocity.z = wish.z * spd
	velocity.y -= 20.0 * delta
	move_and_slide()
	if wish.length() > 0.1:
		var yaw := atan2(-wish.x, -wish.z)
		if kind == "crab":
			yaw += PI / 2       # crabs walk sideways
		rotation.y = lerp_angle(rotation.y, yaw, minf(1.0, delta * 8.0))
	var moving := Vector2(velocity.x, velocity.z).length() > 0.2
	for i in _legs.size():
		var leg := _legs[i]
		if kind == "flamingo":
			# one leg tucked up while standing still
			leg.rotation.x = (sin(_phase * 6.0 + i * PI) * 0.5) if moving else (0.0 if i == 0 else 1.6)
		else:
			leg.rotation.x = sin(_phase * 14.0 + i * 1.7) * (0.5 if moving else 0.0)
