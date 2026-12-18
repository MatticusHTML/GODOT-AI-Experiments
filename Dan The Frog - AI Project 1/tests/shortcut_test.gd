extends SceneTree
# Does "-- --victory" really open the game on the victory screen, with the button?
func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	await create_timer(0.5).timeout
	change_scene_to_file("res://scenes/main_menu.tscn")
	await create_timer(5.0).timeout
	var on_win: bool = current_scene != null and current_scene.get_script().resource_path.ends_with("win_screen.gd")
	print(("  PASS  " if on_win else "  FAIL  ") + "the shortcut lands on the victory screen")
	var shown := false
	if on_win:
		for b in current_scene.find_children("*", "Button", true, false):
			shown = shown or (b.text == "FINAL CHALLENGER!" and b.visible)
	print(("  PASS  " if shown else "  FAIL  ") + "and the FINAL CHALLENGER button shows up")
	quit()
