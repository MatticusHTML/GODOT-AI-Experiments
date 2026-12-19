class_name NeonLogo
extends Control
## The NEON RACERS logo: a neon sign drawn in code with the game's own pixel font.
##
## One reusable piece, used three ways:
##   * the splash screen at start-up     -> animated = true  (letters flicker on, one by one)
##   * the title on the main menu        -> animated = false (already lit, glow gently breathes)
##   * the exported transparent PNG      -> animated = false, pulse = false (a perfectly still picture)
##
## Everything is laid out in "design units" (DESIGN_SIZE) and scaled to fit whatever size the
## control is given, so it stays sharp and correctly shaped at any size.

signal lit_up                # every letter is on (the sign is complete)
signal sweep_started(n)      # a light streak starts crossing the sign (n = 1, 2, ...)

const DESIGN_SIZE := Vector2(820, 300)

const PINK := Color("ff2bd6")
const CYAN := Color("00e5ff")
const EYE_GREEN := Color("b6ff3a")

## The two lines of the sign. "spacing" is the extra gap between letters, "top" is where the line starts.
const LINES := [
	{"text": "NEON", "size": 74, "spacing": 34, "top": 18, "color": PINK},
	{"text": "RACERS", "size": 138, "spacing": 4, "top": 100, "color": CYAN},
]

## When each letter starts to flicker on (seconds after start), and how long the flicker lasts.
const NEON_FIRST := 0.30
const NEON_STEP := 0.18
const RACERS_FIRST := 1.00
const RACERS_STEP := 0.16
const FLICKER_TIME := 0.55
const SWEEP_1 := 2.50       # when the first light streak crosses the sign
const SWEEP_2 := 3.40       # ...and the second
const SWEEP_COUNT := 2

var animated := true       # true: play the switch-on. false: show the finished, glowing sign.
var pulse := true          # true: the glow breathes. false: perfectly still (used for the PNG).
var clock := 0.0           # seconds since the animation began
var _lit_emitted := false
var _sweeps_done := 0
var _streaks: Control      # additive light layer on top of the sign


func _init() -> void:
	custom_minimum_size = DESIGN_SIZE * 0.5
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST   # keep the pixel font crisp when it is scaled up
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	# NOTE: this draws with draw_string, which needs a Label using the same font to be alive somewhere (see UI.warm_font).
	# The boot screen and the main menu both have one; anything new that shows this logo alone should call UI.warm_font(self).
	_streaks = Control.new()
	_streaks.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_streaks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD   # light adds on top of the letters instead of covering them
	_streaks.material = add
	_streaks.draw.connect(_draw_streaks)
	add_child(_streaks)


## Restart the switch-on from the first (dark) frame.
func restart() -> void:
	clock = 0.0
	_lit_emitted = false
	_sweeps_done = 0


func _process(delta: float) -> void:
	clock += delta
	if animated:
		if not _lit_emitted and clock >= _all_lit_time():
			_lit_emitted = true
			lit_up.emit()
		if _sweeps_done < SWEEP_COUNT and clock >= _sweep_time(_sweeps_done):
			_sweeps_done += 1
			sweep_started.emit(_sweeps_done)
	queue_redraw()
	if _streaks:
		_streaks.queue_redraw()


func _sweep_time(n: int) -> float:
	return SWEEP_1 if n == 0 else SWEEP_2


## The moment the last letter has finished flickering on.
func _all_lit_time() -> float:
	return RACERS_FIRST + RACERS_STEP * 5 + FLICKER_TIME


## How big everything is compared with the design size.
func _k() -> float:
	return minf(size.x / DESIGN_SIZE.x, size.y / DESIGN_SIZE.y)


## Where the design area sits inside the control (centered).
func _origin() -> Vector2:
	return (size - DESIGN_SIZE * _k()) * 0.5


## The time the letters are shown at: the real clock while animating, "long after" otherwise.
func _t() -> float:
	return clock if animated else 100.0


