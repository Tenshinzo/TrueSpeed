class_name Hud
extends CanvasLayer
## Tacho, Ganganzeige, Minimap, Weltkarte, Randeffekt und Pausenmenü.

signal grass_toggled(on: bool)
signal calm_toggled(on: bool)

const SETTINGS := "user://settings.cfg"
const HELP := [
	["W A S D", "Fahren, lenken, bremsen"],
	["Maus", "Umsehen und lenken, im Flug auch hoch und runter"],
	["E oder linke Maustaste", "Hochschalten"],
	["Q", "Herunterschalten"],
	["Leertaste", "Springen, im Flug steigen"],
	["Strg oder rechte Maustaste", "Schneller landen, im Flug sinken"],
	["F", "Automatisch fahren"],
	["M", "Weltkarte"],
	["R", "Zurück zum Start"],
	["Gamepad", "RT Gas, RB / LB schalten, A springen, B abtauchen"],
]
const INK := Color(0.10, 0.08, 0.16)
const PAPER := Color(1.0, 0.98, 0.93)
const ACCENT := Color(1.0, 0.45, 0.2)
const CYAN := Color(0.35, 0.95, 1.0)
const PINK := Color(1.0, 0.42, 0.66)
const TRAIL_SECONDS := 40.0
const MINI := 120.0             ## Radius der Minimap

var effects := true
var places: Places
var runner: Runner
var sun := Vector3.UP
var map_open := false

var _speed := Label.new()
var _mach := Label.new()
var _hint := Label.new()
var _toast := Label.new()
var _toast_tween: Tween
var _fx := ColorRect.new()
var _dash := Control.new()
var _mini := ColorRect.new()
var _mini_mark := Control.new()
var _globe_back := ColorRect.new()
var _globe := ColorRect.new()
var _globe_mark := Control.new()
var _globe_center := Vector3.UP
var _globe_north := Vector3.FORWARD
var _zoom := 1.0
var _menu := ColorRect.new()
var _resume: Button
var _amount := 0.0
var _reach := 0.08
var _shock := 1.0
var _config := ConfigFile.new()
var _trail := PackedVector3Array()
var _trail_wait := 0.0
var _area := -1
var _area_label := Label.new()
var _area_tween: Tween


func _ready() -> void:
	_config.load(SETTINGS)
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/speed.gdshader")
	_fx.material = mat
	_fx.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_fx)

	_label(_speed, 76, Control.PRESET_BOTTOM_RIGHT, Rect2(-420, -196, 380, 90), HORIZONTAL_ALIGNMENT_RIGHT)
	_label(_mach, 24, Control.PRESET_BOTTOM_RIGHT, Rect2(-420, -112, 380, 34), HORIZONTAL_ALIGNMENT_RIGHT)
	_label(_hint, 22, Control.PRESET_BOTTOM_LEFT, Rect2(300, -74, 900, 40), HORIZONTAL_ALIGNMENT_LEFT)
	_label(_toast, 40, Control.PRESET_CENTER_TOP, Rect2(-500, 130, 1000, 60), HORIZONTAL_ALIGNMENT_CENTER)
	_toast.modulate.a = 0.0
	_label(_area_label, 30, Control.PRESET_BOTTOM_LEFT, Rect2(32, -322, 600, 44), HORIZONTAL_ALIGNMENT_LEFT)
	_hint.text = "W fahren    E hochschalten    S bremsen    M Karte    Esc Steuerung"
	create_tween().tween_property(_hint, "modulate:a", 0.0, 2.0).set_delay(16.0)

	_dash.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_dash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dash.draw.connect(_draw_dash)
	add_child(_dash)

	_map_rect(_mini, false)
	_mini.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_mini.offset_left = 32
	_mini.offset_top = -272
	_mini.offset_right = 272
	_mini.offset_bottom = -32
	add_child(_mini)
	_mini_mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mini_mark.draw.connect(_draw_mini)
	_mini.add_child(_mini_mark)

	_build_globe()
	_build_menu()


