extends Control
## Squad select for Missions 1 and 2. It starts EMPTY: one commander spot (the ship you fly) and three ally spots.
##  - Click a pilot (or Enter): they go to the glowing spot, which then moves on to the next empty one.
##  - Click a pilot who is already in: they step out again.
##  - Click a spot (or 1-4) to choose where the next pilot goes. Choosing someone already in moves or swaps them.
##  - Drag a portrait onto a spot. Drag spot to spot to swap. Drag a pilot off the spots to take them out.
##  - R fills the empty spots at random, Backspace empties a spot, Last squad brings back who flew last time.
## LAUNCH only works when all four spots are filled.

const SLOT_NAMES := ["COMMANDER", "ALLY 1", "ALLY 2", "ALLY 3"]
const GOLD := Color(1.0, 0.8, 0.2)
const CYAN := Color(0.3, 0.88, 1.0)
const GREEN := Color(0.35, 1.0, 0.55)
const TILE := 82.0
const RIGHT_X := 500.0
const VIEW_SIZE := Vector2(400, 244)

var picks: Array = ["", "", "", ""]   # who sits where: commander, ally 1-3 ("" = empty)
var active := 0                       # the glowing spot, where the next pilot goes (-1 = the squad is full)
var held := false                     # true when the player chose the glowing spot themselves
var focus_id := ""
var tiles: Dictionary = {}            # id -> Button
var slots: Array[SlotCard] = []

var viewport: SubViewport
var pad: Node3D
var ship_holder: Node3D
var ship_node: Node3D
var spin := 0.0
var d_name: Label
var d_call: Label
var d_type: Label
var d_ship: Label
var d_desc: Label
var d_weapon: Label           # the pilot's weapon name, in the corner of the ship view
var stat_rows: Array = []      # {label, pips: Array[Panel]}
var launch_btn: Button
var last_btn: Button
var prompt: Label             # the big line above the spots: what to do next
var hint: Label               # the small line under it
var drop_spot := -1             # the spot a dragged pilot is over right now
var nag_t := 0.0              # how long the "squad is full" line stays up


func _ready() -> void:
	Audio.play_music("res://assets/music/menu.ogg")
	_build_backdrop()
	_build_grid()
	_build_viewer()
	_build_detail()
	_build_slots()
	_build_bottom()
	_refresh()
	var first: String = Game.characters[0].id
	_show(first)
	tiles[first].grab_focus.call_deferred()


func _build_backdrop() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.02, 0.045, 0.12)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE       # a pilot dropped on empty space must reach this screen
	add_child(UI.full(bg))
	var art := UI.texture_rect(load("res://assets/menus/menu_hangar.webp"))
	art.modulate = Color(0.55, 0.75, 1.0, 0.24)
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(UI.full(art))
	# the title bar: a slanted blue band with a gold edge
	add_child(_slab(Rect2(-40, 14, 560, 50), Color(0.06, 0.26, 0.62)))
	add_child(_slab(Rect2(526, 14, 10, 50), GOLD))
	var head := UI.label("CHOOSE YOUR SQUAD", 34, Color.WHITE, true)
	head.position = Vector2(36, 19)
	add_child(head)
	var mname := "MISSION %d  //  %s" % [Game.mission_id, "EARTHFALL" if Game.mission_id == 1 else "RECLAIM THE MOON"]
	var sub := UI.mono(mname, 16, GREEN)
	sub.position = Vector2(562, 28)
	add_child(sub)
	var tip := UI.mono("CLICK OR DRAG A PILOT", 12, Color(0.7, 0.85, 1.0, 0.75))
	tip.position = Vector2(36, 74)
	add_child(tip)


## A slanted block of flat colour.
func _slab(r: Rect2, col: Color) -> Panel:
	var p := Panel.new()
	p.position = r.position
	p.size = r.size
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel", _slant(col))
	return p


static func _slant(col: Color, edge := Color(0, 0, 0, 0), w := 0, pad_x := 0) -> StyleBoxFlat:
	var s := UI.box(col, edge, w, 2, pad_x)
	s.skew = Vector2(0.22, 0)
	s.anti_aliasing = true
	return s


## Shrink a one-line label's text until it fits the width.
static func _fit(l: Label, width: float) -> void:
	var f := l.get_theme_font("font")
	var fs := l.get_theme_font_size("font_size")
	while fs > 8 and f.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > width:
		fs -= 1
	l.add_theme_font_size_override("font_size", fs)


