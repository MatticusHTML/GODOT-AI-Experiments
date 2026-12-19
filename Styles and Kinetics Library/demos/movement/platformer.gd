extends Node2D
## PLATFORMER FEEL. The classic recipe that makes a jump feel good instead of floaty or sticky:
##   coyote time   you may still jump a few frames after walking off a ledge
##   jump buffer   a jump pressed a few frames BEFORE landing still counts
##   variable jump let go of the button early = shorter hop
##   apex hang     a touch of low gravity at the top of the arc so you can aim the landing
##   fast fall     heavier gravity on the way down (snappy, not floaty)
##   squash/stretch on jump and landing, plus dust puffs
##
## NEEDS: lib/blob.gd  lib/kit.gd  lib/shake_camera.gd  lib/synth.gd  lib/kin_input.gd  shaders/backdrop.gdshader
## REUSE: copy the inner class `Player` (and lib/blob.gd if you want the blob). The numbers at the top of
## Player are the whole feel: change them and run again.

var player: Player
var cam: ShakeCamera2D
var hud: Label
var start := Vector2(120, 540)

func _ready() -> void:
	KinInput.setup()
	Kit.backdrop(self, 1, Color("#1a1048"), Color("#ff7a5c"), Color("#ffd23f"))
	_build_level()
	player = Player.new()
	player.position = start
	player.demo = self
	add_child(player)
	cam = ShakeCamera2D.new()
	cam.target = player
	cam.look_ahead = 140.0
	cam.follow_speed = 6.0
	cam.base_zoom = 1.2
	cam.position = start
	add_child(cam)
	player.cam = cam
	hud = Kit.hud_label(self, Vector2(18, 14), 15)

func _build_level() -> void:
	var fill := Color("#2c2166")
	var edge := Color("#7fe8ff")
	# ground with a few gaps (the small one is great for testing coyote time)
	for seg in [[-200, 900], [1020, 1500], [1560, 2300], [2420, 3300]]:
		Kit.platform(self, Rect2(seg[0], 600, seg[1] - seg[0], 200), fill, edge)
	var plats := [[330, 470, 160], [560, 380, 140], [800, 300, 140], [1100, 450, 200], [1300, 340, 120], [1650, 450, 160],
		[1900, 360, 160], [2150, 280, 160], [2500, 470, 200], [2700, 380, 160], [2950, 300, 140]]
	for p in plats:
		Kit.platform(self, Rect2(p[0], p[1], p[2], 18), fill, Color("#ffd23f"))
	Kit.platform(self, Rect2(3300, 200, 60, 600), fill, edge)  # end wall
	Kit.label(self, "coyote gap  >", Vector2(1380, 540), 16, Color(1, 1, 1, 0.5))
	Kit.label(self, "try jumping a hair after leaving the edge", Vector2(1300, 565), 13, Color(1, 1, 1, 0.4))

func _process(_delta: float) -> void:
	if player.global_position.y > 1100.0:
		player.respawn(start)
	hud.text = player.status_text()

func debug_state() -> Dictionary:
	return {"pos": player.global_position.round(), "vel": player.velocity.round(), "coyote": snappedf(player.coyote, 0.01),
		"buffer": snappedf(player.buffer, 0.01), "floor": player.is_on_floor(), "jumps": player.jumps}

