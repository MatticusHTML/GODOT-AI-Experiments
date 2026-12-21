extends Node3D
## Free Fly practice: open flying above the Moon with your squad. Steer anywhere, shoot the target drones
## (they come back after a few seconds), fly through the ring course, and practise rolls and boosts.
## Nothing here can shoot you down.

const SPEED := 42.0
const AREA := 700.0
const FLOOR_Y := -30.0
const FIRE_GAP := 0.12

var cam: Camera3D
var player: Node3D
var player_ship: Node3D
var yaw := 0.0
var pitch := 0.0
var turn := Vector2.ZERO
var speed_mul := 1.0
var boost := 1.0
var shield := 100.0
var hurt_flash := 0.0
var roll_t := 0.0
var roll_dir := 1.0
var fire_cd := 0.0
var gun: Weapons.Gun            # your pilot's own weapon (scripts/weapons.gd); wingmen keep theirs in w.gun
var fire_gap := FIRE_GAP        # from your ship's firepower, the same as in a mission
var hits := 0
var kills := 0
var dead := false
var lasers: Array = []
var enemies: Array = []
var rings: Array = []
var ring_next := 0
var rings_done := 0
var wingmen: Array = []
var comm: CommBox
var hud: Control
var overlay: Control
var center_msg: Label
var center_t := 0.0
var said: Dictionary = {}
var autopilot := false


func _ready() -> void:
	autopilot = OS.get_cmdline_user_args().has("--autopilot")
	_build_world()
	player = Node3D.new()
	add_child(player)
	player_ship = ShipBuilder.build(Game.pilot)
	player.add_child(player_ship)
	player.position = Vector3(0, 10, 60)
	cam = Camera3D.new()
	cam.fov = 72.0
	cam.far = 2000.0
	add_child(cam)
	for i in Game.squad.size():
		var n := ShipBuilder.build(Game.squad[i])
		add_child(n)
		var off: Vector3 = [Vector3(-9, 2, 8), Vector3(9, 2, 8), Vector3(0, 6, 14)][i % 3]
		n.position = player.position + off
		wingmen.append({"id": Game.squad[i], "node": n, "off": off, "hp": 100.0, "gone": false, "chased_by": {},
			"fire_t": randf_range(1.0, 3.0)})
	for i in 14:
		_spawn_target()
	for i in 30:
		_spawn_rock()
	_build_rings()
	_build_ui()
	Audio.play_music("res://assets/music/mission.ogg", -4.0)
	_center("FREE FLY PRACTICE", 2.5)
	comm.say(Game.squad[0], Game.chatter_text(Game.squad[0], "start"), Game.chatter_voice(Game.squad[0], "start"))
	_say_voice(Game.squad[1], 2)