# ---------------------------------------------------------------- the portraits

func _build_grid() -> void:
	var grid := GridContainer.new()
	grid.columns = 5              # room for 20 pilots
	grid.position = Vector2(36, 96)
	grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	add_child(grid)
	for c in Game.characters:
		grid.add_child(_make_tile(c))


func _make_tile(c: Dictionary) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(TILE, TILE + 28)
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_filter = Control.MOUSE_FILTER_PASS         # lets a drop on the portraits reach this screen
	var col := Color(c.color)
	b.add_theme_stylebox_override("normal", UI.box(Color(0.03, 0.07, 0.17, 0.95), Color(col, 0.35), 2, 5))
	for st in ["hover", "focus", "pressed", "hover_pressed"]:
		b.add_theme_stylebox_override(st, UI.box(Color(col.darkened(0.6), 0.95), col.lightened(0.25), 3, 5))
	var pic := UI.texture_rect(Game.portrait(c.id))
	pic.position = Vector2(4, 4)
	pic.size = Vector2(TILE - 8, TILE - 8)
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(pic)
	var nm := UI.label(str(c.callsign).to_upper(), 13, col.lightened(0.25), true)
	nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nm.clip_text = true           # or a long name pushes the label wider than the tile
	nm.position = Vector2(0, TILE + 3)
	nm.size = Vector2(TILE, 18)
	nm.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fit(nm, TILE - 6)
	b.add_child(nm)
	var badge := UI.label("", 13, Color(0.02, 0.05, 0.12), true)
	badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	badge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	badge.position = Vector2(3, TILE - 27)
	badge.size = Vector2(TILE - 6, 20)
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.visible = false
	b.add_child(badge)
	if Game.is_maybe(c.id):
		b.add_child(UI.maybe_tag(Vector2(TILE - 46, 4)))
	b.set_meta("badge", badge)
	b.set_meta("pic", pic)
	b.focus_entered.connect(func(): _show(c.id))
	b.mouse_entered.connect(func():
		if not get_viewport().gui_is_dragging():
			b.grab_focus())
	b.pressed.connect(func(): pick(c.id))
	b.set_drag_forwarding(func(_at): return _start_drag(c.id, -1, b), Callable(), Callable())
	tiles[c.id] = b
	return b


# ---------------------------------------------------------------- the turning ship

func _build_viewer() -> void:
	var holder := SubViewportContainer.new()
	holder.position = Vector2(RIGHT_X, 96)
	holder.size = VIEW_SIZE
	holder.stretch = true
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(holder)
	var frame := Panel.new()
	frame.position = holder.position - Vector2(1, 1)
	frame.size = holder.size + Vector2(2, 2)
	frame.add_theme_stylebox_override("panel", UI.box(Color(0, 0, 0, 0), Color(0.6, 0.85, 1.0, 0.2), 1, 2))
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(frame)
	viewport = SubViewport.new()
	viewport.own_world_3d = true
	viewport.msaa_3d = Viewport.MSAA_4X
	viewport.size = Vector2i(VIEW_SIZE)
	holder.add_child(viewport)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	var sky := Sky.new()
	var pano := PanoramaSkyMaterial.new()
	pano.panorama = load("res://assets/sky/space.jpg")
	pano.energy_multiplier = 0.55
	sky.sky_material = pano
	e.background_mode = Environment.BG_SKY
	e.sky = sky
	e.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	e.tonemap_mode = Environment.TONE_MAPPER_ACES
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.5, 0.55, 0.7)
	e.ambient_light_energy = 0.7
	e.glow_enabled = true
	e.glow_intensity = 0.7
	env.environment = e
	viewport.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, 35, 0)
	sun.light_energy = 1.4
	viewport.add_child(sun)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-10, 200, 0)
	rim.light_energy = 0.6
	rim.light_color = Color(0.6, 0.8, 1.0)
	viewport.add_child(rim)
	var cam := Camera3D.new()
	cam.fov = 38.0
	cam.position = Vector3(0, 2.9, 8.6)
	viewport.add_child(cam)
	cam.look_at(Vector3(0, 0.2, 0), Vector3.UP)
	# a glowing landing pad under the ship
	pad = Node3D.new()
	viewport.add_child(pad)
	var ring := TorusMesh.new()
	ring.inner_radius = 2.7
	ring.outer_radius = 2.8
	ring.rings = 48
	ring.ring_segments = 4
	ShipBuilder.part(pad, ring, FX.glow_mat(Color(0.4, 0.9, 1.0), 2.0), Vector3(0, -1.3, 0))
	var disk := CylinderMesh.new()
	disk.top_radius = 2.7
	disk.bottom_radius = 2.7
	disk.height = 0.04
	disk.radial_segments = 48
	var dm := StandardMaterial3D.new()
	dm.albedo_color = Color(0.06, 0.09, 0.16)
	dm.metallic = 0.6
	dm.roughness = 0.3
	ShipBuilder.part(pad, disk, dm, Vector3(0, -1.33, 0))
	ship_holder = Node3D.new()
	viewport.add_child(ship_holder)


