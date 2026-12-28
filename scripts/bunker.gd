class_name Bunker
extends Node3D
## Die Einführung: Der Weg aus dem alten Bunker der Runner. Jeder Abschnitt liegt zwischen zwei Türen, erklärt
## eine Sache in einem Fenster und öffnet die nächste Tür, sobald man sie einmal gemacht hat.
## Die Bahn selbst steht in CoursePlans.BUNKER, ihre Tore sind die Türen.

signal finished(skipped: bool, fresh: bool)

const KNOWN := "bunker"          ## Merker im Guide: geschafft oder übersprungen
const ENTRY := 24.0              ## Startplatz in Metern
const HALT := 5.0                ## so weit vor einer Tür ist Schluss
## Neustart je Halle: Meter hinter ihrer Eingangstür (davor, wenn die Übung Anlauf braucht) und Tempo in m/s
const RUN_UP: Array[Vector2] = [Vector2.ZERO, Vector2.ZERO, Vector2(8, 22), Vector2(8, 12), Vector2(8, 32), Vector2(-60, 42),
	Vector2(8, 34), Vector2(-50, 46), Vector2(8, 24), Vector2(8, 24)]
const LEAST := 0.18              ## Energie, unter die man hier nicht fällt
const DONE_TIPS: Array[String] = ["start", "board", "bike", "abheben", "drift", "bremsen", "luft", "karte", "energie", "surfen", "schub",
	"landung", "schatten", "wand", "stadt"]

const LESSONS: Array[Dictionary] = [
	{goal = "Look around and walk to the door", pages = [
		{title = "The Runner Bunker", clip = "bunker", button = "Wake up",
			text = "The sun woke you at the old gate, and the snow has closed it behind you. The only way out leads through the bunker. Long ago, every Runner learned to ride down here.\n\nEach hall teaches you one thing. Do it once and the door opens."},
		{title = "On foot", clip = "walk", text = "Walk to the first door and look around on the way.", keys = [["W", "walk"], ["Mouse", "look around"]]}]},
	{goal = "Hop on the board and reach 100 km/h", pages = [
		{title = "Your board", clip = "board", text = "You always carry your board with you. Hop on, then hold W to pick up speed.", keys = [["E", "hop on"], ["Q", "step down again"], ["W", "accelerate"]]}]},
	{goal = "Take both corners", pages = [
		{title = "Steering", clip = "steer", text = "A and D lean you into a corner. The faster you go, the wider your corner gets. Steering never makes you faster, only W does.", keys = [["A", "left"], ["D", "right"]]}]},
	{goal = "Come to a full stop", pages = [
		{title = "Braking", clip = "brake", text = "S brakes gently. In an emergency press S and the drift key together: that stops you at once, but it shakes your cargo.", keys = [["S", "brake"], ["S + Shift", "emergency stop"]]}]},
	{goal = "Drift through the corner until the ring is full, then let go", pages = [
		{title = "Drifting", clip = "drift", text = "Too tight to steer? Hold the drift key and steer into the corner. A ring fills up while you slide. Let go when it is full and you shoot out of the corner.", keys = [["Shift or left mouse", "hold to drift"], ["A / D", "steer"]]}]},
	{goal = "Jump over the gap", pages = [
		{title = "Jumping and landing", clip = "jump", text = "Ramps launch you by themselves, just keep your speed. In the air, hold Ctrl to dive straight down and let go to fall more gently. Touch down along the slope for a perfect landing: it gives you speed and energy.", keys = [["Space", "jump"], ["Ctrl", "push down"]]}]},
	{goal = "Hold Ctrl downhill and let go before the crest", pages = [
		{title = "Surfing slopes", clip = "surf", text = "Hold Ctrl while the ground falls away and you gain speed. Let go as it climbs again. This is how a Runner crosses mountains without losing pace.", keys = [["Ctrl", "hold downhill"]]}]},
	{goal = "Jump against the glowing wall and ride along it", pages = [
		{title = "Riding walls", clip = "wall", text = "Where the floor is missing, a glowing wall carries you. Keep your speed, take the ramp and steer into the wall. Space pushes you off again.", keys = [["D", "steer into the wall"], ["Space", "push off"]]}]},
	{goal = "Cross the dark hall", pages = [
		{title = "Light is life", clip = "energy", text = "The yellow bar is your energy. Sunlight fills it, and so does every technique. In the dark it drains, and at zero you fade: you wake up at the last bright place and your cargo stays behind.\n\nThe lamps ahead are out. Ride through before the bar is empty."}]},
	{goal = "Shift up to the bike", pages = [
		{title = "Shifting up", clip = "shift", text = "A bar in the middle fills as you get faster. When it reaches the bright zone, press E and your board turns into a bike.\n\nHit E before the marker has crossed the zone and you get an extra boost. Too late? You can still shift, just without the boost.", keys = [["E", "shift up"], ["Q", "shift down"]]}]},
]
const OUTSIDE := [
	{title = "Flying", clip = "fly", text = "The same bar takes you into the air: above 1,150 km/h the bike turns into a jet. Techniques and a full energy bar get you there. Too slow, and it folds back into a bike.", keys = [["E", "take off"], ["Space", "climb"], ["Ctrl", "dive"], ["A / D", "turn"]]},
	{title = "Outrun the night", clip = "night", text = "A day lasts half an hour. When the night comes, ride west and catch up with the sun, or reach a place with a burning Lighthouse. The clock above your energy tells you how long you have."},
	{title = "Bring the light back", clip = "city", text = "Five cities have lost their Lighthouses. Follow the marker on the minimap to Stonebridge and finish its orange tracks to light it again.\n\nEverything else is up to you: carry parcels, collect materials, build your base. The menu lets you repeat this tutorial.", keys = [["M", "world map"], ["Esc", "menu"]], button = "Let's ride"},
]