func _build_world() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.0, 0.0, 0.02)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.35, 0.38, 0.5)
	e.ambient_light_energy = 0.6
	e.glow_enabled = true
	e.glow_intensity = 0.6
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.environment = e
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-35, 30, 0)
	sun.light_energy = 1.3
	add_child(sun)
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(AREA * 3, AREA * 3)
	ground.mesh = pm
	var gm := StandardMaterial3D.new()
	var noise := FastNoiseLite.new()
	noise.frequency = 0.02
	var tex := NoiseTexture2D.new()
	tex.noise = noise
	tex.seamless = true
	tex.width = 256
	tex.height = 256
	gm.albedo_texture = tex
	gm.albedo_color = Color(0.55, 0.55, 0.58)
	gm.uv1_triplanar = true
	gm.uv1_world_triplanar = true
	gm.uv1_scale = Vector3.ONE * 0.012
	ground.material_override = gm
	ground.position.y = FLOOR_Y - 8.0
	add_child(ground)
	# stars and Earth
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var q := QuadMesh.new()
	q.size = Vector2(2.4, 2.4)
	mm.mesh = q
	mm.instance_count = 700
	for i in mm.instance_count:
		var dir := Vector3(randf_range(-1, 1), randf_range(0.02, 1), randf_range(-1, 1)).normalized()
		mm.set_instance_transform(i, Transform3D(Basis(), dir * 1600.0))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	var sm := FX.glow_mat(Color(0.9, 0.95, 1.0), 1.5)
	sm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mmi.material_override = sm
	add_child(mmi)
	var earth := MeshInstance3D.new()
	var sp := SphereMesh.new()
	sp.radius = 220.0
	sp.height = 440.0
	earth.mesh = sp
	var em := StandardMaterial3D.new()
	em.albedo_texture = preload("res://scripts/mission.gd")._earth_texture()
	em.emission_enabled = true
	em.emission_texture = em.albedo_texture
	em.emission_energy_multiplier = 0.6
	earth.material_override = em
	earth.position = Vector3(-500, 380, -1500)
	add_child(earth)
	# a few tall towers to fly around
	for i in 16:
		var h := randf_range(30, 80)
		var tower := Node3D.new()
		add_child(tower)
		tower.position = Vector3(randf_range(-AREA, AREA) * 0.8, FLOOR_Y - 8.0, randf_range(-AREA, AREA) * 0.8)
		ShipBuilder.part(tower, ShipBuilder.box(6, h, 6), ShipBuilder.mat(Color(0.4, 0.4, 0.44), 0.0, 0.4, 0.6), Vector3(0, h * 0.5, 0))
		ShipBuilder.part(tower, ShipBuilder.box(6.6, 1.0, 6.6), FX.glow_mat(Color(0.3, 0.9, 1.0), 2.0), Vector3(0, h, 0))


func _rand_spot() -> Vector3:
	return Vector3(randf_range(-AREA, AREA) * 0.7, randf_range(FLOOR_Y + 10, 90), randf_range(-AREA, AREA) * 0.7)


func _spawn_target() -> void:
	var node := ShipBuilder.enemy_drone()
	add_child(node)
	node.position = _rand_spot()
	enemies.append({"kind": "drone", "node": node, "hp": 1, "radius": 2.4, "home": node.position, "t": randf() * 6.0,
		"respawn": 0.0})


func _spawn_rock() -> void:
	var node := ShipBuilder.rock(randf_range(2.0, 5.0))
	add_child(node)
	node.position = _rand_spot()
	enemies.append({"kind": "rock", "node": node, "hp": 3, "radius": 4.0, "spin": Vector3(randf(), randf(), randf()) * 0.4,
		"respawn": 0.0})


func _build_rings() -> void:
	# a loop of rings in a big circle, each one a bit higher or lower
	for i in 12:
		var a := TAU * i / 12.0
		var pos := Vector3(cos(a) * 260.0, 20.0 + sin(a * 3.0) * 18.0, sin(a) * 260.0 - 120.0)
		var node := Node3D.new()
		add_child(node)
		node.position = pos
		node.look_at(pos + Vector3(-sin(a), 0, cos(a)), Vector3.UP)
		var tor := TorusMesh.new()
		tor.inner_radius = 5.0
		tor.outer_radius = 5.8
		tor.rings = 24
		tor.ring_segments = 6
		var mi := ShipBuilder.part(node, tor, FX.glow_mat(Color(0.3, 1.0, 0.6), 2.5), Vector3.ZERO, Vector3(90, 0, 0))
		rings.append({"node": node, "mesh": mi})
	_mark_next_ring()


func _mark_next_ring() -> void:
	for i in rings.size():
		var next := i == ring_next
		rings[i].mesh.material_override = FX.glow_mat(Color(1.0, 0.85, 0.2) if next else Color(0.3, 1.0, 0.6), 3.0 if next else 1.2)


func _physics_process(delta: float) -> void:
	_fly(delta)
	_update_targets(delta)
	_update_lasers(delta)
	_update_rings()
	_update_squad(delta)
	hurt_flash = maxf(0.0, hurt_flash - delta * 2.0)
	shield = minf(100.0, shield + delta * 4.0)
	if center_t > 0.0:
		center_t -= delta
		center_msg.modulate.a = clampf(center_t * 2.0, 0.0, 1.0)
	hud.queue_redraw()


