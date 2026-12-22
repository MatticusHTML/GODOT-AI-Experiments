class_name Game
extends Node3D
## The match itself: builds the map, brings in the marbles and the babies (a new one every minute, three at most), and
## handles smashing, dust, warning marks, score and game over.

const BABY_EVERY := 60.0
const BABIES := ["giggles", "peekaboo", "lullaby"]
const MAX_DEBRIS := 230

var save_path := "user://marble_hunter.cfg"   # the tests change this so they never touch your best time

var player: Marble
var npcs: Array[Marble] = []
var babies: Array[Baby] = []
var order: Array = []                    # which baby comes first, second, third (shuffled every match)
var cam: CameraRig
var hud: Hud
var town: Town
var arena := 104.0
var threats: Array[Dictionary] = []      # what the computer marbles have to get away from

var elapsed := 0.0
var player_dead := false
var over := false
var best := 0.0
var broken := 0
var intro_t := 3.0                       # the opening shot of the first baby

var _debris: Array = []
var _strikes := {}
var _waves: Array[Dictionary] = []
var _blocks: Array[Dictionary] = []
var _break_cd := 0.0
var _dust_cd := 0.0
var _wood_cd := 0.0
var _glass_cd := 0.0
var _next_id := 0
var _toast_next := 30.0
var _rng := RandomNumberGenerator.new()
var _alarms := 0


func _ready() -> void:
	_rng.randomize()
	_load_best()
	if Options.beta:
		arena = 51.0
		_beta_environment()
		WorldBuilder.build(self)
	else:
		Town.environment(self)
		town = Town.new()
		town.build(self)
	if Options.rivals.size() != 3:
		Options.pick_rivals()
	_spawn_marbles()
	order = BABIES.duplicate()
	order.shuffle()

	cam = CameraRig.new()
	cam.game = self
	cam.target = player
	add_child(cam)
	hud = Hud.new()
	hud.game = self
	hud.retry_pressed.connect(retry)
	hud.menu_pressed.connect(to_menu)
	hud.resume_pressed.connect(toggle_pause)
	hud.escape_pressed.connect(_on_escape)
	add_child(hud)

	var b := spawn_baby(Vector3(-9.0, 0, -48.0) if town != null else Vector3(0.0, 0.0, -46.0))
	b.first = true
	b.set_state(Baby.State.INTRO)
	player.controls = false
	cam.opening(b)
	Sound.music(false, 1.0)
	Sound.loop("ambience")
	Sound.loop("heartbeat", -30.0)
	Sound.loop("roll", -30.0)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _exit_tree() -> void:
	Sound.stop_all_loops()


func ground_at(x: float, z: float) -> float:
	return town.ground(x, z) if town != null else 0.0


# -------------------------------------------------------------------------
# Setup
# -------------------------------------------------------------------------

## The Beta Map keeps the night of the first version.
func _beta_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.01, 0.015, 0.05)
	sm.sky_horizon_color = Color(0.08, 0.05, 0.12)
	sm.ground_bottom_color = Color(0.01, 0.01, 0.02)
	sm.ground_horizon_color = Color(0.06, 0.04, 0.1)
	sky.sky_material = sm
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.2, 0.22, 0.38)
	env.ambient_light_energy = 0.45
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true
	env.fog_light_color = Color(0.05, 0.05, 0.1)
	env.fog_density = 0.018
	env.glow_enabled = true
	env.glow_intensity = 0.8
	env.glow_bloom = 0.08
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var moon := DirectionalLight3D.new()
	moon.rotation_degrees = Vector3(-48.0, -38.0, 0.0)
	moon.light_color = Color(0.5, 0.58, 0.95)
	moon.light_energy = 0.85
	moon.shadow_enabled = true
	moon.directional_shadow_max_distance = 90.0
	moon.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	add_child(moon)


func _spawn_marbles() -> void:
	var spots := [Vector3(1.0, 0, 13.0), Vector3(17.0, 0, 1.5), Vector3(-18.0, 0, 4.0), Vector3(2.5, 0, 32.0)] if town != null else [Vector3(-3.0, 0, 24.0), Vector3(20.0, 0, 2.0), Vector3(-18.0, 0, -2.0), Vector3(3.0, 0, 6.0)]
	var kinds := [Options.marble] + Options.rivals
	for i in 4:
		var m := Marble.new()
		m.setup(self, kinds[i], i == 0)
		var p: Vector3 = spots[i]
		p.y = ground_at(p.x, p.z) + 0.7
		m.position = p
		add_child(m)
		if i == 0:
			player = m
		else:
			npcs.append(m)


