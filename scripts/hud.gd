class_name Hud
extends CanvasLayer
## Tacho, Ganganzeige, Minimap, Weltkarte und Randeffekt. Menü und Chat hängen mit dran.

const INK := Color(0.10, 0.08, 0.16)
const PAPER := Color(1.0, 0.98, 0.93)
const ACCENT := Color(1.0, 0.45, 0.2)
const CYAN := Color(0.35, 0.95, 1.0)
const PINK := Color(1.0, 0.42, 0.66)
const ONTO := Color(1.0, 0.86, 0.2)       ## Auffahrten
const OFF := Color(1.0, 0.36, 0.62)       ## Abfahrten
const GOAL := Color(0.72, 0.45, 1.0)      ## Navigationspunkt
const TRAIL_SECONDS := 40.0
const MINI := 120.0             ## Radius der Minimap

var edge_blur := 1.0            ## Unschärfe am Rand, solange die volle Bewegungsunschärfe aus ist
var places: Places
var runner: Runner
var sun_lon := 0.0
var fade: Fade
var map_open := false
var goal := Vector3.ZERO        ## Richtung zum Navigationspunkt, null = keiner gesetzt
var net: Net
var mic: Mic
var menu := Menu.new()
var chat := Chat.new()
var deliveries := CourierUi.new()
var guide := Guide.new()
var skill := SkillUi.new()
var trial: Trial
var cities: Cities
var camps: Camps
var drills: Drills
var city := CityUi.new()

var _speed := Label.new()
var _mach := Label.new()
var _hint := Label.new()
var _toast := Label.new()
var _toast_tween: Tween
var _fx := ColorRect.new()
var _gloom := ColorRect.new()
var _dash := Control.new()
var _mini := ColorRect.new()
var _mini_mark := Control.new()
var _mic_mark := Control.new()
var _globe_back := ColorRect.new()
var _globe := ColorRect.new()
var funds := Funds.new()             ## Highways und Spenden neben der Weltkarte
var _globe_mark := Control.new()
var _globe_center := Vector3.UP
var _globe_north := Vector3.FORWARD
var _zoom := 1.0
var _amount := 0.0
var _timing := 0.0               ## wie sichtbar die Leiste für den Schaltmoment ist
var _reach := 0.08
var _shock := 1.0
var _trail := PackedVector3Array()
var _trail_wait := 0.0
var _area_label := Label.new()
var fps := Label.new()
var blocked := func() -> bool: return false      ## offenes Erklärfenster
var _area_tween: Tween


func _ready() -> void:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/speed.gdshader")
	_fx.material = mat
	_fx.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_fx)
	var gloom := ShaderMaterial.new()
	gloom.shader = preload("res://shaders/fade.gdshader")
	gloom.set_shader_parameter("noise_tex", MeshKit.noise_texture())
	_gloom.material = gloom
	_gloom.set_anchors_preset(Control.PRESET_FULL_RECT)
	_gloom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_gloom)

	_label(_speed, 76, Control.PRESET_BOTTOM_RIGHT, Rect2(-420, -218, 380, 90), HORIZONTAL_ALIGNMENT_RIGHT)
	_label(_mach, 24, Control.PRESET_BOTTOM_RIGHT, Rect2(-420, -134, 380, 34), HORIZONTAL_ALIGNMENT_RIGHT)
	_label(_hint, 22, Control.PRESET_BOTTOM_LEFT, Rect2(300, -74, 900, 40), HORIZONTAL_ALIGNMENT_LEFT)
	_label(_toast, 40, Control.PRESET_CENTER_TOP, Rect2(-500, 130, 1000, 60), HORIZONTAL_ALIGNMENT_CENTER)
	_toast.modulate.a = 0.0
	_label(fps, 20, Control.PRESET_TOP_LEFT, Rect2(16, 10, 160, 28), HORIZONTAL_ALIGNMENT_LEFT)
	_label(_area_label, 30, Control.PRESET_BOTTOM_LEFT, Rect2(32, -322, 600, 44), HORIZONTAL_ALIGNMENT_LEFT)
	_hint.text = "W ride    E shift up    Left mouse drift    M map    Esc menu    Enter chat"
	create_tween().tween_property(_hint, "modulate:a", 0.0, 2.0).set_delay(16.0)

	# Über das ganze Bild: Ein Control ohne eigene Größe zeichnet Godot in 4K gar nicht.
	_dash.set_anchors_preset(Control.PRESET_FULL_RECT)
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
	_mini_mark.set_anchors_preset(Control.PRESET_FULL_RECT)
	_mini_mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mini_mark.draw.connect(_draw_mini)
	_mini.add_child(_mini_mark)

	_mic_mark.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_mic_mark.offset_left = 254
	_mic_mark.offset_top = -274
	_mic_mark.offset_right = 302
	_mic_mark.offset_bottom = -226
	_mic_mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mic_mark.draw.connect(_draw_mic)
	add_child(_mic_mark)

	add_child(skill)
	skill.setup(runner, trial, self)
	add_child(city)
	city.setup(cities, self)
	add_child(guide)
	add_child(deliveries)
	deliveries.toggled.connect(func(on: bool) -> void:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if on else Input.MOUSE_MODE_CAPTURED)
	guide.setup(runner, self)
	_build_globe()
	menu.net = net
	menu.trial = trial
	menu.describe = _describe
	menu.closed.connect(open_menu.bind(false))
	chat.alone = func() -> bool: return not net.active()
	add_child(chat)
	add_child(menu)