## 0 = unlit tube, 1 = fully lit, for one letter. `start` is when it begins to flicker on.
func _brightness(index: int, start: float) -> float:
	var u := _t() - start
	if u < 0.0:
		return 0.0
	if u < FLICKER_TIME:
		# Stutter on and off, getting more "on" as it settles (like a real neon tube warming up).
		var step := floori(u * 24.0)
		var h := fposmod(sin(float(step) * 12.9898 + float(index) * 78.233) * 43758.5453, 1.0)
		return 1.0 if h < 0.15 + 0.8 * (u / FLICKER_TIME) else 0.12
	# Steady, with a rare tiny dip so the sign feels alive.
	if pulse and fposmod(_t() * 0.31 + float(index) * 1.73, 6.0) < 0.07:
		return 0.55
	return 1.0


func _letter_start(line: int, i: int) -> float:
	return (NEON_FIRST + NEON_STEP * i) if line == 0 else (RACERS_FIRST + RACERS_STEP * i)


func _glow_strength() -> float:
	return 0.88 + 0.12 * sin(clock * 3.0) if pulse else 1.0


## Draw one string as a neon tube: a dim "unlit" copy, a soft halo, then a hot white-tinted core.
func _tube(font: Font, pos: Vector2, text: String, font_size: int, color: Color, b: float, k: float) -> void:
	# The unlit glass tube (always visible, very faint).
	draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color(color, 0.14))
	if b <= 0.01:
		return
	var g := _glow_strength() * b
	# Halo: the same letter copied around itself in two rings, each very see-through.
	for ring in [[9.0, 0.045], [5.0, 0.085], [2.5, 0.16]]:
		var radius: float = ring[0] * k
		for a in 8:
			var dir := Vector2.from_angle(float(a) * TAU / 8.0) * radius
			draw_string(font, pos + dir, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color(color, ring[1] * g))
	# Coloured body, then a hot almost-white core on top.
	draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color(color, b))
	draw_string(font, pos + Vector2(0.5, 0.5) * k, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size,
			Color(color.lerp(Color.WHITE, 0.72), 0.85 * b))


func _draw() -> void:
	var k := _k()
	var o := _origin()
	var font := UI.font()
	var index := 0
	var line_right := 0.0
	var line_mid := 0.0
	for line_no in LINES.size():
		var line: Dictionary = LINES[line_no]
		var text: String = line.text
		var fsize := int(round(float(line.size) * k))
		var spacing: float = float(line.spacing) * k
		# Work out the width of this line so it can be centered.
		var widths: Array[float] = []
		var total := 0.0
		for ch in text:
			var w := font.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x
			widths.append(w)
			total += w
		total += spacing * (text.length() - 1)
		var x := o.x + (DESIGN_SIZE.x * k - total) * 0.5
		var baseline := o.y + float(line.top) * k + font.get_ascent(fsize)
		for i in text.length():
			var b := _brightness(index, _letter_start(line_no, i)) if animated else _brightness(index, -100.0)
			_tube(font, Vector2(x, baseline), text[i], fsize, line.color, b, k)
			x += widths[i] + spacing
			index += 1
		if line_no == 0:
			line_right = x - spacing
			line_mid = baseline - font.get_ascent(fsize) + font.get_height(fsize) * 0.5

	# --- The bar under the sign, growing out from the middle once the letters are on.
	var bar_t := clampf((_t() - (_all_lit_time() + 0.05)) / 0.4, 0.0, 1.0)
	if bar_t > 0.0:
		var bar_y := o.y + 262.0 * k
		var half := 300.0 * k * bar_t
		var cx := o.x + DESIGN_SIZE.x * k * 0.5
		var g := _glow_strength()
		for layer in [[14.0, 0.05], [8.0, 0.1], [4.0, 0.22]]:
			draw_rect(Rect2(cx - half, bar_y - layer[0] * k * 0.5, half * 2.0, layer[0] * k), Color(PINK, layer[1] * g))
		draw_rect(Rect2(cx - half, bar_y - 1.5 * k, half * 2.0, 3.0 * k), Color(PINK.lerp(Color.WHITE, 0.7), 0.95))

	# --- Two frog eyes peeking over the end of the first line. They open after the sign is lit and blink now and then.
	var eye_t := clampf((_t() - (_all_lit_time() + 0.3)) / 0.25, 0.0, 1.0)
	if eye_t > 0.0:
		var blink := 1.0
		var phase := fposmod(_t(), 4.3)
		if phase > 4.1:
			blink = absf(cos((phase - 4.1) / 0.2 * PI))   # closes and reopens in 0.2 s
		var open := eye_t * blink
		for e in 2:
			var c := Vector2(line_right + (46.0 + 40.0 * e) * k, line_mid - 6.0 * k)
			draw_set_transform(c, 0.0, Vector2(1.0, maxf(open, 0.08)))
			for layer in [[22.0, 0.07], [17.0, 0.14]]:
				draw_circle(Vector2.ZERO, layer[0] * k, Color(EYE_GREEN, layer[1] * _glow_strength()))
			draw_circle(Vector2.ZERO, 13.0 * k, Color(EYE_GREEN, 0.95))
			draw_circle(Vector2(0, -3.0 * k), 7.0 * k, Color(1, 1, 0.8, 0.8))
			draw_rect(Rect2(-3.0 * k, -9.0 * k, 6.0 * k, 18.0 * k), Color(0.02, 0.02, 0.06, 0.95))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## The light layer: fast white-cyan streaks that shoot across the sign each time a "sweep" fires.
