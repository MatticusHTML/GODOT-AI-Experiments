extends SceneTree
## Finds hitches: prints every frame that took longer than 40 ms and what changed in it.
var n := 0
var game
var last := 0
var was := {}
func _snap() -> Dictionary:
	return {"babies": game.babies.size(), "debris": game._debris.size(), "broken": game.broken, "nodes": Performance.get_monitor(Performance.OBJECT_NODE_COUNT), "t": snappedf(game.elapsed, .1), "states": game.babies.map(func(b): return b.state), "pipe": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_DRAW) + RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SURFACE) + RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_MESH) + RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SPECIALIZATION), "phys": snappedf(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000, .1), "proc": snappedf(Performance.get_monitor(Performance.TIME_PROCESS) * 1000, .1)}
func _process(_d: float) -> bool:
	n += 1
	if n == 1:
		var o = root.get_node("Options"); o.path = "user://test_options.cfg"; seed(5)
		var t := Time.get_ticks_msec(); game = load("res://scenes/game.tscn").instantiate(); game.save_path = "user://test.cfg"; root.add_child(game); print("LOAD ", Time.get_ticks_msec() - t, " ms"); return false
	if n == 3: game.intro_t = 0.02
	if n == 10: game.player.autopilot = true; game.elapsed = 52.0
	for m in game.alive_marbles(): if n > 3: m.safe = 1.0
	for b in game.babies: if b.state == 4: b.set_state(8)
	var now := Time.get_ticks_usec(); var s := _snap()
	if last > 0 and now - last > 40000 and n > 4: print("STALL %.0f ms  " % ((now - last) / 1000.0), was, "\n        -> ", s)
	last = now; was = s
	if game.elapsed > 85: print("DONE"); quit(); return true
	return false