var main: Node
var course: Course
var card := LessonCard.new()
var on := false
var step := -1
var ready_to_go := false         ## Aufgabe geschafft, die Tür ist offen

var _fresh := false              ## neue Welt: danach beginnt der Tag von vorn
var _doors: Array[Node3D] = []
var _back: Node3D
var _open := PackedFloat32Array()
var _looked := 0.0
var _orange := _plain(Color(1.1, 0.36, 0.07))
var _part := 0.0
var _last_air := 0.0
var _event := {}
var _told := 0.0
var _out := false
var _goal_box := PanelContainer.new()
var _goal_text := Label.new()
var _goal_count := Label.new()
var _goal_bar := ProgressBar.new()


func setup(m: Node) -> void:
	main = m
	course = main.courses.bunker
	var hud: Hud = main.hud
	card.menu = hud.menu
	hud.add_child(card)
	hud.move_child(card, hud.menu.get_index())
	hud.blocked = func() -> bool: return card.visible
	_build_goal(hud)
	card.closed.connect(func() -> void:
		main.hud.sort_mouse()
		if _out:
			_finish(false))
	card.skipped.connect(skip)
	main.runner.skill.scored.connect(func(kind: StringName, _c: int, _g: float) -> void: _event[kind] = true)
	main.runner.landed.connect(func(air: float) -> void:
		if air > 0.45:
			_event.land = true)
	visible = false


## Muss man noch hindurch, bevor man bei anderen mitspielen darf?
func open_for_friends() -> bool:
	return course == null or main.bot.is_valid() or not on and main.hud.guide.knows(KNOWN)


func begin(fresh := false) -> void:
	if course == null or main.net.active():
		return
	_fresh = fresh
	_out = false
	on = true
	visible = true
	main.hud.guide.hushed = true
	main.trial.leave()
	main.tour.stop()
	main.drills.stop()
	if _doors.is_empty():
		for g in course.gates:
			_doors.append(_door(course.half_at(g)))
		_back = _wall(course.half_at(8.0))
	_open.resize(_doors.size())
	_open.fill(0.0)
	step = -1
	_enter(0)
	_place_at(ENTRY, Runner.RUN)


func skip() -> void:
	if on:
		_finish(true)


## Taste R: zurück an den Anfang der Halle, wo nötig mit Anlauf aus der Halle davor
func retry() -> void:
	_event.clear()
	_part = 0.0
	if step <= 1:
		_place_at(ENTRY if step <= 0 else course.gates[0] + 8.0, Runner.RUN)
		return
	_place_at(course.gates[step - 1] + RUN_UP[step].x, Runner.BOARD)
	main.runner.speed = RUN_UP[step].y


## Höchster Gang, den die Halle schon kennt
func _limit() -> int:
	return Runner.RUN if step <= 0 else (Runner.BOARD if step < LESSONS.size() - 1 else Runner.BIKE)


func explain_lock() -> void:
	main.hud.toast("Walk to the door first" if step <= 0 else ("The bike comes in the last hall" if step < LESSONS.size() - 1 else "Flying has to wait until you are outside"))


func goal() -> String:
	return "" if not on or _out else ("The door is open!" if ready_to_go else str(LESSONS[step].goal))


