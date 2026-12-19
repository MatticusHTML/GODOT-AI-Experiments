extends Node2D
## ANIMATION CURVES: LINEAR vs CUBIC vs MAKIMA. The same keyframes, three interpolation modes, running on real
## AnimationPlayer value tracks. Cubic (a classic spline) swings PAST the keys and wobbles around plateaus. Makima
## (new in the 4.x series, `Animation.INTERPOLATION_MAKIMA`) stays smooth but never overshoots.
## Drag the white key dots up and down in the graph to see how each mode reacts.
##
## NODE:  Animation  with  track_set_interpolation_type(track, Animation.INTERPOLATION_MAKIMA)
##        (also INTERPOLATION_MAKIMA_ANGLE for rotations, so they take the short way round)
## NEEDS: lib/kit.gd  lib/synth.gd  lib/kin_input.gd  shaders/backdrop.gdshader

const NAMES := ["LINEAR", "CUBIC", "MAKIMA"]
const MODES := [Animation.INTERPOLATION_LINEAR, Animation.INTERPOLATION_CUBIC, Animation.INTERPOLATION_MAKIMA]
const COLORS := [Color("#d8dcff"), Color("#ff9a3d"), Color("#7dff9b")]
const SETS := [
	{"name": "one big step", "vals": [0.1, 0.1, 0.1, 0.1, 0.9, 0.9, 0.9, 0.9, 0.9]},
	{"name": "plateaus and jumps", "vals": [0.1, 0.1, 0.9, 0.9, 0.1, 0.1, 0.9, 0.9, 0.1]},
	{"name": "sharp peak", "vals": [0.1, 0.12, 0.2, 0.95, 0.25, 0.12, 0.1, 0.1, 0.1]},
	{"name": "gentle waves", "vals": [0.3, 0.6, 0.4, 0.8, 0.5, 0.7, 0.3, 0.55, 0.3]},
	{"name": "stairs", "vals": [0.1, 0.1, 0.3, 0.3, 0.5, 0.5, 0.7, 0.7, 0.9]},
	{"name": "ramp then hold", "vals": [0.1, 0.25, 0.4, 0.55, 0.7, 0.9, 0.9, 0.9, 0.9]},
]
const LENGTH := 4.0
const GRAPH := Rect2(60, 150, 640, 420)

var v0 := 0.0
var v1 := 0.0
var v2 := 0.0
var anim: Animation
var player: AnimationPlayer
var tracks: Array[int] = []
var keys: Array[float] = []
var set_idx := 0
var drag_key := -1
var hud: Label
var over := [0.0, 0.0, 0.0]
var paused := false

func _ready() -> void:
	KinInput.setup()
	Kit.backdrop(self, 3, Color("#161038"), Color("#2a1c66"), Color("#7dff9b"))
	anim = Animation.new()
	anim.length = LENGTH
	anim.loop_mode = Animation.LOOP_NONE   # no wrap-around, so the curves are judged on their own keys; we restart it by hand
	for i in 3:
		var tr := anim.add_track(Animation.TYPE_VALUE)
		anim.track_set_path(tr, NodePath(".:v%d" % i))
		anim.track_set_interpolation_type(tr, MODES[i])
		tracks.append(tr)
	player = AnimationPlayer.new()
	add_child(player)
	var lib := AnimationLibrary.new()
	lib.add_animation("curves", anim)
	player.add_animation_library("", lib)
	player.root_node = NodePath("..")
	_load_set(0)
	player.play("curves")
	hud = Kit.hud_label(self, Vector2(740, 150), 16)
	Kit.label(self, "ANIMATION CURVES", Vector2(60, 30), 36, Color.WHITE)
	Kit.label(self, "same keys, three interpolation modes", Vector2(62, 80), 16, Color("#ffe9a8"))

func _load_set(i: int) -> void:
	set_idx = i
	keys.clear()
	for v in SETS[i]["vals"]:
		keys.append(v)
	_rebuild_keys()

func _rebuild_keys() -> void:
	for tr in tracks:
		while anim.track_get_key_count(tr) > 0:
			anim.track_remove_key(tr, 0)
		for k in keys.size():
			anim.track_insert_key(tr, LENGTH * float(k) / (keys.size() - 1), keys[k])

func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("ui_right"):
		_load_set((set_idx + 1) % SETS.size())
	elif e.is_action_pressed("ui_left"):
		_load_set((set_idx + SETS.size() - 1) % SETS.size())
	elif e is InputEventKey and e.pressed and not e.echo and e.keycode == KEY_SPACE:
		paused = not paused
		if paused:
			player.pause()
		else:
			player.play("curves", -1.0, 1.0, false)
	elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
			drag_key = _key_at(Kit.mouse(self))
		else:
			drag_key = -1
	elif e is InputEventMouseMotion and drag_key >= 0:
		var m := Kit.mouse(self)
		keys[drag_key] = clampf(1.0 - (m.y - GRAPH.position.y) / GRAPH.size.y, 0.0, 1.0)
		_rebuild_keys()

func _key_at(m: Vector2) -> int:
	for k in keys.size():
		var p := _pt(float(k) / (keys.size() - 1) * LENGTH, keys[k])
		if p.distance_to(m) < 18.0:
			return k
	return -1

