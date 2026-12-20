extends Control
## The flight HUD. Kept quiet on purpose: thin bars, a mono readout font, low-contrast panels.
##   top-left   your pilot: portrait, callsign, ship, shield, boost, and your stats (kills, accuracy, rings)
##   top-right  the squad: each wingman's portrait, callsign, health and status (OK / TAIL / RTB),
##              and a small mic mark on whoever is talking on the radio
##   middle     mission progress, the boss bar, the aiming reticles and red circles on chasers
## Bars, portraits and reticles are drawn; words are Labels.

const P_X := 18.0
const P_Y := 14.0
const P_W := 286.0
const S_W := 236.0
const ROW_H := 44.0

var mission: Node   # the mission or free fly script that owns this HUD
var labels: Dictionary = {}
var rows: Array = []   # per wingman: {call, tag, hp}


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	labels.call = UI.mono("", 15, Color.WHITE, 3)
	labels.ship = UI.mono("", 11, Color(0.7, 0.78, 0.88, 0.85), 3)
	labels.shd = UI.mono("SHD", 11, Color(0.75, 0.85, 0.95, 0.8), 3)
	labels.shd_n = UI.mono("", 11, Color(0.85, 0.95, 1.0, 0.9), 3)
	labels.bst = UI.mono("BST", 11, Color(0.75, 0.85, 0.95, 0.8), 3)
	labels.stats = UI.mono("", 11, Color(0.75, 0.85, 0.95, 0.85), 3)
	labels.squad = UI.mono("SQUAD", 11, Color(0.75, 0.85, 0.95, 0.6), 3)
	labels.boss = UI.mono("", 13, Color(1.0, 0.75, 0.7), 3)
	for k in labels:
		add_child(labels[k])
	labels.call.position = Vector2(P_X + 50, P_Y + 2)
	labels.ship.position = Vector2(P_X + 50, P_Y + 21)
	labels.shd.position = Vector2(P_X + 8, P_Y + 46)
	labels.shd_n.position = Vector2(P_X + P_W - 40, P_Y + 46)
	labels.bst.position = Vector2(P_X + 8, P_Y + 62)
	labels.stats.position = Vector2(P_X + 8, P_Y + 80)
	for i in 3:
		var r := {
			"call": UI.mono("", 13, Color.WHITE, 3),
			"tag": UI.mono("", 11, Color(0.6, 1.0, 0.7), 3),
			"hp": UI.mono("", 10, Color(0.8, 0.88, 0.95, 0.8), 3),
		}
		for k in r:
			add_child(r[k])
		rows.append(r)


func _process(_delta: float) -> void:
	if mission and labels.call.text == "":
		var c := Game.character(Game.pilot)
		labels.call.text = "%s  [LEAD]" % str(c.get("callsign", "")).to_upper()
		labels.call.add_theme_color_override("font_color", Game.color_of(Game.pilot))
		labels.ship.text = "%s  //  %s" % [str(c.ship.name).to_upper(), str(c["ship"]["class"]).to_upper()]


func _panel(r: Rect2) -> void:
	draw_rect(r, Color(0.01, 0.025, 0.06, 0.38))
	draw_rect(r, Color(0.6, 0.85, 1.0, 0.12), false, 1.0)


func _bar(pos: Vector2, w: float, h: float, frac: float, col: Color) -> void:
	draw_rect(Rect2(pos, Vector2(w, h)), Color(0, 0, 0, 0.45))
	draw_rect(Rect2(pos, Vector2(w * clampf(frac, 0, 1), h)), col)
	# tick marks every 25%
	for k in range(1, 4):
		draw_line(pos + Vector2(w * k * 0.25, 0), pos + Vector2(w * k * 0.25, h), Color(0, 0, 0, 0.5), 1.0)


func _portrait(id: String, r: Rect2, dim := false, border := Color(1, 1, 1, 0.3)) -> void:
	var tex := Game.portrait(id)
	if tex:
		draw_texture_rect(tex, r, false, Color(0.45, 0.45, 0.5, 0.6) if dim else Color.WHITE)
	draw_rect(r, border, false, 1.0)


