extends SceneTree
## Checks the boost sounds (scripts/boost_audio.gd): rivals and the Boss are 3D sounds on their own car, yours is centred,
## the simultaneous-sound cap, the per-car cooldown, and that the stun sting stays centred.

var failures := 0
var game: Node
const DT := 1.0 / 60.0


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, what: String) -> void:
	print(("  PASS  " if ok else "  FAIL  ") + what)
	if not ok:
		failures += 1


func new_race(boss: bool, seed_value: int) -> Node:
	seed(seed_value)
	game.ai_seed = seed_value
	game.player_car = game.cars[0]
	game.level = 0
	game.boss_race = boss
	var race: Node = load("res://scenes/race.tscn").instantiate()
	root.add_child(race)
	race.set_physics_process(false)
	return race


func boost_audio_of(car: Node) -> Node:
	for child in car.get_children():
		if child.get_script() != null and child.get_script().resource_path.ends_with("boost_audio.gd"):
			return child
	return null


func playing_sfx(stream_name: String) -> Array:
	var found := []
	for p in root.get_node("Sfx").players:
		if p.playing and p.stream != null and p.stream.resource_path.get_file().begins_with(stream_name):
			found.append(p)
	return found


func _run() -> void:
	await create_timer(0.4).timeout
	game = root.get_node("Game")
	var audio_script = load("res://scripts/boost_audio.gd")

	print("-- the numbers are named and sensible")
	check(audio_script.PLAYER_VOLUME_DB < -4.0, "your boost is quieter than the old -4 dB (now %.0f dB)" % audio_script.PLAYER_VOLUME_DB)
	check(audio_script.RIVAL_VOLUME_DB < audio_script.PLAYER_VOLUME_DB, "a rival's boost is quieter than yours")
	check(audio_script.BOSS_VOLUME_DB > audio_script.RIVAL_VOLUME_DB and audio_script.BOSS_VOLUME_DB < 0.0, "the Boss is louder than rivals, but never above the file's own level")
	check(audio_script.BOSS_MAX_DISTANCE > audio_script.RIVAL_MAX_DISTANCE and audio_script.MAX_RIVAL_SOUNDS >= 2, "he is heard from farther away; at least two rivals can be heard at once")

	print("-- who makes which sound")
	var race := new_race(false, 3)
	var mine := boost_audio_of(race.player)
	check(mine != null and mine.voice == null, "your car has no 3D boost sound (yours stays centred)")
	var rival := boost_audio_of(race.cars[1])
	check(rival != null and rival.voice is AudioStreamPlayer3D, "a rival's boost sound is a 3D player on their car")
	check(rival.voice.get_parent() == rival and rival.get_parent() == race.cars[1], "attached to that rival's car, so it moves with them")
	check(rival.voice.stream.resource_path.ends_with("boost.ogg") and is_equal_approx(rival.voice.volume_db, audio_script.RIVAL_VOLUME_DB), "it plays the normal boost sound at the rival volume")
	check(rival.voice.max_distance == audio_script.RIVAL_MAX_DISTANCE and rival.voice.unit_size == audio_script.RIVAL_UNIT_SIZE and rival.voice.max_db <= 0.0, "with distance fading and a cap on how loud it can get")
	check(rival.voice.attenuation_model == AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE, "volume falls with distance")
	check(race.camera.is_inside_tree() and race.camera.current, "the chase camera is the listener (left, right and distance work from it)")

	print("-- cooldown: one car can't stack sounds")
	var first: bool = rival.request_sound()
	var again: bool = rival.request_sound()
	check(first and not again, "the same car asked twice at once: one sound, not two")
	rival.clock += audio_script.RIVAL_COOLDOWN + 0.1
	rival.voice.stop()
	check(rival.request_sound(), "after the cooldown, it may sound again")
	rival.voice.stop()

	print("-- the cap on simultaneous rival sounds")
	for c in race.cars:
		var a := boost_audio_of(c)
		if a != null and a.voice != null:
			a.voice.stop()
			a.clock = 1000.0
			a.last_start = -100.0
	audio_script._playing.clear()
	# a fourth rival, placed in the world so we can control distances
	var extra = load("res://scripts/car.gd").new()
	extra.setup(game.cars[5], false)
	race.add_child(extra)
	var rivals: Array = [race.cars[1], race.cars[2], race.cars[3], extra]
	var camera_at: Vector3 = race.camera.global_position
	var distances := [90.0, 60.0, 30.0, 10.0]
	for i in 4:
		rivals[i].global_position = camera_at + Vector3(distances[i], 0, 0)
	var started := []
	for i in 4:  # the farthest asks first, the closest last
		var a := boost_audio_of(rivals[i])
		started.append(a.request_sound())
	var playing_now := rivals.map(func(c): return boost_audio_of(c)).filter(func(a): return a.voice.playing).size()
	check(playing_now <= audio_script.MAX_RIVAL_SOUNDS, "four rivals boosted at once: only %d sound (the cap is %d)" % [playing_now, audio_script.MAX_RIVAL_SOUNDS])
	check(boost_audio_of(rivals[3]).voice.playing, "the closest rival is always heard")
	check(not boost_audio_of(rivals[0]).voice.playing, "the farthest rival was dropped to make room")
	# a far car asking while two close ones are playing is refused
	for a in rivals.map(func(c): return boost_audio_of(c)):
		a.last_start = -100.0
	var far_again: bool = boost_audio_of(rivals[0]).request_sound()
	check(not far_again, "a far car can't push out two closer ones")
	extra.free()

	print("-- the Boss: his own roar, from his car")
	race.free()
	audio_script._playing.clear()
	await process_frame
	var br := new_race(true, 4)
	var boss_audio := boost_audio_of(br.cars[1])
	check(boss_audio != null and boss_audio.voice is AudioStreamPlayer3D, "the Boss's boost roar is a 3D sound on his car")
	check(boss_audio.voice.stream.resource_path.ends_with("boss_boost.ogg"), "it is the boss roar, not the normal boost sound")
	check(boss_audio.voice.volume_db > audio_script.RIVAL_VOLUME_DB and boss_audio.voice.max_distance > audio_script.RIVAL_MAX_DISTANCE, "louder and farther-reaching than a rival's")
	boss_audio.clock = 1000.0
	check(boss_audio.request_sound(), "he can always make his sound (he is not part of the rival cap)")
	check(not boss_audio.request_sound(), "but not twice in a row (his cooldown)")
	boss_audio.voice.stop()

	print("-- nothing can clip: a limiter sits on the master output")
	var has_limiter := false
	for i in AudioServer.get_bus_effect_count(0):
		var fx := AudioServer.get_bus_effect(0, i)
		if fx is AudioEffectHardLimiter and fx.ceiling_db <= -0.9:
			has_limiter = true
	check(has_limiter, "the master bus has a hard limiter with its ceiling at -1 dB or lower")

	print("-- your boost is centred, quieter, and can't spam")
	for p in root.get_node("Sfx").players:
		p.stop()
	audio_script._last_player_time = -10.0
	audio_script.play_player()
	var heard := playing_sfx("boost")
	check(heard.size() == 1 and not (heard[0] is AudioStreamPlayer3D), "one centred (non-3D) sound")
	check(heard.size() == 1 and is_equal_approx(heard[0].volume_db, audio_script.PLAYER_VOLUME_DB), "at the player volume (%.0f dB)" % audio_script.PLAYER_VOLUME_DB)
	audio_script.play_player()
	audio_script.play_player()
	check(playing_sfx("boost").size() == 1, "tapping the button again at once doesn't pile up sounds")

	print("-- the stun sting stays centred")
	for p in root.get_node("Sfx").players:
		p.stop()
	br.stun.trigger_at = 0.0
	for _i in 60 * 120:
		br.autopilot = br.autopilot if br.autopilot else load("res://scripts/rival_driver.gd").new(br.player, 0.97, 4)
		br._physics_process(DT)
		if br.stun.active:
			break
	check(br.stun.active, "the stun started")
	var sting := playing_sfx("boss_boost")
	check(sting.size() >= 1 and not (sting[0] is AudioStreamPlayer3D), "its sting is a centred sound")
	check(sting.size() >= 1 and is_equal_approx(sting[0].volume_db, load("res://scripts/boss_stun.gd").STING_DB), "mixed low (%.0f dB)" % load("res://scripts/boss_stun.gd").STING_DB)
	br.free()
	await process_frame

	print("-- Free Drive and the commercial's director still load and run")
	game.boss_race = false
	change_scene_to_file("res://scenes/free_drive.tscn")
	for _i in 120:
		await physics_frame
	check(current_scene != null and current_scene.get_script().resource_path.ends_with("free_drive.gd"), "Free Drive runs for 2 seconds with the new boost audio on every car")
	var director = load("res://commercial/director.gd")
	check(director != null and director.can_instantiate(), "the commercial's director script still compiles")

	print("DONE, failures: ", failures)
	quit()
