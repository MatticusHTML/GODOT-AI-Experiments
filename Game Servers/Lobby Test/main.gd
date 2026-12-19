extends Control
## Lobby Test: host or join a room by code, then move your square with the
## arrow keys and see your friends' squares move too.
##
## Automated test (used by run_local_test.ps1), no window needed:
##   godot --headless --path . -- --auto=host --players=3 --codefile=C:/x/code.txt --out=C:/x/host.json
##   godot --headless --path . -- --auto=join --players=3 --codefile=C:/x/code.txt --out=C:/x/join1.json
## Add --url=ws://127.0.0.1:8787 to test against a local "wrangler dev".

const COLORS := [Color("#ff5a5a"), Color("#4fc3f7"), Color("#9ccc65"), Color("#ffca28"),
		Color("#ba68c8"), Color("#ff8a65"), Color("#4db6ac"), Color("#f06292")]

var peer: RoomRelayPeer
var my_name := "Player"
var positions: Dictionary = {}      # peer id -> Vector2
var names: Dictionary = {}          # peer id -> String
var _send_timer := 0.0

# UI
var url_edit: LineEdit
var name_edit: LineEdit
var code_edit: LineEdit
var status_label: Label
var code_label: Label
var log_box: RichTextLabel
var arena: Control

# Auto test
var args: Dictionary = {}
var auto_mode := ""
var expected_players := 2
var heard_hello: Dictionary = {}    # peer id -> name
var pos_packets: Dictionary = {}    # peer id -> count
var big_ok: Dictionary = {}         # peer id -> true
var started_ms := 0
var said_hello := false
var finished := false


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var kv: PackedStringArray = a.trim_prefix("--").split("=", true, 1)
		args[kv[0]] = kv[1] if kv.size() > 1 else ""
	auto_mode = args.get("auto", "")
	expected_players = int(args.get("players", "2"))
	started_ms = Time.get_ticks_msec()
	_build_ui()
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	if args.has("quit-after"):     # test helper: leave suddenly after N seconds
		get_tree().create_timer(float(args["quit-after"])).timeout.connect(get_tree().quit)
	if auto_mode == "host":
		my_name = "Host"
		_host()
	elif auto_mode == "join":
		my_name = "Joiner-%d" % (randi() % 1000)
		_wait_for_code_then_join()


func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Color("#15171c")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var side := VBoxContainer.new()
	side.position = Vector2(16, 16)
	side.custom_minimum_size = Vector2(300, 0)
	add_child(side)

	var title := Label.new()
	title.text = "Lobby Test"
	title.add_theme_font_size_override("font_size", 28)
	side.add_child(title)

	side.add_child(_small("Server"))
	url_edit = LineEdit.new()
	url_edit.text = args.get("url", RoomRelayPeer.DEFAULT_URL)
	side.add_child(url_edit)

	side.add_child(_small("Your name"))
	name_edit = LineEdit.new()
	name_edit.text = OS.get_environment("USERNAME") if OS.get_environment("USERNAME") != "" else "Player"
	side.add_child(name_edit)

	var host_btn := Button.new()
	host_btn.text = "Host a room"
	host_btn.pressed.connect(func(): my_name = name_edit.text; _host())
	side.add_child(host_btn)

	side.add_child(_small("Or join with a code"))
	var row := HBoxContainer.new()
	code_edit = LineEdit.new()
	code_edit.placeholder_text = "ABCDE"
	code_edit.max_length = 5
	code_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	code_edit.text_submitted.connect(func(_t): my_name = name_edit.text; _join(code_edit.text))
	row.add_child(code_edit)
	var join_btn := Button.new()
	join_btn.text = "Join"
	join_btn.pressed.connect(func(): my_name = name_edit.text; _join(code_edit.text))
	row.add_child(join_btn)
	side.add_child(row)

	code_label = Label.new()
	code_label.add_theme_font_size_override("font_size", 40)
	code_label.add_theme_color_override("font_color", Color("#ffca28"))
	side.add_child(code_label)

	status_label = Label.new()
	status_label.text = "Not connected."
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	side.add_child(status_label)

	var hi_btn := Button.new()
	hi_btn.text = "Wave to everyone"
	hi_btn.pressed.connect(func(): if _online(): hello_from.rpc(my_name))
	side.add_child(hi_btn)

	log_box = RichTextLabel.new()
	log_box.custom_minimum_size = Vector2(300, 220)
	log_box.scroll_following = true
	side.add_child(log_box)

	arena = Control.new()
	arena.position = Vector2(340, 16)
	arena.size = Vector2(600, 560)
	arena.draw.connect(_draw_arena)
	add_child(arena)


func _small(t: String) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_color_override("font_color", Color("#9aa0aa"))
	return l


func _log(t: String) -> void:
	print("[%s] %s" % [my_name, t])
	if log_box:
		log_box.append_text(t + "\n")


func _new_peer() -> RoomRelayPeer:
	multiplayer.multiplayer_peer = null
	peer = RoomRelayPeer.new()
	peer.server_url = url_edit.text.strip_edges()
	peer.room_created.connect(_on_room_created)
	peer.room_joined.connect(_on_room_joined)
	peer.room_error.connect(_on_room_error)
	return peer


func _host() -> void:
	status_label.text = "Making a room..."
	var p := _new_peer()
	if p.host_room() == OK:
		multiplayer.multiplayer_peer = p


func _join(code: String) -> void:
	status_label.text = "Joining %s..." % code.to_upper()
	var p := _new_peer()
	if p.join_room(code) == OK:
		multiplayer.multiplayer_peer = p


