extends Control
## Squad select for Missions 1 and 2: pick the pilot you fly (LEAD) and three wingmen from the 16.
## The focused pilot's Blender ship turns on a pad on the right, with their stats. Enter or click a portrait to put
## that pilot in the highlighted slot (the slot then moves on); click a slot or press 1-4 to pick which slot to fill.
## Picking someone already in the squad swaps the two slots. R fills the wingmen at random. Launch when all 4 are set.

const SLOT_NAMES := ["LEAD", "WING 1", "WING 2", "WING 3"]
const TILE := 100.0

var picks: Array = []          # 4 ids: lead, wing 1-3
var active := 0                # which slot the next pick goes into
var focus_id := ""
var tiles: Dictionary = {}     # id -> Button
var slot_cards: Array = []     # {panel, pic, call, head}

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
var status: Label


func _ready() -> void:
	Audio.play_music("res://assets/music/menu.ogg")
	picks = [Game.pilot] + Game.squad.slice(0, 3)
	var bg := ColorRect.new()
	bg.color = Color(0.025, 0.035, 0.08)
	add_child(UI.full(bg))
	var art := UI.texture_rect(load("res://assets/menus/menu_hangar.webp"))
	art.modulate = Color(1, 1, 1, 0.16)
	add_child(UI.full(art))

	var head := UI.label("SQUAD SELECT", 34, Color(0.92, 0.97, 1.0), true)
	head.position = Vector2(36, 14)
	add_child(head)
	var mname := "MISSION %d  //  %s" % [Game.mission_id, "EARTHFALL" if Game.mission_id == 1 else "RECLAIM THE MOON"]
	var sub := UI.mono(mname, 14, Color(0.5, 1.0, 0.7))
	sub.position = Vector2(38, 58)
	add_child(sub)
	var hint := UI.mono("ENTER/CLICK pick into slot   1-4 choose slot   R random wingmen   ESC back", 12, Color(0.7, 0.8, 0.95, 0.7))
	hint.position = Vector2(38, 78)
	add_child(hint)

	_build_grid()
	_build_viewer()
	_build_detail()
	_build_slots()

	var back := UI.button("Back", 16, UI.box(Color(1, 1, 1, 0.08), Color(1, 1, 1, 0.3), 1, 6, 12),
		UI.box(Color(1, 1, 1, 0.25), Color.WHITE, 1, 6, 12), Color(1, 1, 1, 0.8), Color.WHITE)
	back.position = Vector2(36, 668)
	back.focus_mode = Control.FOCUS_NONE
	back.pressed.connect(func(): Game.go("briefing"))
	add_child(back)
	var rnd := UI.button("Random wingmen", 16, UI.box(Color(1, 1, 1, 0.08), Color(1, 1, 1, 0.3), 1, 6, 12),
		UI.box(Color(1, 1, 1, 0.25), Color.WHITE, 1, 6, 12), Color(1, 1, 1, 0.8), Color.WHITE)
	rnd.position = Vector2(120, 668)
	rnd.focus_mode = Control.FOCUS_NONE
	rnd.pressed.connect(random_wingmen)
	add_child(rnd)

	launch_btn = UI.button("LAUNCH", 26, UI.box(Color(0.1, 0.35, 0.2, 0.9), Color(0.4, 1.0, 0.6, 0.6), 2, 6, 24),
		UI.box(Color(0.2, 0.6, 0.35, 0.95), Color(0.6, 1.0, 0.75), 2, 6, 24), Color(0.85, 1.0, 0.9), Color.WHITE, true)
	launch_btn.position = Vector2(1064, 652)
	launch_btn.custom_minimum_size = Vector2(180, 52)
	launch_btn.pressed.connect(launch)
	add_child(launch_btn)
	status = UI.mono("", 12, Color(0.75, 0.85, 0.95, 0.8))
	status.position = Vector2(500, 668)
	add_child(status)

	_refresh()
	_show(picks[0])
	tiles[picks[0]].grab_focus.call_deferred()


# ---------------------------------------------------------------- the 16 portraits

func _build_grid() -> void:
	var grid := GridContainer.new()
	grid.columns = 4
	grid.position = Vector2(36, 104)
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	add_child(grid)
	for c in Game.characters:
		grid.add_child(_make_tile(c))


