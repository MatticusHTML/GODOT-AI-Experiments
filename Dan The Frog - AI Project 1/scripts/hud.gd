class_name Hud
extends CanvasLayer
## The on-screen race display: position, speed, boost, progress bar, countdown.

var place_label: Label
var speed_label: Label
var message: Label
var warning: Label
var nitro_bar: ProgressBar
var track_bar: Control
var race: Node


func build(race_node: Node, title_text: String) -> void:
	race = race_node
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	place_label = UI.label("", 64, UI.YELLOW)
	place_label.position = Vector2(28, 18)
	root.add_child(place_label)

	var title := UI.label(title_text, 20, UI.CYAN)
	title.position = Vector2(30, 88)
	root.add_child(title)

	# Progress bar across the top: one dot per car, from START to FINISH.
	track_bar = Control.new()
	track_bar.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	track_bar.offset_left = -10
	track_bar.offset_right = 430
	track_bar.offset_top = 28
	track_bar.offset_bottom = 58
	track_bar.draw.connect(_draw_progress)
	root.add_child(track_bar)

	var corner := VBoxContainer.new()
	corner.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	corner.offset_left = -450
	corner.offset_top = -170
	corner.offset_right = -30
	corner.offset_bottom = -26
	root.add_child(corner)
	speed_label = UI.label("", 56, Color.WHITE)
	speed_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	corner.add_child(speed_label)
	var caption := UI.label("BOOST  [SPACE]", 16, UI.PINK)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	corner.add_child(caption)
	nitro_bar = ProgressBar.new()
	nitro_bar.max_value = 1.0
	nitro_bar.step = 0.01
	nitro_bar.show_percentage = false
	nitro_bar.custom_minimum_size = Vector2(290, 18)
	nitro_bar.add_theme_stylebox_override("background", UI.box(Color(UI.PINK, 0.5)))
	var fill := UI.box(UI.PINK, UI.PINK)
	fill.set_content_margin_all(0)
	nitro_bar.add_theme_stylebox_override("fill", fill)
	corner.add_child(nitro_bar)

	message = UI.label("", 150, UI.PINK)
	message.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	message.offset_bottom = -120
	message.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	root.add_child(message)

	warning = UI.label("WRONG WAY!  PRESS R", 34, Color("ff3b3b"))
	warning.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	warning.offset_top = 110
	warning.visible = false
	root.add_child(warning)


func update_hud(player: Car, place: int, wrong_way: bool) -> void:
	place_label.text = "%d/%d" % [place, race.cars.size()]
	speed_label.text = "%d KM/H" % player.kmh()
	nitro_bar.value = player.nitro
	warning.visible = wrong_way
	track_bar.queue_redraw()


func _draw_progress() -> void:
	var w := 420.0
	track_bar.draw_rect(Rect2(0, 12, w, 6), Color(1, 1, 1, 0.18))
	track_bar.draw_rect(Rect2(w - 4, 0, 6, 30), Color.WHITE)
	var length: float = race.track.race_length()
	# Draw the player last so their dot is on top.
	for i in range(race.cars.size() - 1, -1, -1):
		var car: Car = race.cars[i]
		var x := clampf(car.distance / length, 0.0, 1.0) * w
		var color := Color(String(car.data.neon))
		if car.is_player:
			track_bar.draw_circle(Vector2(x, 15), 14, Color.WHITE)
		track_bar.draw_circle(Vector2(x, 15), 10, color)
