class_name CommBox
extends Control
## The squad radio, lower-left: a square 1:1 portrait with a light static effect, the speaker's callsign in a mono
## font under it, and subtitles beside it. It pops open like an old screen when someone keys the mic and closes
## after they finish. Lines wait in a queue so two pilots never talk over each other; urgent calls (someone on a
## wingman's tail, a wingman going down) jump the queue, and small talk that waited too long is dropped.
## Cross talk (say_exchange) is a few lines that belong together: normal lines wait until it is over, an urgent call ends it.

const PIC := 116.0                 # portrait size (square)
const SUB_W := 470.0               # subtitle panel width
const STATIC_SHADER := """
shader_type canvas_item;
uniform float burst = 0.0;      // 1 = full static (the mic keying on), 0 = just the light hiss
uniform float seed = 0.0;
float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void fragment() {
	vec2 uv = UV;
	float t = TIME + seed;
	float row = floor(uv.y * 64.0);
	// a few rows slip sideways, more when the mic keys on
	float slip = step(0.93 - burst * 0.5, hash(vec2(row, floor(t * 18.0))));
	uv.x += slip * (hash(vec2(row, t)) - 0.5) * (0.015 + burst * 0.08);
	vec4 c = texture(TEXTURE, clamp(uv, 0.0, 1.0));
	float n = hash(floor(UV * 128.0) + fract(t * 13.0) * 97.0);
	c.rgb = mix(c.rgb, vec3(n), 0.07 + burst * 0.6);
	c.rgb *= 0.9 + 0.1 * sin(UV.y * 380.0);                       // scanlines
	c.rgb *= 1.0 + 0.08 * step(0.96, fract(UV.y * 0.7 - t * 0.4)); // a slow rolling bar
	c.rgb *= 0.96 + 0.04 * hash(vec2(floor(t * 24.0), 3.0));       // tiny flicker
	COLOR = c * COLOR;
}
"""

var queue: Array = []        # {id, text, voice, hold, prio, ttl, t}
var current: Dictionary = {}
var timer := 0.0
var talk_t := 0.0
var chars_shown := 0.0
var open_k := 0.0            # 0 closed .. 1 open
var burst := 0.0
var speaking_id := ""        # who is talking right now (the HUD lights up their row)
var static_floor := 0.0      # enemy transmissions stay staticky the whole time
var enemy_lines := 0         # for the tests
var lines_said := 0          # for the tests
var talks_done := 0          # for the tests: cross talk that was heard to the end
var _clock := 0.0
var _in_talk := false        # a conversation is going on and has more lines to come

var frame: Panel
var pic: TextureRect
var pic_mat: ShaderMaterial
var call_label: Label
var name_label: Label
var sub_panel: Panel
var chan_label: Label
var text_label: Label
var bars: Control


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	anchor_left = 0.0
	anchor_right = 0.0
	anchor_top = 1.0
	anchor_bottom = 1.0
	offset_left = 22
	offset_right = 22 + PIC + 14 + SUB_W
	offset_top = -(PIC + 54)
	offset_bottom = -18
	pivot_offset = Vector2(0, PIC * 0.5)

	frame = Panel.new()
	frame.position = Vector2.ZERO
	frame.size = Vector2(PIC, PIC)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(frame)
	pic = UI.texture_rect(null)
	pic.position = Vector2(3, 3)
	pic.size = Vector2(PIC - 6, PIC - 6)
	pic.stretch_mode = TextureRect.STRETCH_SCALE
	pic_mat = ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = STATIC_SHADER
	pic_mat.shader = sh
	pic.material = pic_mat
	frame.add_child(pic)

	call_label = UI.mono("", 16, Color.WHITE)
	call_label.position = Vector2(1, PIC + 4)
	add_child(call_label)
	name_label = UI.mono("", 11, Color(0.75, 0.82, 0.9, 0.85))
	name_label.position = Vector2(1, PIC + 22)
	add_child(name_label)

	sub_panel = Panel.new()
	sub_panel.position = Vector2(PIC + 14, 10)
	sub_panel.size = Vector2(SUB_W, PIC - 20)
	sub_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(sub_panel)
	chan_label = UI.mono("", 11, Color(0.6, 0.85, 1.0, 0.75))
	chan_label.position = Vector2(12, 7)
	sub_panel.add_child(chan_label)
	bars = Control.new()
	bars.position = Vector2(SUB_W - 52, 8)
	bars.size = Vector2(40, 12)
	bars.draw.connect(_draw_bars)
	sub_panel.add_child(bars)
	text_label = UI.label("", 19, Color(0.96, 0.98, 1.0), false, 5, Color(0, 0, 0, 0.6))
	text_label.position = Vector2(12, 26)
	text_label.size = Vector2(SUB_W - 24, PIC - 20 - 32)
	text_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub_panel.add_child(text_label)

	visible = false
	scale = Vector2(1, 0.05)


