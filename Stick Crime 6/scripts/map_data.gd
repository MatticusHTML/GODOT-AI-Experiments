class_name MapData
extends RefCounted
## The layout of the Keys: islands, roads, buildings, shops and who stands where. x = east, z = south (map up = -z).
## The world builder and the minimap both read this, so they always agree.

const TOP := 1.5          # height of the flat island tops
const SEA := -1.45        # the sea floor (the Keys are shallow: you can wade almost anywhere)

# name, centre (x, z), half-width, half-depth
const ISLANDS := [
	{"name": "Mango Key", "c": Vector2(0, 0), "rx": 175.0, "rz": 115.0},
	{"name": "Gator Key", "c": Vector2(440, -20), "rx": 115.0, "rz": 85.0},
	{"name": "Flamingo Key", "c": Vector2(-410, 30), "rx": 125.0, "rz": 80.0},
	{"name": "Pelican Sandbar", "c": Vector2(90, 245), "rx": 40.0, "rz": 22.0},
]

# bridges: from x to x along the highway (z = -20); the deck is a little wider than the road
const HIGHWAY_Z := -20.0
const BRIDGES := [Vector2(-322, -163), Vector2(163, 333)]

const ROADS := [
	[Vector2(-505, -20), Vector2(552, -20)],                         # Overseas Hwy
	[Vector2(-125, -20), Vector2(-125, 62), Vector2(125, 62), Vector2(125, -20)],   # Mango loop
	[Vector2(10, -20), Vector2(10, -92)],                            # Dock Rd
	[Vector2(430, -20), Vector2(430, 30), Vector2(482, 30)],         # Swamp Rd
	[Vector2(470, -20), Vector2(470, -38)],                          # Sheriff lot
	[Vector2(-410, -20), Vector2(-410, 60), Vector2(-470, 60)],      # Resort Dr
]
const ROAD_W := 9.0

# Traffic loops (right-hand lanes)
const LOOPS := [
	[Vector3(-122.8, 0, -17.8), Vector3(122.8, 0, -17.8), Vector3(122.8, 0, 59.8), Vector3(-122.8, 0, 59.8)],
	[Vector3(-490, 0, -17.8), Vector3(540, 0, -17.8), Vector3(545, 0, -20), Vector3(540, 0, -22.2), Vector3(-490, 0, -22.2), Vector3(-495, 0, -20)],
]

# Buildings. front = which way the door faces (n e s w). kind links to a shop or service.
const BUILDINGS := [
	{"id": "kwik", "name": "KWIK STICK", "pos": Vector2(-62, -50), "size": Vector3(18, 5, 11), "color": Color(0.95, 0.95, 0.92), "trim": Color(0.9, 0.15, 0.2), "front": "s"},
	{"id": "conch", "name": "ROSA'S CONCH SHACK", "pos": Vector2(45, -40), "size": Vector3(9, 3.6, 6), "color": Color(1.0, 0.75, 0.45), "trim": Color(0.2, 0.65, 0.6), "front": "s", "hut": true},
	{"id": "clinic", "name": "STICK KEYS CLINIC", "pos": Vector2(95, -52), "size": Vector3(16, 6, 12), "color": Color(0.92, 0.97, 1.0), "trim": Color(0.2, 0.5, 0.9), "front": "s"},
	{"id": "bait", "name": "EARL'S BAIT & TACKLE", "pos": Vector2(30, -95), "size": Vector3(12, 4.2, 9), "color": Color(0.55, 0.42, 0.3), "trim": Color(0.95, 0.85, 0.3), "front": "w", "hut": true},
	{"id": "gym", "name": "SWOLE SHOAL GYM", "pos": Vector2(-70, 36), "size": Vector3(20, 6, 12), "color": Color(0.3, 0.32, 0.36), "trim": Color(1.0, 0.85, 0.1), "front": "s"},
	{"id": "motel", "name": "RUSTY PELICAN MOTEL", "pos": Vector2(62, 34), "size": Vector3(28, 6.5, 10), "color": Color(0.98, 0.7, 0.75), "trim": Color(0.25, 0.75, 0.8), "front": "s"},
	{"id": "house1", "name": "", "pos": Vector2(-152, 22), "size": Vector3(10, 4.5, 9), "color": Color(0.6, 0.85, 0.8), "trim": Color(1, 1, 1), "front": "e"},
	{"id": "house2", "name": "", "pos": Vector2(152, 22), "size": Vector3(10, 4.5, 9), "color": Color(1.0, 0.9, 0.55), "trim": Color(1, 1, 1), "front": "w"},
	{"id": "house3", "name": "", "pos": Vector2(-20, 32), "size": Vector3(11, 4.5, 9), "color": Color(0.75, 0.7, 0.95), "trim": Color(1, 1, 1), "front": "s"},
	{"id": "house4", "name": "", "pos": Vector2(-110, -62), "size": Vector3(10, 4.5, 9), "color": Color(0.95, 0.6, 0.45), "trim": Color(1, 1, 1), "front": "s"},
	{"id": "house5", "name": "", "pos": Vector2(140, -45), "size": Vector3(9, 4.5, 9), "color": Color(0.55, 0.75, 0.95), "trim": Color(1, 1, 1), "front": "s"},
	{"id": "bar", "name": "THE SALTY STICK", "pos": Vector2(400, 15), "size": Vector3(14, 4.5, 11), "color": Color(0.45, 0.33, 0.24), "trim": Color(0.2, 0.9, 0.6), "front": "e", "hut": true},
	{"id": "trailer", "name": "GARY'S", "pos": Vector2(484, 50), "size": Vector3(12, 3.2, 4.5), "color": Color(0.85, 0.85, 0.8), "trim": Color(0.3, 0.6, 0.3), "front": "n"},
	{"id": "sheriff", "name": "SHERIFF", "pos": Vector2(470, -52), "size": Vector3(16, 5.5, 10), "color": Color(0.85, 0.8, 0.7), "trim": Color(0.15, 0.25, 0.55), "front": "s"},
	{"id": "resort", "name": "FLAMINGO RESORT", "pos": Vector2(-458, 84), "size": Vector3(32, 12, 14), "color": Color(1.0, 0.62, 0.7), "trim": Color(1, 1, 1), "front": "n"},
	{"id": "surf", "name": "SURF SHACK", "pos": Vector2(-375, 82), "size": Vector3(8, 3.5, 6), "color": Color(0.3, 0.75, 0.95), "trim": Color(1, 0.9, 0.3), "front": "s", "hut": true},
]