func _make_tile(c: Dictionary) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(TILE, TILE + 28)
	b.focus_mode = Control.FOCUS_ALL
	var col := Color(c.color)
	b.add_theme_stylebox_override("normal", UI.box(Color(0.05, 0.06, 0.11, 0.9), Color(col, 0.22), 1, 4))
	for st in ["hover", "focus", "pressed", "hover_pressed"]:
		b.add_theme_stylebox_override(st, UI.box(Color(0.1, 0.12, 0.2, 0.95), col, 2, 4))
	var pic := UI.texture_rect(Game.portrait(c.id))
	pic.position = Vector2(4, 4)
	pic.size = Vector2(TILE - 8, TILE - 8)
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(pic)
	var nm := UI.mono(str(c.callsign).to_upper(), 11, col)
	nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nm.position = Vector2(0, TILE + 4)
	nm.size = Vector2(TILE, 18)
	nm.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(nm)
	var badge := UI.mono("", 11, Color.BLACK)
	badge.position = Vector2(4, 4)
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(badge)
	b.set_meta("badge", badge)
	b.set_meta("pic", pic)
	b.focus_entered.connect(func(): _show(c.id))
	b.mouse_entered.connect(func(): b.grab_focus())
	b.pressed.connect(func(): pick(c.id))
	tiles[c.id] = b
	return b


# ---------------------------------------------------------------- the turning ship

func _build_viewer() -> void:
	var holder := SubViewportContainer.new()
	holder.position = Vector2(500, 104)
	holder.size = Vector2(400, 270)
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
	viewport.size = Vector2i(400, 270)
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
	_pulse_active()


# ---------------------------------------------------------------- pilot details and stats

func _build_detail() -> void:
	var x := 916.0
	d_name = UI.label("", 22, Color.WHITE, true)
	d_name.position = Vector2(x, 100)
	d_name.size = Vector2(330, 30)
	d_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(d_name)
	d_call = UI.mono("", 14, Color.WHITE)
	d_call.position = Vector2(x, 132)
	add_child(d_call)
	d_type = UI.label("", 14, Color(0.8, 0.85, 0.95))
	d_type.position = Vector2(x, 152)
	add_child(d_type)
	d_ship = UI.mono("", 12, Color(0.7, 0.85, 1.0, 0.9))
	d_ship.position = Vector2(x, 176)
	add_child(d_ship)
	for i in Game.STAT_NAMES.size():
		var l := UI.mono(str(Game.STAT_NAMES[i]).to_upper(), 11, Color(0.75, 0.85, 0.95, 0.8))
		l.position = Vector2(x, 202 + i * 20)
		add_child(l)
		var pips: Array = []
		for k in 5:
			var p := Panel.new()
			p.position = Vector2(x + 92 + k * 26, 205 + i * 20)
			p.size = Vector2(22, 8)
			p.mouse_filter = Control.MOUSE_FILTER_IGNORE
			add_child(p)
			pips.append(p)
		stat_rows.append({"label": l, "pips": pips})
	d_desc = UI.label("", 13, Color(0.75, 0.8, 0.9, 0.9))
	d_desc.position = Vector2(x, 290)
	d_desc.size = Vector2(330, 90)
	d_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(d_desc)
	d_weapon = UI.mono("", 12, Color.WHITE, 3)
	d_weapon.position = Vector2(512, 112)       # top corner of the ship view, clear of the turntable ring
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


# ---------------------------------------------------------------- the 4 slots

func _build_slots() -> void:
	var x0 := 500.0
	var y0 := 400.0
	for i in 4:
		var card := Button.new()
		card.position = Vector2(x0 + i * 188, y0)
		card.size = Vector2(176, 236)
		card.focus_mode = Control.FOCUS_NONE
		card.add_theme_stylebox_override("normal", UI.box(Color(0.04, 0.05, 0.1, 0.9), Color(1, 1, 1, 0.15), 1, 4))
		card.add_theme_stylebox_override("hover", UI.box(Color(0.07, 0.09, 0.16, 0.95), Color(1, 1, 1, 0.4), 1, 4))
		card.add_theme_stylebox_override("pressed", UI.box(Color(0.07, 0.09, 0.16, 0.95), Color(1, 1, 1, 0.4), 1, 4))
		card.pressed.connect(set_active.bind(i))
		add_child(card)
		var hd := UI.mono(SLOT_NAMES[i] + ("  [YOU]" if i == 0 else ""), 12, Color(1.0, 0.85, 0.35) if i == 0 else Color(0.7, 0.85, 1.0))
		hd.position = Vector2(10, 8)
		hd.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(hd)
		var pic := UI.texture_rect(null)
		pic.position = Vector2(18, 30)
		pic.size = Vector2(140, 140)
		pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(pic)
		var cl := UI.mono("", 15, Color.WHITE)
		cl.position = Vector2(10, 176)
		cl.size = Vector2(156, 20)
		cl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(cl)
		var sh := UI.mono("", 10, Color(0.7, 0.78, 0.9, 0.8))
		sh.position = Vector2(10, 198)
		sh.size = Vector2(156, 30)
		sh.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		sh.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		sh.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(sh)
		slot_cards.append({"panel": card, "pic": pic, "call": cl, "ship": sh})


