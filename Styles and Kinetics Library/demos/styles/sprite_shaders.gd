extends Node2D
## SPRITE SHADER PACK. Nine ready-made 2D sprite effects, all in one shader file (shaders/sprite_fx.gdshader),
## shown on a little slime we draw with code (no image files). Left / Right picks the effect; Space triggers it.
## The effect sprite is on the left, the untouched original on the right so you can see exactly what changed.
##
## NEEDS: shaders/sprite_fx.gdshader  shaders/backdrop.gdshader  lib/kit.gd  lib/synth.gd
## REUSE: assign the ShaderMaterial to any sprite, then set the uniforms listed at the top of the shader.
## The slime texture is made in make_slime(); swap in your own art any time.

const EFFECTS := [
	{"name": "OUTLINE", "mode": 0, "tip": "Pulsing outline from the sprite's alpha. Great for selected / hovered / pickup items."},
	{"name": "HIT FLASH", "mode": 1, "tip": "Flash to white for a few frames when hit. Space to hit it."},
	{"name": "DISSOLVE", "mode": 2, "tip": "Noise threshold with a glowing burnt edge. Space to dissolve and re-form."},
	{"name": "HOLOGRAM", "mode": 3, "tip": "Cyan tint, scanlines, flicker and random sideways glitches."},
	{"name": "PALETTE SWAP", "mode": 4, "tip": "Re-color by brightness band without new art. Space cycles palettes."},
	{"name": "JELLY WAVE", "mode": 5, "tip": "Sine wobble of the UVs. Underwater, heat haze, or a jelly enemy."},
	{"name": "MOSAIC", "mode": 6, "tip": "Chunky pixel blocks that grow and shrink. Transitions, censor, retro."},
	{"name": "GLITCH", "mode": 7, "tip": "RGB split and row slices. Space for a big burst."},
	{"name": "SHINE SWEEP", "mode": 8, "tip": "A bright diagonal sweep, like a rare item catching the light."},
]
const PALETTES := [
	[Color("#1b1035"), Color("#3d2c78"), Color("#7a5cff"), Color("#c9b8ff")],
	[Color("#2b0a0a"), Color("#8a1c1c"), Color("#ff5d3d"), Color("#ffd1a8")],
	[Color("#0a2a2a"), Color("#127a6a"), Color("#3dffb5"), Color("#d0fff0")],
	[Color("#2a1f00"), Color("#8a6a00"), Color("#ffd23f"), Color("#fff3b0")],
]

var idx := 0
var tex: ImageTexture
var fx_sprite: Sprite2D
var ref_sprite: Sprite2D
var mat: ShaderMaterial
var title: Label
var tip: Label
var pal_idx := 0
var _t := 0.0
var _auto := 1.0
var _target := Vector2(380, 380)
var hit_shake := 0.0

func _ready() -> void:
	KinInput.setup()
	Kit.backdrop(self, 3, Color("#1b1440"), Color("#2e2070"), Color("#ffffff"))
	tex = make_slime()
	fx_sprite = Sprite2D.new()
	fx_sprite.texture = tex
	fx_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	fx_sprite.scale = Vector2(10, 10)
	fx_sprite.position = _target
	mat = ShaderMaterial.new()
	mat.shader = load("res://shaders/sprite_fx.gdshader")
	fx_sprite.material = mat
	add_child(fx_sprite)
	ref_sprite = Sprite2D.new()
	ref_sprite.texture = tex
	ref_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ref_sprite.scale = Vector2(10, 10)
	ref_sprite.position = Vector2(900, 380)
	add_child(ref_sprite)
	Kit.label(self, "with the effect", Vector2(300, 520), 18, Color(1, 1, 1, 0.7))
	Kit.label(self, "original", Vector2(850, 520), 18, Color(1, 1, 1, 0.7))
	title = Kit.label(self, "", Vector2(30, 24), 34, Color.WHITE)
	tip = Kit.label(self, "", Vector2(32, 72), 16, Color("#ffe9a8"))
	_select(0)

func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("ui_right"):
		_select(idx + 1)
	elif e.is_action_pressed("ui_left"):
		_select(idx - 1)
	elif e is InputEventKey and e.pressed and not e.echo and (e.keycode == KEY_SPACE or e.keycode == KEY_ENTER):
		trigger()
	elif e is InputEventMouseMotion:
		_target = Vector2(clampf(Kit.mouse(self).x, 160, 640), clampf(Kit.mouse(self).y, 250, 500))

func _select(i: int) -> void:
	idx = (i + EFFECTS.size()) % EFFECTS.size()
	var fx: Dictionary = EFFECTS[idx]
	mat.set_shader_parameter("mode", fx["mode"])
	mat.set_shader_parameter("flash", 0.0)
	mat.set_shader_parameter("progress", 0.0)
	mat.set_shader_parameter("glitch", 0.5)
	mat.set_shader_parameter("mosaic", 1.0)
	mat.set_shader_parameter("shine", -1.0)
	title.text = "%d / %d   %s" % [idx + 1, EFFECTS.size(), fx["name"]]
	tip.text = fx["tip"]
	_apply_palette()
	_auto = 0.6
	Synth.play(self, "tick", -4.0, 1.0 + idx * 0.06)

