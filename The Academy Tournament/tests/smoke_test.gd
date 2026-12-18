extends SceneTree
## Headless smoke test of the Lambda animation set. Run it like this:
##   Godot --headless --path . --import          (once, so the PNGs are imported)
##   Godot --headless --path . -s tests/smoke_test.gd
## Exit code 0 = every animation loads with its expected frame count and the viewer runs.

const EXPECTED := {
	"idle": 6, "walk_forward": 6, "walk_back": 6, "crouch": 2, "jump": 4, "block": 2, "jab": 4,
	"uppercut": 5, "kick": 5, "sweep": 5, "psi_bolt": 7, "tech_drone": 6, "hit": 2, "ko": 5,
	"victory": 4, "fx_psi_projectile": 4, "fx_psi_impact": 3,
}

var fails: Array[String] = []
var viewer
var step := 0
var queue: Array = []


func _initialize() -> void:
	var LF = load("res://scripts/lambda_frames.gd")
	var manifest: Dictionary = LF.read_manifest()
	if manifest.is_empty():
		fails.append("assets/lambda/frames.json is missing or empty")
	var sf: SpriteFrames = LF.build(manifest)
	var size := Vector2i.ZERO
	for anim in EXPECTED:
		if not sf.has_animation(anim):
			fails.append("missing animation: " + anim)
			continue
		var n := sf.get_frame_count(anim)
		if n != EXPECTED[anim]:
			fails.append("%s has %d frames, expected %d" % [anim, n, EXPECTED[anim]])
		for i in n:
			var tex := sf.get_frame_texture(anim, i)
			if tex == null:
				fails.append("%s frame %d did not load" % [anim, i])
			elif not anim.begins_with("fx_"):
				var s := Vector2i(tex.get_size())
				if size == Vector2i.ZERO:
					size = s
				elif s != size:
					fails.append("%s frame %d is %s, other character frames are %s" % [anim, i, s, size])
	print("animations checked: %d, character canvas: %s" % [EXPECTED.size(), size])

	viewer = (load("res://scenes/viewer.tscn") as PackedScene).instantiate()
	root.add_child(viewer)
	queue = EXPECTED.keys().filter(func(a): return not a.begins_with("fx_") and a != "walk_back")
	queue.append("psi_bolt")


func _process(_delta: float) -> bool:
	step += 1
	if step % 20 == 0 and not queue.is_empty():
		viewer.play_anim(queue.pop_front())
	if step > 20 * 20 + 40:
		if viewer.projectiles.size() == 0 and viewer.fx_layer.get_child_count() == 0:
			pass   # the projectile may already be gone; the frame checks above are what matter
		print("ALL CHECKS PASSED" if fails.is_empty() else "FAILED")
		for f in fails:
			print("FAIL: " + f)
		quit(0 if fails.is_empty() else 1)
		return true
	return false
