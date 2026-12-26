extends Node
## Films the real game: this script moves a mouse pointer and presses keys like a player would.
## Nothing is faked, it goes through the same input code as your own mouse.
##
## godot --write-movie out.avi --fixed-fps 30 res://tools/film.tscn -- <seed> <part> [shots folder]

const FPS := 30.0

var game: Node
var cursor := Vector2(640, 420)
var words := ""
var words_age := 0.0
var shift := false
var _paint := Control.new()
var _shots := ""
var _seed := 1
var _frame := 0
var _font: Font = load("res://assets/fonts/BarlowCondensed-SemiBold.ttf")


func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	_seed = int(a[0])
	_shots = a[2] if a.size() > 2 else ""
	process_mode = Node.PROCESS_MODE_ALWAYS
	seed(_seed)
	var layer := CanvasLayer.new()
	layer.layer = 50
	add_child(layer)
	layer.add_child(_paint)
	_paint.set_anchors_preset(Control.PRESET_FULL_RECT)
	_paint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_paint.draw.connect(_draw_pointer)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Commander.HABITS_FILE))
	_run.call_deferred(a[1])


func _run(part: String) -> void:
	var tree := get_tree()
	get_parent().remove_child(self)      # survive the change to the game's own scene
	tree.root.add_child(self)
	if _shots != "":
		# Only draw the frames we save. Needs --fixed-fps, and must go if the game ever uses GPU particles.
		RenderingServer.render_loop_enabled = false
	var main: GDScript = load("res://scripts/main.gd")
	main.next_side = "" if part == "menu" else part
	get_tree().change_scene_to_file("res://scenes/main.tscn")
	await wait(0.1)
	game = get_tree().current_scene
	await call("part_" + part)
	await wait(0.1)
	get_tree().quit()


func _process(delta: float) -> void:
	_frame += 1
	words_age += delta / Engine.time_scale
	_paint.queue_redraw()


# ------------------------------------------------------------------ player's hands

var battle: Battle:
	get: return game.battle
var control: PlayerControl:
	get: return game.control


func wait(secs: float) -> void:
	for i in int(secs * FPS):
		await get_tree().process_frame


func say(t: String) -> void:
	words = t
	words_age = 0.0


func shot(file: String) -> void:
	if _shots == "none":
		return
	if _shots != "":
		RenderingServer.render_loop_enabled = true
		for i in 4:
			await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(_shots + "/" + file + ".png")
		RenderingServer.render_loop_enabled = false


func glide(to: Vector2, secs := 0.45) -> void:
	var from := cursor
	var n := maxi(1, int(secs * FPS))
	for i in n:
		var old := cursor
		cursor = from.lerp(to, smoothstep(0.0, 1.0, float(i + 1) / n))
		var e := InputEventMouseMotion.new()
		e.position = cursor
		e.global_position = cursor
		e.relative = cursor - old
		Input.parse_input_event(e)
		await get_tree().process_frame


func over(world: Vector3, secs := 0.45) -> void:
	await glide(control.camera.unproject_position(world), secs)


func press(button: MouseButton, down: bool, double := false) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = button
	e.pressed = down
	e.double_click = double
	e.shift_pressed = shift
	e.position = cursor
	e.global_position = cursor
	Input.parse_input_event(e)
	await get_tree().process_frame
	await get_tree().process_frame


func click(button := MOUSE_BUTTON_LEFT) -> void:
	await press(button, true)
	await press(button, false)


func key(k: Key) -> void:
	for down: bool in [true, false]:
		var e := InputEventKey.new()
		e.physical_keycode = k
		e.keycode = k
		e.pressed = down
		e.shift_pressed = shift
		Input.parse_input_event(e)
		await get_tree().process_frame


## Right click: walk there. look = drag towards that point first.
func walk(world: Vector3, look := Vector3.INF, secs := 0.4) -> void:
	await over(world, secs)
	if look == Vector3.INF:
		await click(MOUSE_BUTTON_RIGHT)
	else:
		await press(MOUSE_BUTTON_RIGHT, true)
		await over(world + (look - world).normalized() * 1.8, 0.25)
		await press(MOUSE_BUTTON_RIGHT, false)


## E, Q, F and then a click on a wall or a place.
func use(k: Key, world: Vector3, secs := 0.45) -> void:
	await key(k)
	await over(world, secs)
	await wait(0.12)
	await click()


func look_to(p: Vector3, zoom: float) -> void:
	control.focus = p
	control.zoom = zoom


# -------------------------------------------------------------------------- parts

func part_menu() -> void:
	await wait(3.0)
	await shot("menu")


