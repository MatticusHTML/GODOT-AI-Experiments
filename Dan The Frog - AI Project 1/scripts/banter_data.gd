class_name BanterData
extends RefCounted
## All the driver banter lines the game can play, and the rules for choosing one.
##
## The table is assets/data/banter.json (made by banter/build/ship_banter.py). Each line is:
##     [speaker, trigger, target, id, seconds]
## "speaker" is a short name like "kaz" or "boss", "trigger" says WHEN the line is used ("take_lead", "pass_driver",
## "boss_taunt" ...), "target" is the car id of the driver the line is aimed at (only the pair lines have one).
## The audio for a line is assets/audio/banter/<speaker>/<id>.ogg and is only loaded when it is about to play.

const TABLE_PATH := "res://assets/data/banter.json"
const AUDIO_DIR := "res://assets/audio/banter/"
const HISTORY_PATH := "user://banter_history.json"   # which lines the last few races used, so they don't come round again at once
const HISTORY_RACES := 3                             # lines used in this many recent races are avoided
const RECENT_WEIGHT := 0.15                          # how likely a line from a recent race still is, compared with a fresh one

var cast: Dictionary = {}        # speaker -> {car, color, boss, crunch}
var by_car: Dictionary = {}      # car id -> speaker
var lines: Dictionary = {}       # "trigger|speaker|target" -> Array of line dictionaries
var loaded := false
var history: Array = []          # one array of line ids per recent race, oldest first
var played_now: Dictionary = {}  # ids already used in this race (a line never repeats within a race)
var rng := RandomNumberGenerator.new()


func _init() -> void:
	rng.randomize()


## Reads the table. Returns false if it is missing (the game then simply has no banter).
func load_table(path := TABLE_PATH) -> bool:
	if loaded:
		return true
	if not FileAccess.file_exists(path):
		return false
	var table: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not (table is Dictionary):
		return false
	cast = table.cast
	for speaker: String in cast:
		by_car[cast[speaker].car] = speaker
	for row: Array in table.lines:
		var line := {"speaker": row[0], "trigger": row[1], "target": row[2], "id": row[3], "seconds": float(row[4])}
		var key := "%s|%s|%s" % [line.trigger, line.speaker, line.target]
		if not lines.has(key):
			lines[key] = []
		lines[key].append(line)
	_load_history()
	loaded = true
	return true


## The speaker name for a car id ("kaminari" -> "kaz"; the boss car "final_boss" -> "boss"). "" if unknown.
func speaker_of(car_id: String) -> String:
	return by_car.get(car_id, "")


func is_boss(speaker: String) -> bool:
	return cast.has(speaker) and cast[speaker].boss


func color_of(speaker: String) -> Color:
	return Color(cast[speaker].color) if cast.has(speaker) else Color.WHITE


## Every line that fits: this trigger, this speaker, and (for pair lines) this target car.
func candidates(trigger: String, speaker: String, target := "") -> Array:
	return lines.get("%s|%s|%s" % [trigger, speaker, target], [])


## Is there at least one line this race hasn't used yet?
func has_fresh(trigger: String, speaker: String, target := "") -> bool:
	for line: Dictionary in candidates(trigger, speaker, target):
		if not played_now.has(line.id):
			return true
	return false


## Picks one line at random. Lines used in this race are never picked again; lines from the last few races
## are possible but much less likely. Returns {} when nothing is left.
func pick(trigger: String, speaker: String, target := "") -> Dictionary:
	var pool: Array = []
	var weights: Array[float] = []
	var total := 0.0
	var recent := _recent_ids()
	for line: Dictionary in candidates(trigger, speaker, target):
		if played_now.has(line.id):
			continue
		var w := RECENT_WEIGHT if recent.has(line.id) else 1.0
		pool.append(line)
		weights.append(w)
		total += w
	if pool.is_empty():
		return {}
	var roll := rng.randf() * total
	for i in pool.size():
		roll -= weights[i]
		if roll <= 0.0:
			return pool[i]
	return pool[pool.size() - 1]


func path_of(line: Dictionary) -> String:
	return "%s%s/%s.ogg" % [AUDIO_DIR, line.speaker, line.id]


func mark_played(line: Dictionary) -> void:
	played_now[line.id] = true


func begin_race() -> void:
	played_now = {}


## Remembers this race's lines so the next few races avoid them.
func end_race() -> void:
	if played_now.is_empty():
		return
	history.append(played_now.keys())
	while history.size() > HISTORY_RACES:
		history.pop_front()
	played_now = {}
	_save_history()


func _recent_ids() -> Dictionary:
	var ids := {}
	for race_ids: Array in history:
		for id: String in race_ids:
			ids[id] = true
	return ids


func _load_history() -> void:
	if not FileAccess.file_exists(HISTORY_PATH):
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(HISTORY_PATH))
	if parsed is Array:
		history = parsed


func _save_history() -> void:
	var file := FileAccess.open(HISTORY_PATH, FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(history))
