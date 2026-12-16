## The boss script. It owns the game state and connects the rules, the 3D pieces, the camera,
## the sound and the menus together.
extends Node3D

enum State { MENU, PLAYING, ANIMATING, PROMOTING, PAUSED, OVER }

const SETTINGS_PATH := "user://settings.cfg"

var state := State.MENU
var rules := ChessRules.new()
var history: Array[Dictionary] = []   # snapshots for undo
var fallen := {ChessRules.BLACK: [], ChessRules.WHITE: []}
var last_move := {}
var pieces := {}                      # square -> Stickman
var selected := -1
var legal_for_selected: Array[Dictionary] = []
var cursor := -1
var move_count := 0

var castle: Castle
var board: Board3D
var rig: CameraRig
var audio: GameAudio
var ui: GameUI
var piece_root: Node3D
var debris_root: Node3D

var _pending_promotion: Array[Dictionary] = []
# Bumped whenever the board is rebuilt, so an animation that was running can tell it is stale.
var _generation := 0


func _ready() -> void:
	castle = Castle.new()
	add_child(castle)
	board = Board3D.new()
	add_child(board)
	piece_root = Node3D.new()
	piece_root.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(piece_root)
	debris_root = Node3D.new()
	debris_root.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(debris_root)
	rig = CameraRig.new()
	add_child(rig)
	audio = GameAudio.new()
	add_child(audio)
	ui = GameUI.new()
	ui.audio = audio
	_load_settings()
	add_child(ui)
	ui.build()
	ui.play_pressed.connect(start_game)
	ui.restart_pressed.connect(start_game)
	ui.menu_pressed.connect(go_to_menu)
	ui.resume_pressed.connect(func(): _set_paused(false))
	ui.promotion_picked.connect(_on_promotion_picked)
	ui.settings_changed.connect(_on_settings_changed)
	_apply_settings()
	go_to_menu()


func _load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) == OK:
		for key: String in ui.settings:
			ui.settings[key] = cfg.get_value("settings", key, ui.settings[key])


func _on_settings_changed() -> void:
	_apply_settings()
	var cfg := ConfigFile.new()
	for key: String in ui.settings:
		cfg.set_value("settings", key, ui.settings[key])
	cfg.save(SETTINGS_PATH)


func _apply_settings() -> void:
	audio.music_volume = ui.settings.music
	audio.sfx_volume = ui.settings.sfx
	castle.set_fancy(ui.settings.fancy)
	get_viewport().msaa_3d = Viewport.MSAA_4X if ui.settings.fancy else Viewport.MSAA_2X
	get_viewport().scaling_3d_scale = 1.0 if ui.settings.fancy else 0.8
	var mode := DisplayServer.WINDOW_MODE_FULLSCREEN if ui.settings.fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
	if DisplayServer.window_get_mode() != mode and (ui.settings.fullscreen or DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN):
		DisplayServer.window_set_mode(mode)


func go_to_menu() -> void:
	get_tree().paused = false
	_reset_board()
	state = State.MENU
	rig.menu_orbit = true
	audio.menu_mode()
	ui.show_screen("menu")


func start_game() -> void:
	get_tree().paused = false
	_reset_board()
	state = State.PLAYING
	if rig.menu_orbit:
		rig.menu_orbit = false
		rig.pitch = -0.42
		rig.distance = 9.6
	rig.face_team(ChessRules.BLACK, 2.0)
	audio.game_mode()
	audio.play("game_start")
	ui.show_screen("hud")
	_refresh()


func _reset_board() -> void:
	rules = ChessRules.new()
	history.clear()
	fallen = {ChessRules.BLACK: [], ChessRules.WHITE: []}
	last_move = {}
	move_count = 0
	cursor = -1
	board.show_cursor(-1)
	_rebuild_pieces()


