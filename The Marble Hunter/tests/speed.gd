extends SceneTree
## Measures how fast the game runs: godot -s tests/speed.gd -- [quality 0..2] [beta]
var n := 0
var game
var t0 := 0
var worst := 0.0
var last := 0
var gpu := 0.0
var cpu := 0.0
var step := 0
var names := ["all", "no shadow", "no ssao", "no glow", "no grass", "no lamps", "no msaa", "half size"]
var full := false
func _process(_d: float) -> bool:
	n += 1
	if n == 1:
		var a := OS.get_cmdline_user_args(); var o = root.get_node("Options"); o.path = "user://test_options.cfg"
		o.quality = int(a[0]) if a.size() > 0 else 2; o.beta = a.size() > 1 and a[1] == "beta"; full = a.size() > 1 and a[1] == "parts"
		o.apply(); DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED); Engine.max_fps = 0
		game = load("res://scenes/game.tscn").instantiate(); game.save_path = "user://test.cfg"; root.add_child(game)
		RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true); seed(3)
		return false
	if n == 3: game.intro_t = 0.02
	if n == 10: game.player.autopilot = true; game.elapsed = 119.0; game.spawn_baby(Vector3(20, 0, 10))
	if n < 60: t0 = Time.get_ticks_usec(); last = t0; return false
	for m in game.alive_marbles(): m.safe = 1.0
	for b in game.babies: if b.state == 4: b.set_state(8)
	var now := Time.get_ticks_usec(); worst = maxf(worst, (now - last) / 1000.0); last = now
	gpu += RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid()); cpu += RenderingServer.viewport_get_measured_render_time_cpu(root.get_viewport_rid())
	var frames := 400 if not full else 150
	if n % frames == 0:
		var k := float(frames if step > 0 or true else 1); var s := (now - t0) / 1.0e6
		print("SPEED %-10s %5.0f fps   gpu %.1f ms  render cpu %.1f ms  worst frame %.0f ms  draw calls %d  objects %d" % [names[step] if full else "part %d" % step, (k if step > 0 else k - 60) / s, gpu / k, cpu / k, worst, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME)])
		step += 1; gpu = 0; cpu = 0; worst = 0; t0 = Time.get_ticks_usec()
		if step >= (names.size() if full else 4): print("DONE"); quit(); return true
		if full:
			var env: Environment = game.find_children("*", "WorldEnvironment", true, false)[0].environment
			match names[step]:
				"no shadow":
					for l in game.find_children("*", "DirectionalLight3D", true, false): l.shadow_enabled = false
				"no ssao": env.ssao_enabled = false
				"no glow": env.glow_enabled = false
				"no grass":
					for g in game.find_children("*", "MultiMeshInstance3D", true, false): g.visible = false
				"no lamps":
					for l in game.find_children("*", "OmniLight3D", true, false): l.visible = false
				"no msaa": root.msaa_3d = 0
				"half size": root.scaling_3d_scale = 0.5
	return false
