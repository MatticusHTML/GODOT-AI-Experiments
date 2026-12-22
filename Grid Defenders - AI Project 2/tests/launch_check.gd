extends SceneTree
## Flies a mission's takeoff (Mission 1, or 2 with MISSION=2) and checks every frame that no ship touches the launch tower, the compound or a building.
## Each ship is tested part by part (the convex shape of every mesh) against the real triangles of the launch site.
## The pillar heads and clamps are tested too, once the clamps have opened.
##   godot --headless --path . -s tests/launch_check.gd

const SQUADS := [["rhys", ["zuzu", "pixel", "juno"]], ["zuzu", ["rhys", "pixel", "juno"]], ["pixel", ["juno", "rhys", "zuzu"]]]


func _initialize() -> void:
	_run.call_deferred()


func solid(mi: MeshInstance3D) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.collision_layer = 1 << 9
	b.collision_mask = 0
	var cs := CollisionShape3D.new()
	var sh := mi.mesh.create_trimesh_shape()
	sh.backface_collision = true
	cs.shape = sh
	b.add_child(cs)
	mi.add_child(b)
	return b


func _run() -> void:
	var game := root.get_node("Game")
	var bad := 0
	var frames := 0
	var one := OS.get_environment("SQUAD")          # SQUAD=0, 1 or 2 checks just that one (run three at once to save time)
	for sq in (SQUADS if one == "" else [SQUADS[int(one)]]):
		game.unlocked = 2
		game.set_squad(sq[0], sq[1])
		var mission := 2 if OS.get_environment("MISSION") == "2" else 1       # MISSION=2 checks the Moon's carrier instead
		game.mission_id = mission
		change_scene_to_file("res://scenes/mission.tscn")
		await create_timer(0.2).timeout
		var ms: Node = current_scene
		var tw: Node3D = ms.intro.tower
		var movers: Array = []
		if mission == 2:
			for mi in ms.intro.site.find_children("*", "MeshInstance3D", true, false):
				if mi.mesh and mi.mesh.get_aabb().size.z > 100.0:
					movers.append(solid(mi))
		else:
			for p in tw.parts:
				solid(p)
			for c in tw.cradles:
				for n in [c.node] + c.clamps.map(func(q): return q.get_child(0)):
					movers.append(solid(n))
		var shapes: Array = []
		for s in ms.intro.ships:
			var ship: Node3D = ms.player_ship if s.is_player else s.node
			for mi in ship.find_children("*", "MeshInstance3D", true, false):
				var fx: bool = str(ship.get_path_to(mi)).contains("ShipFX")
				if mi.mesh and not fx and mi.is_visible_in_tree():
					shapes.append([ship.name + "/" + mi.name, mi, mi.mesh.create_convex_shape(true, true)])
		var q := PhysicsShapeQueryParameters3D.new()
		q.collision_mask = 1 << 9
		var space := ms.get_viewport().world_3d.direct_space_state as PhysicsDirectSpaceState3D
		var hits := {}
		while ms.in_intro:
			await physics_frame
			frames += 1
			for sh in shapes:
				if not is_instance_valid(sh[1]):
					continue
				q.shape = sh[2]
				q.transform = sh[1].global_transform.translated(Vector3(0, float(OS.get_environment("NUDGE")), 0))    # NUDGE=-1 proves the check can fail
				for h in space.intersect_shape(q, 4):
					var key: String = "%s in %s" % [sh[0], h.collider.get_parent().mesh.resource_name]
					if not hits.has(key):
						hits[key] = ms.intro.t
				# city buildings: is the ship inside the box of one?
				var at: Vector3 = sh[1].global_position
				for b in ms.wreck.near(at.z):
					if b.box.grow(1.5).has_point(at):
						hits["%s in building %s" % [sh[0], b.info.name]] = ms.intro.t
		print("squad %s: %d ship parts, %d moving parts of the site, %s" % [sq[0], shapes.size(), movers.size(), "nothing touched" if hits.is_empty() else "TOUCHED " + str(hits)])
		bad += hits.size()
	print("LAUNCH CHECK %s  (%d frames)" % ["PASSED" if bad == 0 else "FAILED", frames])
	quit(0 if bad == 0 else 1)