# Shops: what they sell. Effects: hunger/thirst/health added, stamina = energy boost seconds, drunk = seconds.
const SHOPS := {
	"kwik": {"title": "Kwik Stick", "keeper": "deb", "items": [
		{"name": "Water", "price": 2, "thirst": 30},
		{"name": "Soda", "price": 3, "thirst": 35, "hunger": 3},
		{"name": "Chips", "price": 4, "hunger": 20},
		{"name": "Hot Dog (risky)", "price": 6, "hunger": 38, "health": -3},
		{"name": "Blue Slushie", "price": 5, "thirst": 45, "stamina": 40},
		{"name": "Gator Juice energy drink", "price": 7, "thirst": 20, "stamina": 90},
		{"name": "Bandages", "price": 25, "health": 40},
	]},
	"conch": {"title": "Rosa's Conch Shack", "keeper": "rosa", "items": [
		{"name": "Conch Fritters", "price": 8, "hunger": 45},
		{"name": "Fish Taco", "price": 7, "hunger": 40},
		{"name": "Key Lime Pie", "price": 6, "hunger": 25, "health": 12},
		{"name": "Mango Smoothie", "price": 6, "thirst": 50, "hunger": 8},
		{"name": "Coconut Water", "price": 4, "thirst": 40},
	]},
	"bar": {"title": "The Salty Stick", "keeper": "lou", "items": [
		{"name": "Lemonade", "price": 3, "thirst": 40},
		{"name": "Beer", "price": 5, "thirst": 25, "drunk": 35},
		{"name": "Rum Runner", "price": 9, "thirst": 30, "drunk": 70},
		{"name": "Peanuts", "price": 2, "hunger": 12},
	]},
	"bait": {"title": "Earl's Bait & Tackle", "keeper": "earl", "items": [
		{"name": "Bamboo Staff", "price": 40, "weapon": "staff"},
		{"name": "Sword", "price": 120, "weapon": "sword"},
		{"name": "Pistol", "price": 250, "weapon": "pistol"},
		{"name": "Shotgun", "price": 450, "weapon": "shotgun"},
		{"name": "SMG", "price": 600, "weapon": "smg"},
		{"name": "Ammo (all guns)", "price": 40, "ammo": true},
		{"name": "Live Bait (worms)", "price": 1, "hunger": 2, "health": -1},
	]},
}