func _map_rect(rect: ColorRect, globe: bool) -> void:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/map.gdshader")
	mat.set_shader_parameter("world", preload("res://assets/planet_map.webp"))
	mat.set_shader_parameter("globe", globe)
	for i in 2:
		var way := places.highways[i]
		var key := "road" if i == 0 else "road2"
		mat.set_shader_parameter(key + "_a", way.a)
		mat.set_shader_parameter(key + "_b", way.b)
		mat.set_shader_parameter(key + "_n", way.n)
		mat.set_shader_parameter(key + "_wave", Vector4(way.wave_1.x, way.wave_1.y, way.wave_2.x, way.wave_2.y))
		mat.set_shader_parameter(key + "_shift", Vector2(way.wave_1.z, way.wave_2.z))
	rect.material = mat
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE


func _label(l: Label, size: int, preset: Control.LayoutPreset, box: Rect2, align: HorizontalAlignment) -> void:
	l.set_anchors_preset(preset)
	l.offset_left = box.position.x
	l.offset_top = box.position.y
	l.offset_right = box.end.x
	l.offset_bottom = box.end.y
	l.horizontal_alignment = align
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", PAPER)
	# Dicke Tuschekontur passend zum Zeichenstil
	l.add_theme_color_override("font_outline_color", INK)
	l.add_theme_constant_override("outline_size", maxi(8, size / 5))
	add_child(l)


func update(delta: float) -> void:
	var s := runner.speed
	_speed.text = _thousands(roundi(s * 3.6))
	_mach.text = "km/h    Mach " + ("%.2f" % (s / Runner.MACH)).replace(".", ",")
	_amount = lerpf(_amount, pow(clampf((s - 60.0) / 950.0, 0.0, 1.0), 0.55), 1.0 - exp(-4.0 * delta))
	_shock = minf(1.0, _shock + delta * 1.5)
	_fx.visible = effects and (_amount > 0.02 or _shock < 1.0)
	var fx: ShaderMaterial = _fx.material
	fx.set_shader_parameter("amount", _amount)
	fx.set_shader_parameter("shock", _shock)
	fx.set_shader_parameter("aspect", _fx.size.x / maxf(_fx.size.y, 1.0))
	_dash.queue_redraw()

	var m: ShaderMaterial = _mini.material
	m.set_shader_parameter("up_dir", runner.up)
	m.set_shader_parameter("fwd_dir", runner.aim)
	m.set_shader_parameter("sun_dir", sun)
	_reach = lerpf(_reach, lerpf(2600.0, 11000.0, clampf(s / 1000.0, 0.0, 1.0)) / Planet.RADIUS, 1.0 - exp(-2.0 * delta))
	m.set_shader_parameter("reach", _reach)
	_mini_mark.queue_redraw()
	if map_open:
		_refresh_globe()

	_trail_wait -= delta
	if _trail_wait <= 0.0:
		_trail_wait = 0.2
		_trail.append(runner.up)
		if _trail.size() > int(TRAIL_SECONDS / 0.2):
			_trail.remove_at(0)
		_check_area()


func clear_trail() -> void:
	_trail.clear()


## true, solange Menü oder Karte offen sind. Die Welt läuft dabei weiter.
func busy() -> bool:
	return _menu.visible or map_open


func _check_area() -> void:
	var a := places.area_at(runner.up)
	if a == _area:
		return
	_area = a
	_area_label.text = places.areas[a].name
	_area_label.modulate.a = 0.0
	if _area_tween:
		_area_tween.kill()
	_area_tween = create_tween()
	_area_tween.tween_property(_area_label, "modulate:a", 1.0, 0.4)


func shock() -> void:
	_shock = 0.0


func toast(text: String, color := PAPER) -> void:
	_toast.text = text
	_toast.add_theme_color_override("font_color", color)
	_toast.modulate.a = 1.0
	if _toast_tween:
		_toast_tween.kill()
	_toast_tween = create_tween()
	_toast_tween.tween_property(_toast, "modulate:a", 0.0, 0.7).set_delay(0.7)


static func _thousands(v: int) -> String:
	return str(v) if v < 1000 else "%d.%03d" % [v / 1000, v % 1000]


# --- Ganganzeige --------------------------------------------------------------

