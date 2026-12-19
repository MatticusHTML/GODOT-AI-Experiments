extends Control
## RETRO PS1 / N64 LOOK, using only built-in tricks. Five ingredients, each on its own key so you can see what it adds:
##   1 LOW RESOLUTION    the 3D view is rendered into a tiny SubViewport (SubViewportContainer.stretch_shrink)
##   2 VERTEX SNAP       a small vertex() shader rounds vertices to a coarse grid (the PS1 "wobble")
##   3 LIMITED COLOR     15-bit color with dithering (a tiny post shader)
##   4 FOG               thick distance fog hides the short draw distance (Environment fog)
##   5 N64 BLUR          the N64's soft texture filter (a 4-sample blur)
##   6 TEXTURE FILTER    nearest (chunky) vs linear (smooth) texture sampling
## No special node is needed for any of it. It is a SubViewportContainer, a SubViewport, one spatial shader and one canvas shader.
##
## NODE:  SubViewportContainer.stretch_shrink  +  shaders/style_ps1.gdshader  +  shaders/post_style.gdshader (mode 8)
## NEEDS: shaders/style_ps1.gdshader  shaders/post_style.gdshader  lib/kit.gd  lib/kit3d.gd  lib/synth.gd  lib/kin_input.gd

var shrink := 4
var snap_on := true
var color_on := true
var fog_on := true
var blur_on := false
var nearest := true
var container: SubViewportContainer
var vp: SubViewport
var cam: Camera3D
var env: Environment
var post: ShaderMaterial
var mats: Array[ShaderMaterial] = []
var car: Node3D
var spinner: Node3D
var t := 0.0
var hud: Label

func _ready() -> void:
	KinInput.setup()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	container = SubViewportContainer.new()
	container.stretch = true
	container.stretch_shrink = shrink
	container.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(container)
	get_viewport().size_changed.connect(_fit)
	_fit()
	vp = SubViewport.new()
	vp.msaa_3d = Viewport.MSAA_DISABLED
	vp.own_world_3d = true
	container.add_child(vp)
	post = ShaderMaterial.new()
	post.shader = load("res://shaders/post_style.gdshader")
	post.set_shader_parameter("mode", 8)
	post.set_shader_parameter("dither_amount", 0.6)
	container.material = post
	var world := Node3D.new()
	vp.add_child(world)
	_build(world)
	cam = Camera3D.new()
	cam.fov = 60.0
	vp.add_child(cam)
	cam.current = true
	hud = Kit.hud_label(self, Vector2(18, 14), 15)
	_refresh()

func _fit() -> void:
	container.position = Vector2.ZERO
	container.size = get_viewport_rect().size

