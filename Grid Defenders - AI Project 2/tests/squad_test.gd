extends SceneTree
## Squad select, driven with real mouse and keyboard events: starts empty, click to assign, drag to place, swap and
## take out, full-squad rules, launch. Needs a window (run it off-screen). Saves pictures to PICTURES if it is set.
var fails := 0
var sq: Control
var pics := OS.get_environment("PICTURES")
var mouse := Vector2.ZERO


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, what: String) -> void:
	print(("  PASS  " if ok else "  FAIL  ") + what)
	fails += 0 if ok else 1


func wait(n := 3) -> void:
	for i in n:
		await process_frame


func shot(name: String) -> void:
	if pics == "":
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [pics, name])


func move(to: Vector2, held := false) -> void:
	var e := InputEventMouseMotion.new()
	e.position = root.get_final_transform() * to
	e.global_position = e.position
	e.relative = e.position - mouse
	e.button_mask = MOUSE_BUTTON_MASK_LEFT if held else 0
	mouse = e.position
	Input.parse_input_event(e)
	await wait(2)


func press(down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = down
	e.position = mouse
	e.global_position = mouse
	e.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
	Input.parse_input_event(e)
	await wait(2)


func click(at: Vector2) -> void:
	await move(at)
	await press(true)
	await press(false)


func drag(from: Vector2, to: Vector2, picture := "") -> void:
	await move(from)
	await press(true)
	for i in 8:
		await move(from.lerp(to, (i + 1) / 8.0), true)
	if picture != "":
		await wait(8)
		await shot(picture)
	await press(false)
	await wait(4)


func key(code: Key) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.physical_keycode = code
		e.pressed = down
		Input.parse_input_event(e)
		await wait(2)


func tile(id: String) -> Vector2:
	return sq.tiles[id].get_global_rect().get_center()


func spot(i: int) -> Vector2:
	return sq.slots[i].get_global_rect().get_center()


func open() -> void:
	change_scene_to_file("res://scenes/squad_select.tscn")
	await wait(20)
	sq = current_scene


func _run() -> void:
	await create_timer(0.3).timeout
	var game := root.get_node("Game")
	game.unlocked = 2
	game.has_flown = false
	game.pilot = "juno"
	game.squad = ["ines", "pixel", "ozzo"]
	change_scene_to_file("res://scenes/briefing.tscn")
	await wait(30)
	await shot("s0_briefing")
	current_scene.buttons[2].grab_focus()
	await wait(5)
	await shot("s0_briefing_free")
	game.mission_id = 1
	await open()
	check(sq.picks == ["", "", "", ""] and sq.active == 0 and sq.launch_btn.disabled, "opens empty, commander spot first, launch locked")
	check(not sq.last_btn.visible, "no last squad to bring back before the first launch")
	await wait(40)
	await shot("s1_empty")
	await click(sq.launch_btn.get_global_rect().get_center())
	check(current_scene == sq, "launch does nothing with an empty squad")
	await click(tile("zuzu"))
	check(sq.picks == ["zuzu", "", "", ""] and sq.active == 1, "click: first pilot is the commander " + str(sq.picks))
	await click(tile("pixel"))
	await wait(30)
	await shot("s2_two")
	await click(tile("zuzu"))
	check(sq.picks == ["", "pixel", "", ""] and sq.active == 0, "clicking a pilot who is in takes them out " + str(sq.picks))
	await drag(tile("rhys"), spot(3), "s3_drag")
	check(sq.picks == ["", "pixel", "", "rhys"], "drag a portrait onto a spot " + str(sq.picks))
	await drag(spot(3), spot(0))
	check(sq.picks == ["rhys", "pixel", "", ""], "drag a spot onto an empty spot moves them " + str(sq.picks))
	await drag(spot(0), spot(1), "s4_swap")
	check(sq.picks == ["pixel", "rhys", "", ""], "drag a spot onto a full spot swaps " + str(sq.picks))
	await drag(tile("pixel"), spot(1))
	check(sq.picks == ["rhys", "pixel", "", ""], "dragging the portrait of someone already in swaps too " + str(sq.picks))
	await drag(tile("zuzu"), spot(1))
	check(sq.picks == ["rhys", "zuzu", "", ""], "dragging a new pilot onto a full spot replaces " + str(sq.picks))
	await drag(spot(1), Vector2(480, 400))
	check(sq.picks == ["rhys", "", "", ""], "dragging a pilot off into empty space takes them out " + str(sq.picks))
	await drag(spot(0), tile("grek"))
	check(sq.picks == ["", "", "", ""], "dropping them back on the portraits takes them out " + str(sq.picks))
	await drag(tile("grek"), Vector2(480, 400))
	check(sq.picks == ["", "", "", ""], "a portrait dropped nowhere changes nothing")
	await drag(tile("grek"), tile("ines"))
	check(sq.picks == ["", "", "", ""], "a portrait dropped on another portrait changes nothing " + str(sq.picks))
	await click(spot(2))
	await click(tile("zuzu"))
	check(sq.picks == ["", "", "zuzu", ""] and sq.active == 0, "click a spot, then a pilot " + str(sq.picks))
	await click(sq.slots[2].out_btn.get_global_rect().get_center())
	check(sq.picks == ["", "", "", ""], "the x takes a pilot out")
	for id in ["zuzu", "pixel", "rhys", "ylva"]:
		await click(tile(id))
	check(sq._complete() and not sq.launch_btn.disabled and sq.active == -1, "four clicks fill the squad and unlock launch " + str(sq.picks))
	await wait(40)
	await shot("s5_full")
	await click(tile("grek"))
	check(sq.picks == ["zuzu", "pixel", "rhys", "ylva"], "a fifth pilot is turned away, nobody is replaced by accident")
	await shot("s6_full_nag")
	await drag(sq.slots[1].out_btn.get_global_rect().get_center() + Vector2(-60, 40), sq.slots[2].out_btn.get_global_rect().get_center())
	check(sq.picks == ["zuzu", "rhys", "pixel", "ylva"], "dropping on a spot's x still counts as the spot " + str(sq.picks))
	await click(sq.slots[0].get_global_rect().position + Vector2(40, 100))
	await click(tile("ylva"))
	check(sq.picks == ["ylva", "rhys", "pixel", "zuzu"], "choose a spot, then someone already in: they swap " + str(sq.picks))
	await key(KEY_BACKSPACE)
	check(sq.picks == ["ylva", "rhys", "pixel", ""], "Backspace takes out the last ally " + str(sq.picks))
	await key(KEY_R)
	check(sq._complete() and sq.picks.slice(0, 3) == ["ylva", "rhys", "pixel"], "R only fills the empty spots " + str(sq.picks))
	var u := {}
	for i in 60:
		sq.random_fill()
		for p in sq.picks:
			u[p] = true
		if sq.picks.count(sq.picks[0]) != 1 or not sq._complete() or sq.picks[0] != "ylva":
			check(false, "random gave a bad squad " + str(sq.picks))
	check(u.size() == 16, "random reaches every pilot")
	sq.clear_all()
	await wait()
	sq.tiles["pixel"].grab_focus()
	await key(KEY_ENTER)
	await key(KEY_LEFT)
	await key(KEY_3)
	await key(KEY_ENTER)
	check(sq.picks[0] == "pixel" and sq.picks[1] == "" and sq.picks[2] != "", "keyboard: Enter picks, 1-4 choose the spot " + str(sq.picks))
	sq.clear_all()
	for id in ["rhys", "zuzu", "nine", "grek"]:
		await click(tile(id))
	await click(sq.launch_btn.get_global_rect().get_center())
	await wait(20)
	check(current_scene.name == "Mission" and game.pilot == "rhys" and game.squad == ["zuzu", "nine", "grek"], "launch starts the mission with that squad in that order")
	var ids := []
	for w in current_scene.wingmen:
		ids.append(w.id)
	check(ids == ["zuzu", "nine", "grek"] and current_scene.player_ship.name == "Ship_rhys", "the mission really flies them " + str(ids))
	game.mission_id = 2
	await open()
	check(sq.picks == ["", "", "", ""] and sq.last_btn.visible, "Mission 2 opens empty as well, with Last squad on offer")
	await click(sq.last_btn.get_global_rect().get_center())
	check(sq.picks == ["rhys", "zuzu", "nine", "grek"], "Last squad brings them back")
	await key(KEY_ESCAPE)
	await wait(5)
	check(current_scene.name == "Briefing", "Esc goes back to the briefing")
	print("DONE  %d failed" % fails)
	quit(fails)
