extends Node2D
## Lambda animation viewer: click a button or use the keys to watch every animation.
##   Left/Right walk   Down crouch   Up jump   B block (hold)
##   J jab  K uppercut  L kick  U sweep  I psi bolt  O tech drone  H hit  N ko  V victory
##   Space pause   , and . step a frame   slider = speed   checkbox = flip

const LambdaFrames := preload("res://scripts/lambda_frames.gd")

const FLOOR_Y := 590.0
const WALL_L := 260.0
const WALL_R := 1240.0
const WALK_SPEED := 230.0
const GRAVITY := 2600.0
const JUMP_V := 950.0
const PROJECTILE_SPEED := 760.0

const BUTTONS := [
	"idle", "walk_forward", "walk_back", "crouch", "jump", "block", "jab", "uppercut", "kick",
	"sweep", "psi_bolt", "tech_drone", "hit", "ko", "victory",
]
const HOTKEYS := {
	KEY_J: "jab", KEY_K: "uppercut", KEY_L: "kick", KEY_U: "sweep", KEY_I: "psi_bolt",
	KEY_O: "tech_drone", KEY_H: "hit", KEY_N: "ko", KEY_V: "victory",
}
const LOOPING := ["idle", "walk_forward", "walk_back"]

var manifest: Dictionary = {}
var set_root := LambdaFrames.V2
var frames: SpriteFrames
var spr: AnimatedSprite2D
var fx_layer: Node2D
var additive := CanvasItemMaterial.new()
var projectiles: Array = []

var state := ""            # animation currently chosen
var busy := false          # a one-shot is playing; input is ignored until it ends
var forced := ""           # a looping animation chosen with a button, kept until a key is pressed
var hold_timer := 0.0
var facing := 1
var paused := false
var was_playing := false
var air := false
var air_t := 0.0
var air_vy := 0.0
var jump_h := 0.0
var fired := false

var info_label: Label
var speed_label: Label


func _ready() -> void:
	additive.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	spr = AnimatedSprite2D.new()
	spr.centered = false
	_load_set(LambdaFrames.V2)
	spr.position = Vector2(760, FLOOR_Y)
	add_child(spr)
	fx_layer = Node2D.new()
	add_child(fx_layer)
	spr.animation_finished.connect(_on_finished)
	spr.frame_changed.connect(_on_frame_changed)
	_build_ui()
	_set_loop("idle")


# ---------------------------------------------------------------- frame sets (v2 current, v1 first pass)

func _load_set(root: String) -> void:
	set_root = root
	manifest = LambdaFrames.read_manifest(root)
	frames = LambdaFrames.build(manifest, root)
	var meta: Dictionary = manifest.get("_meta", {})
	spr.offset = -Vector2(float(meta.get("pivot_x", 224)), float(meta.get("baseline_y", 416)))
	spr.sprite_frames = frames
	state = ""
	busy = false
	if spr.is_inside_tree():
		_set_loop("idle")


func _on_version(on: bool) -> void:
	_load_set(LambdaFrames.V1 if on else LambdaFrames.V2)


# ---------------------------------------------------------------- animation control

func has_anim(anim: String) -> bool:
	return frames != null and frames.has_animation(anim)


func play_anim(anim: String) -> void:
	## Used by buttons, hotkeys and the smoke test.
	if not has_anim(anim):
		return
	_end_air()
	paused = false
	hold_timer = 0.0
	if anim in LOOPING:
		forced = anim
		busy = false
		state = ""
		_set_loop(anim)
	else:
		forced = ""
		busy = true
		state = anim
		fired = false
		spr.play(anim)


func _set_loop(anim: String) -> void:
	if state != anim and has_anim(anim):
		state = anim
		spr.play(anim)


func _hold(anim: String) -> void:
	_set_loop(anim)   # block and crouch are one-shots that simply stay on their last frame


func _on_finished() -> void:
	if state == "ko":
		return   # she stays down
	if state in ["crouch", "block"] and not busy:
		return
	busy = false
	hold_timer = 0.12
	if state == "victory":
		hold_timer = 0.8
	state = ""


const STRIKE_FRAMES := {"jab": 1, "uppercut": 3, "kick": 2, "sweep": 2}
var follow_fx: AnimatedSprite2D = null
var follow_anim := ""


func _on_frame_changed() -> void:
	if spr.animation == "psi_bolt" and spr.frame == 5 and not fired:
		fired = true
		_spawn_projectile()
	if STRIKE_FRAMES.has(spr.animation) and spr.frame == STRIKE_FRAMES[spr.animation]:
		_spawn_melee_impact(spr.animation)


func _fx_sprite(anim: String, scale_f: float) -> AnimatedSprite2D:
	var e := AnimatedSprite2D.new()
	e.sprite_frames = frames
	e.material = additive
	e.scale = Vector2(scale_f, scale_f)
	e.centered = false
	fx_layer.add_child(e)
	return e


## Effect frames are placed so that their measured light centre sits exactly on the point.
func _place_fx(e: AnimatedSprite2D, anim: String, point: Vector2) -> void:
	var c := _fx_c(anim, e.frame)
	e.position = point - c * e.scale.x