func _wait_for_code_then_join() -> void:
	var path: String = args.get("codefile", "")
	while not FileAccess.file_exists(path) or FileAccess.get_file_as_string(path).strip_edges().length() != 5:
		await get_tree().create_timer(0.2).timeout
		if Time.get_ticks_msec() - started_ms > 30000:
			_finish(false, "never got a room code")
			return
	_join(FileAccess.get_file_as_string(path).strip_edges())


func _online() -> bool:
	return peer != null and peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED


func _on_room_created(code: String) -> void:
	code_label.text = code
	status_label.text = "Room ready. Tell your friends the code above."
	_log("Hosting room %s" % code)
	_add_me()
	if auto_mode == "host":
		var f := FileAccess.open(args.get("codefile", ""), FileAccess.WRITE)
		f.store_string(code)
		f.close()


func _on_room_joined(code: String) -> void:
	code_label.text = code
	status_label.text = "In room %s as player %d." % [code, multiplayer.get_unique_id()]
	_log("Joined room %s as %d" % [code, multiplayer.get_unique_id()])
	_add_me()


func _on_room_error(message: String) -> void:
	status_label.text = message
	_log("Error: " + message)
	if auto_mode != "" and not finished:
		_finish(false, message)


func _add_me() -> void:
	var id := multiplayer.get_unique_id()
	positions[id] = Vector2(100 + (positions.size() * 80) % 400, 280)
	names[id] = my_name
	arena.queue_redraw()


func _on_peer_connected(id: int) -> void:
	_log("Player %d connected" % id)
	positions[id] = Vector2(300, 280)
	names[id] = "?"
	arena.queue_redraw()


func _on_peer_disconnected(id: int) -> void:
	_log("Player %d left" % id)
	positions.erase(id)
	names.erase(id)
	arena.queue_redraw()


@rpc("any_peer", "call_remote", "reliable")
func hello_from(sender_name: String) -> void:
	var from := multiplayer.get_remote_sender_id()
	names[from] = sender_name
	heard_hello[from] = sender_name
	_log("%s (%d) waves" % [sender_name, from])
	arena.queue_redraw()


@rpc("any_peer", "call_remote", "unreliable_ordered")
func set_pos(p: Vector2) -> void:
	var from := multiplayer.get_remote_sender_id()
	positions[from] = p
	pos_packets[from] = pos_packets.get(from, 0) + 1
	arena.queue_redraw()


@rpc("any_peer", "call_remote", "reliable")
func big_blob(data: PackedByteArray) -> void:
	var from := multiplayer.get_remote_sender_id()
	var ok := data.size() == 20000 and data[0] == 7 and data[19999] == 7
	big_ok[from] = ok


func _process(delta: float) -> void:
	if not _online():
		return
	var me := multiplayer.get_unique_id()
	if not positions.has(me):
		return
	var dir := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	if dir != Vector2.ZERO:
		positions[me] = (positions[me] + dir * 260.0 * delta).clamp(Vector2(20, 20), arena.size - Vector2(20, 20))
		arena.queue_redraw()
	_send_timer += delta
	if _send_timer >= 0.05:      # 20 updates a second
		_send_timer = 0.0
		set_pos.rpc(positions[me])
	if auto_mode != "":
		_auto_step()


func _auto_step() -> void:
	var others := multiplayer.get_peers().size()
	if not said_hello and others >= expected_players - 1:
		said_hello = true
		hello_from.rpc(my_name)
		var blob := PackedByteArray()
		blob.resize(20000)
		blob.fill(7)
		big_blob.rpc(blob)
	if said_hello and not finished:
		var done := heard_hello.size() >= expected_players - 1 and big_ok.size() >= expected_players - 1
		for id in heard_hello:
			if pos_packets.get(id, 0) < 20:
				done = false
		if done:
			_finish(true, "")
	if not finished and Time.get_ticks_msec() - started_ms > 45000:
		_finish(false, "timed out")


func _finish(ok: bool, why: String) -> void:
	finished = true
	var result := {
		"ok": ok and not big_ok.values().has(false),
		"why": why,
		"role": auto_mode,
		"my_id": multiplayer.get_unique_id() if peer else 0,
		"room": peer.room_code if peer else "",
		"peers": multiplayer.get_peers() if _online() else [],
		"heard_hello_from": heard_hello,
		"position_packets": pos_packets,
		"big_packet_ok": big_ok,
		"seconds": (Time.get_ticks_msec() - started_ms) / 1000.0,
	}
	_log("RESULT " + JSON.stringify(result))
	var f := FileAccess.open(args.get("out", "user://result.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify(result, "  "))
	f.close()
	# The host stays a little longer so the joiners can finish their checks.
	await get_tree().create_timer(4.0 if auto_mode == "host" else 1.0).timeout
	get_tree().quit(0 if result["ok"] else 1)


func _draw_arena() -> void:
	arena.draw_rect(Rect2(Vector2.ZERO, arena.size), Color("#1f232b"))
	arena.draw_rect(Rect2(Vector2.ZERO, arena.size), Color("#3a404c"), false, 2.0)
	var font := ThemeDB.fallback_font
	for id in positions:
		var c: Color = COLORS[abs(hash(id)) % COLORS.size()]
		var p: Vector2 = positions[id]
		arena.draw_rect(Rect2(p - Vector2(18, 18), Vector2(36, 36)), c)
		var label: String = names.get(id, "?")
		if id == multiplayer.get_unique_id():
			label += " (you)"
		arena.draw_string(font, p + Vector2(-30, -26), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 14)
	if positions.is_empty():
		arena.draw_string(font, Vector2(20, 40), "Host or join a room, then use the arrow keys.", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color("#9aa0aa"))