func _rebuild_pieces() -> void:
	_generation += 1
	selected = -1
	legal_for_selected.clear()
	_pending_promotion.clear()
	board.clear_marks()
	for child in piece_root.get_children() + debris_root.get_children():
		child.queue_free()
	pieces.clear()
	for sq in 64:
		if rules.board[sq] != ChessRules.EMPTY:
			_spawn(rules.board[sq], sq)


func _spawn(piece: int, sq: int) -> Stickman:
	var s := Stickman.create(ChessRules.type_of(piece), ChessRules.color_of(piece))
	s.position = Board3D.square_to_world(sq)
	piece_root.add_child(s)
	pieces[sq] = s
	return s


func _refresh() -> void:
	board.clear_marks()
	if not last_move.is_empty():
		board.mark(last_move.from, "last")
		board.mark(last_move.to, "last")
	var in_check := rules.in_check(rules.turn)
	if in_check:
		board.mark(rules.king_square(rules.turn), "check")
	if selected >= 0:
		board.mark(selected, "selected")
		for m in legal_for_selected:
			board.mark(m.to, "capture" if m.capture >= 0 else "move")
	ui.set_turn(rules.turn, "Check!" if in_check else "")
	for team in [ChessRules.BLACK, ChessRules.WHITE]:
		ui.set_fallen(team, fallen[team])


func _set_paused(on: bool) -> void:
	get_tree().paused = on
	if on:
		state = State.PAUSED
		ui.show_screen("pause")
	else:
		state = State.PLAYING
		ui.show_screen("hud")


func select_square(sq: int) -> void:
	if state != State.PLAYING or sq < 0:
		return
	if selected >= 0:
		var matching: Array[Dictionary] = []
		for m in legal_for_selected:
			if m.to == sq:
				matching.append(m)
		if matching.size() > 1:
			# Four moves to the same square means a pawn promotion. Ask which piece.
			_pending_promotion = matching
			state = State.PROMOTING
			ui.show_screen("promotion")
			return
		if matching.size() == 1:
			play_move(matching[0])
			return
	var piece := rules.board[sq]
	if piece != ChessRules.EMPTY and ChessRules.color_of(piece) == rules.turn and sq != selected:
		selected = sq
		legal_for_selected = rules.moves_from(sq)
		audio.play("select")
	else:
		if selected >= 0 and sq != selected:
			audio.play("illegal")
		selected = -1
		legal_for_selected.clear()
	_refresh()


func _on_promotion_picked(piece_type: int) -> void:
	if state != State.PROMOTING:
		return
	for m in _pending_promotion:
		if m.promo == piece_type:
			state = State.PLAYING
			ui.show_screen("hud")
			play_move(m)
			return


func play_move(m: Dictionary) -> void:
	state = State.ANIMATING
	var gen := _generation
	history.append({"rules": rules.copy(), "fallen": fallen.duplicate(true), "last": last_move.duplicate(), "count": move_count})
	selected = -1
	legal_for_selected.clear()
	board.clear_marks()

	var mover: Stickman = pieces[m.from]
	var victim: Stickman = pieces.get(m.capture) if m.capture >= 0 else null
	if victim:
		fallen[victim.team].append(victim.piece_type)
		pieces.erase(m.capture)
	pieces.erase(m.from)
	pieces[m.to] = mover
	var dest := Board3D.square_to_world(m.to)

	if victim:
		await _attack(mover, victim, dest, gen)
	else:
		await _walk(mover, dest, gen)
	if gen != _generation:
		return

	if m.rook_from >= 0:
		var rook: Stickman = pieces[m.rook_from]
		pieces.erase(m.rook_from)
		pieces[m.rook_to] = rook
		await _walk(rook, Board3D.square_to_world(m.rook_to), gen)
		if gen != _generation:
			return

	if m.promo != 0:
		audio.play("promote")
		_burst(dest, mover.team)
		var team := mover.team
		mover.queue_free()
		var fresh := _spawn(m.promo + team, m.to)
		fresh.scale = Vector3.ONE * 0.05
		var tw := fresh.create_tween()
		tw.tween_property(fresh, "scale", Vector3.ONE, 0.8).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		await tw.finished
		if gen != _generation:
			return

	rules.make_move(m)
	last_move = m
	move_count += 1
	cursor = -1
	board.show_cursor(-1)
	state = State.PLAYING
	_refresh()

	var result := rules.status()
	if result != ChessRules.PLAYING:
		_game_over(result)
		return
	if rules.in_check(rules.turn):
		audio.play("check")
	if ui.settings.auto_camera:
		rig.face_team(rules.turn)


