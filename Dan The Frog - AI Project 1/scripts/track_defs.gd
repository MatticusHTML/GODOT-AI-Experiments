class_name TrackDefs
## The three race tracks. Edit these lists to redesign a track!
## "theme" picks how the race looks: "city", "swamp" or "space".
##
##   ["S", 120]      = a straight, 120 meters long
##   ["T", 90, 60]   = turn RIGHT 90 degrees with a 60 meter radius
##   ["T", -90, 60]  = turn LEFT 90 degrees (smaller radius = tighter corner)
##
## Tip: keep the running total of the angles between about -90 and +90,
## otherwise the track can curl back and cross over itself.

const LEVELS := [
	{
		"name": "Neon Harbor",
		"theme": "city",
		"width": 18.0,
		"hills": 2.5,
		"rival_skill": 0.84,
		"color_a": Color("00e5ff"),
		"color_b": Color("ff2bd6"),
		"segments": [
			["S", 240], ["T", 60, 90], ["S", 80], ["T", -110, 80], ["S", 100],
			["T", 90, 70], ["S", 60], ["T", -70, 100], ["S", 150], ["T", 100, 65],
			["S", 70], ["T", -120, 75], ["S", 90], ["T", 80, 90], ["S", 50],
			["T", -50, 60], ["T", 70, 60], ["S", 120], ["T", -100, 70], ["S", 80],
			["T", 90, 80], ["S", 60], ["T", -90, 90], ["S", 110], ["T", -30, 90],
			["S", 80], ["T", 120, 80], ["S", 60], ["T", -130, 75], ["S", 90],
			["T", 90, 90], ["S", 120], ["T", -100, 85], ["S", 90], ["T", 120, 75],
			["S", 70], ["T", -140, 80], ["S", 130], ["T", 100, 70], ["S", 60],
			["T", -60, 90], ["S", 100], ["T", -50, 80], ["S", 80], ["T", 130, 80],
			# TODO(human): Design your own corner for race 1! Add a right turn and a
			# left turn of the same angle on the line below, with a straight between them.
			["S", 70], ["T", -90, 90], ["S", 220],
		],
	},
	{
		"name": "Ribbit Bayou",
		"theme": "swamp",
		"width": 16.5,
		"hills": 4.5,
		"rival_skill": 0.885,
		"color_a": Color("ff2bd6"),
		"color_b": Color("ff9f1c"),
		"segments": [
			["S", 230], ["T", -70, 70], ["S", 60], ["T", 130, 65], ["S", 70],
			["T", -140, 60], ["S", 50], ["T", 110, 55], ["S", 40], ["T", -60, 80],
			["S", 140], ["T", -50, 60], ["S", 40], ["T", 150, 58], ["S", 60],
			["T", -130, 55], ["S", 40], ["T", 90, 50], ["T", -90, 50], ["S", 80],
			["T", 140, 60], ["S", 60], ["T", -150, 65], ["S", 120], ["T", 80, 70],
			["S", 50], ["T", -80, 70], ["S", 40], ["T", 110, 60], ["S", 60],
			["T", -100, 70], ["S", 90], ["T", 130, 60], ["S", 70], ["T", -130, 58],
			["S", 100], ["T", 60, 80], ["S", 90], ["T", -120, 60], ["S", 60], ["T", 140, 55],
			["S", 50], ["T", -150, 60], ["S", 110], ["T", 120, 65], ["S", 40],
			["T", -60, 50], ["T", 80, 50], ["S", 70], ["T", -130, 58], ["S", 60],
			["T", 150, 60], ["S", 120], ["T", -140, 55], ["S", 50], ["T", 110, 60],
			["S", 80], ["T", -70, 70], ["S", 230],
		],
	},
	{
		"name": "Frogstar Highway",
		"theme": "space",
		"width": 15.5,
		"hills": 7.0,
		"rival_skill": 0.925,
		"color_a": Color("39ff14"),
		"color_b": Color("9d4dff"),
		"segments": [
			["S", 210], ["T", 80, 55], ["S", 40], ["T", -160, 48], ["S", 50],
			["T", 165, 46], ["S", 40], ["T", -160, 45], ["S", 90], ["T", 120, 50],
			["S", 30], ["T", -50, 45], ["T", 60, 45], ["S", 40], ["T", -135, 50],
			["S", 60], ["T", 150, 44], ["S", 30], ["T", -150, 44], ["S", 40],
			["T", 140, 48], ["S", 120], ["T", -90, 60], ["S", 30], ["T", -50, 42],
			["S", 40], ["T", 155, 45], ["S", 30], ["T", -160, 42], ["S", 50],
			["T", 160, 48], ["S", 40], ["T", -150, 50], ["S", 70], ["T", 100, 55],
			["S", 30], ["T", -100, 55], ["S", 40], ["T", 135, 46], ["S", 30],
			["T", -140, 46], ["S", 60], ["T", 150, 48], ["S", 40], ["T", -140, 50],
			["S", 80], ["T", 60, 60], ["S", 70], ["T", -150, 45], ["S", 40], ["T", 160, 44],
			["S", 30], ["T", -155, 46], ["S", 90], ["T", 130, 48], ["S", 30],
			["T", -70, 42], ["T", 75, 42], ["S", 50], ["T", -160, 45], ["S", 40],
			["T", 160, 43], ["S", 110], ["T", -140, 50], ["S", 30], ["T", 135, 44],
			["S", 40], ["T", -150, 46], ["S", 60], ["T", 155, 48], ["S", 30],
			["T", -160, 44], ["S", 50], ["T", 140, 50], ["S", 90], ["T", -70, 55],
			["S", 240],
		],
	},
]

