class_name Hud
extends Control
## Everything flat on top of the 3D picture: paths, names, cards, buttons, clock.

const INK := Color("0b1018")
const GO_YELLOW := Color("ffd84a")
const SPEED_COLORS := [Color("6fb7ff"), Color("ffb347"), Color("7dff8e")]
const ACTION_NAMES := {"thermite": "Thermite", "flash": "Flashbang", "heal": "Heal", "mine": "Mine", "charge": "Breach charge", "reinforce": "Put up steel", "board": "Board up"}

var battle: Battle
var control: PlayerControl
var show_thoughts := false
var thought_age := 99.0
var hide_help := false

var _bold: Font = load("res://assets/fonts/BarlowCondensed-Bold.ttf")
var _semi: Font = load("res://assets/fonts/BarlowCondensed-SemiBold.ttf")
var _med: Font = load("res://assets/fonts/BarlowCondensed-Medium.ttf")
var _feed: Array[Dictionary] = []
var _portraits := {}
var _buttons: Array[Dictionary] = []     ## {"rect", "do"} rebuilt every frame
var _clock := 0.0
var _go_flash := 0.0
var _big := {"text": "", "age": 99.0, "color": Color.WHITE}


func setup(p_battle: Battle, p_control: PlayerControl) -> void:
	battle = p_battle
	control = p_control
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	battle.message.connect(func(t: String, c: Color) -> void:
		_feed.append({"text": t, "color": c, "age": 0.0})
		if _feed.size() > 6:
			_feed.pop_front())
	battle.thought.connect(func(_t: String) -> void: thought_age = 0.0)
	battle.contact.connect(func(_u: Operator) -> void: big("CONTACT", Color("ff6a5a")))
	for u in battle.units:
		if u.team == 0:
			_portraits[u] = _take_portrait(u)


func big(words: String, c: Color) -> void:
	_big = {"text": words, "age": 0.0, "color": c}


## A little photo studio: the operator's own 3D model, filmed once.
func _take_portrait(u: Operator) -> ViewportTexture:
	var v := SubViewport.new()
	v.size = Vector2i(180, 180)
	v.own_world_3d = true
	v.transparent_bg = true
	v.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(v)
	var model := OperatorLook.new()
	v.add_child(model)
	model.setup(u.data)
	var cam := Camera3D.new()
	v.add_child(cam)
	cam.fov = 24.0
	if u.is_drone():
		cam.look_at_from_position(Vector3(0.7, 0.75, 1.0), Vector3(0, 0.16, 0))
	else:
		cam.look_at_from_position(Vector3(0.75, 1.55, 3.0), Vector3(0.0, 1.3, 0))
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-35, 40, 0)
	sun.light_energy = 1.5
	v.add_child(sun)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("b9c8e8")
	env.environment.ambient_light_energy = 0.9
	v.add_child(env)
	return v.get_texture()


func _process(delta: float) -> void:
	var real := delta / Engine.time_scale
	_clock += real
	thought_age += real
	_big["age"] += real
	for f in _feed:
		f["age"] += real
	while not _feed.is_empty() and _feed[0]["age"] > 7.0:
		_feed.pop_front()
	queue_redraw()


## Clicks on the drawn buttons. Runs before PlayerControl gets the mouse.
func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_F1:
		show_thoughts = not show_thoughts
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and control.enabled:
		for b in _buttons:
			if (b["rect"] as Rect2).has_point(event.position):
				(b["do"] as Callable).call(event)
				get_viewport().set_input_as_handled()
				return


# ------------------------------------------------------------------------ drawing

func _draw() -> void:
	_buttons.clear()
	_draw_mood()
	_draw_walls()
	_draw_orders()
	_draw_sounds()
	_draw_people()
	_draw_top()
	_draw_feed()
	if show_thoughts:
		_draw_thoughts()
	if not control.enabled or battle.phase == "over":
		return
	_draw_cards()
	_draw_actions()
	_draw_speed()
	_draw_big()
	if control.box_from != Vector2.INF and control.box_from.distance_to(control.mouse_screen) > 12.0:
		var r := Rect2(control.box_from, Vector2.ZERO).expand(control.mouse_screen)
		draw_rect(r, Color(0.6, 0.85, 1.0, 0.12))
		draw_rect(r, Color(0.6, 0.85, 1.0, 0.8), false, 1.5)


