extends Node3D
## SPRING BONES. Hair, tails, capes, scarves and antennas that swing, lag and settle on their own, with no animation
## for them at all. SpringBoneSimulator3D takes a chain of bones (root to end) and simulates them like pendulums:
## stiffness pulls them back to the pose, drag slows them, gravity hangs them, external_force is wind.
## The character just walks in a circle; everything that wobbles is the simulator.
##
## NODE:  SpringBoneSimulator3D  (child of Skeleton3D; per chain: root_bone, end_bone, stiffness, drag, gravity, radius)
##        optional: SpringBoneCollisionSphere3D / Capsule3D / Plane3D so strands do not pass through the body
## NEEDS: lib/rig3d.gd  lib/kit3d.gd  lib/kit.gd  lib/shake_camera_3d.gd  lib/synth.gd  lib/kin_input.gd

const PRESETS := [
	{"name": "floppy", "stiffness": 0.15, "drag": 0.05, "gravity": 1.0},
	{"name": "normal", "stiffness": 0.6, "drag": 0.2, "gravity": 1.0},
	{"name": "stiff", "stiffness": 3.0, "drag": 0.5, "gravity": 0.3},
]
var rig: Rig3D
var sim: SpringBoneSimulator3D
var orbit: Kit3D.Orbit
var hud: Label
var preset := 1
var wind := 0.0
var spring_on := true
var t := 0.0
var _chains := 0

func _ready() -> void:
	KinInput.setup()
	Kit3D.stage(self, Color("#352a80"), 60.0)
	rig = Rig3D.build(self, {"tail": 7, "hair": true})
	rig.player.play("walk")
	sim = SpringBoneSimulator3D.new()
	sim.name = "SpringBones"
	rig.skeleton.add_child(sim)
	var chains := [["hairL1", "hairL3"], ["hairM1", "hairM3"], ["hairR1", "hairR3"], ["tail1", "tail7"]]
	sim.setting_count = chains.size()
	_chains = chains.size()
	for i in chains.size():
		sim.set_root_bone_name(i, chains[i][0])
		sim.set_end_bone_name(i, chains[i][1])
		sim.set_extend_end_bone(i, true)
		sim.set_end_bone_direction(i, SkeletonModifier3D.BONE_DIRECTION_FROM_PARENT)
		sim.set_end_bone_length(i, 0.12)
		sim.set_radius(i, 0.03)
		sim.set_rotation_axis(i, SkeletonModifier3D.ROTATION_AXIS_ALL)
		sim.set_gravity_direction(i, Vector3.DOWN if i < 3 else Vector3.DOWN * 0.3)
	_apply()
	orbit = Kit3D.orbit(self, Vector3(0, 1.0, 0), 4.2, 0.9, -0.2)
	orbit.follow_speed = 5.0
	hud = Kit.hud_label(self, Vector2(18, 14), 15)

func _apply() -> void:
	var p: Dictionary = PRESETS[preset]
	for i in _chains:
		sim.set_stiffness(i, p["stiffness"] * (0.6 if i == 3 else 1.0))
		sim.set_drag(i, p["drag"])
		sim.set_gravity(i, p["gravity"] * (0.4 if i == 3 else 1.0))
	sim.external_force = Vector3(wind, 0, 0)
	sim.active = spring_on

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo:
		match e.keycode:
			KEY_1: preset = 0
			KEY_2: preset = 1
			KEY_3: preset = 2
			KEY_BRACKETLEFT: wind = maxf(-6.0, wind - 1.0)
			KEY_BRACKETRIGHT: wind = minf(6.0, wind + 1.0)
			KEY_S: spring_on = not spring_on
			KEY_W:
				rig.player.play("run" if rig.player.current_animation == "walk" else "walk", 0.3)
		_apply()
		Synth.play(self, "tick", -6.0)

func _process(dt: float) -> void:
	t += dt
	# walk in a circle (the rig node moves, the skeleton just plays the walk loop in place)
	var a := t * 0.6
	rig.position = Vector3(cos(a) * 2.2, 0, sin(a) * 2.2)
	rig.rotation.y = -a + PI
	orbit.focus = rig.position + Vector3(0, 1.0, 0)
	hud.text = "spring bones: %s   (S)\npreset: %s  (1 floppy, 2 normal, 3 stiff)\nwind (external_force.x): %.0f   ( [ ] )\nW: walk / run" % ["ON" if spring_on else "off (rigid hair and tail)", PRESETS[preset]["name"], wind]

func debug_state() -> Dictionary:
	return {"preset": PRESETS[preset]["name"], "wind": wind, "spring_on": spring_on, "chains": _chains, "tail_tip": rig.bone_global("tail7").snapped(Vector3.ONE * 0.01), "anim": rig.player.current_animation}
