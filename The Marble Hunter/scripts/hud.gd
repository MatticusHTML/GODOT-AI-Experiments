class_name Hud
extends CanvasLayer
## Everything drawn on top of the 3D view: time, babies, marbles, sprint meter, arrows to the babies, messages, menus.

signal retry_pressed
signal menu_pressed
signal resume_pressed
signal escape_pressed

const VIGNETTE := """
shader_type canvas_item;
uniform float danger = 0.0;
uniform float hit = 0.0;
void fragment() {
	vec2 uv = UV - 0.5;
	float v = smoothstep(0.32, 0.85, length(uv * vec2(1.0, 0.8)));
	vec3 c = mix(vec3(0.0), vec3(0.55, 0.0, 0.0), max(danger, hit));
	COLOR = vec4(c, v * (0.42 + danger * 0.4) + hit * 0.22);
}
"""

var game: Game
var time_label: Label
var time_sub: Label
var banner_label: Label
var toast_label: Label
var vign_mat: ShaderMaterial
var over_panel: Control
var pause_panel: Control
var options_panel: Control
var paint: Control
var icons: Array[TextureRect] = []
var faces := {}

var _banner_t := 0.0
var _toast_t := 0.0
var _hit := 0.0
var _root: Control
var _t := 0.0


func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	var vign := ColorRect.new()
	vign.set_anchors_preset(Control.PRESET_FULL_RECT)
	vign.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vign_mat = ShaderMaterial.new()
	vign_mat.shader = Shader.new()
	vign_mat.shader.code = VIGNETTE
	vign.material = vign_mat
	_root.add_child(vign)
	for n in Game.BABIES:
		faces[n] = load("res://assets/ui/face_%s.webp" % n)

	paint = Control.new()
	paint.set_anchors_preset(Control.PRESET_FULL_RECT)
	paint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	paint.draw.connect(_paint)
	_root.add_child(paint)

	time_sub = UI.label(_root, "SURVIVED", 20, Color(1.0, 0.45, 0.35), "body", false)
	time_sub.position = Vector2(30, 14)
	time_label = UI.label(_root, "0:00", 66, UI.BONE, "title", false)
	time_label.position = Vector2(28, 30)

	var list := [game.player] + game.npcs
	for i in 4:
		var s := 78.0 if i == 0 else 60.0
		var ic := UI.marble_icon(list[i].kind, s, i == 0)
		ic.anchor_left = 1.0
		ic.anchor_right = 1.0
		var x := -106.0 if i == 0 else -106.0 - 68.0 * i
		ic.offset_left = x
		ic.offset_right = x + s
		ic.offset_top = 20.0 if i == 0 else 29.0
		ic.offset_bottom = ic.offset_top + s
		ic.pivot_offset = Vector2(s, s) * 0.5
		ic.set_meta("m", list[i])
		_root.add_child(ic)
		icons.append(ic)

	banner_label = UI.label(_root, "", 92, UI.RED, "title")
	banner_label.anchor_right = 1.0
	banner_label.anchor_top = 0.17
	banner_label.anchor_bottom = 0.39
	banner_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	banner_label.modulate.a = 0.0
	toast_label = UI.label(_root, "", 32, UI.BONE)
	toast_label.anchor_right = 1.0
	toast_label.anchor_top = 0.70
	toast_label.anchor_bottom = 0.78
	toast_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	toast_label.modulate.a = 0.0


func _clock(seconds: float) -> String:
	var s := int(seconds)
	return "%d:%02d" % [s / 60, s % 60]


# ------------------------------------------------------------------ the painted part
func _text(p: Vector2, t: String, size: int, c: Color, kind := "body", align := HORIZONTAL_ALIGNMENT_CENTER, w := 300.0) -> void:
	var o := p - Vector2(w * 0.5, 0) if align == HORIZONTAL_ALIGNMENT_CENTER else p
	paint.draw_string_outline(UI.font(kind), o, t, align, w, size, maxi(5, size / 5), Color(0.04, 0.01, 0.05, 0.95 * c.a))
	paint.draw_string(UI.font(kind), o, t, align, w, size, c)