func _map_rect(rect: ColorRect, globe: bool) -> void:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/map.gdshader")
	mat.set_shader_parameter("world", preload("res://assets/planet_map.webp"))
	mat.set_shader_parameter("globe", globe)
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
	_mach.text = "km/h    Mach " + ("%.2f" % (s / Runner.MACH))
	_amount = lerpf(_amount, pow(clampf((s - 60.0) / 950.0, 0.0, 1.0), 0.55), 1.0 - exp(-4.0 * delta))
	_shock = minf(1.0, _shock + delta * 1.5)
	_fx.visible = _amount * edge_blur > 0.02 or _shock < 1.0
	var fx: ShaderMaterial = _fx.material
	fx.set_shader_parameter("amount", _amount * edge_blur)
	fx.set_shader_parameter("shock", _shock)
	fx.set_shader_parameter("aspect", _fx.size.x / maxf(_fx.size.y, 1.0))
	_dash.queue_redraw()
	# Gehört zur Spielregel und lässt sich deshalb nicht abschalten.
	var danger := (1.0 - runner.skill.light) * lerpf(0.25, 1.0, smoothstep(0.6, 0.0, runner.skill.energy))
	_gloom.visible = danger > 0.02 or fade.amount() > 0.0
	var gloom: ShaderMaterial = _gloom.material
	gloom.set_shader_parameter("danger", danger)
	gloom.set_shader_parameter("amount", fade.amount())
	gloom.set_shader_parameter("aspect", _gloom.size.x / maxf(_gloom.size.y, 1.0))

	var m: ShaderMaterial = _mini.material
	m.set_shader_parameter("up_dir", runner.up)
	m.set_shader_parameter("fwd_dir", runner.aim)
	m.set_shader_parameter("sun_lon", sun_lon)
	_reach = lerpf(_reach, lerpf(2600.0, 11000.0, clampf(s / 1000.0, 0.0, 1.0)) / Planet.RADIUS, 1.0 - exp(-2.0 * delta))
	m.set_shader_parameter("reach", _reach)
	deliveries.update(delta)
	guide.update(delta)
	skill.update(delta)
	city.update(delta)
	_hint.visible = guide.showing().is_empty() and not guide.hushed
	city.visible = not guide.hushed
	deliveries.show_strip(not guide.hushed)
	_mini_mark.queue_redraw()
	_mic_mark.queue_redraw()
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


## true, solange Menü, Karte oder Chatzeile offen sind. Die Welt läuft dabei weiter.
func busy() -> bool:
	return menu.visible or map_open or chat.typing or deliveries.panel_open or blocked.call()


func _check_area() -> void:
	var a := places.area_at(runner.up)
	var title: String = places.areas[a].name
	# In der Nähe einer Stadt zählt ihr Name.
	for i in cities.towers.size():
		if cities.towers[i].distance_to(runner.up) * Planet.RADIUS < 900.0:
			title = cities.title(i)
	if runner.up.distance_to(cities.base) * Planet.RADIUS < 200.0:
		title = "Base"
	if title == _area_label.text:
		return
	_area_label.text = title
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
	return str(v) if v < 1000 else "%d,%03d" % [v / 1000, v % 1000]