func _process(delta: float) -> void:
	spin += delta
	if ship_holder:
		ship_holder.rotation = Vector3(0.08 * sin(spin * 0.7), spin * 0.55, 0.06 * sin(spin * 0.9))
		ship_holder.position.y = 0.12 * sin(spin * 1.3)
	var dragging := get_viewport().gui_is_dragging()
	for i in slots.size():
		slots[i].glow = 0.55 + 0.45 * sin(spin * 5.0) if i == active or dragging else 0.0
		slots[i].drop_here = dragging and drop_spot == i
		slots[i].queue_redraw()
	if nag_t > 0.0:
		nag_t -= delta
		if nag_t <= 0.0:
			_refresh()
	if _complete():
		launch_btn.modulate = Color.WHITE.lerp(Color(1.35, 1.35, 1.35), 0.5 + 0.5 * sin(spin * 4.0))


# ---------------------------------------------------------------- pilot details and stats

func _build_detail() -> void:
	var x := 916.0
	d_name = UI.label("", 22, Color.WHITE, true)
	d_name.position = Vector2(x, 90)
	d_name.size = Vector2(330, 30)
	d_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(d_name)
	d_call = UI.mono("", 14, Color.WHITE)
	d_call.position = Vector2(x, 122)
	add_child(d_call)
	d_type = UI.label("", 14, Color(0.8, 0.85, 0.95))
	d_type.position = Vector2(x, 142)
	add_child(d_type)
	d_ship = UI.mono("", 12, Color(0.7, 0.85, 1.0, 0.9))
	d_ship.position = Vector2(x, 164)
	add_child(d_ship)
	for i in Game.STAT_NAMES.size():
		var l := UI.mono(str(Game.STAT_NAMES[i]).to_upper(), 11, Color(0.75, 0.85, 0.95, 0.8))
		l.position = Vector2(x, 187 + i * 18)
		add_child(l)
		var pips: Array = []
		for k in 5:
			var p := Panel.new()
			p.position = Vector2(x + 92 + k * 26, 190 + i * 18)
			p.size = Vector2(22, 8)
			p.mouse_filter = Control.MOUSE_FILTER_IGNORE
			add_child(p)
			pips.append(p)
		stat_rows.append({"label": l, "pips": pips})
	d_desc = UI.label("", 13, Color(0.75, 0.8, 0.9, 0.9))
	d_desc.position = Vector2(x, 263)
	d_desc.size = Vector2(330, 90)
	d_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(d_desc)
	d_weapon = UI.mono("", 12, Color.WHITE, 3)
	d_weapon.position = Vector2(512, 104)       # top corner of the ship view, clear of the turntable ring
	add_child(d_weapon)


func _show(id: String) -> void:
	if id == focus_id:
		return
	focus_id = id
	var c := Game.character(id)
	var col := Game.color_of(id)
	d_name.text = c.name
	d_call.text = "\"%s\"  //  %s" % [str(c.callsign).to_upper(), str(c.role).to_upper()]
	d_call.add_theme_color_override("font_color", col)
	d_type.text = c.type
	d_ship.text = "%s  //  %s" % [str(c.ship.name).to_upper(), str(c["ship"]["class"]).to_upper()]
	d_desc.text = "%s\n%s: %s" % [c.ship.description, Weapons.name_of(id), Weapons.of(id).get("blurb", "")]
	d_weapon.text = "WEAPON  //  %s" % Weapons.name_of(id).to_upper()
	d_weapon.add_theme_color_override("font_color", col)
	var st := Game.stats(id)
	for i in stat_rows.size():
		var v: int = st.get(Game.STAT_NAMES[i], 3)
		for k in 5:
			var p: Panel = stat_rows[i].pips[k]
			p.add_theme_stylebox_override("panel", UI.box(Color(col, 0.9) if k < v else Color(1, 1, 1, 0.08), Color(0, 0, 0, 0), 0, 1))
	if ship_node:
		ship_node.queue_free()
	ship_node = ShipBuilder.build(id)
	ship_holder.add_child(ship_node)


