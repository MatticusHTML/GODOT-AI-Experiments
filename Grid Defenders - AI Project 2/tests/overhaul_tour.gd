extends SceneTree
## The before and after film of the Mission 1 (Earth) and Mission 2 (Moon) overhaul: the same shots every run.
## Run it on the old version of the game and on the new one with --write-movie, then cut them together.
##   MISSION=1|2       which level
##   SHOTS=a,b         only these shots (default: all of that mission)
##   PICTURES=folder   also save stills (LOOK_shot_n.png), STILLS=2 per shot
##   LOOK=name         prefix of the stills (before / after)
##   SEGMENTS=file     write where each shot starts, in frames, for cutting the recording
##   FPS=60            must match --fixed-fps

var fps := float(OS.get_environment("FPS")) if OS.get_environment("FPS") != "" else 60.0
var pictures := OS.get_environment("PICTURES")
var look := OS.get_environment("LOOK") if OS.get_environment("LOOK") != "" else "after"
var stills := int(OS.get_environment("STILLS")) if OS.get_environment("STILLS") != "" else 2
var only := OS.get_environment("SHOTS").split(",", false)
var mission := int(OS.get_environment("MISSION")) if OS.get_environment("MISSION") != "" else 1
var segs: Array = []
var frame := 0
var ms: Node
var worst_ms := 0.0

# name, kind, distance along the level (old game, new game), seconds, then the camera for "crane" shots
const M1 := [
	["takeoff", "intro", 0, 0, 13.0],
	["avenue", "fly", 1290, 620, 7.0],
	["city_high", "crane", 1290, 1000, 6.0, Vector3(-60, 62, 70), Vector3(35, 46, -30), Vector3(10, -22, -230), Vector3(-14, 95, 60), Vector3(14, 26, -90), Vector3(6, 14, -420)],
	["city_low", "crane", 1290, 1250, 6.0, Vector3(16, -4, -10), Vector3(8, 1, -120), Vector3(-8, 4, -300)],
	["shoot_buildings", "shoot", 1290, 1500, 8.0],
	["battle", "battle", 1290, 1750, 8.0],
	["homes", "fly", 420, 2950, 6.0],
	["homes_high", "crane", 420, 3000, 6.0, Vector3(-50, 50, 60), Vector3(40, 34, -40), Vector3(0, -20, -200), Vector3(-60, 34, 60), Vector3(30, 20, -60), Vector3(0, -14, -240)],
	["country", "fly", 3300, 3950, 6.0],
	["last_city", "battle", 5200, 5750, 8.0],
]
const M2 := [
	["takeoff", "intro", 0, 0, 13.0],
	["plains", "fly", 600, 600, 7.0],
	["moon_high", "crane", 1400, 1400, 6.5, Vector3(-60, 80, 80), Vector3(50, 55, -40), Vector3(0, -20, -260)],
	["moon_low", "crane", 2100, 2100, 6.5, Vector3(22, -5, 0), Vector3(-10, 0, -120), Vector3(-10, -3, -320)],
	["base", "fly", 2700, 2700, 7.0],
	["shoot_base", "shoot", 2900, 2900, 7.0],
	["battle", "battle", 3400, 3400, 9.0],
	["big_crater", "fly", 5200, 5200, 8.0],
]


func _initialize() -> void:
	process_frame.connect(func(): frame += 1)
	_run.call_deferred()


func still(name: String, i: int) -> void:
	if pictures == "":
		return
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png("%s/%s_m%d_%s_%d.png" % [pictures, look, mission, name, i])


func jump(to: float) -> void:
	while ms.ev_i < ms.events.size() and ms.events[ms.ev_i].at < to:
		ms.ev_i += 1
	ms.rail.position.z -= to - ms.dist
	ms.dist = to
	ms._advance(0.0)
	if ms.scenery:
		if ms.scenery.has_method("fill_now"):
			ms.scenery.fill_now()
		elif "queue" in ms.scenery:
			ms.scenery._want_chunks(to)
			while not ms.scenery.queue.is_empty():
				ms.scenery._build_chunk(ms.scenery.queue.pop_front())


