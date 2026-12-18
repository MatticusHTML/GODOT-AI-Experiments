extends CanvasLayer
## Autoload "Crt". Draws the retro screen filter on top of everything.

var rect := ColorRect.new()


func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE  # let clicks pass through
	var mat := ShaderMaterial.new()
	mat.shader = load("res://assets/shaders/crt.gdshader")
	rect.material = mat
	add_child(rect)
	refresh()


func refresh() -> void:
	rect.visible = Settings.crt or Settings.pixelate
	rect.material.set_shader_parameter("crt_on", Settings.crt)
	rect.material.set_shader_parameter("pixelate_on", Settings.pixelate)
