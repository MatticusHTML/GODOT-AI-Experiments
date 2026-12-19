extends Control
## The start-up sequence, shown once each time the game is launched:
##   1. INSERT COIN  - a black arcade screen with a blinking sign and a glowing coin slot
##   2. any key / controller button / click -> a coin drops in, "CREDIT 01"
##   3. the NEON RACERS neon-sign logo switches on
##   4. fade into the main menu (where the menu music starts)
##
## It is the game's first scene (project.godot -> run/main_scene). Coming back to the menu from a race
## never passes through here, so it plays exactly once per launch.
## Start the game with  --skip-intro  (the Try ... .bat files do) to go straight to the menu.

const SKIP_FLAGS := ["--skip-intro", "--victory", "--boost-lab", "--banter"]   # shortcuts that need the menu at once

enum Phase { INSERT_COIN, COIN, SPLASH, LEAVING }

const PINK := Color("ff2bd6")
const CYAN := Color("00e5ff")
const YELLOW := Color("ffe14d")

const COIN_TIME := 1.1            # how long the "coin in, CREDIT 01" moment lasts
const SPLASH_TIME := 4.6          # how long the logo is shown before it fades out by itself
const SPLASH_IGNORE_INPUT := 0.3  # a press right as the logo appears can't skip it
const FADE_OUT := 0.4

var phase: Phase = Phase.INSERT_COIN
var phase_time := 0.0
var clock := 0.0
var credits := 0
var flash := 0.0                   # white flash overlay, fades by itself
var fade := 0.0                    # 0..1 black overlay while leaving
var fade_length := FADE_OUT
var logo: NeonLogo
var stars: Array[Vector3] = []     # x, y (0..1 of the screen), twinkle speed
var frames_waited := 0


func _ready() -> void:
	for flag in SKIP_FLAGS:
		if flag in OS.get_cmdline_user_args():
			Game.goto("main_menu")
			set_process(false)
			set_process_input(false)
			return
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	UI.warm_font(self)   # without this the pixel font draws as solid blocks (see ui.gd)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in 90:
		stars.append(Vector3(rng.randf(), rng.randf() * 0.52, rng.randf_range(0.6, 2.2)))
	logo = NeonLogo.new()
	logo.custom_minimum_size = Vector2.ZERO
	logo.size = Vector2(900, 330)
	logo.position = Vector2(size.x * 0.5, size.y * 0.46) - logo.size * 0.5
	logo.visible = false
	logo.lit_up.connect(func(): Sfx.play("go", -14.0))                   # a little "ding" as the sign completes
	logo.sweep_started.connect(func(n: int): Sfx.play("boost", -17.0 if n == 1 else -21.0))   # whoosh for each light streak
	add_child(logo)


func _skip_pressed(event: InputEvent) -> bool:
	return (event is InputEventKey and event.pressed and not event.echo) \
			or (event is InputEventJoypadButton and event.pressed) \
			or (event is InputEventMouseButton and event.pressed)


func _input(event: InputEvent) -> void:
	if not _skip_pressed(event):
		return
	get_viewport().set_input_as_handled()
	match phase:
		Phase.INSERT_COIN:
			_insert_coin()
		Phase.SPLASH:
			if phase_time >= SPLASH_IGNORE_INPUT:
				_leave(0.25)


func _insert_coin() -> void:
	phase = Phase.COIN
	phase_time = 0.0
	Sfx.play("coin")


func _start_splash() -> void:
	phase = Phase.SPLASH
	phase_time = 0.0
	flash = 1.0
	logo.visible = true
	logo.animated = true
	logo.restart()


func _leave(length := FADE_OUT) -> void:
	phase = Phase.LEAVING
	phase_time = 0.0
	fade_length = length
	Game.menu_music_fade = 1.5   # the menu fades its music in instead of starting at full volume


func _process(delta: float) -> void:
	if frames_waited < 3:
		frames_waited += 1   # a couple of frames for the font to be ready before anything is drawn
		return
	clock += delta
	phase_time += delta
	flash = maxf(0.0, flash - delta * 3.5)
	match phase:
		Phase.COIN:
			if credits == 0 and phase_time >= 0.35:
				credits = 1                # the coin has landed
				flash = 0.35
			if phase_time >= COIN_TIME:
				_start_splash()
		Phase.SPLASH:
			if phase_time >= SPLASH_TIME:
				_leave()
		Phase.LEAVING:
			fade = clampf(phase_time / fade_length, 0.0, 1.0)
			if fade >= 1.0:
				set_process(false)
				Game.goto("main_menu")
	queue_redraw()


# ---------------------------------------------------------------------------------------------
# Drawing. Everything on these screens is drawn here: backdrop, sign, coin slot, overlays.
# ---------------------------------------------------------------------------------------------

func _draw() -> void:
	var s := size
	draw_rect(Rect2(Vector2.ZERO, s), Color.BLACK)
	if frames_waited < 3:
		return
	_draw_backdrop(s)
	if phase == Phase.INSERT_COIN or phase == Phase.COIN:
		_draw_insert_coin(s)
	if flash > 0.0:
		draw_rect(Rect2(Vector2.ZERO, s), Color(1, 1, 1, flash * 0.8))
	if fade > 0.0:
		draw_rect(Rect2(Vector2.ZERO, s), Color(0, 0, 0, fade))