func _pt(t: float, v: float) -> Vector2:
	return Vector2(GRAPH.position.x + t / LENGTH * GRAPH.size.x, GRAPH.position.y + (1.0 - v) * GRAPH.size.y)

func _process(_dt: float) -> void:
	if not paused and not player.is_playing():
		player.play("curves")
	var lo := 1.0
	var hi := 0.0
	for v in keys:
		lo = minf(lo, v)
		hi = maxf(hi, v)
	var vals := [v0, v1, v2]
	for i in 3:
		over[i] = maxf(over[i] * 0.97, maxf(maxf(0.0, vals[i] - hi), maxf(0.0, lo - vals[i])))
	var lines := PackedStringArray()
	lines.append("key set: %s   (Left / Right)" % SETS[set_idx]["name"])
	lines.append("")
	for i in 3:
		lines.append("%-7s now %.2f    worst overshoot %.0f%%" % [NAMES[i], vals[i], over[i] * 100.0])
	lines.append("")
	lines.append("Space pauses.  Drag the dots in the graph.")
	lines.append("")
	lines.append("Overshoot = going past the highest or lowest key")
	lines.append("(red lines). Makima is usually calmer than cubic,")
	lines.append("but compare the key sets: it is not a guarantee.")
	hud.text = "\n".join(lines)
	queue_redraw()

func _draw() -> void:
	draw_rect(GRAPH.grow(8), Color(0, 0, 0, 0.35))
	draw_rect(GRAPH, Color(0.05, 0.03, 0.15, 0.7))
	for k in 5:
		var y := GRAPH.position.y + GRAPH.size.y * k / 4.0
		draw_line(Vector2(GRAPH.position.x, y), Vector2(GRAPH.end.x, y), Color(1, 1, 1, 0.08), 1.0)
	var lo := 1.0
	var hi := 0.0
	for v in keys:
		lo = minf(lo, v)
		hi = maxf(hi, v)
	draw_line(_pt(0, hi), _pt(LENGTH, hi), Color(1, 0.4, 0.5, 0.5), 1.5)
	draw_line(_pt(0, lo), _pt(LENGTH, lo), Color(1, 0.4, 0.5, 0.5), 1.5)
	# curves, sampled straight from the Animation
	for i in 3:
		var pts := PackedVector2Array()
		for s in range(0, 161):
			var t := LENGTH * float(s) / 160.0
			pts.append(_pt(t, float(anim.value_track_interpolate(tracks[i], t))))
		draw_polyline(pts, COLORS[i], 3.0 if i == 2 else 2.0, true)
	for k in keys.size():
		var p := _pt(float(k) / (keys.size() - 1) * LENGTH, keys[k])
		draw_circle(p, 8.0, Color.WHITE)
		draw_circle(p, 5.0, Color("#25103d"))
	# playhead
	var t_now := player.current_animation_position
	draw_line(_pt(t_now, 0.0), _pt(t_now, 1.0), Color(1, 1, 1, 0.5), 2.0)
	# legend
	for i in 3:
		draw_line(Vector2(GRAPH.position.x + 12 + i * 130, GRAPH.end.y + 36), Vector2(GRAPH.position.x + 44 + i * 130, GRAPH.end.y + 36), COLORS[i], 4.0)
		draw_string(ThemeDB.fallback_font, Vector2(GRAPH.position.x + 52 + i * 130, GRAPH.end.y + 41), NAMES[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 16, COLORS[i])
	# three balls riding the three curves
	var vals := [v0, v1, v2]
	for i in 3:
		var x := 820.0 + i * 140.0
		draw_line(Vector2(x, GRAPH.position.y), Vector2(x, GRAPH.end.y), Color(1, 1, 1, 0.12), 2.0)
		draw_line(Vector2(x - 40, _pt(0, hi).y), Vector2(x + 40, _pt(0, hi).y), Color(1, 0.4, 0.5, 0.45), 1.5)
		draw_line(Vector2(x - 40, _pt(0, lo).y), Vector2(x + 40, _pt(0, lo).y), Color(1, 0.4, 0.5, 0.45), 1.5)
		var p := Vector2(x, GRAPH.position.y + (1.0 - float(vals[i])) * GRAPH.size.y)
		var outside := float(vals[i]) > hi + 0.002 or float(vals[i]) < lo - 0.002
		draw_circle(p, 22.0, Color("#25103d"))
		draw_circle(p, 18.0, Color("#ff4d6d") if outside else COLORS[i])
		draw_string(ThemeDB.fallback_font, Vector2(x - 28, GRAPH.end.y + 41), NAMES[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 14, COLORS[i])

func debug_state() -> Dictionary:
	var lo := 1.0
	var hi := 0.0
	for v in keys:
		lo = minf(lo, v)
		hi = maxf(hi, v)
	var worst := [0.0, 0.0, 0.0]
	for i in 3:
		for s in range(0, 401):
			var t := LENGTH * float(s) / 400.0
			var v := float(anim.value_track_interpolate(tracks[i], t))
			worst[i] = maxf(worst[i], maxf(maxf(0.0, v - hi), maxf(0.0, lo - v)))
	return {"set": SETS[set_idx]["name"], "overshoot_linear": snappedf(worst[0], 0.001), "overshoot_cubic": snappedf(worst[1], 0.001), "overshoot_makima": snappedf(worst[2], 0.001), "t": snappedf(player.current_animation_position, 0.01)}