func part_attack() -> void:
	battle.message.connect(func(t: String, _c: Color) -> void: print("%5.1f  %s" % [battle.time, t]))
	battle.thought.connect(func(t: String) -> void: print("%5.1f    (red) %s" % [battle.time, t]))
	battle.round_over.connect(func(won: bool, why: String) -> void: print("RESULT ", won, " ", why, " ", battle.time))
	game.hud.hide_help = true
	say("The game starts paused. You plan, then let it run.")
	await wait(2.6)
	await shot("plan")
	# Husk: thermite on the outside wall of the server room, then wait for GO, then go in
	say("Husk burns a hole in the back wall. Everyone waits for GO.")
	await click_card(1)
	await use(KEY_Q, Vector3(13, 0.8, 0), 0.7)
	await key(KEY_H)
	await walk(Vector3(13.6, 0, 2.0), Vector3(12, 0, 5))
	await wait(0.3)
	await shot("husk")
	await key(KEY_3)
	await walk(Vector3(10.6, 0, -2.2), Vector3(12, 0, 0))
	await key(KEY_H)
	await walk(Vector3(12.2, 0, 1.9), Vector3(10, 0, 4))
	await key(KEY_1)
	await walk(Vector3(15.8, 0, -2.4), Vector3(13, 0, 0))
	await key(KEY_H)
	await use(KEY_Q, Vector3(12.2, 0, 3.8))
	await walk(Vector3(14.4, 0, 1.6), Vector3(12, 0, 5))
	say("Owl and Patch come through the bedroom at the same time.")
	await key(KEY_4)
	await walk(Vector3(18.6, 0, -1.7), Vector3(19, 0, 0))
	await key(KEY_H)
	await walk(Vector3(17.4, 0, 2.6), Vector3(14, 0, 3))
	await key(KEY_5)
	await walk(Vector3(20.2, 0, -1.8), Vector3(19, 0, 0))
	await key(KEY_H)
	await walk(Vector3(18.6, 0, 3.6), Vector3(16, 0, 3))
	await wait(0.4)
	await shot("planned")
	for u in battle.alive(0):
		print(u.name, u.position, u.orders.map(func(o: Dictionary) -> String: return "%s %s" % [o["type"], o.get("at", "")]))
	say("The drone goes first, to see who is home.")
	await key(KEY_6)
	await walk(Vector3(13, 0, 9.0))
	shift = true
	await walk(Vector3(13, 0, 6.8))
	await walk(Vector3(12.6, 0, 4.7))
	shift = false
	await wait(0.5)
	await key(KEY_SPACE)
	say("LIVE")
	await wait(2.0)
	await shot("live")
	say("Red panel: what the enemy commander is thinking")
	await key(KEY_F1)
	await wait(3.0)
	await shot("drone")
	await wait(3.0)
	await shot("drone2")
	# until the thermite sits on the wall
	for i in 60:
		if not battle.charges.is_empty():
			break
		await wait(0.5)
	say("Everybody is in place. Pause, look closer, then GO.")
	await wait(1.0)
	await key(KEY_SPACE)
	look_to(Vector3(16.2, 0, 0.9), 22.5)
	await wait(2.4)
	await shot("ready")
	say("")
	await key(KEY_G)
	await wait(0.9)
	await shot("thermite")
	await key(KEY_TAB)
	await wait(2.4)
	await shot("boom")
	await wait(1.4)
	await shot("boom2")
	await key(KEY_TAB)
	await finish_round("a")


## Play on like a person: whoever has nothing to do goes where the enemy was last seen, or hacks.
func finish_round(tag: String) -> void:
	var n := 0
	while battle.phase == "action" and n < 40:
		n += 1
		await wait(1.0)
		if n % 2 == 0:
			await shot("%s%02d" % [tag, n])
		if battle.phase != "action":
			break
		var idle: Operator = null
		var hacker := false
		for u in battle.alive(0):
			if u.busy() and u.orders[0]["type"] == "hack":
				hacker = true
			if not u.busy() and u.target == null and idle == null:
				idle = u
		if idle == null:
			continue
		var place := Vector3.INF
		for e: Operator in battle.ghosts:
			if place == Vector3.INF or battle.ghosts[e]["at"].distance_to(idle.position) < place.distance_to(idle.position):
				place = battle.ghosts[e]["at"]
		if n > 5 and not hacker:
			await key((KEY_1 + idle.slot) as Key)
			await walk(HouseMap.SERVER_AT)
			say("%s, get on the server!" % idle.data["name"])
		elif place != Vector3.INF:
			await key((KEY_1 + idle.slot) as Key)
			await walk(place)
	await wait(3.5)
	await shot(tag + "_end")
	await wait(2.0)


func click_card(slot: int) -> void:
	var total := 5 * 140.0 + 90.0
	await glide(Vector2(618 - total / 2.0 + slot * 140.0 + 60, 680))
	await click()


