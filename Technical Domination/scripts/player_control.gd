class_name PlayerControl
extends Node3D
## Your hands: camera, picking operators, giving orders, and the speed of time.
## Works while the game is paused, that is the whole point.

signal selection_changed
signal speed_changed

enum Speed { PAUSE, SLOW, LIVE }

const SLOW_SCALE := 0.2

var battle: Battle
var camera: Camera3D
var selected: Array[Operator] = []
var speed := Speed.PAUSE
var pending := ""                 ## the action you are aiming: "charge", "flash", ...
var hover_wall: WallSection       ## the wall under the mouse while aiming
var mouse_ground := Vector3.ZERO
var mouse_screen := Vector2.ZERO
var drag_from := Vector3.INF      ## right mouse held: turn direction
var box_from := Vector2.INF       ## left mouse held: selection box
var auto_slow := true
var enabled := true

var focus := Vector3(12, 0, 9.3)  ## the point the camera looks at
var zoom := 39.0
var _zoom_now := 39.0
var _focus_now := Vector3(12, 0, 9.3)
var _shake := 0.0
var _back_to_live := 0.0


func setup(p_battle: Battle) -> void:
	battle = p_battle
	process_mode = Node.PROCESS_MODE_ALWAYS
	camera = Camera3D.new()
	camera.fov = 36.0
	camera.near = 1.0
	camera.far = 120.0
	add_child(camera)
	camera.make_current()
	_place_camera()
	battle.contact.connect(_on_contact)


func _process(delta: float) -> void:
	var real := delta / Engine.time_scale      # the camera ignores slow motion
	if enabled:
		var push := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
		for k: Array in [[KEY_A, Vector2.LEFT], [KEY_D, Vector2.RIGHT], [KEY_W, Vector2.UP], [KEY_S, Vector2.DOWN]]:
			if Input.is_physical_key_pressed(k[0]):
				push += k[1]
		focus += Vector3(push.x, 0, push.y) * real * zoom * 0.6
		focus = focus.clamp(Vector3(-4, 0, -4), Vector3(28, 0, 23))
	_focus_now = _focus_now.lerp(focus, 1.0 - exp(-real * 7.0))
	_zoom_now = lerpf(_zoom_now, zoom, 1.0 - exp(-real * 7.0))
	_shake = maxf(_shake, battle.shake_left)
	battle.shake_left = 0.0
	_shake = maxf(0.0, _shake - real * 1.3)
	_place_camera()
	if _back_to_live > 0.0 and speed == Speed.SLOW:
		_back_to_live -= real
		if _back_to_live <= 0.0:
			set_speed(Speed.LIVE)
	for i in range(selected.size() - 1, -1, -1):
		if not selected[i].alive:
			selected.remove_at(i)
			selection_changed.emit()


func _place_camera() -> void:
	var jolt := Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * _shake * 0.35
	camera.position = _focus_now + Vector3(0, 0.875, 0.485) * _zoom_now + jolt
	camera.rotation = Vector3(-1.065, 0, 0)


# ------------------------------------------------------------------ speed of time

func set_speed(s: Speed) -> void:
	if battle.phase == "over":
		return
	if s != Speed.PAUSE and battle.phase == "plan":
		battle.start_action()
	if s != speed:
		if s == Speed.SLOW or (s == Speed.PAUSE and speed == Speed.LIVE):
			battle.sfx.play("slow", -10.0)
		elif speed != Speed.LIVE:
			battle.sfx.play("fast", -14.0)
	speed = s
	_back_to_live = 0.0
	Engine.time_scale = SLOW_SCALE if s == Speed.SLOW else 1.0
	get_tree().paused = s == Speed.PAUSE
	speed_changed.emit()


func _on_contact(who: Operator) -> void:
	battle.say("CONTACT! %s sees somebody" % who.data["name"], Color("ffd84a"))
	if auto_slow and speed == Speed.LIVE:
		set_speed(Speed.SLOW)
		_back_to_live = 2.2


# -------------------------------------------------------------------- mouse and keys