func _fx_c(anim: String, frame: int) -> Vector2:
	var c := LambdaFrames.fx_center(manifest, anim, frame)
	if c.x < 0.0:   # the v1 set has no measured centres: use the image middle
		return frames.get_frame_texture(anim, frame).get_size() / 2.0
	return c


func _anchor_world(anim: String, frame: int) -> Vector2:
	var a := LambdaFrames.anchor(manifest, anim, frame)
	if a == Vector2.INF:
		return spr.position + Vector2(60 * facing, -200)
	return spr.position + Vector2(a.x * facing, a.y)


func _spawn_melee_impact(anim: String) -> void:
	if not has_anim("fx_psi_impact"):
		return
	if is_instance_valid(follow_fx):
		follow_fx.queue_free()
	var e := _fx_sprite("fx_psi_impact", 0.8)
	follow_fx = e
	follow_anim = anim
	e.animation_finished.connect(e.queue_free)
	e.play("fx_psi_impact")
	_place_fx(e, "fx_psi_impact", _anchor_world(anim, spr.frame))


func _end_air() -> void:
	if air:
		air = false
		jump_h = 0.0
		spr.position.y = FLOOR_Y


func _jump() -> void:
	if air or busy or not has_anim("jump"):
		return
	air = true
	air_t = 0.0
	air_vy = -JUMP_V
	forced = ""
	state = "jump"
	spr.play("jump")
	spr.pause()


# ---------------------------------------------------------------- effects

func _spawn_projectile() -> void:
	if not has_anim("fx_psi_projectile"):
		return
	var p := _fx_sprite("fx_psi_projectile", 0.7)
	p.flip_h = facing < 0
	p.play("fx_psi_projectile")
	_place_fx(p, "fx_psi_projectile", _anchor_world("psi_bolt", 5) + Vector2(70 * facing, 0))
	p.set_meta("dir", facing)
	projectiles.append(p)


func _spawn_impact(at: Vector2) -> void:
	if not has_anim("fx_psi_impact"):
		return
	var e := _fx_sprite("fx_psi_impact", 1.1)
	e.play("fx_psi_impact")
	_place_fx(e, "fx_psi_impact", at)
	e.animation_finished.connect(e.queue_free)


func _update_projectiles(delta: float) -> void:
	for p in projectiles.duplicate():
		var dir: int = p.get_meta("dir")
		var centre := _fx_c("fx_psi_projectile", p.frame)
		p.position.x += PROJECTILE_SPEED * dir * delta
		var world_c: Vector2 = p.position + centre * p.scale.x
		if world_c.x > WALL_R or world_c.x < WALL_L:
			projectiles.erase(p)
			var hit_at := Vector2(clampf(world_c.x, WALL_L, WALL_R), world_c.y)
			p.queue_free()
			_spawn_impact(hit_at)


# ---------------------------------------------------------------- per frame

func _process(delta: float) -> void:
	_update_projectiles(delta)
	if is_instance_valid(follow_fx) and spr.animation == follow_anim:
		_place_fx(follow_fx, "fx_psi_impact", _anchor_world(follow_anim, spr.frame))
	_update_info()
	if paused:
		return
	var dirkey := int(Input.is_key_pressed(KEY_RIGHT)) - int(Input.is_key_pressed(KEY_LEFT))
	if air:
		_update_air(delta, dirkey)
		return
	if busy:
		return
	if hold_timer > 0.0:
		hold_timer -= delta
		return
	if dirkey != 0 or Input.is_key_pressed(KEY_DOWN) or Input.is_key_pressed(KEY_B):
		forced = ""
	if forced != "":
		return
	if Input.is_key_pressed(KEY_B):
		_hold("block")
	elif Input.is_key_pressed(KEY_DOWN):
		_hold("crouch")
	elif dirkey != 0:
		_set_loop("walk_forward" if dirkey == facing else "walk_back")
		spr.position.x = clampf(spr.position.x + dirkey * WALK_SPEED * delta, WALL_L + 70, WALL_R - 70)
	else:
		_set_loop("idle")


func _update_air(delta: float, dirkey: int) -> void:
	air_t += delta
	air_vy += GRAVITY * delta
	jump_h += -air_vy * delta
	spr.position.x = clampf(spr.position.x + dirkey * WALK_SPEED * delta, WALL_L + 70, WALL_R - 70)
	var total := 2.0 * JUMP_V / GRAVITY
	spr.frame = mini(3, int(air_t / total * 4.0))
	spr.pause()
	if jump_h <= 0.0 and air_t > 0.05:
		_end_air()
		state = ""
		hold_timer = 0.04
	else:
		spr.position.y = FLOOR_Y - jump_h


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	var key: int = event.keycode
	if HOTKEYS.has(key):
		play_anim(HOTKEYS[key])
	elif key == KEY_UP:
		_jump()
	elif key == KEY_SPACE:
		_toggle_pause()
	elif key == KEY_PERIOD:
		_step(1)
	elif key == KEY_COMMA:
		_step(-1)


