extends Control
## The flight HUD: shield, boost, mission progress, the squad's health, the aiming reticles and the boss bar.
## Bars and reticles are drawn with lines and boxes; all words are Labels.

var mission: Node   # the mission or free fly script that owns this HUD
var labels: Dictionary = {}
var wing_labels: Array = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_add("shield", "SHIELD", Vector2(24, 18))
	_add("boost", "BOOST", Vector2(24, 52))
	_add("hits", "HITS 0", Vector2(1100, 18), 22)
	_add("boss", "", Vector2(440, 640), 16)
	for i in 3:
		var l := UI.label("", 14, Color(0.85, 0.9, 1.0), false, 4, Color(0, 0, 0, 0.8))
		l.position = Vector2(1060, 70 + i * 30)
		add_child(l)
		wing_labels.append(l)


func _add(key: String, text: String, pos: Vector2, size := 16) -> void:
	var l := UI.label(text, size, Color(0.85, 0.95, 1.0), true, 4, Color(0, 0, 0, 0.8))
	l.position = pos
	add_child(l)
	labels[key] = l


func _bar(pos: Vector2, w: float, h: float, frac: float, col: Color) -> void:
	draw_rect(Rect2(pos, Vector2(w, h)), Color(0, 0, 0, 0.5))
	draw_rect(Rect2(pos + Vector2(2, 2), Vector2((w - 4) * clampf(frac, 0, 1), h - 4)), col)
	draw_rect(Rect2(pos, Vector2(w, h)), Color(1, 1, 1, 0.5), false, 1.0)


func _draw() -> void:
	if mission == null:
		return
	var vw := size.x
	# hurt flash around the edges
	if mission.hurt_flash > 0.0:
		var a: float = mission.hurt_flash * 0.35
		draw_rect(Rect2(Vector2.ZERO, size), Color(1, 0.1, 0.05, a * 0.4))
	# shield and boost
	var sh: float = mission.shield / 100.0
	var sc := Color(0.3, 1.0, 0.5) if sh > 0.5 else (Color(1.0, 0.8, 0.2) if sh > 0.25 else Color(1.0, 0.25, 0.2))
	_bar(Vector2(110, 20), 240, 20, sh, sc)
	_bar(Vector2(110, 54), 240, 14, mission.boost, Color(0.35, 0.75, 1.0))
	labels.hits.text = "HITS %d" % mission.hits
	labels.hits.position.x = vw - 180
	# mission progress line at the top
	if mission.get("mission_len") != null and mission.mission_len > 0.0:
		var px := vw * 0.5 - 200
		draw_line(Vector2(px, 30), Vector2(px + 400, 30), Color(1, 1, 1, 0.35), 2.0)
		var f: float = clampf(mission.dist / mission.mission_len, 0, 1)
		draw_circle(Vector2(px + 400 * f, 30), 6, Color(0.4, 1.0, 0.6))
		draw_rect(Rect2(px + 396, 24, 8, 12), Color(1, 0.35, 0.25))
	# the squad
	var wm: Array = mission.wingmen
	for i in wing_labels.size():
		var l: Label = wing_labels[i]
		if i >= wm.size():
			l.text = ""
			continue
		var w: Dictionary = wm[i]
		l.position.x = vw - 220
		l.text = Game.character(w.id).callsign.to_upper() + ("  (back at base)" if w.gone else "")
		if not w.gone:
			var col := Game.color_of(w.id)
			if not w.chased_by.is_empty() and int(Time.get_ticks_msec() / 250) % 2 == 0:
				col = Color(1, 0.2, 0.2)
			_bar(Vector2(vw - 220, 90 + i * 30), 140, 8, w.hp / 100.0, col)
	# aiming reticles: one close and one far, along the line your lasers travel
	var cam: Camera3D = mission.cam
	if cam and not mission.dead:
		var aim: Vector3 = mission._aim_dir()
		var base: Vector3 = mission.player.global_position
		for d in [22.0, 60.0]:
			var pt: Vector3 = base + aim * d
			if cam.is_position_behind(pt):
				continue
			var s := cam.unproject_position(pt)
			var r := 16.0 if d < 30 else 10.0
			var c := Color(0.4, 1.0, 0.6, 0.9)
			draw_rect(Rect2(s - Vector2(r, r), Vector2(r * 2, r * 2)), c, false, 2.0)
			draw_line(s - Vector2(r + 6, 0), s - Vector2(r - 2, 0), c, 2.0)
			draw_line(s + Vector2(r - 2, 0), s + Vector2(r + 6, 0), c, 2.0)
		# red brackets on chasers so they are easy to find
		for e in mission.enemies:
			if e.hp > 0 and (e.kind == "chaser" or e.kind == "boss_core"):
				var p3: Vector3 = e.node.global_position
				if cam.is_position_behind(p3):
					continue
				var s2 := cam.unproject_position(p3)
				draw_arc(s2, 22, 0, TAU, 24, Color(1, 0.25, 0.2, 0.9), 2.0)
	# boss bar
	var b: Dictionary = mission.boss if mission.get("boss") != null else {}
	if not b.is_empty() and not b.dead:
		var hp := 0
		for c in b.cores:
			hp += maxi(0, c.hp)
		_bar(Vector2(vw * 0.5 - 200, 72), 400, 16, float(hp) / b.max_hp, Color(1.0, 0.3, 0.2))
		labels.boss.text = "THE WARDEN" if b.kind == "warden" else "TIDECRUSHER"
		labels.boss.position = Vector2(vw * 0.5 - 200, 46)
	else:
		labels.boss.text = ""
