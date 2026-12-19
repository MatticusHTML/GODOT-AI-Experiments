extends Node
## Autoload "Garage": car customisation, what is unlocked, and the saved look of every car.
##
## What it knows:
##   * which of the three campaign races you have won, and which bosses you have beaten (these unlock things)
##   * for every car in the roster, the look and tyres you picked (each car remembers its own setup)
## Everything it offers (colours, plates, rims, tyres, engine tiers, and what unlocks each) is listed in
## assets/data/garage.json, so adding a colour or a future boss's engine tier is a data change.
##
## Race code asks Garage.styled(car) for the player's car: that returns the car's data with the chosen look and
## tyres filled in. Rivals and the Boss are never styled.
##
## Saved to user://garage.json (versioned; missing or unknown fields are ignored, locked picks fall back to stock).
## The "Play Everything Unlocked.bat" launcher passes --unlock-all, which unlocks everything for that session only and
## keeps its saves in a separate file, so the real unlocks and looks are never touched. That flag only works when
## the game is started from the project (never in an exported game).

const DATA_PATH := "res://assets/data/garage.json"
const SAVE_VERSION := 1
const SAVE_PATH := "user://garage.json"
const SAVE_PATH_UNLOCK_ALL := "user://garage_everything_unlocked.json"
const UNLOCK_ALL_FLAG := "--unlock-all"
const RACE_COUNT := 3

## Which list in garage.json each option comes from.
const LISTS := {
	"body": "palette", "glow": "palette", "flame": "palette", "rim_color": "palette",
	"plate": "plate_styles", "rim": "rim_styles", "tire": "tires",
}
const COLOUR_KEYS := ["body", "glow", "flame", "rim_color"]   # these also offer "stock" (the car's own colour)
const DEFAULT_SETUP := {"body": "stock", "glow": "stock", "flame": "stock", "rim_color": "stock", "plate": "stock", "rim": "stock", "tire": "stock"}

var data: Dictionary = {}
var race_wins: Array = [false, false, false]    # races 1, 2, 3 of the campaign
var bosses_beaten: Array = []                   # boss ids, e.g. "final_boss"
var setups: Dictionary = {}                     # car id -> {body, glow, flame, rim_color, plate, rim, tire}
var unlock_all := false                         # true only in the "Everything Unlocked" launcher
var save_path := SAVE_PATH
var persist := true                             # tests switch this off so they never write a save


func _ready() -> void:
	data = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
	# The flag only works from the project (editor build), so it can never be triggered in a game sent to friends.
	unlock_all = OS.has_feature("editor") and UNLOCK_ALL_FLAG in OS.get_cmdline_user_args()
	if unlock_all:
		save_path = SAVE_PATH_UNLOCK_ALL
	load_save()


# ---------------------------------------------------------------------------------------------------
# What is unlocked
# ---------------------------------------------------------------------------------------------------

## Is something with this unlock rule available right now? Rules: {type: free}, {type: race, n: 1..3},
## {type: all_races}, {type: boss, id: "final_boss"}.
func is_unlocked(rule: Dictionary) -> bool:
	if unlock_all:
		return true
	match String(rule.get("type", "free")):
		"free":
			return true
		"race":
			return bool(race_wins[clampi(int(rule.n), 1, RACE_COUNT) - 1])
		"all_races":
			return race_wins.all(func(w): return w)
		"boss":
			return bosses_beaten.has(String(rule.id))
	return false


## The short hint shown on a locked item.
func hint_for(rule: Dictionary) -> String:
	match String(rule.get("type", "free")):
		"race":
			return "WIN RACE %d" % int(rule.n)
		"all_races":
			return "WIN ALL 3 RACES"
		"boss":
			return "BEAT THE %s" % boss_name(String(rule.id))
	return ""


func boss_name(boss_id: String) -> String:
	for b: Dictionary in data.engine.bosses:
		if b.id == boss_id:
			return String(b.name)
	return boss_id.to_upper()


## Every choice for one option, in display order. Colour options start with "stock" (the car's own colour).
func options(key: String) -> Array:
	var list: Array = data[LISTS[key]].duplicate()
	if key in COLOUR_KEYS:
		list.push_front({"id": "stock", "name": "STOCK", "unlock": {"type": "free"}})
	return list


func option(key: String, id: String) -> Dictionary:
	for o: Dictionary in options(key):
		if o.id == id:
			return o
	return {}