func _paint() -> void:
	if game == null or game.over:
		return
	var sz := paint.size
	if game.intro_t > 0.0:
		# black bars during the opening shot
		var h := 78.0 * clampf(game.intro_t * 2.5, 0.0, 1.0)
		paint.draw_rect(Rect2(0, 0, sz.x, h), Color.BLACK)
		paint.draw_rect(Rect2(0, sz.y - h, sz.x, h), Color.BLACK)
		return
	_babies(Vector2(sz.x * 0.5, 0))
	if not game.player_dead:
		_meter(Vector2(sz.x * 0.5, sz.y))
		_arrows(sz)


## Top middle: who is awake, and how long until the next one.
func _babies(o: Vector2) -> void:
	var n := game.babies.size()
	for i in 3:
		var c := o + Vector2((i - 1) * 92.0, 58.0)
		var awake := i < n
		var next := i == n and not game.player_dead
		paint.draw_circle(c, 40.0, Color(0.05, 0.02, 0.08, 0.80), true, -1.0, true)
		if awake:
			var f: Texture2D = faces[game.babies[i].who]
			paint.draw_texture_rect(f, Rect2(c - Vector2(39, 41), Vector2(78, 78)), false)
			paint.draw_arc(c, 40.0, 0, TAU, 48, UI.RED, 5.0, true)
		else:
			_text(c + Vector2(0, 14), "?", 40, Color(0.55, 0.48, 0.62), "title", HORIZONTAL_ALIGNMENT_CENTER, 80)
			paint.draw_arc(c, 40.0, 0, TAU, 48, Color(0.45, 0.38, 0.52, 0.8), 4.0, true)
			if next:
				var left := clampf(1.0 - fmod(game.elapsed, Game.BABY_EVERY) / Game.BABY_EVERY, 0.0, 1.0)
				paint.draw_arc(c, 40.0, -PI * 0.5, -PI * 0.5 + TAU * (1.0 - left), 48, Color(1.0, 0.66, 0.25), 6.0, true)
	if n < 3 and not game.player_dead:
		var s := ceili(Game.BABY_EVERY * n - game.elapsed)
		var hot := s <= 10
		var pulse := 1.0 + (0.12 * absf(sin(_t * PI)) if hot else 0.0)
		_text(o + Vector2(0, 130), "NEXT BABY IN %s" % _clock(maxi(s, 0)), int(24 * pulse), Color(1.0, 0.35, 0.22) if hot else UI.BONE, "body", HORIZONTAL_ALIGNMENT_CENTER, 400)
	elif not game.player_dead:
		_text(o + Vector2(0, 130), "ALL THREE ARE AWAKE", 24, Color(1.0, 0.35, 0.22), "body", HORIZONTAL_ALIGNMENT_CENTER, 400)


## Bottom middle: sprint and jump.
func _meter(o: Vector2) -> void:
	var p := game.player
	var k: Dictionary = MarbleKinds.LIST[p.kind]
	var v := clampf(p.boost_ready(), 0.0, 1.0)
	var full := v >= 1.0 and p.boost_t <= 0.0
	var w := 380.0
	var r := Rect2(o + Vector2(-w * 0.5, -58), Vector2(w, 30))
	paint.draw_style_box(UI.box(Color(0.05, 0.02, 0.08, 0.82), Color(1.0, 0.88, 0.62) if full else Color(0.5, 0.43, 0.55), 3, 15, 0), r)
	if v > 0.03:
		var c: Color = k["color"]
		var fill := UI.box(c.lightened(0.1) if full else c.darkened(0.35), Color.TRANSPARENT, 0, 11, 0)
		paint.draw_style_box(fill, Rect2(r.position + Vector2(5, 5), Vector2(maxf((w - 10) * v, 22), 20)))
		paint.draw_style_box(UI.box(Color(1, 1, 1, 0.28), Color.TRANSPARENT, 0, 5, 0), Rect2(r.position + Vector2(12, 8), Vector2(maxf((w - 24) * v, 10), 5)))
	_key(o + Vector2(-w * 0.5, -84), "SHIFT", "sprint", full)
	_key(o + Vector2(w * 0.5 - 178, -84), "SPACE", "jump", p.on_ground and p.dazed <= 0.0)
	if p.dazed > 0.0:
		_text(o + Vector2(0, -118), "DIZZY!", 40, Color(1.0, 0.85, 0.3), "title", HORIZONTAL_ALIGNMENT_CENTER, 300)