func spawn_baby(pos: Vector3) -> Baby:
	var b := Baby.new()
	b.game = self
	b.who = order[babies.size() % 3]
	b.position = Vector3(pos.x, ground_at(pos.x, pos.z), pos.z)
	var to := player.position - pos
	b.rotation.y = atan2(-to.x, -to.z)
	b.seized.connect(_on_seized)
	b.crushed.connect(_on_crushed.bind(b))
	add_child(b)
	babies.append(b)
	return b


func alive_marbles() -> Array[Marble]:
	var out: Array[Marble] = []
	if is_instance_valid(player) and player.alive:
		out.append(player)
	for m in npcs:
		if is_instance_valid(m) and m.alive:
			out.append(m)
	return out


# -------------------------------------------------------------------------
# Loop and input
# -------------------------------------------------------------------------

func _process(delta: float) -> void:
	_break_cd = maxf(_break_cd - delta, 0.0)
	_dust_cd = maxf(_dust_cd - delta, 0.0)
	_wood_cd = maxf(_wood_cd - delta, 0.0)
	_glass_cd = maxf(_glass_cd - delta, 0.0)
	if intro_t > 0.0:
		intro_t -= delta
		if intro_t <= 0.0:
			cam.follow(player)
			player.controls = true
			hud.banner("RUN!", 2.0)
	if not player_dead and not over:
		elapsed += delta
		if elapsed >= _toast_next and int(_toast_next) % 60 != 0:
			hud.toast("%d seconds. Keep rolling." % int(_toast_next))
		if elapsed >= _toast_next:
			_toast_next += 30.0
	if babies.size() < 3 and elapsed >= BABY_EVERY * babies.size():
		_new_baby()
	player.cam_yaw = cam.yaw
	var danger := 0.0
	if not player_dead:
		for b in babies:
			danger = maxf(danger, clampf(1.0 - (player.global_position.distance_to(b.global_position) - 8.0) / 30.0, 0.0, 1.0))
	hud.set_danger(danger)
	Sound.set_loop("heartbeat", lerpf(-34.0, 0.0, danger), lerpf(0.9, 1.4, danger))
	var sp := Vector2(player.linear_velocity.x, player.linear_velocity.z).length() / 12.0
	Sound.set_loop("roll", -60.0 if player_dead or not player.on_ground else lerpf(-34.0, 0.0, clampf(sp, 0.0, 1.0)), 0.7 + clampf(sp, 0.0, 1.6) * 0.7)


## Minute one and minute two: another baby climbs over the wall, as far from the player as possible.
func _new_baby() -> void:
	var gates := [Vector3(-16, 0, -arena), Vector3(-6, 0, arena), Vector3(-arena, 0, 12), Vector3(arena, 0, -10)] if town != null else [Vector3(0, 0, -arena), Vector3(0, 0, arena), Vector3(-arena, 0, 0), Vector3(arena, 0, 0)]
	gates.sort_custom(func(a, c): return a.distance_to(player.global_position) > c.distance_to(player.global_position))
	var spot: Vector3 = gates[0]
	for g in gates.slice(0, 2):
		if babies.all(func(q): return q.global_position.distance_to(g) > 25.0):
			spot = g
			break
	var b := spawn_baby(spot)
	b.set_state(Baby.State.INTRO)
	smash(spot, 6.0, 12.0, true)
	hud.banner("BABY NUMBER %s!" % ["ONE", "TWO", "THREE"][babies.size() - 1], 2.6)
	hud.toast("Another one woke up." if babies.size() == 2 else "All three are awake now.")
	cam.add_shake(0.35)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		cam.look((event as InputEventMouseMotion).relative)
	elif intro_t > 0.4 and intro_t < 2.4 and event is InputEventKey and event.pressed and event.physical_keycode in [KEY_SPACE, KEY_ENTER]:
		intro_t = 0.05


