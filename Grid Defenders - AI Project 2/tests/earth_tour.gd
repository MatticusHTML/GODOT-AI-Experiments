extends SceneTree
## A fixed tour of Mission 1's Earth, the same shots every run, for comparing the Earth looks side by side:
## run it once per look (no --earth for the current one, then -- --earth=A, B, C). Needs a window.
##   PICTURES=folder   save a still at the end of every shot (<look>_<shot>.png)
##   SEGMENTS=file     write where each shot starts (in frames), for cutting a --write-movie recording
## Enemies are switched off so only the scenery changes between runs.

const FPS := 30.0
var pictures_dir := OS.get_environment("PICTURES")
var seg_file := OS.get_environment("SEGMENTS")
var look := "OLD"
var segs: Array = []
var frame := 0
var ms: Node


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--earth="):
			look = a.substr(8).to_upper()
	process_frame.connect(func(): frame += 1)
	_run.call_deferred()


func shot(name: String) -> void:
	if pictures_dir == "":
		return
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png("%s/%s_%s.png" % [pictures_dir, look, name])


func frames(n: float) -> void:
	var end := frame + int(n * FPS)
	while frame < end:
		await process_frame


func mark(name: String) -> void:
	segs.append({"name": name, "frame": frame})


func jump(to: float) -> void:
	while ms.ev_i < ms.events.size() and ms.events[ms.ev_i].at < to:
		ms.ev_i += 1
	ms.rail.position.z -= to - ms.dist
	ms.dist = to
	# build all the land around the new spot right away, so every run films the same finished scene
	ms.scenery._want_chunks(to)
	while not ms.scenery.queue.is_empty():
		ms.scenery._build_chunk(ms.scenery.queue.pop_front())


func clear_enemies() -> void:
	for e in ms.enemies.duplicate():
		if is_instance_valid(e.get("node")):
			e.node.queue_free()
	ms.enemies.clear()
	ms.ev_i = ms.events.size()


## The camera glides from a to b (offsets from the player), looking at look_at (offset from the player).
func crane(name: String, a: Vector3, b: Vector3, target: Vector3, secs: float) -> void:
	mark(name)
	paused = true
	ms.hud.visible = false
	ms.comm.visible = false
	var keep: Transform3D = ms.cam.global_transform
	var base: Vector3 = ms.player.global_position
	var n := int(secs * FPS)
	for i in n:
		var t := float(i) / n
		t = t * t * (3.0 - 2.0 * t)
		ms.cam.global_position = base + a.lerp(b, t)
		ms.cam.look_at(base + target, Vector3.UP)
		ms.cam.fov = 55.0
		await process_frame
	await shot(name)
	ms.cam.global_transform = keep
	ms.cam.fov = 70.0
	paused = false


func chase(name: String, secs: float) -> void:
	mark(name)
	ms.hud.visible = false
	ms.comm.visible = false
	ms.center_msg.visible = false
	await frames(secs)
	await shot(name)


func _run() -> void:
	await create_timer(0.4).timeout
	var game := root.get_node("Game")
	game.unlocked = 2
	game.set_squad("juno", ["ines", "zuzu", "ylva"])
	game.mission_id = 1
	change_scene_to_file("res://scenes/mission.tscn")
	await create_timer(0.3).timeout
	ms = current_scene
	ms.god = true
	ms.hud.visible = false
	ms.comm.visible = false
	mark("takeoff")
	await frames(7.0)
	await shot("takeoff")
	ms.intro.skip()
	await frames(0.5)
	ms.autopilot = true
	clear_enemies()
	var spots := {"country": -1.0, "town": -1.0, "city": -1.0}
	var d := 400.0
	while d < 7000.0:
		var t: float = ms.scenery.town_at(-d - 250.0)
		if t < 0.1 and spots.country < 0:
			spots.country = d
		elif t > 0.45 and t < 0.7 and spots.town < 0:
			spots.town = d
		elif t > 0.85 and spots.city < 0:
			spots.city = d
		d += 60.0
	for k in ["country", "town", "city"]:
		if spots[k] < 0:
			continue
		jump(spots[k])
		clear_enemies()
		await frames(0.3)
		await chase(k + "_flight", 4.0)
		await crane(k + "_high", Vector3(-60, 70, 70), Vector3(40, 55, -20), Vector3(30, -25, -220), 4.5)
		await crane(k + "_low", Vector3(70, 8, -40), Vector3(40, 10, -110), Vector3(-10, -6, -240), 4.0)
	mark("end")
	if seg_file != "":
		var f := FileAccess.open(seg_file, FileAccess.WRITE)
		f.store_string(JSON.stringify(segs))
	print("INFO  look %s  chunks built %d  first fill %d ms  segments %s" % [look, ms.scenery.built, ms.scenery.build_ms, str(segs)])
	print("DONE")
	quit()