# ---------------------------------------------------------------- the 4 spots

## One spot in the squad. Empty: a dashed outline and a faint pilot shape. Filled: the pilot's portrait over a bold
## name plate in their colour, with a small x to take them out.
class SlotCard extends Button:
	var role := ""
	var main := Color.WHITE        # gold for the commander, cyan for the allies
	var big := false
	var pilot := ""
	var glow := 0.0
	var drop_here := false
	var pic: TextureRect
	var plate: Panel
	var call_label: Label
	var ship_label: Label
	var out_btn: Button

	func setup(role_name: String, color: Color, is_big: bool) -> void:
		role = role_name
		main = color
		big = is_big
		focus_mode = Control.FOCUS_NONE
		pivot_offset = size * 0.5
		clip_contents = false
		for st in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
			add_theme_stylebox_override(st, StyleBoxEmpty.new())
		var plate_h := 56.0 if big else 46.0
		pic = UI.texture_rect(null)
		pic.position = Vector2(4, 26)
		pic.size = Vector2(size.x - 8, size.y - 30)
		pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(pic)
		plate = Panel.new()
		plate.position = Vector2(4, size.y - plate_h - 4)
		plate.size = Vector2(size.x - 8, plate_h)
		plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(plate)
		call_label = UI.label("", 26 if big else 18, Color.WHITE, true)
		call_label.clip_text = true
		call_label.position = Vector2(0, 2)
		call_label.size = Vector2(plate.size.x, 30 if big else 24)
		call_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		plate.add_child(call_label)
		ship_label = UI.mono("", 12 if big else 10, Color(1, 1, 1, 0.85))
		ship_label.clip_text = true
		ship_label.position = Vector2(0, plate_h - (21 if big else 19))
		ship_label.size = Vector2(plate.size.x, 16)
		ship_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		plate.add_child(ship_label)
		out_btn = Button.new()
		out_btn.text = "X"
		out_btn.tooltip_text = "Take this pilot out"
		out_btn.focus_mode = Control.FOCUS_NONE
		out_btn.position = Vector2(size.x - 28, 28)
		out_btn.size = Vector2(24, 24)
		out_btn.add_theme_font_size_override("font_size", 13)
		out_btn.add_theme_stylebox_override("normal", UI.box(Color(0.02, 0.04, 0.1, 0.8), Color(1, 1, 1, 0.4), 1, 4))
		for st in ["hover", "pressed", "hover_pressed"]:
			out_btn.add_theme_stylebox_override(st, UI.box(Color(0.9, 0.2, 0.2), Color.WHITE, 1, 4))
		add_child(out_btn)

	func show_pilot(id: String) -> void:
		var fresh := id != "" and id != pilot
		pilot = id
		pic.visible = id != ""
		plate.visible = id != ""
		out_btn.visible = id != ""
		if id == "":
			return
		var c := Game.character(id)
		var col := Game.color_of(id)
		pic.texture = Game.portrait(id)
		plate.add_theme_stylebox_override("panel", UI.box(Color(col.darkened(0.55), 0.94), Color(0, 0, 0, 0), 0, 2))
		call_label.text = str(c.callsign).to_upper()
		call_label.add_theme_font_size_override("font_size", 26 if big else 18)
		ship_label.text = str(c.ship.name).to_upper()
		if fresh and is_inside_tree():
			pivot_offset = size * 0.5
			scale = Vector2(1.09, 1.09)
			create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).tween_property(self, "scale", Vector2.ONE, 0.28)

	func shake() -> void:
		var x := position.x
		var tw := create_tween()
		for off in [6.0, -6.0, 4.0, 0.0]:
			tw.tween_property(self, "position:x", x + off, 0.04)

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		draw_rect(r, Color(0.03, 0.08, 0.2, 0.92) if not drop_here else Color(main.darkened(0.55), 0.95))
		# the role tab along the top
		draw_rect(Rect2(0, 0, size.x, 23), main if pilot != "" or glow > 0.0 else main.darkened(0.45))
		var f := Game.font_display
		var fs := 17 if big else 14
		var txt := role + ("  (YOU)" if big else "")
		draw_string(f, Vector2(0, 18 if big else 17), txt, HORIZONTAL_ALIGNMENT_CENTER, size.x, fs, Color(0.02, 0.05, 0.12))
		if pilot == "":
			_draw_empty(f)
		var edge := Color(main, 0.55)
		var w := 2.0
		if drop_here:
			edge = Color.WHITE
			w = 5.0
		elif glow > 0.0:
			edge = main.lerp(Color.WHITE, glow * 0.6)
			w = 3.0 + glow * 1.5
		elif is_hovered():
			edge = main.lightened(0.4)
			w = 3.0
		if pilot == "" and glow <= 0.0 and not drop_here:
			for side in [[Vector2(0, 23), Vector2(0, size.y)], [Vector2(size.x, 23), size], [Vector2(0, size.y), size]]:
				draw_dashed_line(side[0], side[1], edge, w, 9.0)
		else:
			draw_rect(r, edge, false, w)

	func _draw_empty(f: Font) -> void:
		var hot := glow > 0.0 or drop_here
		var c := Vector2(size.x * 0.5, size.y * (0.44 if big else 0.42))
		var k := size.x / (300.0 if big else 215.0)
		var shape := Color(main, 0.34 if hot else 0.16)
		# a pilot in a helmet, waiting to be filled in
		var body := PackedVector2Array()
		for i in 13:
			var a := PI + PI * i / 12.0
			body.append(c + Vector2(cos(a) * 62.0, 82.0 + sin(a) * 40.0) * k)
		body.append(c + Vector2(62.0, 92.0) * k)
		body.append(c + Vector2(-62.0, 92.0) * k)
		draw_colored_polygon(body, shape)
		draw_circle(c, 36.0 * k, shape)
		draw_rect(Rect2(c + Vector2(-25, -9) * k, Vector2(50, 19) * k), Color(0.03, 0.08, 0.2, 0.75))
		var ty := size.y - (44.0 if big else 36.0)
		var line := "DROP HERE" if drop_here else ("PICK A PILOT" if hot else "EMPTY")
		draw_string(f, Vector2(0, ty), line, HORIZONTAL_ALIGNMENT_CENTER, size.x, 20 if big else 15,
			Color.WHITE if hot else Color(main, 0.6))
		if big:
			draw_string(Game.font_body, Vector2(0, ty + 22), "This is the ship you fly", HORIZONTAL_ALIGNMENT_CENTER, size.x, 14,
				Color(1, 1, 1, 0.65))