func _unhandled_input(event: InputEvent) -> void:
	if not enabled or battle.phase == "over":
		return
	if event is InputEventMouseMotion:
		mouse_screen = event.position
		mouse_ground = _ground_at(event.position)
		_update_hover()
		if event.button_mask & MOUSE_BUTTON_MASK_MIDDLE:
			focus -= Vector3(event.relative.x, 0, event.relative.y) * zoom * 0.0011
	elif event is InputEventMouseButton:
		mouse_screen = event.position
		mouse_ground = _ground_at(event.position)
		_update_hover()
		_mouse_button(event)
	elif event is InputEventKey and event.pressed and not event.echo:
		_key(event)


func _mouse_button(e: InputEventMouseButton) -> void:
	match e.button_index:
		MOUSE_BUTTON_WHEEL_UP:
			zoom = maxf(14.0, zoom - 2.5)
		MOUSE_BUTTON_WHEEL_DOWN:
			zoom = minf(44.0, zoom + 2.5)
		MOUSE_BUTTON_LEFT:
			if e.pressed:
				if pending != "":
					_confirm_action(e.shift_pressed)
				else:
					box_from = e.position
			elif box_from != Vector2.INF:
				if box_from.distance_to(e.position) > 12.0:
					_select_box(Rect2(box_from, Vector2.ZERO).expand(e.position))
				else:
					_select_at(e.position, e.shift_pressed)
				box_from = Vector2.INF
		MOUSE_BUTTON_RIGHT:
			if e.pressed:
				if pending != "":
					pending = ""
					return
				drag_from = mouse_ground
				if e.double_click:
					_walk_order(mouse_ground, Vector3.INF, e.shift_pressed, true)
					drag_from = Vector3.INF
			elif drag_from != Vector3.INF:
				var look_there := mouse_ground if drag_from.distance_to(mouse_ground) > 0.9 else Vector3.INF
				if look_there != Vector3.INF:
					look_there = drag_from + (mouse_ground - drag_from).normalized() * 6.0
				_walk_order(drag_from, look_there, e.shift_pressed, false)
				drag_from = Vector3.INF


func _key(e: InputEventKey) -> void:
	var k := e.physical_keycode if e.physical_keycode != 0 else e.keycode
	match k:
		KEY_SPACE:
			set_speed(Speed.LIVE if speed == Speed.PAUSE else Speed.PAUSE)
		KEY_TAB:
			set_speed(Speed.LIVE if speed == Speed.SLOW else Speed.SLOW)
		KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6:
			select_slot(k - KEY_1, e.shift_pressed)
		KEY_0:
			selected = battle.alive(0)
			selection_changed.emit()
		KEY_G:
			go()
		KEY_H:
			hold_for_go()
		KEY_X:
			for u in selected:
				u.clear_orders()
		KEY_C:
			auto_slow = not auto_slow
			battle.say("Slow down on contact: %s" % ("on" if auto_slow else "off"))
		KEY_Q:
			start_action(gadget_of(first()))
		KEY_E:
			start_action("charge" if battle.player_side == "attack" else "reinforce")
		KEY_F:
			if battle.player_side == "defend":
				start_action("board")
		KEY_ESCAPE:
			pending = ""


func _ground_at(screen: Vector2, height := 0.0) -> Vector3:
	var from := camera.project_ray_origin(screen)
	var dir := camera.project_ray_normal(screen)
	return from + dir * ((height - from.y) / dir.y)


func _update_hover() -> void:
	hover_wall = null
	if pending in ["charge", "thermite", "reinforce", "board"]:
		var p := _ground_at(mouse_screen, 0.8)
		var s := battle.house.section_near(p, 1.2)
		if s and can_use(pending, s):
			hover_wall = s


# ----------------------------------------------------------------------- selecting

func first() -> Operator:
	return selected[0] if not selected.is_empty() else null


func select_slot(slot: int, add := false) -> void:
	for u in battle.units:
		if u.team == 0 and u.slot == slot and u.alive:
			_select([u] as Array[Operator], add)


func _select(list: Array[Operator], add: bool) -> void:
	if not add:
		selected.clear()
	for u in list:
		if not selected.has(u):
			selected.append(u)
	pending = ""
	battle.sfx.play("click", -10.0)
	selection_changed.emit()