# The cast who stay at their spot. look keys: see Stickman.
const CAST := [
	{"id": "earl", "pos": Vector2(22, -95), "face": "w", "shop": "bait", "look": {"shirt": Color(0.35, 0.5, 0.3), "pants": Color(0.3, 0.3, 0.25), "hat": "bucket", "hat_color": Color(0.5, 0.55, 0.4), "beard": true, "hair_color": Color(0.8, 0.8, 0.78), "belly": true, "skin": Color(1.0, 0.85, 0.78)}},
	{"id": "deb", "pos": Vector2(-62, -42.5), "face": "s", "shop": "kwik", "look": {"shirt": Color(0.9, 0.15, 0.2), "pants": Color(0.2, 0.25, 0.45), "hair": "bun", "hair_color": Color(0.85, 0.4, 0.25), "glasses": true, "glasses_color": Color(0.7, 0.2, 0.5), "female": true, "belly": true, "extra": "apron"}},
	{"id": "tank", "pos": Vector2(-70, 46), "face": "s", "gym": true, "look": {"shirt": Color(0.95, 0.85, 0.1), "pants": Color(0.15, 0.15, 0.15), "hair": "buzz", "hair_color": Color(0.2, 0.12, 0.05), "size": 1.22, "headband": true, "hat": "headband", "hat_color": Color(0.9, 0.2, 0.2), "extra": "chain"}},
	{"id": "rosa", "pos": Vector2(45, -35.5), "face": "s", "shop": "conch", "look": {"shirt": Color(0.2, 0.65, 0.6), "pants": Color(0.95, 0.95, 0.9), "hair": "long", "hair_color": Color(0.12, 0.08, 0.05), "female": true, "extra": "apron", "skin": Color(0.95, 0.88, 0.8)}},
	{"id": "brandi", "pos": Vector2(-18, 100), "face": "n", "look": {"shirt": Color(1.0, 0.4, 0.7), "pants": Color(1.0, 0.4, 0.7), "hair": "high_pony", "hair_color": Color(0.98, 0.88, 0.5), "glasses": true, "glasses_color": Color(1, 0.3, 0.6), "female": true, "extra": "phone"}},
	{"id": "lou", "pos": Vector2(408.5, 15), "face": "e", "shop": "bar", "look": {"shirt": Color(0.95, 0.95, 0.95), "pants": Color(0.2, 0.25, 0.4), "hat": "cap", "hat_color": Color(0.15, 0.2, 0.4), "beard": true, "hair_color": Color(0.9, 0.9, 0.88), "skin": Color(1.0, 0.86, 0.78)}},
	{"id": "gary", "pos": Vector2(486, 41), "face": "n", "look": {"shirt": Color(0.4, 0.5, 0.25), "pants": Color(0.35, 0.3, 0.2), "hat": "cowboy", "hat_color": Color(0.45, 0.3, 0.15), "mustache": true, "hair_color": Color(0.35, 0.25, 0.15), "stripes": false}},
	{"id": "moon", "pos": Vector2(-374, 98), "face": "s", "look": {"shirt": Color(0.2, 0.7, 1.0), "pants": Color(1.0, 0.55, 0.1), "hair": "long", "hair_color": Color(0.95, 0.85, 0.5), "stripes": true}},
	{"id": "deputy", "pos": Vector2(462, -43), "face": "s", "look": {"shirt": Color(0.75, 0.68, 0.5), "pants": Color(0.2, 0.25, 0.2), "hat": "cop", "hat_color": Color(0.3, 0.3, 0.2), "glasses": true, "extra": "badge"}},
]

# Fun spots
const TOWELS := [Vector2(-40, 104), Vector2(-28, 106), Vector2(8, 104), Vector2(22, 107), Vector2(-420, 100), Vector2(-440, 98)]
const GYM_GEAR := [{"pos": Vector2(-80, 51), "kind": "bench"}, {"pos": Vector2(-60, 51), "kind": "bag"}, {"pos": Vector2(-90, 51), "kind": "bar"}]
const WALLETS := [Vector2(-140, 60), Vector2(150, -40), Vector2(380, -70), Vector2(-470, -10), Vector2(510, 20), Vector2(-90, -90)]
const CHEST := Vector2(95, 245)
const SPAWN := Vector3(62, TOP + 0.2, 48)
const CLINIC_DOOR := Vector3(95, TOP + 0.2, -42)


static func island_at(x: float, z: float, margin := 0.0) -> int:
	## Index of the island whose flat top holds (x, z), or -1 in the water.
	for i in ISLANDS.size():
		var isl: Dictionary = ISLANDS[i]
		var dx: float = (x - isl["c"].x) / (isl["rx"] - margin)
		var dz: float = (z - isl["c"].y) / (isl["rz"] - margin)
		if dx * dx + dz * dz <= 1.0:
			return i
	return -1


static func front_dir(f: String) -> Vector2:
	match f:
		"n":
			return Vector2(0, -1)
		"e":
			return Vector2(1, 0)
		"w":
			return Vector2(-1, 0)
	return Vector2(0, 1)


static func building(id: String) -> Dictionary:
	for b in BUILDINGS:
		if b["id"] == id:
			return b
	return {}