func _draw_dash() -> void:
	var r := runner
	var font := _dash.get_theme_default_font()
	var w := 78.0
	var x0 := -40.0 - w * 4.0
	var y := -62.0
	for i in 4:
		var box := Rect2(x0 + i * w, y, w - 6.0, 30.0)
		var skew := PackedVector2Array([box.position + Vector2(7, 0), box.position + Vector2(box.size.x + 7, 0),
			box.end + Vector2(-3, 0), box.position + Vector2(-3, box.size.y)])
		var col := Color(INK, 0.55)
		if i == r.gear:
			col = ACCENT
		elif i < r.gear:
			col = Color(ACCENT, 0.45)
		_dash.draw_colored_polygon(skew, col)
		_dash.draw_polyline(skew + PackedVector2Array([skew[0]]), INK, 3.0, true)
		_dash.draw_string(font, box.position + Vector2(0, 22), str(i + 1), HORIZONTAL_ALIGNMENT_CENTER, box.size.x + 4, 18, PAPER)
	_text(font, Vector2(x0, y - 132), _state_name(), 26, CYAN if r.on_track() else PAPER)

	# Balken bis zum nächsten Gang
	var bar := Rect2(x0, y + 38.0, w * 4.0 - 4.0, 9.0)
	_dash.draw_rect(bar.grow(3.0), INK)
	var k := 1.0
	if r.gear < Runner.FLIGHT and r.gear > Runner.RUN:
		k = clampf(r.speed / float(Runner.GEARS[r.gear + 1].ab), 0.0, 1.0)
	_dash.draw_rect(Rect2(bar.position, Vector2(bar.size.x * k, bar.size.y)), CYAN if k >= 1.0 else PAPER)

	if r.swimming:
		_prompt(font, "LEERTASTE: raus aus dem Wasser", PAPER)
	elif r.gear == Runner.RUN and _amount < 0.1:
		_prompt(font, "E  AUFS BOARD!", PAPER)
	elif r.shift_ready >= 0.0:
		var fresh := r.shift_ready < r.perfect_window
		if fresh or fmod(r.shift_ready, 0.7) < 0.45 and r.shift_ready < 6.0:
			var next: String = Runner.GEARS[r.gear + 1].name
			_prompt(font, "E  %s!" % next.to_upper(), CYAN if fresh else PAPER)


func _state_name() -> String:
	if runner.swimming:
		return "Im Wasser"
	if runner.on_rail:
		return "Highway"
	if runner.on_pipe:
		return "Pipeline"
	if runner.on_stunt:
		return runner._stunt.title
	return Runner.GEARS[runner.gear].name


func _prompt(font: Font, text: String, c: Color) -> void:
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 38).x
	var mid := -_fx.size.x * 0.5
	_text(font, Vector2(mid - width * 0.5, -150), text, 38, c)


func _text(font: Font, p: Vector2, text: String, size: int, c: Color) -> void:
	_dash.draw_string_outline(font, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, maxi(8, size / 4), INK)
	_dash.draw_string(font, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, c)


func _arrow(on: Control, p: Vector2, angle: float) -> void:
	var pts := PackedVector2Array()
	for v: Vector2 in [Vector2(0, -15), Vector2(10, 11), Vector2(0, 5), Vector2(-10, 11)]:
		pts.append(p + v.rotated(angle))
	on.draw_polyline(pts + PackedVector2Array([pts[0], pts[1]]), INK, 7.0, true)
	on.draw_colored_polygon(pts, ACCENT)


# --- Minimap ------------------------------------------------------------------------

func _to_mini(d: Vector3) -> Vector2:
	var a := runner.up.angle_to(d)
	var flat := d - runner.up * d.dot(runner.up)
	if a < 0.000001:
		return Vector2(MINI, MINI)
	flat = flat.normalized()
	var p := Vector2(flat.dot(runner.aim.cross(runner.up)), -flat.dot(runner.aim))
	return Vector2(MINI, MINI) + p * (a / _reach * MINI)


func _mini_line(dirs: PackedVector3Array, step: int, c: Color, width: float, fade := false) -> void:
	var before := Vector2.INF
	var i := 0
	while i < dirs.size():
		var p := _to_mini(dirs[i])
		if p.distance_to(Vector2(MINI, MINI)) > MINI * 0.94:
			p = Vector2.INF
		if p.is_finite() and before.is_finite():
			var col := c
			if fade:
				col.a = float(i) / dirs.size()
			_mini_mark.draw_line(before, p, col, width, true)
		before = p
		i += step


func _draw_mini() -> void:
	for q in places.pipes:
		if q.middle.angle_to(runner.up) < _reach + 0.12:
			_mini_line(q.dirs, 4, ACCENT, 4.0)
	for s in places.stunts:
		if s.middle.angle_to(runner.up) < _reach + 0.12:
			_mini_line(s.dirs, 12, PINK, 4.0)
	_mini_line(_trail + PackedVector3Array([runner.up]), 1, PAPER, 3.5, true)
	_arrow(_mini_mark, Vector2(MINI, MINI), 0.0)