func _turn_to(piece: Stickman, direction: Vector3, seconds: float) -> void:
	var target := atan2(direction.x, direction.z)
	target = piece.rotation.y + wrapf(target - piece.rotation.y, -PI, PI)
	var tw := piece.create_tween()
	tw.tween_property(piece, "rotation:y", target, seconds)
	await tw.finished


func _walk(piece: Stickman, dest: Vector3, gen: int) -> void:
	var dir := dest - piece.position
	if dir.length() < 0.05:
		return
	var home_facing := Vector3(0, 0, -1 if piece.team == ChessRules.WHITE else 1)
	await _turn_to(piece, dir, 0.18)
	if gen != _generation:
		return
	audio.play("gallop" if piece.mounted else "move")
	piece.walking = true
	var seconds := clampf(dir.length() * 0.38, 0.6, 1.7)
	var tw := piece.create_tween()
	tw.tween_property(piece, "position", dest, seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await tw.finished
	if gen != _generation:
		return
	piece.walking = false
	await _turn_to(piece, home_facing, 0.22)


func _attack(attacker: Stickman, victim: Stickman, dest: Vector3, gen: int) -> void:
	var dir := victim.position - attacker.position
	dir.y = 0
	var stop := victim.position - dir.normalized() * 0.78
	_turn_to(victim, -dir, 0.3)
	await _turn_to(attacker, dir, 0.2)
	if gen != _generation:
		return
	if attacker.position.distance_to(stop) > 0.15 and dir.length() > 0.9:
		audio.play("gallop" if attacker.mounted else "move")
		attacker.walking = true
		var tw := attacker.create_tween()
		tw.tween_property(attacker, "position", stop, clampf(dir.length() * 0.32, 0.45, 1.5)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		await tw.finished
		if gen != _generation:
			return
		attacker.walking = false
	await attacker.swing().finished
	if gen != _generation:
		return
	audio.play("strike")
	audio.play("shatter")
	rig.shake(0.22)
	_shatter(victim, dir.normalized())
	attacker.recover()
	await get_tree().create_timer(0.75, false).timeout
	if gen != _generation:
		return
	await _walk(attacker, dest, gen)


## Breaks a stickman into its parts and lets physics throw them around.
func _shatter(victim: Stickman, push: Vector3) -> void:
	var meshes := victim.find_children("*", "MeshInstance3D", true, false)
	for mi: MeshInstance3D in meshes:
		var body := RigidBody3D.new()
		var xf := mi.global_transform
		var scl := xf.basis.get_scale()
		body.transform = Transform3D(xf.basis.orthonormalized(), xf.origin)
		body.collision_layer = 2
		body.collision_mask = 1
		var copy := MeshInstance3D.new()
		copy.mesh = mi.mesh
		copy.material_override = mi.material_override
		copy.scale = scl
		body.add_child(copy)
		var aabb := mi.mesh.get_aabb()
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = (aabb.size * scl.abs() * 0.8).max(Vector3.ONE * 0.03)
		shape.shape = box
		body.add_child(shape)
		debris_root.add_child(body)
		body.linear_velocity = push * randf_range(1.5, 4.5) + Vector3(randf_range(-2, 2), randf_range(1.5, 5), randf_range(-2, 2))
		body.angular_velocity = Vector3(randf_range(-9, 9), randf_range(-9, 9), randf_range(-9, 9))
		var tw := body.create_tween()
		tw.tween_interval(randf_range(2.6, 3.8))
		tw.tween_property(copy, "scale", Vector3.ONE * 0.001, 0.7)
		tw.tween_callback(body.queue_free)
	_burst(victim.position, victim.team)
	victim.queue_free()


## A puff of glowing embers in the team's color.
func _burst(pos: Vector3, team: int) -> void:
	var p := CPUParticles3D.new()
	p.position = pos + Vector3(0, 0.7, 0)
	p.one_shot = true
	p.explosiveness = 0.95
	p.amount = 70
	p.lifetime = 1.3
	p.spread = 180.0
	p.initial_velocity_min = 1.0
	p.initial_velocity_max = 3.5
	p.gravity = Vector3(0, -3, 0)
	var quad := QuadMesh.new()
	quad.size = Vector2(0.17, 0.17)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = Castle.soft_dot()
	quad.material = m
	p.mesh = quad
	var ramp := Gradient.new()
	var c := Color(0.65, 0.25, 1.0) if team == ChessRules.BLACK else Color(1.0, 0.78, 0.3)
	ramp.set_color(0, c)
	ramp.set_color(1, Color(c, 0.0))
	p.color_ramp = ramp
	debris_root.add_child(p)
	p.emitting = true
	p.finished.connect(p.queue_free)


func _game_over(result: int) -> void:
	state = State.OVER
	var gen := _generation
	ui.set_banner("Checkmate" if result == ChessRules.CHECKMATE else "Draw")
	if result == ChessRules.CHECKMATE:
		var winner := rules.turn ^ 8
		audio.play("checkmate")
		rig.shake(0.3)
		var king_sq := rules.king_square(rules.turn)
		var king: Stickman = pieces[king_sq]
		pieces.erase(king_sq)
		_shatter(king, Vector3.UP)
		for s: Stickman in pieces.values():
			s.cheering = s.team == winner
		await get_tree().create_timer(2.6, false).timeout
		if gen != _generation or state != State.OVER:
			return
		ui.show_game_over(GameUI.team_name(winner) + " win!", VictoryLine.for_checkmate(winner, move_count))
	else:
		audio.play("draw")
		var why: String = {
			ChessRules.STALEMATE: "Stalemate. No legal moves, but no check either.",
			ChessRules.DRAW_FIFTY: "Fifty moves passed with no capture and no pawn move.",
			ChessRules.DRAW_REPETITION: "The same position came up three times.",
			ChessRules.DRAW_MATERIAL: "Neither side has enough pieces left to checkmate.",
		}[result]
		await get_tree().create_timer(1.2, false).timeout
		if gen != _generation or state != State.OVER:
			return
		ui.show_game_over("It's a draw", why)


func undo() -> void:
	if history.is_empty() or state not in [State.PLAYING, State.OVER]:
		return
	var snap: Dictionary = history.pop_back()
	rules = snap.rules
	fallen = snap.fallen
	last_move = snap.last
	move_count = snap.count
	_rebuild_pieces()
	state = State.PLAYING
	ui.show_screen("hud")
	_refresh()
	if ui.settings.auto_camera:
		rig.face_team(rules.turn, 0.9)


## Finds which square the mouse is pointing at. Pieces count too, so clicking a head works.
func _square_under_mouse(screen_pos: Vector2) -> int:
	var from := rig.cam.project_ray_origin(screen_pos)
	var dir := rig.cam.project_ray_normal(screen_pos)
	var best := -1
	var best_dist := INF
	for sq: int in pieces:
		var s: Stickman = pieces[sq]
		# Cheap box test first, then test against the actual shapes so you click what you see.
		var box := AABB(s.position + Vector3(-0.9, 0, -0.9), Vector3(1.8, s.height + 0.6, 1.8))
		if box.intersects_ray(from, dir) == null:
			continue
		var dist := s.ray_distance(from, dir)
		if dist < best_dist:
			best_dist = dist
			best = sq
	var floor_hit = Plane(Vector3.UP, 0.0).intersects_ray(from, dir)
	var floor_sq := Board3D.world_to_square(floor_hit) if floor_hit != null else -1
	# A square you are allowed to move to wins over a tall piece standing in front of it.
	for m in legal_for_selected:
		if m.to == floor_sq:
			return floor_sq
	return best if best >= 0 else floor_sq


func _move_cursor(dx: int, dy: int) -> void:
	if cursor < 0:
		cursor = 52 if rules.turn == ChessRules.BLACK else 12
	else:
		# "Up" on the keyboard should mean "away from me", wherever the camera is.
		var v := Vector3(dx, 0, -dy).rotated(Vector3.UP, roundf(rig.yaw / (PI / 2)) * (PI / 2))
		var f := clampi((cursor & 7) + roundi(v.x), 0, 7)
		var r := clampi((cursor >> 3) - roundi(v.z), 0, 7)
		cursor = r * 8 + f
	board.show_cursor(cursor)
	ui.set_hover(rules.board[cursor])


func _unhandled_input(event: InputEvent) -> void:
	if state == State.MENU:
		return
	if event is InputEventMouseMotion:
		if event.button_mask & (MOUSE_BUTTON_MASK_RIGHT | MOUSE_BUTTON_MASK_MIDDLE):
			rig.orbit(event.relative.x * 0.006, event.relative.y * 0.005)
		elif state == State.PLAYING:
			var sq := _square_under_mouse(event.position)
			ui.set_hover(rules.board[sq] if sq >= 0 else 0)
	elif event is InputEventMouseButton and event.pressed:
		match event.button_index:
			MOUSE_BUTTON_LEFT:
				if state == State.PLAYING:
					select_square(_square_under_mouse(event.position))
			MOUSE_BUTTON_WHEEL_UP: rig.zoom(-0.6)
			MOUSE_BUTTON_WHEEL_DOWN: rig.zoom(0.6)
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_U: undo()
			KEY_C: rig.face_team(rules.turn, 0.9)
			KEY_UP: _cursor_input(0, 1)
			KEY_DOWN: _cursor_input(0, -1)
			KEY_LEFT: _cursor_input(-1, 0)
			KEY_RIGHT: _cursor_input(1, 0)
			KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
				if cursor >= 0:
					select_square(cursor)
			KEY_BACKSPACE: _cancel_selection()
	elif event is InputEventJoypadButton and event.pressed:
		match event.button_index:
			JOY_BUTTON_DPAD_UP: _cursor_input(0, 1)
			JOY_BUTTON_DPAD_DOWN: _cursor_input(0, -1)
			JOY_BUTTON_DPAD_LEFT: _cursor_input(-1, 0)
			JOY_BUTTON_DPAD_RIGHT: _cursor_input(1, 0)
			JOY_BUTTON_A:
				if cursor >= 0:
					select_square(cursor)
			JOY_BUTTON_B: _cancel_selection()
			JOY_BUTTON_Y: undo()


func _cursor_input(dx: int, dy: int) -> void:
	if state == State.PLAYING:
		_move_cursor(dx, dy)


func _cancel_selection() -> void:
	if state == State.PLAYING and selected >= 0:
		selected = -1
		legal_for_selected.clear()
		_refresh()


# Pause and fullscreen are handled here, ahead of the menus, so they always work.
func _input(event: InputEvent) -> void:
	var pause_pressed := false
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_F11:
			ui.settings.fullscreen = not ui.settings.fullscreen
			_on_settings_changed()
			return
		pause_pressed = event.keycode == KEY_ESCAPE
	elif event is InputEventJoypadButton and event.pressed:
		pause_pressed = event.button_index == JOY_BUTTON_START
	if not pause_pressed:
		return
	match state:
		State.PLAYING: _set_paused(true)
		State.PAUSED: _set_paused(false)
		State.PROMOTING:
			state = State.PLAYING
			_pending_promotion.clear()
			ui.show_screen("hud")
		_: return
	get_viewport().set_input_as_handled()
