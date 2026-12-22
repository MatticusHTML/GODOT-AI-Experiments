extends SceneTree
## Makes the little round faces for the HUD: godot -s tests/portraits.gd  (writes assets/ui/face_*.webp)
var n := 0
var vp := []
func _process(_d: float) -> bool:
	n += 1
	if n == 1:
		for who in ["giggles", "peekaboo", "lullaby"]:
			var v := SubViewport.new()
			v.size = Vector2i(512, 512)
			v.transparent_bg = true
			v.own_world_3d = true
			v.msaa_3d = Viewport.MSAA_4X
			v.render_target_update_mode = SubViewport.UPDATE_ALWAYS
			root.add_child(v)
			var e := WorldEnvironment.new()
			e.environment = Environment.new()
			e.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
			e.environment.ambient_light_color = Color(0.7, 0.72, 0.9)
			e.environment.ambient_light_energy = 0.7
			v.add_child(e)
			var s := DirectionalLight3D.new()
			s.rotation_degrees = Vector3(-30, 205, 0)
			s.light_energy = 1.5
			v.add_child(s)
			var r = load("res://scripts/baby_rig.gd").new()
			v.add_child(r)
			r.setup(who)
			r.jaw = 0.9
			r.hand_goal = [Vector3(-3, 3, 0), Vector3(3, 3, 0)]
			r.snap()
			r.update(0.001)
			var c := Camera3D.new()
			v.add_child(c)
			c.fov = 22
			c.look_at_from_position(Vector3(1.6, 8.6, -13.5), Vector3(0, 8.55, 0))
			c.current = true
			vp.append([who, v, r])
	for q in vp: q[2].update(1.0 / 60.0)
	if n < 20: return false
	for q in vp:
		var im: Image = q[1].get_texture().get_image()
		im.convert(Image.FORMAT_RGBA8)
		for y in 512:
			for x in 512:
				var d := Vector2(x - 255.5, y - 255.5).length()
				if d > 250.0: var c := im.get_pixel(x, y); c.a *= clampf(1.0 - (d - 250.0) / 4.0, 0, 1); im.set_pixel(x, y, c)
		im.resize(256, 256, Image.INTERPOLATE_LANCZOS)
		im.save_webp("res://assets/ui/face_%s.webp" % q[0], true, 0.92)
	print("PORTRAITS DONE")
	return true