func _p(world: Vector3) -> Vector2:
	return control.camera.unproject_position(world)


func _text(f: Font, at: Vector2, words: String, px: int, c: Color, align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0) -> void:
	draw_string_outline(f, at, words, align, width, px, 5, Color(INK, 0.75 * c.a))
	draw_string(f, at, words, align, width, px, c)


func _panel(r: Rect2, c := Color(0.043, 0.063, 0.094, 0.82), edge := Color(1, 1, 1, 0.10)) -> void:
	draw_rect(r, c)
	draw_rect(r, edge, false, 1.0)


## Blue edges when paused, orange in slow motion.
func _draw_mood() -> void:
	if control.speed == PlayerControl.Speed.LIVE or battle.phase == "over" or not control.enabled:
		return
	var c: Color = SPEED_COLORS[control.speed]
	var clear := Color(c, 0.0)
	var edge := Color(c, 0.30)
	var w := size.x
	var h := size.y
	var d := 90.0
	draw_polygon([Vector2(0, 0), Vector2(w, 0), Vector2(w, d), Vector2(0, d)], [edge, edge, clear, clear])
	draw_polygon([Vector2(0, h - d), Vector2(w, h - d), Vector2(w, h), Vector2(0, h)], [clear, clear, edge, edge])
	draw_polygon([Vector2(0, 0), Vector2(d, 0), Vector2(d, h), Vector2(0, h)], [edge, clear, clear, edge])
	draw_polygon([Vector2(w - d, 0), Vector2(w, 0), Vector2(w, h), Vector2(w - d, h)], [clear, edge, edge, clear])


func _wall_outline(s: WallSection, c: Color, thick := 2.5) -> void:
	var pts := PackedVector2Array()
	for k: Array in [[-1, 0.0], [1, 0.0], [1, 1.6], [-1, 1.6], [-1, 0.0]]:
		pts.append(_p(s.position + s.along * float(k[0]) + Vector3(0, k[1], 0)))
	draw_colored_polygon(pts.slice(0, 4), Color(c, 0.22))
	draw_polyline(pts, c, thick, true)


## While aiming a charge or steel plate: show every wall that works.
func _draw_walls() -> void:
	if control.pending in ["charge", "thermite", "reinforce", "board"]:
		for s in battle.house.sections:
			if control.can_use(control.pending, s):
				var bad := control.pending == "charge" and s.shown_state == WallSection.State.STEEL
				_wall_outline(s, Color("ff6a5a") if bad else Color(GO_YELLOW, 0.45), 1.5)
		if control.hover_wall:
			var s := control.hover_wall
			_wall_outline(s, GO_YELLOW, 4.0)
			_text(_semi, _p(s.position + Vector3(0, 1.6, 0)) + Vector2(-120, -12), s.describe(), 20, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 240)
	elif control.pending in ["flash", "mine", "heal"]:
		var c := _p(control.mouse_ground)
		draw_arc(c, 26.0, 0, TAU, 32, GO_YELLOW, 2.0, true)
		draw_arc(c, 5.0, 0, TAU, 12, GO_YELLOW, 2.0, true)
	for c in battle.charges:
		if c["team"] == 0:
			var at := _p(c["section"].position + Vector3(0, 1.7, 0))
			var beat := 0.5 + 0.5 * sin(_clock * 7.0)
			draw_circle(at, 13.0, Color(INK, 0.8), true, -1, true)
			draw_arc(at, 13.0, 0, TAU, 24, Color("ff5a3c").lerp(GO_YELLOW, beat), 2.5, true)
			_text(_bold, at + Vector2(-12, 7), "G", 20, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 24)


func _dashes(pts: PackedVector2Array, c: Color, width: float) -> void:
	for i in range(1, pts.size()):
		draw_dashed_line(pts[i - 1], pts[i], Color(INK, 0.6), width + 2.5, 9.0, true, true)
		draw_dashed_line(pts[i - 1], pts[i], c, width, 9.0, true, true)