func _draw_streaks() -> void:
	if not animated:
		return
	var k := _k()
	var o := _origin()
	var w := DESIGN_SIZE.x * k
	for n in SWEEP_COUNT:
		var u := (clock - _sweep_time(n)) / 0.55          # 0 -> 1 as the streak crosses
		if u < 0.0 or u > 1.0:
			continue
		var ease_u := u * u * (3.0 - 2.0 * u)
		# One soft diagonal band of light sliding left to right across the letters.
		var x := o.x - 120.0 * k + (w + 240.0 * k) * ease_u
		var top := o.y + 6.0 * k
		var bottom := o.y + 276.0 * k
		var lean := 70.0 * k
		for band in [[70.0, 0.05], [36.0, 0.09], [14.0, 0.2]]:
			var half: float = band[0] * k * 0.5
			_streaks.draw_colored_polygon(PackedVector2Array([
				Vector2(x - half + lean, top), Vector2(x + half + lean, top),
				Vector2(x + half, bottom), Vector2(x - half, bottom)]), Color(0.75, 1.0, 1.0, band[1]))
		# Thin speed lines that fly through, each fading out behind its bright head.
		for line_i in 6:
			var seed_val := float(line_i * 31 + n * 7)
			var ly := o.y + (30.0 + fposmod(seed_val * 47.0, 230.0)) * k
			var speed := 1.0 + 0.5 * fposmod(seed_val * 13.0, 1.0)
			var head := o.x - 200.0 * k + (w + 500.0 * k) * clampf(u * speed, 0.0, 1.2)
			var tail := 260.0 * k * (0.6 + fposmod(seed_val * 5.0, 1.0))
			var line_color := Color(0.6, 1.0, 1.0, 0.8) if line_i % 2 == 0 else Color(1.0, 0.6, 0.95, 0.8)
			_streaks.draw_polygon(
				PackedVector2Array([Vector2(head - tail, ly - 1.0), Vector2(head, ly - 2.0), Vector2(head, ly + 2.0), Vector2(head - tail, ly + 1.0)]),
				PackedColorArray([Color(line_color, 0.0), line_color, line_color, Color(line_color, 0.0)]))