func _tex(kind: int) -> ImageTexture:
	var img := Image.create(32, 32, false, Image.FORMAT_RGB8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5 + kind
	for y in 32:
		for x in 32:
			var c := Color.WHITE
			match kind:
				0:   # grass with specks
					c = Color("#3f8a3a") if (x / 4 + y / 4) % 2 == 0 else Color("#4a9a42")
					if rng.randf() < 0.12:
						c = c.darkened(0.25)
				1:   # bricks
					var row := y / 8
					var off := 4 if row % 2 == 0 else 0
					var mortar := y % 8 == 0 or (x + off) % 8 == 0
					c = Color("#cfc2a8") if mortar else Color("#a8503a").lerp(Color("#c8603f"), rng.randf() * 0.5)
				2:   # wood planks
					c = Color("#8a5a3c").lerp(Color("#a87048"), (sin(x * 0.7 + rng.randf()) * 0.5 + 0.5) * 0.6)
					if x % 16 == 0:
						c = c.darkened(0.4)
				3:   # roof
					c = Color("#7a2a30") if (x + y * 2) % 8 < 4 else Color("#8f3a3c")
				_:
					c = Color("#e0e0e8")
			img.set_pixel(x, y, c)
	return ImageTexture.create_from_image(img)

func _mat(kind: int, tint := Color.WHITE, scale_uv := 1.0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/style_ps1.gdshader")
	m.set_shader_parameter("albedo_tex", _tex(kind))
	m.set_shader_parameter("tint", tint)
	m.set_shader_parameter("uv_scale", scale_uv)
	mats.append(m)
	return m

func _box(world: Node3D, size: Vector3, pos: Vector3, m: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = m
	mi.position = pos
	mi.rotation_degrees = rot
	world.add_child(mi)
	return mi

func _build(world: Node3D) -> void:
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#7a8cb8")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#b8c0e0")
	env.ambient_light_energy = 0.7
	env.fog_enabled = true
	env.fog_light_color = Color("#7a8cb8")
	env.fog_density = 0.035
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	var we := WorldEnvironment.new()
	we.environment = env
	world.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, -30, 0)
	sun.light_energy = 1.0
	sun.shadow_enabled = false
	world.add_child(sun)
	# ground (a subdivided plane so the vertex wobble shows)
	var pl := PlaneMesh.new()
	pl.size = Vector2(60, 60)
	pl.subdivide_width = 24
	pl.subdivide_depth = 24
	var g := MeshInstance3D.new()
	g.mesh = pl
	g.material_override = _mat(0, Color.WHITE, 24.0)
	world.add_child(g)
	# a little village
	var brick := _mat(1, Color.WHITE, 1.0)
	var wood := _mat(2, Color.WHITE, 1.0)
	var roof := _mat(3, Color.WHITE, 1.0)
	for h in [[Vector3(-6, 1.2, -8), 3.0], [Vector3(5, 1.0, -11), 2.6], [Vector3(-12, 1.0, -16), 2.8], [Vector3(10, 1.3, -18), 3.2]]:
		_box(world, Vector3(h[1], h[1] * 0.8, h[1]), h[0], brick)
		var rf := MeshInstance3D.new()
		var pm := PrismMesh.new()
		pm.size = Vector3(h[1] * 1.2, h[1] * 0.6, h[1] * 1.2)
		rf.mesh = pm
		rf.material_override = roof
		rf.position = h[0] + Vector3(0, h[1] * 0.8 * 0.5 + h[1] * 0.3, 0)
		world.add_child(rf)
	for p in [Vector3(-2, 0, -5), Vector3(3, 0, -4), Vector3(-9, 0, -4), Vector3(8, 0, -6), Vector3(0, 0, -14), Vector3(-4, 0, -20)]:
		_box(world, Vector3(0.4, 1.4, 0.4), p + Vector3(0, 0.7, 0), wood)
		var cone := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.0
		cm.bottom_radius = 1.2
		cm.height = 2.8
		cm.radial_segments = 6
		cone.mesh = cm
		cone.material_override = _mat(0, Color("#9acd8a"), 2.0)
		cone.position = p + Vector3(0, 2.6, 0)
		world.add_child(cone)
	# a crate that spins, and a boxy little car that drives in a circle
	spinner = Node3D.new()
	spinner.position = Vector3(0, 1.0, -3)
	world.add_child(spinner)
	_box(spinner, Vector3(1.2, 1.2, 1.2), Vector3.ZERO, wood)
	car = Node3D.new()
	world.add_child(car)
	_box(car, Vector3(1.0, 0.45, 2.0), Vector3(0, 0.45, 0), _mat(4, Color("#e83a4a")))
	_box(car, Vector3(0.8, 0.4, 0.9), Vector3(0, 0.85, 0.1), _mat(4, Color("#4a6ad0")))
	for sx in [-0.55, 0.55]:
		for sz in [-0.7, 0.7]:
			_box(car, Vector3(0.18, 0.5, 0.5), Vector3(sx, 0.25, sz), _mat(4, Color("#222230")))

func _refresh() -> void:
	container.stretch_shrink = shrink
	for m in mats:
		m.set_shader_parameter("snap_enabled", snap_on)
	post.set_shader_parameter("color_levels", 32.0 if color_on else 0.0)
	post.set_shader_parameter("n64_blur", 1.0 if blur_on else 0.0)
	env.fog_enabled = fog_on
	container.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST if nearest else CanvasItem.TEXTURE_FILTER_LINEAR
	hud.text = "[1] resolution  %d x %d  (stretch_shrink = %d)\n[2] vertex snap      %s\n[3] 15-bit color      %s\n[4] fog                  %s\n[5] N64 blur           %s\n[6] screen filter     %s" % [
		int(1280.0 / shrink), int(720.0 / shrink), shrink, _on(snap_on), _on(color_on), _on(fog_on), _on(blur_on), "nearest (chunky)" if nearest else "linear (smooth)"]

func _on(b: bool) -> String:
	return "ON" if b else "off"

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo:
		match e.keycode:
			KEY_1: shrink = {4: 2, 2: 8, 8: 1, 1: 4}[shrink]
			KEY_2: snap_on = not snap_on
			KEY_3: color_on = not color_on
			KEY_4: fog_on = not fog_on
			KEY_5: blur_on = not blur_on
			KEY_6: nearest = not nearest
		_refresh()
		Synth.play(self, "tick", -4.0)

func _process(dt: float) -> void:
	t += dt
	var a := t * 0.5
	car.position = Vector3(cos(a) * 6.0, 0.0, -9.0 + sin(a) * 4.0)
	car.rotation.y = -a + PI
	spinner.rotation.y = t * 1.2
	spinner.rotation.x = t * 0.5
	cam.position = Vector3(sin(t * 0.18) * 2.0, 2.2 + sin(t * 0.4) * 0.3, 4.0)
	cam.look_at(Vector3(0, 1.4, -9))

func debug_state() -> Dictionary:
	return {"shrink": shrink, "snap": snap_on, "color15": color_on, "fog": fog_on, "blur": blur_on, "vp_size": vp.size}
