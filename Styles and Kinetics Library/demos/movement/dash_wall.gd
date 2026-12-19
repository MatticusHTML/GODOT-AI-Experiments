extends Node2D
## DASH + WALL-RUN. Celeste-style tools:
##   air dash   8 directions, a short burst with no gravity, one per air time (touch ground or a wall to refill)
##   afterimage a fading ghost trail makes the dash readable and gorgeous
##   wall slide hold toward a wall while falling and you slow down
##   wall jump  kicks you away from the wall, with a brief steering lock so it does what you meant
##   wall run   hold toward the wall + UP to run up it, until your stamina bar runs out
## Everything is a small state machine: GROUND, AIR, DASH, WALL (slide/run).
##
## NEEDS: lib/blob.gd  lib/kit.gd  lib/shake_camera.gd  lib/synth.gd  lib/kin_input.gd  shaders/backdrop.gdshader
## REUSE: copy the inner class `Player`.

var player: Player
var cam: ShakeCamera2D
var hud: Label
var start := Vector2(100, 560)

func _ready() -> void:
	KinInput.setup()
	Kit.backdrop(self, 0, Color("#07051f"), Color("#7a1a8c"), Color("#ff3d8b"))
	_build_level()
	player = Player.new()
	player.position = start
	player.demo = self
	add_child(player)
	cam = ShakeCamera2D.new()
	cam.target = player
	cam.follow_speed = 7.0
	cam.look_ahead = 100.0
	cam.position = start
	cam.base_zoom = 0.9
	add_child(cam)
	hud = Kit.hud_label(self, Vector2(18, 14), 15)

func _build_level() -> void:
	var fill := Color("#241a5a")
	var edge := Color("#ff3d8b")
	Kit.platform(self, Rect2(-300, 600, 1300, 300), fill, Color("#38e8ff"))        # floor
	Kit.platform(self, Rect2(-360, -900, 60, 1800), fill, edge)                    # far left wall
	# two tall walls form a shaft you can zig-zag up
	Kit.platform(self, Rect2(300, -500, 60, 1100), fill, edge)
	Kit.platform(self, Rect2(560, -300, 60, 900), fill, edge)
	Kit.platform(self, Rect2(820, -700, 60, 1300), fill, edge)
	# ledges at the top and a dash-gap
	Kit.platform(self, Rect2(620, -520, 160, 24), fill, Color("#ffd23f"))
	Kit.platform(self, Rect2(1050, -560, 200, 24), fill, Color("#ffd23f"))
	Kit.platform(self, Rect2(1500, -620, 200, 24), fill, Color("#ffd23f"))
	Kit.platform(self, Rect2(1950, -560, 400, 24), fill, Color("#7dff9b"))
	Kit.platform(self, Rect2(1000, 600, 1500, 300), fill, Color("#38e8ff"))
	Kit.label(self, "dash across the gaps ->", Vector2(900, -620), 16, Color(1, 1, 1, 0.5))
	Kit.label(self, "hold toward the wall + W to run up", Vector2(190, 380), 15, Color(1, 1, 1, 0.55))

func _process(_dt: float) -> void:
	if player.global_position.y > 1200.0:
		player.global_position = start
		player.velocity = Vector2.ZERO
	hud.text = "dashes %d   stamina %s   state %s" % [1 if player.can_dash else 0, "#".repeat(int(player.stamina * 12.0)), player.state_name()]

func debug_state() -> Dictionary:
	return {"pos": player.global_position.round(), "vel": player.velocity.round(), "state": player.state_name(), "stamina": snappedf(player.stamina, 0.01), "dash": player.can_dash}

