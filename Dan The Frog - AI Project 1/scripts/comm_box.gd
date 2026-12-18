class_name CommBox
extends CanvasLayer
## A small "who is talking" picture in the top-right corner of the screen. No words, just a face in a neon frame.
##
## It scans in, its glow pulses with the voice, and it fades out when the line ends.
## For the Final Boss it is red and glitchy. The full banter system will use this same box for every driver.
##
##   var box := CommBox.new()
##   add_child(box)
##   box.show_line(Game.portrait(car_data), Color("ff1f3d"), true, load("res://.../line.mp3"))

const SIZE := 150.0            # width and height of the box (screen pixels at 1280 x 720)
const MARGIN_RIGHT := 24.0
const MARGIN_TOP := 26.0
const BORDER := 5
const BUS := "Banter"          # voices play on their own bus so the glow can follow how loud they are (the Boss uses "BanterBoss")
const SCAN_IN_TIME := 0.32     # seconds for the picture to scan in
const FADE_OUT_TIME := 0.25
const GLOW_BASE := 10.0        # glow size when quiet
const GLOW_MAX := 46.0         # glow size at the loudest

var frame := Panel.new()
var style := StyleBoxFlat.new()
var shot := TextureRect.new()
var ghost_red := TextureRect.new()   # two offset copies that make the Boss's picture glitch
var ghost_cyan := TextureRect.new()
var curtain := ColorRect.new()       # hides the picture and slides away to "scan it in"
var sweep := ColorRect.new()         # a bright line that runs down the picture once
var scanlines := Control.new()
var voice := AudioStreamPlayer.new()

var color := Color.CYAN
var glitchy := false
var level := 0.0                     # how loud the voice is right now, 0..1 (smoothed)
var age := 0.0
var fading := false
var fade := 1.0
var _glitch_timer := 0.0


func _init() -> void:
	layer = 3
	visible = false


func _ready() -> void:
	_ensure_bus()
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	frame.offset_left = -(SIZE + MARGIN_RIGHT)
	frame.offset_right = -MARGIN_RIGHT
	frame.offset_top = MARGIN_TOP
	frame.offset_bottom = MARGIN_TOP + SIZE
	style.bg_color = Color(0.02, 0.01, 0.05)
	style.set_border_width_all(BORDER)
	style.shadow_offset = Vector2.ZERO
	frame.add_theme_stylebox_override("panel", style)
	root.add_child(frame)

	var inner := Control.new()
	inner.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	inner.offset_left = BORDER
	inner.offset_top = BORDER
	inner.offset_right = -BORDER
	inner.offset_bottom = -BORDER
	inner.clip_contents = true
	inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(inner)

	for t: TextureRect in [ghost_red, ghost_cyan, shot]:
		t.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		inner.add_child(t)
	ghost_red.modulate = Color(1, 0.1, 0.2, 0.55)
	ghost_cyan.modulate = Color(0.1, 0.9, 1, 0.45)
	for g: TextureRect in [ghost_red, ghost_cyan]:
		var add := CanvasItemMaterial.new()
		add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		g.material = add
		g.visible = false

	scanlines.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scanlines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	scanlines.draw.connect(_draw_scanlines)
	inner.add_child(scanlines)

	sweep.color = Color(1, 1, 1, 0.0)
	sweep.set_anchors_preset(Control.PRESET_TOP_WIDE)
	sweep.custom_minimum_size.y = 10
	sweep.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.add_child(sweep)

	curtain.color = Color(0.02, 0.01, 0.05)
	curtain.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	curtain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.add_child(curtain)

	voice.bus = BUS
	voice.finished.connect(_on_voice_finished)
	add_child(voice)