func _physics_process(delta: float) -> void:
	var yaw_input := 0.0
	if Input.is_physical_key_pressed(KEY_LEFT):
		yaw_input += 1.0
	if Input.is_physical_key_pressed(KEY_RIGHT):
		yaw_input -= 1.0
	var jx := Input.get_joy_axis(0, JOY_AXIS_RIGHT_X)
	yaw_input -= jx if absf(jx) > 0.25 else 0.0
	cam.yaw += yaw_input * 2.0 * delta
	if Input.is_physical_key_pressed(KEY_UP):
		cam.tilt(-1.2 * delta)
	if Input.is_physical_key_pressed(KEY_DOWN):
		cam.tilt(1.2 * delta)
	for i in range(threats.size() - 1, -1, -1):
		if elapsed > threats[i]["at"] + threats[i]["dur"]:
			threats.remove_at(i)
	_run_waves(delta)
	_run_blocks(delta)
	# nobody falls out of the world
	for m in alive_marbles():
		var y := ground_at(m.global_position.x, m.global_position.z)
		if m.global_position.y < y - 1.5:
			m.global_position.y = y + 1.0
			m.linear_velocity.y = 0.0


func _on_escape() -> void:
	if not over:
		toggle_pause()


func toggle_pause() -> void:
	var on := not get_tree().paused
	get_tree().paused = on
	hud.show_pause(on)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if on else Input.MOUSE_MODE_CAPTURED


func retry() -> void:
	get_tree().paused = false
	get_tree().reload_current_scene()


func to_menu() -> void:
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().change_scene_to_file("res://scenes/main_menu.tscn")


# -------------------------------------------------------------------------
# What the babies do to the marbles
# -------------------------------------------------------------------------

## Two babies never go for the kill on the same marble in the same moment, so there is always a way out.
func may_strike(b: Baby, m: Marble) -> bool:
	if m == null or not m.alive:
		return false
	var s: Dictionary = _strikes.get(m, {})
	if not s.is_empty() and s["by"] != b and elapsed - s["at"] < 1.5:
		return false
	_strikes[m] = {"by": b, "at": elapsed}
	return true


func add_threat(type: String, pos: Vector3, r: float, dur: float, dir := Vector3.FORWARD, length := 0.0) -> Dictionary:
	_next_id += 1
	var t := {"id": _next_id, "type": type, "pos": pos, "r": r, "at": elapsed, "dur": dur, "dir": dir, "len": length}
	threats.append(t)
	return t


func hurt(m: Marble, push: Vector3) -> void:
	if m.daze(push) and m.is_player:
		cam.add_shake(0.5)
		hud.flash()


## A red mark painted on the ground that says where something is about to land.
func mark(tex: String, pos: Vector3, size: Vector2, yaw: float, seconds: float, follow: Node3D = null, lane := false) -> void:
	var d := Decal.new()
	d.texture_albedo = load("res://assets/ui/%s.webp" % tex)
	d.texture_emission = load("res://assets/ui/%s_glow.webp" % tex)
	d.emission_energy = 0.0
	d.modulate = Color(1.0, 0.10, 0.05, 0.0)
	d.size = Vector3(size.x, 14.0, size.y)
	d.cull_mask = 1
	d.upper_fade = 0.02
	d.lower_fade = 0.02
	d.normal_fade = 0.35
	var off := Vector3(0, 0, -size.y * 0.5) if lane else Vector3.ZERO
	var b := Basis(Vector3.UP, yaw)
	d.transform = Transform3D(b, pos + b * off)
	add_child(d)
	if follow != null:
		var rel := follow.global_transform.affine_inverse() * d.global_transform
		var upd := func(_v: float):
			if is_instance_valid(follow) and is_instance_valid(d):
				d.global_transform = follow.global_transform * rel
		create_tween().tween_method(upd, 0.0, 1.0, seconds * 0.7)
	var tw := d.create_tween()
	tw.tween_property(d, "modulate:a", 0.85, 0.08)
	tw.parallel().tween_property(d, "emission_energy", 1.3, 0.08)
	tw.tween_interval(maxf(seconds - 0.08, 0.05))
	tw.tween_property(d, "modulate:a", 0.0, 0.22)
	tw.parallel().tween_property(d, "emission_energy", 0.0, 0.22)
	tw.tween_callback(d.queue_free)