func part_defend() -> void:
	battle.message.connect(func(t: String, _c: Color) -> void: print("%5.1f  %s" % [battle.time, t]))
	battle.thought.connect(func(t: String) -> void: print("%5.1f    (red) %s" % [battle.time, t]))
	battle.round_over.connect(func(won: bool, why: String) -> void: print("RESULT ", won, " ", why, " ", battle.time))
	game.hud.hide_help = true
	look_to(Vector3(13, 0, 3.6), 24.0)
	await key(KEY_SPACE)
	say("Now you defend. One minute to put up steel and set traps.")
	await wait(1.6)
	await click_card(0)
	await use(KEY_E, Vector3(13, 0.8, 0))
	shift = true
	await use(KEY_E, Vector3(15, 0.8, 0))
	await walk(Vector3(14.6, 0, 4.4), Vector3(13, 0, 0))
	shift = false
	await key(KEY_2)
	await use(KEY_Q, Vector3(19, 0, 1.2))
	shift = true
	await use(KEY_Q, Vector3(13, 0, 8.6))
	await use(KEY_F, Vector3(13, 0.8, 6))
	await walk(Vector3(10.9, 0, 4.6), Vector3(13, 0, 6))
	shift = false
	await key(KEY_3)
	await use(KEY_E, Vector3(9, 0.8, 0))
	shift = true
	await use(KEY_E, Vector3(8, 0.8, 1))
	await walk(Vector3(11.0, 0, 3.4), Vector3(9, 0, 0))
	shift = false
	await key(KEY_4)
	await use(KEY_E, Vector3(16, 0.8, 1))
	shift = true
	await use(KEY_E, Vector3(16, 0.8, 5))
	await walk(Vector3(17.6, 0, 4.2), Vector3(19, 0, 6))
	shift = false
	await key(KEY_5)
	await use(KEY_E, Vector3(8, 0.8, 5))
	shift = true
	await use(KEY_E, Vector3(9, 0.8, 6))
	await walk(Vector3(9.4, 0, 3.8), Vector3(16, 0, 3))
	shift = false
	await wait(0.4)
	await shot("d_plan")
	await key(KEY_SPACE)
	say("Steel stops normal charges. Only thermite gets through.")
	await wait(3.0)
	await shot("d_build")
	await wait(3.0)
	await shot("d_build2")
	for i in 60:
		if battle.alive(0).all(func(u: Operator) -> bool: return not u.busy()):
			break
		await wait(0.5)
	look_to(Vector3(12.4, 0, 6.0), 31.0)
	await wait(0.6)
	await shot("d_ready")
	await key(KEY_G)
	await key(KEY_F1)
	say("Here they come. You only hear them: the red rings are footsteps.")
	for i in 80:
		await wait(0.5)
		if i % 6 == 5:
			await shot("d%02d" % i)
		if i == 14:
			say("")
		if not battle.charges.is_empty() or battle.phase != "action":
			break
	say("A charge on the wall! Pause, and aim everybody at it.")
	await key(KEY_SPACE)
	if not battle.charges.is_empty():
		var wall: WallSection = battle.charges[0]["section"]
		look_to(wall.position + (HouseMap.SERVER_AT - wall.position).normalized() * 2.5, 22.0)
		await wait(1.0)
		# two stay on the doors, everybody else watches the wall from the side, not right in front of it
		var n := 0
		for u in battle.alive(0):
			if u.slot in [3, 4]:
				continue
			var side := -1.0 if n % 2 else 1.0
			var inward := (HouseMap.SERVER_AT - wall.position)
			inward = wall.normal * signf(inward.dot(wall.normal))
			var to: Vector3 = wall.position + inward * (3.4 + n * 0.4) + wall.along * side * (2.1 + n * 0.3)
			await key((KEY_1 + u.slot) as Key)
			await walk(battle.house.free_spot(to), wall.position)
			n += 1
	await wait(0.8)
	await shot("d_charge")
	await key(KEY_SPACE)
	say("")
	for i in 60:
		if battle.phase != "action":
			break
		await wait(1.0)
		if i % 3 == 0:
			await shot("e%02d" % i)
	await wait(3.5)
	await shot("d_end")
	await wait(2.0)


# ------------------------------------------------------------------------ pointer

func _draw_pointer() -> void:
	var p := cursor
	var arrow := PackedVector2Array([p, p + Vector2(0, 21), p + Vector2(5, 16.5), p + Vector2(8.5, 24), p + Vector2(12, 22.4), p + Vector2(8.6, 15), p + Vector2(15, 15)])
	_paint.draw_colored_polygon(arrow, Color.WHITE)
	arrow.append(p)
	_paint.draw_polyline(arrow, Color("0b1018"), 1.6, true)
	if words != "":
		var a := smoothstep(0.0, 0.25, words_age)
		var w := _font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, 27).x + 36.0
		var r := Rect2(640 - w / 2.0, 548, w, 42)
		_paint.draw_rect(r, Color(0.04, 0.06, 0.09, 0.86 * a))
		_paint.draw_rect(Rect2(r.position, Vector2(4, 42)), Color(1.0, 0.85, 0.29, a))
		_paint.draw_string(_font, r.position + Vector2(18, 30), words, HORIZONTAL_ALIGNMENT_LEFT, -1, 27, Color(1, 1, 1, a))
