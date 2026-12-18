class_name TrailPreview
extends PanelContainer
## The little window in Settings that shows what each Trail Lights option looks like:
## a car driving a figure-8, using the same Trail code as the real game.
## It lives inside the settings screen, so it is freed as soon as you leave.

var mode := -1
var rig := Node3D.new()   # the car model moves around inside this
var trail: Trail
var view := SubViewport.new()
var caption: Label
var clock := 0.0


func _ready() -> void:
	add_theme_stylebox_override("panel", UI.box(Color(UI.PINK, 0.6), Color(0, 0, 0, 1)))
	var stack := Control.new()
	stack.custom_minimum_size = Vector2(440, 132)
	add_child(stack)

	var container := SubViewportContainer.new()
	container.stretch = true
	container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stack.add_child(container)
	view.own_world_3d = true
	view.msaa_3d = Viewport.MSAA_2X
	container.add_child(view)

	view.add_child(Scenery.environment(Color("a020ff")))
	view.add_child(Scenery.moon())
	var camera := Camera3D.new()
	camera.fov = 38
	camera.look_at_from_position(Vector3(0, 8.6, 9.4), Vector3(0, 0, 0.5))
	view.add_child(camera)
	var floor_mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(120, 120)
	var grid := ShaderMaterial.new()
	grid.shader = load("res://assets/shaders/grid.gdshader")
	grid.set_shader_parameter("color", Color("5b1a99"))
	plane.material = grid
	floor_mesh.mesh = plane
	floor_mesh.position.y = -0.02
	view.add_child(floor_mesh)

	rig.add_child(CarBuilder.build(Game.player_car))
	rig.scale = Vector3.ONE * 0.95
	view.add_child(rig)
	_move()

	caption = UI.label("", 16, UI.YELLOW)
	caption.position = Vector2(4, 2)
	stack.add_child(caption)
	show_mode(Settings.trail_mode)


## Switch the preview to 0 (off), 1 (light) or 2 (on).
func show_mode(new_mode: int) -> void:
	if new_mode == mode:
		return
	mode = new_mode
	if trail:
		trail.queue_free()
		trail = null
	if mode != Trail.Mode.OFF:
		trail = Trail.new()
		trail.setup(rig, mode, Game.player_car)
		view.add_child(trail)
	caption.text = ["OFF: NO TRAIL", "LIGHT: TAIL LIGHT STREAKS", "ON: LIGHT CYCLE RIBBON"][mode]


func _physics_process(delta: float) -> void:
	clock += delta
	_move()


## Puts the car at its spot on the figure-8, pointing the way it is going.
func _move() -> void:
	var t := clock * 0.95
	var here := Vector3(7.6 * sin(t), 0, 2.9 * sin(2.0 * t))
	var way := Vector3(7.6 * cos(t), 0, 5.8 * cos(2.0 * t))
	rig.position = here
	rig.rotation.y = atan2(way.x, way.z)