func wave(pos: Vector3, reach: float, speed: float) -> void:
	var mi := MeshInstance3D.new()
	var im := ImmediateMesh.new()
	mi.mesh = im
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/wave.gdshader")
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(-20, -10, -20), Vector3(40, 24, 40))
	mi.position = pos
	add_child(mi)
	_waves.append({"pos": pos, "r": 1.0, "reach": reach, "speed": speed, "mi": mi, "im": im, "mat": m, "hit": {}, "threat": add_threat("jump", pos, 1.0, reach / speed + 0.1)})


func _run_waves(delta: float) -> void:
	for i in range(_waves.size() - 1, -1, -1):
		var w := _waves[i]
		w["r"] += w["speed"] * delta
		w["threat"]["r"] = w["r"]
		var r: float = w["r"]
		var pos: Vector3 = w["pos"]
		if r > w["reach"]:
			w["mi"].queue_free()
			_waves.remove_at(i)
			continue
		w["mat"].set_shader_parameter("fade", clampf((w["reach"] - r) / 5.0, 0.0, 1.0))
		var im: ImmediateMesh = w["im"]
		im.clear_surfaces()
		im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		for k in 49:
			var a := k / 48.0 * TAU
			var p := Vector3(cos(a) * r, 0, sin(a) * r)
			p.y = ground_at(pos.x + p.x, pos.z + p.z) - pos.y - 0.1
			im.surface_set_uv(Vector2(k / 48.0, 0))
			im.surface_add_vertex(p)
			im.surface_set_uv(Vector2(k / 48.0, 1))
			im.surface_add_vertex(p + Vector3(cos(a) * 0.35, 1.25, sin(a) * 0.35))
		im.surface_end()
		for m in alive_marbles():
			if w["hit"].has(m):
				continue
			var o := m.global_position - pos
			var up := m.global_position.y - ground_at(m.global_position.x, m.global_position.z)
			o.y = 0.0
			if absf(o.length() - r) < 0.75 and up < 1.25:
				w["hit"][m] = true
				hurt(m, o.normalized() * 9.0 + Vector3.UP * 8.5)
		if town != null and int(r * 2.0) != int((r - w["speed"] * delta) * 2.0):
			for t in town.things:
				if t.small and t.broken < t.total and absf(Vector2(t.global_position.x - pos.x, t.global_position.z - pos.z).length() - r) < 0.7:
					broken += t.hit(t.global_position, 1.0, 6.0, true)


func toy_block() -> Node3D:
	var mi := MeshInstance3D.new()
	mi.mesh = TownModel.get_model("toyblock").whole
	mi.layers = 2
	add_child(mi)
	return mi


## The block flies in an arc onto the mark, bounces, and breaks what it hits.
func throw_block(node: Node3D, to: Vector3, seconds: float) -> void:
	mark("mark_ring", to, Vector2.ONE * 5.2, 0.0, seconds)
	add_threat("spot", to, 2.4, seconds)
	var rb := RigidBody3D.new()
	rb.mass = 30.0
	rb.collision_layer = WorldBuilder.L_SHARD
	rb.collision_mask = WorldBuilder.L_WORLD | WorldBuilder.L_CHUNK
	rb.physics_material_override = PhysicsMaterial.new()
	rb.physics_material_override.bounce = 0.4
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3.ONE * 2.2
	cs.shape = bs
	rb.add_child(cs)
	rb.transform = Transform3D(node.global_basis.orthonormalized(), node.global_position)
	add_child(rb)
	node.reparent(rb)
	node.transform = Transform3D(Basis().scaled(Vector3.ONE * 1.15), Vector3.ZERO)
	var g: float = ProjectSettings.get_setting("physics/3d/default_gravity")
	rb.gravity_scale = 2.4
	rb.linear_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	rb.linear_damp = 0.0
	var o := to + Vector3.UP * 1.2 - rb.position
	rb.linear_velocity = Vector3(o.x / seconds, o.y / seconds + 0.5 * g * 2.4 * seconds, o.z / seconds)
	rb.angular_velocity = Vector3(_rng.randf_range(-3, 3), _rng.randf_range(-3, 3), _rng.randf_range(-3, 3))
	_blocks.append({"rb": rb, "age": 0.0, "hit": {}, "hits": 0, "v": rb.linear_velocity})


