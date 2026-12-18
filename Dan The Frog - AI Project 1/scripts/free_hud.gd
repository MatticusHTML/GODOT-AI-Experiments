class_name FreeHud
extends CanvasLayer
## On-screen display for Free Drive: speed, boost, and a little map.

var speed_label: Label
var nitro_bar: ProgressBar
var minimap: Control
var session: Node


func build(free_drive: Node) -> void:
	session = free_drive
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	var title := UI.label("FREE DRIVE", 44, UI.YELLOW)
	title.position = Vector2(28, 18)
	root.add_child(title)
	var hint := UI.label("ESC  MENU     R  RESET CAR", 16, UI.CYAN)
	hint.position = Vector2(30, 68)
	root.add_child(hint)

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

	minimap = Control.new()
	minimap.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	minimap.offset_left = -190
	minimap.offset_top = 20
	minimap.offset_right = -20
	minimap.offset_bottom = 310
	minimap.draw.connect(_draw_map)
	root.add_child(minimap)


func _process(_delta: float) -> void:
	var player: Car = session.player
	speed_label.text = "%d KM/H" % player.kmh()
	nitro_bar.value = player.nitro
	minimap.queue_redraw()


func _draw_map() -> void:
	var size := minimap.size
	minimap.draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0, 0.06, 0.7))
	minimap.draw_rect(Rect2(Vector2.ZERO, size), Color(UI.CYAN, 0.6), false, 2.0)

	var loop := PackedVector2Array()
	for i in 73:
		loop.append(_to_map(FreeWorld.oval_point(FreeWorld.oval_length() * i / 72.0)))
	minimap.draw_polyline(loop, Color(UI.PINK, 0.8), 4.0)
	for link in FreeWorld.LINKS:
		minimap.draw_line(_to_map(link[0]), _to_map(link[1]), Color(UI.YELLOW, 0.6), 2.0)
	for street: float in FreeWorld.STREETS:
		minimap.draw_line(_to_map(Vector3(street, 0, -200)), _to_map(Vector3(street, 0, 200)), Color(UI.CYAN, 0.5), 1.0)
		minimap.draw_line(_to_map(Vector3(-200, 0, street)), _to_map(Vector3(200, 0, street)), Color(UI.CYAN, 0.5), 1.0)

	for car: Car in session.cars:
		if not car.is_player:
			minimap.draw_circle(_to_map(car.position), 2.6, Color(String(car.data.neon)))
	var at := _to_map(session.player.position)
	minimap.draw_circle(at, 6.0, Color.WHITE)
	minimap.draw_circle(at, 4.0, Color(String(session.player.data.neon)))


## World position -> spot on the little map. North (+Z) is up.
func _to_map(p: Vector3) -> Vector2:
	var scale_by := minimap.size.y / 1420.0
	return minimap.size / 2.0 + Vector2(-p.x, -p.z) * scale_by
