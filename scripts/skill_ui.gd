class_name SkillUi
extends Control
## Energie, Flow, gelungene Techniken und die Uhr im Zeitlauf.

const INK := Hud.INK
const PAPER := Hud.PAPER
const SUN := Color(1.0, 0.80, 0.22)
const LOST := Color(0.42, 0.72, 1.0)
const DARK := Color(0.60, 0.52, 1.0)
const LOW := Color(1.0, 0.36, 0.16)
const TINTS := {Skill.SURF: Color(0.36, 0.86, 1.0), Skill.LANDING: Color(1.0, 0.84, 0.26), Skill.DRIFT: Color(1.0, 0.50, 0.20),
	Skill.NEAR: Color(1.0, 0.42, 0.66), Skill.SHIFT: Color(0.62, 0.95, 0.52),
	Skill.WALL: Color(0.72, 0.62, 1.0), Skill.TRICK: Color(1.0, 0.62, 0.86), Skill.SLAM: Color(1.0, 0.70, 0.35)}
const MEDAL_TINTS: Array[Color] = [PAPER, Color(0.85, 0.55, 0.32), Color(0.82, 0.86, 0.94), Color(1.0, 0.80, 0.22), Color(0.45, 0.95, 1.0)]

var runner: Runner
var trial: Trial
var master: Master
var hud: Hud
var _shown := 0.5
var team: Team
var drills: Drills
var tag: Tag
var duo: Duo
var _pops: Array[Dictionary] = []     ## text, color, age, chain
var _split := {}                      ## text, color, age
var _glow := 0.0
var _result_age := 0.0


func setup(r: Runner, t: Trial, h: Hud) -> void:
	runner = r
	hud = h
	trial = t
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.skill.scored.connect(_on_scored)
	t.passed.connect(func(gate: int, time: float, ahead: float) -> void:
		var text := "%d   %s" % [gate + 1, Trial.clock(time)]
		_split = {text = text, note = _delta(ahead), color = _delta_color(ahead), age = 0.0})
	t.started.connect(func() -> void: _split = {})
	t.finished.connect(func(_t: float, _m: int, _r: bool) -> void: _result_age = 0.0)


func _on_scored(kind: StringName, chain: int, _gain: float) -> void:
	var title: String = Runner.TRICKS[runner.last_trick] if kind == Skill.TRICK else ("JUMP CHAIN %d" % runner.skill.jumps if kind == Skill.LANDING and runner.skill.jumps > 1 else Skill.NAMES[kind])
	_pops.push_front({text = title, color = TINTS[kind], age = 0.0, chain = chain})
	if _pops.size() > 3:
		_pops.resize(3)
	_glow = 1.0


## Vorteil durch Mitspieler, in derselben Reihe wie die Techniken
func pop(text: String, c: Color) -> void:
	_pops.push_front({text = text, color = c, age = 0.0, chain = 0})
	if _pops.size() > 3:
		_pops.resize(3)


func update(delta: float) -> void:
	_shown = lerpf(_shown, runner.skill.energy, 1.0 - exp(-10.0 * delta))
	_glow = maxf(0.0, _glow - delta * 2.2)
	_result_age += delta
	for p in _pops:
		p.age += delta
	while _pops and _pops[-1].age > 1.7:
		_pops.pop_back()
	if _split:
		_split.age += delta
		if _split.age > 2.6:
			_split = {}
	queue_redraw()


static func _delta(ahead: float) -> String:
	return "" if is_nan(ahead) else "%s%.2f" % ["-" if ahead > 0.0 else "+", absf(ahead)]


static func _delta_color(ahead: float) -> Color:
	return PAPER if is_nan(ahead) else (Color(0.45, 0.95, 0.55) if ahead > 0.0 else Hud.PINK)


func _draw() -> void:
	_draw_energy()
	_draw_pops()
	_draw_team()
	if trial.active():
		_draw_trial()
	elif not hud.map_open:
		_draw_drill()
	_draw_tag()


