extends Control
## The main menu: one animated tile per demo, category tabs, keyboard / mouse / gamepad.
## Not part of any demo, so you never need to copy this into another game.

const TILE := Vector2(284, 132)
const COLS := 4

var _tiles: Array[Tile] = []
var _visible_tiles: Array[Tile] = []
var _sel := 0
var _cat := "all"
var _grid: GridContainer
var _scroll: ScrollContainer
var _tab_buttons := {}
var _quit_armed := 0.0
var _toast: Label
var _title_a: Label
var _title_b: Label
var _t := 0.0

func _ready() -> void:
	KinInput.setup()
	Engine.time_scale = 1.0
	# jump straight into a demo:   -- --demo=platformer
	if not DemoRegistry.arg_used:
		DemoRegistry.arg_used = true
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--demo=") and not a.substr(7).begins_with("menu"):
				DemoRegistry.pending_id = a.substr(7)
				get_tree().change_scene_to_file.call_deferred("res://app/host.tscn")
				return
	Kit.backdrop(self, 0, Color("#0d0430"), Color("#ff3d8b"), Color("#33e6ff"))
	_build_header()
	_build_tabs()
	_build_grid()
	_build_footer()
	_apply_filter("all")

func _build_header() -> void:
	_title_b = _mk_title(Color("#33e6ff"))
	_title_a = _mk_title(Color("#ffffff"))
	_title_b.position = Vector2(54, 22)
	_title_a.position = Vector2(50, 20)
	var sub := Label.new()
	sub.text = "a playable shelf of art styles, movement feels, ragdolls and game-feel tricks"
	sub.position = Vector2(54, 82)
	sub.add_theme_font_size_override("font_size", 16)
	sub.add_theme_color_override("font_color", Color("#ffb3d6"))
	add_child(sub)

func _mk_title(col: Color) -> Label:
	var l := Label.new()
	l.text = "VISUAL STYLES  &  KINETICS LIBRARY"
	l.add_theme_font_size_override("font_size", 44)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color(0.1, 0.0, 0.25, 0.9))
	l.add_theme_constant_override("outline_size", 8)
	add_child(l)
	return l

func _build_tabs() -> void:
	var row := HBoxContainer.new()
	row.position = Vector2(50, 118)
	row.add_theme_constant_override("separation", 10)
	add_child(row)
	var all_cats: Array = [{"id": "all", "name": "ALL", "color": "#ffffff"}]
	all_cats.append_array(DemoRegistry.CATS)
	for c in all_cats:
		var b := Button.new()
		b.text = "  " + c["name"] + "  "
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_size_override("font_size", 16)
		b.pressed.connect(_apply_filter.bind(c["id"]))
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.1, 0.07, 0.25, 0.8)
		sb.set_corner_radius_all(14)
		sb.set_border_width_all(2)
		sb.border_color = Color(c["color"]).darkened(0.3)
		b.add_theme_stylebox_override("normal", sb)
		var sh := sb.duplicate()
		sh.bg_color = Color(c["color"]).darkened(0.55)
		b.add_theme_stylebox_override("hover", sh)
		b.add_theme_stylebox_override("pressed", sh)
		b.add_theme_color_override("font_color", Color(c["color"]).lightened(0.2))
		row.add_child(b)
		_tab_buttons[c["id"]] = b

func _build_grid() -> void:
	_scroll = ScrollContainer.new()
	add_child(_scroll)
	_scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_scroll.offset_top = 168
	_scroll.offset_bottom = -44
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(center)
	_grid = GridContainer.new()
	_grid.columns = COLS
	_grid.add_theme_constant_override("h_separation", 16)
	_grid.add_theme_constant_override("v_separation", 16)
	center.add_child(_grid)
	var i := 0
	for d in DemoRegistry.DEMOS:
		var t := Tile.new()
		t.setup(d, i)
		t.custom_minimum_size = TILE
		t.chosen.connect(_launch.bind(d["id"]))
		t.hovered.connect(_on_hover)
		_tiles.append(t)
		i += 1