# --- Weltkarte ------------------------------------------------------------------

func _build_globe() -> void:
	_globe_back.color = Color(0.07, 0.08, 0.18, 0.88)
	_globe_back.set_anchors_preset(Control.PRESET_FULL_RECT)
	_globe_back.visible = false
	_globe_back.gui_input.connect(_globe_input)
	add_child(_globe_back)
	_map_rect(_globe, true)
	_globe_back.add_child(_globe)
	_globe_mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_globe_mark.draw.connect(_draw_globe_mark)
	_globe_back.add_child(_globe_mark)
	var info := Label.new()
	info.text = "Weltkarte    Ziehen: drehen    Mausrad: zoomen    M oder Esc: schließen\nUmfang 200 km, blau: Highways    orange: Pipelines    pink: Loopings, Spiralen, Brücken    weiß: deine letzten 40 Sekunden"
	info.position = Vector2(40, 30)
	info.add_theme_font_size_override("font_size", 22)
	info.add_theme_color_override("font_outline_color", INK)
	info.add_theme_constant_override("outline_size", 8)
	_globe_back.add_child(info)


func set_map(on: bool) -> void:
	map_open = on
	_globe_back.visible = on
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if on else Input.MOUSE_MODE_CAPTURED
	if on:
		_zoom = 1.0
		_globe_center = runner.up
		_globe_north = (Vector3.UP - runner.up * runner.up.y)
		if _globe_north.length() < 0.05:
			_globe_north = runner.aim
		_globe_north = _globe_north.normalized()
		_refresh_globe()


func _globe_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion and e.button_mask & MOUSE_BUTTON_MASK_LEFT:
		var k: float = 1.0 / (_globe_radius() * _zoom)
		var right := _globe_north.cross(_globe_center)
		_globe_center = (_globe_center - right * e.relative.x * k + _globe_north * e.relative.y * k).normalized()
		_globe_north = (_globe_north - _globe_center * _globe_north.dot(_globe_center)).normalized()
	elif e is InputEventMouseButton and e.pressed:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP:
			_zoom = minf(_zoom * 1.2, 8.0)
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_zoom = maxf(_zoom / 1.2, 1.0)
	_refresh_globe()


func _globe_radius() -> float:
	return _globe_back.size.y * 0.5 / 1.15


func _refresh_globe() -> void:
	# Quadrat über den ganzen Schirm, damit der Globus beim Zoomen nicht abgeschnitten wird.
	var side := maxf(_globe_back.size.x, _globe_back.size.y)
	_globe.size = Vector2(side, side)
	_globe.position = (_globe_back.size - _globe.size) * 0.5
	var m: ShaderMaterial = _globe.material
	m.set_shader_parameter("up_dir", _globe_center)
	m.set_shader_parameter("fwd_dir", _globe_north)
	m.set_shader_parameter("sun_dir", sun)
	m.set_shader_parameter("zoom", _zoom * _globe_radius() * 2.0 / side)
	_globe_mark.queue_redraw()


func _to_globe(d: Vector3) -> Vector2:
	if d.dot(_globe_center) < 0.05:
		return Vector2.INF
	var right := _globe_north.cross(_globe_center)
	return _globe_back.size * 0.5 + Vector2(d.dot(right), -d.dot(_globe_north)) * _globe_radius() * _zoom


func _globe_line(dirs: PackedVector3Array, step: int, c: Color, width: float) -> void:
	var before := Vector2.INF
	for i in range(0, dirs.size(), step):
		var p := _to_globe(dirs[i])
		if p.is_finite() and before.is_finite():
			_globe_mark.draw_line(before, p, c, width, true)
		before = p


