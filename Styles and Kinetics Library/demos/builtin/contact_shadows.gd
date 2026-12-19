extends Control
## CONTACT SHADOWS. Normal shadow maps are fuzzy and can float away from small things ("peter panning"). Contact
## shadows are a cheap extra pass that traces a short ray toward the light for every pixel, so tiny details (coins, pegs,
## grass, bolts) get a crisp dark seam where they touch the surface. In Godot 4.8 it is just a light setting.
## Left = off, right = on. Same scene, same light, same camera.
##
## NODE:  Light3D  ->  shadow_contact_shadows_allow  (bool)  and  shadow_contact_shadows_blur  (float, Light3D.PARAM_CONTACT_SHADOW_BLUR)
## NEEDS: lib/kit.gd  lib/synth.gd  lib/kin_input.gd

var cells: Array = []
var yaw := 0.6
var pitch := -0.55
var dist := 3.2
var blur := 1.0
var bias_extreme := false
var _drag := false
var hud: Label
var lights: Array[DirectionalLight3D] = []
var cams: Array[Camera3D] = []

func _ready() -> void:
	KinInput.setup()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for i in 2:
		var c := SubViewportContainer.new()
		c.stretch = true
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(c)
		var vp := SubViewport.new()
		vp.own_world_3d = true
		vp.msaa_3d = Viewport.MSAA_2X
		c.add_child(vp)
		var world := Node3D.new()
		vp.add_child(world)
		_build(world, i == 1)
		var cam := Camera3D.new()
		cam.fov = 50.0
		vp.add_child(cam)
		cam.current = true
		cams.append(cam)
		cells.append(c)
		var l := Label.new()
		l.text = "contact shadows  " + ("ON" if i == 1 else "OFF")
		l.position = Vector2(20, 90)
		l.add_theme_font_size_override("font_size", 26)
		l.add_theme_color_override("font_color", Color("#7dff9b") if i == 1 else Color("#ff9a9a"))
		l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
		l.add_theme_constant_override("outline_size", 8)
		c.add_child(l)
	resized.connect(_layout)
	_layout()
	hud = Kit.hud_label(self, Vector2(18, 14), 15)

func _layout() -> void:
	var sz := size if size.x > 10.0 else get_viewport_rect().size
	for i in 2:
		cells[i].position = Vector2(i * sz.x * 0.5, 0)
		cells[i].size = Vector2(sz.x * 0.5, sz.y)