# --- Ganganzeige --------------------------------------------------------------

func _draw_dash() -> void:
	var r := runner
	# Alles hier ist von der unteren rechten Ecke aus gemessen.
	_dash.draw_set_transform(_dash.size)
	var font := _dash.get_theme_default_font()
	var w := 78.0
	var x0 := -40.0 - w * 4.0
	var y := -84.0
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

	_draw_next(font, Rect2(x0, y + 38.0, w * 4.0 - 4.0, 26.0))
	_draw_timing(get_process_delta_time())

	if r.swimming:
		_prompt(font, "SPACE: get out of the water", PAPER)
	elif r.down():
		pass
	elif r.gear == Runner.RUN and _amount < 0.1 and r.can_go_higher():
		_prompt(font, "E  HOP ON THE BOARD!", PAPER)
	elif r.shift_ready >= 0.0:
		var fresh := r.shift_ready < r.perfect_window
		if fresh or fmod(r.shift_ready, 0.7) < 0.45 and r.shift_ready < 6.0:
			var next: String = Runner.GEARS[r.gear + 1].name
			_prompt(font, "E  %s!" % next.to_upper(), CYAN if fresh else PAPER, _above_guide(-84.0) - 44.0)


## Große Leiste in der Mitte: lädt sich mit dem Tempo auf. Am Schaltpunkt läuft die Marke durch das helle Feld,
## und wer dabei schaltet, schaltet perfekt.
func _draw_timing(delta: float) -> void:
	var r := runner
	var show := false
	var part := 0.0
	if r.gear > Runner.RUN and r.can_go_higher() and not r.swimming and not r.down():
		part = r.speed / float(Runner.GEARS[r.gear + 1].ab)
		show = part > 0.35 and r.shift_ready < r.perfect_window + 2.0
	_timing = move_toward(_timing, 1.0 if show else 0.0, delta * 5.0)
	if _timing <= 0.0 or not r.can_go_higher():
		return
	const WIDE := 460.0
	const ZONE := 0.76               ## ab hier beginnt das helle Feld
	var fresh := r.shift_ready >= 0.0 and r.shift_ready < r.perfect_window
	var late := r.shift_ready >= r.perfect_window
	var from := Vector2(-_fx.size.x * 0.5 - WIDE * 0.5, _above_guide(-84.0) - 26.0)
	var quad := func(a: float, b: float, grow: float) -> PackedVector2Array:
		return PackedVector2Array([from + Vector2(a * WIDE + 6 - grow, -grow), from + Vector2(b * WIDE + 6 + grow, -grow),
			from + Vector2(b * WIDE - 6 + grow, 26 + grow), from + Vector2(a * WIDE - 6 - grow, 26 + grow)])
	var fade := func(c: Color) -> Color: return Color(c, c.a * _timing)
	_dash.draw_colored_polygon(quad.call(0.0, 1.0, 5.0), fade.call(Color(INK, 0.85)))
	_dash.draw_colored_polygon(quad.call(ZONE, 1.0, 0.0), fade.call(CYAN if fresh else Color(CYAN, 0.2 if late else 0.45)))
	var at := ZONE * clampf(part, 0.0, 1.0)
	if fresh:
		at = lerpf(ZONE, 1.0, r.shift_ready / r.perfect_window)
	elif late:
		at = 1.0
	_dash.draw_colored_polygon(quad.call(0.0, minf(at, ZONE), 0.0), fade.call(ACCENT))
	if fresh:
		_dash.draw_polyline(quad.call(ZONE, 1.0, 3.0), fade.call(PAPER), 4.0, true)
	_dash.draw_colored_polygon(quad.call(maxf(at - 0.008, 0.0), minf(at + 0.008, 1.0), 5.0), fade.call(PAPER))


