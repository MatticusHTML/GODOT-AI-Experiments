extends Node
## Autoload "Music". Plays the menu and race soundtracks and handles previews.

const MENU_SONGS := [
	{"name": "Eurodance Nights", "path": "res://assets/audio/music/menu_1.ogg"},
	{"name": "Trance Highway", "path": "res://assets/audio/music/menu_2.ogg"},
	{"name": "Acid Arcade", "path": "res://assets/audio/music/menu_3.ogg"},
]
const RACE_SONGS := [
	{"name": "808 Cruise", "path": "res://assets/audio/music/race_1.ogg"},
	{"name": "New Jack Neon", "path": "res://assets/audio/music/race_2.ogg"},
	{"name": "Midnight Soul", "path": "res://assets/audio/music/race_3.ogg"},
]

var player := AudioStreamPlayer.new()
var mode := ""              # "menu" or "race"
var last_random := {}       # remembers the last random pick, so it changes next time


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS  # keep playing while the game is paused
	player.bus = "Music"
	add_child(player)


func play_menu() -> void:
	if mode == "menu" and player.playing:
		return  # already going: don't restart the song between menu screens
	mode = "menu"
	_play(_choose(MENU_SONGS, Settings.menu_song, "menu"))


## Bring the music in gently instead of at full volume (used when the menu appears after the start-up sequence).
func fade_in(seconds: float) -> void:
	player.volume_db = -40.0
	create_tween().tween_property(player, "volume_db", 0.0, seconds)


func play_race() -> void:
	mode = "race"
	_play(_choose(RACE_SONGS, Settings.race_song, "race"))


## The Final Boss race always gets its own song, whatever the favorite is set to.
func play_boss() -> void:
	mode = "boss"
	_play("res://assets/audio/music/boss_race.mp3")


func stop() -> void:
	mode = ""
	player.stop()


func preview(path: String) -> void:
	mode = "preview"
	_play(path)


func stop_preview() -> void:
	if mode == "preview":
		player.stop()
		mode = ""


func _choose(songs: Array, favorite: int, key: String) -> String:
	if favorite >= 0:
		return songs[favorite].path
	var options := range(songs.size())
	if last_random.has(key):
		options.erase(last_random[key])
	var pick: int = options.pick_random()
	last_random[key] = pick
	return songs[pick].path


func _play(path: String) -> void:
	if not ResourceLoader.exists(path):
		push_warning("Missing song: " + path)
		return
	var stream: AudioStream = load(path)
	stream.set("loop", true)
	player.stream = stream
	player.volume_db = 0.0   # a fade-in may have been cut short by a quick scene change
	player.play()