func _draw_energy() -> void:
	var w := 306.0
	var box := Rect2(size.x - 352.0, size.y - 252.0, w, 20.0)
	var skew := Vector2(5, 0)
	var quad := func(r: Rect2) -> PackedVector2Array:
		return PackedVector2Array([r.position + skew, r.position + Vector2(r.size.x, 0) + skew, r.end - skew, r.position + Vector2(0, r.size.y) - skew])
	draw_colored_polygon(quad.call(box.grow(4.0)), INK)
	var tint := LOW.lerp(SUN, smoothstep(0.12, 0.35, _shown)).lerp(Color.WHITE, _glow * 0.6)
	if runner.skill.light < 0.5:
		tint = tint.lerp(DARK, 0.55)
	if _shown < 0.15 and fmod(Time.get_ticks_msec() * 0.001, 0.6) < 0.3:
		tint = tint.lightened(0.45)
	if _shown > 0.01:
		draw_colored_polygon(quad.call(Rect2(box.position, Vector2(w * _shown, box.size.y))), tint)
	_draw_light(box)
	# Marke, ab der das volle Tempo erreichbar ist
	var full := box.position.x + w * 0.75
	draw_line(Vector2(full + 4, box.position.y), Vector2(full - 4, box.end.y), Color(INK, 0.7), 3.0, true)
	# Sonne am linken Ende
	var sun := Vector2(box.position.x - 20.0, box.get_center().y)
	draw_circle(sun, 13.0, INK)
	draw_circle(sun, 9.0, tint)
	for k in 8:
		var d := Vector2.from_angle(k * TAU / 8.0)
		draw_line(sun + d * 12.0, sun + d * 17.0, INK, 6.0)
		draw_line(sun + d * 12.0, sun + d * 16.0, tint, 3.0)
	# Flow als feine Linie darunter
	var flow := runner.skill.flow
	draw_line(Vector2(box.position.x - 6, box.end.y + 11.0), Vector2(box.position.x + w - 8, box.end.y + 11.0), Color(INK, 0.6), 7.0)
	if flow > 0.01:
		draw_line(Vector2(box.position.x - 5, box.end.y + 11.0), Vector2(box.position.x - 5 + (w - 4) * flow, box.end.y + 11.0), Hud.CYAN, 4.0)
	# Drift lädt sich auf: Bogen um den Schriftzug unten in der Mitte
	var c := runner.skill.charge
	if c > 0.05:
		var m := Vector2(size.x * 0.5, size.y - 118.0)
		draw_arc(m, 34.0, 0.0, TAU, 40, Color(INK, 0.7), 12.0, true)
		draw_arc(m, 34.0, -PI * 0.5, -PI * 0.5 + TAU * c, 40, TINTS[Skill.DRIFT] if c < 0.98 else Color.WHITE, 7.0, true)


## Über dem Balken: im Dunkeln die Zeit, die noch bleibt, sonst die Zeit bis zur Nacht
func _draw_light(box: Rect2) -> void:
	var font := get_theme_default_font()
	var s := runner.skill
	var text := ""
	var c := PAPER
	if hud.fade.state == Fade.FADING:
		text = "FADING  %.1f" % maxf(0.0, Fade.TIME - hud.fade.time)
		c = Hud.PINK
	elif s.light < 0.5:
		var rate := s.shadow_drain if not s.night else (s.night_flight if runner.gear == Runner.FLIGHT else s.night_drain)
		text = "%s  %d s left" % ["NIGHT" if s.night else "SHADOW", ceili(s.energy / rate)]
		c = DARK.lightened(0.25) if s.energy > 0.3 else Hud.PINK
	elif hud.cities.haven_name(runner.up):
		if Shade.until_night(runner.up, hud.sun_lon) < 300.0:
			text = "SAFE LIGHT"
			c = Beacon.FIRE
	else:
		var left := Shade.until_night(runner.up, hud.sun_lon)
		if left < 300.0:
			text = "Night in %d:%02d" % [int(left / 60.0), int(left) % 60]
			c = SUN if left > 60.0 else Hud.PINK
	if text:
		var p := Vector2(box.position.x, box.position.y - 14.0)
		draw_string_outline(font, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, 8, INK)
		draw_string(font, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, c)