func _build_footer() -> void:
	var f := Label.new()
	f.text = "arrows: choose     Enter / click: play     Q E: category     Esc: quit"
	f.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	f.position = Vector2(54, 686)
	f.add_theme_font_size_override("font_size", 14)
	f.add_theme_color_override("font_color", Color("#9aa7ff"))
	f.anchor_top = 1.0
	f.anchor_bottom = 1.0
	f.offset_top = -30
	f.offset_left = 54
	add_child(f)
	_toast = Label.new()
	_toast.text = ""
	_toast.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_toast.anchor_left = 1.0
	_toast.anchor_right = 1.0
	_toast.anchor_top = 1.0
	_toast.anchor_bottom = 1.0
	_toast.offset_left = -330
	_toast.offset_top = -30
	_toast.add_theme_font_size_override("font_size", 14)
	_toast.add_theme_color_override("font_color", Color("#ffd23f"))
	add_child(_toast)

func _apply_filter(cat: String) -> void:
	_cat = cat
	for t in _grid.get_children():
		_grid.remove_child(t)
	_visible_tiles.clear()
	for t in _tiles:
		if cat == "all" or t.demo["cat"] == cat:
			_grid.add_child(t)
			_visible_tiles.append(t)
	for k in _tab_buttons:
		(_tab_buttons[k] as Button).modulate = Color.WHITE if k == cat else Color(1, 1, 1, 0.55)
	_sel = 0
	_refresh_selection()
	Synth.play(self, "tick", -6.0)

func _on_hover(t: Tile) -> void:
	var i := _visible_tiles.find(t)
	if i >= 0 and i != _sel:
		_sel = i
		_refresh_selection(false)

func _refresh_selection(scroll := true) -> void:
	for i in _visible_tiles.size():
		_visible_tiles[i].set_selected(i == _sel)
	if scroll and _sel < _visible_tiles.size():
		_scroll.ensure_control_visible(_visible_tiles[_sel])

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo:
		match e.keycode:
			KEY_Q: _cycle_cat(-1)
			KEY_E: _cycle_cat(1)
	if e is InputEventJoypadButton and e.pressed:
		if e.button_index == JOY_BUTTON_LEFT_SHOULDER: _cycle_cat(-1)
		elif e.button_index == JOY_BUTTON_RIGHT_SHOULDER: _cycle_cat(1)
	var n := _visible_tiles.size()
	if n == 0:
		return
	var moved := false
	if e.is_action_pressed("ui_right"):
		_sel = mini(_sel + 1, n - 1); moved = true
	elif e.is_action_pressed("ui_left"):
		_sel = maxi(_sel - 1, 0); moved = true
	elif e.is_action_pressed("ui_down"):
		_sel = mini(_sel + COLS, n - 1); moved = true
	elif e.is_action_pressed("ui_up"):
		_sel = maxi(_sel - COLS, 0); moved = true
	if moved:
		_refresh_selection()
		Synth.play(self, "tick", -4.0)
		get_viewport().set_input_as_handled()
		return
	if e.is_action_pressed("ui_accept"):
		_launch(_visible_tiles[_sel].demo["id"])
	elif e.is_action_pressed("ui_cancel"):
		if _quit_armed > 0.0:
			get_tree().quit()
		else:
			_quit_armed = 1.6
			_toast.text = "press Esc again to quit"

func _cycle_cat(dir: int) -> void:
	var ids: Array = ["all"]
	for c in DemoRegistry.CATS:
		ids.append(c["id"])
	var i := ids.find(_cat)
	_apply_filter(ids[(i + dir + ids.size()) % ids.size()])

func _launch(id: String) -> void:
	Synth.play(self, "ok")
	DemoRegistry.pending_id = id
	get_tree().change_scene_to_file("res://app/host.tscn")

func _process(delta: float) -> void:
	_t += delta
	if _title_a:
		var w := sin(_t * 1.3) * 0.004
		_title_a.rotation = w
		_title_b.rotation = w
		_title_b.position = Vector2(54 + sin(_t * 2.1) * 2.0, 22 + cos(_t * 1.7) * 2.0)
	if _quit_armed > 0.0:
		_quit_armed -= delta
		if _quit_armed <= 0.0:
			_toast.text = ""

