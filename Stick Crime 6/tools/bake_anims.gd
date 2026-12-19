extends SceneTree
## Bakes the moves the game uses out of the Universal Animation Library packs (Quaternius, CC0).
##
## Reads the two pack files straight from the asset library (read only, nothing there is changed)
## and writes two small files into the game:
##   assets/anim/stick_rig.scn    the skeleton, without the finger bones a stickman doesn't need
##   assets/anim/stick_moves.res  only the clips the game plays, renamed to short names
## Run:  godot --headless --path <game> -s tools/bake_anims.gd
## with  ANIM_GLB = .../UAL1.glb   ANIM_GLB2 = .../UAL2.glb   (ANIM_GLB_RM = .../UAL1_RM.glb to print speeds)

# game name: [pack (0 or 1), clip name in the pack, loops]
const CLIPS := {
	# standing around
	"idle": [0, "Idle_Loop", true], "look": [0, "Idle_LookAround_Loop", true], "talk": [0, "Idle_Talking_Loop", true],
	"phone": [1, "Idle_TalkingPhone_Loop", true], "arms": [1, "Idle_FoldArms_Loop", true], "tired": [0, "Idle_Tired_Loop", true],
	"crouch": [0, "Crouch_Idle_Loop", true], "dance": [0, "Dance_Loop", true], "cry": [0, "Crying", true],
	# moving
	"walk": [0, "Walk_Loop", true], "jog": [0, "Jog_Fwd_Loop", true], "run": [0, "Sprint_Loop", true],
	"air": [0, "Jump_Loop", true], "swim": [0, "Swim_Fwd_Loop", true], "float": [0, "Swim_Idle_Loop", true],
	# sitting
	"sit": [0, "Sitting_Idle_Loop", true], "sit_talk": [0, "Sitting_Talking_Loop", true], "drive": [0, "Driving_Loop", true],
	# going down
	"dead": [0, "Death01", false], "dead2": [0, "Death02", false], "lie": [1, "IdleToLay", false], "knock": [1, "Hit_Knockback", false],
	# one-off moves for the upper body
	"punch_a": [0, "Punch_Jab", false], "punch_b": [0, "Punch_Cross", false], "kick": [0, "Kick", false],
	"sword_a": [1, "Sword_Regular_A", false], "sword_b": [1, "Sword_Regular_B", false], "sword_c": [1, "Sword_Regular_C", false],
	"staff_a": [1, "Sword_Heavy_A", false], "staff_b": [1, "Sword_Heavy_B", false],
	"shoot": [0, "Pistol_Shoot", false], "reload": [0, "Pistol_Reload", false],
	"hit_a": [0, "Hit_Chest", false], "hit_b": [0, "Hit_Head", false], "hit_c": [0, "Hit_Stomach", false],
	"drink": [0, "Drink", false], "eat": [1, "Consume", false], "use": [0, "Interact", false], "give": [0, "Counter_Give", false],
	"surprise": [1, "Surprise", false],
	# poses the arms hold
	"aim": [0, "Pistol_Aim_Neutral", true], "gun": [0, "Pistol_Idle_Loop", true], "blade": [0, "Sword_Idle", true],
}
const FINGERS := ["index", "middle", "pinky", "ring", "thumb"]
const KEEP_FINGER_ROOTS := ["thumb_01", "index_01", "middle_01", "pinky_01"]   # kept as fixed markers for placing hands and weapons


func _initialize() -> void:
	_run.call_deferred()


func find_type(n: Node, type: String) -> Node:
	if n.is_class(type):
		return n
	for c in n.get_children():
		var r := find_type(c, type)
		if r:
			return r
	return null


func load_pack(path: String) -> Node3D:
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	if doc.append_from_file(path, state) != OK:
		print("FAIL  could not read ", path)
		return null
	return doc.generate_scene(state) as Node3D


func keep_bone(name: String) -> bool:
	if name.ends_with("_leaf_l") or name.ends_with("_leaf_r") or name.contains("_leaf"):
		return false
	for f in FINGERS:
		if name.begins_with(f + "_"):
			for k in KEEP_FINGER_ROOTS:
				if name.begins_with(k):
					return true
			return false
	return true


