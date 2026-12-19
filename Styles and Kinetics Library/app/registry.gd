class_name DemoRegistry
extends RefCounted
## The list of demos shown in the menu. One entry per tile.
## Add a demo = add a line here + drop its scene/script in demos/. Nothing else.
##
## Fields: id (short name, also used by  -- --demo=<id>), title, cat, tagline, scene (a .tscn, or a .gd that
## extends Node), controls ([[key, what it does], ...]), icon (see Icons in menu.gd), dim ("2D"/"3D").
## Optional "node": the built-in Godot node or setting the demo is about (shown on the tile and in the controls card).

const CATS := [
	{"id": "ragdoll", "name": "RAGDOLL", "color": "#ff5d8f"},
	{"id": "move", "name": "MOVEMENT", "color": "#38e8ff"},
	{"id": "feel", "name": "GAME FEEL", "color": "#ffd23f"},
	{"id": "style", "name": "ART STYLES", "color": "#b57bff"},
	{"id": "builtin", "name": "GODOT 4.8 BUILT-INS", "color": "#7dff9b"},
]

# The demo the host should start (set by the menu, or by -- --demo=<id>).
static var pending_id := ""
static var arg_used := false

const DEMOS := [
	{
		"id": "ragdoll_2d", "title": "Ragdoll Sandbox", "cat": "ragdoll", "dim": "2D", "icon": "ragdoll",
		"tagline": "Grab, throw, shoot and blow up floppy buddies.",
		"scene": "res://demos/ragdoll/ragdoll_2d.tscn",
		"controls": [["Left mouse", "grab a limb, fling it"], ["Right mouse", "fire the cannon"], ["E", "explosion at the cursor"],
			["1  2  3  4", "ragdoll / ragdoll rain / crates / balls"], ["G", "flip gravity"], ["T", "slow motion"], ["C", "clear the room"]],
	},
	{
		"id": "ragdoll_3d", "title": "Ragdoll Arena 3D", "cat": "ragdoll", "dim": "3D", "icon": "ragdoll3d",
		"tagline": "Same chaos, now in 3D with joints and a cannon.",
		"scene": "res://demos/ragdoll/ragdoll_3d.tscn",
		"controls": [["Left mouse drag", "grab a limb and fling it"], ["Right mouse drag", "orbit the camera"], ["Wheel", "zoom"],
			["Space", "fire a cannonball"], ["E", "explosion in front of you"], ["1  2  3", "one dummy / rain of dummies / crates"], ["T", "slow motion"], ["C", "clear"]],
	},
	{
		"id": "platformer", "title": "Platformer Feel", "cat": "move", "dim": "2D", "icon": "platformer",
		"tagline": "Coyote time, jump buffering, variable jump and squash.",
		"scene": "res://demos/movement/platformer.tscn",
		"controls": [["A D / arrows", "run"], ["Space", "jump (hold = higher)"], ["T", "show / hide the timers"], ["Q", "toggle the forgiveness (coyote + buffer)"]],
	},
	{
		"id": "twin_stick", "title": "Twin-Stick", "cat": "move", "dim": "2D", "icon": "twin",
		"tagline": "Top-down move + aim with dash and juicy shots.",
		"scene": "res://demos/movement/twin_stick.tscn",
		"controls": [["WASD / left stick", "move"], ["Mouse / right stick", "aim"], ["Left mouse / J", "shoot (hold)"], ["Shift / Space", "dash"]],
	},
	{
		"id": "floaty", "title": "Low-G Floaty", "cat": "move", "dim": "2D", "icon": "floaty",
		"tagline": "Moon-style hops with long air time and air steering.",
		"scene": "res://demos/movement/floaty.tscn",
		"controls": [["A D / arrows", "steer (also in the air)"], ["Space", "hop; hold in the air to float"], ["Shift", "air boost"], ["[  ]", "less / more gravity"]],
	},
	{
		"id": "racer", "title": "Arcade Racer", "cat": "move", "dim": "2D", "icon": "racer",
		"tagline": "Snappy drifts, skid marks and a speed-zoom camera.",
		"scene": "res://demos/movement/racer.tscn",
		"controls": [["W / S", "gas / brake and reverse"], ["A D", "steer"], ["Space", "handbrake drift"], ["Shift", "boost"], ["T", "arcade vs realistic grip"]],
	},
	{
		"id": "grapple", "title": "Grapple Swing", "cat": "move", "dim": "2D", "icon": "grapple",
		"tagline": "Rope physics: swing, reel, release and fly.",
		"scene": "res://demos/movement/grapple.tscn",
		"controls": [["Left mouse", "shoot the grapple at the cursor"], ["Release", "let go (keeps your speed)"], ["A D", "pump the swing"], ["W / S", "reel in / out"], ["Space", "jump"]],
	},
	{
		"id": "dash_wall", "title": "Dash + Wall-Run", "cat": "move", "dim": "2D", "icon": "dash",
		"tagline": "Air dash, wall slide, wall jump and run up walls.",
		"scene": "res://demos/movement/dash_wall.tscn",
		"controls": [["A D", "run"], ["Space", "jump / wall jump"], ["Shift", "dash (8 ways, once per air time)"], ["Hold into a wall + W", "wall-run up"]],
	},
	{
		"id": "tank", "title": "Tank Controls", "cat": "move", "dim": "2D", "icon": "tank",
		"tagline": "Treads, a free turret, recoil and tracks in the dirt.",
		"scene": "res://demos/movement/tank.tscn",
		"controls": [["W / S", "drive forward / back"], ["A D", "turn the hull"], ["Mouse", "aim the turret"], ["Left mouse", "fire"]],
	},
	{
		"id": "rolling_ball", "title": "Rolling Ball", "cat": "move", "dim": "3D", "icon": "ball",
		"tagline": "A physics marble with a chase camera.",
		"scene": "res://demos/movement/rolling_ball.tscn",
		"controls": [["WASD / arrows", "roll (relative to the camera)"], ["Space", "jump"], ["Shift", "boost"], ["Right mouse drag / Q E", "turn the camera"]],
	},
	{
		"id": "hover", "title": "Hover Glider", "cat": "move", "dim": "3D", "icon": "hover",
		"tagline": "Spring-hover over bumpy ground with floaty drift.",
		"scene": "res://demos/movement/hover.tscn",
		"controls": [["W / S", "thrust / brake"], ["A D", "steer"], ["Space", "hop"], ["Shift", "boost"]],
	},
	{
		"id": "juice_lab", "title": "Juice Lab", "cat": "feel", "dim": "2D", "icon": "juice",
		"tagline": "Hit stop, shake, squash and sparks. Toggle each one.",
		"scene": "res://demos/juice/juice_lab.tscn",
		"controls": [["Left mouse / Space", "smack the dummy"], ["1 - 7", "toggle shake / hit stop / squash / sparks / flash / sound / zoom"], ["J", "ALL juice on / off"]],
	},
	{
		"id": "camera_lab", "title": "Camera Lab", "cat": "feel", "dim": "2D", "icon": "camera",
		"tagline": "Five follow cameras side by side in feel.",
		"scene": "res://demos/juice/camera_lab.tscn",
		"controls": [["A D / Space", "run and jump"], ["1 - 5", "locked / smooth / look-ahead / deadzone / speed-zoom"], ["Left mouse", "add screen shake"]],
	},
	{
		"id": "style_lab", "title": "Art Style Lab", "cat": "style", "dim": "3D", "icon": "styles",
		"tagline": "One scene, a dozen looks. Flip through or see them all.",
		"scene": "res://demos/styles/style_lab.tscn",
		"controls": [["Left / Right", "previous / next style"], ["G", "gallery: all styles at once"], ["Mouse drag", "orbit the scene"], ["Wheel", "zoom"], ["P", "pause the spin"]],
	},
	{
		"id": "sprite_shaders", "title": "Sprite Shaders", "cat": "style", "dim": "2D", "icon": "sprites",
		"tagline": "Outline, dissolve, hit flash, hologram and more.",
		"scene": "res://demos/styles/sprite_shaders.tscn",
		"controls": [["Left / Right", "previous / next effect"], ["Space", "trigger it (hit, dissolve)"], ["Mouse", "move the sprite"]],
	},
	{
		"id": "trail3d", "title": "Trail3D Ribbons", "cat": "builtin", "dim": "3D", "icon": "trail", "node": "Trail3D",
		"tagline": "Sword swipes, bolt trails and tire tracks with live settings.",
		"scene": "res://demos/builtin/trail3d.tscn",
		"controls": [["1  2  3", "sword swipe / projectiles / tire tracks"], ["Space", "swing or fire"], ["W A S D + Space", "drive the car (mode 3)"], ["Q E  Z X", "width / lifetime"], ["C V B N M", "limit mode / alignment / fade / taper / spacing"], ["Right mouse drag", "orbit"]],
	},
	{
		"id": "anim_curves", "title": "Makima vs Cubic", "cat": "builtin", "dim": "2D", "icon": "curves", "node": "INTERPOLATION_MAKIMA",
		"tagline": "Same keyframes, three curve types, measured overshoot.",
		"scene": "res://demos/builtin/anim_curves.tscn",
		"controls": [["Left / Right", "next / previous key set"], ["Drag a white dot", "move a keyframe"], ["Space", "pause"]],
	},
	{
		"id": "contact_shadows", "title": "Contact Shadows", "cat": "builtin", "dim": "3D", "icon": "shadow", "node": "Light3D contact shadows",
		"tagline": "Tiny details get crisp shadows where they touch. Off vs on.",
		"scene": "res://demos/builtin/contact_shadows.tscn",
		"controls": [["Mouse drag", "orbit the camera"], ["Wheel", "zoom"], ["[  ]", "contact shadow blur"], ["B", "exaggerate the shadow bias (floating shadows)"]],
	},
	{
		"id": "retro_ps1", "title": "Retro PS1 / N64", "cat": "builtin", "dim": "3D", "icon": "retro", "node": "SubViewport stretch_shrink",
		"tagline": "Low-res, vertex wobble, 15-bit color, fog. Toggle each trick.",
		"scene": "res://demos/builtin/retro_ps1.tscn",
		"controls": [["1", "resolution (cycles 4 / 8 / 1 / 2 shrink)"], ["2  3", "vertex snap / 15-bit color"], ["4  5  6", "fog / N64 blur / screen filter"]],
	},
	{
		"id": "jolt_physics", "title": "Jolt Physics", "cat": "builtin", "dim": "3D", "icon": "jolt", "node": "Physics Engine: Jolt Physics",
		"tagline": "Stable towers, no tunneling, chains and crowds. Live stats.",
		"scene": "res://demos/builtin/jolt_physics.tscn",
		"controls": [["Space", "fire a 70 m/s ball at a paper-thin wall"], ["W", "swing the wrecking ball into the tower"], ["B  C", "rain 60 balls / clear them"], ["Right mouse drag", "orbit"]],
	},
	{
		"id": "anim_observers", "title": "AnimTree Signals", "cat": "builtin", "dim": "3D", "icon": "tree", "node": "AnimationNodeObserver",
		"tagline": "One-shot, transition and blend-space events fire sounds and sparks.",
		"scene": "res://demos/builtin/anim_observers.tscn",
		"controls": [["W / Shift+W", "walk / run (the BlendSpace1D)"], ["C", "crouch / stand (Transition node)"], ["Space", "punch (OneShot node)"], ["Right mouse drag", "orbit"]],
	},
	{
		"id": "bone_scale", "title": "Bone Scaling", "cat": "builtin", "dim": "3D", "icon": "bones", "node": "BoneSpaceAdjuster3D",
		"tagline": "Change arm, leg, torso and head size live, three different ways.",
		"scene": "res://demos/builtin/bone_scale.tscn",
		"controls": [["1 - 4", "arms / legs / torso / head"], ["Q  E", "smaller / bigger"], ["0  9", "reset / silly preset"], ["Right mouse drag", "orbit"]],
	},
	{
		"id": "ik_playground", "title": "IK Playground", "cat": "builtin", "dim": "3D", "icon": "ik", "node": "TwoBoneIK3D FABRIK3D LookAt",
		"tagline": "Drag targets: arms, legs, a tail and the head follow.",
		"scene": "res://demos/builtin/ik_playground.tscn",
		"controls": [["Left mouse drag", "move a glowing target ball"], ["1 - 6", "pick: hands, tail, look-at, feet"], ["I", "IK on / off (compare with plain animation)"], ["C", "crouch, feet stay planted"], ["Right mouse drag", "orbit"]],
	},
	{
		"id": "spring_bones", "title": "Spring Bones", "cat": "builtin", "dim": "3D", "icon": "spring", "node": "SpringBoneSimulator3D",
		"tagline": "Hair and a tail that swing on their own. Wind and stiffness.",
		"scene": "res://demos/builtin/spring_bones.tscn",
		"controls": [["1  2  3", "floppy / normal / stiff"], ["[  ]", "wind"], ["S", "spring bones on / off"], ["W", "walk / run"], ["Right mouse drag", "orbit"]],
	},
	{
		"id": "physical_ragdoll", "title": "Bone Ragdoll", "cat": "builtin", "dim": "3D", "icon": "physbone", "node": "PhysicalBoneSimulator3D",
		"tagline": "A skinned character flips from animation to ragdoll and back.",
		"scene": "res://demos/builtin/physical_ragdoll.tscn",
		"controls": [["Space  E", "knock it down"], ["F", "fire a cannonball at it"], ["G", "get up (back to animation)"], ["Right mouse drag", "orbit"]],
	},
]

static func by_id(id: String) -> Dictionary:
	for d in DEMOS:
		if d["id"] == id:
			return d
	return {}

static func cat_color(cat_id: String) -> Color:
	for c in CATS:
		if c["id"] == cat_id:
			return Color(c["color"])
	return Color.WHITE