func _key(p: Vector2, key: String, what: String, on: bool) -> void:
	var a := 1.0 if on else 0.5
	paint.draw_style_box(UI.box(Color(0.95, 0.89, 0.76, a), Color(0.55, 0.45, 0.35, a), 2, 7, 0), Rect2(p + Vector2(0, -22), Vector2(78, 30)))
	paint.draw_string(UI.font(), p + Vector2(0, 0), key, HORIZONTAL_ALIGNMENT_CENTER, 78, 19, Color(0.13, 0.06, 0.12, a))
	_text(p + Vector2(88, 0), what, 23, Color(UI.BONE, a), "body", HORIZONTAL_ALIGNMENT_LEFT, 120)


## Arrows at the edge of the screen toward babies you can't see.
func _arrows(sz: Vector2) -> void:
	var cam := game.cam.cam
	for b in game.babies:
		var head := b.global_position + Vector3(0, 6, 0)
		var d := game.player.global_position.distance_to(b.global_position)
		var s := cam.unproject_position(head)
		var behind := cam.is_position_behind(head)
		if not behind and Rect2(Vector2(20, 20), sz - Vector2(40, 40)).has_point(s):
			continue
		var loc := cam.global_transform.affine_inverse() * head
		var dir := Vector2(loc.x, -loc.y * 0.25 + maxf(loc.z, 0.0)).normalized()
		var c := sz * 0.5
		var e := sz * 0.5 - Vector2(84, 92)
		var k := minf(e.x / maxf(absf(dir.x), 0.001), e.y / maxf(absf(dir.y), 0.001))
		var p := c + dir * k
		p.y = clampf(p.y, 190.0, sz.y - 150.0)
		var near := clampf(1.0 - (d - 10.0) / 60.0, 0.0, 1.0)
		var r := 26.0 + 10.0 * near + (3.0 * sin(_t * 9.0) if near > 0.5 else 0.0)
		var col := Color(1.0, 0.72, 0.3).lerp(Color(1.0, 0.12, 0.06), near)
		var t := dir.orthogonal()
		var tip := p + dir * (r + 24.0)
		paint.draw_colored_polygon(PackedVector2Array([tip, p + dir * (r - 4.0) + t * 20.0, p + dir * (r - 4.0) - t * 20.0]), col)
		paint.draw_circle(p, r, Color(0.05, 0.02, 0.08, 0.85), true, -1.0, true)
		paint.draw_texture_rect(faces[b.who], Rect2(p - Vector2(r, r), Vector2(r, r) * 2.0), false)
		paint.draw_arc(p, r, 0, TAU, 40, col, 4.0, true)
		_text(p + Vector2(0, r + 26.0), "%d m" % int(d), 20, UI.BONE, "body", HORIZONTAL_ALIGNMENT_CENTER, 100)


# ------------------------------------------------------------------ messages
func set_danger(v: float) -> void:
	vign_mat.set_shader_parameter("danger", v)


func flash() -> void:
	_hit = 1.0