func _run_blocks(delta: float) -> void:
	for i in range(_blocks.size() - 1, -1, -1):
		var b := _blocks[i]
		var rb: RigidBody3D = b["rb"]
		b["age"] += delta
		var v := rb.linear_velocity
		var p := rb.global_position
		if v.length() > 6.0:
			var n := smash(p, 1.7, v.length() * 0.6, false)
			if n > 0 and b["hits"] < 8:
				b["hits"] += 1
				rb.linear_velocity = v * 0.86
		if (v - b["v"]).length() > 7.0:
			Sound.play_at("block", p, 0.0, _rng.randf_range(0.7, 0.85), 34.0)
			shake_from(p, 0.35, 40.0)
			dust(p - Vector3.UP, 0.8)
		b["v"] = rb.linear_velocity
		if v.length() > 5.0:
			for m in alive_marbles():
				if not b["hit"].has(m) and m.global_position.distance_to(p) < 2.35:
					b["hit"][m] = true
					var o := m.global_position - p
					o.y = 0.0
					hurt(m, (o.normalized() * 0.6 + v.normalized() * 0.4) * 13.0 + Vector3.UP * 6.5)
		if b["age"] > 6.0:
			var s := clampf(1.0 - (b["age"] - 6.0) * 2.0, 0.0, 1.0)
			rb.get_child(1).scale = Vector3.ONE * maxf(s, 0.01) * 1.15
			if s <= 0.0:
				rb.queue_free()
				_blocks.remove_at(i)


func _on_seized(m: Marble) -> void:
	if m.is_player:
		player_dead = true
		hud.banner("", 0.1)
		cam.cinematic(m, 9.0, 0.12, 0.0)


func _on_crushed(m: Marble, b: Baby) -> void:
	hud.marble_lost(m)
	if m.is_player:
		cam.cinematic(b.rig.holders[0], 13.0, 0.08, 4.0, b)
		# The "false" makes this timer wait while the game is paused.
		get_tree().create_timer(2.6, false).timeout.connect(_end_run)
	else:
		var n := alive_marbles().size()
		hud.toast("%s was eaten." % String(MarbleKinds.LIST[m.kind]["name"]).capitalize() if n > 1 else "You are the last marble rolling!")


func _end_run() -> void:
	if over:
		return
	over = true
	var new_best := elapsed > best
	if new_best:
		best = elapsed
		_save_best()
	Sound.play("gameover")
	hud.show_game_over(elapsed, best, new_best, broken)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _key() -> String:
	return "best_beta" if Options.beta else "best"


func _load_best() -> void:
	var cf := ConfigFile.new()
	if cf.load(save_path) == OK:
		best = float(cf.get_value("score_2", _key(), 0.0))


func _save_best() -> void:
	var cf := ConfigFile.new()
	cf.load(save_path)                   # keeps the best time of the other map, and the one from the first version
	cf.set_value("score_2", _key(), best)
	cf.save(save_path)


# -------------------------------------------------------------------------
# Smashing things
# -------------------------------------------------------------------------

## Breaks every intact piece within `radius` of `center`. Returns how many broke.
## flat = true measures distance on the ground only (used for the walking body).
func smash(center: Vector3, radius: float, power: float, flat := false) -> int:
	var n := 0
	if town != null:
		for t in town.things:
			if t.broken < t.total:
				var c := center - t.position
				var r := radius + t.model.radius
				if c.x * c.x + c.z * c.z < r * r:
					n += t.hit(center, radius, power, flat)
	else:
		n = _smash_beta(center, radius, power, flat)
	if n > 0:
		broken += n
		_after_smash(center, n)
	return n


func _smash_beta(center: Vector3, radius: float, power: float, flat: bool) -> int:
	var n := 0
	for node in get_tree().get_nodes_in_group("intact"):
		var c := node as Chunk
		if c == null:
			continue
		var d := c.global_position - center
		var dist := d.length()
		if flat:
			dist = Vector2(d.x, d.z).length()
		if dist > radius + c.reach * 0.6:
			continue
		var push := Vector3(d.x, 0.0, d.z)
		if push.length() < 0.05:
			push = Vector3(_rng.randf_range(-1.0, 1.0), 0.0, _rng.randf_range(-1.0, 1.0))
		push = push.normalized() + Vector3.UP * _rng.randf_range(0.35, 0.8)
		var strength := power * _rng.randf_range(0.65, 1.15)
		var spin := Vector3(_rng.randf_range(-1.0, 1.0), _rng.randf_range(-1.0, 1.0), _rng.randf_range(-1.0, 1.0)) * 4.0
		c.shatter(push.normalized() * strength * c.mass, spin)
		_debris.append(c)
		n += 1
	return n