func _build(world: Node3D, contact: bool) -> void:
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color("#2a4fc0")
	sky_mat.sky_horizon_color = Color("#ffd0a0")
	sky_mat.ground_horizon_color = Color("#ffd0a0")
	sky_mat.ground_bottom_color = Color("#6a4a30")
	var sky := Sky.new()
	sky.sky_material = sky_mat
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.35
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	world.add_child(we)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-24, -40, 0)       # low sun, long shadows
	light.light_energy = 1.5
	light.shadow_enabled = true
	light.shadow_contact_shadows_allow = contact
	light.shadow_contact_shadows_blur = blur
	light.directional_shadow_max_distance = 30.0
	world.add_child(light)
	lights.append(light)
	# a wooden table top and lots of tiny things standing on it
	var wood := Kit3D.material(Color("#b07a4a"), 0.0, 0.8)
	var top := MeshInstance3D.new()
	var tm := BoxMesh.new()
	tm.size = Vector3(8, 0.3, 8)
	top.mesh = tm
	top.position.y = -0.15
	top.material_override = wood
	world.add_child(top)
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	# coins in a leaning stack and scattered
	var coin := CylinderMesh.new()
	coin.top_radius = 0.14
	coin.bottom_radius = 0.14
	coin.height = 0.025
	coin.radial_segments = 24
	var gold := Kit3D.material(Color("#ffd23f"), 0.0, 0.3, 0.9)
	for i in 14:
		var m := MeshInstance3D.new()
		m.mesh = coin
		m.material_override = gold
		m.position = Vector3(-0.8 + rng.randf_range(-0.01, 0.01), 0.0125 + i * 0.027, 0.2 + rng.randf_range(-0.01, 0.01))
		world.add_child(m)
	for i in 12:
		var m := MeshInstance3D.new()
		m.mesh = coin
		m.material_override = gold
		m.position = Vector3(rng.randf_range(-0.5, 1.0), 0.0125, rng.randf_range(-0.8, 1.0))
		m.rotation_degrees = Vector3(rng.randf_range(-6, 6), rng.randf() * 360.0, rng.randf_range(-6, 6))
		world.add_child(m)
	# pegs on a board
	var peg := CylinderMesh.new()
	peg.top_radius = 0.025
	peg.bottom_radius = 0.025
	peg.height = 0.25
	var pm := Kit3D.material(Color("#ff5d8f"), 0.0, 0.5)
	for x in 6:
		for z in 5:
			var m := MeshInstance3D.new()
			m.mesh = peg
			m.material_override = pm
			m.position = Vector3(0.4 + x * 0.12, 0.125, -1.0 + z * 0.12)
			world.add_child(m)
	# grass: lots of thin blades
	var blade := BoxMesh.new()
	blade.size = Vector3(0.012, 0.22, 0.004)
	var gm := Kit3D.material(Color("#4fd05a"), 0.0, 0.7)
	for i in 160:
		var m := MeshInstance3D.new()
		m.mesh = blade
		m.material_override = gm
		m.position = Vector3(rng.randf_range(-3.2, -1.4), 0.11, rng.randf_range(-1.8, 1.8))
		m.rotation_degrees = Vector3(rng.randf_range(-12, 12), rng.randf() * 360.0, rng.randf_range(-12, 12))
		world.add_child(m)
	# a few bolts / nuts and a pencil
	var bolt := CylinderMesh.new()
	bolt.top_radius = 0.03
	bolt.bottom_radius = 0.03
	bolt.height = 0.2
	var steel := Kit3D.material(Color("#aab4c8"), 0.0, 0.3, 0.9)
	for i in 5:
		var m := MeshInstance3D.new()
		m.mesh = bolt
		m.material_override = steel
		m.position = Vector3(rng.randf_range(0.2, 1.6), 0.03, rng.randf_range(0.8, 1.6))
		m.rotation_degrees = Vector3(0, rng.randf() * 360.0, 90)
		world.add_child(m)
	var book := MeshInstance3D.new()
	var bk := BoxMesh.new()
	bk.size = Vector3(0.6, 0.08, 0.42)
	book.mesh = bk
	book.position = Vector3(1.6, 0.04, -0.4)
	book.rotation_degrees.y = 20
	book.material_override = Kit3D.material(Color("#3b5dc9"))
	world.add_child(book)
	var mug := MeshInstance3D.new()
	var mg := CylinderMesh.new()
	mg.top_radius = 0.1
	mg.bottom_radius = 0.1
	mg.height = 0.2
	mug.mesh = mg
	mug.position = Vector3(1.6, 0.18, -0.4)
	mug.material_override = Kit3D.material(Color("#f4f4f4"), 0.0, 0.3)
	world.add_child(mug)

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseButton:
		if e.button_index == MOUSE_BUTTON_LEFT or e.button_index == MOUSE_BUTTON_RIGHT:
			_drag = e.pressed
		elif e.button_index == MOUSE_BUTTON_WHEEL_UP and e.pressed:
			dist = maxf(1.2, dist * 0.9)
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN and e.pressed:
			dist = minf(9.0, dist * 1.1)
	elif e is InputEventMouseMotion and _drag:
		yaw -= e.relative.x * 0.006
		pitch = clampf(pitch - e.relative.y * 0.005, -1.4, -0.05)
	elif e is InputEventKey and e.pressed and not e.echo:
		match e.keycode:
			KEY_BRACKETLEFT: blur = maxf(0.0, blur - 0.5)
			KEY_BRACKETRIGHT: blur = minf(8.0, blur + 0.5)
			KEY_B:
				bias_extreme = not bias_extreme
		for l in lights:
			l.shadow_contact_shadows_blur = blur
			l.shadow_bias = 0.4 if bias_extreme else 0.1
			l.shadow_normal_bias = 3.0 if bias_extreme else 1.0

func _process(dt: float) -> void:
	yaw += dt * 0.05
	for cam in cams:
		var target := Vector3(0, 0.15, 0.2)
		cam.position = target + Vector3(sin(yaw) * cos(pitch), -sin(pitch), cos(yaw) * cos(pitch)) * dist
		cam.look_at(target)
	hud.text = "Light3D.shadow_contact_shadows_blur = %.1f    [ ]\nshadow_bias: %s    B  (a big bias makes normal shadows float; contact shadows still pin things down)\ndrag to orbit, wheel to zoom" % [blur, "EXAGGERATED" if bias_extreme else "normal"]

func debug_state() -> Dictionary:
	return {"light_off_contact": lights[0].shadow_contact_shadows_allow, "light_on_contact": lights[1].shadow_contact_shadows_allow, "blur": blur}