## Balken bis zum nächsten Gang: füllt sich mit dem Tempo und leuchtet, sobald man schalten kann.
func _draw_next(font: Font, bar: Rect2) -> void:
	var r := runner
	var full := Color(INK, 0.8)
	var quad := func(from: float, to: float) -> PackedVector2Array:
		return PackedVector2Array([bar.position + Vector2(from + 5, 0), bar.position + Vector2(to + 5, 0),
			bar.position + Vector2(to - 3, bar.size.y), bar.position + Vector2(from - 3, bar.size.y)])
	_dash.draw_colored_polygon(quad.call(0.0, bar.size.x), full)
	var k := 1.0
	var text := "TOP GEAR"
	var tint := Color(ACCENT, 0.5)
	if not r.can_go_higher():
		if r.gear == Runner.RUN:
			text = ""
			k = 0.0
	elif r.gear == Runner.RUN:
		text = "E   BOARD"
		tint = CYAN
	elif r.gear < Runner.FLIGHT:
		var from: float = Runner.GEARS[r.gear + 1].ab
		var next: String = Runner.GEARS[r.gear + 1].name
		k = clampf(r.speed / from, 0.0, 1.0)
		if k >= 1.0:
			# Kurz weiß pulsieren, solange der Schub für perfektes Schalten wartet
			text = "E   %s" % next.to_upper()
			tint = CYAN.lerp(Color.WHITE, 0.5 + 0.5 * sin(r.shift_ready * 24.0)) if r.shift_ready >= 0.0 and r.shift_ready < r.perfect_window else CYAN
		else:
			text = "%s AT %s KM/H" % [next.to_upper(), _thousands(roundi(from * 3.6 / 10.0) * 10)]
			tint = ACCENT
	if k > 0.02:
		_dash.draw_colored_polygon(quad.call(0.0, bar.size.x * k), tint)
	var rim: PackedVector2Array = quad.call(0.0, bar.size.x)
	_dash.draw_polyline(rim + PackedVector2Array([rim[0]]), INK, 3.0, true)
	var at := Vector2(bar.position.x, bar.position.y + 19.0)
	_dash.draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_CENTER, bar.size.x, 17, 6, INK)
	_dash.draw_string(font, at, text, HORIZONTAL_ALIGNMENT_CENTER, bar.size.x, 17, PAPER)


func _state_name() -> String:
	if runner.swimming:
		return "In the water"
	if runner.on_rail:
		if runner.on_ramp():
			return "Ramp"
		return "Inner lane" if runner.lane == 0 else "Outer lane"
	return Runner.GEARS[runner.gear].name


## Über dem Infotext, falls gerade einer steht
func _above_guide(y: float) -> float:
	return minf(y, guide.position.y - _fx.size.y - 18.0) if guide.visible else y


func _prompt(font: Font, text: String, c: Color, y := -150.0) -> void:
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 38).x
	var mid := -_fx.size.x * 0.5
	_text(font, Vector2(mid - width * 0.5, _above_guide(y)), text, 38, c)


func _text(font: Font, p: Vector2, text: String, size: int, c: Color) -> void:
	_dash.draw_string_outline(font, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, maxi(8, size / 4), INK)
	_dash.draw_string(font, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, c)


func _arrow(on: Control, p: Vector2, angle: float) -> void:
	var pts := PackedVector2Array()
	for v: Vector2 in [Vector2(0, -15), Vector2(10, 11), Vector2(0, 5), Vector2(-10, 11)]:
		pts.append(p + v.rotated(angle))
	on.draw_polyline(pts + PackedVector2Array([pts[0], pts[1]]), INK, 7.0, true)
	on.draw_colored_polygon(pts, ACCENT)


