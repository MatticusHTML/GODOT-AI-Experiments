extends SceneTree
## Walks the real menu: moves the selection, launches a demo, goes back with Esc, switches category tabs.
## Prints PASS / FAIL lines. Run headless:  godot --headless --path . -s tests/menu_flow.gd
var f := 0
var fails := 0

func _initialize() -> void:
	change_scene_to_file("res://app/menu.tscn")

func _act(action: String) -> void:
	var e := InputEventAction.new()
	e.action = action
	e.pressed = true
	Input.parse_input_event(e)

func _key(code: Key) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.physical_keycode = code
	e.pressed = true
	Input.parse_input_event(e)

func _check(ok: bool, what: String) -> void:
	print(("PASS  " if ok else "FAIL  "), what)
	if not ok:
		fails += 1

func _process(_d: float) -> bool:
	f += 1
	match f:
		10:
			var m := current_scene
			_check(m != null and m.get("_tiles") != null and m._tiles.size() == DemoRegistry.DEMOS.size(), "menu built %d tiles" % DemoRegistry.DEMOS.size())
			_act("ui_right")
		14:
			_check(current_scene._sel == 1, "arrow moved the selection")
			_act("ui_accept")
		40:
			_check(current_scene.name == "Host" and DemoRegistry.pending_id == DemoRegistry.DEMOS[1]["id"], "Enter launched " + DemoRegistry.pending_id)
			_key(KEY_ESCAPE)
		70:
			_check(current_scene.get("_tiles") != null, "Esc went back to the menu")
			_key(KEY_E)
		74:
			_check(current_scene._cat == "ragdoll", "E switched to the next category tab")
		80:
			for i in DemoRegistry.DEMOS.size():
				var d: Dictionary = DemoRegistry.DEMOS[i]
				_check(ResourceLoader.exists(d["scene"]), "scene exists: " + d["id"])
		90:
			print("DONE, failures: ", fails)
			quit()
			return true
	return false
