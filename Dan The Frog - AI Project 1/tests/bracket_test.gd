extends SceneTree
## Checks the campaign "bracket": races 1, 2 and 3 each get their own three rivals.
##   godot --headless --path <project> -s tests/bracket_test.gd

var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, what: String) -> void:
	print(("  PASS  " if ok else "  FAIL  ") + what)
	if not ok:
		failures += 1


func ids_of(group: Array) -> Array:
	return group.map(func(c): return c.id)


func _run() -> void:
	await create_timer(0.4).timeout
	var game: Node = root.get_node("Game")
	var cars: Array = game.cars
	var limit: int = game.BRACKET_SPREAD_LIMIT

	print("--- 200 seeded campaigns")
	var repeats := 0
	var player_is_rival := 0
	var bad_groups := 0
	var worst_spread := 0
	var spread_total := 0
	var all_ids := {}
	var heaviest := 0
	var lightest := 999
	for n in 200:
		game.ai_seed = 5000 + n
		game.player_car = cars[n % cars.size()]
		game.start_campaign()
		var seen := {}
		for level in 3:
			var group: Array = game.rivals_for(level)
			if group.size() != 3:
				bad_groups += 1
			for c in group:
				if seen.has(c.id):
					repeats += 1
				seen[c.id] = true
				all_ids[c.id] = true
				if c.id == game.player_car.id:
					player_is_rival += 1
		if seen.size() != 9:
			repeats += 1
		var spread: int = game.bracket_spread(game.bracket)
		worst_spread = maxi(worst_spread, spread)
		spread_total += spread
		for g: Array in game.bracket:
			var total := 0
			for c in g:
				total += int(c.speed)
			heaviest = maxi(heaviest, total)
			lightest = mini(lightest, total)
	check(repeats == 0, "no driver appears twice in a campaign (9 different rivals each time; %d repeats)" % repeats)
	check(bad_groups == 0, "every race has exactly 3 rivals")
	check(player_is_rival == 0, "your own driver is never one of the rivals")
	check(worst_spread <= limit, "the three races are evenly matched: top-speed totals differ by at most %d (worst %d, average %.2f)" % [limit, worst_spread, spread_total / 200.0])
	print("INFO  group totals of the speed rating ranged from %d to %d over 200 campaigns (a group of three can total 15 to 30)" % [lightest, heaviest])
	check(all_ids.size() >= 24, "over many campaigns every driver gets to be a rival at some point (%d of 24)" % all_ids.size())

	print("--- the same seed gives the same bracket, a new campaign gives a new one")
	game.ai_seed = 777
	game.player_car = cars[0]
	game.start_campaign()
	var first: Array = game.bracket.map(ids_of)
	game.start_campaign()
	check(game.bracket.map(ids_of) == first, "same seed, same bracket (so the tests are repeatable)")
	game.ai_seed = -1   # real play: every campaign is random
	var changed := 0
	var last_nine: Array = []
	for n in 50:
		game.start_campaign()
		var nine: Array = []
		for g in game.bracket.map(ids_of):
			nine.append_array(g)
		var as_key := str(game.bracket.map(ids_of))
		if as_key != str(last_nine):
			changed += 1
		last_nine = game.bracket.map(ids_of)
	check(changed >= 49, "starting a new campaign re-rolls the rivals (%d of 50 were different)" % changed)

	print("--- retrying a race keeps the same rivals")
	game.ai_seed = 1234
	game.player_car = cars[3]
	game.start_campaign()
	game.boss_race = false
	var campaign: Array = game.bracket.map(ids_of)
	var kept := true
	for level in 3:
		var names: Array = []
		for attempt in 3:   # the race, then two retries: each is a brand-new race scene
			var race: Node = load("res://scenes/race.tscn").instantiate()
			game.level = level
			root.add_child(race)
			race.set_physics_process(false)
			var rivals: Array = race.cars.slice(1).map(func(c): return c.data.id)
			rivals.sort()
			names.append(rivals)
			race.free()
		var expected: Array = campaign[level].duplicate()
		expected.sort()
		if not (names[0] == expected and names[1] == expected and names[2] == expected):
			kept = false
			print("    race ", level + 1, " rivals changed: ", names, " expected ", expected)
	check(kept, "the cars lined up in races 1, 2 and 3 are the bracket's, and a retry has exactly the same ones")
	check(game.bracket.map(ids_of) == campaign, "retries did not change the bracket")

	print("--- the Boss race and Free Drive are untouched")
	game.boss_race = true
	var boss_race: Node = load("res://scenes/race.tscn").instantiate()
	root.add_child(boss_race)
	boss_race.set_physics_process(false)
	check(boss_race.cars.size() == 2 and boss_race.cars[1].data.id == "final_boss", "the Boss race is still you against him")
	boss_race.free()
	game.boss_race = false
	check(game.bracket.map(ids_of) == campaign, "the Boss race did not touch the bracket")
	check(game.pick_enemies(5).size() == 5, "Free Drive still picks its own random drivers")

	print("--- a different car means a new bracket")
	game.player_car = cars[10]
	var for_other: Array = game.rivals_for(0)
	check(game.bracket_for == cars[10].id and for_other.all(func(c): return c.id != cars[10].id), "changing car starts a fresh campaign without the new car in it")
	print("DONE, failures: ", failures)
	quit()
