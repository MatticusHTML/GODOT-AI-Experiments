class_name BoostLab
extends CanvasLayer
## Only exists when the game is started with "Try Boost Effects.bat".
## Press 1-5 to switch between the boost effect ideas. Your boost never runs out here.

const OPTIONS := [
	["A  FLAMES", "Neon exhaust flames out the back, in your car's color.", BoostFx.FLAMES],
	["B  WARP", "Speed lines at the screen edges, a zoom kick and extra glow. This is what the game uses.", BoostFx.SPEED],
	["C  SHOCKWAVE", "A ring and sparks pop off the car the moment you hit it.", BoostFx.SHOCK],
	["D  GHOSTS", "See-through neon copies of your car echo behind you.", BoostFx.GHOSTS],
	["E  THE COMBO", "A + B + C together.", BoostFx.FLAMES | BoostFx.SPEED | BoostFx.SHOCK],
]

var player: Car
var title: Label
var about: Label


func setup(player_car: Car) -> void:
	player = player_car
	layer = 3
	var column := VBoxContainer.new()
	column.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	column.offset_left = 28
	column.offset_top = -138
	column.offset_right = 900
	column.offset_bottom = -20
	add_child(column)
	title = UI.label("", 34, UI.YELLOW)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	column.add_child(title)
	about = UI.label("", 18)
	about.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	column.add_child(about)
	var help := UI.label("1-5  SWITCH     W + SPACE  BOOST     R  RESET", 16, UI.CYAN)
	help.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	column.add_child(help)
	choose(1)  # start on the one the game uses
	# Start on the long straight of the oval, where there is room to boost.
	player.place_at(Vector3(330, 0, 330), PI)


func choose(index: int) -> void:
	BoostFx.player_layers = OPTIONS[index][2]
	title.text = "%d   %s" % [index + 1, OPTIONS[index][0]]
	about.text = OPTIONS[index][1]


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key and key.pressed and not key.echo and key.physical_keycode >= KEY_1 and key.physical_keycode <= KEY_5:
		choose(key.physical_keycode - KEY_1)


func _physics_process(_delta: float) -> void:
	player.nitro = 1.0


func _exit_tree() -> void:
	BoostFx.player_layers = BoostFx.DEFAULT_LAYERS
