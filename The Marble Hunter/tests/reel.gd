extends SceneTree
# Films the new game for the before and after video. SHOTS=menu,chase  SEGMENTS=file.json
var game
var menu
var opt
var seg := []
var t := 0.0
var idx := -1
var free_cam: Camera3D
var done := {}
var plan := [["intro", 10.6], ["select", 8.0], ["opening", 5.6], ["chase", 11.0], ["map", 6.0], ["street", 6.0], ["smash", 9.0], ["manor", 7.0], ["marble", 4.5], ["trails", 14.4],
	["pound", 4.6], ["sweep", 4.0], ["leap", 4.4], ["throw", 5.0], ["crawl", 4.6], ["babies", 7.0], ["second", 6.0], ["three", 9.0], ["grab", 7.5], ["over", 3.0], ["beta", 6.0], ["options", 4.0]]
var only := OS.get_environment("SHOTS")
var St := {"HUNT": 2, "IDLE": 19}

func _new_game(beta := false, who := []):
	if is_instance_valid(menu): menu.free()
	menu = null
	if game: game.free()
	opt.beta = beta
	game = load("res://scenes/game.tscn").instantiate()
	game.save_path = "user://t.cfg"
	root.add_child(game)
	if who.size() == 3:
		game.order = who.duplicate()
		var b = game.babies[0]; var p: Vector3 = b.position; b.free(); game.babies.clear(); game.spawn_baby(p)
	free_cam = null
func _play():      # skip the opening shot
	game.intro_t = 0.0; game.cam.follow(game.player); game.player.controls = true
	for b in game.babies: b.set_state(St.HUNT)
func _put(b, p: Vector3, h: float):
	p.y = game.ground_at(p.x, p.z); b.position = p; b.heading = h; b.rotation.y = h; b.rig.snap(); b.set_state(St.HUNT); b._special = 99.0
func _roll(m, p: Vector3):
	p.y = game.ground_at(p.x, p.z) + 0.6; m.global_position = p; m.linear_velocity = Vector3.ZERO
func _park():      # the other marbles stay out of the picture
	for i in 3: _roll(game.npcs[i], Vector3(-80 + i * 5, 0, 80)); game.npcs[i].set_physics_process(false)
func _cam(p: Vector3, look: Vector3, fov := 60.0, above := true):
	if free_cam == null:
		free_cam = Camera3D.new(); game.add_child(free_cam); free_cam.far = 600
	free_cam.current = true; free_cam.fov = fov
	if above: p.y += game.ground_at(p.x, p.z)
	free_cam.look_at_from_position(p, look)
func _solo(dist: float, what := ""):
	_new_game(false, ["peekaboo", "giggles", "lullaby"] if what in ["pound", "throw"] else (["lullaby", "giggles", "peekaboo"] if what in ["leap", "sweep"] else ["giggles", "peekaboo", "lullaby"]))
	_play(); _park(); game.hud.visible = false
	_roll(game.player, Vector3(1, 0, -10)); _put(game.babies[0], Vector3(1, 0, -10 + dist), 0.0)
	game.babies[0].target = game.player; done.clear()
func _road(z: float) -> float:
	var r := [[-104.0, -16.0], [-70.0, -10.0], [-36.0, -4.0], [2.0, 0.0], [36.0, 4.0], [66.0, 2.0], [104.0, -6.0]]
	for i in 6:
		if z <= r[i + 1][0]: return lerpf(r[i][1], r[i + 1][1], clampf((z - r[i][0]) / (r[i + 1][0] - r[i][0]), 0, 1))
	return -6.0
func _run(pl, d: float):       # down the middle of the road, away from the babies, camera looking back at them
	var z: float = pl.position.z - 7.0
	pl.controls = false; pl.steer = (Vector3(_road(z) + sin(t * 1.7) * 1.2, 0, z) - pl.position * Vector3(1, 0, 1)).normalized(); pl.move_dir = pl.steer; game.cam.yaw = lerp_angle(game.cam.yaw, PI + 0.1 * sin(t * 0.9), d * 3.0); game.cam.pitch = 0.27
func _once(k: String) -> bool:
	if done.has(k): return false
	done[k] = 1; return true

