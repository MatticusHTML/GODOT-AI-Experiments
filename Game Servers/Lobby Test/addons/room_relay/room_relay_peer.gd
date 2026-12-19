class_name RoomRelayPeer
extends MultiplayerPeerExtension
## Online play by room code, through the Matticus HQ Godot game servers Worker.
##
## Drop-in replacement for ENetMultiplayerPeer: RPCs, MultiplayerSpawner and
## MultiplayerSynchronizer all work as normal. No ports to open, no plugin.
##
##   var peer := RoomRelayPeer.new()
##   peer.room_created.connect(func(code): print("Tell your friends: ", code))
##   peer.host_room()                 # or: peer.join_room("ABCDE")
##   multiplayer.multiplayer_peer = peer
##
## The host is peer 1 (the "server"), like ENet. When the host leaves, the room ends.

## The live server. Override per game if you ever move it.
const DEFAULT_URL := "wss://matticus-hq-godot-game-servers.matticus-hq.workers.dev"

## Emitted on the host when the room exists. Show this code to your friends.
signal room_created(code: String)
## Emitted on a client once it is inside the room.
signal room_joined(code: String)
## Emitted when something goes wrong (bad code, room full, host left, no internet).
signal room_error(message: String)

var server_url := DEFAULT_URL
var room_code := ""
var last_error := ""

var _ws := WebSocketPeer.new()
var _status := MultiplayerPeer.CONNECTION_DISCONNECTED
var _unique_id := 0
var _peers: Dictionary = {}          # peer id -> true
var _queue: Array = []               # [{from:int, data:PackedByteArray}]
var _target := 0
var _channel := 0
var _mode := MultiplayerPeer.TRANSFER_MODE_RELIABLE
var _refusing := false
var _ping_timer := 0.0
var _last_tick := 0


## Make a new room. Listen for room_created to get the code.
func host_room(url: String = "") -> Error:
	return _open(url, "/host")


## Join a friend's room by its code (not case sensitive).
func join_room(code: String, url: String = "") -> Error:
	code = code.strip_edges().to_upper()
	if code.is_empty():
		return ERR_INVALID_PARAMETER
	return _open(url, "/join/" + code.uri_encode())


func _open(url: String, path: String) -> Error:
	if url != "":
		server_url = url
	_close()
	last_error = ""
	room_code = ""
	_ws = WebSocketPeer.new()
	_ws.inbound_buffer_size = 1 << 20
	_ws.outbound_buffer_size = 1 << 20
	_ws.max_queued_packets = 4096
	var err := _ws.connect_to_url(server_url.trim_suffix("/") + path)
	if err != OK:
		last_error = "Could not reach the game server (%s)." % error_string(err)
		room_error.emit(last_error)
		return err
	_status = MultiplayerPeer.CONNECTION_CONNECTING
	_last_tick = Time.get_ticks_msec()
	return OK


# --- MultiplayerPeerExtension ----------------------------------------------

func _poll() -> void:
	if _ws.get_ready_state() == WebSocketPeer.STATE_CLOSED and _status == MultiplayerPeer.CONNECTION_DISCONNECTED:
		return
	_ws.poll()
	var state := _ws.get_ready_state()
	if state == WebSocketPeer.STATE_OPEN:
		while _ws.get_available_packet_count() > 0:
			var pkt := _ws.get_packet()
			if _ws.was_string_packet():
				_on_control(pkt.get_string_from_utf8())
			elif pkt.size() >= 4 and _status == MultiplayerPeer.CONNECTION_CONNECTED:
				_queue.append({"from": pkt.decode_s32(0), "data": pkt.slice(4)})
		# Keep-alive so routers and Cloudflare don't drop a quiet connection.
		var now := Time.get_ticks_msec()
		_ping_timer += (now - _last_tick) / 1000.0
		_last_tick = now
		if _ping_timer > 20.0:
			_ping_timer = 0.0
			_ws.send_text("ping")
	elif state == WebSocketPeer.STATE_CLOSED:
		# Drain anything that arrived with the close (e.g. the error reason).
		while _ws.get_available_packet_count() > 0:
			var pkt := _ws.get_packet()
			if _ws.was_string_packet():
				_on_control(pkt.get_string_from_utf8())
		if _status != MultiplayerPeer.CONNECTION_DISCONNECTED:
			if last_error == "":
				var reason := _ws.get_close_reason()
				last_error = reason if reason != "" else "Lost connection to the game server."
				room_error.emit(last_error)
			_drop_everyone()