## The plan: where everybody will walk and what they will do there.
func _draw_orders() -> void:
	for u in battle.units:
		if u.team != 0 or not u.alive or not u.busy():
			continue
		var picked := control.selected.has(u)
		var paused := control.speed == PlayerControl.Speed.PAUSE
		var c := Color(u.data["color"], 0.95 if picked else (0.55 if paused else 0.22))
		var at := u.position
		var first := true
		var step := 0
		for o in u.orders:
			step += 1
			var goal := at
			match o["type"]:
				"move", "mine", "flash":
					goal = o["at"]
				"charge", "thermite", "reinforce", "board":
					goal = o["section"].spot(o.get("side", o["section"].side_of(at)), 0.75)
				"hack":
					goal = HouseMap.SERVER_AT + Vector3(0, 0, 0.9)
				"heal":
					goal = o["who"].position
			if goal != at:
				var way := battle.house.find_path(at, goal) if not (first and u.path_left().size() > 1) else u.path_left()
				var pts := PackedVector2Array()
				for q in way:
					pts.append(_p(q + Vector3(0, 0.05, 0)))
				if pts.size() > 1:
					_dashes(pts, c, 3.0 if picked else 2.0)
			var g := _p(goal + Vector3(0, 0.05, 0))
			match o["type"]:
				"move":
					draw_circle(g, 6.0, Color(INK, 0.7), true, -1, true)
					draw_circle(g, 4.0, c, true, -1, true)
					var look_at_point: Vector3 = o.get("look", Vector3.INF)
					if look_at_point != Vector3.INF:
						var far := _p(goal + (look_at_point - goal).normalized() * 1.5)
						draw_line(g, far, c, 2.5, true)
						draw_circle(far, 3.0, c, true, -1, true)
				"hold_go" when picked or paused:
					_tag(g + Vector2(0, 20), "WAIT FOR GO", GO_YELLOW)
				_:
					var words: String = {"charge": "BREACH", "thermite": "THERMITE", "reinforce": "STEEL", "board": "BOARD UP", "mine": "MINE", "flash": "FLASH", "hack": "HACK", "heal": "HEAL"}.get(o["type"], "")
					if words != "" and (picked or paused):
						_tag(g + Vector2(0, -16), words, u.data["color"])
			at = goal
			first = false


func _tag(at: Vector2, words: String, c: Color) -> void:
	var w := _bold.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x + 12.0
	draw_rect(Rect2(at - Vector2(w / 2.0, 10), Vector2(w, 19)), Color(INK, 0.88))
	draw_rect(Rect2(at - Vector2(w / 2.0, 10), Vector2(3, 19)), c)
	draw_string(_bold, at + Vector2(-w / 2.0 + 7, 5), words, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color.WHITE)


## Red ripples: your team hears something it cannot see.
func _draw_sounds() -> void:
	for s in battle.sounds:
		var t: float = s["age"] / 1.1
		var at := _p(s["at"])
		var loud := 34.0 if s["kind"] == "shots" else 22.0
		for k in 2:
			var q := clampf(t * 1.3 - k * 0.25, 0.0, 1.0)
			if q > 0.0:
				draw_arc(at, 5.0 + q * loud, 0, TAU, 28, Color(1.0, 0.42, 0.35, (1.0 - q) * 0.85), 2.0, true)
	for e: Operator in battle.ghosts:
		var g: Dictionary = battle.ghosts[e]
		var fade := clampf(1.0 - (battle.time - g["time"]) / 14.0, 0.0, 1.0) * 0.9
		var at := _p(g["at"] + Vector3(0, 0.9, 0))
		var red := Color(1.0, 0.36, 0.3, fade)
		draw_circle(at + Vector2(0, -9), 6.0, red, false, 2.0, true)
		draw_arc(at + Vector2(0, 10), 10.0, PI, TAU, 14, red, 2.0, true)
		_text(_semi, at + Vector2(-40, 30), "last seen", 14, Color(1, 0.7, 0.65, fade), HORIZONTAL_ALIGNMENT_CENTER, 80)