func _run() -> void:
	var packs: Array = []
	for env in ["ANIM_GLB", "ANIM_GLB2"]:
		var p := load_pack(OS.get_environment(env))
		if p == null:
			quit(1)
			return
		packs.append(p)
	root.add_child(packs[0])
	var src := find_type(packs[0], "Skeleton3D") as Skeleton3D
	print("INFO  source skeleton: %d bones, node transform %s" % [src.get_bone_count(), src.global_transform])

	# the trimmed skeleton
	var sk := Skeleton3D.new()
	sk.name = "Skeleton3D"
	for i in src.get_bone_count():
		var bn := src.get_bone_name(i)
		if not keep_bone(bn):
			continue
		sk.add_bone(bn)
		var ni := sk.find_bone(bn)
		var parent := src.get_bone_parent(i)
		if parent >= 0:
			sk.set_bone_parent(ni, sk.find_bone(src.get_bone_name(parent)))
		sk.set_bone_rest(ni, src.get_bone_rest(i))
	sk.reset_bone_poses()
	print("INFO  kept %d bones" % sk.get_bone_count())
	var scene := PackedScene.new()
	scene.pack(sk)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://assets/anim"))
	var e1 := ResourceSaver.save(scene, "res://assets/anim/stick_rig.scn")

	# the clips
	var lib := AnimationLibrary.new()
	var animated := {}
	for game_name in CLIPS:
		var spec: Array = CLIPS[game_name]
		var ap := find_type(packs[spec[0]], "AnimationPlayer") as AnimationPlayer
		if not ap.has_animation(spec[1]):
			print("FAIL  no clip ", spec[1])
			continue
		var a := ap.get_animation(spec[1])
		var out := Animation.new()
		out.length = a.length
		out.loop_mode = Animation.LOOP_LINEAR if spec[2] else Animation.LOOP_NONE
		for t in a.get_track_count():
			var bone := String(a.track_get_path(t).get_concatenated_subnames())
			var type := a.track_get_type(t)
			if sk.find_bone(bone) < 0 or bone.contains("_01_"):
				continue
			if type == Animation.TYPE_POSITION_3D and bone != "pelvis":
				continue                      # only the hips move around; everything else just turns
			if type != Animation.TYPE_POSITION_3D and type != Animation.TYPE_ROTATION_3D:
				continue
			var nt := out.add_track(type)
			out.track_set_path(nt, NodePath("Skeleton3D:" + bone))
			for k in a.track_get_key_count(t):
				var time := a.track_get_key_time(t, k)
				if type == Animation.TYPE_POSITION_3D:
					out.position_track_insert_key(nt, time, a.track_get_key_value(t, k))
				else:
					out.rotation_track_insert_key(nt, time, a.track_get_key_value(t, k))
			animated[bone] = true
		lib.add_animation(game_name, out)
		print("INFO  %-9s %-24s %.2f s  %d tracks" % [game_name, spec[1], a.length, out.get_track_count()])
	var e2 := ResourceSaver.save(lib, "res://assets/anim/stick_moves.res", ResourceSaver.FLAG_COMPRESS)
	print("INFO  bones with moves: %d" % animated.size())

	# how fast the walk, jog and sprint really travel (from the root-motion copy), to match foot speed in game
	var rm_path := OS.get_environment("ANIM_GLB_RM")
	if rm_path != "":
		var rm := load_pack(rm_path)
		if rm:
			var ap2 := find_type(rm, "AnimationPlayer") as AnimationPlayer
			for clip in ["Walk_Loop", "Jog_Fwd_Loop", "Sprint_Loop"]:
				var a2 := ap2.get_animation(clip)
				for t in a2.get_track_count():
					if a2.track_get_type(t) == Animation.TYPE_POSITION_3D and String(a2.track_get_path(t).get_concatenated_subnames()) == "root":
						var n := a2.track_get_key_count(t)
						var d: Vector3 = a2.track_get_key_value(t, n - 1) - a2.track_get_key_value(t, 0)
						print("INFO  speed %-13s %.2f m in %.2f s = %.2f m/s" % [clip, d.length(), a2.length, d.length() / a2.length])
			rm.free()
	print("%s  saved rig (%d) and %d clips (%d)" % ["PASS" if e1 == OK and e2 == OK and lib.get_animation_list().size() == CLIPS.size() else "FAIL", e1, lib.get_animation_list().size(), e2])
	print("DONE")
	quit()