func count_broken(n: int) -> void:
	broken += n


## A boosting marble knocks over the small things in its way.
func bump(m: Marble) -> void:
	if town == null:
		return
	for t in town.things:
		if t.small and t.broken < t.total and t.position.distance_squared_to(m.global_position) < 3.2:
			var n := t.hit(m.global_position, 0.75, 7.0, true)
			if n > 0:
				broken += n
				m.linear_velocity *= 0.86
				Sound.play_at("splinter", m.global_position, -4.0, _rng.randf_range(1.0, 1.25), 18.0)


## A piece comes loose and flies away from `center`.
func add_debris(mesh: Mesh, xf: Transform3D, box: AABB, center: Vector3, power: float, tint: Color, glass: bool, paint := -1.0) -> void:
	var d := Debris.new()
	var s := xf.basis.get_scale().x
	var mid := xf * box.get_center()
	d.transform = Transform3D(xf.basis.orthonormalized(), mid)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = -box.get_center() * s
	mi.scale = Vector3.ONE * s
	mi.set_instance_shader_parameter("tint", tint)
	mi.set_instance_shader_parameter("power", 0.0)
	if paint >= 0.0:
		mi.set_instance_shader_parameter("paint", paint)
	var holder := MeshInstance3D.new()       # scaled down at the end, around the middle of the piece
	holder.add_child(mi)
	d.add_child(holder)
	d.mesh_node = holder
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = (box.size * s * 0.86).clamp(Vector3.ONE * 0.1, Vector3.ONE * 8.0)
	cs.shape = bs
	d.add_child(cs)
	d.mass = clampf(bs.size.x * bs.size.y * bs.size.z * 2.5, 0.25, 5.0)
	d.collision_layer = WorldBuilder.L_SHARD
	d.collision_mask = WorldBuilder.L_WORLD | WorldBuilder.L_SHARD | WorldBuilder.L_MARBLE
	d.life = _rng.randf_range(7.0, 11.0)
	add_child(d)
	var o := mid - center
	var push := Vector3(o.x, 0, o.z)
	push = push.normalized() if push.length() > 0.05 else Vector3(_rng.randf_range(-1, 1), 0, _rng.randf_range(-1, 1))
	push = (push + Vector3.UP * _rng.randf_range(0.25, 0.75)).normalized()
	d.linear_velocity = push * power * _rng.randf_range(0.55, 1.05)
	d.angular_velocity = Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1), _rng.randf_range(-1, 1)) * minf(power * 0.5, 6.0)
	_debris.append(d)
	if glass and _glass_cd <= 0.0:
		_glass_cd = 0.16
		Sound.play_at("window", mid, 0.0, _rng.randf_range(0.9, 1.15), 24.0)
		burst(mid, Color(0.75, 0.88, 1.0), 14, 0.10, 6.0)


## A tree snaps at the root and falls over.
func add_tree(mesh: Mesh, xf: Transform3D, box: AABB, center: Vector3, power: float) -> void:
	var d := Debris.new()
	var s := xf.basis.get_scale().x
	d.transform = Transform3D(xf.basis.orthonormalized(), xf.origin + Vector3.UP * 0.25)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.scale = Vector3.ONE * s
	d.add_child(mi)
	d.mesh_node = mi
	var h := box.end.y * s
	var trunk := CollisionShape3D.new()
	var c := CylinderShape3D.new()
	c.radius = 0.3
	c.height = h * 0.8
	trunk.shape = c
	trunk.position.y = h * 0.45
	d.add_child(trunk)
	var crown := CollisionShape3D.new()
	var sp := SphereShape3D.new()
	sp.radius = minf(box.size.x, box.size.z) * s * 0.24
	crown.shape = sp
	crown.position.y = h * 0.68
	d.add_child(crown)
	d.mass = 6.0
	d.center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	d.center_of_mass = Vector3(0, h * 0.4, 0)
	d.angular_damp = 0.8
	d.collision_layer = WorldBuilder.L_SHARD
	d.collision_mask = WorldBuilder.L_WORLD
	d.life = 12.0
	add_child(d)
	var o := d.position - center
	o.y = 0.0
	o = o.normalized() if o.length() > 0.1 else Vector3(_rng.randf_range(-1, 1), 0, _rng.randf_range(-1, 1)).normalized()
	d.linear_velocity = o * power * 0.35
	d.angular_velocity = Vector3.UP.cross(o) * 1.3
	_debris.append(d)
	burst(xf.origin + Vector3.UP * h * 0.6, Color(0.45, 0.42, 0.18), 26, 0.16, 5.0, 5)


