extends Node2D
## JUICE LAB. "Juice" is all the little reactions that make a hit feel like a hit. Smack the dummy and flip each
## ingredient on and off (keys 1 to 7) or press J to kill ALL of them and feel how dead the exact same hit becomes.
##   1 screen shake    2 hit stop (a 60 ms freeze)    3 squash + knockback    4 sparks, ring and damage numbers
##   5 white flash     6 sound                         7 zoom punch
## Every effect is one small function below, with its numbers at the top, so you can lift just the ones you like.
##
## NEEDS: lib/blob.gd  lib/kit.gd  lib/shake_camera.gd  lib/synth.gd  lib/kin_input.gd  shaders/backdrop.gdshader

const NAMES := ["screen shake", "hit stop", "squash + knockback", "sparks + numbers", "white flash", "sound", "zoom punch"]
# ---- the numbers -------------------------------------------------------------------------------
const SHAKE := 0.45
const CRIT_SHAKE := 0.9
const HIT_STOP_TIME := 0.06
const CRIT_STOP_TIME := 0.12
const SQUASH := Vector2(0.45, -0.4)
const KNOCKBACK := 70.0
const ZOOM_PUNCH := 0.035
# ---------------------------------------------------------------------------------------------

var on := [true, true, true, true, true, true, true]
var cam: ShakeCamera2D
var target: Blob
var target_home := Vector2(640, 470)
var target_off := Vector2.ZERO
var target_vel := Vector2.ZERO
var hp := 100.0
var hits := 0
var combo := 0
var combo_t := 0.0
var hud: Label
var hammer: Hammer
var flash_rect: ColorRect
var _auto := false

func _ready() -> void:
	KinInput.setup()
	Kit.backdrop(self, 3, Color("#1d1250"), Color("#3a1a78"), Color("#ffd23f"))
	cam = ShakeCamera2D.new()
	cam.position = Vector2(640, 360)
	add_child(cam)
	Kit.platform(self, Rect2(-100, 560, 1480, 300), Color("#2a1a66"), Color("#ffd23f"))
	target = Blob.new()
	target.color = Color("#ff8a3d")
	target.size = Vector2(150, 160)
	target.position = target_home
	add_child(target)
	hammer = Hammer.new()
	hammer.z_index = 20
	add_child(hammer)
	var layer := CanvasLayer.new()
	layer.layer = 50
	flash_rect = ColorRect.new()
	flash_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	flash_rect.color = Color(1, 1, 1, 0)
	flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(flash_rect)
	add_child(layer)
	hud = Kit.hud_label(self, Vector2(18, 14), 16)

func smack(at: Vector2) -> void:
	hits += 1
	combo += 1
	combo_t = 1.2
	var crit := hits % 5 == 0
	var dmg := (18.0 if crit else 6.0) + randf() * 3.0
	hp = maxf(0.0, hp - dmg)
	if hp <= 0.0:
		hp = 100.0
		if on[3]:
			Kit.pop_text(self, "K.O.!", target.position + Vector2(0, -190), Color("#ff5d8f"), 54)
	hammer.swing(at)
	var dir := (target.position - at).normalized()
	if dir.length() < 0.1:
		dir = Vector2.RIGHT
	var hit_pos := target.position + Vector2(0, -80)
	if on[0]:
		cam.add_trauma(CRIT_SHAKE if crit else SHAKE)
	if on[1]:
		Kit.hit_stop(self, CRIT_STOP_TIME if crit else HIT_STOP_TIME)
	if on[2]:
		target.punch(SQUASH * (1.4 if crit else 1.0))
		target_vel += dir * KNOCKBACK * (2.0 if crit else 1.0) * 10.0
		target.look = dir * -1.0
	if on[3]:
		Kit.burst(self, hit_pos, Color("#ffe9a8"), 24 if crit else 12, 520.0 if crit else 340.0, 0.5, 5.0, 600.0, 180.0)
		Kit.ring(self, hit_pos, Color.WHITE, 120.0 if crit else 70.0, 0.3, 6.0)
		var txt := "CRIT %d!" % int(dmg) if crit else str(int(dmg))
		Kit.pop_text(self, txt, hit_pos + Vector2(randf_range(-30, 30), -40), Color("#ff5d8f") if crit else Color("#ffe9a8"), 46 if crit else 28 + mini(combo, 10))
	if on[4]:
		target.tint_flash = 1.0
		if crit:
			flash_rect.color = Color(1, 1, 1, 0.45)
			create_tween().tween_property(flash_rect, "color:a", 0.0, 0.18)
	if on[5]:
		Synth.play(self, "boom" if crit else "hit", -2.0, 1.0 + minf(combo, 8) * 0.05)
	if on[6]:
		cam.punch(ZOOM_PUNCH * (2.0 if crit else 1.0))

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		smack(Kit.mouse(self))
	elif e is InputEventKey and e.pressed and not e.echo:
		if e.keycode == KEY_SPACE:
			smack(Kit.mouse(self))
		elif e.keycode == KEY_J:
			var any := false
			for v in on:
				any = any or v
			for i in on.size():
				on[i] = not any
		elif e.keycode >= KEY_1 and e.keycode <= KEY_7:
			var i: int = e.keycode - KEY_1
			on[i] = not on[i]

func _process(delta: float) -> void:
	combo_t -= delta
	if combo_t <= 0.0:
		combo = 0
	# the dummy is held home by a soft spring, so knockback eases back
	target_vel += (-target_off * 140.0 - target_vel * 12.0) * delta
	target_off += target_vel * delta
	target.position = target_home + target_off
	target.stretch = Vector2.ZERO
	var live := 0
	for v in on:
		if v:
			live += 1
	var lines := PackedStringArray()
	for i in NAMES.size():
		lines.append("[%d] %s  %s" % [i + 1, "ON " if on[i] else "off", NAMES[i]])
	hud.text = "\n".join(lines) + "\n\n[J] all juice %s     hits %d   combo %d     HP %d" % ["ON" if live > 0 else "OFF", hits, combo, int(hp)]

func debug_state() -> Dictionary:
	return {"hits": hits, "hp": snappedf(hp, 0.1), "on": on.duplicate(), "target": target.position.round(), "time_scale": Engine.time_scale}

class Hammer extends Node2D:
	var angle := -0.6
	var _tw: Tween
	func swing(at: Vector2) -> void:
		position = at
		angle = -1.3
		if _tw:
			_tw.kill()
		_tw = create_tween()
		_tw.tween_property(self, "angle", 0.5, 0.07).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		_tw.tween_property(self, "angle", -0.6, 0.25)
	func _process(_dt: float) -> void:
		position = position.lerp(Kit.mouse(self), 0.5)
		queue_redraw()
	func _draw() -> void:
		draw_set_transform(Vector2.ZERO, angle, Vector2.ONE)
		draw_line(Vector2(0, 0), Vector2(0, -90), Color("#25103d"), 14.0)
		draw_line(Vector2(0, 0), Vector2(0, -90), Color("#c98d62"), 8.0)
		draw_rect(Rect2(-34, -118, 68, 36), Color("#25103d"))
		draw_rect(Rect2(-30, -114, 60, 28), Color("#9aa6ff"))
		draw_rect(Rect2(-30, -114, 60, 8), Color(1, 1, 1, 0.3))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
