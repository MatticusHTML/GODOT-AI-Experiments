extends Node2D
## LOW-GRAVITY FLOATY. Moon-style movement: weak gravity, long arcs, strong steering in the air.
## Lessons: (1) lower gravity needs a HIGHER jump speed or you never leave the ground, (2) air control
## has to be generous or it feels like ice, (3) a "hold to float" glide gives the player a reason to
## hold the button, (4) a quick air boost with a cooldown makes big gaps fun instead of scary.
## Press [ and ] to change gravity live and feel the difference.
##
## NEEDS: lib/blob.gd  lib/kit.gd  lib/shake_camera.gd  lib/synth.gd  lib/kin_input.gd  shaders/backdrop.gdshader
## REUSE: copy the inner class `Player`.

var player: Player
var cam: ShakeCamera2D
var hud: Label
var orbs: Array[Node2D] = []
var collected := 0
var gravity_scale := 1.0
var start := Vector2(-200, 380)

func _ready() -> void:
	KinInput.setup()
	Kit.backdrop(self, 2, Color("#050520"), Color("#1a0a4a"), Color("#6a5cff"))
	_build_level()
	player = Player.new()
	player.position = start
	player.demo = self
	add_child(player)
	cam = ShakeCamera2D.new()
	cam.target = player
	cam.look_ahead = 220.0
	cam.follow_speed = 3.5
	cam.position = start
	cam.base_zoom = 0.9
	add_child(cam)
	player.cam = cam
	hud = Kit.hud_label(self, Vector2(18, 14), 15)

func _build_level() -> void:
	var fill := Color("#2a2a66")
	var edge := Color("#9d8cff")
	# floating rock islands: [x, y, w]
	var islands := [[-400, 440, 420], [150, 360, 200], [520, 250, 160], [850, 380, 240], [1250, 200, 180], [1550, 420, 300],
		[1950, 260, 180], [2300, 120, 160], [2600, 330, 320], [3050, 200, 200], [3400, 400, 400]]
	for i in islands:
		Kit.platform(self, Rect2(i[0], i[1], i[2], 40), fill, edge)
		# rubble underneath
		Kit.poly_body(self, PackedVector2Array([Vector2(i[0] + 20, i[1] + 40), Vector2(i[0] + i[2] - 20, i[1] + 40), Vector2(i[0] + i[2] * 0.5, i[1] + 40 + i[2] * 0.25)]), fill.darkened(0.2), edge.darkened(0.3))
	# orbs to collect
	var spots := [Vector2(250, 250), Vector2(600, 120), Vector2(980, 180), Vector2(1340, 60), Vector2(1700, 200), Vector2(2050, 80),
		Vector2(2380, -60), Vector2(2760, 120), Vector2(3150, 40), Vector2(3550, 220), Vector2(700, -100), Vector2(1500, -140), Vector2(2900, -140)]
	for s in spots:
		var o := Orb.new()
		o.position = s
		add_child(o)
		orbs.append(o)

func _process(_dt: float) -> void:
	for o in orbs.duplicate():
		if is_instance_valid(o) and o.global_position.distance_to(player.global_position) < 34.0:
			orbs.erase(o)
			collected += 1
			Synth.play(self, "pickup", -4.0, 1.0 + collected * 0.05)
			Kit.burst(self, o.global_position, Color("#7dffe9"), 14, 260.0, 0.5, 3.5, 0.0)
			Kit.ring(self, o.global_position, Color("#7dffe9"), 48.0, 0.3)
			Kit.pop_text(self, "%d/13" % collected, o.global_position + Vector2(0, -20), Color("#7dffe9"), 20)
			o.queue_free()
	if player.global_position.y > 1300.0:
		player.global_position = start
		player.velocity = Vector2.ZERO
	hud.text = "gravity x%.2f   [ ] to change      orbs %d/13      %s" % [gravity_scale, collected, "FLOATING" if player.floating else ""]

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo:
		if e.keycode == KEY_BRACKETLEFT:
			gravity_scale = maxf(0.25, gravity_scale - 0.25)
		elif e.keycode == KEY_BRACKETRIGHT:
			gravity_scale = minf(3.0, gravity_scale + 0.25)

func debug_state() -> Dictionary:
	return {"pos": player.global_position.round(), "vel": player.velocity.round(), "floor": player.is_on_floor(), "orbs": collected}

class Orb extends Node2D:
	var t := 0.0
	func _process(dt: float) -> void:
		t += dt
		queue_redraw()
	func _draw() -> void:
		var r := 11.0 + sin(t * 4.0) * 2.0
		draw_circle(Vector2(0, sin(t * 2.0) * 6.0), r + 6.0, Color(0.49, 1.0, 0.91, 0.18))
		draw_circle(Vector2(0, sin(t * 2.0) * 6.0), r, Color("#7dffe9"))
		draw_circle(Vector2(-3, sin(t * 2.0) * 6.0 - 3), 3.0, Color.WHITE)