func _dot(on: Control, p: Vector2, c: Color, radius: float) -> void:
	on.draw_circle(p, radius + 3.0, INK)
	on.draw_circle(p, radius, c)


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
	for s in deliveries.finds.spots():
		var p := _inside_mini(s.dir)
		if p.is_finite():
			_dot(_mini_mark, p, Goods.info(s.good).color, 3.5)
	for t in camps.list:
		var p := _inside_mini(t.dir)
		if p.is_finite():
			_dot(_mini_mark, p, Beacon.FIRE if t.reach > 0.0 else PAPER, 5.0)
	for s in drills.spots:
		var p := _inside_mini(s.dir)
		if p.is_finite():
			_dot(_mini_mark, p, SkillUi.MEDAL_TINTS[Drills.medal_for(s.kind, drills.best(s))] if drills.best(s) > 0.0 else ONTO, 5.0)
	for c in runner.courses.list:
		if c.middle.angle_to(runner.up) < _reach + 0.12:
			_mini_line(c.trace, 1, INK, 7.0)
			_mini_line(c.trace, 1, ACCENT, 4.0)
	for way in places.roads.highways:
		_mini_line(way.trace(), 1, INK, 7.0)
		_mini_line(way.trace(), 1, CYAN, 4.0)
	for r in places.roads.ramps:
		if r.middle.angle_to(runner.up) < _reach + 0.03:
			_draw_ramp(_mini_mark, r, _inside_mini, 5.5 if r == runner.exit_ahead else 4.0)
	_mini_line(_trail + PackedVector3Array([runner.up]), 1, PAPER, 3.5, true)
	for r: RemotePlayer in net.remotes.values():
		if r.visible:
			# Wer weiter weg ist, sitzt am Rand und zeigt die Richtung.
			var p := (_to_mini(r.dir) - Vector2(MINI, MINI)).limit_length(MINI - 9.0) + Vector2(MINI, MINI)
			_dot(_mini_mark, p, r.color, 7.0)
	for d in places.towns:
		var p := _inside_mini(d)
		if p.is_finite():
			_house(_mini_mark, p, 7.0)
	for i in cities.towers.size():
		if cities.next_city() == i or cities.lit(i):
			for c in cities.anchors(i):
				var p := _inside_mini(cities.spots[c.id])
				if p.is_finite():
					CityUi.gem(_mini_mark, p, 7.0, cities.anchor_lit(c))
		var t := _inside_mini(cities.towers[i])
		if t.is_finite():
			CityUi.tower(_mini_mark, t, 9.0, cities.lit(i))
	if fade.drop:
		var m := Vector2(MINI, MINI)
		_lost_mark(_mini_mark, (_to_mini(fade.drop.dir) - m).limit_length(MINI - 10.0) + m, 7.0)
	if goal != Vector3.ZERO:
		var m := Vector2(MINI, MINI)
		var p := _to_mini(goal) - m
		var far := p.length() > MINI - 12.0
		p = p.limit_length(MINI - 12.0) + m
		if far:
			# Am Rand: Pfeil in die Richtung des Ziels
			var f := (p - m).normalized() * 13.0
			var pts := PackedVector2Array([p + f, p - f * 0.6 + f.orthogonal() * 0.85, p - f * 0.6 - f.orthogonal() * 0.85])
			_mini_mark.draw_polyline(pts + PackedVector2Array([pts[0], pts[1]]), INK, 6.0, true)
			_mini_mark.draw_colored_polygon(pts, GOAL)
		else:
			_pin(_mini_mark, p, 8.0)
		var font := _mini_mark.get_theme_default_font()
		var at := Vector2(0, MINI * 2.0 + 22.0)
		_mini_mark.draw_string_outline(font, at, _goal_text(), HORIZONTAL_ALIGNMENT_CENTER, MINI * 2.0, 20, 8, INK)
		_mini_mark.draw_string(font, at, _goal_text(), HORIZONTAL_ALIGNMENT_CENTER, MINI * 2.0, 20, GOAL.lightened(0.35))
	_arrow(_mini_mark, Vector2(MINI, MINI), 0.0)


func _inside_mini(d: Vector3) -> Vector2:
	var p := _to_mini(d)
	return p if p.distance_to(Vector2(MINI, MINI)) < MINI * 0.9 else Vector2.INF