func _build_slots() -> void:
	add_child(_slab(Rect2(RIGHT_X + 4, 354, 6, 26), GOLD))
	prompt = UI.label("", 24, Color.WHITE, true)
	prompt.position = Vector2(RIGHT_X + 22, 350)
	add_child(prompt)
	hint = UI.label("", 14, Color(0.72, 0.84, 1.0, 0.9))
	hint.position = Vector2(860, 357)
	hint.size = Vector2(384, 20)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(hint)
	for i in 4:
		var card := SlotCard.new()
		if i == 0:
			card.position = Vector2(RIGHT_X, 390)
			card.size = Vector2(236, 250)
		else:
			card.position = Vector2(RIGHT_X + 254 + (i - 1) * 166, 420)
			card.size = Vector2(158, 220)
		add_child(card)
		card.setup(SLOT_NAMES[i], GOLD if i == 0 else CYAN, i == 0)
		card.pressed.connect(set_active.bind(i))
		card.mouse_entered.connect(func():
			if card.pilot != "" and not get_viewport().gui_is_dragging():
				_show(card.pilot))
		card.out_btn.pressed.connect(take_out.bind(i))
		var over := func(at, data): return _over_spot(i, at, data)
		card.set_drag_forwarding(func(_at): return _start_drag(picks[i], i, card), over, func(_at, data): _drop_on(i, data))
		# the portrait, the plate and the x sit on top of the card, so the x must pass drops through to it
		card.out_btn.set_drag_forwarding(Callable(), over, func(_at, data): _drop_on(i, data))
		slots.append(card)