func _after_smash(center: Vector3, n: int) -> void:
	if _break_cd <= 0.0:
		_break_cd = 0.22
		if n >= 6:
			Sound.play_at("break", center + Vector3(0, 2, 0), 0.0, _rng.randf_range(0.9, 1.1), 32.0)
		elif _wood_cd <= 0.0:
			_wood_cd = 0.3
			Sound.play_at("splinter" if _rng.randf() < 0.6 else "debris", center + Vector3(0, 1, 0), 0.0, _rng.randf_range(0.85, 1.15), 24.0)
	if n >= 3 and _dust_cd <= 0.0:
		_dust_cd = 0.22
		dust(center, 1.0)
	while _debris.size() > MAX_DEBRIS:
		var old = _debris.pop_front()
		if is_instance_valid(old):
			old.expire()


## Special things that happen when a certain object breaks.
func effect(kind: String, pos: Vector3) -> void:
	match kind:
		"house":
			dust(pos, 1.8)
			Sound.play_at("break", pos, 0.0, 0.85, 34.0)
		"lamp":
			burst(pos, Color(1.0, 0.8, 0.4), 16, 0.12, 7.0, 1)
		"tree":
			Sound.play_at("tree", pos, 0.0, _rng.randf_range(0.9, 1.1), 28.0)
		"car":
			Sound.play_at("metal", pos, 0.0, _rng.randf_range(0.9, 1.1), 30.0)
			burst(pos, Color(0.8, 0.9, 1.0), 18, 0.10, 6.0)
			if _alarms < 2:
				_alarms += 1
				Sound.play_at("alarm", pos, 0.0, _rng.randf_range(0.9, 1.1), 16.0)
				var tw := create_tween()
				tw.tween_interval(9.0)
				tw.tween_callback(func(): _alarms -= 1)
		"hydrant":
			_fountain(pos)
			Sound.play_at("hydrant", pos, 0.0, 1.0, 12.0)
		"tower":
			burst(pos, Color(0.65, 0.8, 1.0), 60, 0.5, 9.0, 0)
			Sound.play_at("wave", pos, 0.0, 0.7, 40.0)


func shake_from(pos: Vector3, amount: float, reach: float) -> void:
	cam.add_shake(clampf(1.0 - pos.distance_to(cam.cam.global_position) / reach, 0.0, 1.0) * amount)


func burst(pos: Vector3, color: Color, amount: int, size: float, speed: float, shape := 7) -> void:
	var p := CPUParticles3D.new()
	Trail.bits(p, shape, color, color.lerp(Color.WHITE, 0.4))
	p.one_shot = true
	p.explosiveness = 0.95
	p.amount = amount
	p.lifetime = 1.0
	p.gravity = Vector3(0, -9.0, 0)
	p.emission_sphere_radius = 0.8
	p.spread = 85.0
	p.initial_velocity_min = speed * 0.4
	p.initial_velocity_max = speed
	p.scale_amount_min = size * 0.6
	p.scale_amount_max = size * 1.5
	p.position = pos
	add_child(p)
	p.emitting = true
	get_tree().create_timer(1.6, false).timeout.connect(p.queue_free)


