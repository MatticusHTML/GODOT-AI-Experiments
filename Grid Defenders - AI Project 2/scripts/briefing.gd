extends Control
## Mission select. Missions 1 and 2 go on to the squad select screen, where you pick your commander and 3 allies
## (so here their spots are still empty); free fly takes off with the last squad, which is shown when it is chosen.

const MISSIONS := [
	{"id": 1, "name": "MISSION 1:  EARTHFALL",
		"text": "The Vhorr Brood are falling on Earth: living ships, crawling beasts and spore towers. Launch from the Grid base, climb into the sky, burn the swarm, and bring down their flying queen, the Hive Tyrant.\n\nTip: fly through every green ring, and when a wingman yells for help, shoot what's on their tail."},
	{"id": 2, "name": "MISSION 2:  RECLAIM THE MOON",
		"text": "The Null Concord have taken the Moon. Launch from the carrier Bastion, fly through their laser gates, smash their pylons and walkers, and shut down the Arbiter at the heart of their grid.\n\nClear Mission 1 to unlock."},
	{"id": 0, "name": "FREE FLY PRACTICE",
		"text": "Open space above the Moon with your squad. Shoot targets, fly through rings, try barrel rolls and boosts. You cannot get shot down here."},
]

var desc_title: Label
var desc_text: Label
var buttons: Array[Button] = []
var squad_side: Control         # the right half: empty spots for a mission, your last squad for free fly

const SquadSelect := preload("res://scripts/squad_select.gd")


func _ready() -> void:
	Audio.play_music("res://assets/music/menu.ogg")
	var bg := ColorRect.new()
	bg.color = Color(0.03, 0.04, 0.09)
	add_child(UI.full(bg))
	var art := UI.texture_rect(load("res://assets/menus/menu_command.webp"))
	art.modulate = Color(1, 1, 1, 0.25)
	add_child(UI.full(art))

	var head := UI.label("MISSION BRIEFING", 36, Color(0.92, 0.97, 1.0), true)
	head.position = Vector2(40, 22)
	add_child(head)
	var hint := UI.label("Arrows or mouse to choose, Enter to launch, Esc to go back.", 14, Color(0.7, 0.8, 0.95, 0.8))
	hint.position = Vector2(42, 70)
	add_child(hint)

	# mission list on the left
	var col := VBoxContainer.new()
	col.position = Vector2(40, 110)
	col.add_theme_constant_override("separation", 10)
	add_child(col)
	for m in MISSIONS:
		var locked: bool = m.id > Game.unlocked
		var normal := UI.box(Color(0.06, 0.08, 0.14, 0.92), Color(1, 1, 1, 0.18), 1, 6, 16)
		var hot := UI.box(Color(0.12, 0.2, 0.32, 0.95), Color(0.4, 0.95, 1.0), 2, 6, 16)
		var b := UI.button(m.name + ("   (locked)" if locked else ""), 22, normal, hot,
			Color(0.6, 0.65, 0.75) if locked else Color(0.85, 0.92, 1.0), Color.WHITE, true)
		b.custom_minimum_size = Vector2(500, 62)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.focus_entered.connect(_show.bind(m))
		b.pressed.connect(_launch.bind(m, locked))
		col.add_child(b)
		buttons.append(b)

	# description box under the list
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UI.box(Color(0.02, 0.03, 0.07, 0.85), Color(1, 1, 1, 0.12), 1, 8, 18))
	panel.position = Vector2(40, 340)
	panel.custom_minimum_size = Vector2(500, 300)
	add_child(panel)
	var dcol := VBoxContainer.new()
	dcol.add_theme_constant_override("separation", 10)
	panel.add_child(dcol)
	desc_title = UI.label("", 20, Color(0.5, 1.0, 0.7), true)
	dcol.add_child(desc_title)
	desc_text = UI.label("", 16, Color(0.85, 0.9, 1.0))
	desc_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc_text.custom_minimum_size = Vector2(460, 0)
	dcol.add_child(desc_text)

	var back := UI.button("Back", 16, UI.box(Color(1, 1, 1, 0.08), Color(1, 1, 1, 0.3), 1, 6, 12),
		UI.box(Color(1, 1, 1, 0.25), Color.WHITE, 1, 6, 12), Color(1, 1, 1, 0.8), Color.WHITE)
	back.position = Vector2(40, 662)
	back.focus_mode = Control.FOCUS_NONE
	back.pressed.connect(func(): Game.go("main_menu"))
	add_child(back)

	var start := mini(maxi(Game.mission_id, 1), Game.unlocked) - 1
	buttons[clampi(start, 0, 1)].grab_focus.call_deferred()