func _build_bottom() -> void:
	var x := 36.0
	for item in [["Back", func(): Game.go("briefing")], ["Clear", clear_all], ["Random", random_fill], ["Last squad", last_squad]]:
		var b := UI.button(item[0], 17, UI.box(Color(0.05, 0.12, 0.28, 0.95), Color(0.5, 0.8, 1.0, 0.45), 1, 4, 14),
			UI.box(Color(0.1, 0.35, 0.7), Color.WHITE, 1, 4, 14), Color(0.85, 0.94, 1.0), Color.WHITE)
		b.position = Vector2(x, 662)
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(item[1])
		add_child(b)
		x += b.get_combined_minimum_size().x + 10.0
		if item[0] == "Last squad":
			last_btn = b
			b.visible = Game.has_flown      # nothing to bring back before the first launch
	var keys := UI.mono("1-4 SPOT   R RANDOM   BACKSPACE TAKE OUT   ESC BACK", 12, Color(0.7, 0.85, 1.0, 0.6))
	keys.position = Vector2(RIGHT_X, 672)
	add_child(keys)
	launch_btn = UI.button("LAUNCH", 28, _slant(Color(0.1, 0.62, 0.3), GREEN, 2, 24), _slant(Color(0.15, 0.8, 0.4), Color.WHITE, 3, 24),
		Color.WHITE, Color.WHITE, true)
	launch_btn.add_theme_stylebox_override("disabled", _slant(Color(0.08, 0.13, 0.22, 0.95), Color(1, 1, 1, 0.18), 2, 24))
	launch_btn.add_theme_color_override("font_disabled_color", Color(1, 1, 1, 0.35))
	launch_btn.position = Vector2(1016, 654)
	launch_btn.custom_minimum_size = Vector2(220, 52)
	launch_btn.pressed.connect(launch)
	add_child(launch_btn)


# ---------------------------------------------------------------- putting pilots in spots

## Choose which spot the next pilot goes to. Choosing the glowing one again lets go of it.
func set_active(i: int) -> void:
	i = clampi(i, 0, 3)
	if held and active == i:
		held = false
		active = _next_empty()
	else:
		held = true
		active = i
	nag_t = 0.0
	Audio.play("ui_move", -8.0)
	_refresh()


func _next_empty() -> int:
	return picks.find("")


## A pilot was clicked (or Enter was pressed on them).
func pick(id: String) -> void:
	var at := picks.find(id)
	if at >= 0 and (not held or at == active):
		take_out(at)
	elif active < 0:
		nag_t = 2.5
		Audio.play("hurt", -12.0)
		for s in slots:
			s.shake()
		_refresh()
	else:
		place(id, active)


## Put a pilot in a spot. If they were already in another one, the two spots trade places.
func place(id: String, spot: int) -> void:
	var old := picks.find(id)
	if old == spot:
		return
	if old >= 0:
		picks[old] = picks[spot]
	picks[spot] = id
	_after_change()
	Audio.play("ui_ok")
	if old < 0:      # a new face checks in on the radio (the commander says one of their own lines)
		Audio.play_voice(Game.voice_path(id, 1) if spot == 0 else Game.chatter_voice(id, "start"))
	_show(id)


func take_out(spot: int) -> void:
	if picks[spot] == "":
		return
	picks[spot] = ""
	_after_change()
	Audio.play("ui_move", -4.0, 0.7)


func clear_all() -> void:
	picks = ["", "", "", ""]
	_after_change()
	Audio.play("ui_move", -4.0, 0.7)


## Fill the empty spots at random. With a full squad, keep the commander and draw three new allies.
func random_fill() -> void:
	if _complete():
		for i in [1, 2, 3]:
			picks[i] = ""
	var pool := []
	for c in Game.characters:
		if not picks.has(c.id):
			pool.append(c.id)
	pool.shuffle()
	for i in 4:
		if picks[i] == "":
			picks[i] = pool.pop_back()
	_after_change()
	Audio.play("ui_ok")


func last_squad() -> void:
	picks = [Game.pilot] + Game.squad.slice(0, 3)
	_after_change()
	Audio.play("ui_ok")


func _after_change() -> void:
	held = false
	active = _next_empty()
	nag_t = 0.0
	_refresh()