# =====================================================================================================
class Player extends CharacterBody2D:
	# ---- THE FEEL: tune these -------------------------------------------------------------------
	const RUN_SPEED := 340.0
	const GROUND_ACCEL := 3000.0
	const GROUND_DECEL := 2800.0
	const AIR_ACCEL := 1900.0
	const AIR_DECEL := 900.0
	const TURN_BOOST := 1.8        # extra accel when reversing, so turning is crisp
	const JUMP_SPEED := 760.0
	const GRAVITY := 1950.0
	const FALL_MULT := 1.55        # heavier on the way down
	const CUT_MULT := 2.6          # extra gravity when the jump button is released early
	const APEX_SPEED := 110.0      # below this vertical speed (and holding jump) we hang a little
	const APEX_MULT := 0.55
	const MAX_FALL := 1050.0
	const COYOTE_TIME := 0.11
	const BUFFER_TIME := 0.13
	# ---------------------------------------------------------------------------------------------
	var demo: Node2D
	var cam: ShakeCamera2D
	var blob: Blob
	var coyote := 0.0
	var buffer := 0.0
	var forgiving := true
	var show_timers := true
	var jumps := 0
	var _was_floor := false
	var _last_vy := 0.0
	var _dust_t := 0.0

	func _ready() -> void:
		var cs := CollisionShape2D.new()
		var sh := RectangleShape2D.new()
		sh.size = Vector2(28, 42)
		cs.shape = sh
		cs.position = Vector2(0, -21)
		add_child(cs)
		blob = Blob.new()
		blob.size = Vector2(36, 44)
		add_child(blob)
		floor_snap_length = 8.0

	func respawn(pos: Vector2) -> void:
		global_position = pos
		velocity = Vector2.ZERO
		Synth.play(self, "zap", -6.0)
		Kit.burst(get_parent(), pos + Vector2(0, -20), Color("#ffd23f"), 20, 300.0, 0.5, 4.0, 200.0, 180.0)

	func _unhandled_input(e: InputEvent) -> void:
		if e is InputEventKey and e.pressed and not e.echo:
			if e.keycode == KEY_Q:
				forgiving = not forgiving
			elif e.keycode == KEY_T:
				show_timers = not show_timers

	func _physics_process(dt: float) -> void:
		var dir := Input.get_axis("kin_left", "kin_right")
		var on_floor := is_on_floor()
		# --- horizontal movement
		var accel := 0.0
		if dir != 0.0:
			accel = GROUND_ACCEL if on_floor else AIR_ACCEL
			if signf(dir) != signf(velocity.x) and absf(velocity.x) > 20.0:
				accel *= TURN_BOOST
		else:
			accel = GROUND_DECEL if on_floor else AIR_DECEL
		velocity.x = move_toward(velocity.x, dir * RUN_SPEED, accel * dt)
		# --- timers (coyote and buffer are what make jumps feel forgiving)
		if on_floor:
			coyote = COYOTE_TIME
		else:
			coyote = maxf(0.0, coyote - dt)
		if Input.is_action_just_pressed("kin_jump"):
			buffer = BUFFER_TIME
		else:
			buffer = maxf(0.0, buffer - dt)
		# --- gravity
		var g := GRAVITY
		var held := Input.is_action_pressed("kin_jump")
		if velocity.y > 0.0:
			g *= FALL_MULT
		elif not held:
			g *= CUT_MULT
		if held and absf(velocity.y) < APEX_SPEED:
			g *= APEX_MULT
		velocity.y = minf(velocity.y + g * dt, MAX_FALL)
		# --- jump
		var can_jump := (coyote > 0.0) if forgiving else on_floor
		var want_jump := (buffer > 0.0) if forgiving else Input.is_action_just_pressed("kin_jump")
		if want_jump and can_jump:
			velocity.y = -JUMP_SPEED
			coyote = 0.0
			buffer = 0.0
			jumps += 1
			blob.punch(Vector2(-0.35, 0.45))
			Synth.play(self, "jump", -4.0)
			Kit.burst(get_parent(), global_position, Color(1, 1, 1, 0.8), 8, 160.0, 0.35, 3.0, 300.0, 70.0, Vector2.UP)
		_last_vy = velocity.y
		move_and_slide()
		# --- landing
		if is_on_floor() and not _was_floor:
			var impact := clampf(_last_vy / 900.0, 0.0, 1.0)
			blob.punch(Vector2(0.5, -0.55) * impact)
			if impact > 0.25:
				Synth.play(self, "land", -8.0 + 6.0 * impact)
				Kit.burst(get_parent(), global_position, Color(1, 1, 1, 0.7), int(6 + 10 * impact), 200.0, 0.4, 3.5, 200.0, 80.0)
				if impact > 0.7:
					cam.add_trauma(0.18)
		_was_floor = is_on_floor()
		# --- looks
		if absf(velocity.x) > 10.0:
			blob.look.x = signf(velocity.x)
		blob.look.y = clampf(velocity.y / 600.0, -1.0, 1.0)
		if is_on_floor():
			blob.stretch = Vector2(0.06, -0.06) * absf(velocity.x) / RUN_SPEED
			_dust_t -= dt
			if absf(velocity.x) > RUN_SPEED * 0.8 and _dust_t <= 0.0:
				_dust_t = 0.12
				Kit.burst(get_parent(), global_position + Vector2(-signf(velocity.x) * 10, 0), Color(1, 1, 1, 0.5), 2, 60.0, 0.3, 2.5, 0.0, 40.0, Vector2(-signf(velocity.x), -0.3))
		else:
			blob.stretch = Vector2(-0.14, 0.14) * clampf(absf(velocity.y) / 800.0, 0.0, 1.0)

	func status_text() -> String:
		return "forgiveness (coyote + buffer): %s   [Q]\ncoyote %.2fs   buffer %.2fs   speed %d" % ["ON" if forgiving else "OFF", coyote, buffer, int(velocity.length())]

	func _process(_dt: float) -> void:
		queue_redraw()

	func _draw() -> void:
		if not show_timers:
			return
		# tiny debug bars above the head
		var w := 40.0
		draw_rect(Rect2(-w / 2.0, -70, w, 4), Color(0, 0, 0, 0.5))
		draw_rect(Rect2(-w / 2.0, -70, w * coyote / COYOTE_TIME, 4), Color("#7dff9b"))
		draw_rect(Rect2(-w / 2.0, -64, w, 4), Color(0, 0, 0, 0.5))
		draw_rect(Rect2(-w / 2.0, -64, w * buffer / BUFFER_TIME, 4), Color("#ff5d8f"))