# ---------------------------------------------------------------------------------------------
class Tile extends Control:
	signal chosen
	signal hovered(tile)
	var demo := {}
	var index := 0
	var accent := Color.WHITE
	var selected := false
	var _t := 0.0
	var _style := StyleBoxFlat.new()

	func setup(d: Dictionary, i: int) -> void:
		demo = d
		index = i
		accent = DemoRegistry.cat_color(d["cat"])
		mouse_filter = Control.MOUSE_FILTER_STOP
		_style.set_corner_radius_all(16)
		_style.set_border_width_all(2)
		_t = randf() * 10.0

	func _ready() -> void:
		pivot_offset = size * 0.5
		mouse_entered.connect(func(): hovered.emit(self))

	func _gui_input(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			chosen.emit()

	func set_selected(on: bool) -> void:
		selected = on
		pivot_offset = size * 0.5
		var tw := create_tween()
		tw.tween_property(self, "scale", Vector2(1.06, 1.06) if on else Vector2.ONE, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		z_index = 5 if on else 0

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _draw() -> void:
		_style.bg_color = Color(0.09, 0.06, 0.22, 0.94) if not selected else Color(0.14, 0.09, 0.33, 0.97)
		_style.border_color = accent if selected else accent.darkened(0.55)
		_style.set_border_width_all(3 if selected else 2)
		if selected:
			_style.shadow_color = Color(accent.r, accent.g, accent.b, 0.35 + 0.15 * sin(_t * 5.0))
			_style.shadow_size = 14
		else:
			_style.shadow_size = 0
		draw_style_box(_style, Rect2(Vector2.ZERO, size))
		# icon plate
		var plate := Rect2(14, 14, 86, size.y - 28)
		draw_rect(plate, Color(accent.r, accent.g, accent.b, 0.14 if not selected else 0.24), true)
		Icons.draw(self, demo["icon"], plate, accent.lightened(0.15), _t)
		var f := ThemeDB.fallback_font
		draw_string(f, Vector2(114, 38), demo["title"], HORIZONTAL_ALIGNMENT_LEFT, size.x - 124, 19, Color.WHITE)
		draw_multiline_string(f, Vector2(114, 62), demo["tagline"], HORIZONTAL_ALIGNMENT_LEFT, size.x - 126, 13, 3, Color("#b9c2ff"))
		if demo.has("node"):
			draw_string(f, Vector2(114, size.y - 12), demo["node"], HORIZONTAL_ALIGNMENT_LEFT, size.x - 124, 11, Color("#7dff9b"))
		# dimension chip
		var chip := Rect2(20, size.y - 32, 34, 17)
		draw_rect(chip, accent.darkened(0.5), true)
		draw_string(f, Vector2(chip.position.x + 7, chip.position.y + 13), demo["dim"], HORIZONTAL_ALIGNMENT_LEFT, -1, 12, accent.lightened(0.4))

# ---------------------------------------------------------------------------------------------
## Little animated icons drawn with code, one per demo.
class Icons:
	static func draw(c: CanvasItem, id: String, r: Rect2, col: Color, t: float) -> void:
		var p := r.get_center()
		var s := minf(r.size.x, r.size.y) * 0.5
		var dim := Color(col.r, col.g, col.b, 0.5)
		match id:
			"ragdoll", "ragdoll3d":
				_figure(c, p + Vector2(0, s * 0.1), s * 0.85, col, t)
				if id == "ragdoll3d":
					var b := p + Vector2(s * 0.45, s * 0.62)
					var k := s * 0.3
					c.draw_polyline(PackedVector2Array([b, b + Vector2(k, -k * 0.5), b + Vector2(k, k * 0.5) - Vector2(0, k), b + Vector2(0, -k)]), dim, 2.0)
					c.draw_rect(Rect2(b.x - k, b.y - k * 0.5, k, k), dim, false, 2.0)
			"platformer":
				var st := PackedVector2Array([p + Vector2(-s, s * 0.8), p + Vector2(-s, s * 0.35), p + Vector2(-s * 0.35, s * 0.35), p + Vector2(-s * 0.35, -s * 0.1), p + Vector2(s * 0.3, -s * 0.1), p + Vector2(s * 0.3, -s * 0.55), p + Vector2(s, -s * 0.55)])
				c.draw_polyline(st, dim, 4.0)
				var j := absf(sin(t * 2.4)) * s * 0.55
				c.draw_rect(Rect2(p.x - s * 0.15 - s * 0.45, p.y + s * 0.35 - s * 0.32 - j, s * 0.3, s * 0.32), col)
			"twin":
				c.draw_arc(p, s * 0.42, 0.0, TAU, 28, col, 3.0)
				var a := t * 1.3
				var d := Vector2(cos(a), sin(a))
				c.draw_line(p + d * s * 0.5, p + d * s * 0.9, col, 4.0)
				for i in 3:
					var k := fposmod(t * 1.2 + i * 0.33, 1.0)
					c.draw_circle(p + d * (s * 0.55 + k * s * 0.6), 3.0, dim)
			"floaty":
				var bob := sin(t * 1.6) * s * 0.12
				c.draw_circle(p + Vector2(0, -s * 0.2 + bob), s * 0.5, col)
				var knot := p + Vector2(0, s * 0.3 + bob)
				c.draw_line(knot, p + Vector2(sin(t * 2.0) * 6.0, s * 0.95), dim, 2.0)
				c.draw_circle(p + Vector2(-s * 0.18, -s * 0.38 + bob), s * 0.12, Color(1, 1, 1, 0.5))
			"racer":
				var a := sin(t * 1.6) * 0.45
				c.draw_set_transform(p, a, Vector2.ONE)
				c.draw_rect(Rect2(-s * 0.55, -s * 0.28, s * 1.1, s * 0.56), col)
				c.draw_rect(Rect2(s * 0.08, -s * 0.2, s * 0.25, s * 0.4), Color(0, 0, 0, 0.45))
				c.draw_line(Vector2(-s * 0.55, -s * 0.28), Vector2(-s * 1.0, -s * 0.5), dim, 3.0)
				c.draw_line(Vector2(-s * 0.55, s * 0.28), Vector2(-s * 1.0, s * 0.5), dim, 3.0)
				c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			"grapple":
				var anchor := p + Vector2(-s * 0.5, -s * 0.8)
				var ang := sin(t * 1.6) * 0.9
				var tip := anchor + Vector2(sin(ang), cos(ang)) * s * 1.3
				c.draw_line(anchor, tip, dim, 3.0)
				c.draw_circle(anchor, 5.0, col)
				c.draw_circle(tip, s * 0.2, col)
			"dash":
				c.draw_rect(Rect2(r.position.x + 4, r.position.y + 6, 6, r.size.y - 12), dim)
				var k := fposmod(t * 1.1, 1.0)
				for i in 3:
					var y := p.y - s * 0.4 + i * s * 0.4
					c.draw_line(Vector2(p.x - s * 0.8 + k * 20.0, y), Vector2(p.x - s * 0.1 + k * 20.0, y), dim, 2.0)
				c.draw_polyline(PackedVector2Array([p + Vector2(s * 0.1, -s * 0.5), p + Vector2(s * 0.7, 0), p + Vector2(s * 0.1, s * 0.5)]), col, 5.0)
			"tank":
				c.draw_rect(Rect2(p.x - s * 0.7, p.y - s * 0.05, s * 1.4, s * 0.55), dim)
				c.draw_rect(Rect2(p.x - s * 0.6, p.y + s * 0.5, s * 1.2, s * 0.2), col)
				var a := -0.5 + sin(t * 1.4) * 0.5
				c.draw_circle(p + Vector2(0, -s * 0.1), s * 0.3, col)
				c.draw_line(p + Vector2(0, -s * 0.1), p + Vector2(cos(a), sin(a)) * s * 1.0 + Vector2(0, -s * 0.1), col, 6.0)
			"ball":
				var roll := t * 2.0
				c.draw_circle(p, s * 0.55, col)
				c.draw_circle(p + Vector2(-s * 0.18, -s * 0.2), s * 0.15, Color(1, 1, 1, 0.5))
				for i in 3:
					var a := roll + i * TAU / 3.0
					c.draw_line(p, p + Vector2(cos(a), sin(a)) * s * 0.55, Color(0, 0, 0, 0.35), 2.0)
				c.draw_line(Vector2(p.x - s * 1.0, p.y + s * 0.62), Vector2(p.x + s * 1.0, p.y + s * 0.62), dim, 3.0)
			"hover":
				var bob := sin(t * 2.0) * s * 0.08
				c.draw_set_transform(p + Vector2(0, bob), -0.12, Vector2(1, 0.45))
				c.draw_circle(Vector2.ZERO, s * 0.7, col)
				c.draw_set_transform(p + Vector2(0, s * 0.55), 0.0, Vector2(1.0, 0.25))
				c.draw_circle(Vector2.ZERO, s * (0.6 + 0.1 * sin(t * 4.0)), dim)
				c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			"juice":
				var k := 0.7 + 0.3 * sin(t * 6.0)
				for i in 10:
					var a := i * TAU / 10.0 + t * 0.4
					var d := Vector2(cos(a), sin(a))
					c.draw_line(p + d * s * 0.45, p + d * s * (0.7 + 0.3 * (i % 2)) * k, col, 3.0)
				c.draw_circle(p, s * 0.32 * k, col)
			"camera":
				var m := s * 0.85
				var l := s * 0.35
				for sx in [-1.0, 1.0]:
					for sy in [-1.0, 1.0]:
						var corner := p + Vector2(sx * m, sy * m * 0.7)
						c.draw_line(corner, corner + Vector2(-sx * l, 0), col, 3.0)
						c.draw_line(corner, corner + Vector2(0, -sy * l), col, 3.0)
				c.draw_circle(p + Vector2(sin(t * 1.5) * s * 0.3, cos(t * 2.1) * s * 0.2), 5.0, dim)
			"styles":
				var cols := [Color("#ff4d8d"), Color("#ffd23f"), Color("#38e8ff")]
				for i in 3:
					var a := t * 0.8 + i * TAU / 3.0
					var cc: Color = cols[i]
					cc.a = 0.75
					c.draw_circle(p + Vector2(cos(a), sin(a)) * s * 0.28, s * 0.42, cc)
			"sprites":
				var k := 0.8 + 0.2 * sin(t * 4.0)
				var pts := PackedVector2Array()
				for i in 8:
					var rr := s * (0.85 if i % 2 == 0 else 0.22) * k
					var a := i * TAU / 8.0 - PI / 2.0 + t * 0.3
					pts.append(p + Vector2(cos(a), sin(a)) * rr)
				c.draw_colored_polygon(pts, col)
			"trail":
				var pts := PackedVector2Array()
				for i in 14:
					var k := float(i) / 13.0
					pts.append(p + Vector2(-s + k * s * 2.0, sin(k * 5.0 - t * 3.0) * s * 0.4))
				for i in 13:
					var w := 1.0 + float(i) * 0.5
					c.draw_line(pts[i], pts[i + 1], Color(col.r, col.g, col.b, 0.15 + float(i) / 14.0), w)
				c.draw_circle(pts[13], 5.0, Color.WHITE)
			"curves":
				var a := PackedVector2Array()
				var b := PackedVector2Array()
				for i in 20:
					var k := float(i) / 19.0
					a.append(p + Vector2(-s + k * 2.0 * s, s * 0.5 - (smoothstep(0.25, 0.55, k) + smoothstep(0.7, 0.9, k) * 0.7) * s * 0.9 - sin(k * 12.0) * s * 0.08))
					b.append(p + Vector2(-s + k * 2.0 * s, s * 0.5 - (smoothstep(0.25, 0.55, k) + smoothstep(0.7, 0.9, k) * 0.7) * s * 0.9))
				c.draw_polyline(a, dim, 2.5)
				c.draw_polyline(b, col, 3.0)
			"tree":
				var n := [p + Vector2(-s * 0.7, -s * 0.4), p + Vector2(-s * 0.7, s * 0.4), p + Vector2(0, 0), p + Vector2(s * 0.7, 0)]
				c.draw_line(n[0], n[2], dim, 2.5)
				c.draw_line(n[1], n[2], dim, 2.5)
				c.draw_line(n[2], n[3], dim, 2.5)
				for i in 4:
					c.draw_circle(n[i], 8.0 if i < 3 else 10.0, col if fposmod(t * 1.2, 4.0) < i + 1.0 else dim)
			"bones":
				var sw := sin(t * 2.0) * 0.3
				c.draw_line(p + Vector2(-s * 0.6, s * 0.5), p + Vector2(0, -s * 0.1), dim, 7.0)
				c.draw_line(p + Vector2(0, -s * 0.1), p + Vector2(s * 0.6 + sw * s, -s * 0.6), col, 7.0 + sin(t * 3.0) * 3.0)
				c.draw_circle(p + Vector2(0, -s * 0.1), 7.0, Color.WHITE)
			"ik":
				var tgt := p + Vector2(s * 0.8 * cos(t * 1.4), -s * 0.2 + s * 0.5 * sin(t * 1.9))
				var root := p + Vector2(-s * 0.8, s * 0.6)
				var l := s * 0.9
				var dd := minf(root.distance_to(tgt), l * 1.9)
				var dir := (tgt - root).normalized()
				var mid := root + dir * dd * 0.5 + Vector2(-dir.y, dir.x) * sqrt(maxf(l * l - dd * dd * 0.25, 0.0))
				c.draw_polyline(PackedVector2Array([root, mid, root + dir * dd]), col, 6.0)
				c.draw_arc(tgt, 8.0, 0.0, TAU, 14, Color.WHITE, 2.0)
			"spring":
				var pts2 := PackedVector2Array()
				for i in 16:
					var k := float(i) / 15.0
					pts2.append(p + Vector2(sin(k * 3.0 + t * 3.0) * s * 0.5 * k, -s * 0.8 + k * s * 1.7))
				c.draw_polyline(pts2, col, 5.0)
				c.draw_circle(pts2[0], 6.0, Color.WHITE)
			"physbone":
				_figure(c, p + Vector2(0, s * 0.1), s * 0.8, dim, t)
				for i in 4:
					var a2 := t * 2.0 + i * 1.6
					c.draw_circle(p + Vector2(cos(a2) * s * 0.7, sin(a2) * s * 0.7), 4.0, col)
			"jolt":
				for row in 3:
					for colm in 3 - row:
						var bx := p + Vector2((colm - (2 - row) * 0.5) * s * 0.55 - s * 0.25, s * 0.7 - row * s * 0.5)
						c.draw_rect(Rect2(bx, Vector2(s * 0.5, s * 0.46)), col if (row + colm) % 2 == 0 else dim)
				c.draw_circle(p + Vector2(-s * 0.7 + fposmod(t * 0.8, 1.0) * s * 1.2, -s * 0.5), 6.0, Color.WHITE)
			"shadow":
				c.draw_rect(Rect2(p.x - s * 0.9, p.y + s * 0.3, s * 1.8, s * 0.3), dim)
				c.draw_rect(Rect2(p.x - s * 0.3, p.y - s * 0.3, s * 0.6, s * 0.6), col)
				c.draw_rect(Rect2(p.x - s * 0.1, p.y + s * 0.3, s * 0.9, s * 0.1), Color(0, 0, 0, 0.5))
			"retro":
				var px := 6.0
				for yy in range(-3, 4):
					for xx in range(-3, 4):
						if (xx + yy) % 2 == 0 and absi(xx) + absi(yy) < 5:
							c.draw_rect(Rect2(p + Vector2(xx, yy) * px - Vector2(px, px) * 0.5, Vector2(px, px)), col if (xx + yy + int(t * 2.0)) % 4 != 0 else dim)
			_:
				c.draw_circle(p, s * 0.5, col)

	static func _figure(c: CanvasItem, p: Vector2, s: float, col: Color, t: float) -> void:
		c.draw_set_transform(p, sin(t * 1.5) * 0.5, Vector2.ONE)
		var sw := sin(t * 3.0) * 0.18 * s
		c.draw_circle(Vector2(0, -s * 0.55), s * 0.17, col)
		c.draw_line(Vector2(0, -s * 0.38), Vector2(0, s * 0.1), col, 4.0)
		c.draw_line(Vector2(0, -s * 0.28), Vector2(-s * 0.38, -s * 0.0 + sw), col, 4.0)
		c.draw_line(Vector2(0, -s * 0.28), Vector2(s * 0.38, -s * 0.0 - sw), col, 4.0)
		c.draw_line(Vector2(0, s * 0.1), Vector2(-s * 0.26, s * 0.55 - sw), col, 4.0)
		c.draw_line(Vector2(0, s * 0.1), Vector2(s * 0.26, s * 0.55 + sw), col, 4.0)
		c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
