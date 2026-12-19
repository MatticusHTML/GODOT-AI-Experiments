class_name Kit3D
extends RefCounted
## Small helpers the 3D demos share: boxes with collision, a ready-made sky + light + glow, particle bursts.
##
## REUSE: copy this file (and lib/shake_camera_3d.gd if you want camera shake).

static func material(color: Color, emission := 0.0, rough := 0.65, metallic := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	m.metallic = metallic
	if emission > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = emission
	return m

## A solid box (mesh + collision). rot_deg is Euler degrees. Returns the StaticBody3D.
static func box(parent: Node, size: Vector3, pos: Vector3, color: Color, rot_deg := Vector3.ZERO, emission := 0.0, phys: PhysicsMaterial = null) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.position = pos
	b.rotation_degrees = rot_deg
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = material(color, emission)
	b.add_child(mi)
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	b.add_child(cs)
	if phys:
		b.physics_material_override = phys
	parent.add_child(b)
	return b

static func cylinder(parent: Node, radius: float, height: float, pos: Vector3, color: Color, emission := 0.0, phys: PhysicsMaterial = null) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.position = pos
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = height
	mi.mesh = cm
	mi.material_override = material(color, emission)
	b.add_child(mi)
	var cs := CollisionShape3D.new()
	var sh := CylinderShape3D.new()
	sh.radius = radius
	sh.height = height
	cs.shape = sh
	b.add_child(cs)
	if phys:
		b.physics_material_override = phys
	parent.add_child(b)
	return b

## Sky, sun with shadows, fog and glow in one call. Returns the WorldEnvironment.
static func environment(parent: Node, sky_top := Color("#3a6cff"), sky_horizon := Color("#ffb3d6"), ground := Color("#2a1e55"), sun_energy := 0.9, fog := 0.0015, glow := true) -> WorldEnvironment:
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = sky_top
	sky_mat.sky_horizon_color = sky_horizon
	sky_mat.ground_horizon_color = sky_horizon.darkened(0.3)
	sky_mat.ground_bottom_color = ground
	var sky := Sky.new()
	sky.sky_material = sky_mat
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.3
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = fog > 0.0
	env.fog_light_color = sky_horizon
	env.fog_density = fog
	env.glow_enabled = glow
	env.glow_intensity = 0.5
	env.glow_bloom = 0.05
	env.glow_hdr_threshold = 1.2
	var we := WorldEnvironment.new()
	we.environment = env
	parent.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, -35, 0)
	sun.light_energy = sun_energy
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 80.0
	parent.add_child(sun)
	return we

## One-shot burst of little cubes in 3D.
static func burst(parent: Node, pos: Vector3, color := Color.WHITE, count := 16, speed := 6.0, life := 0.7, size := 0.12, gravity := -9.0) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.position = pos
	p.emitting = true
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = count
	p.lifetime = life
	p.direction = Vector3.UP
	p.spread = 180.0
	p.initial_velocity_min = speed * 0.4
	p.initial_velocity_max = speed
	p.gravity = Vector3(0, gravity, 0)
	var mesh := BoxMesh.new()
	mesh.size = Vector3.ONE * size
	mesh.material = material(color, 2.0)
	p.mesh = mesh
	p.finished.connect(p.queue_free)
	parent.add_child(p)
	return p

static func hud_label(parent: Node, pos := Vector2(18, 14), size := 16) -> Label:
	return Kit.hud_label(parent, pos, size)

## An orbit camera on a pivot: right-drag to turn, wheel to zoom. Move `focus` to follow something.
##   var orbit := Kit3D.orbit(self, Vector3(0, 1, 0), 6.0)      orbit.cam is a ShakeCamera3D
static func orbit(parent: Node, focus := Vector3.ZERO, dist := 6.0, yaw := 0.5, pitch := -0.3) -> Orbit:
	var o := Orbit.new()
	o.focus = focus
	o.dist = dist
	o.yaw = yaw
	o.pitch = pitch
	parent.add_child(o)
	return o

## A floor + sky + sun in one call (for the 4.8 playground demos).
static func stage(parent: Node, floor_color := Color("#3a2f8c"), floor_size := 40.0) -> StaticBody3D:
	environment(parent, Color("#1f3fb0"), Color("#ff8fc0"), Color("#1a123d"), 1.0, 0.0012)
	return box(parent, Vector3(floor_size, 0.5, floor_size), Vector3(0, -0.25, 0), floor_color)

class Orbit extends Node3D:
	var cam: ShakeCamera3D
	var focus := Vector3.ZERO
	var yaw := 0.5
	var pitch := -0.3
	var dist := 6.0
	var min_dist := 1.5
	var max_dist := 40.0
	var _drag := false
	var follow_speed := 0.0   # 0 = snap to focus

	func _ready() -> void:
		cam = ShakeCamera3D.new()
		cam.position.z = dist
		cam.fov = 60.0
		add_child(cam)
		cam.make_current()
		global_position = focus

	func _unhandled_input(e: InputEvent) -> void:
		if e is InputEventMouseButton:
			if e.button_index == MOUSE_BUTTON_RIGHT:
				_drag = e.pressed
			elif e.button_index == MOUSE_BUTTON_WHEEL_UP and e.pressed:
				dist = maxf(min_dist, dist * 0.9)
			elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN and e.pressed:
				dist = minf(max_dist, dist * 1.1)
		elif e is InputEventMouseMotion and _drag:
			yaw -= e.relative.x * 0.006
			pitch = clampf(pitch - e.relative.y * 0.005, -1.5, 0.3)

	func _process(dt: float) -> void:
		if follow_speed > 0.0:
			global_position = global_position.lerp(focus, Kit.smooth(follow_speed, dt))
		else:
			global_position = focus
		rotation = Vector3(pitch, yaw, 0.0)
		cam.position.z = lerpf(cam.position.z, dist, Kit.smooth(8.0, dt))