func _draw_people() -> void:
	for u in battle.units:
		if not u.alive or not u.visible:
			continue
		var head := _p(u.position + Vector3(0, 2.05 if not u.is_drone() else 0.7, 0))
		var feet := _p(u.position)
		var picked := control.selected.has(u)
		var c: Color = u.data["color"]
		if picked:
			draw_set_transform(feet, 0.0, Vector2(1, 0.88))
			draw_arc(Vector2.ZERO, 21.0 if not u.is_drone() else 14.0, 0, TAU, 40, Color(INK, 0.6), 5.0, true)
			draw_arc(Vector2.ZERO, 21.0 if not u.is_drone() else 14.0, 0, TAU, 40, c, 2.5, true)
			draw_set_transform(Vector2.ZERO)
		if u.is_drone():
			continue
		var share: float = u.hp / u.data["hp"]
		var bar := Rect2(head + Vector2(-19, -5), Vector2(38, 5))
		draw_rect(bar.grow(1.5), Color(INK, 0.85))
		draw_rect(Rect2(bar.position, Vector2(38.0 * share, 5)), (Color("ff5a4a") if u.team == 1 else c) if share > 0.35 else Color("ff3030"))
		_text(_semi, head + Vector2(-50, -9), u.data["name"], 15, Color.WHITE if u.team == 0 else Color("ffc2ba"), HORIZONTAL_ALIGNMENT_CENTER, 100)
		if u.stunned > 0.0:
			_text(_bold, head + Vector2(-50, -25), "STUNNED", 15, GO_YELLOW, HORIZONTAL_ALIGNMENT_CENTER, 100)
		elif u.work_total > 0.0 and u.work > 0.0:
			draw_arc(head + Vector2(0, -36), 11.0, -PI / 2.0, -PI / 2.0 + TAU, 28, Color(INK, 0.8), 6.0, true)
			draw_arc(head + Vector2(0, -36), 11.0, -PI / 2.0, -PI / 2.0 + TAU * u.work / u.work_total, 28, GO_YELLOW, 4.0, true)
	if battle.hack > 0.0:
		var at := _p(HouseMap.SERVER_AT + Vector3(0, 1.9, 0))
		var share := battle.hack / GameData.HACK_TIME
		draw_rect(Rect2(at + Vector2(-52, -8), Vector2(104, 13)), Color(INK, 0.9))
		draw_rect(Rect2(at + Vector2(-50, -6), Vector2(100.0 * share, 9)), Color("4cf0ff"))
		_text(_bold, at + Vector2(-60, -12), "HACKING %d%%" % int(share * 100), 17, Color("bff8ff"), HORIZONTAL_ALIGNMENT_CENTER, 120)


func _draw_top() -> void:
	var mid := size.x / 2.0
	_panel(Rect2(mid - 150, 10, 300, 54))
	var secs := maxi(0, ceili(battle.time_left))
	var hot := battle.phase == "action" and secs <= 30
	_text(_bold, Vector2(mid - 50, 48), "%d:%02d" % [secs / 60, secs % 60], 36, Color("ff6a5a") if hot else Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 100)
	var word: String = {"plan": "PLAN YOUR ATTACK" if battle.player_side == "attack" else "READY", "prep": "PREPARE THE HOUSE", "action": "ATTACK: HACK THE SERVER" if battle.player_side == "attack" else "DEFEND THE SERVER", "over": "ROUND OVER"}[battle.phase]
	_text(_semi, Vector2(mid - 150, 82), word, 17, Color("dfe8f5"), HORIZONTAL_ALIGNMENT_CENTER, 300)
	for t in 2:
		var list := battle.team(t)
		for i in 5:
			var x := mid - 66 - i * 17 if t == 0 else mid + 66 + i * 17
			var on := i < list.size() and list[i].alive
			var c := Color("8fd8ff") if t == 0 else Color("ff6a5a")
			draw_circle(Vector2(x, 37), 6.0, c if on else Color(1, 1, 1, 0.16), true, -1, true)


func _draw_feed() -> void:
	var y := 30.0
	for f in _feed:
		var a := 1.0 - smoothstep(5.5, 7.0, f["age"])
		_text(_semi, Vector2(18, y), f["text"], 19, Color(f["color"], a))
		y += 24.0


func _draw_thoughts() -> void:
	var w := 372.0
	var x := size.x - w - 14.0
	var lines: Array[Dictionary] = []
	var from := maxi(0, battle.thoughts.size() - 5)
	var h := 34.0
	for i in range(from, battle.thoughts.size()):
		var box := _med.get_multiline_string_size(battle.thoughts[i], HORIZONTAL_ALIGNMENT_LEFT, w - 24, 18)
		lines.append({"text": battle.thoughts[i], "h": box.y, "new": i == battle.thoughts.size() - 1})
		h += box.y + 5.0
	_panel(Rect2(x, 10, w, h + 4), Color(0.13, 0.035, 0.04, 0.86), Color(1.0, 0.4, 0.33, 0.55))
	_text(_bold, Vector2(x + 12, 31), "ENEMY COMMANDER IS THINKING  (F1)", 16, Color("ff8d7e"))
	var y := 38.0
	for l in lines:
		var fresh: bool = l["new"] and thought_age < 2.5
		draw_multiline_string(_med, Vector2(x + 12, y + 17), l["text"], HORIZONTAL_ALIGNMENT_LEFT, w - 24, 18, -1, Color.WHITE if fresh else Color(1.0, 0.82, 0.78, 0.72))
		y += l["h"] + 5.0