## Queue a line. voice: a clip path ("" for text only). hold: extra seconds on screen after it finishes.
## prio: 1 small talk, 2 normal, 3 urgent (jumps the queue and cuts off small talk).
## ttl: seconds a line may wait in the queue before it is no longer worth saying.
func say(id: String, text: String, voice := "", hold := 0.7, prio := 2, ttl := 8.0) -> void:
	if text == "":
		return
	for q in queue:
		if q.id == id and q.text == text:
			return
	queue.append({"id": id, "text": text, "voice": voice, "hold": hold, "prio": prio, "ttl": ttl, "t": _clock})
	if prio >= 3:
		queue = queue.filter(func(q): return not q.has("talk"))
	if prio >= 3 and not current.is_empty() and (current.prio <= 1 or current.has("talk")) and talk_t > 0.5:
		Audio.stop_voice()
		timer = minf(timer, 0.15)


## Queue a little conversation. lines: [{id, text, voice}, ...], played back to back.
func say_exchange(lines: Array) -> void:
	for i in lines.size():
		var l: Dictionary = lines[i]
		queue.append({"id": l.id, "text": l.text, "voice": l.voice, "hold": 0.8 if i == lines.size() - 1 else 0.1, "prio": 2,
			"ttl": 8.0 if i == 0 else 60.0, "t": _clock, "talk": i, "last": i == lines.size() - 1})


func busy() -> bool:
	return not current.is_empty() or not queue.is_empty()


func _next_line() -> Dictionary:
	# drop stale lines, then take the most urgent (oldest first within the same urgency)
	for i in range(queue.size() - 1, -1, -1):
		if i < queue.size() and _clock - queue[i].t > queue[i].ttl:
			if queue[i].get("talk", -1) == 0:      # the opening line came too late: drop the whole conversation
				queue = queue.filter(func(q): return not q.has("talk"))
			else:
				queue.remove_at(i)
	# in the middle of a conversation the next line of it goes first (urgent calls have already ended it)
	if _in_talk:
		for i in queue.size():
			if queue[i].has("talk"):
				var part: Dictionary = queue[i]
				queue.remove_at(i)
				return part
	var best := -1
	for i in queue.size():
		if queue[i].get("talk", 0) > 0:
			continue                               # an answer never comes before its question
		if best < 0 or queue[i].prio > queue[best].prio:
			best = i
	if best < 0:
		return {}
	var line: Dictionary = queue[best]
	queue.remove_at(best)
	return line


