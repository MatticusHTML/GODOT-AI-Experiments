class_name Game
extends Node3D
## The match itself: builds the night neighborhood, spawns the marbles and the monster,
## and handles smashing, shards, score and game over.

var save_path := "user://marble_hunter.cfg"   # the tests change this so they never touch your best time

var player: Marble
var npcs: Array[Marble] = []
var monster: Monster
var cam: CameraRig
var hud: Hud

var elapsed := 0.0
var player_dead := false
var over := false
var best := 0.0

var _debris: Array = []
var _break_cd := 0.0
var _dust_cd := 0.0
var _toast_next := 30.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	_load_best()
	_build_environment()
	WorldBuilder.build(self)
	_spawn_marbles()

	monster = Monster.new()
	monster.game = self
	monster.position = Vector3(0.0, 0.0, -50.0)
	monster.rotation.y = PI   # start out facing the neighborhood (Godot's "forward" is -Z)
	monster.seized.connect(_on_seized)
	monster.crushed.connect(_on_crushed)

	cam = CameraRig.new()
	cam.target = player
	add_child(cam)

	hud = Hud.new()
	hud.retry_pressed.connect(retry)
	hud.menu_pressed.connect(to_menu)
	hud.resume_pressed.connect(toggle_pause)
	hud.escape_pressed.connect(_on_escape)
	add_child(hud)

	add_child(monster)
	for m in npcs:
		m.monster = monster
	hud.banner("RUN.", 3.5)
	Sound.loop("ambience", -8.0)
	Sound.loop("heartbeat", -45.0)
	Sound.loop("roll", -45.0)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _exit_tree() -> void:
	Sound.stop_all_loops()


# -------------------------------------------------------------------------
# Setup
# -------------------------------------------------------------------------

func _build_environment() -> void:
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
	player = Marble.new()
	player.setup(Color(0.2, 0.75, 1.0), true)
	player.position = Vector3(-3.0, 0.6, 24.0)
	add_child(player)
	var defs := [
		[Vector3(20.0, 0.6, 2.0), Color(1.0, 0.55, 0.1)],
		[Vector3(-18.0, 0.6, -2.0), Color(0.3, 1.0, 0.4)],
		[Vector3(3.0, 0.6, -25.0), Color(1.0, 0.3, 0.8)],
	]
	for d in defs:
		var m := Marble.new()
		var pos: Vector3 = d[0]
		var col: Color = d[1]
		m.setup(col, false)
		m.position = pos
		add_child(m)
		npcs.append(m)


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
	if not player_dead and not over:
		elapsed += delta
		if elapsed >= _toast_next:
			hud.toast("%d seconds. Keep rolling." % int(_toast_next))
			_toast_next += 30.0
	hud.set_time(elapsed)
	hud.set_left(alive_marbles().size())
	hud.set_dash(1.0 - player.dash_cooldown / Marble.DASH_COOLDOWN)
	player.cam_yaw = cam.yaw
	var danger := 0.0
	if not player_dead:
		var dist := player.global_position.distance_to(monster.global_position)
		danger = clampf(1.0 - (dist - 8.0) / 30.0, 0.0, 1.0)
	hud.set_danger(danger)
	Sound.set_loop("heartbeat", lerpf(-45.0, -2.0, danger), lerpf(0.9, 1.4, danger))
	if player_dead:
		Sound.set_loop("roll", -60.0)
	else:
		var sp := Vector2(player.linear_velocity.x, player.linear_velocity.z).length() / 12.0
		Sound.set_loop("roll", lerpf(-50.0, -9.0, clampf(sp, 0.0, 1.0)), 0.7 + sp * 0.8)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		cam.look((event as InputEventMouseMotion).relative)


func _physics_process(delta: float) -> void:
	if get_tree().paused:
		return
	var yaw_input := 0.0
	if Input.is_physical_key_pressed(KEY_LEFT):
		yaw_input += 1.0
	if Input.is_physical_key_pressed(KEY_RIGHT):
		yaw_input -= 1.0
	yaw_input -= Input.get_joy_axis(0, JOY_AXIS_RIGHT_X) if absf(Input.get_joy_axis(0, JOY_AXIS_RIGHT_X)) > 0.25 else 0.0
	cam.yaw += yaw_input * 2.0 * delta
	if Input.is_physical_key_pressed(KEY_UP):
		cam.pitch = clampf(cam.pitch - 1.2 * delta, 0.1, 1.25)
	if Input.is_physical_key_pressed(KEY_DOWN):
		cam.pitch = clampf(cam.pitch + 1.2 * delta, 0.1, 1.25)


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
# Monster events
# -------------------------------------------------------------------------

func _on_seized(m: Marble) -> void:
	if m.is_player:
		player_dead = true
		hud.banner("", 0.1)
		cam.cinematic(m, 6.5, 0.25, 0.0)


func _on_crushed(m: Marble) -> void:
	if m.is_player:
		cam.cinematic(monster.head, 20.0, 0.05, 1.5)
		# The "false" makes this timer wait while the game is paused.
		get_tree().create_timer(2.2, false).timeout.connect(_end_run)
	else:
		hud.toast("A marble was crushed.")