func _start(n: String):
	match n:
		"intro", "select", "options":
			if game: game.free(); game = null
			if menu: menu.free()
			opt.seen_intro = n != "intro"
			menu = load("res://scenes/main_menu.tscn").instantiate(); root.add_child(menu); done.clear()
			if n == "select": opt.marble = 0; menu._show_select(false)
			if n == "options": menu._open(load("res://scripts/ui.gd").options(menu, menu._closed))
		"opening": opt.marble = 0; opt.rivals = [1, 5, 7]; _new_game(false, ["giggles", "peekaboo", "lullaby"]); game.babies[0].first = true; game.babies[0].set_state(1); game.cam.opening(game.babies[0]); game.intro_t = 3.0
		"chase":
			opt.marble = 0; opt.rivals = [1, 3, 6]; _new_game(); _play(); done.clear()
			_roll(game.player, Vector3(4, 0, 44)); _put(game.babies[0], Vector3(2, 0, 64), 0.0); game.babies[0].target = game.player; game.babies[0]._special = 2.0; game.cam.yaw = PI; game.cam.pitch = 0.3
			game.elapsed = 34.0; game._toast_next = 60.0
		"map", "street", "manor": _new_game(); _play(); game.hud.visible = false; game.babies[0].set_state(St.IDLE); game.babies[0].position = Vector3(0, -50, 0); game.babies[0].visible = false
		"smash": _new_game(false, ["peekaboo", "giggles", "lullaby"]); _play(); _park(); game.hud.visible = false; _roll(game.player, Vector3(70, 0, 11)); done.clear(); _put(game.babies[0], Vector3(8, 0, 12.5), -PI * 0.5); game.babies[0].target = game.player
		"marble": opt.marble = 0; _solo(60)
		"trails": opt.marble = 0; _solo(70); game.babies[0].set_state(St.IDLE); done.clear()
		"pound": _solo(10.5, n)
		"sweep": _solo(8.5, n)
		"leap": _solo(17, n)
		"throw": _solo(24, n)
		"crawl": _solo(24, n)
		"babies":
			_new_game(false, ["giggles", "peekaboo", "lullaby"]); _play(); _park(); game.hud.visible = false; _roll(game.player, Vector3(0, 0, -60))
			game.spawn_baby(Vector3(9, 0, 0)); game.spawn_baby(Vector3(-9, 0, 0))
			for i in 3: _put(game.babies[i], [Vector3(-1, 0, -3), Vector3(7.5, 0, 0), Vector3(-9.5, 0, 0)][i], 0.0); game.babies[i].set_state(1); game.babies[i].state_t = -i * 0.45
		"second": opt.marble = 1; opt.rivals = [0, 2, 5]; _new_game(); _play(); game.elapsed = 58.6; game._toast_next = 90.0; game.player.autopilot = true; _roll(game.player, Vector3(1, 0, -28)); _put(game.babies[0], Vector3(1, 0, -2), 0.0); game.cam.yaw = PI
		"three": opt.marble = 4; opt.rivals = [1, 3, 6]; _new_game(); _play(); game.elapsed = 131.0; game._toast_next = 180.0; done.clear(); game.spawn_baby(Vector3(9, 0, 60)); game.spawn_baby(Vector3(-4, 0, 60)); _roll(game.player, Vector3(4, 0, 38)); _put(game.babies[0], Vector3(3, 0, 57), 0.0); _put(game.babies[1], Vector3(9, 0, 61), 0.0); _put(game.babies[2], Vector3(-4, 0, 62), 0.0); game.cam.yaw = PI; for b in game.babies: b.set_state(St.HUNT); b._special = 1.0 + 1.3 * game.babies.find(b); b.target = game.player
		"grab": opt.marble = 0; _new_game(false, ["lullaby", "giggles", "peekaboo"]); _play(); _park(); game.elapsed = 35.0; game._toast_next = 60.0; _roll(game.player, Vector3(1, 0, -8)); _put(game.babies[0], Vector3(0, 0, 3), 0.0); game.cam.yaw = PI
		"over": _new_game(); game.babies[0].set_state(St.IDLE); game.elapsed = 142.0; game.broken = 1204; game.spawn_baby(Vector3(30, 0, 0)); game.spawn_baby(Vector3(-30, 0, 0)); game.intro_t = 0; game.player_dead = true; game._end_run()
		"beta": opt.marble = 0; _new_game(true); _play(); done.clear(); _roll(game.player, Vector3(0, 0, 14)); _put(game.babies[0], Vector3(0, 0, 32), 0.0); game.cam.yaw = PI