func _start(line: Dictionary) -> void:
	current = line
	_in_talk = line.has("talk") and not line.last
	speaking_id = line.id
	Game.speaking = line.id
	lines_said += 1
	var c := Game.character(line.id)
	var col := Game.color_of(line.id)
	pic.texture = Game.portrait(line.id)
	pic_mat.set_shader_parameter("seed", randf() * 100.0)
	frame.add_theme_stylebox_override("panel", UI.box(Color(0.02, 0.03, 0.06, 0.9), col, 2, 2))
	sub_panel.add_theme_stylebox_override("panel", UI.box(Color(0.015, 0.03, 0.07, 0.72), Color(col, 0.45), 1, 3))
	call_label.text = str(c.get("callsign", "?")).to_upper()
	call_label.add_theme_color_override("font_color", col)
	name_label.text = str(c.get("name", ""))
	var slot := Game.squad.find(line.id)
	var enemy := Game.is_enemy(line.id)
	static_floor = 0.22 if enemy else 0.0
	if enemy:
		enemy_lines += 1
		chan_label.text = "!! HOSTILE SIGNAL  //  INTERCEPT"
		chan_label.add_theme_color_override("font_color", Color(1.0, 0.45, 0.4, 0.9))
	elif line.id == "control":
		chan_label.text = "GRID CONTROL  //  COMMAND CH 1"
		chan_label.add_theme_color_override("font_color", Color(0.6, 0.85, 1.0, 0.75))
	else:
		chan_label.text = ("ALLY %d" % (slot + 1) if slot >= 0 else ("COMMANDER" if line.id == Game.pilot else "COMMS")) + "  //  SQUAD CH 2"
		chan_label.add_theme_color_override("font_color", Color(0.6, 0.85, 1.0, 0.75))
	text_label.text = line.text
	text_label.visible_ratio = 0.0
	chars_shown = 0.0
	talk_t = 0.0
	var length := 0.0
	if line.voice != "" and ResourceLoader.exists(line.voice):
		length = Audio.play_voice(line.voice)
	timer = maxf(length + 0.15, 1.1 + line.text.length() * 0.05) + line.hold
	burst = 1.0
	if open_k < 0.5:
		Audio.play("radio_on", -9.0)
	Audio.radio_hiss(true)
	visible = true


func _process(delta: float) -> void:
	_clock += delta
	if current.is_empty():
		var nxt := _next_line()
		if not nxt.is_empty():
			_start(nxt)
	if current.is_empty():
		if open_k > 0.0:
			open_k = move_toward(open_k, 0.0, delta * 7.0)
			if open_k <= 0.0:
				visible = false
				speaking_id = ""
		_apply_open()
		return
	open_k = move_toward(open_k, 1.0, delta * 9.0)
	_apply_open()
	talk_t += delta
	if current.has("talk"):
		for q in queue:
			if q.prio >= 2 and not q.has("talk"):
				q.t += delta                       # normal lines wait for the conversation without getting stale
	burst = move_toward(burst, static_floor + (randf() * 0.25 if static_floor > 0.0 and randf() < 0.08 else 0.0),
		delta * 3.5)
	pic_mat.set_shader_parameter("burst", burst)
	if talk_t > 0.12:
		chars_shown += delta * 42.0
	text_label.visible_ratio = clampf(chars_shown / maxf(1.0, text_label.text.length()), 0.0, 1.0)
	bars.queue_redraw()
	timer -= delta
	if timer <= 0.0:
		if current.get("last", false):
			talks_done += 1
		current = {}
		Game.speaking = ""
		Audio.radio_hiss(false)
		if queue.is_empty():
			Audio.play("radio_off", -12.0)


func _apply_open() -> void:
	# opens like an old screen: a thin line that grows to full height
	var k := ease(open_k, 0.4)
	scale = Vector2(1.0, maxf(0.04, k))
	modulate.a = clampf(open_k * 1.6, 0.0, 1.0)


func _draw_bars() -> void:
	# a little signal meter that jitters while someone talks
	var col := Game.color_of(speaking_id) if speaking_id != "" else Color.WHITE
	for i in 4:
		var h := 3.0 + i * 3.0
		var on := current.size() > 0 and (i < 2 or randf() < 0.75 - i * 0.12)
		bars.draw_rect(Rect2(Vector2(i * 9, 12 - h), Vector2(6, h)), Color(col, 0.9 if on else 0.2))