func _fly(delta: float) -> void:
	var input := Vector2(Input.get_axis("fly_left", "fly_right"), Input.get_axis("fly_down", "fly_up"))
	var want_fire := Input.is_action_pressed("fire")
	if autopilot:
		var t := _nearest_target()
		if not t.is_empty():
			var local: Vector3 = player.global_transform.affine_inverse() * t.node.global_position
			input = Vector2(clampf(local.x * 0.05, -1, 1), clampf(local.y * 0.05, -1, 1))
		want_fire = true
	turn = turn.lerp(input, clampf(delta * 5.0, 0, 1))
	yaw -= turn.x * 1.6 * delta
	pitch = clampf(pitch + turn.y * 1.2 * delta, -1.1, 1.1)
	if input.y == 0.0:
		pitch = lerpf(pitch, 0.0, delta * 0.6)
	# outside the practice area: steer back towards the middle
	var flat := Vector2(player.position.x, player.position.z)
	if flat.length() > AREA:
		var back := atan2(-player.position.x, -player.position.z)
		yaw = lerp_angle(yaw, back, delta * 1.5)
		if center_t <= 0.0:
			_center("TURNING BACK TO THE PRACTICE AREA", 1.5)
	player.rotation = Vector3(pitch, yaw, 0)
	speed_mul = lerpf(speed_mul, 1.0, delta * 2.0)
	ShipBuilder.set_thrust(player_ship, speed_mul * 1.1 if speed_mul >= 1.0 else 0.5)
	if Input.is_action_pressed("boost") and boost > 0.05:
		speed_mul = lerpf(speed_mul, 1.8, delta * 4.0)
		boost -= delta * 0.4
	elif Input.is_action_pressed("brake") and boost > 0.05:
		speed_mul = lerpf(speed_mul, 0.4, delta * 4.0)
		boost -= delta * 0.4
	else:
		boost = minf(1.0, boost + delta * 0.25)
	if Input.is_action_just_pressed("boost"):
		Audio.play("boost", -6.0)
	var fwd := -player.global_transform.basis.z
	player.position += fwd * SPEED * speed_mul * delta
	if player.position.y < FLOOR_Y:
		player.position.y = FLOOR_Y
		pitch = maxf(pitch, 0.15)
	player.position.y = minf(player.position.y, 160.0)
	# roll and bank (just the ship model; the flight direction stays the same)
	if roll_t <= 0.0:
		if Input.is_action_just_pressed("roll_left"):
			roll_t = 0.5
			roll_dir = 1.0
			Audio.play("roll", -6.0)
		elif Input.is_action_just_pressed("roll_right"):
			roll_t = 0.5
			roll_dir = -1.0
			Audio.play("roll", -6.0)
	var bank := -turn.x * 0.7
	if roll_t > 0.0:
		roll_t -= delta
		bank += roll_dir * TAU * (1.0 - roll_t / 0.5)
	player_ship.rotation = Vector3(0, 0, bank)
	# chase camera
	var want := player.global_position + player.global_transform.basis * Vector3(0, 3.5, 14.0)
	cam.global_position = cam.global_position.lerp(want, clampf(delta * 6.0, 0, 1))
	cam.look_at(player.global_position + fwd * 20.0, Vector3.UP)
	# fire
	# your pilot's own weapon (the same gun as in a mission)
	if gun == null:
		gun = Weapons.Gun.new(Game.pilot, player_ship)
		fire_gap = 0.15 - 0.012 * float(Game.stats(Game.pilot).firepower)
	for s in gun.step(delta, want_fire, fire_gap):
		lasers.append(gun.launch(self, s, fwd, fwd * SPEED * speed_mul, "player"))
	if not gun.sfx.is_empty():
		Audio.play(gun.sfx[0], gun.sfx[1], gun.sfx[2])


func _aim_dir() -> Vector3:
	return -player.global_transform.basis.z