func _apply_palette() -> void:
	var p: Array = PALETTES[pal_idx]
	for i in 4:
		mat.set_shader_parameter("pal%d" % i, p[i])

func trigger() -> void:
	match EFFECTS[idx]["mode"]:
		1:
			var tw := create_tween()
			mat.set_shader_parameter("flash", 1.0)
			hit_shake = 1.0
			tw.tween_method(func(v): mat.set_shader_parameter("flash", v), 1.0, 0.0, 0.18)
			Synth.play(self, "hit", -4.0)
		2:
			var tw := create_tween()
			tw.tween_method(func(v): mat.set_shader_parameter("progress", v), 0.0, 1.0, 1.0)
			tw.tween_interval(0.3)
			tw.tween_method(func(v): mat.set_shader_parameter("progress", v), 1.0, 0.0, 0.8)
			Synth.play(self, "whoosh", -6.0)
		4:
			pal_idx = (pal_idx + 1) % PALETTES.size()
			_apply_palette()
			Synth.play(self, "pickup", -8.0)
		6:
			var tw := create_tween()
			tw.tween_method(func(v): mat.set_shader_parameter("mosaic", v), 1.0, 14.0, 0.5)
			tw.tween_method(func(v): mat.set_shader_parameter("mosaic", v), 14.0, 1.0, 0.5)
		7:
			var tw := create_tween()
			tw.tween_method(func(v): mat.set_shader_parameter("glitch", v), 3.0, 0.5, 0.6)
			Synth.play(self, "zap", -6.0)
		8:
			var tw := create_tween()
			tw.tween_method(func(v): mat.set_shader_parameter("shine", v), -0.6, 1.8, 0.9)
			Synth.play(self, "whoosh", -10.0, 1.5)
		_:
			Synth.play(self, "tick")

func _process(delta: float) -> void:
	_t += delta
	fx_sprite.position = fx_sprite.position.lerp(_target, Kit.smooth(6.0, delta))
	hit_shake = maxf(0.0, hit_shake - delta * 6.0)
	fx_sprite.offset = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * 2.0 * hit_shake
	ref_sprite.position.y = 380.0 + sin(_t * 2.0) * 6.0
	fx_sprite.rotation = 0.0
	# it plays itself every couple of seconds so you can see each effect without touching anything
	_auto -= delta
	if _auto <= 0.0:
		_auto = 2.4
		trigger()
	if EFFECTS[idx]["mode"] == 7 and _auto > 1.8:
		pass

func debug_state() -> Dictionary:
	return {"effect": EFFECTS[idx]["name"], "idx": idx, "pal": pal_idx}

## Draws a 32x32 pixel-art slime into an image. Four green tones so the palette swap has something to grab.
static func make_slime() -> ImageTexture:
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var outline := Color("#1b1035")
	var tones := [Color("#2f7a4a"), Color("#4fb36a"), Color("#86e08a"), Color("#c8ffc0")]
	var cx := 16.0
	var cy := 19.0
	var rx := 12.5
	var ry := 11.0
	for y in 32:
		for x in 32:
			var dx := (x + 0.5 - cx) / rx
			var dy := (y + 0.5 - cy) / ry
			# a slime: round on top, flat on the bottom
			var d := dx * dx + dy * dy
			if dy > 0.55:
				d = dx * dx * (1.0 + (dy - 0.55) * 0.9) + 0.3
			if d <= 1.0:
				var edge := d > 0.80
				var l := -dx * 0.45 - dy * 0.6        # light from the top left
				var tone := 1
				if l > 0.55:
					tone = 3
				elif l > 0.15:
					tone = 2
				elif l < -0.45:
					tone = 0
				img.set_pixel(x, y, outline if edge and (x < 5 or x > 26 or y < 9 or y > 28 or d > 0.9) else tones[tone])
	# a glossy highlight
	for p in [Vector2i(10, 12), Vector2i(11, 11), Vector2i(12, 11), Vector2i(10, 13)]:
		img.set_pixelv(p, Color("#ffffff"))
	# eyes
	for ex in [11, 19]:
		for y in range(16, 21):
			for x in range(ex, ex + 3):
				img.set_pixel(x, y, Color.WHITE)
		for y in range(18, 21):
			for x in range(ex + 1, ex + 3):
				img.set_pixel(x, y, Color("#10061f"))
		img.set_pixel(ex + 1, 18, Color.WHITE)
	# mouth
	for x in range(14, 19):
		img.set_pixel(x, 23, outline)
	img.set_pixel(13, 22, outline)
	img.set_pixel(19, 22, outline)
	return ImageTexture.create_from_image(img)
