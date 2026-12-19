extends Node3D
## IK PLAYGROUND. Inverse kinematics = you say where the hand (or foot, or tail tip) should GO, and the bones bend to get there.
## Godot 4.8 has these built in as modifier nodes that sit under a Skeleton3D:
##   TwoBoneIK3D     arms and legs: root bone, middle bone (elbow/knee), end bone, a target node and a "pole" node that points the elbow/knee
##   FABRIK3D        long chains: tails, tentacles, ropes, spine (it also has CCDIK3D and JacobianIK3D siblings)
##   LookAtModifier3D  turn one bone (the head) to look at a target, with angle limits and smooth blending
## Drag the glowing balls with the left mouse. Keys pick what you move. Everything is live.
##
## NODE:  TwoBoneIK3D, FABRIK3D, LookAtModifier3D  (all SkeletonModifier3D, children of the Skeleton3D)
## NEEDS: lib/rig3d.gd  lib/kit3d.gd  lib/kit.gd  lib/shake_camera_3d.gd  lib/synth.gd  lib/kin_input.gd

const TARGETS := [
	{"name": "left hand", "color": Color("#38e8ff"), "pos": Vector3(0.75, 1.2, 0.5)},
	{"name": "right hand", "color": Color("#ff5d8f"), "pos": Vector3(-0.75, 1.2, 0.5)},
	{"name": "tail tip", "color": Color("#ffd23f"), "pos": Vector3(0.0, 0.5, -1.2)},
	{"name": "look at", "color": Color("#7dff9b"), "pos": Vector3(0.0, 1.7, 2.0)},
	{"name": "left foot", "color": Color("#b57bff"), "pos": Vector3(0.1, 0.06, 0.0)},
	{"name": "right foot", "color": Color("#ff8a3d"), "pos": Vector3(-0.1, 0.06, 0.0)},
]
var rig: Rig3D
var orbit: Kit3D.Orbit
var targets: Array[Node3D] = []
var poles: Array[Node3D] = []
var ik_arms: TwoBoneIK3D
var ik_legs: TwoBoneIK3D
var fabrik: FABRIK3D
var look: LookAtModifier3D
var selected := 0
var dragging := false
var ik_on := true
var crouch := false
var hud: Label

func _ready() -> void:
	KinInput.setup()
	Kit3D.stage(self, Color("#352a80"), 40.0)
	rig = Rig3D.build(self, {"tail": 8})
	rig.player.play("idle")
	var sk := rig.skeleton
	# --- target and pole markers (plain Node3D in the scene; the IK nodes follow them)
	for i in TARGETS.size():
		var m := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.07
		sm.height = 0.14
		m.mesh = sm
		m.material_override = Kit3D.material(TARGETS[i]["color"], 2.5)
		m.position = TARGETS[i]["pos"]
		add_child(m)
		targets.append(m)
	for pp in [Vector3(1.2, 1.0, -1.0), Vector3(-1.2, 1.0, -1.0), Vector3(0.3, 0.5, 1.5), Vector3(-0.3, 0.5, 1.5)]:
		var n := Node3D.new()
		n.position = pp
		add_child(n)
		poles.append(n)
	# --- arms and legs: TwoBoneIK3D, four settings (index 0..3)
	ik_arms = TwoBoneIK3D.new()
	ik_arms.name = "ArmsIK"
	sk.add_child(ik_arms)
	ik_arms.setting_count = 4
	var spec := [["upperarm.L", "forearm.L", "hand.L", 0, 0], ["upperarm.R", "forearm.R", "hand.R", 1, 1], ["thigh.L", "shin.L", "foot.L", 4, 2], ["thigh.R", "shin.R", "foot.R", 5, 3]]
	for i in 4:
		var s: Array = spec[i]
		ik_arms.set_root_bone_name(i, s[0])
		ik_arms.set_middle_bone_name(i, s[1])
		ik_arms.set_end_bone_name(i, s[2])
		ik_arms.set_target_node(i, ik_arms.get_path_to(targets[s[3]]))
		ik_arms.set_pole_node(i, ik_arms.get_path_to(poles[s[4]]))
	# --- the tail: FABRIK3D from the first to the last tail bone toward the tail target
	fabrik = FABRIK3D.new()
	fabrik.name = "TailFABRIK"
	sk.add_child(fabrik)
	fabrik.setting_count = 1
	fabrik.set_root_bone_name(0, "tail1")
	fabrik.set_end_bone_name(0, "tail8")
	fabrik.set_target_node(0, fabrik.get_path_to(targets[2]))
	# --- head look-at
	look = LookAtModifier3D.new()
	look.name = "HeadLookAt"
	sk.add_child(look)
	look.bone_name = "head"
	look.target_node = look.get_path_to(targets[3])
	look.forward_axis = SkeletonModifier3D.BONE_AXIS_PLUS_Z
	look.primary_rotation_axis = Vector3.AXIS_Y
	look.use_angle_limitation = true
	look.primary_limit_angle = deg_to_rad(80.0)
	look.secondary_limit_angle = deg_to_rad(50.0)
	look.use_secondary_rotation = true
	look.duration = 0.15
	orbit = Kit3D.orbit(self, Vector3(0, 1.0, 0), 4.6, 0.45, -0.2)
	hud = Kit.hud_label(self, Vector2(18, 14), 15)
	_refresh()