func _toggle_pause() -> void:
	paused = not paused
	if paused:
		was_playing = spr.is_playing()
		spr.pause()
	elif was_playing and not air:
		spr.play()


func _step(dir: int) -> void:
	if not paused:
		_toggle_pause()
	var n := frames.get_frame_count(spr.animation)
	if n > 0:
		spr.frame = posmod(spr.frame + dir, n)


# ---------------------------------------------------------------- UI

func _update_info() -> void:
	if info_label == null or spr == null:
		return
	var n := frames.get_frame_count(spr.animation) if frames.has_animation(spr.animation) else 0
	var fps := frames.get_animation_speed(spr.animation) * spr.speed_scale if n > 0 else 0.0
	info_label.text = "%s   frame %d/%d   %.1f fps%s" % [spr.animation, spr.frame + 1, n, fps, "   [PAUSED]" if paused else ""]


func _make_button(text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(104, 26)
	b.pressed.connect(cb)
	return b


func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var panel := PanelContainer.new()
	panel.position = Vector2(10, 10)
	layer.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	panel.add_child(box)
	var title := Label.new()
	title.text = "LAMBDA  -  animation test"
	box.add_child(title)
	var grid := GridContainer.new()
	grid.columns = 2
	box.add_child(grid)
	for anim in BUTTONS:
		var b := _make_button(anim, play_anim.bind(anim))
		b.disabled = not has_anim(anim)
		grid.add_child(b)
	box.add_child(HSeparator.new())
	var row := HBoxContainer.new()
	box.add_child(row)
	row.add_child(_make_button("pause (space)", _toggle_pause))
	row.add_child(_make_button("< ,", _step.bind(-1)))
	row.add_child(_make_button(". >", _step.bind(1)))
	speed_label = Label.new()
	speed_label.text = "speed 1.00x"
	box.add_child(speed_label)
	var slider := HSlider.new()
	slider.min_value = 0.1
	slider.max_value = 2.0
	slider.step = 0.05
	slider.value = 1.0
	slider.focus_mode = Control.FOCUS_NONE
	slider.custom_minimum_size = Vector2(210, 20)
	slider.value_changed.connect(_on_speed)
	box.add_child(slider)
	var flip := CheckBox.new()
	flip.text = "flip (face left)"
	flip.focus_mode = Control.FOCUS_NONE
	flip.toggled.connect(_on_flip)
	box.add_child(flip)
	var ver := CheckBox.new()
	ver.text = "show v1 (first pass)"
	ver.focus_mode = Control.FOCUS_NONE
	ver.toggled.connect(_on_version)
	box.add_child(ver)

	info_label = Label.new()
	info_label.position = Vector2(300, 18)
	info_label.add_theme_font_size_override("font_size", 20)
	layer.add_child(info_label)
	var help := Label.new()
	help.position = Vector2(300, 52)
	help.modulate = Color(0.7, 0.85, 0.95, 0.8)
	help.text = "arrows walk  |  down crouch  |  up jump  |  B block  |  J jab  K uppercut  L kick  U sweep\nI psi bolt  O tech drone  |  H hit  N ko  V victory"
	layer.add_child(help)


func _on_speed(v: float) -> void:
	spr.speed_scale = v
	speed_label.text = "speed %.2fx" % v


func _on_flip(on: bool) -> void:
	facing = -1 if on else 1
	spr.flip_h = on


# ---------------------------------------------------------------- arena

func _draw() -> void:
	var sky := Rect2(0, 0, 1280, FLOOR_Y)
	draw_rect(sky, Color(0.06, 0.07, 0.11))
	for i in range(8):
		draw_rect(Rect2(0, FLOOR_Y - 220 + i * 28, 1280, 28), Color(0.07, 0.08, 0.13).lerp(Color(0.10, 0.13, 0.20), i / 7.0))
	draw_rect(Rect2(0, FLOOR_Y, 1280, 720 - FLOOR_Y), Color(0.09, 0.10, 0.14))
	draw_line(Vector2(0, FLOOR_Y), Vector2(1280, FLOOR_Y), Color(0.35, 0.85, 0.95, 0.7), 2.0)
	for i in range(-12, 24):
		var x := 640.0 + i * 110.0
		draw_line(Vector2(x, FLOOR_Y), Vector2(640.0 + (x - 640.0) * 2.6, 720), Color(0.25, 0.5, 0.6, 0.18), 1.0)
	for j in range(1, 5):
		var y := FLOOR_Y + j * j * 8.0
		draw_line(Vector2(0, y), Vector2(1280, y), Color(0.25, 0.5, 0.6, 0.18), 1.0)
	draw_line(Vector2(WALL_R, 120), Vector2(WALL_R, FLOOR_Y), Color(0.35, 0.85, 0.95, 0.35), 3.0)
	draw_line(Vector2(WALL_L, 120), Vector2(WALL_L, FLOOR_Y), Color(0.35, 0.85, 0.95, 0.12), 2.0)