# =====================================================================================================
class Player extends CharacterBody2D:
	# ---- the feel -------------------------------------------------------------------------------
	const RUN_SPEED := 300.0
	const GROUND_ACCEL := 2200.0
	const AIR_ACCEL := 1500.0       # strong steering in the air: the key to "floaty but controllable"
	const AIR_DRAG := 0.35          # horizontal speed slowly bleeds off in the air
	const JUMP_SPEED := 640.0
	const BASE_GRAVITY := 1000.0    # compare with ~2000 in a normal platformer
	const FLOAT_GRAVITY_MULT := 0.22  # while holding jump and falling
	const BOOST_SPEED := 520.0
	const BOOST_COOLDOWN := 0.9
	# ---------------------------------------------------------------------------------------------
	var demo
	var cam: ShakeCamera2D
	var blob: Blob
	var floating := false
	var boost_cd := 0.0
	var coyote := 0.0
	var buffer := 0.0
	var _was_floor := false
	var _last_vy := 0.0

	func _ready() -> void:
		var cs := CollisionShape2D.new()
		var sh := RectangleShape2D.new()
		sh.size = Vector2(28, 42)
		cs.shape = sh
		cs.position = Vector2(0, -21)
		add_child(cs)
		blob = Blob.new()
		blob.color = Color("#7dffe9")
		blob.size = Vector2(36, 44)
		add_child(blob)
		floor_snap_length = 6.0

	func _physics_process(dt: float) -> void:
		var dir := Input.get_axis("kin_left", "kin_right")
		var grav: float = BASE_GRAVITY * demo.gravity_scale
		var on_floor := is_on_floor()
		boost_cd = maxf(0.0, boost_cd - dt)
		coyote = 0.12 if on_floor else maxf(0.0, coyote - dt)
		buffer = 0.12 if Input.is_action_just_pressed("kin_jump") else maxf(0.0, buffer - dt)
		# horizontal
		var accel := GROUND_ACCEL if on_floor else AIR_ACCEL
		velocity.x = move_toward(velocity.x, dir * RUN_SPEED, accel * dt)
		if not on_floor and dir == 0.0:
			velocity.x *= 1.0 - AIR_DRAG * dt
		# jump (a hop; the arc is long because gravity is weak)
		if buffer > 0.0 and coyote > 0.0:
			velocity.y = -JUMP_SPEED
			buffer = 0.0
			coyote = 0.0
			blob.punch(Vector2(-0.3, 0.4))
			Synth.play(self, "jump", -6.0, 0.8)
			Kit.burst(get_parent(), global_position, Color(1, 1, 1, 0.6), 8, 150.0, 0.5, 3.0, 100.0, 80.0)
		# gravity, with a glide when you hold the button on the way down
		floating = Input.is_action_pressed("kin_jump") and velocity.y > 0.0 and not on_floor
		var g := grav * (FLOAT_GRAVITY_MULT if floating else 1.0)
		velocity.y = minf(velocity.y + g * dt, 700.0 if not floating else 140.0)
		# air boost
		if Input.is_action_just_pressed("kin_dash") and boost_cd <= 0.0 and not on_floor:
			var d := KinInput.move()
			if d == Vector2.ZERO:
				d = Vector2(signf(blob.look.x), -0.2)
			velocity = d.normalized() * BOOST_SPEED + Vector2(0, -60)
			boost_cd = BOOST_COOLDOWN
			cam.add_trauma(0.15)
			cam.punch(0.04)
			Synth.play(self, "whoosh", -4.0, 1.4)
			Kit.burst(get_parent(), global_position + Vector2(0, -20), Color("#7dffe9"), 18, 260.0, 0.5, 4.0, 0.0, 40.0, -d)
		_last_vy = velocity.y
		move_and_slide()
		if is_on_floor() and not _was_floor:
			var k := clampf(_last_vy / 700.0, 0.0, 1.0)
			blob.punch(Vector2(0.4, -0.45) * k)
			Kit.burst(get_parent(), global_position, Color(1, 1, 1, 0.5), int(4 + 8 * k), 160.0, 0.6, 3.5, 60.0, 80.0)
			if k > 0.3:
				Synth.play(self, "land", -10.0, 0.7)
		_was_floor = is_on_floor()
		if absf(velocity.x) > 10.0:
			blob.look.x = signf(velocity.x)
		blob.look.y = clampf(velocity.y / 500.0, -1.0, 1.0)
		blob.stretch = Vector2(-0.08, 0.08) * clampf(absf(velocity.y) / 600.0, 0.0, 1.0) if not on_floor else Vector2.ZERO
		if floating:
			blob.stretch = Vector2(0.15, -0.1)   # umbrella-ish puff while gliding
			if randf() < 0.3:
				Kit.burst(get_parent(), global_position + Vector2(0, -44), Color(0.49, 1.0, 0.91, 0.5), 1, 40.0, 0.5, 2.5, -40.0, 30.0)