func progress() -> float:
	return 1.0 if ready_to_go else clampf(_part, 0.0, 1.0)


func _build_goal(hud: Hud) -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = Color(Hud.INK, 0.86)
	box.set_corner_radius_all(14)
	box.border_color = Hud.ACCENT
	box.border_width_left = 7
	box.set_content_margin_all(14)
	box.content_margin_left = 24
	box.content_margin_right = 24
	_goal_box.add_theme_stylebox_override("panel", box)
	_goal_box.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_goal_box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_goal_box.offset_top = 24
	_goal_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_goal_box.visible = false
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 8)
	_goal_box.add_child(rows)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 22)
	rows.add_child(line)
	for l: Label in [_goal_count, _goal_text]:
		l.add_theme_font_size_override("font_size", 27)
		line.add_child(l)
	_goal_count.add_theme_color_override("font_color", Hud.ACCENT)
	_goal_bar.max_value = 1.0
	_goal_bar.step = 0.001
	_goal_bar.show_percentage = false
	_goal_bar.custom_minimum_size = Vector2(520, 10)
	rows.add_child(_goal_bar)
	hud.add_child(_goal_box)
	hud.move_child(_goal_box, card.get_index())


## Unter der Erde fällt kein Schnee.
func indoors() -> bool:
	return on and not _out


# --- Ablauf --------------------------------------------------------------------------------

## Vor allem anderen im Bild: hält den Runner in der Röhre.
func guard(delta: float) -> void:
	if not on:
		return
	var r: Runner = main.runner
	r.skill.energy = maxf(r.skill.energy, LEAST)
	var at := course.locate(r.up)
	if at == null or at.over > 14.0:
		if not _out and at == null or at and at.s < course.finish - 20.0:
			retry()
		return
	if at.s > course.finish:
		return
	var s := at.s
	var u := at.u
	var side := at.half - 1.1
	if course.wall[at.i] or course.wall[clampi(at.i + 2, 0, course.wall.size() - 1)]:
		side = at.half + 1.0
	u = clampf(u, -side, side)
	s = maxf(s, 9.0)
	if step < _doors.size() and not ready_to_go:
		var stop: float = course.gates[step] - HALT
		if s > stop:
			s = stop
			r.speed = move_toward(r.speed, 0.0, delta * 400.0 + r.speed * 0.5)
			if _told <= 0.0:
				_told = 6.0
				main.hud.toast("Not yet. Press R to try this hall again" if step > 1 else "Not yet", Hud.PINK)
	if absf(s - at.s) < 0.01 and absf(u - at.u) < 0.01:
		return
	var d := course.dir_at(s, u)
	r.position = main.planet.from_dir(d, r.alt)
	r.up = d
	if absf(u - at.u) > 0.01:
		# An der Wand entlang statt dagegen
		var way := course.heading(s)
		var f := way if r.fwd.dot(way) >= 0.0 else -way
		r.fwd = r.fwd.slerp(f, 1.0 - exp(-9.0 * delta)).normalized()
		r.speed *= exp(-0.5 * delta)
	r.fwd = (r.fwd - d * r.fwd.dot(d)).normalized()
	r.aim = r.fwd


func update(delta: float) -> void:
	if not on:
		return
	_told -= delta
	var r: Runner = main.runner
	r.gear_limit = _limit() if not _out else Runner.BIKE
	var at := course.locate(r.up)
	var s := at.s if at else 0.0
	for i in _doors.size():
		var up_to := 1.0 if i < step or i == step and ready_to_go else 0.0
		_open[i] = move_toward(_open[i], up_to, delta * 1.6)
		_stand(_doors[i], course.gates[i], _open[i])
	_stand(_back, 6.0, 0.0)
	if _out:
		return
	_goal_box.visible = true
	_goal_text.text = goal()
	_goal_text.add_theme_color_override("font_color", Hud.ONTO if ready_to_go else Hud.PAPER)
	_goal_bar.value = progress()
	_goal_count.text = "%d / %d" % [step + 1, LESSONS.size()]
	if not ready_to_go:
		_part = _judge(r, s, delta)
		if _part >= 1.0:
			ready_to_go = true
			main.sounds.gate(mini(step, 5))
			main.hud.toast("WELL DONE", Hud.ONTO)
	elif s > course.gates[step] + 6.0:
		if step + 1 < LESSONS.size():
			_enter(step + 1)
		else:
			_out = true
			_goal_box.visible = false
			card.show_pages(OUTSIDE, false)
			main.hud.sort_mouse()