func _process(d: float) -> bool:
	if idx < 0:
		opt = root.get_node("Options"); opt.path = "user://test_options.cfg"; opt.pick_rivals(); seed(7)
		if only != "": plan = plan.filter(func(p): return p[0] in only.split(","))
	if idx < 0 or t >= plan[idx][1]:
		idx += 1; t = 0.0
		if idx >= plan.size():
			seg.append({"name": "end", "frame": Engine.get_process_frames()})
			var f := FileAccess.open(OS.get_environment("SEGMENTS"), FileAccess.WRITE)
			f.store_string(JSON.stringify(seg)); f.close()
			print("DONE"); quit(); return true
		_start(plan[idx][0])
		seg.append({"name": plan[idx][0], "frame": Engine.get_process_frames()})
		return false
	t += d
	var k: float = t / plan[idx][1]
	var b = game.babies[0] if game != null and game.babies.size() > 0 else null
	var pl = game.player if game != null else null
	match plan[idx][0]:
		"select":
			for i in 3:
				if t > 1.2 + i * 0.75 and _once("p%d" % i): menu._pick([3, 4, 1][i])
			if t > 3.6 and _once("go"): menu._start_magic()
			if menu.page == 4: menu.page = 4
		"chase":
			if _once("start"): pl.linear_velocity = Vector3(0, 0, -8.5)
			_run(pl, d)
			if t > 5.0 and _once("dash"): pl.boost()
		"map":
			var a := 2.55 + k * 0.45
			_cam(Vector3(sin(a) * 108, 52 - k * 9, cos(a) * 108), Vector3(0, -4, -4), 50, false)
		"street": _cam(Vector3(-7 + k * 5, 3.2, -56 + k * 34), Vector3(1, 3.0 + game.ground_at(0, 0), 8), 62)
		"manor": var a2 := 0.95 - k * 0.5; _cam(Vector3(-88 + sin(a2) * 27, 3.0, -86 + cos(a2) * 27), Vector3(-88, 12, -86), 58)
		"smash": _cam(Vector3(27 + k * 2, 2.4, -3.0), b.position.lerp(Vector3(30, 2, 15), 0.55) + Vector3(0, 4.2, 0), 74)
		"marble":
			pl.move_dir = Vector3(0, 0, -1); pl.apply_central_force(Vector3(0, 0, -9))
			var p: Vector3 = pl.global_position; _cam(p + Vector3(sin(k * 1.4 + 0.4) * 3.0, 0.9, cos(k * 1.4 + 0.4) * 3.0), p, 45, false)
		"trails":
			var i := int(t / 1.8); var tt := fmod(t, 1.8)
			if i < 8 and _once("m%d" % i):
				pl.free(); var m = load("res://scripts/marble.gd").new(); m.setup(game, i, true); game.add_child(m); game.player = m; pl = m; m.controls = false; _roll(m, Vector3(-1.5, 0, 44)); m.linear_velocity = Vector3(0.6, 0, -9)
			pl.move_dir = Vector3(0, 0, -1); pl.cam_yaw = 0
			if tt > 0.35 and _once("b%d" % i): pl.boost()
			var q: Vector3 = pl.global_position; _cam(q + Vector3(3.6, 1.7, -3.4 + tt * 1.2), q + Vector3(0, 0, 1.6), 58, false)
		"pound", "sweep", "leap", "throw", "crawl":
			var n: String = plan[idx][0]
			if t > 0.5 and _once("go"): b.start(n)
			for w in game._waves:
				if w["r"] > pl.global_position.distance_to(w["pos"]) - 3.6 and _once("jump"): pl.jump()
			if n == "sweep" and b.state == 12 and b.state_t > 0.02 and _once("jump"): pl.jump()
			if n in ["leap", "throw", "crawl"] and b.state in [14, 16, 18] and b.state_t > (0.05 if n != "crawl" else 0.25) and _once("run"): pl.controls = false; pl.move_dir = Vector3(1, 0, -0.25).normalized(); pl._boost_dir = pl.move_dir; pl.boost()
			var c: Vector3 = (b.position + pl.global_position) * 0.5
			var fr := Vector3(-3.5, 0, -10.5 if n in ["pound", "sweep"] else -9.5) + Vector3(1, 0, -10); fr.y = game.ground_at(fr.x, fr.z) + 2.6; if free_cam == null or t < 0.1: done["c"] = c
			done["c"] = done["c"].lerp(c, 1.0 - exp(-3.0 * d)); _cam(fr, done["c"] + Vector3(0, 2.8, 0), 64, false)
		"babies": _cam(Vector3(-1.5 - k * 3, 1.6, -27 - k * 2), Vector3(-1, 6.0, -1), 54)
		"second":
			var who = game.babies[-1]; var to4: Vector3 = who.position - pl.position; game.cam.yaw = lerp_angle(game.cam.yaw, atan2(-to4.x, -to4.z) + 0.15, d * 3.5)
		"three":
			if _once("start"): pl.linear_velocity = Vector3(0, 0, -8.5)
			_run(pl, d)
			if t > 3.0 and _once("dash"): pl.boost()
			if t > 5.0 and _once("jump"): pl.jump()
		"grab": if t > 0.8 and _once("go"): b.start("grab")
		"beta":
			if _once("start"): pl.linear_velocity = Vector3(0, 0, -8.5)
			_run(pl, d); pl.steer = Vector3(-pl.position.x * 0.1, 0, -1).normalized()
			if t > 2.5 and _once("dash"): pl.boost()
	return false
