extends SceneTree
## Checks the ragdoll: a stickman on a floor goes limp with a shove; the skeleton must follow the physics bones.

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var floor := StaticBody3D.new()
	floor.collision_layer = 1
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(60, 1, 60)
	cs.shape = bs
	cs.position.y = -0.5
	floor.add_child(cs)
	root.add_child(floor)
	var Stick = load("res://scripts/stickman.gd")
	var s = Stick.new()
	root.add_child(s)
	s.build({})
	await process_frame
	await process_frame
	var pel: int = s.sk.find_bone("pelvis")
	var head: int = s.sk.find_bone("Head")
	print("INFO  before: pelvis ", (s.sk.global_transform * s.sk.get_bone_global_pose(pel)).origin, " head ", (s.sk.global_transform * s.sk.get_bone_global_pose(head)).origin)
	s.ragdoll(Vector3(8, 4, 0))
	print("INFO  sim bodies ", s._rag_bodies.size(), " simulating ", s._sim.is_simulating_physics())
	for k in 90:
		await physics_frame
	await process_frame
	for b in s._rag_bodies:
		var bi: int = s.sk.find_bone(b.bone_name)
		var skel_at: Vector3 = (s.sk.global_transform * s.sk.get_bone_global_pose(bi)).origin
		print("INFO  %-11s body %s  bone %s" % [b.bone_name, b.global_position, skel_at])
	var cam := Camera3D.new()
	root.add_child(cam)
	var c: Vector3 = s._rag_bodies[0].global_position
	cam.global_position = c + Vector3(0, 2.5, 3.5)
	cam.look_at(c)
	cam.current = true
	var sun := DirectionalLight3D.new()
	root.add_child(sun)
	sun.rotation = Vector3(-0.9, 0.4, 0)
	for k in 5:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png(OS.get_environment("SHOT"))
	quit()
