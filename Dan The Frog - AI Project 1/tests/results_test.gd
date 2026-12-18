extends SceneTree
# Tests that the results screen fills in finish times as cars cross the line.

var out := "C:/Users/Matthew/AppData/Local/Temp/claude/s/516599926442/scratchpad/shots/"
var failures := 0
var game: Node
var race: Node


func _initialize() -> void:
	seed(11)
	_run.call_deferred()


func frames(n: int) -> void:
	for i in n:
		await physics_frame


func shot(shot_name: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out + shot_name + ".png")


func check(ok: bool, what: String) -> void:
	print(("  PASS  " if ok else "  FAIL  ") + what)
	if not ok:
		failures += 1


func scene_is(script_file: String) -> bool:
	return current_scene != null and current_scene.get_script().resource_path.ends_with(script_file)


func press(text: String) -> bool:
	for b in current_scene.find_children("*", "Button", true, false):
		if b.text == text and not b.is_queued_for_deletion():
			b.pressed.emit()
			await frames(20)
			return true
	return false


func new_race() -> void:
	game.level = 0
	game.player_car = game.cars[12]
	var previous: int = current_scene.get_instance_id() if current_scene else 0
	change_scene_to_file("res://scenes/race.tscn")
	while current_scene == null or current_scene.get_instance_id() == previous:
		await process_frame
	await frames(5)
	race = current_scene


func drive_until_results(skill: float) -> void:
	race.autopilot = load("res://scripts/rival_driver.gd").new(race.player, skill)
	var n := 0
	while race.state != 2 and n < 60 * 400:
		await physics_frame
		n += 1
	await frames(2)


func wait_for_everyone() -> void:
	var n := 0
	while not race.cars.all(func(c): return c.finished) and n < 60 * 300:
		await physics_frame
		n += 1
	await frames(3)


func time_of(car: Node) -> String:
	return race.menu.rows[car].time.text


# Every row on screen must match the car's real state, in the right order.
func screen_is_correct() -> bool:
	var order: Array = race.standings()
	for i in order.size():
		var car = order[i]
		var parts: Dictionary = race.menu.rows[car]
		if parts.row.get_index() != i:
			return false
		var want_time: String = race.menu._time_text(car)
		var want_place: String = str(i + 1) if car.finished else "-"
		if parts.time.text != want_time or parts.place.text != want_place:
			return false
	return true


func _run() -> void:
	await frames(5)
	game = root.get_node("Game")

	print("-- player finishes 1st, rivals still racing")
	await new_race()
	await drive_until_results(0.99)
	check(race.standings()[0] == race.player, "player won")
	check(time_of(race.player).contains(":"), "player's time shows immediately")
	check(race.menu.rows[race.player].place.text == "1", "player's place shows immediately")
	var waiting: int = race.cars.filter(func(c): return time_of(c) == "RACING...").size()
	check(waiting > 0, "%d rival row(s) say RACING..." % waiting)
	await shot("10_rivals_racing")
	var seen := {}
	var always_right := true
	var n := 0
	while not race.cars.all(func(c): return c.finished) and n < 60 * 300:
		await physics_frame
		await process_frame
		n += 1
		if not screen_is_correct():
			always_right = false
		seen[race.cars.filter(func(c): return time_of(c) == "RACING...").size()] = true
	await frames(3)
	check(seen.size() > 1, "times filled in one by one while the screen was up %s" % [seen.keys()])
	check(always_right, "rows stayed in finishing order the whole time")
	check(race.cars.all(func(c): return time_of(c).contains(":")), "all four times are showing")
	check(race.menu.finished and race.standings()[0] == race.player, "winner did not change")
	var focused := root.gui_get_focus_owner()
	check(focused is Button and focused.text == "NEXT RACE", "NEXT RACE kept keyboard focus through the updates")
	await shot("11_all_times")

	print("-- leave with NEXT RACE before rivals finish")
	await new_race()
	await drive_until_results(0.99)
	check(race.cars.any(func(c): return not c.finished), "someone is still racing")
	check(await press("NEXT RACE"), "NEXT RACE can be pressed")
	check(scene_is("race.gd") and game.level == 1, "race 2 loaded")
	await frames(120)

	print("-- player loses, leaves with RETRY before everyone finishes")
	await new_race()
	await drive_until_results(0.45)
	check(not race.standings()[0].is_player, "a rival won")
	check(time_of(race.standings()[0]).contains(":"), "the rival's time shows right away")
	check(time_of(race.player) == "RACING...", "player still out on track says RACING...")
	check(await press("RETRY RACE"), "RETRY RACE can be pressed")
	check(scene_is("race.gd") and game.level == 0, "race 1 reloaded")
	await frames(120)

	print("-- player loses, leaves with MAIN MENU before everyone finishes")
	await new_race()
	await drive_until_results(0.45)
	check(await press("MAIN MENU"), "MAIN MENU can be pressed")
	check(scene_is("main_menu.gd"), "main menu loaded")
	await frames(120)

	print("-- player finishes 4th after all three rivals")
	await new_race()
	while race.state == 0:
		await physics_frame
	for i in range(1, 4):
		race.cars[i].finished = true
		race.cars[i].finish_time = 60.0 + i
	race.race_time = 70.0
	race.player.place(race.track, race.track.finish_index - 12, 0.0)
	race.player.speed = 60.0
	await drive_until_results(0.99)
	check(race.standings()[3] == race.player, "player is 4th")
	check(race.menu.rows[race.player].place.text == "4", "player's row says 4")
	check(race.cars.all(func(c): return time_of(c).contains(":")), "all four times show right away")
	check(screen_is_correct(), "rows are in finishing order")

	print("DONE, failures: ", failures)
	quit()