func _build_squad_panel() -> void:
	var x := 600.0
	var t := UI.label("YOU FLY", 20, Color(1.0, 0.85, 0.3), true)
	t.position = Vector2(x, 110)
	squad_side.add_child(t)
	var pilot := _card(Game.pilot, Vector2(x, 144), 150, true)
	squad_side.add_child(pilot)
	var c := Game.character(Game.pilot)
	var info := UI.label("%s  \"%s\"\n%s\nShip: %s (%s)" % [c.name, c.callsign, c.type, c.ship.name, c["ship"]["class"]], 15, Color(0.85, 0.9, 1.0))
	info.position = Vector2(x + 166, 150)
	squad_side.add_child(info)
	var note := UI.label("Free fly takes off with the squad you flew last.", 13, Color(0.7, 0.75, 0.85, 0.85))
	note.position = Vector2(x + 166, 236)
	squad_side.add_child(note)

	var t2 := UI.label("YOUR ALLIES", 20, Color(1.0, 0.85, 0.3), true)
	t2.position = Vector2(x, 330)
	squad_side.add_child(t2)
	for i in Game.squad.size():
		var id: String = Game.squad[i]
		var card := _card(id, Vector2(x + i * 205, 366), 120, false)
		squad_side.add_child(card)
		var ch := Game.character(id)
		var l := UI.label("%s\n%s\n%s" % [ch.callsign.to_upper(), ch.name, ch.type], 14, Color(0.85, 0.9, 1.0))
		l.position = Vector2(x + i * 205, 494)
		squad_side.add_child(l)


## The squad for a mission is picked on the next screen, so nobody is in it yet.
func _build_empty_spots() -> void:
	var x := 600.0
	var t := UI.label("YOUR SQUAD", 20, Color(1.0, 0.85, 0.3), true)
	t.position = Vector2(x, 110)
	squad_side.add_child(t)
	for i in 4:
		var spot := SquadSelect.SlotCard.new()
		spot.position = Vector2(x, 150) if i == 0 else Vector2(x + 254 + (i - 1) * 126, 210)
		spot.size = Vector2(236, 250) if i == 0 else Vector2(118, 190)
		squad_side.add_child(spot)
		spot.setup(SquadSelect.SLOT_NAMES[i], SquadSelect.GOLD if i == 0 else SquadSelect.CYAN, i == 0)
		spot.show_pilot("")
		spot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var note := UI.label("Next you choose your commander and three allies from all %d pilots.\n\nKeep your allies alive! When one yells for help, look for the red circle and shoot what's chasing them." % Game.characters.size(), 16, Color(0.8, 0.9, 1.0, 0.95))
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.position = Vector2(x, 424)
	note.size = Vector2(610, 120)
	squad_side.add_child(note)


func _card(id: String, pos: Vector2, s: float, big: bool) -> Control:
	var frame := Panel.new()
	frame.add_theme_stylebox_override("panel", UI.box(Color(0.04, 0.05, 0.1), Game.color_of(id), 3 if big else 2, 8))
	frame.position = pos
	frame.size = Vector2(s, s)
	var pic := UI.texture_rect(Game.portrait(id))
	pic.position = Vector2(4, 4)
	pic.size = Vector2(s - 8, s - 8)
	frame.add_child(pic)
	return frame


func _show(m: Dictionary) -> void:
	if squad_side:
		squad_side.queue_free()
	squad_side = Control.new()
	squad_side.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(squad_side)
	if m.id == 0:
		_build_squad_panel()
	else:
		_build_empty_spots()
	desc_title.text = m.name
	desc_text.text = m.text


func _launch(m: Dictionary, locked: bool) -> void:
	if locked:
		Audio.play("hurt", -10.0)
		return
	Audio.play("ui_ok")
	Game.mission_id = m.id
	Game.go("free_fly" if m.id == 0 else "squad_select")


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause"):
		Game.go("main_menu")