func clear_enemies(stop_events: bool) -> void:
	for e in ms.enemies.duplicate():
		if is_instance_valid(e.get("node")):
			e.node.queue_free()
	ms.enemies.clear()
	for l in ms.lasers:
		l.node.queue_free()
	ms.lasers.clear()
	if stop_events:
		ms.ev_i = ms.events.size()


func quiet(hud: bool) -> void:
	ms.hud.visible = hud
	ms.comm.visible = hud
	ms.center_msg.visible = hud


## Runs for secs and saves the stills evenly through the shot. step is called every frame with 0..1.
func during(name: String, secs: float, step: Callable) -> void:
	var n := int(secs * fps)
	for i in n:
		step.call(float(i) / n)
		await process_frame
		for k in stills:
			if i == int(n * (k + 0.8) / stills):
				await still(name, k)


## Aim the player's own guns at the nearest building beside the road (the old game has none that can be hit).
func shoot_step(_t: float) -> void:
	var from: Vector3 = ms.player.global_position
	var target := from + Vector3(34.0 if int(ms.dist / 160.0) % 2 == 0 else -34.0, 8.0, -150.0)
	if ms.scenery and ms.scenery.has_method("film_target"):
		target = ms.scenery.film_target(from)
	var aim := (target - from).normalized()
	ms.p = ms.p.lerp(Vector2(clampf((target.x - from.x) * 0.25, -9, 9), 2.0), 0.03)
	if ms.gun:
		for s in ms.gun.step(1.0 / fps, true, ms.fire_gap):
			ms._fire_weapon(ms.gun, s, aim, "player")


func _run() -> void:
	await create_timer(0.3).timeout
	var game := root.get_node("Game")
	game.unlocked = 2
	game.set_squad("rhys", ["zuzu", "pixel", "juno"])
	game.mission_id = mission
	seed(7)
	change_scene_to_file("res://scenes/mission.tscn")
	await create_timer(0.3).timeout
	ms = current_scene
	ms.god = true
	var list: Array = M1 if mission == 1 else M2
	for s in list:
		if not only.is_empty() and not only.has(s[0]):
			continue
		seed(11)
		if s[1] == "intro":
			quiet(false)
			segs.append({"name": s[0], "frame": frame})
			await during(s[0], minf(s[4], ms.intro.LENGTH + 2.0), func(_t): ms.hud.visible = false)
			continue
		if ms.in_intro:
			ms.intro.skip()
			await physics_frame
			await physics_frame
		ms.launch_ramp = 1.0
		clear_enemies(s[1] != "battle")
		if s[1] == "battle":
			ms.ev_i = 0
		jump(float(s[2] if look == "before" else s[3]))
		ms.autopilot = s[1] in ["fly", "battle"]
		if s[1] == "battle":
			clear_enemies(false)
			quiet(true)
			if mission == 1:
				ms._spawn_air("gnasher", "vee", 5)
				ms._spawn_ground("crawler", 3)
				ms._spawn_air("ravager", "", 2)
			else:
				ms._spawn_air("cipher", "vee", 5)
				ms._spawn_ground("tripod", 3)
				ms._spawn_air("tessera", "", 2)
		else:
			quiet(false)
		for k in 6:
			await process_frame
		segs.append({"name": s[0], "frame": frame})
		if s[1] == "crane":
			paused = true
			var keep: Transform3D = ms.cam.transform
			var base: Vector3 = ms.rail.global_position
			var o := 8 if s.size() > 8 and look != "before" else 5      # some shots fly another way in the new version, around its buildings
			await during(s[0], s[4], func(t):
				t = t * t * (3.0 - 2.0 * t)
				ms.cam.global_position = base + (s[o] as Vector3).lerp(s[o + 1], t)
				ms.cam.look_at(base + s[o + 2], Vector3.UP)
				ms.cam.fov = 58.0)
			ms.cam.transform = keep
			ms.cam.fov = 70.0
			paused = false
		else:
			await during(s[0], s[4], shoot_step if s[1] == "shoot" else func(_t): pass)
	segs.append({"name": "end", "frame": frame})
	if OS.get_environment("SEGMENTS") != "":
		var f := FileAccess.open(OS.get_environment("SEGMENTS"), FileAccess.WRITE)
		f.store_string(JSON.stringify(segs))
	print("DONE  segments ", segs)
	quit()