func _enter(i: int) -> void:
	step = i
	ready_to_go = false
	_part = 0.0
	_event.clear()
	_looked = main.cam.looked
	card.show_pages(LESSONS[i].pages)
	main.hud.sort_mouse()


## Wie weit ist die Aufgabe? 1 = geschafft
func _judge(r: Runner, s: float, delta: float) -> float:
	var from: float = course.gates[step - 1] if step else 0.0
	var way: float = (s - from) / (course.gates[step] - HALT - 14.0 - from)
	match step:
		0: return minf(way, 0.5) + clampf((main.cam.looked - _looked) / 0.35, 0.0, 1.0) * 0.5
		1: return minf(r.speed / 27.8, 1.0) if r.gear >= Runner.BOARD else 0.0
		2: return way if r.gear >= Runner.BOARD else minf(way, 0.99)
		3:
			if r.speed > 14.0:
				_event.fast = true
			return 0.0 if not _event.has("fast") else (1.0 if r.speed < 1.5 else clampf(1.0 - r.speed / 40.0, 0.0, 0.95))
		4: return 1.0 if _event.has(Skill.DRIFT) else r.skill.charge * 0.95
		5: return 1.0 if _event.has("land") and s > from + 180.0 else minf(way, 0.9)
		6: return 1.0 if _event.has(Skill.SURF) else (_part + delta * 0.3 if r.dive_held and r.speed > 10.0 and _part < 0.9 else _part)
		7:
			# Wer die Wand verpasst, rollt durch die Senke und darf trotzdem weiter.
			_part += delta / 0.7 if r.wall_side else 0.0
			return maxf(_part, 1.0 if way >= 1.0 else 0.0)
		8: return way
		9: return 1.0 if r.gear >= Runner.BIKE else minf(r.speed / float(Runner.GEARS[Runner.BIKE].ab), 0.95)
	return 0.0


## Ohne Abschluss hinaus, zum Beispiel in eine neue Welt
func leave() -> void:
	on = false
	_out = false
	visible = false
	_goal_box.visible = false
	card.close()
	main.hud.guide.hushed = false
	main.hud.sort_mouse()
	main.runner.gear_limit = Runner.FLIGHT


func _finish(skipped: bool) -> void:
	leave()
	var g: Guide = main.hud.guide
	g.learn(KNOWN)
	if not skipped:
		for id in DONE_TIPS:
			g.learn(id)
	finished.emit(skipped, _fresh)


# --- Türen ---------------------------------------------------------------------------------

func _place_at(s: float, gear: int) -> void:
	var r: Runner = main.runner
	r.place(course.dir_at(s), course.heading(s))
	if gear:
		r.launch(gear, 0.0)
	r.skill.reset(maxf(0.8, r.skill.energy))
	r.skill.light = 1.0
	main.fade.state = Fade.AWAKE
	main.fade.forget_places()
	main._settle()


func _stand(n: Node3D, s: float, lifted: float) -> void:
	var d := course.dir_at(s)
	n.position = main.planet.from_dir(d, course.alt_at(s) + lifted * 24.0)
	n.basis = Basis.looking_at(course.heading(s), d)
	n.visible = lifted < 0.99 and n.position.distance_squared_to(main.runner.position) < 1.0e6


## Schott aus zwei Platten mit Warnstreifen und einem leuchtenden Rand
func _door(half: float) -> Node3D:
	var n := _wall(half)
	var light := _plain(Color(3.0, 1.5, 0.4))
	for x: float in [-half - 0.4, 0.0, half + 0.4]:
		CourseModel._box(n, Vector3(0.35, 20.0, 1.6), Vector3(x, 9.0, 0.0), light)
	for y: float in [2.2, 6.4]:
		CourseModel._box(n, Vector3(half * 2.0 + 1.0, 0.9, 1.7), Vector3(0.0, y, 0.0), _orange)
	return n


## Drinnen gibt es keine Sonne, also feste Farben
static func _plain(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = c
	return m


func _wall(half: float) -> Node3D:
	var n := Node3D.new()
	add_child(n)
	CourseModel._box(n, Vector3(half * 2.0 + 14.0, 34.0, 1.2), Vector3(0.0, 8.0, 0.0), _plain(Color(0.13, 0.13, 0.17)))
	for x: float in [-half * 0.5, half * 0.5]:
		CourseModel._box(n, Vector3(half * 0.8, 3.0, 1.5), Vector3(x, 12.0, 0.0), _plain(Color(0.24, 0.24, 0.30)))
	return n
