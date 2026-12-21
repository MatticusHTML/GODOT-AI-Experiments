class_name Units
extends RefCounted
## The two enemy factions: the Vhorr Brood (Mission 1, Earth) and the Null Concord (Mission 2, the Moon).
## Every unit's Blender model, size and toughness. Models are in assets/enemies3d (built by tools/blender/alien_ships.py).
##
## kind:  air      flies at you in waves (behavior: swarm, wave, dive, heavy, sniper, mines, bomber)
##        carrier  big ship that parks ahead and launches swarmers until you kill it
##        chaser   gets on a wingman's tail
##        ground   land vehicle that drives across the ground and shoots up
##        turret   stands on the ground and shoots up
##        pillar   tall obstacle you have to fly around
##        gate     laser gate: fly through the gaps between the beams
##        boss     the end of the mission; its Core_* markers are the weak points
## aim_y: how high above its base a ground unit's gun sits (in model meters, before scale).

const FACTION_OF_MISSION := {1: "brood", 2: "null"}

const SPEAKER := {"brood": "vhorr", "null": "null"}

const SHOT_COLOR := {"brood": Color(0.6, 1.0, 0.2), "null": Color(1.0, 0.2, 0.2)}

const UNITS := {
	# ---------------------------------------------------------------- the Vhorr Brood
	"mite":        {"faction": "brood", "model": "Brood_Mite", "kind": "air", "behavior": "swarm", "scale": 2.03, "hp": 1, "radius": 2.4, "score": 1, "name": "Mite"},
	"gnasher":     {"faction": "brood", "model": "Brood_Gnasher", "kind": "air", "behavior": "wave", "scale": 1.45, "hp": 2, "radius": 3.8, "score": 1, "name": "Gnasher"},
	"spitter":     {"faction": "brood", "model": "Brood_Spitter", "kind": "air", "behavior": "heavy", "scale": 1.4, "hp": 3, "radius": 3.9, "score": 2, "name": "Spitter"},
	"needlewing":  {"faction": "brood", "model": "Brood_Needlewing", "kind": "air", "behavior": "dive", "scale": 1.26, "hp": 2, "radius": 3.9, "score": 2, "name": "Needlewing"},
	"ravager":     {"faction": "brood", "model": "Brood_Ravager", "kind": "air", "behavior": "heavy", "scale": 1.4, "hp": 6, "radius": 4.8, "score": 3, "name": "Ravager"},
	"sporecaster": {"faction": "brood", "model": "Brood_Sporecaster", "kind": "air", "behavior": "mines", "scale": 1.35, "hp": 4, "radius": 4.1, "score": 2, "name": "Sporecaster"},
	"gloomray":    {"faction": "brood", "model": "Brood_Gloomray", "kind": "air", "behavior": "bomber", "scale": 1.17, "hp": 6, "radius": 5.5, "score": 3, "name": "Gloomray"},
	"leech":       {"faction": "brood", "model": "Brood_Leech", "kind": "chaser", "scale": 1.17, "hp": 3, "radius": 3.4, "score": 2, "name": "Leech"},
	"broodmaw":    {"faction": "brood", "model": "Brood_Broodmaw", "kind": "carrier", "spawn": "mite", "scale": 1.5, "hp": 18, "radius": 8.2, "score": 8, "name": "Broodmaw"},
	"hive_tyrant": {"faction": "brood", "model": "Brood_HiveTyrant", "kind": "boss", "scale": 2.56, "core_hp": 14, "hover_y": 3.5, "name": "HIVE TYRANT"},
	"crawler":     {"faction": "brood", "model": "Brood_Crawler", "kind": "ground", "scale": 1.62, "hp": 5, "radius": 5.0, "score": 2, "aim_y": 3.6, "speed": 5.0, "name": "Crawler"},
	"burrower":    {"faction": "brood", "model": "Brood_Burrower", "kind": "ground", "scale": 1.62, "hp": 3, "radius": 4.5, "score": 2, "aim_y": 1.2, "speed": 11.0, "name": "Burrower"},
	"siege_grub":  {"faction": "brood", "model": "Brood_SiegeGrub", "kind": "ground", "scale": 1.62, "hp": 8, "radius": 6.0, "score": 3, "aim_y": 5.8, "speed": 2.5, "name": "Siege Grub"},
	"spore_tower": {"faction": "brood", "model": "Brood_SporeTower", "kind": "turret", "scale": 1.5, "hp": 3, "radius": 3.8, "score": 1, "aim_y": 6.3, "name": "Spore Tower"},
	"acid_geyser": {"faction": "brood", "model": "Brood_AcidGeyser", "kind": "turret", "scale": 1.56, "hp": 2, "radius": 3.8, "score": 1, "aim_y": 2.2, "name": "Acid Geyser"},
	"hive_spire":  {"faction": "brood", "model": "Brood_HiveSpire", "kind": "pillar", "scale": 1.3, "height": 13.0, "name": "Hive Spire"},
	# ---------------------------------------------------------------- the Null Concord
	"bit":         {"faction": "null", "model": "Null_Bit", "kind": "air", "behavior": "swarm", "scale": 2.16, "hp": 1, "radius": 2.4, "score": 1, "name": "Bit"},
	"cipher":      {"faction": "null", "model": "Null_Cipher", "kind": "air", "behavior": "wave", "scale": 1.82, "hp": 2, "radius": 3.6, "score": 1, "name": "Cipher"},
	"vector":      {"faction": "null", "model": "Null_Vector", "kind": "air", "behavior": "dive", "scale": 1.49, "hp": 2, "radius": 3.5, "score": 2, "name": "Vector"},
	"tessera":     {"faction": "null", "model": "Null_Tessera", "kind": "air", "behavior": "heavy", "scale": 1.54, "hp": 6, "radius": 4.2, "score": 3, "name": "Tessera"},
	"lattice":     {"faction": "null", "model": "Null_Lattice", "kind": "air", "behavior": "heavy", "scale": 1.4, "hp": 6, "radius": 5.6, "score": 3, "spread": true, "name": "Lattice"},
	"orbital":     {"faction": "null", "model": "Null_Orbital", "kind": "air", "behavior": "mines", "scale": 1.4, "hp": 4, "radius": 4.2, "score": 2, "name": "Orbital"},
	"apex":        {"faction": "null", "model": "Null_Apex", "kind": "air", "behavior": "bomber", "scale": 1.4, "hp": 5, "radius": 4.8, "score": 3, "name": "Apex"},
	"splitter":    {"faction": "null", "model": "Null_Splitter", "kind": "air", "behavior": "sniper", "scale": 1.4, "hp": 4, "radius": 4.2, "score": 3, "name": "Splitter"},
	"monolith":    {"faction": "null", "model": "Null_Monolith", "kind": "carrier", "spawn": "bit", "scale": 1.35, "hp": 18, "radius": 9.0, "score": 8, "name": "Monolith"},
	"arbiter":     {"faction": "null", "model": "Null_Arbiter", "kind": "boss", "scale": 2.3, "core_hp": 14, "hover_y": 8.0, "name": "THE ARBITER"},
	"sentinel":    {"faction": "null", "model": "Null_Sentinel", "kind": "ground", "scale": 1.62, "hp": 5, "radius": 4.8, "score": 2, "aim_y": 2.6, "speed": 6.0, "name": "Sentinel"},
	"tripod":      {"faction": "null", "model": "Null_Tripod", "kind": "ground", "scale": 1.5, "hp": 6, "radius": 4.2, "score": 3, "aim_y": 6.3, "speed": 3.0, "name": "Tripod"},
	"plough":      {"faction": "null", "model": "Null_Plough", "kind": "ground", "scale": 1.62, "hp": 3, "radius": 4.0, "score": 2, "aim_y": 0.8, "speed": 13.0, "name": "Plough"},
	"eye_turret":  {"faction": "null", "model": "Null_EyeTurret", "kind": "turret", "scale": 1.38, "hp": 4, "radius": 3.8, "score": 1, "aim_y": 8.4, "name": "Eye Turret"},
	"pylon":       {"faction": "null", "model": "Null_Pylon", "kind": "pillar", "scale": 1.3, "height": 10.0, "name": "Pylon"},
	"grid_gate":   {"faction": "null", "model": "Null_GridGate", "kind": "gate", "scale": 2.2, "bars": [1.4, 4.2, 7.0], "half_w": 5.5, "name": "Laser Gate"},
}