## Mikrofon: grau und durchgestrichen = aus, hell = an, türkis mit Ring = deine Stimme wird gesendet.
func _draw_mic() -> void:
	var live := mic.enabled and mic.sending and net.active()
	var c := CYAN if live else (PAPER if mic.enabled else Color(0.62, 0.64, 0.72))
	var m := Vector2(24, 24)
	_mic_mark.draw_circle(m, 23.0, Color(INK, 0.82))
	if live:
		_mic_mark.draw_arc(m, 22.0, 0.0, TAU, 40, CYAN, 3.0, true)
	_mic_mark.draw_line(m + Vector2(0, -8), m + Vector2(0, 1), c, 9.0)
	_mic_mark.draw_circle(m + Vector2(0, -8), 4.5, c)
	_mic_mark.draw_circle(m + Vector2(0, 1), 4.5, c)
	_mic_mark.draw_arc(m + Vector2(0, 1), 8.5, 0.0, PI, 16, c, 2.5, true)
	_mic_mark.draw_line(m + Vector2(0, 9), m + Vector2(0, 14), c, 2.5)
	_mic_mark.draw_line(m + Vector2(-5, 14), m + Vector2(5, 14), c, 2.5)
	var font := _mic_mark.get_theme_default_font()
	_mic_mark.draw_string_outline(font, Vector2(54, 31), "V", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, 8, INK)
	_mic_mark.draw_string(font, Vector2(54, 31), "V", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, c)
	if not mic.enabled:
		_mic_mark.draw_line(m + Vector2(-13, -13), m + Vector2(13, 13), INK, 7.0, true)
		_mic_mark.draw_line(m + Vector2(-13, -13), m + Vector2(13, 13), ACCENT, 3.5, true)


# --- Weltkarte ------------------------------------------------------------------

func _build_globe() -> void:
	_globe_back.color = Color(0.07, 0.08, 0.18, 0.88)
	_globe_back.set_anchors_preset(Control.PRESET_FULL_RECT)
	_globe_back.visible = false
	_globe_back.gui_input.connect(_globe_input)
	add_child(_globe_back)
	_map_rect(_globe, true)
	_globe_back.add_child(_globe)
	_globe_mark.set_anchors_preset(Control.PRESET_FULL_RECT)
	_globe_mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_globe_mark.draw.connect(_draw_globe_mark)
	_globe_back.add_child(_globe_mark)
	var info := Label.new()
	info.text = "World map    Drag: rotate    Mouse wheel: zoom    M or Esc: close    yellow houses: towns with jobs\nRight click: set a waypoint, click it again to remove it\nblue: highways (faint: not built yet, choose one on the right)    yellow: on-ramps    pink: exits    orange: trial tracks    towers: Lighthouses\nwhite: your last 40 seconds    dark: night, it moves west"
	info.position = Vector2(40, 30)
	info.add_theme_font_size_override("font_size", 22)
	info.add_theme_color_override("font_outline_color", INK)
	info.add_theme_constant_override("outline_size", 8)
	_globe_back.add_child(info)
	_globe_back.add_child(funds)


func show_dawn(on: bool) -> void:
	for r: ColorRect in [_mini, _globe]:
		(r.material as ShaderMaterial).set_shader_parameter("dawn", on)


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
		funds.refresh()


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
		elif e.button_index == MOUSE_BUTTON_RIGHT:
			_click_goal(e.position)
	_refresh_globe()


## Rechtsklick auf der Karte: setzt den Navigationspunkt, auf dem Punkt selbst entfernt er ihn.
func _click_goal(at: Vector2) -> void:
	var there := _to_globe(goal) if goal != Vector3.ZERO else Vector2.INF
	if there.is_finite() and there.distance_to(at) < 24.0:
		goal = Vector3.ZERO
		return
	var p := (at - _globe_back.size * 0.5) / (_globe_radius() * _zoom)
	if p.length() < 0.99:
		goal = (_globe_north.cross(_globe_center) * p.x - _globe_north * p.y + _globe_center * sqrt(1.0 - p.length_squared())).normalized()


func _goal_text() -> String:
	var way := runner.up.angle_to(goal) * Planet.RADIUS
	return "%d m" % (roundi(way / 10.0) * 10) if way < 1000.0 else ("%.1f km" % (way / 1000.0))


## Stadt mit Auftraggeber
func _house(on: Control, p: Vector2, s: float) -> void:
	var pts := PackedVector2Array([p + Vector2(-s, s), p + Vector2(-s, -s * 0.2), p + Vector2(0, -s * 1.2), p + Vector2(s, -s * 0.2), p + Vector2(s, s)])
	on.draw_polyline(pts + PackedVector2Array([pts[0], pts[1]]), INK, 5.0, true)
	on.draw_colored_polygon(pts, ONTO)