func _end_run() -> void:
	if over:
		return
	over = true
	var new_best := elapsed > best
	if new_best:
		best = elapsed
		_save_best()
	Sound.play("gameover", 0.0)
	hud.show_game_over(elapsed, best, new_best)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _load_best() -> void:
	var cf := ConfigFile.new()
	if cf.load(save_path) == OK:
		best = float(cf.get_value("score", "best", 0.0))


func _save_best() -> void:
	var cf := ConfigFile.new()
	cf.set_value("score", "best", best)
	cf.save(save_path)


# -------------------------------------------------------------------------
# Smashing things
# -------------------------------------------------------------------------

## Breaks every intact piece within `radius` of `center`. Returns how many broke.
## flat = true measures distance on the ground only (used for the walking body).
func smash(center: Vector3, radius: float, power: float, flat := false) -> int:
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
	if n > 0:
		_after_smash(center, n)
	return n


func _after_smash(center: Vector3, n: int) -> void:
	if _break_cd <= 0.0:
		_break_cd = 0.18
		if n >= 8:
			Sound.play_at("break", center + Vector3(0, 2, 0), 0.0, _rng.randf_range(0.9, 1.1), 45.0)
		else:
			Sound.play_at("debris", center + Vector3(0, 1, 0), -4.0, _rng.randf_range(0.85, 1.2), 30.0)
	if n >= 4 and _dust_cd <= 0.0:
		_dust_cd = 0.25
		spawn_dust(center)
	while _debris.size() > 280:
		var old = _debris.pop_front()
		if is_instance_valid(old):
			(old as Chunk).expire()


## Pushes marbles away from a point (a footstep or a slam that missed).
func knock_marbles(center: Vector3, radius: float, power: float) -> void:
	for m in alive_marbles():
		var d := m.global_position - center
		d.y = 0.0
		if d.length() < radius:
			var away := d.normalized() if d.length() > 0.05 else Vector3.FORWARD
			m.apply_central_impulse((away + Vector3.UP * 0.5) * power * m.mass)


func spawn_dust(pos: Vector3) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.emitting = true
	p.amount = 18
	p.lifetime = 2.2
	p.explosiveness = 1.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 2.0
	p.direction = Vector3.UP
	p.spread = 70.0
	p.initial_velocity_min = 2.0
	p.initial_velocity_max = 6.0
	p.gravity = Vector3(0.0, 0.4, 0.0)
	p.damping_min = 1.5
	p.damping_max = 3.0
	p.scale_amount_min = 1.6
	p.scale_amount_max = 3.2
	var mesh := SphereMesh.new()
	mesh.radius = 0.5
	mesh.height = 1.0
	mesh.radial_segments = 8
	mesh.rings = 4
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.5, 0.48, 0.52, 0.45)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	mesh.material = m
	p.mesh = mesh
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 0.55))
	g.set_color(1, Color(1, 1, 1, 0.0))
	p.color_ramp = g
	p.position = pos + Vector3(0.0, 1.0, 0.0)
	add_child(p)
	get_tree().create_timer(3.0).timeout.connect(p.queue_free)


## The big moment: the marble cracks in the monster's hand.
func crush_marble(m: Marble) -> void:
	var pos := m.global_position
	Sound.play_at("crunch", pos, 4.0, 1.0, 70.0)
	var shard_mat := WorldBuilder.mat(m.tint, 0.1, 2.5)
	for i in 24:
		var s := RigidBody3D.new()
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		var sz := Vector3(_rng.randf_range(0.07, 0.22), _rng.randf_range(0.05, 0.12), _rng.randf_range(0.07, 0.22))
		bs.size = sz
		cs.shape = bs
		s.add_child(cs)
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = sz
		mi.mesh = bm
		mi.material_override = shard_mat
		s.add_child(mi)
		s.collision_layer = WorldBuilder.L_SHARD
		s.collision_mask = WorldBuilder.L_WORLD
		s.position = pos
		add_child(s)
		var v := Vector3(_rng.randf_range(-1.0, 1.0), _rng.randf_range(0.2, 1.3), _rng.randf_range(-1.0, 1.0)).normalized() * _rng.randf_range(4.0, 9.0)
		s.linear_velocity = v
		s.angular_velocity = Vector3(_rng.randf_range(-8.0, 8.0), _rng.randf_range(-8.0, 8.0), _rng.randf_range(-8.0, 8.0))
		get_tree().create_timer(_rng.randf_range(3.0, 5.0)).timeout.connect(s.queue_free)
	var flash := OmniLight3D.new()
	flash.light_color = m.tint.lerp(Color.WHITE, 0.5)
	flash.light_energy = 12.0
	flash.omni_range = 16.0
	flash.position = pos
	add_child(flash)
	var tw := create_tween()
	tw.tween_property(flash, "light_energy", 0.0, 0.4)
	tw.tween_callback(flash.queue_free)
	cam.add_shake(0.5)
	if monster.target == m:
		monster.target = null
	m.hide()