func _draw_cards() -> void:
	var w := 134.0
	var h := 84.0
	var mine: Array[Operator] = []
	for u in battle.units:
		if u.team == 0:
			mine.append(u)
	var total := 0.0
	for u in mine:
		total += (w if not u.is_drone() else 84.0) + 6.0
	var x := size.x / 2.0 - total / 2.0 - 22.0
	var y := size.y - h - 12.0
	for u in mine:
		var cw := w if not u.is_drone() else 84.0
		var picked := control.selected.has(u)
		var c: Color = u.data["color"]
		var r := Rect2(x, y - (6.0 if picked else 0.0), cw, h)
		_panel(r, Color(0.09, 0.125, 0.175, 0.95) if picked else Color(0.043, 0.063, 0.094, 0.84), c if picked else Color(1, 1, 1, 0.12))
		draw_rect(Rect2(r.position, Vector2(cw, 3)), c if u.alive else Color(1, 1, 1, 0.15))
		var fade := Color.WHITE if u.alive else Color(0.4, 0.4, 0.45, 0.6)
		draw_texture_rect(_portraits[u], Rect2(r.position + Vector2(cw - 70 if not u.is_drone() else 8, 12), Vector2(70, 70) if not u.is_drone() else Vector2(66, 66)), false, fade)
		_text(_bold, r.position + Vector2(8, 22), "%d" % (u.slot + 1), 18, c if u.alive else Color.GRAY)
		_text(_bold, r.position + Vector2(20, 22) if not u.is_drone() else r.position + Vector2(20, 22), u.data["name"], 19, fade)
		if not u.is_drone():
			_text(_med, r.position + Vector2(8, 39), u.data["job"], 14, Color(0.8, 0.86, 0.95, fade.a))
			var share: float = u.hp / u.data["hp"]
			draw_rect(Rect2(r.position + Vector2(8, h - 11), Vector2(60, 5)), Color(1, 1, 1, 0.14))
			draw_rect(Rect2(r.position + Vector2(8, h - 11), Vector2(60 * share, 5)), c if share > 0.35 else Color("ff4a3c"))
			_text(_semi, r.position + Vector2(8, 58), _doing(u), 14, GO_YELLOW if u.alive and u.target else Color(0.72, 0.8, 0.9))
		elif not u.alive:
			_text(_bold, r.position + Vector2(8, 60), "LOST", 18, Color("ff6a5a"))
		var who := u
		_buttons.append({"rect": r, "do": func(e: InputEventMouseButton) -> void: control.select_slot(who.slot, e.shift_pressed)})
		x += cw + 6.0


func _doing(u: Operator) -> String:
	if not u.alive:
		return "DOWN"
	if u.stunned > 0.0:
		return "stunned"
	if u.target:
		return "SHOOTING"
	if not u.busy():
		return "watching"
	return {"move": "moving", "hold_go": "waits for GO", "charge": "breaching", "thermite": "breaching", "reinforce": "building", "board": "building", "mine": "sets a mine", "flash": "flash out", "heal": "healing", "hack": "hacking"}.get(u.orders[0]["type"], "")


func _button(r: Rect2, key: String, words: String, c: Color, on: bool, do: Callable, active := false) -> void:
	_panel(r, Color(c, 0.32) if active else Color(0.043, 0.063, 0.094, 0.84), c if active else Color(1, 1, 1, 0.14))
	var a := 1.0 if on else 0.35
	draw_rect(Rect2(r.position + Vector2(5, 5), Vector2(24, r.size.y - 10)), Color(c, 0.9 * a))
	draw_string(_bold, r.position + Vector2(5, r.size.y / 2.0 + 7), key, HORIZONTAL_ALIGNMENT_CENTER, 24, 19, INK)
	_text(_semi, r.position + Vector2(36, r.size.y / 2.0 + 6), words, 18, Color(1, 1, 1, a))
	if on:
		_buttons.append({"rect": r, "do": func(_e: InputEventMouseButton) -> void: do.call()})