## Verlorene Ladung: Raute
func _lost_mark(on: Control, p: Vector2, s: float) -> void:
	var pts := PackedVector2Array([p + Vector2(0, -s * 1.3), p + Vector2(s, 0), p + Vector2(0, s * 1.3), p + Vector2(-s, 0)])
	on.draw_polyline(pts + PackedVector2Array([pts[0], pts[1]]), INK, 6.0, true)
	on.draw_colored_polygon(pts, SkillUi.LOST)


## Nadel, deren Spitze auf dem Ort steht
func _pin(on: Control, p: Vector2, size: float) -> void:
	var tip := PackedVector2Array([p, p + Vector2(-0.75, -1.35) * size, p + Vector2(0.75, -1.35) * size])
	var top := p + Vector2(0, -1.8 * size)
	on.draw_polyline(tip + PackedVector2Array([p]), INK, 6.0, true)
	on.draw_circle(top, size + 3.0, INK)
	on.draw_colored_polygon(tip, GOAL)
	on.draw_circle(top, size, GOAL)
	on.draw_circle(top, size * 0.4, PAPER)


func _ramp_color(r: Ramp) -> Color:
	if r.from_way and r.to_way:
		return CYAN
	return OFF if r.from_way else ONTO


## Rampe auf der Karte mit einem Pfeil in Fahrtrichtung
func _draw_ramp(on: Control, r: Ramp, to_map: Callable, width: float) -> void:
	var pts := PackedVector2Array()
	var link := r.from_way != null and r.to_way != null
	var last := r.dirs.size() - 1
	for i in range(0, last + 1, 5):
		var p: Vector2 = to_map.call(r.dirs[i])
		if p.is_finite():
			pts.append(p)
	if pts.size() < 2:
		return
	on.draw_polyline(pts, INK, width + 4.0, true)
	on.draw_polyline(pts, _ramp_color(r), width, true)
	if link or width < 3.0 or pts.size() < 4:
		return
	var at := pts.size() - 1 if r.from_way else pts.size() / 2
	var f := (pts[at] - pts[at - 1]).normalized() * (width + 4.0)
	var side := f.orthogonal() * 0.8
	var head := PackedVector2Array([pts[at] + f, pts[at] - f * 0.7 + side, pts[at] - f * 0.7 - side])
	on.draw_polyline(head + PackedVector2Array([head[0], head[1]]), INK, 4.0, true)
	on.draw_colored_polygon(head, _ramp_color(r))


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
	m.set_shader_parameter("sun_lon", sun_lon)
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
	funds.draw_ways(_globe_mark, _globe_line)
	for c in runner.courses.list:
		if c.middle.dot(_globe_center) > 0.05:
			_globe_line(c.trace, 1, INK, 7.0)
			_globe_line(c.trace, 1, ACCENT, 4.0)
			var p := _to_globe(c.dir)
			if _zoom > 1.4 and p.is_finite():
				var f := _globe_mark.get_theme_default_font()
				_globe_mark.draw_string_outline(f, p + Vector2(13, 6), c.title, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, 7, INK)
				_globe_mark.draw_string(f, p + Vector2(13, 6), c.title, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, ACCENT.lightened(0.5))
	for r in places.roads.ramps:
		if r.middle.dot(_globe_center) > 0.05:
			_draw_ramp(_globe_mark, r, _to_globe, 4.0 if _zoom > 1.6 else 2.5)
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
	for i in places.towns.size():
		var p := _to_globe(places.towns[i])
		if not p.is_finite():
			continue
		_house(_globe_mark, p, 7.0)
		if _zoom > 1.4:
			var title: String = deliveries.courier.town_name(i)
			_globe_mark.draw_string_outline(font, p + Vector2(13, 6), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, 7, INK)
			_globe_mark.draw_string(font, p + Vector2(13, 6), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, ONTO.lightened(0.5))
	if _zoom > 1.8:
		for s in drills.spots:
			var p := _to_globe(s.dir)
			if p.is_finite():
				_dot(_globe_mark, p, SkillUi.MEDAL_TINTS[Drills.medal_for(s.kind, drills.best(s))] if drills.best(s) > 0.0 else ONTO, 5.0)
	for h in cities.havens():
		var mid := Vector3(h.x, h.y, h.z)
		var ring := PackedVector3Array()
		var side := mid.cross(Vector3.RIGHT).normalized()
		for k in 33:
			ring.append((mid + side.rotated(mid, TAU * k / 32.0) * (h.w / Planet.RADIUS)).normalized())
		_globe_line(ring, 1, Beacon.FIRE, 2.5)
	for i in cities.towers.size():
		if _zoom > 2.5:
			for c in cities.anchors(i):
				var q := _to_globe(cities.spots[c.id])
				if q.is_finite():
					CityUi.gem(_globe_mark, q, 7.0, cities.anchor_lit(c))
		var p := _to_globe(cities.towers[i])
		if p.is_finite():
			CityUi.tower(_globe_mark, p + Vector2(0, -12), 11.0, cities.lit(i))
			if _zoom <= 1.4:
				_globe_mark.draw_string_outline(font, p + Vector2(15, 2), cities.title(i), HORIZONTAL_ALIGNMENT_LEFT, -1, 20, 7, INK)
				_globe_mark.draw_string(font, p + Vector2(15, 2), cities.title(i), HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Beacon.FIRE if cities.lit(i) else CityUi.DARK)
	for r: RemotePlayer in net.remotes.values():
		var p := _to_globe(r.dir) if r.visible else Vector2.INF
		if p.is_finite():
			_dot(_globe_mark, p, r.color, 9.0)
			_globe_mark.draw_string_outline(font, p + Vector2(14, 8), r.title, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, 8, INK)
			_globe_mark.draw_string(font, p + Vector2(14, 8), r.title, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, r.color)
	var there := _to_globe(goal) if goal != Vector3.ZERO else Vector2.INF
	if there.is_finite():
		_pin(_globe_mark, there, 11.0)
		_globe_mark.draw_string_outline(font, there + Vector2(18, -12), _goal_text(), HORIZONTAL_ALIGNMENT_LEFT, -1, 24, 8, INK)
		_globe_mark.draw_string(font, there + Vector2(18, -12), _goal_text(), HORIZONTAL_ALIGNMENT_LEFT, -1, 24, GOAL.lightened(0.35))
	if fade.drop:
		var p := _to_globe(fade.drop.dir)
		if p.is_finite():
			_lost_mark(_globe_mark, p, 10.0)
			_globe_mark.draw_string_outline(font, p + Vector2(16, 8), "Lost cargo", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, 8, INK)
			_globe_mark.draw_string(font, p + Vector2(16, 8), "Lost cargo", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, SkillUi.LOST)
	var me := _to_globe(runner.up)
	if me.is_finite():
		var f := Vector2(runner.fwd.dot(_globe_north.cross(_globe_center)), -runner.fwd.dot(_globe_north))
		_arrow(_globe_mark, me, f.angle() + PI * 0.5)