func _fountain(pos: Vector3) -> void:
	var p := CPUParticles3D.new()
	Trail.bits(p, 0, Color(0.45, 0.6, 0.85), Color(0.85, 0.93, 1.0))
	p.amount = 60
	p.lifetime = 1.3
	p.spread = 9.0
	p.initial_velocity_min = 8.5
	p.initial_velocity_max = 11.0
	p.gravity = Vector3(0, -15.0, 0)
	p.scale_amount_min = 0.16
	p.scale_amount_max = 0.36
	p.emission_sphere_radius = 0.12
	p.position = pos
	add_child(p)
	p.emitting = true
	var tw := p.create_tween()
	tw.tween_interval(9.0)
	tw.tween_property(p, "emitting", false, 0.0)
	tw.tween_interval(2.0)
	tw.tween_callback(p.queue_free)


func dust(pos: Vector3, size: float) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.amount = int(8 + 9 * size)
	p.lifetime = 1.1 + 0.9 * size
	p.explosiveness = 0.95
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 1.4 * size
	p.direction = Vector3.UP
	p.spread = 80.0
	p.initial_velocity_min = 1.0
	p.initial_velocity_max = 4.5 * size
	p.gravity = Vector3(0.0, 0.3, 0.0)
	p.damping_min = 2.0
	p.damping_max = 4.0
	p.angle_max = 360.0
	p.angular_velocity_min = -25.0
	p.angular_velocity_max = 25.0
	p.scale_amount_min = 1.6 * size
	p.scale_amount_max = 3.6 * size
	var cv := Curve.new()
	cv.add_point(Vector2(0, 0.45))
	cv.add_point(Vector2(1, 1.0))
	p.scale_amount_curve = cv
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 0.55))
	g.set_color(1, Color(1, 1, 1, 0.0))
	p.color_ramp = g
	p.mesh = _puff()
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.position = pos + Vector3(0.0, 0.6, 0.0)
	add_child(p)
	p.emitting = true
	get_tree().create_timer(p.lifetime + 0.3, false).timeout.connect(p.queue_free)


static var _puff_mesh: QuadMesh


static func _puff() -> QuadMesh:
	if _puff_mesh == null:
		_puff_mesh = QuadMesh.new()
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/puff.gdshader")
		m.set_shader_parameter("sheet", load("res://assets/ui/puffs.png"))
		_puff_mesh.material = m
	return _puff_mesh


## The big moment: the marble cracks between the teeth.
func crush_marble(m: Marble) -> void:
	var pos := m.global_position
	Sound.play_at("crunch", pos, 0.0, 1.0, 50.0)
	var mat := MarbleKinds.material(m.kind, 0.9)
	for i in 22:
		var s := RigidBody3D.new()
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		var sz := Vector3(_rng.randf_range(0.10, 0.28), _rng.randf_range(0.05, 0.12), _rng.randf_range(0.10, 0.28))
		bs.size = sz
		cs.shape = bs
		s.add_child(cs)
		var mi := MeshInstance3D.new()
		var bm := PrismMesh.new()
		bm.size = sz
		mi.mesh = bm
		mi.material_override = mat
		s.add_child(mi)
		s.gravity_scale = 1.5
		s.collision_layer = 0
		s.collision_mask = WorldBuilder.L_WORLD
		s.position = pos
		add_child(s)
		var out := Vector3(_rng.randf_range(-1.0, 1.0), _rng.randf_range(0.0, 1.1), _rng.randf_range(-1.0, 1.0)).normalized() * _rng.randf_range(3.5, 8.0)
		s.linear_velocity = out
		s.angular_velocity = Vector3(_rng.randf_range(-8.0, 8.0), _rng.randf_range(-8.0, 8.0), _rng.randf_range(-8.0, 8.0))
		get_tree().create_timer(_rng.randf_range(3.0, 5.0), false).timeout.connect(s.queue_free)
	burst(pos, m.tint, 30, 0.22, 8.0, MarbleKinds.LIST[m.kind]["bit"])
	var flash := OmniLight3D.new()
	flash.light_color = m.tint.lerp(Color.WHITE, 0.5)
	flash.light_energy = 9.0
	flash.omni_range = 14.0
	flash.position = pos
	add_child(flash)
	var tw := create_tween()
	tw.tween_property(flash, "light_energy", 0.0, 0.4)
	tw.tween_callback(flash.queue_free)
	cam.add_shake(0.4)
	for b in babies:
		if b.target == m:
			b.target = null
	m.hide()