func _draw_actions() -> void:
	var u := control.first()
	var x := 14.0
	var y := size.y - 44.0
	var waiting := false
	for v in battle.alive(0):
		for o in v.orders:
			if o["type"] == "hold_go":
				waiting = true
	for c in battle.charges:
		if c["team"] == 0:
			waiting = true
	if battle.phase == "prep":
		_button(Rect2(x, y, 176, 34), "G", "Ready, start now", GO_YELLOW, true, func() -> void: battle.start_action())
	elif battle.player_side == "attack" or waiting:
		var beat := 0.5 + 0.5 * sin(_clock * 6.0)
		_button(Rect2(x, y, 176, 34), "G", "GO!  blow charges", GO_YELLOW if not waiting else GO_YELLOW.lerp(Color.WHITE, beat * 0.5), waiting, control.go, waiting)
	if u == null:
		return
	y -= 38.0
	if not u.is_drone():
		_button(Rect2(x, y, 176, 32), "H", "Wait for GO", Color("cfd8e6"), true, control.hold_for_go)
		y -= 36.0
	if battle.player_side == "defend" and not u.is_drone():
		_button(Rect2(x, y, 176, 32), "F", "Board up", Color("d79a5c"), true, func() -> void: control.start_action("board"), control.pending == "board")
		y -= 36.0
	var wall := "charge" if battle.player_side == "attack" else "reinforce"
	if u.gear.has(wall):
		_button(Rect2(x, y, 176, 32), "E", "%s  x%d" % [ACTION_NAMES[wall], u.gear[wall]], Color("ff9a5c"), u.gear[wall] > 0, func() -> void: control.start_action(wall), control.pending == wall)
		y -= 36.0
	var g := control.gadget_of(u)
	if g != "":
		_button(Rect2(x, y, 176, 32), "Q", "%s  x%d" % [ACTION_NAMES[g], u.gear[g]], u.data["color"], u.gear[g] > 0, func() -> void: control.start_action(g), control.pending == g)
		y -= 36.0
	_text(_bold, Vector2(x, y + 24), u.data["name"].to_upper(), 20, u.data["color"])


func _draw_speed() -> void:
	var x := size.x - 14.0 - 3 * 78.0
	var y := size.y - 58.0
	var names := ["PAUSE", "SLOW", "LIVE"]
	var keys := ["Space", "Tab", "Space"]
	for i in 3:
		var r := Rect2(x + i * 78.0, y, 74, 46)
		var on := control.speed == i
		var c: Color = SPEED_COLORS[i]
		_panel(r, Color(c, 0.9) if on else Color(0.043, 0.063, 0.094, 0.84), c if on else Color(1, 1, 1, 0.14))
		var ink := INK if on else Color(1, 1, 1, 0.75)
		draw_string(_bold, r.position + Vector2(0, 24), names[i], HORIZONTAL_ALIGNMENT_CENTER, 74, 21, ink)
		draw_string(_med, r.position + Vector2(0, 40), keys[i], HORIZONTAL_ALIGNMENT_CENTER, 74, 13, Color(ink, 0.7))
		var s := i as PlayerControl.Speed
		_buttons.append({"rect": r, "do": func(_e: InputEventMouseButton) -> void: control.set_speed(s)})
	if control.speed == PlayerControl.Speed.PAUSE and not hide_help:
		var tips := "Right click: walk (drag: choose where to look, double click: run)     Shift: add to the plan     H: wait for GO     Space: live"
		var wide := _semi.get_string_size(tips, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x + 32.0
		draw_rect(Rect2((size.x - wide) / 2.0, size.y - 134, wide, 28), Color(0.04, 0.06, 0.09, 0.8))
		_text(_semi, Vector2(0, size.y - 114), tips, 17, Color("bcdcff"), HORIZONTAL_ALIGNMENT_CENTER, size.x)


func _draw_big() -> void:
	var t: float = _big["age"]
	if t < 1.3:
		var a := 1.0 - smoothstep(0.8, 1.3, t)
		var px := int(lerpf(86, 64, smoothstep(0.0, 0.15, t)))
		_text(_bold, Vector2(0, 172), _big["text"], px, Color(_big["color"], a), HORIZONTAL_ALIGNMENT_CENTER, size.x)
