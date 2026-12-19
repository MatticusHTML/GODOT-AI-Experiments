extends Node3D
## BONE SCALING: change limb lengths live. Three characters play the same walk; each is resized a different way:
##   LEFT    plain bone pose scale   (Skeleton3D.set_bone_pose_scale)       the bone AND everything below it scales: big arm => huge hand
##   MIDDLE  skin scale only         (Skeleton3D.set_bone_skin_scale)       only the mesh skinned to that bone changes shape; the joints do NOT move
##   RIGHT   skin scale + BoneSpaceAdjuster3D                                 the same skin scale, plus the new modifier node moves the child joints to follow,
##                                                                            so a longer upper arm really carries the forearm and hand with it, un-squashed
## Press 1-4 to pick which part to change, Q / E (or the arrows) to scale it, 0 to reset, R is "restart demo".
## Great for character creators, big/small power-ups, and fitting one animation set to many body shapes.
##
## NODE:  BoneSpaceAdjuster3D  (setting_size, set_bone_name, set_bone_scale, set_use_bone_skin_scale)  and  Skeleton3D.set_bone_skin_scale
## NEEDS: lib/rig3d.gd  lib/kit3d.gd  lib/kit.gd  lib/shake_camera_3d.gd  lib/synth.gd  lib/kin_input.gd

const GROUPS := [
	{"name": "ARMS (length)", "bones": ["upperarm.L", "upperarm.R", "forearm.L", "forearm.R"], "axis": Vector3(1, 0, 0)},
	{"name": "LEGS (length)", "bones": ["thigh.L", "thigh.R", "shin.L", "shin.R"], "axis": Vector3(0, 1, 0)},
	{"name": "TORSO (height)", "bones": ["spine", "chest"], "axis": Vector3(0, 1, 0)},
	{"name": "HEAD (size)", "bones": ["head"], "axis": Vector3(1, 1, 1)},
]
var rigs: Array[Rig3D] = []
var adjuster: BoneSpaceAdjuster3D
var orbit: Kit3D.Orbit
var hud: Label
var group := 0
var amounts := [1.0, 1.0, 1.0, 1.0]
var labels: Array[Label3D] = []

func _ready() -> void:
	KinInput.setup()
	Kit3D.stage(self, Color("#352a80"), 40.0)
	var titles := ["bone POSE scale\n(children scale too)", "SKIN scale only\n(joints stay put)", "skin scale + BoneSpaceAdjuster3D\n(joints follow, children unsquashed)"]
	for i in 3:
		var r := Rig3D.build(self)
		r.position = Vector3((i - 1) * 2.5, 0, 0)
		r.player.play("walk")
		rigs.append(r)
		var l := Label3D.new()
		l.text = titles[i]
		l.font_size = 30
		l.pixel_size = 0.0045
		l.position = r.position + Vector3(0, 2.35, 0)
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.outline_size = 12
		add_child(l)
		labels.append(l)
	# the third rig gets the modifier node
	adjuster = BoneSpaceAdjuster3D.new()
	adjuster.name = "BoneSpaceAdjuster3D"
	adjuster.use_bone_skin_scale_for_all_bones = true
	rigs[2].skeleton.add_child(adjuster)
	orbit = Kit3D.orbit(self, Vector3(0, 1.0, 0), 8.0, 0.25, -0.12)
	hud = Kit.hud_label(self, Vector2(18, 14), 16)
	_apply()

func _apply() -> void:
	# A: plain pose scale on every bone of the group
	var a := rigs[0].skeleton
	var b := rigs[1].skeleton
	a.reset_bone_poses()
	b.reset_bone_poses(true)
	for gi in GROUPS.size():
		var s: float = amounts[gi]
		var axis: Vector3 = GROUPS[gi]["axis"]
		var v := Vector3.ONE + axis * (s - 1.0)
		for bn in GROUPS[gi]["bones"]:
			a.set_bone_pose_scale(a.find_bone(bn), v)
			b.set_bone_skin_scale(b.find_bone(bn), v)
	# C: the same skin scale as B; the BoneSpaceAdjuster3D (use_bone_skin_scale_for_all_bones = true, the default)
	# then moves the child joints so they follow the stretched bones.
	var c := rigs[2].skeleton
	c.reset_bone_poses(true)
	for gi in GROUPS.size():
		var s2: float = amounts[gi]
		var axis2: Vector3 = GROUPS[gi]["axis"]
		for bn in GROUPS[gi]["bones"]:
			c.set_bone_skin_scale(c.find_bone(bn), Vector3.ONE + axis2 * (s2 - 1.0))

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo:
		match e.keycode:
			KEY_1: group = 0
			KEY_2: group = 1
			KEY_3: group = 2
			KEY_4: group = 3
			KEY_Q, KEY_LEFT: amounts[group] = maxf(0.4, amounts[group] - 0.2)
			KEY_E, KEY_RIGHT: amounts[group] = minf(3.0, amounts[group] + 0.2)
			KEY_0: amounts = [1.0, 1.0, 1.0, 1.0]
			KEY_9: amounts = [2.0, 0.6, 1.4, 1.8]
		_apply()
		Synth.play(self, "tick", -6.0)

func _process(_dt: float) -> void:
	var lines := PackedStringArray()
	for i in GROUPS.size():
		lines.append("%s %d  %-16s x%.1f" % [">" if i == group else " ", i + 1, GROUPS[i]["name"], amounts[i]])
	lines.append("")
	lines.append("1-4 pick   Q / E change   0 reset   9 silly preset")
	hud.text = "\n".join(lines)

func debug_state() -> Dictionary:
	var out := {"group": group, "amounts": amounts.duplicate()}
	var hand := []
	for r in rigs:
		hand.append(snappedf(r.bone_global("hand.L").distance_to(r.bone_global("upperarm.L")), 0.01))
	out["shoulder_to_hand"] = hand
	out["adjuster_all_bones"] = adjuster.use_bone_skin_scale_for_all_bones
	return out