func _on_control(text: String) -> void:
	if text == "pong":
		return
	var msg = JSON.parse_string(text)
	if typeof(msg) != TYPE_DICTIONARY:
		return
	match str(msg.get("t", "")):
		"welcome":
			_unique_id = int(msg["id"])
			room_code = str(msg["code"])
			_status = MultiplayerPeer.CONNECTION_CONNECTED
			for p in msg.get("peers", []):
				_add_peer(int(p))
			if _unique_id == 1:
				room_created.emit(room_code)
			else:
				room_joined.emit(room_code)
		"peer_joined":
			if _refusing and _unique_id == 1:
				_ws.send_text(JSON.stringify({"t": "kick", "id": int(msg["id"])}))
			else:
				_add_peer(int(msg["id"]))
		"peer_left":
			_remove_peer(int(msg["id"]))
		"error":
			last_error = str(msg.get("msg", "Unknown error"))
			room_error.emit(last_error)


func _add_peer(id: int) -> void:
	if id == _unique_id or _peers.has(id):
		return
	_peers[id] = true
	peer_connected.emit(id)


func _remove_peer(id: int) -> void:
	if _peers.erase(id):
		peer_disconnected.emit(id)


func _drop_everyone() -> void:
	var ids := _peers.keys()
	_peers.clear()
	_queue.clear()
	_status = MultiplayerPeer.CONNECTION_DISCONNECTED
	for id in ids:
		peer_disconnected.emit(id)


func _get_available_packet_count() -> int:
	return _queue.size()


func _get_packet_script() -> PackedByteArray:
	if _queue.is_empty():
		return PackedByteArray()
	return _queue.pop_front()["data"]


func _get_packet_peer() -> int:
	return _queue[0]["from"] if not _queue.is_empty() else 0


func _get_packet_channel() -> int:
	return 0


func _get_packet_mode() -> MultiplayerPeer.TransferMode:
	return MultiplayerPeer.TRANSFER_MODE_RELIABLE


func _put_packet_script(buffer: PackedByteArray) -> Error:
	if _status != MultiplayerPeer.CONNECTION_CONNECTED:
		return ERR_UNCONFIGURED
	var out := PackedByteArray()
	out.resize(4)
	out.encode_s32(0, _target)
	out.append_array(buffer)
	return _ws.send(out, WebSocketPeer.WRITE_MODE_BINARY)


func _get_max_packet_size() -> int:
	return 60000


func _set_target_peer(peer: int) -> void:
	_target = peer


func _get_unique_id() -> int:
	return _unique_id


func _is_server() -> bool:
	return _unique_id == 1


func _is_server_relay_supported() -> bool:
	# The Worker already passes packets between any two players.
	return false


func _get_connection_status() -> MultiplayerPeer.ConnectionStatus:
	return _status


func _set_transfer_channel(channel: int) -> void:
	_channel = channel


func _get_transfer_channel() -> int:
	return _channel


func _set_transfer_mode(mode: MultiplayerPeer.TransferMode) -> void:
	_mode = mode


func _get_transfer_mode() -> MultiplayerPeer.TransferMode:
	return _mode


func _set_refuse_new_connections(enable: bool) -> void:
	_refusing = enable


func _is_refusing_new_connections() -> bool:
	return _refusing


func _disconnect_peer(peer: int, _force: bool) -> void:
	if _unique_id == 1 and _peers.has(peer):
		_ws.send_text(JSON.stringify({"t": "kick", "id": peer}))
		_remove_peer(peer)


func _close() -> void:
	if _ws.get_ready_state() == WebSocketPeer.STATE_OPEN or _ws.get_ready_state() == WebSocketPeer.STATE_CONNECTING:
		_ws.close(1000, "Bye")
	_drop_everyone()
	_unique_id = 0
	_ws = WebSocketPeer.new()
