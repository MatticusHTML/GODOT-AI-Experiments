extends SceneTree
## Saves the NEON RACERS logo as a transparent picture (needs a window): assets/ui/neon_racers_logo.png.
##   godot --path <project> -s tests/export_logo.gd -- out=assets/ui/neon_racers_logo.png

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await create_timer(0.4).timeout
	var out := "res://assets/ui/neon_racers_logo.png"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("out="):
			out = arg.trim_prefix("out=")
	var view := SubViewport.new()
	view.size = Vector2i(1000, 366)
	view.transparent_bg = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var logo = load("res://scripts/neon_logo.gd").new()
	logo.animated = false      # the finished, lit sign
	logo.pulse = false         # perfectly still glow, so the picture is the same every time
	logo.size = Vector2(1000, 366)
	view.add_child(logo)
	load("res://scripts/ui.gd").warm_font(view)         # (the pixel font needs a Label alive nearby, see ui.gd)
	await create_timer(1.0).timeout
	var image := view.get_texture().get_image()
	image.save_png(ProjectSettings.globalize_path(out) if out.begins_with("res://") else out)
	print("INFO  saved ", out, "  ", image.get_size())
	quit()