func record_race_win(level: int) -> void:
	if level >= 0 and level < RACE_COUNT and not race_wins[level]:
		race_wins[level] = true
		save()


func record_boss_win(boss_id: String) -> void:
	if not bosses_beaten.has(boss_id):
		bosses_beaten.append(boss_id)
		save()


## How many engine tiers you have: one per boss beaten (all of them in the "everything unlocked" launcher).
func engine_tier() -> int:
	if unlock_all:
		return data.engine.bosses.size()
	var tier := 0
	for b: Dictionary in data.engine.bosses:
		if bosses_beaten.has(b.id):
			tier += 1
	return tier


# ---------------------------------------------------------------------------------------------------
# A car's saved setup
# ---------------------------------------------------------------------------------------------------

## The setup for one car: every option as an id, with anything unknown or still locked replaced by "stock".
func setup_for(car_id: String) -> Dictionary:
	var saved: Dictionary = setups.get(car_id, {})
	var result := DEFAULT_SETUP.duplicate()
	for key: String in DEFAULT_SETUP:
		var id := String(saved.get(key, "stock"))
		var o := option(key, id)
		if not o.is_empty() and is_unlocked(o.unlock):
			result[key] = id
	return result


## Chooses an option for a car. Returns false (and changes nothing) if it doesn't exist or is still locked.
func set_option(car_id: String, key: String, id: String) -> bool:
	var o := option(key, id)
	if o.is_empty() or not is_unlocked(o.unlock):
		return false
	var setup: Dictionary = setup_for(car_id)
	setup[key] = id
	setups[car_id] = setup
	save()
	return true


func reset_car(car_id: String) -> void:
	setups.erase(car_id)
	save()


func tire_params(id: String) -> Dictionary:
	var o := option("tire", id)
	return o if not o.is_empty() else option("tire", "stock")


# ---------------------------------------------------------------------------------------------------
# Turning a setup into what the car builder and the physics use
# ---------------------------------------------------------------------------------------------------

func _colour_hex(key: String, setup: Dictionary) -> String:
	var o := option(key, setup[key])
	return String(o.color) if o.has("color") else ""


## The player's car data with the chosen look, tyres and engine tier added. The original data is not changed.
## Keys added: paint, neon (underglow), flame, shiny, plate {base, frame, text}, rim_style, rim_color, tire, engine_tier.
func styled(car: Dictionary) -> Dictionary:
	return styled_with(car, setup_for(String(car.id)))


## Same, but for a setup you pass in (the Garage screen uses this to preview a choice before it is picked).
func styled_with(car: Dictionary, setup: Dictionary) -> Dictionary:
	var out := car.duplicate()
	var body := _colour_hex("body", setup)
	if body != "":
		out["paint"] = body
		out["shiny"] = bool(option("body", setup.body).get("shiny", false))
	var glow := _colour_hex("glow", setup)
	if glow != "":
		out["neon"] = glow
	out["custom_glow"] = glow != ""
	var flame := _colour_hex("flame", setup)
	out["flame"] = flame if flame != "" else String(out.neon)   # the boost flame follows the underglow unless you pick one
	var rim_colour := _colour_hex("rim_color", setup)
	out["rim_color"] = rim_colour if rim_colour != "" else String(out.neon)
	out["rim_style"] = setup.rim
	var plate := option("plate", setup.plate)
	out["plate"] = {"base": plate.base, "frame": plate.frame, "text": plate.text}
	out["tire"] = setup.tire
	out["engine_tier"] = engine_tier()
	return out


# ---------------------------------------------------------------------------------------------------
# Saving and loading
# ---------------------------------------------------------------------------------------------------

func save() -> void:
	if not persist:
		return
	var file := FileAccess.open(save_path, FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify({"version": SAVE_VERSION, "race_wins": race_wins, "bosses": bosses_beaten, "setups": setups}, " "))


func load_save() -> void:
	if not FileAccess.file_exists(save_path):
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(save_path))
	if not (parsed is Dictionary):
		return   # a damaged file is ignored: the garage just starts fresh
	var wins: Variant = parsed.get("race_wins", [])
	if wins is Array:
		for i in RACE_COUNT:
			race_wins[i] = wins.size() > i and bool(wins[i])
	var bosses: Variant = parsed.get("bosses", [])
	if bosses is Array:
		bosses_beaten = bosses.filter(func(b): return b is String)
	var saved: Variant = parsed.get("setups", {})
	if saved is Dictionary:
		setups = saved