## Shows a face and plays its line. `stream` can be null (a picture with no voice stays up for `hold` seconds).
func show_line(portrait: Texture2D, frame_color: Color, is_glitchy: bool, stream: AudioStream, volume_db := 0.0, hold := 2.0, bus := BUS) -> void:
	voice.bus = bus
	color = frame_color
	glitchy = is_glitchy
	shot.texture = portrait
	ghost_red.texture = portrait
	ghost_cyan.texture = portrait
	style.border_color = color
	style.shadow_color = Color(color, 0.7)
	style.shadow_size = int(GLOW_BASE)
	age = 0.0
	fade = 1.0
	fading = false
	level = 0.0
	visible = true
	ghost_red.visible = glitchy
	ghost_cyan.visible = glitchy
	frame.modulate = Color.WHITE
	curtain.visible = true
	curtain.anchor_top = 0.0
	if stream:
		voice.stream = stream
		voice.volume_db = volume_db
		voice.play()
	else:
		get_tree().create_timer(hold).timeout.connect(_on_voice_finished)


## Ends the line now: the picture fades out (the banter system calls this when its clock says the line is over).
func close() -> void:
	if visible and not fading:
		voice.stop()
		_on_voice_finished()


## True while a line is up on screen.
func is_showing() -> bool:
	return visible and not fading


func hide_now() -> void:
	voice.stop()
	visible = false
	fading = false


func _process(delta: float) -> void:
	if not visible:
		return
	age += delta
	# Scan in: the curtain slides down off the picture, and a bright line runs over it.
	var scan := clampf(age / SCAN_IN_TIME, 0.0, 1.0)
	curtain.anchor_top = scan          # the top edge slides down, uncovering the picture from the top
	curtain.visible = scan < 1.0
	sweep.color = Color(color.lightened(0.5), (1.0 - scan) * 0.9 if scan < 1.0 else 0.0)
	sweep.anchor_top = scan
	sweep.anchor_bottom = scan
	sweep.offset_top = -4
	sweep.offset_bottom = 6

	# The glow follows how loud the voice is (measured on the Banter bus).
	var bus := AudioServer.get_bus_index(voice.bus)
	var peak := db_to_linear(AudioServer.get_bus_peak_volume_left_db(bus, 0)) if voice.playing and bus >= 0 else 0.0
	level = lerpf(level, clampf(peak * 2.2, 0.0, 1.0), clampf(delta * 18.0, 0.0, 1.0))
	style.shadow_size = int(lerpf(GLOW_BASE, GLOW_MAX, level))
	style.shadow_color = Color(color, 0.55 + 0.4 * level)

	if glitchy:
		_glitch(delta)
	if fading:
		fade = maxf(fade - delta / FADE_OUT_TIME, 0.0)
		frame.modulate.a = fade
		if fade <= 0.0:
			visible = false
			fading = false


## The Boss's picture tears and splits into red and blue copies now and then.
func _glitch(delta: float) -> void:
	_glitch_timer -= delta
	if _glitch_timer > 0.0:
		return
	_glitch_timer = randf_range(0.06, 0.22)
	var torn := randf() < 0.35
	var dx := randf_range(3.0, 8.0) if torn else randf_range(0.0, 3.0)
	ghost_red.position.x = -dx
	ghost_cyan.position.x = dx
	shot.position.x = randf_range(-4.0, 4.0) if torn else 0.0
	style.border_color = color.lightened(0.35) if torn else color


func _draw_scanlines() -> void:
	var h := scanlines.size.y
	var y := 0.0
	while y < h:
		scanlines.draw_rect(Rect2(0, y, scanlines.size.x, 1.5), Color(0, 0, 0, 0.22))
		y += 4.0


func _on_voice_finished() -> void:
	fading = true


## Makes sure the "Banter" audio bus exists. It sends to SFX, so the sound-effects volume slider still controls it.
static func _ensure_bus() -> void:
	if AudioServer.get_bus_index(BUS) == -1:
		AudioServer.add_bus()
		var i := AudioServer.bus_count - 1
		AudioServer.set_bus_name(i, BUS)
		if AudioServer.get_bus_index("SFX") != -1:
			AudioServer.set_bus_send(i, "SFX")
