extends Node3D
## ANIMATIONTREE OBSERVERS. A blend tree (BlendSpace1D for walk/run, a Transition node for stand/crouch, a OneShot for the
## punch) plays the character. The NEW part in 4.8: each of those nodes has an `observer` object that emits signals,
## so game code can react at exactly the right moment, with no polling and no animation-method-track tricks:
##   OneShot      -> started, fade_in_finished, fade_out_started, finished
##   Transition   -> state_started(state), state_finished(state)
##   BlendSpace   -> closest_point_changed(name)
## Below, the event log fills as they fire, and each one triggers a sound and a puff of sparks.
##
## NODE:  AnimationTree  +  AnimationNodeOneShot / AnimationNodeTransition / AnimationNodeBlendSpace1D
##        and an observer object you assign:  tree.set("parameters/<node>/observer", AnimationNodeObserverOneShot.new())
##        (also AnimationNodeObserverTransition, AnimationNodeObserverBlendSpace), then connect to its signals
## NEEDS: lib/rig3d.gd  lib/kit3d.gd  lib/kit.gd  lib/shake_camera_3d.gd  lib/synth.gd  lib/kin_input.gd

var rig: Rig3D
var tree: AnimationTree
var orbit: Kit3D.Orbit
var hud: Label
var log_label: Label
var log_lines: PackedStringArray = []
var speed := 0.0            # 0 idle, 0.5 walk, 1 run (what the BlendSpace1D reads)
var crouching := false
var events := {"punch_started": 0, "punch_finished": 0, "state_changes": 0, "zone_changes": 0}
var _ring: MeshInstance3D

func _ready() -> void:
	KinInput.setup()
	Kit3D.stage(self, Color("#352a80"), 40.0)
	rig = Rig3D.build(self)
	orbit = Kit3D.orbit(self, Vector3(0, 1.0, 0), 4.2, 0.45, -0.18)
	orbit.follow_speed = 6.0
	_build_tree()
	hud = Kit.hud_label(self, Vector2(18, 14), 15)
	log_label = Kit.hud_label(self, Vector2(820, 44), 15)
	# a floor ring that changes color with the blend-space zone, just to show the signal driving something visual
	_ring = MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.9
	tm.outer_radius = 1.05
	_ring.mesh = tm
	_ring.position.y = 0.02
	_ring.material_override = Kit3D.material(Color("#38e8ff"), 2.0)
	add_child(_ring)

func _build_tree() -> void:
	var bt := AnimationNodeBlendTree.new()
	# movement: idle <-> walk <-> run on a line
	var bs := AnimationNodeBlendSpace1D.new()
	bs.min_space = 0.0
	bs.max_space = 1.0
	for p in [["idle", 0.0], ["walk", 0.5], ["run", 1.0]]:
		var an := AnimationNodeAnimation.new()
		an.animation = p[0]
		bs.add_blend_point(an, p[1], -1, p[0])
	bt.add_node("move", bs)
	var crouch := AnimationNodeAnimation.new()
	crouch.animation = "crouch"
	bt.add_node("crouch_anim", crouch)
	# stance: stand (the blend space) or crouch
	var tr := AnimationNodeTransition.new()
	tr.input_count = 2
	tr.set_input_name(0, "stand")
	tr.set_input_name(1, "crouch")
	tr.xfade_time = 0.25
	bt.add_node("stance", tr)
	bt.connect_node("stance", 0, "move")
	bt.connect_node("stance", 1, "crouch_anim")
	# punch: a one-shot on top of whatever stance we are in
	var punch := AnimationNodeAnimation.new()
	punch.animation = "punch"
	bt.add_node("punch_anim", punch)
	var os := AnimationNodeOneShot.new()
	os.fadein_time = 0.08
	os.fadeout_time = 0.2
	bt.add_node("attack", os)
	bt.connect_node("attack", 0, "stance")
	bt.connect_node("attack", 1, "punch_anim")
	bt.connect_node("output", 0, "attack")
	tree = AnimationTree.new()
	tree.name = "AnimationTree"
	rig.add_child(tree)
	tree.tree_root = bt
	tree.anim_player = tree.get_path_to(rig.player)
	tree.active = true
	# An observer is a small object you put into the node's "observer" parameter. The node then reports its events to it.
	var o1 := AnimationNodeObserverOneShot.new()
	var o2 := AnimationNodeObserverTransition.new()
	var o3 := AnimationNodeObserverBlendSpace.new()
	tree.set("parameters/attack/observer", o1)
	tree.set("parameters/stance/observer", o2)
	tree.set("parameters/move/observer", o3)
	if o1:
		o1.connect("started", func(): _on_punch("started"))
		o1.connect("fade_in_finished", func(): _on_punch("fade_in_finished"))
		o1.connect("fade_out_started", func(): _on_punch("fade_out_started"))
		o1.connect("finished", func(): _on_punch("finished"))
	if o2:
		o2.connect("state_started", func(s): _on_state("state_started", s))
		o2.connect("state_finished", func(s): _on_state("state_finished", s))
	if o3:
		o3.connect("closest_point_changed", _on_zone)
	_log("observers connected: %s" % [[o1 != null, o2 != null, o3 != null]])

