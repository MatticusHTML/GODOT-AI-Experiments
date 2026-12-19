extends RefCounted
## Scripted input per demo for tests/look.gd.  Event format: [time_seconds, kind, args...]
## kinds: hold/release/tap <action> | key <KEY_*> | mouse x y | lmb/rmb/mmb true|false | wheel +1/-1 | call <method> | print
const PLANS := {
	"menu": {"len": 1.0, "shots": [0.8]},
	"ragdoll_2d": {"len": 8.0, "shots": [0.2, 2.0, 4.0, 5.5, 7.5], "events": [
		[0.5, "key", KEY_2], [2.2, "mouse", 420, 400], [2.3, "mouse", 700, 300], [2.4, "rmb", true], [2.45, "rmb", false],
		[3.0, "key", KEY_E], [4.0, "mouse", 900, 600], [4.1, "key", KEY_3], [4.3, "key", KEY_4], [5.0, "rmb", true], [5.05, "rmb", false],
		[6.0, "key", KEY_G], [7.0, "print"]]},
	"platformer": {"len": 7.0, "shots": [0.5, 1.4, 2.6, 4.0, 6.5], "events": [
		[0.3, "hold", "kin_right"], [1.0, "hold", "kin_jump"], [1.5, "release", "kin_jump"], [2.0, "tap", "kin_jump"], [3.2, "hold", "kin_jump"], [3.9, "release", "kin_jump"],
		[4.5, "tap", "kin_jump"], [5.2, "tap", "kin_jump"], [6.0, "release", "kin_right"], [6.3, "print"]]},
	"twin_stick": {"len": 6.0, "shots": [1.0, 2.5, 4.0, 5.8], "events": [
		[0.2, "mouse", 900, 300], [0.3, "hold", "kin_right"], [0.5, "lmb", true], [1.5, "mouse", 700, 500], [2.0, "tap", "kin_dash"], [3.0, "release", "kin_right"], [3.1, "hold", "kin_down"],
		[4.0, "mouse", 300, 200], [5.0, "release", "kin_down"], [5.5, "lmb", false], [5.7, "print"]]},
	"floaty": {"len": 6.0, "shots": [0.5, 1.8, 3.0, 5.5], "events": [
		[0.3, "hold", "kin_right"], [0.6, "tap", "kin_jump"], [1.4, "hold", "kin_jump"], [2.6, "release", "kin_jump"], [2.8, "tap", "kin_dash"], [4.0, "key", KEY_BRACKETRIGHT], [4.5, "tap", "kin_jump"], [5.4, "print"]]},
	"racer": {"len": 8.0, "shots": [1.0, 2.4, 3.2, 4.5, 6.0, 7.5], "events": [
		[0.2, "hold", "kin_up"], [0.7, "hold", "kin_right"], [1.3, "release", "kin_right"], [1.9, "hold", "kin_left"], [2.0, "hold", "kin_jump"], [3.0, "release", "kin_jump"], [3.1, "release", "kin_left"],
		[3.4, "hold", "kin_dash"], [4.4, "release", "kin_dash"], [4.6, "key", KEY_T], [4.8, "hold", "kin_left"], [5.0, "hold", "kin_jump"], [6.0, "release", "kin_jump"], [6.1, "release", "kin_left"], [7.5, "print"]]},
	"grapple": {"len": 8.0, "shots": [0.5, 1.6, 2.4, 3.2, 4.4, 6.0], "events": [
		[0.3, "mouse", 780, 52], [1.0, "lmb", true], [1.2, "hold", "kin_right"], [2.6, "release", "kin_right"], [3.0, "lmb", false], [3.3, "mouse", 1000, 60], [3.5, "lmb", true], [3.6, "hold", "kin_right"], [5.0, "lmb", false], [5.2, "release", "kin_right"], [7.5, "print"]]},
	"dash_wall": {"len": 9.0, "shots": [0.5, 1.6, 2.4, 3.6, 5.5, 8.0], "events": [
		[0.3, "hold", "kin_right"], [1.0, "hold", "kin_up"], [2.4, "release", "kin_up"], [2.5, "tap", "kin_jump"], [2.6, "release", "kin_right"], [3.0, "hold", "kin_right"], [3.5, "tap", "kin_dash"],
		[4.5, "release", "kin_right"], [5.0, "hold", "kin_left"], [5.2, "tap", "kin_dash"], [6.0, "release", "kin_left"], [8.5, "print"]]},
	"tank": {"len": 6.0, "shots": [1.0, 2.5, 4.0, 5.8], "events": [
		[0.2, "mouse", 900, 300], [0.3, "hold", "kin_up"], [2.0, "hold", "kin_right"], [2.4, "release", "kin_right"], [2.5, "lmb", true], [2.6, "lmb", false], [3.5, "lmb", true], [3.6, "lmb", false], [5.5, "print"]]},
	"rolling_ball": {"len": 10.0, "shots": [0.8, 2.5, 4.5, 6.5, 9.0], "events": [
		[0.3, "hold", "kin_up"], [1.5, "tap", "kin_jump"], [2.5, "tap", "kin_dash"], [5.0, "hold", "kin_left"], [5.3, "release", "kin_left"], [9.5, "print"]]},
	"hover": {"len": 10.0, "shots": [1.0, 3.0, 5.0, 7.0, 9.0], "events": [
		[1.0, "hold", "kin_up"], [3.0, "hold", "kin_right"], [4.0, "release", "kin_right"], [4.5, "hold", "kin_dash"], [5.5, "tap", "kin_jump"], [6.5, "release", "kin_dash"], [7.0, "hold", "kin_left"], [8.0, "release", "kin_left"], [9.5, "print"]]},
	"ragdoll_3d": {"len": 9.0, "shots": [0.3, 1.5, 3.0, 4.2, 5.5, 8.0], "events": [
		[0.5, "key", KEY_2], [2.0, "mouse", 640, 420], [2.05, "lmb", true], [2.6, "mouse", 900, 250], [3.1, "lmb", false], [3.5, "key", KEY_SPACE], [4.5, "key", KEY_E], [5.5, "key", KEY_3], [6.5, "key", KEY_SPACE], [8.5, "print"]]},
	"ragdoll_3d_lite": {"len": 5.0, "shots": [1.0, 3.0, 4.5], "events": []},
	"juice_lab": {"len": 6.0, "shots": [0.5, 1.15, 2.4, 4.3, 5.5], "events": [
		[0.3, "mouse", 500, 420], [1.0, "lmb", true], [1.02, "lmb", false], [1.6, "lmb", true], [1.62, "lmb", false], [2.0, "lmb", true], [2.02, "lmb", false], [2.5, "key", KEY_J],
		[3.0, "lmb", true], [3.02, "lmb", false], [3.4, "lmb", true], [3.42, "lmb", false], [3.8, "lmb", true], [3.82, "lmb", false], [4.0, "key", KEY_J], [4.2, "lmb", true], [4.22, "lmb", false], [5.0, "print"]]},
	"camera_lab": {"len": 8.0, "shots": [1.0, 3.0, 4.5, 6.0, 7.5], "events": [
		[0.3, "hold", "kin_right"], [1.0, "tap", "kin_jump"], [2.0, "key", KEY_4], [3.0, "tap", "kin_jump"], [4.0, "key", KEY_5], [4.5, "lmb", true], [4.52, "lmb", false], [5.0, "tap", "kin_jump"], [6.0, "key", KEY_1], [7.0, "key", KEY_3], [7.8, "print"]]},
	"style_lab": {"len": 7.2, "shots": [0.3, 0.8, 1.3, 1.8, 2.3, 2.8, 3.3, 3.8, 4.3, 4.8, 5.3, 5.8, 6.6], "events": [
		[1.00, "call", "set_style", 1],
		[1.50, "call", "set_style", 2],
		[2.00, "call", "set_style", 3],
		[2.50, "call", "set_style", 4],
		[3.00, "call", "set_style", 5],
		[3.50, "call", "set_style", 6],
		[4.00, "call", "set_style", 7],
		[4.50, "call", "set_style", 8],
		[5.00, "call", "set_style", 9],
		[5.50, "call", "set_style", 10],
		[6.00, "call", "set_style", 11],
		[6.3, "call", "set_gallery", true]]},
	"sprite_shaders": {"len": 8.0, "shots": [0.4, 0.7, 2.0, 3.5, 4.3, 5.35, 6.4, 7.5], "events": [
		[0.5, "key", KEY_RIGHT], [0.6, "key", KEY_SPACE], [1.5, "key", KEY_RIGHT], [1.6, "key", KEY_SPACE],
		[3.0, "call", "_select", 8], [3.1, "key", KEY_SPACE], [4.0, "call", "_select", 7], [4.1, "key", KEY_SPACE],
		[5.0, "call", "_select", 6], [5.05, "key", KEY_SPACE], [6.0, "call", "_select", 4], [6.1, "key", KEY_SPACE], [7.0, "call", "_select", 3], [7.8, "print"]]},
	"rig_view": {"len": 8.0, "shots": [0.4, 1.4, 2.6, 3.6, 4.5, 5.5, 6.6, 7.6], "events": [
		[1.0, "call", "play", "walk"], [2.2, "call", "play", "run"], [3.2, "call", "play", "punch"], [4.2, "call", "play", "crouch"], [5.2, "call", "play", "wave"], [6.2, "call", "turn", 60], [6.2, "call", "play", "idle"], [7.2, "call", "turn", 150], [7.9, "print"]]},
	"trail3d": {"len": 9.0, "shots": [1.0, 1.4, 1.7, 3.6, 4.4, 6.0, 7.4, 8.4], "events": [
		[1.1, "key", KEY_SPACE], [4.0, "key", KEY_2], [5.2, "key", KEY_SPACE], [6.4, "key", KEY_3], [6.5, "hold", "kin_up"], [6.9, "hold", "kin_left"], [7.8, "hold", "kin_jump"], [8.6, "print"]]},
	"trail3d_car": {"len": 7.0, "shots": [2.5, 4.0, 5.5, 6.8], "events": [
		[0.2, "key", KEY_3], [0.3, "call", "set_view", 0.3, -0.7, 14.0], [0.5, "hold", "kin_up"], [1.5, "hold", "kin_left"], [2.0, "hold", "kin_jump"], [4.5, "release", "kin_jump"], [5.0, "release", "kin_left"], [5.2, "hold", "kin_right"], [5.4, "hold", "kin_jump"], [6.9, "print"]]},
	"anim_curves": {"len": 6.0, "shots": [1.0, 2.2, 3.4, 5.0], "events": [
		[1.5, "key", KEY_RIGHT], [2.6, "key", KEY_RIGHT], [3.0, "mouse", 380, 200], [3.05, "lmb", true], [3.2, "mouse", 380, 500], [3.3, "lmb", false], [5.5, "print"]]},
	"anim_curves_sets": {"len": 2.0, "shots": [0.5, 0.7, 0.9, 1.1, 1.3, 1.5], "events": [
		[0.4, "call", "_load_set", 0], [0.6, "call", "_load_set", 1], [0.8, "call", "_load_set", 2], [1.0, "call", "_load_set", 3], [1.2, "call", "_load_set", 4], [1.4, "call", "_load_set", 5]]},
	"contact_shadows": {"len": 4.0, "shots": [0.5, 2.2, 3.6], "events": [
		[1.0, "key", KEY_B], [2.5, "key", KEY_B], [3.8, "print"]]},
	"retro_ps1": {"len": 6.0, "shots": [0.8, 1.8, 2.8, 3.8, 4.8, 5.8], "events": [
		[1.0, "key", KEY_2], [2.0, "key", KEY_3], [3.0, "key", KEY_4], [4.0, "key", KEY_5], [4.2, "key", KEY_1], [5.0, "key", KEY_1], [5.5, "print"]]},
	"jolt_physics": {"len": 8.0, "shots": [1.0, 3.2, 5.0, 7.5], "events": [
		[1.5, "key", KEY_SPACE], [2.0, "key", KEY_SPACE], [2.5, "key", KEY_SPACE], [3.5, "key", KEY_W], [5.2, "key", KEY_B], [7.7, "print"]]},
	"anim_observers": {"len": 9.0, "shots": [0.6, 1.6, 2.6, 3.6, 5.0, 6.4, 8.4], "events": [
		[1.0, "hold", "kin_up"], [2.8, "key", KEY_SPACE], [4.0, "release", "kin_up"], [4.3, "key", KEY_C], [5.5, "key", KEY_SPACE], [6.5, "key", KEY_C], [7.0, "hold", "kin_up"], [7.1, "key", KEY_SHIFT], [8.6, "print"]]},
	"bone_scale": {"len": 6.0, "shots": [0.6, 1.8, 3.2, 4.6, 5.8], "events": [
		[1.0, "key", KEY_E], [1.05, "key", KEY_E], [1.1, "key", KEY_E], [2.0, "key", KEY_2], [2.05, "key", KEY_Q], [2.1, "key", KEY_Q], [3.0, "key", KEY_4], [3.05, "key", KEY_E], [3.1, "key", KEY_E], [4.0, "key", KEY_9], [5.5, "print"]]},
	"ik_playground": {"len": 8.0, "shots": [0.6, 2.0, 3.2, 5.2, 6.6, 7.6], "events": [
		[0.9, "call", "set_target", 0, 0.5, 1.8, 0.5], [0.9, "call", "set_target", 1, -0.5, 0.8, 0.7], [0.9, "call", "set_target", 2, 1.3, 0.3, -0.7], [0.9, "call", "set_target", 3, -1.6, 1.9, 1.2],
		[2.6, "call", "set_target", 0, 0.9, 1.0, 0.9], [2.6, "call", "set_target", 3, 1.6, 1.4, 1.0], [2.6, "call", "set_target", 2, -1.0, 0.8, -0.8],
		[4.0, "key", KEY_C], [6.0, "key", KEY_I], [7.7, "print"]]},
	"ik_toggle": {"len": 3.0, "shots": [0.5, 1.0, 1.5, 2.0, 2.5], "events": [
		[0.4, "call", "set_target", 0, 0.5, 1.8, 0.5], [1.2, "key", KEY_I], [1.8, "key", KEY_I], [2.4, "key", KEY_I]]},
	"spring_bones": {"len": 9.0, "shots": [1.0, 2.5, 4.0, 5.5, 7.0, 8.5], "events": [
		[2.0, "key", KEY_1], [3.5, "key", KEY_BRACKETRIGHT], [3.55, "key", KEY_BRACKETRIGHT], [3.6, "key", KEY_BRACKETRIGHT], [4.6, "key", KEY_3], [6.0, "key", KEY_S], [8.0, "key", KEY_S], [8.8, "print"]]},
	"physical_ragdoll": {"len": 10.0, "shots": [0.8, 2.2, 3.4, 4.6, 6.2, 7.6, 9.2], "events": [
		[1.5, "key", KEY_SPACE], [4.5, "key", KEY_G], [5.5, "key", KEY_F], [8.0, "key", KEY_G], [8.4, "key", KEY_E], [9.6, "print"]]},
	"menu_builtin": {"len": 1.5, "shots": [1.2], "events": [[0.3, "call", "_apply_filter", "builtin"]]},
}