func _draw_globe_mark() -> void:
	for q in places.pipes:
		_globe_line(q.dirs, 5, ACCENT, 4.0)
	for s in places.stunts:
		_globe_line(s.dirs, 16, PINK, 4.0)
	_globe_line(_trail + PackedVector3Array([runner.up]), 1, INK, 8.0)
	_globe_line(_trail + PackedVector3Array([runner.up]), 1, PAPER, 4.0)
	var font := _globe_mark.get_theme_default_font()
	for area in places.areas:
		var p := _to_globe(area.dir)
		if not p.is_finite() or area.dir.dot(_globe_center) < 0.3:
			continue
		var w := font.get_string_size(area.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
		p.x -= w * 0.5
		_globe_mark.draw_string_outline(font, p, area.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, 8, INK)
		_globe_mark.draw_string(font, p, area.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, PAPER)
	var me := _to_globe(runner.up)
	if me.is_finite():
		var f := Vector2(runner.fwd.dot(_globe_north.cross(_globe_center)), -runner.fwd.dot(_globe_north))
		_arrow(_globe_mark, me, f.angle() + PI * 0.5)


# --- Menü -------------------------------------------------------------------------

func open_menu(on: bool) -> void:
	if on and map_open:
		set_map(false)
	_menu.visible = on
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if on else Input.MOUSE_MODE_CAPTURED
	if on:
		_resume.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("map") and not _menu.visible:
		set_map(not map_open)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("pause"):
		if map_open:
			set_map(false)
		else:
			open_menu(not _menu.visible)
		get_viewport().set_input_as_handled()


func _save(key: String, value: Variant) -> void:
	_config.set_value("spiel", key, value)
	_config.save(SETTINGS)


func _build_menu() -> void:
	_menu.color = Color(0.07, 0.08, 0.18, 0.82)
	_menu.set_anchors_preset(Control.PRESET_FULL_RECT)
	_menu.visible = false
	add_child(_menu)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_menu.add_child(center)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	center.add_child(box)
	var title := Label.new()
	title.text = "Menü"
	title.add_theme_font_size_override("font_size", 48)
	box.add_child(title)
	var note := Label.new()
	note.text = "Die Welt läuft im Hintergrund weiter."
	note.add_theme_font_size_override("font_size", 19)
	note.modulate.a = 0.7
	box.add_child(note)
	_resume = _button(box, "Weiter", func() -> void: open_menu(false))
	_volume_slider(box)
	_check(box, "gras", "Gras anzeigen", true, func(on: bool) -> void: grass_toggled.emit(on))
	_check(box, "effekte", "Tempo-Effekte am Bildrand", true, func(on: bool) -> void: effects = on)
	_check(box, "ruhig", "Ruhige Kamera", false, func(on: bool) -> void: calm_toggled.emit(on))
	_button(box, "Beenden", func() -> void: get_tree().quit())
	var help := GridContainer.new()
	help.columns = 2
	help.add_theme_constant_override("h_separation", 28)
	box.add_child(help)
	for row: Array in HELP:
		for i in 2:
			var l := Label.new()
			l.text = row[i]
			l.add_theme_font_size_override("font_size", 19)
			l.modulate.a = 1.0 if i == 0 else 0.8
			help.add_child(l)


func _volume_slider(box: Container) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	box.add_child(row)
	var name_label := Label.new()
	name_label.text = "Lautstärke"
	name_label.add_theme_font_size_override("font_size", 22)
	row.add_child(name_label)
	var slider := HSlider.new()
	slider.max_value = 100.0
	slider.step = 1.0
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(slider)
	var number := Label.new()
	number.custom_minimum_size.x = 64
	number.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	number.add_theme_font_size_override("font_size", 22)
	row.add_child(number)
	slider.value_changed.connect(func(v: float) -> void:
		number.text = "%d %%" % v
		Sounds.set_volume(v / 100.0))
	slider.drag_ended.connect(func(_c: bool) -> void: _save("lautstaerke", slider.value))
	slider.focus_exited.connect(func() -> void: _save("lautstaerke", slider.value))
	slider.value = _config.get_value("spiel", "lautstaerke", 50.0)


func _button(box: Container, text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(420, 46)
	b.add_theme_font_size_override("font_size", 22)
	b.pressed.connect(action)
	box.add_child(b)
	return b


func _check(box: Container, key: String, text: String, standard: bool, action: Callable) -> void:
	var c := CheckButton.new()
	c.text = text
	c.add_theme_font_size_override("font_size", 22)
	c.button_pressed = _config.get_value("spiel", key, standard)
	c.toggled.connect(func(on: bool) -> void:
		action.call(on)
		_save(key, on))
	box.add_child(c)
	if c.button_pressed != standard:
		action.call_deferred(c.button_pressed)
