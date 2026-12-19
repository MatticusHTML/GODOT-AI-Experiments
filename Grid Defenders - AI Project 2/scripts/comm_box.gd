class_name CommBox
extends Control
## The squad radio box in the lower-left corner: portrait, name, typed-out text, and the voice clip.
## Lines wait in a queue so two wingmen never talk over each other.

var queue: Array = []        # {id, text, voice, hold}
var current: Dictionary = {}
var timer := 0.0
var chars_shown := 0.0
var panel: PanelContainer
var pic: TextureRect
var pic_frame: Panel
var name_label: Label
var text_label: Label
var static_t := 0.0
var lines_said := 0          # for the tests


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	position = Vector2(20, 720 - 150)
	size = Vector2(560, 130)
	panel = PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UI.box(Color(0.02, 0.05, 0.12, 0.82), Color(0.4, 0.8, 1.0, 0.6), 2, 4, 10))
	panel.size = size
	add_child(panel)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	panel.add_child(row)
	pic_frame = Panel.new()
	pic_frame.custom_minimum_size = Vector2(104, 104)
	row.add_child(pic_frame)
	pic = UI.texture_rect(null)
	pic.position = Vector2(2, 2)
	pic.size = Vector2(100, 100)
	pic_frame.add_child(pic)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(col)
	name_label = UI.label("", 18, Color.WHITE, true)
	col.add_child(name_label)
	text_label = UI.label("", 19, Color(0.95, 0.97, 1.0))
	text_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text_label.custom_minimum_size = Vector2(400, 0)
	col.add_child(text_label)
	visible = false
	modulate.a = 0.0


## Queue a line. voice: a clip path ("" for text only). hold: extra seconds on screen after it finishes.
func say(id: String, text: String, voice := "", hold := 1.2) -> void:
	queue.append({"id": id, "text": text, "voice": voice, "hold": hold})


func busy() -> bool:
	return not current.is_empty() or not queue.is_empty()


func _start(line: Dictionary) -> void:
	current = line
	lines_said += 1
	var c := Game.character(line.id)
	var col := Game.color_of(line.id)
	pic.texture = Game.portrait(line.id)
	pic_frame.add_theme_stylebox_override("panel", UI.box(col, col, 0, 2))
	name_label.text = "%s  (%s)" % [c.get("callsign", "?").to_upper(), c.get("name", "")]
	name_label.add_theme_color_override("font_color", col)
	text_label.text = line.text
	text_label.visible_ratio = 0.0
	chars_shown = 0.0
	var length := 0.0
	if line.voice != "":
		length = Audio.play_voice(line.voice)
	else:
		Audio.play("chirp", -8.0)
	timer = maxf(length, 0.9 + line.text.length() * 0.045) + line.hold
	visible = true
	static_t = 0.25


func _process(delta: float) -> void:
	if current.is_empty():
		if not queue.is_empty():
			_start(queue.pop_front())
		else:
			modulate.a = move_toward(modulate.a, 0.0, delta * 4.0)
			if modulate.a <= 0.0:
				visible = false
		return
	modulate.a = move_toward(modulate.a, 1.0, delta * 6.0)
	chars_shown += delta * 45.0
	text_label.visible_ratio = clampf(chars_shown / maxf(1.0, text_label.text.length()), 0.0, 1.0)
	# a little radio static flicker on the portrait when a line opens
	if static_t > 0.0:
		static_t -= delta
		pic.modulate = Color(1, 1, 1, 0.5 + 0.5 * randf())
	else:
		pic.modulate = Color.WHITE
	timer -= delta
	if timer <= 0.0:
		current = {}