func _select_at(screen: Vector2, add: bool) -> void:
	var best: Operator = null
	var best_d := 34.0
	for u in battle.units:
		if u.team == 0 and u.alive:
			var d := camera.unproject_position(u.position + Vector3(0, 0.8, 0)).distance_to(screen)
			if d < best_d:
				best_d = d
				best = u
	if best:
		_select([best] as Array[Operator], add)


func _select_box(r: Rect2) -> void:
	var list: Array[Operator] = []
	for u in battle.units:
		if u.team == 0 and u.alive and not u.is_drone() and r.has_point(camera.unproject_position(u.position + Vector3(0, 0.8, 0))):
			list.append(u)
	if not list.is_empty():
		_select(list, false)


# -------------------------------------------------------------------------- orders

## Orders are added behind the others when you hold Shift, or when the plan has a "wait for GO" in it.
func _queue(u: Operator, shift: bool) -> bool:
	return shift or u.orders.any(func(o: Dictionary) -> bool: return o["type"] == "hold_go")


func _walk_order(p: Vector3, look_there: Vector3, shift: bool, run: bool) -> void:
	var i := 0
	for u in selected:
		if not u.is_drone() and selected.size() == 1 and u.side == "attack" and p.distance_to(HouseMap.SERVER_AT) < 0.8:
			u.order({"type": "hack"}, _queue(u, shift))
			continue
		# several people: spread out a bit
		var at := p
		if selected.size() > 1:
			var ring := TAU * i / selected.size()
			at += Vector3(cos(ring), 0, sin(ring)) * (0.55 + 0.18 * selected.size())
		u.go_to(at, run, look_there, _queue(u, shift))
		i += 1
	if not selected.is_empty():
		battle.sfx.play("click", -14.0)


func hold_for_go() -> void:
	for u in selected:
		if not (u.busy() and u.orders.back()["type"] == "hold_go"):
			u.order({"type": "hold_go"}, true)


func go() -> void:
	if battle.phase == "prep":
		battle.start_action()          # ready before the minute is over
		return
	if battle.phase != "action":
		return
	if speed == Speed.PAUSE:
		set_speed(Speed.LIVE)
	battle.go(0)


## Which special item does this operator carry?
func gadget_of(u: Operator) -> String:
	if u:
		for g: String in ["thermite", "flash", "heal", "mine"]:
			if u.gear.has(g):
				return g
	return ""


func start_action(action: String) -> void:
	var u := first()
	if u == null or action == "":
		return
	if action != "board" and u.gear.get(action, 0) <= 0:
		battle.say("%s has none left" % u.data["name"])
		return
	pending = action
	_update_hover()


func can_use(action: String, s: WallSection) -> bool:
	match action:
		"charge", "thermite":
			return s.shown_state in [WallSection.State.SOFT, WallSection.State.STEEL, WallSection.State.BOARDED]
		"reinforce":
			return s.state == WallSection.State.SOFT
		"board":
			return s.state == WallSection.State.OPEN
	return false


func _confirm_action(shift: bool) -> void:
	var u := first()
	if u == null:
		pending = ""
		return
	match pending:
		"charge", "thermite", "reinforce", "board":
			if hover_wall == null:
				return
			var o := {"type": pending, "section": hover_wall}
			if pending in ["reinforce", "board"]:
				# builders stay inside
				o["side"] = -1.0 if hover_wall.room_b == "" else (1.0 if hover_wall.room_a == "" else hover_wall.side_of(u.position))
			else:
				o["side"] = u._best_side(hover_wall)
			u.order(o, _queue(u, shift))
		"flash", "mine":
			u.order({"type": pending, "at": battle.house.free_spot(mouse_ground)}, _queue(u, shift))
		"heal":
			for f in battle.alive(0):
				if f != u and f.position.distance_to(mouse_ground) < 1.4:
					u.order({"type": "heal", "who": f}, _queue(u, shift))
					break
	battle.sfx.play("click", -8.0)
	pending = ""
