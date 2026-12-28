class_name Intro
extends CanvasLayer
## Vorgeschichte als Bildfolge mit Erzähler, 90 Sekunden. Läuft beim allerersten Start und jederzeit über das Menü.

signal finished

const FOLDER := "res://assets/intro/"
const LENGTH := 89.69
const BLEND := 0.9
## Bild, Beginn, Zoom und Mitte am Anfang, Zoom und Mitte am Ende
const SHOTS: Array[Array] = [
	["i01", 0.0, Vector3(1.0, 0.5, 0.5), Vector3(1.12, 0.56, 0.5)],
	["i02", 9.97, Vector3(1.12, 0.52, 0.42), Vector3(1.02, 0.5, 0.5)],
	["i03", 20.10, Vector3(1.02, 0.5, 0.5), Vector3(1.13, 0.44, 0.52)],
	["i04", 31.18, Vector3(1.14, 0.5, 0.55), Vector3(1.02, 0.5, 0.5)],
	["i05", 39.34, Vector3(1.02, 0.5, 0.5), Vector3(1.16, 0.55, 0.44)],
	["i06g5", 47.57, Vector3(1.0, 0.5, 0.5), Vector3(1.05, 0.52, 0.5)],
	["i06", 53.06, Vector3(1.02, 0.5, 0.5), Vector3(1.14, 0.5, 0.46)],
	["i07", 60.67, Vector3(1.02, 0.5, 0.5), Vector3(1.16, 0.44, 0.55)],
	["i08", 69.11, Vector3(1.18, 0.46, 0.42), Vector3(1.02, 0.5, 0.5)],
	["i09", 74.73, Vector3(1.03, 0.52, 0.5), Vector3(1.15, 0.47, 0.5)],
	["i10", 80.26, Vector3(1.14, 0.5, 0.55), Vector3(1.0, 0.5, 0.5)],
]
const GLOBE := 5                 ## Hier gehen die Leuchttürme aus, einer nach dem anderen (i06g5 bis i06g0).
const LINES: Array[Array] = [
	[1.7, 5.9, "Far from any other star, there is a small world."],
	[5.95, 9.72, "A day here is over in half an hour."],
	[10.87, 13.0, "But nobody feared the night."],
	[13.05, 19.85, "Five Lighthouses stood against it,\nand where their light fell, people were safe."],
	[21.0, 24.75, "That light did not live in the towers. It was carried."],
	[24.8, 30.93, "Runners brought it, from city to city,\nwith a piece of the sun in their chest."],
	[32.19, 34.1, "Then the roads grew quiet."],
	[34.15, 38.79, "The Runners stopped coming,\nand nobody remembers why."],
	[40.34, 46.82, "And in the far south, where the sun never rises,\nsomething noticed."],
	[48.37, 52.01, "One by one, the Lighthouses went out."],
	[53.86, 56.95, "Now the night belongs to the Great Shadow."],
	[57.0, 59.92, "And whoever it catches, fades."],
	[61.97, 68.46, "But at the top of the world, under years of snow,\none Runner was only sleeping."],
	[70.51, 73.78, "And this morning, the sun found you."],
	[75.53, 77.1, "Stay in the light."],
	[77.15, 80.01, "Be faster than the night."],
	[81.16, 84.14, "And bring the Lighthouses back."],
]
const TITLE_AT := 84.2

var running := false
var _time := 0.0
var _canvas := Control.new()
var _line := Label.new()
var _title := Label.new()
var _hint := Label.new()
var _voice := AudioStreamPlayer.new()
var _music := AudioStreamPlayer.new()
var _pictures := {}
var _talk := 0.0


func _ready() -> void:
	layer = 80
	visible = false
	_canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_canvas.draw.connect(_paint)
	add_child(_canvas)
	for l: Label in [_line, _title, _hint]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.add_theme_color_override("font_shadow_color", Color(0.03, 0.02, 0.08, 0.85))
		l.add_theme_constant_override("shadow_outline_size", 14)
		l.add_theme_constant_override("shadow_offset_x", 0)
		l.add_theme_constant_override("shadow_offset_y", 2)
		_canvas.add_child(l)
	_line.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_line.offset_top = -210.0
	_line.offset_bottom = -64.0
	_line.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_line.add_theme_font_size_override("font_size", 40)
	_line.add_theme_color_override("font_color", Color(1.0, 0.98, 0.95))
	_title.text = "TRUESPEED"
	_title.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_title.offset_top = 130.0
	var bold := FontVariation.new()
	bold.base_font = ThemeDB.fallback_font
	bold.variation_embolden = 1.1
	bold.variation_transform = Transform2D(Vector2(1, 0), Vector2(0.18, 1), Vector2.ZERO)
	_title.add_theme_font_override("font", bold)
	_title.add_theme_font_size_override("font_size", 150)
	_title.add_theme_color_override("font_color", Color(1.0, 0.98, 0.95))
	_hint.text = "Space: skip"
	_hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_hint.offset_left = -220.0
	_hint.offset_top = -52.0
	_hint.add_theme_font_size_override("font_size", 20)
	_voice.bus = Sounds.voice_bus()
	_music.bus = Sounds.bus(&"Musik")
	add_child(_voice)
	add_child(_music)


