extends Node
## Who says what. Loads data/dialogue.json, picks a line that was not just used, plays its voice and shows a subtitle.

signal subtitle(speaker_name: String, text: String, seconds: float)

var speakers := {}
var _groups := {}          # "speaker_group" -> Array of line dictionaries
var _next := {}            # "speaker_group" -> index of the next line to use (they cycle in order)
var _busy_until := {}      # speaker -> time when they may talk again


func _ready() -> void:
	var f := FileAccess.open("res://data/dialogue.json", FileAccess.READ)
	if f == null:
		return
	var data: Dictionary = JSON.parse_string(f.get_as_text())
	speakers = data["speakers"]
	for row in data["lines"]:
		var key: String = row["speaker"] + "_" + row["group"]
		if not _groups.has(key):
			_groups[key] = []
		_groups[key].append(row)
	for key in _groups:
		_next[key] = randi() % _groups[key].size() if key.ends_with("_chat") == false else 0


func has_lines(speaker: String, group: String) -> bool:
	return _groups.has(speaker + "_" + group)


func display_name(speaker: String) -> String:
	return speakers.get(speaker, {}).get("name", speaker.capitalize())


## Say a line. `from` = the node it comes from (null for you and your partner, so it is always heard).
## Returns false when that speaker is still talking or has no line for the group.
func say(speaker: String, group: String, from: Node3D = null, force := false) -> bool:
	var key := speaker + "_" + group
	if not _groups.has(key):
		return false
	var now := Time.get_ticks_msec() / 1000.0
	if not force and _busy_until.get(speaker, 0.0) > now:
		return false
	var lines: Array = _groups[key]
	var row: Dictionary = lines[_next[key] % lines.size()]
	_next[key] = (_next[key] + 1) % lines.size()
	var secs := Audio.voice(row["file"], from)
	if secs <= 0.0:
		secs = clampf(row["sub"].length() * 0.065, 1.6, 5.0)
	_busy_until[speaker] = now + secs + 0.4
	var shown_name := display_name(speaker)
	if from != null and from.has_method("get_display_name"):
		shown_name = from.get_display_name()
	subtitle.emit(shown_name, row["sub"], secs + 0.6)
	return true
