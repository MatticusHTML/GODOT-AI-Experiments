extends Node2D
## TWIN-STICK. Move with one hand, aim with the other. What makes it feel good:
##   snappy acceleration with a little slide, aim that is decoupled from movement,
##   a dash with invincibility frames and an afterimage trail,
##   shots with recoil, muzzle flash, tiny screen shake, and enemies that pop with a burst.
##
## NEEDS: lib/kit.gd  lib/shake_camera.gd  lib/synth.gd  lib/kin_input.gd  shaders/backdrop.gdshader
## REUSE: copy the inner class `Player` and `Enemy`. The aim source is get_aim() (mouse, or right stick).

const ARENA := Rect2(-800, -500, 1600, 1000)

var player: Player
var cam: ShakeCamera2D
var enemies: Array[Enemy] = []
var bullets: Array = []   # [pos, vel, life]
var obstacles: Array[Rect2] = []
var score := 0
var wave := 0
var hud: Label
var _spawn_t := 1.0

func _ready() -> void:
	KinInput.setup()
	Kit.backdrop(self, 4, Color("#0b0820"), Color("#1c0f3d"), Color("#38e8ff"))
	var fill := Color("#221b55")
	var edge := Color("#38e8ff")
	Kit.platform(self, Rect2(ARENA.position.x - 40, ARENA.position.y - 40, ARENA.size.x + 80, 40), fill, edge)
	Kit.platform(self, Rect2(ARENA.position.x - 40, ARENA.end.y, ARENA.size.x + 80, 40), fill, edge)
	Kit.platform(self, Rect2(ARENA.position.x - 40, ARENA.position.y, 40, ARENA.size.y), fill, edge)
	Kit.platform(self, Rect2(ARENA.end.x, ARENA.position.y, 40, ARENA.size.y), fill, edge)
	for r in [Rect2(-300, -200, 120, 120), Rect2(180, 80, 160, 100), Rect2(-80, 250, 100, 100), Rect2(400, -300, 100, 160)]:
		Kit.platform(self, r, Color("#33206b"), Color("#ff5d8f"))
		obstacles.append(r)
	player = Player.new()
	player.demo = self
	add_child(player)
	cam = ShakeCamera2D.new()
	cam.target = player
	cam.follow_speed = 7.0
	cam.max_offset = Vector2(18, 14)
	add_child(cam)
	hud = Kit.hud_label(self, Vector2(18, 14), 16)

func _process(delta: float) -> void:
	# camera leans toward where you aim
	cam.follow_offset = (Kit.mouse(self) - player.global_position) * 0.18
	hud.text = "score %d    wave %d    enemies %d    dash %s" % [score, wave, enemies.size(), "ready" if player.dash_cd <= 0.0 else "%.1fs" % player.dash_cd]
	_spawn_t -= delta
	if _spawn_t <= 0.0 and enemies.size() < 10:
		_spawn_t = maxf(0.5, 2.0 - wave * 0.15)
		_spawn_enemy()
	_update_bullets(delta)
	queue_redraw()

func _spawn_enemy() -> void:
	wave = 1 + score / 8
	var e := Enemy.new()
	e.demo = self
	var side := randi() % 4
	var p := Vector2(randf_range(ARENA.position.x + 60, ARENA.end.x - 60), randf_range(ARENA.position.y + 60, ARENA.end.y - 60))
	match side:
		0: p.x = ARENA.position.x + 50
		1: p.x = ARENA.end.x - 50
		2: p.y = ARENA.position.y + 50
		3: p.y = ARENA.end.y - 50
	e.position = p
	e.speed = randf_range(110.0, 170.0) + wave * 8.0
	add_child(e)
	enemies.append(e)

func shoot(pos: Vector2, dir: Vector2) -> void:
	bullets.append([pos, dir * 1100.0, 0.8])

func _update_bullets(delta: float) -> void:
	for i in range(bullets.size() - 1, -1, -1):
		var b: Array = bullets[i]
		var step: Vector2 = b[1] * delta
		b[0] += step
		b[2] -= delta
		var dead: bool = b[2] <= 0.0 or not ARENA.has_point(b[0])
		for r in obstacles:
			if r.has_point(b[0]):
				dead = true
				Kit.burst(self, b[0], Color("#ff5d8f"), 5, 140.0, 0.25, 3.0, 0.0)
		if not dead:
			for e in enemies:
				if is_instance_valid(e) and e.position.distance_to(b[0]) < e.radius + 6.0:
					e.take_hit((b[1] as Vector2).normalized())
					dead = true
					break
		if dead:
			bullets.remove_at(i)