func set_active(i: int) -> void:
	active = clampi(i, 0, 3)
	Audio.play("ui_move", -8.0)
	_refresh()
	if picks[active] != "" and tiles.has(picks[active]):
		tiles[picks[active]].grab_focus()


func _pulse_active() -> void:
	if slot_cards.is_empty():
		return
	var a := 0.55 + 0.45 * sin(spin * 5.0)
	var card: Button = slot_cards[active].panel
	var col := Color(1.0, 0.85, 0.35) if active == 0 else Color(0.4, 0.95, 1.0)
	card.add_theme_stylebox_override("normal", UI.box(Color(0.06, 0.08, 0.14, 0.95), Color(col, a), 2, 4))


## Put a pilot in the active slot. If they were already in another slot, the two slots swap.
func pick(id: String) -> void:
	var old := picks.find(id)
	if old >= 0 and old != active:
		picks[old] = picks[active]
	picks[active] = id
	Audio.play("ui_ok")
	# the new squad member checks in on the radio (the lead pilot says one of their own lines)
	if active == 0:
		Audio.play_voice(Game.voice_path(id, 1))
	else:
		Audio.play_voice(Game.chatter_voice(id, "start"))
	if active < 3:
		active += 1
	_refresh()
	tiles[id].grab_focus()


func random_wingmen() -> void:
	var pool := []
	for c in Game.characters:
		if c.id != picks[0]:
			pool.append(c.id)
	pool.shuffle()
	for i in 3:
		picks[i + 1] = pool[i]
	Audio.play("ui_ok")
	_refresh()


func _complete() -> bool:
	var seen := {}
	for p in picks:
		if p == "" or seen.has(p):
			return false
		seen[p] = true
	return true


func _refresh() -> void:
	for i in 4:
		var id: String = picks[i]
		var card: Dictionary = slot_cards[i]
		card.panel.add_theme_stylebox_override("normal", UI.box(Color(0.04, 0.05, 0.1, 0.9),
			Color(Game.color_of(id), 0.5) if id != "" else Color(1, 1, 1, 0.15), 1, 4))
		card.pic.texture = Game.portrait(id) if id != "" else null
		var c := Game.character(id)
		card.call.text = str(c.get("callsign", "?")).to_upper()
		card.call.add_theme_color_override("font_color", Game.color_of(id))
		card.ship.text = str(c.get("ship", {}).get("name", "")).to_upper()
	for id in tiles:
		var badge: Label = tiles[id].get_meta("badge")
		var slot := picks.find(id)
		if slot < 0:
			badge.text = ""
			badge.remove_theme_stylebox_override("normal")
		else:
			badge.text = " %s " % ["LEAD", "W1", "W2", "W3"][slot]
			badge.add_theme_stylebox_override("normal", UI.box(Color(1.0, 0.85, 0.35) if slot == 0 else Color(0.45, 0.95, 1.0), Color(0, 0, 0, 0), 0, 2))
		(tiles[id].get_meta("pic") as TextureRect).modulate = Color(1, 1, 1) if slot < 0 else Color(0.75, 0.75, 0.8)
	launch_btn.disabled = not _complete()
	if _complete():
		status.text = "Squad ready: %s leads %s, %s and %s.  Press LAUNCH." % [_cs(picks[0]), _cs(picks[1]),
			_cs(picks[2]), _cs(picks[3])]
	else:
		status.text = "Filling %s.  Pick a portrait." % SLOT_NAMES[active]


func _cs(id: String) -> String:
	return str(Game.character(id).get("callsign", "?")).to_upper()


func launch() -> void:
	if not _complete():
		Audio.play("hurt", -10.0)
		return
	Audio.play("ui_ok")
	Game.set_squad(picks[0], picks.slice(1, 4))
	Game.go("mission")


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause"):
		Game.go("briefing")
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_1, KEY_2, KEY_3, KEY_4:
				set_active(event.physical_keycode - KEY_1)
			KEY_R:
				random_wingmen()
			KEY_L:
				launch()