func _health_col(f: float) -> Color:
	if f > 0.5:
		return Color(0.35, 1.0, 0.6, 0.9)
	if f > 0.25:
		return Color(1.0, 0.8, 0.25, 0.9)
	return Color(1.0, 0.3, 0.25, 0.95)


func _draw() -> void:
	if mission == null:
		return
	var vw := size.x
	var blink := int(Time.get_ticks_msec() / 220) % 2 == 0
	# hurt flash around the edges
	if mission.hurt_flash > 0.0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(1, 0.1, 0.05, mission.hurt_flash * 0.14))

	# ---------------------------------------------------------- you
	_panel(Rect2(P_X, P_Y, P_W, 98))
	var speaking: String = mission.comm.speaking_id if mission.get("comm") else ""
	_portrait(Game.pilot, Rect2(P_X + 6, P_Y + 6, 36, 36), false,
		Game.color_of(Game.pilot) if speaking == Game.pilot else Color(1, 1, 1, 0.3))
	var max_sh: float = mission.get("max_shield") if mission.get("max_shield") != null else 100.0
	var sh: float = mission.shield / max_sh
	var low := sh <= 0.25
	_bar(Vector2(P_X + 40, P_Y + 50), P_W - 86, 7, sh, _health_col(sh) if not (low and blink) else Color(1, 1, 1, 0.9))
	labels.shd_n.text = "%3d" % roundi(mission.shield)
	_bar(Vector2(P_X + 40, P_Y + 66), P_W - 86, 4, mission.boost, Color(0.4, 0.75, 1.0, 0.85))
	var shots: int = mission.get("shots") if mission.get("shots") != null else 0
	var acc := 0 if shots == 0 else roundi(100.0 * mission.hits / (shots * 2.0))
	var rings := ""
	if mission.get("rings_total") != null:
		rings = "   RNG %d/%d" % [mission.rings_passed, mission.rings_total]
	elif mission.get("rings_done") != null:
		rings = "   RNG %d" % mission.rings_done
	labels.stats.text = "KO %-3d  HIT %-4d ACC %d%%%s" % [mission.kills, mission.hits, acc, rings]

	# ---------------------------------------------------------- squad
	var wm: Array = mission.wingmen
	var sx := vw - S_W - 18.0
	var sy := P_Y
	labels.squad.position = Vector2(sx + 6, sy + 2)
	_panel(Rect2(sx, sy, S_W, 20 + ROW_H * wm.size()))
	for i in rows.size():
		var r: Dictionary = rows[i]
		if i >= wm.size():
			for k in r:
				r[k].text = ""
			continue
		var w: Dictionary = wm[i]
		var y := sy + 20 + i * ROW_H
		var col := Game.color_of(w.id)
		var chased: bool = not w.chased_by.is_empty() and not w.gone
		var max_hp: float = w.get("max_hp", 100.0)
		var f: float = clampf(w.hp / max_hp, 0.0, 1.0)
		var border := Color(1, 1, 1, 0.25)
		if chased:
			border = Color(1, 0.25, 0.2) if blink else Color(1, 0.25, 0.2, 0.3)
			draw_rect(Rect2(sx + 2, y, S_W - 4, ROW_H - 4), Color(1, 0.15, 0.1, 0.12 if blink else 0.05))
		elif speaking == w.id:
			border = col
		_portrait(w.id, Rect2(sx + 6, y + 3, 34, 34), w.gone, border)
		r.call.text = str(Game.character(w.id).callsign).to_upper()
		r.call.position = Vector2(sx + 48, y + 2)
		r.call.add_theme_color_override("font_color", Color(col, 0.45) if w.gone else col)
		r.hp.text = "%3d" % roundi(maxf(0.0, w.hp))
		r.hp.position = Vector2(sx + S_W - 34, y + 20)
		if w.gone:
			r.tag.text = "RTB"
			r.tag.add_theme_color_override("font_color", Color(0.6, 0.65, 0.7, 0.7))
			r.hp.text = ""
			_bar(Vector2(sx + 48, y + 25), S_W - 90, 4, 0.0, Color.GRAY)
		else:
			r.tag.text = "TAIL!" if chased else "OK"
			r.tag.add_theme_color_override("font_color", Color(1, 0.35, 0.3) if chased else Color(0.5, 1.0, 0.65, 0.8))
			_bar(Vector2(sx + 48, y + 25), S_W - 90, 4, f, _health_col(f))
		r.tag.position = Vector2(sx + S_W - (46 if chased else 30), y + 3)
		# mic mark: little bars beside whoever is talking
		if speaking == w.id:
			for k in 3:
				var hgt := 3.0 + k * 3.0 + randf() * 2.0
				draw_rect(Rect2(sx + S_W - 74 + k * 5, y + 14 - hgt, 3, hgt), col)

	# ---------------------------------------------------------- mission progress, top middle
	if mission.get("mission_len") != null and mission.mission_len > 0.0:
		var px := vw * 0.5 - 180
		draw_line(Vector2(px, 22), Vector2(px + 360, 22), Color(1, 1, 1, 0.22), 2.0)
		var fp: float = clampf(mission.dist / mission.mission_len, 0, 1)
		draw_line(Vector2(px, 22), Vector2(px + 360 * fp, 22), Color(0.4, 1.0, 0.6, 0.6), 2.0)
		draw_circle(Vector2(px + 360 * fp, 22), 4, Color(0.4, 1.0, 0.6))
		draw_rect(Rect2(px + 357, 17, 6, 10), Color(1, 0.35, 0.25, 0.8))

	# ---------------------------------------------------------- reticles
	var cam: Camera3D = mission.cam
	if cam and not mission.dead:
		var aim: Vector3 = mission._aim_dir()
		var base: Vector3 = mission.player.global_position
		for d in [22.0, 60.0]:
			var pt: Vector3 = base + aim * d
			if cam.is_position_behind(pt):
				continue
			var s := cam.unproject_position(pt)
			var r := 15.0 if d < 30 else 9.0
			var c := Color(0.4, 1.0, 0.6, 0.85)
			draw_rect(Rect2(s - Vector2(r, r), Vector2(r * 2, r * 2)), c, false, 1.5)
			draw_line(s - Vector2(r + 6, 0), s - Vector2(r - 2, 0), c, 1.5)
			draw_line(s + Vector2(r - 2, 0), s + Vector2(r + 6, 0), c, 1.5)
		# red circles on chasers so they are easy to find
		for e in mission.enemies:
			if e.hp > 0 and (e.kind == "chaser" or e.kind == "boss_core"):
				var p3: Vector3 = e.node.global_position
				if cam.is_position_behind(p3):
					continue
				var s2 := cam.unproject_position(p3)
				draw_arc(s2, 22, 0, TAU, 24, Color(1, 0.25, 0.2, 0.9), 2.0)
				if e.kind == "chaser":
					draw_string(Game.font_mono, s2 + Vector2(-26, -28), "ON " + str(Game.character(e.target).callsign).to_upper(),
						HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(1, 0.4, 0.35))

	# ---------------------------------------------------------- boss bar
	var b: Dictionary = mission.boss if mission.get("boss") != null else {}
	if not b.is_empty() and not b.dead:
		var hp := 0
		for c in b.cores:
			hp += maxi(0, c.hp)
		_bar(Vector2(vw * 0.5 - 180, 56), 360, 8, float(hp) / b.max_hp, Color(1.0, 0.3, 0.2, 0.9))
		labels.boss.text = "THE WARDEN" if b.kind == "warden" else "TIDECRUSHER"
		labels.boss.position = Vector2(vw * 0.5 - 180, 38)
	else:
		labels.boss.text = ""
