extends Node2D
## CAMERA LAB. The same level and the same runner, five different cameras. Press 1 to 5 and feel what changes:
##   1 LOCKED      camera is glued to the player. Honest, but every jolt of the player is a jolt of the screen
##   2 SMOOTH      camera chases with easing (exponential smoothing, frame-rate independent)
##   3 LOOK-AHEAD  smooth, plus it leans in the direction you run so you see what is coming
##   4 DEADZONE    the player can wander inside a box (shown in yellow) before the camera moves at all
##   5 SPEED-ZOOM  look-ahead, plus zoom out when fast and a look-down bias when falling
## Left mouse adds screen shake to compare how each camera carries it.
##
## NEEDS: lib/blob.gd  lib/kit.gd  lib/synth.gd  lib/kin_input.gd  shaders/backdrop.gdshader
## REUSE: the camera logic is the function `update_camera()`; it only needs a target position and velocity.

const MODES := ["1  LOCKED", "2  SMOOTH", "3  LOOK-AHEAD", "4  DEADZONE", "5  SPEED-ZOOM"]
var mode := 2
var cam: Camera2D
var player: Runner
var hud: Label
var overlay: Overlay
var trauma := 0.0
var _noise := FastNoiseLite.new()
var _t := 0.0
var _lead := Vector2.ZERO
var _zoom := 1.0
var _zoom_target := 1.0
var _cam_pos := Vector2.ZERO
var start := Vector2(100, 560)

func _ready() -> void:
	KinInput.setup()
	Kit.backdrop(self, 1, Color("#10104a"), Color("#6a2a9a"), Color("#ffd23f"))
	_noise.seed = 5
	_build_level()
	player = Runner.new()
	player.position = start
	add_child(player)
	cam = Camera2D.new()
	cam.position = start
	add_child(cam)
	cam.make_current()
	_cam_pos = start
	overlay = Overlay.new()
	overlay.demo = self
	overlay.z_index = 50
	add_child(overlay)
	hud = Kit.hud_label(self, Vector2(18, 14), 18)

func _build_level() -> void:
	var fill := Color("#2c2166")
	var edge := Color("#7fe8ff")
	Kit.platform(self, Rect2(-200, 600, 1800, 400), fill, edge)
	Kit.platform(self, Rect2(1700, 600, 500, 400), fill, edge)
	Kit.platform(self, Rect2(2300, 700, 700, 300), fill, edge)          # a drop
	Kit.platform(self, Rect2(3100, 600, 900, 400), fill, edge)
	# tower to climb
	for i in 8:
		Kit.platform(self, Rect2(4100 + (i % 2) * 260, 520 - i * 140, 200, 20), fill, Color("#ffd23f"))
	Kit.platform(self, Rect2(4000, -700, 700, 20), fill, Color("#7dff9b"))
	Kit.platform(self, Rect2(4700, 600, 800, 400), fill, edge)
	# hurdles on the first stretch
	for x in [500, 900, 1300]:
		Kit.platform(self, Rect2(x, 520, 60, 80), Color("#33206b"), Color("#ff5d8f"))

