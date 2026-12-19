extends Control
## Mission select. Pick a mission (or free fly), see your pilot and your 3-ship squad, then launch.
## In this rough draft only one pilot (Riptide) can be chosen; the full game will let you pick 1 pilot + 3 wingmen.

const MISSIONS := [
	{"id": 1, "name": "MISSION 1:  LUNAR GATE",
		"text": "Raiders have taken the relay gate on the Moon's far side. Fly low over the craters, knock out their guns, and break the gate keeper before it locks the route to Earth.\n\nTip: fly through every green ring. Something might open up."},
	{"id": 2, "name": "MISSION 2:  ATLANTIC WALL",
		"text": "The raiders pushed through to Earth. Hold the line over the Atlantic at sunset: sea platforms, tall pylons, and a heavy carrier called the Tidecrusher.\n\nClear Mission 1 to unlock."},
	{"id": 0, "name": "FREE FLY PRACTICE",
		"text": "Open space above the Moon with your squad. Shoot targets, fly through rings, try barrel rolls and boosts. You cannot get shot down here."},
]

var desc_title: Label
var desc_text: Label
var buttons: Array[Button] = []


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

	_build_squad_panel()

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
	var t := UI.label("YOUR PILOT", 20, Color(1.0, 0.85, 0.3), true)
	t.position = Vector2(x, 110)
	add_child(t)
	# the one pilot available in this draft, plus locked slots for the full roster
	var pilot := _card(Game.pilot, Vector2(x, 144), 150, true)
	add_child(pilot)
	var c := Game.character(Game.pilot)
	var info := UI.label("%s  \"%s\"\n%s\nShip: %s (%s)" % [c.name, c.callsign, c.type, c.ship.name, c["ship"]["class"]], 15, Color(0.85, 0.9, 1.0))
	info.position = Vector2(x + 166, 150)
	add_child(info)
	var locked_note := UI.label("More pilots unlock when the final 8 are chosen.", 13, Color(0.7, 0.75, 0.85, 0.8))
	locked_note.position = Vector2(x + 166, 236)
	add_child(locked_note)
	for i in 3:
		var slot := Panel.new()
		slot.add_theme_stylebox_override("panel", UI.box(Color(0.05, 0.06, 0.1, 0.9), Color(1, 1, 1, 0.12), 1, 6))
		slot.position = Vector2(x + 166 + i * 66, 262)
		slot.size = Vector2(56, 34)
		add_child(slot)
		var q := UI.label("?", 18, Color(1, 1, 1, 0.3), true)
		q.position = Vector2(22, 4)
		slot.add_child(q)

	var t2 := UI.label("YOUR SQUAD", 20, Color(1.0, 0.85, 0.3), true)
	t2.position = Vector2(x, 330)
	add_child(t2)
	for i in Game.squad.size():
		var id: String = Game.squad[i]
		var card := _card(id, Vector2(x + i * 205, 366), 120, false)
		add_child(card)
		var ch := Game.character(id)
		var l := UI.label("%s\n%s\n%s" % [ch.callsign.to_upper(), ch.name, ch.type], 14, Color(0.85, 0.9, 1.0))
		l.position = Vector2(x + i * 205, 494)
		add_child(l)
	var roles := UI.label("Keep them alive! When a wingman yells for help, look for the red circle and shoot what's chasing them.", 14, Color(0.7, 0.85, 1.0, 0.85))
	roles.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	roles.position = Vector2(x, 570)
	roles.size = Vector2(600, 60)
	add_child(roles)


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
	desc_title.text = m.name
	desc_text.text = m.text


func _launch(m: Dictionary, locked: bool) -> void:
	if locked:
		Audio.play("hurt", -10.0)
		return
	Audio.play("ui_ok")
	Game.mission_id = m.id
	Game.go("free_fly" if m.id == 0 else "mission")


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause"):
		Game.go("main_menu")