func enemy_died(e: Enemy) -> void:
	enemies.erase(e)
	score += 1

func _draw() -> void:
	for b in bullets:
		var p: Vector2 = b[0]
		var v: Vector2 = (b[1] as Vector2).normalized()
		draw_line(p - v * 26.0, p, Color("#ffd23f"), 5.0, true)
		draw_line(p - v * 12.0, p, Color.WHITE, 3.0, true)

func debug_state() -> Dictionary:
	return {"pos": player.global_position.round(), "enemies": enemies.size(), "score": score, "bullets": bullets.size()}

# =====================================================================================================
class Player extends CharacterBody2D:
	# ---- the feel -------------------------------------------------------------------------------
	const MAX_SPEED := 300.0
	const ACCEL := 2600.0
	const FRICTION := 2200.0
	const DASH_SPEED := 980.0
	const DASH_TIME := 0.16
	const DASH_COOLDOWN := 0.6
	const FIRE_RATE := 0.1         # seconds between shots
	const RECOIL := 60.0           # little shove backwards per shot
	# ---------------------------------------------------------------------------------------------
	var demo
	var aim := Vector2.RIGHT
	var dash_t := 0.0
	var dash_cd := 0.0
	var dash_dir := Vector2.RIGHT
	var fire_cd := 0.0
	var flash := 0.0
	var ghosts: Array = []   # [pos, life]
	var hp_flash := 0.0

	func _ready() -> void:
		var cs := CollisionShape2D.new()
		var sh := CircleShape2D.new()
		sh.radius = 17.0
		cs.shape = sh
		add_child(cs)
		motion_mode = CharacterBody2D.MOTION_MODE_FLOATING

	func get_aim() -> Vector2:
		var stick := Vector2(Input.get_joy_axis(0, JOY_AXIS_RIGHT_X), Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y))
		if stick.length() > 0.3:
			return stick.normalized()
		return (Kit.mouse(self) - global_position).normalized()

	func _physics_process(dt: float) -> void:
		var move := KinInput.move()
		aim = get_aim()
		dash_cd = maxf(0.0, dash_cd - dt)
		fire_cd = maxf(0.0, fire_cd - dt)
		flash = maxf(0.0, flash - dt * 8.0)
		hp_flash = maxf(0.0, hp_flash - dt)
		if dash_t > 0.0:
			dash_t -= dt
			velocity = dash_dir * DASH_SPEED
			ghosts.append([global_position, 0.28])
		else:
			if move != Vector2.ZERO:
				velocity = velocity.move_toward(move * MAX_SPEED, ACCEL * dt)
			else:
				velocity = velocity.move_toward(Vector2.ZERO, FRICTION * dt)
			if (Input.is_action_just_pressed("kin_dash") or Input.is_action_just_pressed("kin_jump")) and dash_cd <= 0.0:
				dash_dir = move if move != Vector2.ZERO else aim
				dash_t = DASH_TIME
				dash_cd = DASH_COOLDOWN
				Synth.play(self, "dash", -4.0)
				demo.cam.punch(0.03)
				Kit.burst(get_parent(), global_position, Color("#38e8ff"), 10, 200.0, 0.3, 3.0, 0.0, 40.0, -dash_dir)
		# shooting
		if Input.is_action_pressed("kin_fire") and fire_cd <= 0.0:
			fire_cd = FIRE_RATE
			var spread := randf_range(-0.04, 0.04)
			var d := aim.rotated(spread)
			var muzzle := global_position + aim * 26.0
			demo.shoot(muzzle, d)
			flash = 1.0
			velocity -= aim * RECOIL
			demo.cam.add_trauma(0.07)
			demo.cam.kick(-aim * 3.0)
			Synth.play(self, "shoot", -12.0, randf_range(0.9, 1.2))
			Kit.burst(get_parent(), muzzle, Color("#ffd23f"), 3, 220.0, 0.15, 2.5, 0.0, 25.0, aim)
		move_and_slide()
		for i in range(ghosts.size() - 1, -1, -1):
			ghosts[i][1] -= dt
			if ghosts[i][1] <= 0.0:
				ghosts.remove_at(i)

	func is_invulnerable() -> bool:
		return dash_t > 0.0

	func hurt(from: Vector2) -> void:
		if is_invulnerable() or hp_flash > 0.0:
			return
		hp_flash = 0.5
		velocity += (global_position - from).normalized() * 520.0
		demo.cam.add_trauma(0.5)
		Synth.play(self, "hit", -4.0)
		Kit.burst(get_parent(), global_position, Color("#ff5d8f"), 16, 300.0, 0.45, 4.0, 0.0)

	func _process(_dt: float) -> void:
		queue_redraw()

	func _draw() -> void:
		for g in ghosts:
			var a: float = g[1] / 0.28
			draw_circle(to_local(g[0]), 15.0 * a + 4.0, Color(0.22, 0.91, 1.0, 0.35 * a))
		var body := Color("#ffd23f") if hp_flash <= 0.0 or int(hp_flash * 20.0) % 2 == 0 else Color.WHITE
		draw_circle(Vector2.ZERO, 20.0, Color("#25103d"))
		draw_circle(Vector2.ZERO, 17.0, body)
		draw_circle(aim * 7.0 + Vector2(-4, -4).rotated(aim.angle()) * 0.0, 8.0, body.lightened(0.35))
		# gun
		var gun_len := 26.0 - flash * 5.0
		draw_line(aim * 10.0, aim * gun_len, Color("#25103d"), 10.0)
		draw_line(aim * 10.0, aim * gun_len, Color("#9aa6ff"), 6.0)
		if flash > 0.0:
			draw_circle(aim * (gun_len + 8.0), 9.0 * flash, Color(1, 0.9, 0.4, flash))
		# eyes look along the aim
		for s in [-1.0, 1.0]:
			var c := aim.rotated(s * 0.7) * 11.0
			draw_circle(c, 3.6, Color.WHITE)
			draw_circle(c + aim * 1.5, 1.8, Color("#25103d"))
		# aim line (faint)
		draw_line(aim * 40.0, aim * 120.0, Color(1, 1, 1, 0.12), 2.0)