## Stars, a glow on the horizon and a slowly scrolling neon grid floor.
func _draw_backdrop(s: Vector2) -> void:
	var horizon := s.y * 0.56
	# Twinkling stars in the sky.
	for st in stars:
		var tw := 0.35 + 0.65 * absf(sin(clock * st.z + st.x * 40.0))
		draw_rect(Rect2(st.x * s.x, st.y * s.y, 2, 2), Color(0.8, 0.9, 1.0, 0.55 * tw))
	# A purple glow where the sky meets the grid.
	for i in 6:
		var h := 150.0 - i * 22.0
		draw_rect(Rect2(0, horizon - h, s.x, h), Color(0.5, 0.05, 0.6, 0.035))
	# Grid floor: lines that rush toward you. Perspective comes from squaring the distance.
	var vp := Vector2(s.x * 0.5, horizon)
	var floor_h := s.y - horizon
	var scroll := fposmod(clock * 0.25, 1.0)
	for i in 14:
		var f := (float(i) + scroll) / 14.0                 # 0 at the horizon, 1 at the bottom
		var y := horizon + f * f * floor_h
		draw_line(Vector2(0, y), Vector2(s.x, y), Color(PINK, 0.05 + 0.3 * f), 2.0)
	for i in range(-12, 13):
		var bottom_x := s.x * 0.5 + float(i) * s.x * 0.14
		draw_line(vp, Vector2(bottom_x, s.y), Color(CYAN, 0.3), 1.5)
	draw_rect(Rect2(0, horizon - 1, s.x, 3), Color(PINK, 0.9))   # the horizon line itself
	# Fade the sides and top to black so the middle pops.
	for i in 8:
		var a := 0.12 * float(8 - i) / 8.0
		draw_rect(Rect2(0, 0, s.x, 26.0 * (i + 1)), Color(0, 0, 0, a))
		draw_rect(Rect2(0, s.y - 26.0 * (i + 1), s.x, 26.0 * (i + 1)), Color(0, 0, 0, a * 0.6))
	# Our own scanlines, only when the player has switched the game's CRT filter off (that filter draws its own).
	if not Settings.crt:
		var y2 := 0.0
		while y2 < s.y:
			draw_rect(Rect2(0, y2, s.x, 1), Color(0, 0, 0, 0.16))
			y2 += 3.0


func _draw_insert_coin(s: Vector2) -> void:
	var cx := s.x * 0.5
	# The blinking sign. It blinks while waiting, and stays solid once a coin is in.
	var on := true
	if phase == Phase.INSERT_COIN:
		on = fposmod(clock, 1.0) < 0.62
	if on:
		_neon_text("INSERT COIN", Vector2(cx, 250), 92, PINK)
	# The coin slot: a dark box with a glowing slit, pulsing to say "here".
	var slot_c := Vector2(cx, 470)
	var pulse := 0.65 + 0.35 * sin(clock * 5.0)
	if phase == Phase.COIN:
		pulse = 1.0 if phase_time < 0.6 else 0.7
	draw_rect(Rect2(slot_c + Vector2(-92, -48), Vector2(184, 112)), Color(0.03, 0.0, 0.07, 0.95))
	draw_rect(Rect2(slot_c + Vector2(-92, -48), Vector2(184, 112)), Color(CYAN, 0.6), false, 3.0)
	for g in [[34.0, 0.05], [22.0, 0.09], [12.0, 0.18]]:
		draw_rect(Rect2(slot_c + Vector2(-34 - g[0] * 0.5, -5 - g[0] * 0.5), Vector2(68 + g[0], 10 + g[0])), Color(YELLOW, g[1] * pulse))
	draw_rect(Rect2(slot_c + Vector2(-34, -5), Vector2(68, 10)), Color(YELLOW.lerp(Color.WHITE, 0.55), 0.55 + 0.45 * pulse))
	draw_rect(Rect2(slot_c + Vector2(-26, 24), Vector2(52, 6)), Color(PINK, 0.5))   # a little "return" flap below the slit
	# A coin dropping into the slot after a key is pressed.
	if phase == Phase.COIN and phase_time < 0.36:
		var u := phase_time / 0.34
		var y := lerpf(slot_c.y - 150.0, slot_c.y - 2.0, u * u)
		var width := 26.0 * absf(cos(phase_time * 28.0))
		draw_set_transform(Vector2(cx, y), 0.0, Vector2(maxf(width, 3.0) / 26.0, 1.0))
		draw_circle(Vector2.ZERO, 26.0, Color(YELLOW, 0.25))
		draw_circle(Vector2.ZERO, 20.0, YELLOW)
		draw_circle(Vector2.ZERO, 13.0, Color(1.0, 0.95, 0.7, 0.9))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# CREDIT counter, bottom centre.
	var credit_color := YELLOW if credits > 0 else Color(1, 1, 1, 0.75)
	_neon_text("CREDIT %02d" % credits, Vector2(cx, s.y - 52), 34, credit_color, credits > 0)


## Pixel-font text, centered on `center`, with a soft neon halo.
func _neon_text(text: String, center: Vector2, font_size: int, color: Color, bright := true) -> void:
	var font := UI.font()
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var base := Vector2(center.x - w * 0.5, center.y + font.get_ascent(font_size) - font.get_height(font_size) * 0.5)
	var scale_px := float(font_size) / 92.0
	for ring in [[8.0, 0.04], [4.5, 0.08], [2.2, 0.15]]:
		for a in 8:
			var radius: float = ring[0] * scale_px
			var strength: float = ring[1]
			var dir := Vector2.from_angle(float(a) * TAU / 8.0) * radius
			draw_string(font, base + dir, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color(color, strength * (1.0 if bright else 0.5)))
	draw_string(font, base, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
	draw_string(font, base + Vector2(0.5, 0.5), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color(color.lerp(Color.WHITE, 0.7), 0.7))
