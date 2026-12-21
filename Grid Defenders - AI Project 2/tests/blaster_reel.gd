extends SceneTree
## Films one pilot's blaster in the real mission, always the same scene, so an old and a new version can be put side by side.
## Record:  PILOT=zuzu MISSION=2 Godot --write-movie zuzu.avi --resolution 1280x720 --fixed-fps 60 --path <project> -s tests/blaster_reel.gd
##   PILOT    zuzu, pixel (Byte), rhys (Redline), or anyone else
##   MISSION  1 = bright sky over Earth, 2 = dark space over the Moon
##   VIEW     game = the normal camera (default), side = close beside the ship
##   SECS     how long to film (default 4)
## Prints "ROLL <seconds>" when the shooting starts, so the takeoff can be cut off.

const PARKED := [Vector3(-7, 3, -62), Vector3(6, 1, -78), Vector3(0, 6, -95)]

var ms: Node
var dummies: Array = []
var t := 0.0
var rolling := false
var side_cam: Camera3D


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	seed(7)
	var game := root.get_node("Game")
	game.unlocked = 2
	game.mission_id = int(OS.get_environment("MISSION")) if OS.has_environment("MISSION") else 2
	var pilot := OS.get_environment("PILOT") if OS.has_environment("PILOT") else "zuzu"
	game.set_squad(pilot, [])
	change_scene_to_file("res://scenes/mission.tscn")
	await create_timer(0.3).timeout
	ms = current_scene
	ms.god = true
	ms.intro.skip()
	while ms.in_intro:
		await create_timer(0.05).timeout
	ms.ev_i = ms.events.size()             # no level script: only the targets below
	ms.rail.position.z -= 400.0 - ms.dist
	ms.dist = 400.0
	for w in ms.wingmen:
		w.node.queue_free()
	ms.wingmen.clear()
	for c in ms.get_children():
		if c is CanvasLayer:
			c.visible = false
	await create_timer(1.5).timeout
	ms.center_t = 0.0
	# three tough targets that hold still ahead of the ship, so the hits are easy to see
	var ids := ["ravager", "gnasher", "spitter"] if ms.mission == 1 else ["tessera", "cipher", "tessera"]
	for i in 3:
		ms._spawn_air(ids[i], "line", 1)
		var e: Dictionary = ms.enemies[-1]
		e.hp = 9999
		e.pattern = "mines"                # this pattern never shoots; its mines are switched off below
		dummies.append(e)
	if OS.get_environment("VIEW") == "side":
		side_cam = Camera3D.new()
		side_cam.fov = 50.0
		ms.rail.add_child(side_cam)
		side_cam.make_current()
	rolling = true
	Input.action_press("fire")
	print("ROLL %.3f" % (Engine.get_frames_drawn() / 60.0))
	await create_timer(float(OS.get_environment("SECS")) if OS.has_environment("SECS") else 4.0).timeout
	print("DONE")
	quit()


func _process(delta: float) -> bool:
	if not rolling or not is_instance_valid(ms):
		return false
	t += delta
	# sweep the ship from target to target on a fixed path
	var stops := [Vector2(-7, 3), Vector2(6, 1), Vector2(0, 5)]
	var leg := fmod(t / 1.3, 3.0)
	var a: Vector2 = stops[int(leg)]
	var b: Vector2 = stops[(int(leg) + 1) % 3]
	ms.p = a.lerp(b, smoothstep(0.7, 1.0, leg - int(leg)))
	ms.pv = Vector2.ZERO
	for i in dummies.size():
		dummies[i].mine_t = 99.0
		dummies[i].rel = PARKED[i] + Vector3(sin(t * 1.3 + i) * 0.6, cos(t * 1.1 + i) * 0.5, 0)
	if side_cam:
		side_cam.position = Vector3(ms.p.x + 7.5, ms.p.y + 2.4, 1.0)
		side_cam.look_at(ms.rail.global_position + Vector3(ms.p.x, ms.p.y, -5.0), Vector3.UP)
	return false