func _refresh() -> void:
	for node in [ik_arms, fabrik, look]:
		(node as SkeletonModifier3D).active = ik_on
	for i in targets.size():
		var sc := 1.8 if i == selected else 1.0
		targets[i].scale = Vector3.ONE * sc

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo:
		match e.keycode:
			KEY_1: selected = 0
			KEY_2: selected = 1
			KEY_3: selected = 2
			KEY_4: selected = 3
			KEY_5: selected = 4
			KEY_6: selected = 5
			KEY_I:
				ik_on = not ik_on
			KEY_C:
				crouch = not crouch
				rig.player.play("crouch" if crouch else "idle", 0.3)
		_refresh()
		Synth.play(self, "tick", -6.0)
	elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		dragging = e.pressed
		if e.pressed:
			# pick the target nearest to the mouse ray
			var mp := Kit.screen_mouse(self)
			var cam := orbit.cam
			var best := -1
			var bd := 0.35
			for i in targets.size():
				var d := _ray_dist(cam.project_ray_origin(mp), cam.project_ray_normal(mp), targets[i].global_position)
				if d < bd:
					bd = d
					best = i
			if best >= 0:
				selected = best
				_refresh()

func _ray_dist(o: Vector3, d: Vector3, p: Vector3) -> float:
	var t := maxf(0.0, (p - o).dot(d))
	return (o + d * t).distance_to(p)

func _process(dt: float) -> void:
	if dragging:
		var mp := Kit.screen_mouse(self)
		var cam := orbit.cam
		var tgt := targets[selected]
		# move on a plane through the target facing the camera
		var o := cam.project_ray_origin(mp)
		var d := cam.project_ray_normal(mp)
		var n := -cam.global_transform.basis.z
		var denom := n.dot(d)
		if absf(denom) > 0.001:
			var t := n.dot(tgt.global_position - o) / denom
			var p := o + d * t
			p.y = maxf(p.y, 0.04)
			tgt.global_position = p
	hud.text = "selected: %s  (keys 1-6, or click a ball)      I: IK %s      C: crouch (feet stay planted)\nleft mouse drag: move the ball    right mouse drag: orbit\n\nTwoBoneIK3D: arms + legs    FABRIK3D: tail    LookAtModifier3D: head" % [TARGETS[selected]["name"], "ON" if ik_on else "off (plain animation)"]

func debug_state() -> Dictionary:
	var d := {}
	d["hand_L_to_target"] = snappedf(rig.bone_global("hand.L").distance_to(targets[0].global_position), 0.01)
	d["hand_R_to_target"] = snappedf(rig.bone_global("hand.R").distance_to(targets[1].global_position), 0.01)
	d["tail_tip_to_target"] = snappedf(rig.bone_global("tail8").distance_to(targets[2].global_position), 0.01)
	d["foot_L_to_target"] = snappedf(rig.bone_global("foot.L").distance_to(targets[4].global_position), 0.01)
	d["head_forward_dot"] = snappedf((rig.skeleton.global_transform.basis * rig.skeleton.get_bone_global_pose(rig.skeleton.find_bone("head")).basis * Vector3.BACK).normalized().dot((targets[3].global_position - rig.bone_global("head")).normalized()), 0.01)
	d["ik_on"] = ik_on
	return d

## For tests: move a target ball.
func set_target(i: int, x: float, y: float, z: float) -> void:
	targets[i].position = Vector3(x, y, z)