class Enemy extends CharacterBody2D:
	var demo
	var speed := 140.0
	var radius := 16.0
	var hp := 3
	var flash := 0.0
	var _t := 0.0

	func _ready() -> void:
		var cs := CollisionShape2D.new()
		var sh := CircleShape2D.new()
		sh.radius = radius
		cs.shape = sh
		add_child(cs)
		motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
		collision_layer = 4
		collision_mask = 1
		_t = randf() * 10.0

	func take_hit(dir: Vector2) -> void:
		hp -= 1
		flash = 1.0
		velocity += dir * 260.0
		Synth.play(self, "hit", -10.0, randf_range(1.0, 1.4))
		Kit.burst(get_parent(), global_position, Color("#ff5d8f"), 6, 200.0, 0.3, 3.0, 0.0, 60.0, dir)
		demo.cam.add_trauma(0.1)
		if hp <= 0:
			Kit.burst(get_parent(), global_position, Color("#ff5d8f"), 22, 380.0, 0.55, 5.0, 0.0)
			Kit.ring(get_parent(), global_position, Color("#ffd23f"), 50.0, 0.25)
			Kit.pop_text(get_parent(), "+1", global_position + Vector2(0, -20), Color("#ffd23f"), 22)
			Synth.play(self, "boom", -10.0, 1.8)
			demo.cam.add_trauma(0.2)
			demo.enemy_died(self)
			queue_free()

	func _physics_process(dt: float) -> void:
		_t += dt
		flash = maxf(0.0, flash - dt * 6.0)
		var to: Vector2 = demo.player.global_position - global_position
		var want := to.normalized() * speed
		velocity = velocity.move_toward(want, 900.0 * dt)
		move_and_slide()
		if to.length() < radius + 20.0:
			demo.player.hurt(global_position)

	func _process(_dt: float) -> void:
		queue_redraw()

	func _draw() -> void:
		var wob := 1.0 + sin(_t * 9.0) * 0.06
		var col := Color("#ff5d8f").lerp(Color.WHITE, flash)
		draw_circle(Vector2.ZERO, radius * wob + 3.0, Color("#25103d"))
		draw_circle(Vector2.ZERO, radius * wob, col)
		var look: Vector2 = (demo.player.global_position - global_position).normalized()
		for s in [-1.0, 1.0]:
			var c := look.rotated(s * 0.55) * 7.0
			draw_circle(c, 4.0, Color.WHITE)
			draw_circle(c + look * 1.5, 2.0, Color("#25103d"))