func banner(text: String, seconds: float) -> void:
	banner_label.text = text
	banner_label.modulate.a = 1.0
	_banner_t = seconds
	banner_label.pivot_offset = banner_label.size * 0.5
	banner_label.scale = Vector2.ONE * 1.5
	create_tween().tween_property(banner_label, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func toast(text: String) -> void:
	toast_label.text = text
	toast_label.modulate.a = 1.0
	_toast_t = 3.0


func marble_lost(m: Marble) -> void:
	for ic in icons:
		if ic.get_meta("m") == m:
			(ic.material as ShaderMaterial).set_shader_parameter("lost", 1.0)
			ic.scale = Vector2.ONE * 1.6
			create_tween().tween_property(ic, "scale", Vector2.ONE * 0.92, 0.4).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)


func show_game_over(seconds: float, best: float, new_best: bool, broken: int) -> void:
	time_label.visible = false
	time_sub.visible = false
	for ic in icons:
		ic.visible = false
	var v := UI.panel(_root, "THE BABIES GOT YOU")
	over_panel = v.get_meta("shade")
	UI.label(v, _clock(seconds), 96, UI.BONE, "title")
	UI.label(v, "New best time!" if new_best else "Best: %s" % _clock(best), 28, Color(1.0, 0.80, 0.35) if new_best else UI.DIM)
	UI.label(v, "%d babies awake     %d pieces of the town broken" % [game.babies.size(), broken] if game.babies.size() > 1 else "1 baby awake     %d pieces of the town broken" % broken, 22, UI.DIM)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 16)
	v.add_child(row)
	var b := UI.button(row, "Try again  (R)", func(): retry_pressed.emit(), 300, 28, true)
	UI.button(row, "Main menu  (M)", func(): menu_pressed.emit(), 300, 28)
	# not right away, or somebody still hammering Space would skip this screen
	var tw := b.create_tween()
	tw.tween_interval(0.9)
	tw.tween_callback(b.grab_focus)


func show_pause(on: bool) -> void:
	if options_panel != null and is_instance_valid(options_panel):
		options_panel.queue_free()
	options_panel = null
	if pause_panel != null and is_instance_valid(pause_panel):
		pause_panel.queue_free()
	pause_panel = null
	if not on:
		return
	var v := UI.panel(_root, "PAUSED")
	pause_panel = v.get_meta("shade")
	var first := UI.button(v, "Resume  (Esc)", func(): resume_pressed.emit(), 360, 28, true)
	UI.button(v, "Restart  (R)", func(): retry_pressed.emit(), 360, 28)
	UI.button(v, "Options", func():
		pause_panel.visible = false
		options_panel = UI.options(_root, func():
			game.cam._sens = 0.0035 * Options.mouse
			if pause_panel != null:
				pause_panel.visible = true), 360, 28)
	UI.button(v, "Main menu  (M)", func(): menu_pressed.emit(), 360, 28)
	first.grab_focus.call_deferred()


func _process(delta: float) -> void:
	_t += delta
	_hit = maxf(_hit - delta * 1.8, 0.0)
	vign_mat.set_shader_parameter("hit", _hit)
	time_label.text = _clock(game.elapsed)
	var show := game.intro_t <= 0.0 and not game.over
	time_label.visible = show
	time_sub.visible = show
	for ic in icons:
		ic.visible = show
	if _banner_t > 0.0:
		_banner_t -= delta
		if _banner_t < 0.6:
			banner_label.modulate.a = maxf(_banner_t / 0.6, 0.0)
	if _toast_t > 0.0:
		_toast_t -= delta
		if _toast_t < 1.0:
			toast_label.modulate.a = maxf(_toast_t, 0.0)
	paint.queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey):
		return
	var k := event as InputEventKey
	if not k.pressed or k.echo:
		return
	match k.physical_keycode:
		KEY_ESCAPE:
			if options_panel != null and is_instance_valid(options_panel):
				options_panel.get_meta("done").call()
				options_panel = null
			else:
				escape_pressed.emit()
		KEY_R:
			retry_pressed.emit()
		KEY_M:
			if over_panel != null or pause_panel != null:
				menu_pressed.emit()