func _update_lasers(delta: float) -> void:
	for i in range(lasers.size() - 1, -1, -1):
		var l: Dictionary = lasers[i]
		Weapons.move(l, delta, enemies)     # weave, spin, grow, steer
		l.life -= delta
		var gone: bool = l.life <= 0.0
		for e in enemies:
			if e.hp > 0 and Weapons.touches(l, e):
				_hit(e, l.owner, l.damage)
				# the hit effect, plus splash and chain damage; those extra hits do not count as yours
				var extra := Weapons.impact(self, l, e, enemies, func(o: Dictionary, amount: int, by: String): _hit(o, by, amount))
				if l.owner == "player":
					hits -= extra
				gone = gone or l.pierce < 0     # piercing shots keep going
				break
		if gone:
			l.node.queue_free()
			lasers.remove_at(i)


func _hit(e: Dictionary, by: String, amount := 1) -> void:
	e.hp -= amount
	if by == "player":
		hits += 1
	Audio.play("hit", -12.0)
	if e.hp > 0:
		return
	FX.explode(self, e.node.global_position, 1.4 if e.kind == "rock" else 1.0, Color(0.8, 0.7, 0.6) if e.kind == "rock" else Color(1.0, 0.55, 0.15))
	Audio.play("boom", -4.0)
	e.node.visible = false
	e.respawn = 4.0
	if by == "player" and e.kind == "drone":
		kills += 1
		if kills == 10:
			comm.say(Game.squad[1], Game.chatter_text(Game.squad[1], "nice"), Game.chatter_voice(Game.squad[1], "nice"), 0.6, 1)
		elif kills % 5 == 0:
			_center("%d TARGETS" % kills, 1.2)


func _say_voice(id: String, n: int) -> void:
	var key := "%s%d" % [id, n]
	if said.has(key):
		return
	said[key] = true
	comm.say(id, Game.clean_line(Game.character(id).lines[n - 1]), Game.voice_path(id, n))


func _update_targets(delta: float) -> void:
	var pp := player.global_position
	for e in enemies:
		if e.hp <= 0:
			e.respawn -= delta
			if e.respawn <= 0.0:
				e.hp = 1 if e.kind == "drone" else 3
				e.node.position = _rand_spot()
				if e.kind == "drone":
					e.home = e.node.position
				e.node.visible = true
			continue
		if e.kind == "drone":
			e.t += delta
			e.node.position = e.home + Vector3(sin(e.t * 0.5) * 12.0, sin(e.t * 1.1) * 4.0, cos(e.t * 0.5) * 12.0)
			e.node.rotation.y = e.t * 0.5
		else:
			e.node.rotation += e.spin * delta
			if e.node.global_position.distance_to(pp) < e.radius + 1.5 and roll_t <= 0.0:
				# bumping a rock: a little shake, no real harm in practice
				hurt_flash = 1.0
				shield = maxf(10.0, shield - 10.0)
				Audio.play("hurt", -6.0)
				e.hp = 0
				e.respawn = 4.0
				e.node.visible = false
				FX.explode(self, e.node.global_position, 1.2, Color(0.8, 0.7, 0.6))


func _update_rings() -> void:
	if rings.is_empty():
		return
	var r: Dictionary = rings[ring_next]
	var n: Node3D = r.node
	var local: Vector3 = n.global_transform.affine_inverse() * player.global_position
	if absf(local.z) < 2.5 and Vector2(local.x, local.y).length() < 5.5:
		rings_done += 1
		Audio.play("ring", -4.0)
		ring_next = (ring_next + 1) % rings.size()
		_mark_next_ring()
		_center("RING %d" % rings_done, 1.0)
		if rings_done == 3 or rings_done == rings.size():
			var id: String = Game.squad[2 if rings_done == 3 else 0]
			comm.say(id, Game.chatter_text(id, "nice"), Game.chatter_voice(id, "nice"), 0.6, 1)