func run() -> void:
	if running:
		return
	running = true
	visible = true
	_time = 0.0
	_talk = 0.0
	_fetch(0)
	_voice.stream = load(FOLDER + "voice.ogg")
	_music.stream = load(FOLDER + "music.ogg")
	_voice.play()
	_music.play()


func stop() -> void:
	if not running:
		return
	running = false
	visible = false
	_voice.stop()
	_music.stop()
	_pictures.clear()
	_voice.stream = null
	_music.stream = null
	finished.emit()


func _input(event: InputEvent) -> void:
	if not running:
		return
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("ui_accept") or event.is_action_pressed("jump"):
		stop()
	get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if not running:
		return
	# Der Ton gibt den Takt vor, sonst laufen Bild und Stimme bei Rucklern auseinander.
	_time += delta
	var heard := _voice.get_playback_position()
	if _voice.playing and absf(heard - _time) > 0.12:
		_time = heard
	if _time >= LENGTH:
		stop()
		return
	var said := ""
	var clear := 0.0
	for l in LINES:
		if _time > l[0] - 0.05 and _time < l[1] + 0.05:
			said = l[2]
			clear = clampf(minf(_time - l[0], l[1] - _time) / 0.25 + 0.2, 0.0, 1.0)
	if said:
		_line.text = said
	_line.modulate.a = clear
	_talk = move_toward(_talk, 1.0 if said else 0.0, delta * 2.0)
	_music.volume_db = -5.0 * _talk + linear_to_db(clampf((LENGTH - _time) / 1.4, 0.0001, 1.0))
	_title.modulate.a = smoothstep(0.0, 1.0, _time - TITLE_AT)
	_hint.modulate.a = 0.65 * clampf(7.0 - _time, 0.0, 1.0)
	_canvas.queue_redraw()


## Hält das laufende und das nächste Bild bereit.
func _fetch(k: int) -> void:
	var want: Array[String] = []
	for i in range(k, mini(k + 2, SHOTS.size())):
		want.append(SHOTS[i][0])
		if i == GLOBE:
			for n in 5:
				want.append("i06g%d" % n)
	if k > 0:
		want.append(SHOTS[k - 1][0])
		if k - 1 == GLOBE:
			want.append("i06g0")
	for old: String in _pictures.keys():
		if old not in want:
			_pictures.erase(old)
	for title in want:
		if not _pictures.has(title):
			ResourceLoader.load_threaded_request(FOLDER + title + ".webp")
			_pictures[title] = null


func _picture(title: String) -> Texture2D:
	if not _pictures.get(title):
		_pictures[title] = ResourceLoader.load_threaded_get(FOLDER + title + ".webp") if _pictures.has(title) else load(FOLDER + title + ".webp")
	return _pictures[title]


func _paint() -> void:
	_canvas.draw_rect(Rect2(Vector2.ZERO, _canvas.size), Color.BLACK)
	if not running:
		return
	var k := 0
	while k + 1 < SHOTS.size() and _time + BLEND * 0.5 >= SHOTS[k + 1][1]:
		k += 1
	_fetch(k)
	var light := clampf(minf(_time / 1.2, (LENGTH - _time) / 1.4), 0.0, 1.0)
	var u: float = (_time - SHOTS[k][1] + BLEND * 0.5) / BLEND
	if k and u < 1.0:
		_shot(k - 1, light, 1.0)
		_shot(k, light, u)
	else:
		_shot(k, light, 1.0)


func _shot(k: int, light: float, alpha: float) -> void:
	var s := SHOTS[k]
	var end: float = SHOTS[k + 1][1] if k + 1 < SHOTS.size() else LENGTH
	var u := clampf((_time - s[1] + BLEND * 0.5) / (end - s[1] + BLEND), 0.0, 1.0)
	u = 0.75 * u + 0.25 * smoothstep(0.0, 1.0, u)
	var at: Vector3 = (s[2] as Vector3).lerp(s[3], u)
	if k != GLOBE:
		_draw_zoomed(_picture(s[0]), at, light, alpha)
		return
	# Alle 0,75 Sekunden erlischt einer der fünf Türme.
	var t: float = _time - s[1] - 0.9
	var off := clampi(ceili(t / 0.75), 0, 5)
	var part := clampf((t - (off - 1) * 0.75) / 0.3, 0.0, 1.0) if off else 1.0
	if off and part < 1.0:
		_draw_zoomed(_picture("i06g%d" % (6 - off)), at, light, alpha)
	_draw_zoomed(_picture("i06g%d" % (5 - off)), at, light, alpha * part)


## Füllt den Bildschirm, at.x = Zoom, at.y und at.z = Bildmitte als Anteil
func _draw_zoomed(tex: Texture2D, at: Vector3, light: float, alpha: float) -> void:
	var full := tex.get_size()
	var room := _canvas.size
	var part := full / at.x
	if room.x / room.y > full.x / full.y:
		part.y = part.x * room.y / room.x
	else:
		part.x = part.y * room.x / room.y
	var from := (Vector2(at.y, at.z) * full - part * 0.5).clamp(Vector2.ZERO, full - part)
	_canvas.draw_texture_rect_region(tex, Rect2(Vector2.ZERO, room), Rect2(from, part), Color(light, light, light, alpha))
