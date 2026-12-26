class_name GameData
## All the numbers and names in one place. Tune the game here.

const ROUND_TIME := 180.0
const PREP_TIME := 60.0
const HACK_TIME := 9.0
const PLANT_TIME := 1.8          ## normal breach charge
const HARD_PLANT_TIME := 3.0     ## thermite charge
const REINFORCE_TIME := 3.5
const BOARD_TIME := 2.0
const SMASH_TIME := 1.3
const STUN_TIME := 2.0
const SIGHT_RANGE := 21.0
const SIGHT_ANGLE := 65.0        ## degrees to each side
const FEEL_RANGE := 2.2          ## you notice people this close, even behind you

## damage per bullet, seconds between shots, shots per burst, spread in degrees, bullets, reload seconds
const WEAPONS := {
	"rifle":   {"gun": "AK", "damage": 23, "gap": 0.11, "burst": 4, "spread": 2.7, "mag": 28, "reload": 2.3, "pellets": 1, "sound": "rifle"},
	"smg":     {"gun": "SMG", "damage": 17, "gap": 0.08, "burst": 6, "spread": 3.9, "mag": 30, "reload": 2.0, "pellets": 1, "sound": "smg"},
	"shotgun": {"gun": "Shotgun", "damage": 11, "gap": 0.85, "burst": 1, "spread": 6.5, "mag": 6, "reload": 2.8, "pellets": 8, "sound": "shotgun"},
	"marksman": {"gun": "Sniper_2", "damage": 54, "gap": 0.6, "burst": 1, "spread": 1.1, "mag": 10, "reload": 2.4, "pellets": 1, "sound": "marksman"},
	"pistol":  {"gun": "Pistol", "damage": 21, "gap": 0.24, "burst": 3, "spread": 3.0, "mag": 15, "reload": 1.5, "pellets": 1, "sound": "pistol"},
	"none":    {"gun": "", "damage": 0, "gap": 1.0, "burst": 1, "spread": 0.0, "mag": 0, "reload": 1.0, "pellets": 0, "sound": ""},
}

## Your five. Husk, Wren, Vault and Owl are the spec ops squad, Patch is a stand-in name.
const BLUE_TEAM := [
	{"name": "Wren", "job": "Leader", "model": "Soldier", "color": Color("3ec6ff"), "gun": "rifle", "hp": 100, "speed": 2.5,
		"attack": {"flash": 2, "charge": 1}, "defend": {"flash": 2, "reinforce": 2}},
	{"name": "Husk", "job": "Hard breacher", "model": "Hazmat", "color": Color("ff9a2e"), "gun": "smg", "hp": 110, "speed": 2.4,
		"attack": {"thermite": 2, "charge": 1}, "defend": {"mine": 2, "reinforce": 2}},
	{"name": "Vault", "job": "Shield", "model": "Soldier", "color": Color("b28bff"), "gun": "pistol", "hp": 130, "speed": 2.1, "shield": true,
		"attack": {"charge": 1}, "defend": {"reinforce": 2}},
	{"name": "Owl", "job": "Scout", "model": "Soldier", "color": Color("7dff8e"), "gun": "marksman", "hp": 90, "speed": 2.6, "goggles": true,
		"attack": {"drone": 1, "charge": 1}, "defend": {"drone": 1, "reinforce": 2}},
	{"name": "Patch", "job": "Medic", "model": "Soldier", "color": Color("ffe14d"), "gun": "shotgun", "hp": 100, "speed": 2.5,
		"attack": {"heal": 2, "charge": 1}, "defend": {"heal": 2, "reinforce": 2}},
]

## The AI's five. Placeholder names.
const RED_TEAM := [
	{"name": "Duke", "job": "Leader", "model": "Enemy", "color": Color("ff5a4a"), "gun": "rifle", "hp": 115, "speed": 2.4,
		"attack": {"flash": 2, "charge": 1}, "defend": {"flash": 1, "reinforce": 2}},
	{"name": "Brick", "job": "Hard breacher", "model": "Enemy", "color": Color("ff5a4a"), "gun": "shotgun", "hp": 125, "speed": 2.3,
		"attack": {"thermite": 2, "charge": 1}, "defend": {"mine": 1, "reinforce": 2}},
	{"name": "Snare", "job": "Trapper", "model": "Enemy", "color": Color("ff5a4a"), "gun": "smg", "hp": 115, "speed": 2.4,
		"attack": {"charge": 1}, "defend": {"mine": 2, "reinforce": 2}},
	{"name": "Crow", "job": "Marksman", "model": "Enemy", "color": Color("ff5a4a"), "gun": "marksman", "hp": 105, "speed": 2.4,
		"attack": {"drone": 1, "charge": 1}, "defend": {"reinforce": 2}},
	{"name": "Static", "job": "Roamer", "model": "Enemy", "color": Color("ff5a4a"), "gun": "smg", "hp": 115, "speed": 2.6,
		"attack": {"heal": 1, "charge": 1}, "defend": {"reinforce": 2}},
]

const DRONE := {"name": "Drone", "job": "Eyes on wheels", "model": "Drone", "color": Color("7dff8e"), "gun": "none", "hp": 1, "speed": 3.4, "drone": true,
	"attack": {}, "defend": {}}