func _update_squad(delta: float) -> void:
	for w in wingmen:
		var want: Vector3 = player.global_position + player.global_transform.basis * w.off
		var n: Node3D = w.node
		n.global_position = n.global_position.lerp(want, clampf(delta * 2.0, 0, 1))
		n.rotation = n.rotation.lerp(Vector3(pitch, yaw, -turn.x * 0.5), clampf(delta * 3.0, 0, 1))
		ShipBuilder.set_thrust(n, speed_mul * 1.1 if speed_mul >= 1.0 else 0.5)
		# wingmen shoot nearby targets with their own weapons (a smaller volley than yours)
		if not w.has("gun"):
			w.gun = Weapons.Gun.new(w.id, n, true)
		var wgun: Weapons.Gun = w.gun
		var t := _nearest_target(n.global_position)
		var has_target: bool = not t.is_empty() and t.node.global_position.distance_to(n.global_position) < 140.0
		if has_target:
			wgun.aim = (t.node.global_position - n.global_position).normalized()
		for s in wgun.step(delta, has_target, randf_range(1.5, 3.0) * 0.5):
			lasers.append(wgun.launch(self, s, wgun.aim, -player.global_transform.basis.z * SPEED * speed_mul, w.id))
		if not wgun.sfx.is_empty():
			Audio.play(wgun.sfx[0], wgun.sfx[1] - 9.0, wgun.sfx[2])


func _nearest_target(from: Variant = null) -> Dictionary:
	var origin: Vector3 = player.global_position if from == null else from
	var fwd := -player.global_transform.basis.z
	var best: Dictionary = {}
	var best_d := INF
	for e in enemies:
		if e.hp <= 0 or e.kind != "drone":
			continue
		var to: Vector3 = e.node.global_position - origin
		var d := to.length()
		if from == null and to.normalized().dot(fwd) < 0.2:
			d += 400.0   # prefer things in front of you
		if d < best_d:
			best_d = d
			best = e
	return best


# --------------------------------------------------------------- UI

func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	hud = preload("res://scripts/hud.gd").new()
	hud.mission = self
	layer.add_child(UI.full(hud))
	comm = CommBox.new()
	layer.add_child(comm)
	center_msg = UI.label("", 36, Color.WHITE, true, 10, Color(0, 0, 0, 0.8))
	center_msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	center_msg.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	center_msg.offset_left = -600
	center_msg.offset_right = 600
	center_msg.offset_top = -170
	center_msg.offset_bottom = -110
	layer.add_child(center_msg)
	var help := UI.label("Esc: pause / quit", 13, Color(1, 1, 1, 0.5))
	help.position = Vector2(24, 80)
	layer.add_child(help)
	add_child(UI.PauseCatcher.new(_toggle_pause))
	overlay = Control.new()
	overlay.process_mode = Node.PROCESS_MODE_ALWAYS
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(UI.full(overlay))


func _center(text: String, secs: float) -> void:
	center_msg.text = text
	center_t = secs


func _toggle_pause() -> void:
	if true:
		if get_tree().paused:
			_resume()
		else:
			_pause()


func _resume() -> void:
	for c in overlay.get_children():
		c.queue_free()
	get_tree().paused = false


func _pause() -> void:
	get_tree().paused = true
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0.05, 0.7)
	overlay.add_child(UI.full(dim))
	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 10)
	overlay.add_child(UI.full(col))
	var t := UI.label("PAUSED", 52, Color.WHITE, true, 10, Color.BLACK)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(t)
	var stats := UI.label("Targets: %d     Rings: %d" % [kills, rings_done], 20, Color(0.85, 0.9, 1.0))
	stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(stats)
	var first: Button = null
	for it in [["Keep flying", _resume], ["Mission select", func(): Game.go("briefing")], ["Main menu", func(): Game.go("main_menu")]]:
		var b := UI.button(it[0], 24, UI.box(Color(1, 1, 1, 0.06), Color(1, 1, 1, 0.2), 1, 6, 18),
			UI.box(Color(0.3, 0.9, 1.0, 0.3), Color(0.4, 0.95, 1.0), 2, 6, 18), Color(0.85, 0.9, 1.0), Color.WHITE, true)
		b.custom_minimum_size = Vector2(340, 48)
		b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		b.pressed.connect(it[1])
		col.add_child(b)
		if first == null:
			first = b
	first.grab_focus.call_deferred()