static var _cache: Dictionary = {}


static func info(id: String) -> Dictionary:
	return UNITS.get(id, {})


## The model file. variant "A" or "B" picks a remade test version if there is one (see ShipBuilder.ab_variant).
static func path(id: String, variant := "") -> String:
	return ShipBuilder.pick_model("res://assets/enemies3d/%s.glb" % UNITS[id].model, variant)


## The unit's model, scaled. face_player turns its nose toward +Z (toward the camera), which is how enemies fly at you.
static func build(id: String, face_player := true, variant := "") -> Node3D:
	var u: Dictionary = UNITS[id]
	var p := path(id, variant)
	if not _cache.has(p):
		_cache[p] = load(p)
	var root := Node3D.new()
	root.name = "Unit_" + id
	var model: Node3D = (_cache[p] as PackedScene).instantiate()
	model.scale = Vector3.ONE * float(u.scale)
	if face_player:
		# turn to face the camera, and flyers dip their nose a little so you see their backs, not a thin edge
		var tilt := 0.0
		if u.kind in ["air", "carrier"]:
			tilt = -0.38
		elif u.kind == "boss":
			tilt = -0.5
		model.rotation = Vector3(tilt, PI, 0.0)
	root.add_child(model)
	var fx := ShipBuilder.ShipFX.new()
	fx.name = "ShipFX"
	root.add_child(fx)
	fx.setup(model)
	return root


## World positions of a model's markers whose names start with prefix (Core_, Muzzle_...), as nodes.
static func markers(root: Node3D, prefix: String) -> Array:
	var out := []
	var stack: Array = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n.name.begins_with(prefix):
			out.append(n)
		stack.append_array(n.get_children())
	out.sort_custom(func(a, b): return str(a.name) < str(b.name))
	return out


static func of_faction(faction: String) -> Array:
	var out := []
	for id in UNITS:
		if UNITS[id].faction == faction:
			out.append(id)
	return out