func update_camera(dt: float) -> void:
	var p := player.global_position + Vector2(0, -30)
	var v := player.velocity
	match mode:
		0:
			_cam_pos = p
			_lead = Vector2.ZERO
			_zoom_target = 1.0
		1:
			_cam_pos = _cam_pos.lerp(p, Kit.smooth(5.0, dt))
			_zoom_target = 1.0
		2:
			_lead = _lead.lerp(Vector2(v.x * 0.45, 0.0), Kit.smooth(2.5, dt))
			_cam_pos = _cam_pos.lerp(p + _lead, Kit.smooth(6.0, dt))
			_zoom_target = 1.0
		3:
			# only move when the player leaves the box; then move just enough to put them back on its edge
			var half := Vector2(110, 70)
			var d := p - _cam_pos
			var push := Vector2(maxf(absf(d.x) - half.x, 0.0) * signf(d.x), maxf(absf(d.y) - half.y, 0.0) * signf(d.y))
			_cam_pos += push * Kit.smooth(10.0, dt)
			_zoom_target = 1.0
		4:
			_lead = _lead.lerp(Vector2(v.x * 0.5, clampf(v.y * 0.25, -60.0, 220.0)), Kit.smooth(2.5, dt))
			_cam_pos = _cam_pos.lerp(p + _lead, Kit.smooth(6.0, dt))
			_zoom_target = lerpf(1.1, 0.72, clampf(v.length() / 650.0, 0.0, 1.0))
	_zoom = lerpf(_zoom, _zoom_target, Kit.smooth(3.0, dt))
	_t += dt
	trauma = maxf(0.0, trauma - dt * 1.6)
	var s := trauma * trauma
	cam.position = _cam_pos + Vector2(_noise.get_noise_2d(_t * 60.0, 0.0), _noise.get_noise_2d(0.0, _t * 60.0)) * 40.0 * s
	cam.rotation = _noise.get_noise_2d(_t * 50.0, 99.0) * 0.05 * s
	cam.zoom = Vector2(_zoom, _zoom)

func _process(delta: float) -> void:
	update_camera(delta)
	if player.global_position.y > 1400.0:
		player.global_position = start
		player.velocity = Vector2.ZERO
	hud.text = "camera: %s     (keys 1-5, click = shake)" % MODES[mode]

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and e.keycode >= KEY_1 and e.keycode <= KEY_5:
		mode = e.keycode - KEY_1
		Synth.play(self, "tick")
	elif e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		trauma = minf(1.0, trauma + 0.6)
		Synth.play(self, "hit", -4.0)

func debug_state() -> Dictionary:
	return {"mode": MODES[mode], "player": player.global_position.round(), "cam": cam.position.round(), "zoom": snappedf(_zoom, 0.01)}

class Overlay extends Node2D:
	var demo
	func _process(_dt: float) -> void:
		queue_redraw()
	func _draw() -> void:
		if demo.mode == 3:
			var c: Vector2 = demo._cam_pos
			draw_rect(Rect2(c - Vector2(110, 70), Vector2(220, 140)), Color(1, 0.85, 0.2, 0.9), false, 3.0)
		draw_circle(demo.cam.position, 4.0, Color(1, 1, 1, 0.5))

class Runner extends CharacterBody2D:
	const SPEED := 420.0
	const JUMP := 800.0
	const GRAV := 2100.0
	var blob: Blob
	var coyote := 0.0
	var buffer := 0.0
	var _was_floor := false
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
		floor_snap_length = 8.0
	func _physics_process(dt: float) -> void:
		var dir := Input.get_axis("kin_left", "kin_right")
		velocity.x = move_toward(velocity.x, dir * SPEED, (3200.0 if is_on_floor() else 1800.0) * dt)
		coyote = 0.1 if is_on_floor() else maxf(0.0, coyote - dt)
		buffer = 0.12 if Input.is_action_just_pressed("kin_jump") else maxf(0.0, buffer - dt)
		var g := GRAV * (1.5 if velocity.y > 0.0 else (1.0 if Input.is_action_pressed("kin_jump") else 2.4))
		velocity.y = minf(velocity.y + g * dt, 1100.0)
		if buffer > 0.0 and coyote > 0.0:
			velocity.y = -JUMP
			buffer = 0.0
			coyote = 0.0
			blob.punch(Vector2(-0.3, 0.4))
			Synth.play(self, "jump", -6.0)
		var vy := velocity.y
		move_and_slide()
		if is_on_floor() and not _was_floor:
			blob.punch(Vector2(0.4, -0.45) * clampf(vy / 900.0, 0.0, 1.0))
		_was_floor = is_on_floor()
		if absf(velocity.x) > 10.0:
			blob.look.x = signf(velocity.x)
		blob.look.y = clampf(velocity.y / 600.0, -1.0, 1.0)