# ---------------------------------------------------------------- dragging

## Start dragging a pilot, from the portraits (from = -1) or from a spot.
func _start_drag(id: String, from: int, source: Control) -> Variant:
	if id == "":
		return null
	var ghost := Control.new()
	ghost.z_index = 50
	var frame := Panel.new()
	frame.size = Vector2(104, 104)
	frame.position = -frame.size * 0.5
	frame.rotation = 0.05
	frame.add_theme_stylebox_override("panel", UI.box(Color(0.03, 0.08, 0.2), Game.color_of(id).lightened(0.25), 3, 6))
	var pic := UI.texture_rect(Game.portrait(id))
	pic.position = Vector2(4, 4)
	pic.size = Vector2(96, 96)
	frame.add_child(pic)
	ghost.add_child(frame)
	source.set_drag_preview(ghost)
	Audio.play("ui_move", -6.0)
	_show(id)
	drop_spot = -1
	return {"pilot": id, "from": from}


func _can_drop(_at: Vector2, data: Variant) -> bool:
	return data is Dictionary and data.has("pilot")


## The mouse is over a spot with a pilot in hand (asked every time it moves).
func _over_spot(i: int, at: Vector2, data: Variant) -> bool:
	drop_spot = i
	return _can_drop(at, data)


func _drop_on(spot: int, data: Variant) -> void:
	place(data.pilot, spot)


## Anywhere that is not a spot: a pilot dragged off their spot steps out of the squad.
func _can_drop_data(at: Vector2, data: Variant) -> bool:
	drop_spot = -1
	return _can_drop(at, data) and int(data.from) >= 0


func _drop_data(_at: Vector2, data: Variant) -> void:
	take_out(int(data.from))


# ---------------------------------------------------------------- what the screen says

func _complete() -> bool:
	return not picks.has("")


func _refresh() -> void:
	for i in 4:
		slots[i].show_pilot(picks[i])
	for id in tiles:
		var badge: Label = tiles[id].get_meta("badge")
		var spot := picks.find(id)
		badge.visible = spot >= 0
		if spot >= 0:
			badge.text = SLOT_NAMES[spot]
			badge.add_theme_stylebox_override("normal", UI.box(GOLD if spot == 0 else CYAN, Color(0, 0, 0, 0), 0, 0))
		(tiles[id].get_meta("pic") as TextureRect).modulate = Color(1, 1, 1) if spot < 0 else Color(0.42, 0.45, 0.6)
	launch_btn.disabled = not _complete()
	launch_btn.text = "LAUNCH" if _complete() else "%d / 4" % (4 - picks.count(""))
	if not _complete():
		launch_btn.modulate = Color.WHITE
	prompt.add_theme_color_override("font_color", GOLD if active == 0 else (CYAN if active > 0 else GREEN))
	if nag_t > 0.0:
		prompt.text = "SQUAD IS FULL"
		hint.text = "Click a spot to change it, or drag a pilot onto it"
	elif active < 0:
		prompt.text = "SQUAD READY"
		hint.text = "Drag spots to swap, or launch"
	elif held and picks[active] != "":
		prompt.text = "CHANGE " + SLOT_NAMES[active]
		hint.text = "Pick who goes here"
	else:
		prompt.text = "PICK YOUR COMMANDER" if active == 0 else "PICK " + SLOT_NAMES[active]
		hint.text = "You fly this one" if active == 0 else "They fly with you"


func launch() -> void:
	if not _complete():
		Audio.play("hurt", -10.0)
		return
	Audio.play("ui_ok")
	Game.set_squad(picks[0], picks.slice(1, 4))
	Game.go("mission")


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause"):
		if get_viewport().gui_is_dragging():
			get_viewport().gui_cancel_drag()
		else:
			Game.go("briefing")
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_1, KEY_2, KEY_3, KEY_4:
				set_active(event.physical_keycode - KEY_1)
			KEY_R:
				random_fill()
			KEY_L:
				launch()
			KEY_BACKSPACE, KEY_DELETE:
				_take_out_key()


## Backspace: empties the chosen spot, or the last one filled when no spot is chosen.
func _take_out_key() -> void:
	if held and picks[active] != "":
		take_out(active)
		return
	for i in [3, 2, 1, 0]:
		if picks[i] != "":
			take_out(i)
			return