# =====================================================================================================
class Player extends CharacterBody2D:
	# ---- the feel -------------------------------------------------------------------------------
	const RUN_SPEED := 330.0
	const GROUND_ACCEL := 3200.0
	const AIR_ACCEL := 1900.0
	const GRAVITY := 1950.0
	const FALL_MULT := 1.35
	const JUMP_SPEED := 740.0
	const MAX_FALL := 950.0
	const DASH_SPEED := 820.0
	const DASH_TIME := 0.17
	const DASH_END_KEEP := 0.45      # fraction of dash speed kept when it ends
	const WALL_SLIDE_SPEED := 130.0
	const WALL_JUMP_X := 420.0
	const WALL_JUMP_Y := 700.0
	const WALL_LOCK := 0.16          # steering is disabled this long after a wall jump
	const WALL_RUN_SPEED := 290.0
	const STAMINA_TIME := 1.2        # seconds of wall running
	const COYOTE := 0.1
	const BUFFER := 0.12
	# ---------------------------------------------------------------------------------------------
	enum S { GROUND, AIR, DASH, WALL }
	var demo
	var blob: Blob
	var state := S.AIR
	var can_dash := true
	var dash_t := 0.0
	var dash_dir := Vector2.RIGHT
	var stamina := 1.0
	var lock_t := 0.0
	var coyote := 0.0
	var buffer := 0.0
	var wall_dir := 0.0          # -1 wall on the left, +1 on the right
	var wall_coyote := 0.0
	var wall_running := false
	var ghosts: Array = []       # [pos, life, facing]
	var _last_vy := 0.0
	var _was_floor := false
	var _ghost_t := 0.0

	func _ready() -> void:
		var cs := CollisionShape2D.new()
		var sh := RectangleShape2D.new()
		sh.size = Vector2(26, 40)
		cs.shape = sh
		cs.position = Vector2(0, -20)
		add_child(cs)
		blob = Blob.new()
		blob.color = Color("#ff5d8f")
		blob.size = Vector2(34, 42)
		add_child(blob)
		floor_snap_length = 6.0

	func state_name() -> String:
		if state == S.WALL:
			return "WALL-RUN" if wall_running else "WALL-SLIDE"
		return S.keys()[state]

	func _physics_process(dt: float) -> void:
		var dir := Input.get_axis("kin_left", "kin_right")
		var up := Input.get_action_strength("kin_up")
		var on_floor := is_on_floor()
		lock_t = maxf(0.0, lock_t - dt)
		wall_coyote = maxf(0.0, wall_coyote - dt)
		coyote = COYOTE if on_floor else maxf(0.0, coyote - dt)
		buffer = BUFFER if Input.is_action_just_pressed("kin_jump") else maxf(0.0, buffer - dt)
		if on_floor:
			can_dash = true
			stamina = 1.0
		# --- wall detection: only counts while we push toward the wall
		var on_wall := is_on_wall() and (not on_floor or up > 0.0)
		var wn := get_wall_normal() if on_wall else Vector2.ZERO
		if on_wall:
			wall_dir = -signf(wn.x)
			wall_coyote = 0.1
		var pushing := on_wall and signf(dir) == wall_dir and dir != 0.0
		wall_running = false
		# --- dash start
		if Input.is_action_just_pressed("kin_dash") and can_dash and state != S.DASH:
			var d := KinInput.move()
			if d == Vector2.ZERO:
				d = Vector2(blob.look.x if blob.look.x != 0.0 else 1.0, 0.0)
			dash_dir = d.normalized()
			dash_t = DASH_TIME
			can_dash = false
			state = S.DASH
			demo.cam.add_trauma(0.22)
			demo.cam.punch(0.05)
			Synth.play(self, "dash", -2.0)
			blob.punch(Vector2(0.3, -0.25))
			Kit.burst(get_parent(), global_position + Vector2(0, -20), Color("#ff5d8f"), 14, 300.0, 0.35, 4.0, 0.0, 40.0, -dash_dir)
		if state == S.DASH:
			dash_t -= dt
			velocity = dash_dir * DASH_SPEED
			_ghost_t -= dt
			if _ghost_t <= 0.0:
				_ghost_t = 0.025
				ghosts.append([global_position, 0.35, blob.look.x])
			if dash_t <= 0.0:
				velocity *= DASH_END_KEEP
				state = S.GROUND if on_floor else S.AIR
		else:
			# --- horizontal
			if lock_t <= 0.0:
				var accel := GROUND_ACCEL if on_floor else AIR_ACCEL
				velocity.x = move_toward(velocity.x, dir * RUN_SPEED, accel * dt)
			# --- wall states
			if pushing and velocity.y >= -50.0 or (pushing and up > 0.0 and stamina > 0.0):
				state = S.WALL
				if up > 0.0 and stamina > 0.0:
					wall_running = true
					stamina = maxf(0.0, stamina - dt / STAMINA_TIME)
					velocity.y = -WALL_RUN_SPEED
					if randf() < 0.5:
						Kit.burst(get_parent(), global_position + Vector2(wall_dir * 12.0, -24.0), Color("#ffd23f"), 1, 60.0, 0.25, 2.5, 100.0, 30.0)
				else:
					velocity.y = minf(velocity.y + GRAVITY * 0.35 * dt, WALL_SLIDE_SPEED)
				can_dash = true
			else:
				state = S.GROUND if on_floor else S.AIR
				var g := GRAVITY
				if velocity.y > 0.0:
					g *= FALL_MULT
				elif not Input.is_action_pressed("kin_jump"):
					g *= 2.2
				velocity.y = minf(velocity.y + g * dt, MAX_FALL)
			# --- jumps
			if buffer > 0.0:
				if coyote > 0.0:
					velocity.y = -JUMP_SPEED
					buffer = 0.0
					coyote = 0.0
					blob.punch(Vector2(-0.3, 0.4))
					Synth.play(self, "jump", -4.0)
					Kit.burst(get_parent(), global_position, Color(1, 1, 1, 0.7), 8, 160.0, 0.35, 3.0, 300.0, 70.0)
				elif state == S.WALL or wall_coyote > 0.0:
					velocity = Vector2(-wall_dir * WALL_JUMP_X, -WALL_JUMP_Y)
					lock_t = WALL_LOCK
					buffer = 0.0
					stamina = minf(1.0, stamina + 0.35)
					state = S.AIR
					blob.punch(Vector2(-0.3, 0.4))
					demo.cam.add_trauma(0.12)
					Synth.play(self, "jump", -2.0, 1.2)
					Kit.burst(get_parent(), global_position + Vector2(wall_dir * 12.0, -20.0), Color(1, 1, 1, 0.8), 10, 200.0, 0.35, 3.0, 200.0, 60.0, Vector2(-wall_dir, -0.3))
		_last_vy = velocity.y
		move_and_slide()
		if is_on_floor() and not _was_floor:
			var k := clampf(_last_vy / 900.0, 0.0, 1.0)
			blob.punch(Vector2(0.5, -0.5) * k)
			if k > 0.3:
				Synth.play(self, "land", -8.0)
				Kit.burst(get_parent(), global_position, Color(1, 1, 1, 0.7), int(6 + 8 * k), 200.0, 0.4, 3.5, 200.0, 80.0)
		_was_floor = is_on_floor()
		for i in range(ghosts.size() - 1, -1, -1):
			ghosts[i][1] -= dt
			if ghosts[i][1] <= 0.0:
				ghosts.remove_at(i)
		# looks
		if state == S.WALL:
			blob.look.x = wall_dir
		elif absf(velocity.x) > 10.0:
			blob.look.x = signf(velocity.x)
		blob.look.y = clampf(velocity.y / 600.0, -1.0, 1.0)
		blob.color = Color("#ff5d8f") if can_dash else Color("#7a8cff")   # blue = no dash left, like Celeste's hair
		if state == S.DASH:
			blob.stretch = Vector2(0.15, -0.12) if absf(dash_dir.x) > 0.5 else Vector2(-0.15, 0.2)
		else:
			blob.stretch = Vector2(-0.1, 0.1) * clampf(absf(velocity.y) / 800.0, 0.0, 1.0)

	func _process(_dt: float) -> void:
		queue_redraw()

	func _draw() -> void:
		for g in ghosts:
			var a: float = g[1] / 0.35
			var p: Vector2 = to_local(g[0])
			draw_rect(Rect2(p + Vector2(-15, -40), Vector2(30, 40)), Color(1.0, 0.36, 0.56, 0.4 * a))