## Mitspieler: laufende Vorteile über dem Balken und wem man gerade helfen kann
func _draw_team() -> void:
	var font := get_theme_default_font()
	var p := Vector2(size.x - 352.0, size.y - 296.0)
	for b: Array in [["DRAFT", team.draft, Hud.CYAN, team.fresh], ["LIGHT CHAIN", team.chain, SUN, 1.0]]:
		if b[1] > 0.05:
			var c := Color(b[2], b[1])
			draw_string_outline(font, p, b[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 22, 8, Color(INK, b[1]))
			draw_string(font, p, b[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 22, c)
			draw_line(p + Vector2(150, -7), p + Vector2(300, -7), Color(INK, 0.6 * b[1]), 9.0)
			draw_line(p + Vector2(152, -7), p + Vector2(152 + 146.0 * b[3], -7), c, 5.0)
			p.y -= 30.0
	if team.partner >= 0:
		var o: RemotePlayer = hud.net.remotes[team.partner]
		var y := size.y - 330.0
		if team.saving:
			_centered(font, size.x * 0.5, y, "H  PULL %s BACK" % o.title.to_upper(), 36, Hud.PINK)
		elif o.energy() < 0.35 and runner.skill.energy > 0.4:
			_centered(font, size.x * 0.5, y, "H  SHARE ENERGY WITH %s" % o.title.to_upper(), 26, SUN)


func _draw_pops() -> void:
	var font := get_theme_default_font()
	var y := size.y * 0.5 - 150.0
	for i in _pops.size():
		var p := _pops[i]
		var a := clampf((1.7 - p.age) * 2.5, 0.0, 1.0) * (1.0 if i == 0 else 0.55)
		var s := int((34 if i == 0 else 23) * (1.0 + 0.35 * maxf(0.0, 1.0 - p.age * 7.0)))
		var text: String = p.text + ("  x%d" % p.chain if p.chain > 1 else "")
		_centered(font, size.x * 0.5 + 330.0, y - i * 36.0, text, s, Color(p.color, a))


func _draw_trial() -> void:
	var font := get_theme_default_font()
	var x := size.x * 0.5
	var c := trial.course
	match trial.state:
		Trial.READY:
			_centered(font, x, 62.0, c.title, 38, PAPER)
			var best := trial.best(c)
			_centered(font, x, 98.0, "Best %s" % Trial.clock(best) if best > 0.0 else "Gold %s" % Trial.clock(c.par), 23, SUN)
		Trial.RUNNING when duo.active():
			_centered(font, x, 72.0, Trial.clock(trial.time), 50, PAPER)
			var text := "YOU LIGHT THE WAY" if duo.mine else ("IN THE LIGHT" if duo.lit else "GET BACK TO THE MIRROR")
			_centered(font, x, 112.0, text if duo.partner >= 0 else "YOU ARE ALONE", 27, SUN if duo.mine or duo.lit else Hud.PINK)
			_centered(font, x, 144.0, "H  pass the mirror" if duo.mine else "H  take the mirror", 23, PAPER)
		Trial.RUNNING:
			_centered(font, x, 72.0, Trial.clock(trial.time), 50, PAPER)
			if master and master.active():
				_centered(font, x, 180.0, Master.PARTS[mini(master.done, 5)], 27, Hud.ONTO)
				if master.wave > -150.0 or master.done >= 5:
					var gap := master.gap()
					_centered(font, x, 212.0, "INSIDE THE SHADOW" if master.inside else "Shadow %d m %s" % [roundi(gap / 10.0) * 10, "ahead" if master.done >= 5 else "behind"], 23, Hud.PINK if gap < 160.0 or master.inside else PAPER)
			if _split:
				var a := clampf((2.6 - _split.age) * 3.0, 0.0, 1.0)
				_centered(font, x, 112.0, _split.text, 25, Color(PAPER, a))
				if _split.note:
					_centered(font, x, 144.0, _split.note, 28, Color(_split.color, a))
		Trial.LOST:
			_centered(font, x, 72.0, "Gate missed", 40, Hud.PINK)
			_centered(font, x, 108.0, "R  try again", 25, PAPER)
		Trial.DONE:
			_draw_result(font)


## Übungsplatz: Ansage, laufender Wert und Ergebnis
func _draw_drill() -> void:
	var font := get_theme_default_font()
	var x := size.x * 0.5
	if drills.on:
		var kind: Dictionary = Drills.KINDS[drills.spot.kind]
		var left := maxf(0.0, Drills.TIME - drills.time)
		_centered(font, x, 62.0, "%s   %d" % [kind.title, ceili(left)], 38, PAPER if left > 5.0 else Hud.PINK)
		_centered(font, x, 98.0, Drills.text(drills.spot.kind, drills.value) if drills.value > 0.0 else str(kind.hint), 27, MEDAL_TINTS[Drills.medal_for(drills.spot.kind, drills.value)])
		_centered(font, x, 128.0, drills.aim(drills.spot, drills.value), 21, SUN)
	elif drills.age < 7.0:
		var a := clampf((7.0 - drills.age) * 2.0, 0.0, 1.0)
		_centered(font, x, 62.0, Drills.KINDS[drills.spot.kind].title, 27, Color(PAPER, a))
		_centered(font, x, 108.0, Drills.text(drills.spot.kind, drills.value), 46, Color(PAPER, a))
		_centered(font, x, 144.0, Trial.MEDALS[drills.medal] if drills.medal else "No medal yet", 27, Color(MEDAL_TINTS[drills.medal], a))
		var next := drills.aim(drills.spot, drills.value)
		_centered(font, x, 174.0, ("NEW BEST    " if drills.better else "Best %s    " % Drills.text(drills.spot.kind, drills.best(drills.spot))) + next, 21, Color(SUN, a))
		_centered(font, x, 202.0, "R  try again", 20, Color(PAPER, 0.8 * a))
	elif drills.near:
		var s := drills.near
		_centered(font, x, 62.0, Drills.KINDS[s.kind].title, 38, PAPER)
		_centered(font, x, 96.0, "Ride through the ring on your board. %s" % Drills.KINDS[s.kind].hint, 21, PAPER)
		_centered(font, x, 126.0, ("Best %s    " % Drills.text(s.kind, drills.best(s)) if drills.best(s) > 0.0 else "") + drills.aim(s, 0.0), 21, SUN)


func _draw_tag() -> void:
	if not tag.on():
		return
	var font := get_theme_default_font()
	var text := "YOU ARE THE SHADOW" if tag.me() else "%s is the Shadow" % tag.title(tag.it)
	if not tag.me() and hud.net.remotes.has(tag.it):
		text += "   " + RemotePlayer.distance_text(hud.net.remotes[tag.it].distance_to(runner.position))
	_centered(font, size.x * 0.5, 240.0, "%s   %d:%02d" % [text, int(tag.left() / 60.0), int(tag.left()) % 60], 26, DARK.lightened(0.2) if tag.me() else PAPER)


func _draw_result(font: Font) -> void:
	var k := 1.0 - pow(1.0 - clampf(_result_age * 3.0, 0.0, 1.0), 3.0)
	var box := Rect2(size.x * 0.5 - 250.0, 40.0 - (1.0 - k) * 40.0, 500.0, 212.0)
	var x := box.get_center().x
	draw_rect(box, Color(INK, 0.86 * k))
	draw_rect(Rect2(box.position, Vector2(box.size.x, 6.0)), Color(MEDAL_TINTS[trial.medal], k))
	_centered(font, x, box.position.y + 44.0, trial.course.title, 25, Color(PAPER, k))
	_centered(font, x, box.position.y + 100.0, Trial.clock(trial.time), 52, Color(PAPER, k))
	var note := "NEW BEST" if trial.record else "Best %s" % Trial.clock(trial.before)
	if trial.record and trial.before > 0.0:
		note += "  -%.2f" % (trial.before - trial.time)
	_centered(font, x, box.position.y + 134.0, note, 23, Color(Hud.CYAN if trial.record else PAPER, k))
	var line := Trial.MEDALS[trial.medal] if trial.medal else "No medal yet"
	if trial.medal < Trial.MASTER:
		var next := trial.medal + 1
		line += "    %s at %s" % [Trial.MEDALS[next].capitalize(), Trial.clock(trial.course.par * Trial.LIMITS[next])]
	_centered(font, x, box.position.y + 168.0, line, 23, Color(MEDAL_TINTS[trial.medal], k))
	_centered(font, x, box.position.y + 198.0, "R  ride again", 20, Color(PAPER, 0.8 * k))


func _centered(font: Font, x: float, y: float, text: String, s: int, c: Color) -> void:
	var p := Vector2(x - font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, s).x * 0.5, y)
	draw_string_outline(font, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, s, maxi(8, s / 4), Color(INK, c.a))
	draw_string(font, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, s, c)