func _log(line: String) -> void:
	log_lines.append("%5.2f  %s" % [_sim_t, line])
	while log_lines.size() > 16:
		log_lines.remove_at(0)

var _sim_t := 0.0

func _on_punch(what: String) -> void:
	_log("OneShot.%s" % what)
	match what:
		"started":
			events["punch_started"] += 1
			Synth.play(self, "whoosh", -4.0, 1.3)
		"fade_in_finished":
			# the arm has fully taken over: this is where a hit would land
			var tip := rig.bone_global("hand.R")
			Kit3D.burst(self, tip, Color("#ffd23f"), 14, 4.0, 0.4, 0.08)
			Synth.play(self, "hit", -4.0)
			orbit.cam.add_trauma(0.25)
		"finished":
			events["punch_finished"] += 1

func _on_state(what: String, state: String) -> void:
	events["state_changes"] += 1
	_log("Transition.%s('%s')" % [what, state])
	if what == "state_started":
		Synth.play(self, "thud" if state == "crouch" else "boing", -6.0)
		Kit3D.burst(self, rig.position + Vector3(0, 0.1, 0), Color.WHITE, 10, 2.5, 0.4, 0.07, -1.0)

func _on_zone(point_name: String) -> void:
	events["zone_changes"] += 1
	_log("BlendSpace1D.closest_point_changed('%s')" % point_name)
	Synth.play(self, "tick", -6.0, 1.0 + ["idle", "walk", "run"].find(point_name) * 0.25)
	var col: Color = {"idle": Color("#38e8ff"), "walk": Color("#7dff9b"), "run": Color("#ff5d8f")}.get(point_name, Color.WHITE)
	(_ring.material_override as StandardMaterial3D).albedo_color = col
	(_ring.material_override as StandardMaterial3D).emission = col

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo:
		match e.keycode:
			KEY_SPACE:
				tree.set("parameters/attack/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)
			KEY_C:
				crouching = not crouching
				tree.set("parameters/stance/transition_request", "crouch" if crouching else "stand")

func _process(dt: float) -> void:
	_sim_t += dt
	var target := 0.0
	if Input.is_action_pressed("kin_up"):
		target = 1.0 if Input.is_key_pressed(KEY_SHIFT) else 0.5
	if crouching:
		target = 0.0
	speed = move_toward(speed, target, dt * 1.6)
	tree.set("parameters/move/blend_position", speed)
	hud.text = "BlendSpace1D position %.2f      stance: %s\n\nW: walk    Shift+W: run    C: crouch / stand    Space: punch\n\nObserver signals so far:  punches started %d / finished %d,  stance changes %d,  zone changes %d" % [
		speed, "CROUCH" if crouching else "stand", events["punch_started"], events["punch_finished"], events["state_changes"], events["zone_changes"]]
	log_label.text = "EVENT LOG (live signals)\n" + "\n".join(log_lines)

func debug_state() -> Dictionary:
	return {"events": events.duplicate(), "speed": snappedf(speed, 0.01), "log_tail": log_lines[-1] if log_lines.size() > 0 else "", "stance": tree.get("parameters/stance/current_state")}
