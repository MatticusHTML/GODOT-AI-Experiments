extends Node3D
## Test scene: shows the code-built rig and cycles through its animations.
var rig: Rig3D
var cam: Camera3D
var names := ["idle", "walk", "run", "punch", "crouch", "wave"]
var t := 0.0
func _ready() -> void:
	Kit3D.environment(self)
	Kit3D.box(self, Vector3(20, 0.5, 20), Vector3(0, -0.25, 0), Color("#4a3fd0"))
	rig = Rig3D.build(self, {"tail": 5, "hair": true})
	cam = Camera3D.new()
	cam.position = Vector3(0, 1.2, 3.8)
	add_child(cam)
	cam.make_current()
	rig.player.play("idle")
func _process(dt: float) -> void:
	t += dt
	cam.look_at(Vector3(0, 0.95, 0))
func play(n: String) -> void:
	rig.player.play(n)
func turn(deg: float) -> void:
	rig.rotation.y = deg_to_rad(deg)
func debug_state() -> Dictionary:
	return {"bones": rig.skeleton.get_bone_count(), "anims": rig.player.get_animation_list(), "playing": rig.player.current_animation, "head_y": snappedf(rig.bone_global("head").y, 0.01)}