## ===== Boost and Final Boss balance: every number you might want to change lives here =====
## How big a RIVAL's boost tank is, compared to the player's (races 1 to 3). 0.667 = two thirds of yours:
## a rival's full boost lasts two thirds as long and refills two thirds as fast.
const RIVAL_BOOST_SHARE := 0.667
## How big the Final Boss's boost tank is, compared to yours. 1.0 = exactly the same as the player's.
const BOSS_BOOST_SHARE := 1.0
## How many times the Final Boss stuns you in one boss race.
const STUNS_PER_RACE := 2
## How long each STUN lasts, in seconds. Your controls are ignored for this long.
const STUN_DURATION := 1.0
## When each stun may happen, as a share of the way to the finish line (0.25 = 25 % of the race). Each stun has its own
## window, so they are spaced apart: stun 1 picks a random moment in the first window, stun 2 in the second, then
## each waits for a safe stretch of road. (STUNS_PER_RACE uses this many windows: add a window to allow more stuns.)
const STUN_WINDOWS := [Vector2(0.25, 0.45), Vector2(0.55, 0.75)]
## It never happens in the first part of the race (0.15 = the opening 15 % is always safe)...
const STUN_NEVER_BEFORE := 0.15
## ...nor in the last part (0.85 = the final 15 % is always safe).
const STUN_NEVER_AFTER := 0.85
## At least this many seconds pass between the end of one stun and the start of the next.
const STUN_MIN_GAP := 15.0

## The bonus race against the Final Boss. It isn't one of the LEVELS above:
## you get to it from the FINAL CHALLENGER button after winning race 3.
const BOSS := {
	"name": "Final Boss Citadel",
	"theme": "citadel",
	"width": 15.5,
	"hills": 8.0,
	# >>> How good the Final Boss drives. Higher = harder. Race 3 is 0.925. <<<
	# Was 0.985 when his boost tank was a third of yours. With a full-size tank he is much stronger, so this was
	# lowered to 0.97, which gives the same fairness as before: a very good driver in a fast car beats him by about
	# 1 second, a mid car loses narrowly, a slow car loses clearly (measured with tests/balance_sim.gd).
	"rival_skill": 0.97,
	# >>> How much boost he gets, compared to you. Set by BOSS_BOOST_SHARE above (1.0 = the same as you). <<<
	"boss_boost_share": BOSS_BOOST_SHARE,
	"color_a": Color("ff1f3d"),
	"color_b": Color("ffb300"),
	"segments": [
		["S", 230], ["T", 63, 52], ["S", 90], ["T", -147, 48], ["S", 90],
		["T", 146, 47], ["S", 120], ["T", -124, 48], ["S", 30], ["T", 119, 49],
		["S", 90], ["T", -121, 43], ["S", 50], ["T", 123, 43], ["S", 40],
		["T", -140, 47], ["S", 30], ["T", 163, 51], ["S", 120], ["T", -151, 56],
		["S", 30], ["T", 149, 51], ["S", 40], ["T", -162, 50], ["S", 50],
		["T", 165, 56], ["S", 90], ["T", -149, 56], ["S", 90], ["T", 131, 46],
		["S", 40], ["T", -146, 51], ["S", 90], ["T", 150, 47], ["S", 50],
		["T", -145, 57], ["S", 60], ["T", 136, 52], ["S", 30], ["T", -120, 54],
		["S", 40], ["T", 126, 57], ["S", 40], ["T", -140, 51], ["S", 50],
		["T", 157, 47], ["S", 60], ["T", -153, 50], ["S", 60], ["T", 132, 49],
		["S", 90], ["T", -128, 47], ["S", 30], ["T", 134, 57], ["S", 50],
		["T", -123, 56], ["S", 120], ["T", 111, 50], ["S", 30], ["T", -126, 57],
		["S", 90], ["T", 133, 48], ["S", 90], ["T", -131, 51], ["S", 120],
		["T", 148, 54], ["S", 30], ["T", -157, 54], ["S", 60], ["T", 154, 47],
		["S", 90], ["T", -151, 50], ["S", 90], ["T", 144, 49], ["S", 120],
		["T", -144, 44], ["S", 60], ["S", 260],
	],
}