## Lage im Spiel für eine Fehlermeldung
func _describe() -> PackedStringArray:
	var r := runner
	return ["Place: %s (%.4f, %.4f, %.4f), %d m above ground" % [places.areas[places.area_at(r.up)].name, r.up.x, r.up.y, r.up.z, roundi(r.height_above())],
		"Ride: %s, %d km/h" % [_state_name(), roundi(r.speed * 3.6)],
		"Players: %d" % net.players.size()]


# --- Menü und Chat ------------------------------------------------------------------

## Der Zeiger ist nur zu sehen, solange etwas offen ist.
func sort_mouse() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if busy() and not chat.typing else Input.MOUSE_MODE_CAPTURED


func open_menu(on: bool) -> void:
	if on and map_open:
		set_map(false)
	if on:
		chat.close()
		deliveries.close()
	menu.open(on)
	sort_mouse()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("inventory") and (deliveries.panel_open or not busy()):
		deliveries.toggle_inventory()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("interact") and not busy():
		deliveries.interact()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("map") and not menu.visible and not deliveries.panel_open:
		set_map(not map_open)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("chat") and not busy():
		chat.open()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("talk") and not chat.typing:
		menu.toggle_mic()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("pause"):
		if chat.typing:
			chat.close()
		elif map_open:
			set_map(false)
		elif deliveries.panel_open:
			deliveries.close()
		else:
			open_menu(not menu.visible)
		get_viewport().set_input_as_handled()
