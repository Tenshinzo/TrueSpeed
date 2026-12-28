class_name Guide
extends PanelContainer
## Infotexte am unteren Bildrand: Jede neue Lage wird einmal erklärt.
## Ein Text verschwindet, sobald die passende Aktion gelungen ist, aber nie vor LEAST Sekunden.

const SAVE := "user://infotexte.cfg"
const LEAST := 8.0
const PATIENCE := 25.0       ## So lange wartet ein Text höchstens, wenn der nächste drängt.
const URGENT: Array[String] = ["sturz", "nacht", "schatten", "verloren", "schwimmen", "flug", "autobahn", "abfahrt"]
const INK := Color(0.07, 0.08, 0.18)
const PAPER := Color(1.0, 0.99, 0.95)
const DONE := Color(0.40, 0.92, 0.62)

signal learned(id: String)

var enabled := true:
	set(on):
		enabled = on
		if not on:
			_queue.clear()
			_drop()
## Die Einführung erklärt gerade selbst
var hushed := false
## Leer: nichts speichern (Tests)
var save_path := SAVE

var _file := ConfigFile.new()
var _known := {}
var _queue: Array[Dictionary] = []
var _now := {}               ## gezeigter Text: id, text, done, still, steps
var _time := 0.0
var _text := Label.new()
var _steps := HBoxContainer.new()
var _fade: Tween

# Was der Spieler seit dem Start schon getan hat
var _runner: Runner
var _hud: Hud
var _did := {}
var _drive_time := 0.0
var cam: ChaseCamera
var _last_lane := 0
var _air := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	modulate.a = 0.0
	visible = false
	var box := StyleBoxFlat.new()
	box.bg_color = Color(INK, 0.86)
	box.set_corner_radius_all(14)
	box.border_color = Color(1.0, 0.45, 0.15)
	box.border_width_left = 7
	box.content_margin_left = 26
	box.content_margin_right = 24
	box.content_margin_top = 12
	box.content_margin_bottom = 13
	add_theme_stylebox_override("panel", box)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 6)
	add_child(rows)
	_text.add_theme_font_size_override("font_size", 25)
	_text.add_theme_color_override("font_color", PAPER)
	_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.custom_minimum_size.x = 820
	rows.add_child(_text)
	_steps.alignment = BoxContainer.ALIGNMENT_CENTER
	_steps.add_theme_constant_override("separation", 30)
	rows.add_child(_steps)


func setup(runner: Runner, hud: Hud) -> void:
	_runner = runner
	runner.skill.scored.connect(func(kind: StringName, _chain: int, _gain: float) -> void:
		_did[{Skill.SURF: "surfen", Skill.DRIFT: "schub", Skill.LANDING: "landung"}.get(kind, "")] = true)
	_hud = hud
	if save_path and _file.load(save_path) == OK:
		for id in _file.get_section_keys("gesehen") if _file.has_section("gesehen") else PackedStringArray():
			_known[id] = true


## Zeigt einen Text, jeden nur einmal pro Spieler. done = gibt true zurück, sobald die Aktion gelungen ist.
## still = solange true passt der Text noch zur Lage, sonst verschwindet er und kommt beim nächsten Mal wieder.
## steps = Teilschritte als [Beschriftung, Callable], die einzeln abgehakt werden.
func show_tip(id: String, text: String, done: Callable, still := Callable(), steps: Array = []) -> void:
	if not enabled or _known.has(id) or _now.get("id", "") == id:
		return
	for q in _queue:
		if q.id == id:
			return
	_queue.append({id = id, text = text, done = done, still = still, steps = steps})


## Alle Texte wieder von vorn
func forget() -> void:
	var keep := ["intro", Bunker.KNOWN].filter(knows)
	_known.clear()
	_did.clear()
	_queue.clear()
	_drop()
	_file.clear()
	for id: String in keep:
		learn(id)
	if save_path:
		_file.save(save_path)


func knows(id: String) -> bool:
	return _known.has(id)


## Merkt sich etwas ohne eigenen Text.
func learn(id: String) -> void:
	_known[id] = true
	_file.set_value("gesehen", id, true)
	if save_path:
		_file.save(save_path)


func showing() -> String:
	return _now.get("id", "")


func update(delta: float) -> void:
	_watch(delta)
	if hushed:
		_queue.clear()
		_drop()
		return
	if enabled:
		_teach()
	var room := get_parent_area_size()
	position = Vector2((room.x - size.x) * 0.5, room.y - size.y - 26.0)
	if _now:
		_time += delta
		_mark_steps()
		if _now.done.call():
			_now.good = true
		if _time < LEAST:
			return
		if _now.get("good", false):
			_known[_now.id] = true
			learned.emit(_now.id)
			_file.set_value("gesehen", _now.id, true)
			if save_path:
				_file.save(save_path)
			_drop()
		elif (_now.still.is_valid() and not _now.still.call()) or _pressed():
			_drop()
	elif not _hud.busy():
		var i := _next()
		if i >= 0:
			_open(_queue.pop_at(i))


## Nächster Text, der noch zur Lage passt. Veraltete fallen heraus.
func _next() -> int:
	_queue = _queue.filter(func(q: Dictionary) -> bool: return not q.still.is_valid() or q.still.call())
	for i in _queue.size():
		if _queue[i].id in URGENT:
			return i
	return 0 if _queue else -1


## true, wenn ein anderer Text jetzt wichtiger ist als der gezeigte
func _pressed() -> bool:
	var i := _next()
	return i >= 0 and (_time > PATIENCE or (_queue[i].id in URGENT and _now.id not in URGENT))


func _open(tip: Dictionary) -> void:
	_now = tip
	_time = 0.0
	_text.text = tip.text
	for c in _steps.get_children():
		_steps.remove_child(c)
		c.queue_free()
	for s: Array in tip.steps:
		var l := Label.new()
		l.text = s[0]
		l.add_theme_font_size_override("font_size", 23)
		_steps.add_child(l)
	_steps.visible = not tip.steps.is_empty()
	reset_size()
	visible = true
	_blend(1.0)


func _drop() -> void:
	if _now:
		_now = {}
		_blend(0.0)


func _blend(to: float) -> void:
	if _fade:
		_fade.kill()
	_fade = create_tween()
	_fade.tween_property(self, "modulate:a", to, 0.35)
	if to == 0.0:
		_fade.tween_callback(hide)


func _mark_steps() -> void:
	for i in _now.steps.size():
		var ok: bool = _now.steps[i][1].call()
		var l: Label = _steps.get_child(i)
		l.text = ("✓ " if ok else "") + _now.steps[i][0]
		l.add_theme_color_override("font_color", DONE if ok else Color(PAPER, 0.75))


# --- Was gibt es gerade zu lernen? ----------------------------------------------------

## Merkt sich, was der Spieler tut.
func _watch(delta: float) -> void:
	var r := _runner
	var v := r.move_input
	_drive_time += delta
	if v.y > 0.3 and r.speed > 2.0:
		_did.laufen = true
	if cam and cam.looked > 0.35:
		_did.umsehen = true
	if r.hard_brake and r.speed > 5.0:
		_did.bremsen = true
	if r.drifting():
		_did.drift = true
	if r.gear == Runner.FLIGHT:
		if r.jump_held or r.flight_pitch > 0.35:
			_did.hoch = true
		if r.dive_held or r.flight_pitch < -0.12:
			_did.runter = true
		if v.x < -0.3:
			_did.links = true
		if v.x > 0.3:
			_did.rechts = true
	_air = _air + delta if r.airborne and r.gear != Runner.FLIGHT else 0.0
	if _air > 0.0 and r.dive_held:
		_did.tauchen = true
	if r.on_rail and not r.on_ramp():
		if r.lane != _last_lane:
			_did.spur = true
		_last_lane = r.lane
	else:
		_last_lane = 0
	if _hud.map_open:
		_did.karte = true
	if _hud.goal != Vector3.ZERO:
		_did.ziel = true


func _teach() -> void:
	var r := _runner
	var has := func(key: String) -> Callable: return func() -> bool: return _did.has(key)
	var both := func(keys: Array) -> Callable: return func() -> bool: return keys.all(func(k: String) -> bool: return _did.has(k))
	var on_trial := func() -> bool: return r.on_trial
	var riding := func() -> bool: return r.gear >= Runner.BOARD and not r.down()

	if r.down():
		_first("sturz", "You crashed! Trees, rocks, walls and slopes that are too steep throw you off. Get back on your feet, then press E to hop back on your board.",
			riding)
		return
	if r.swimming:
		_first("schwimmen", "Go too slow on water and you sink. Press Space to jump back out.",
			func() -> bool: return not r.swimming)
		return
	if r.gear == Runner.FLIGHT:
		_first("flug", "You're flying! Steer once in every direction.", both.call(["hoch", "runter", "links", "rechts"]),
			func() -> bool: return r.gear == Runner.FLIGHT,
			[["Space: up", has.call("hoch")], ["Ctrl: down", has.call("runter")], ["A: left", has.call("links")], ["D: right", has.call("rechts")]])
		return
	if r.on_rail:
		if r.on_ramp():
			return
		if _known.has("autobahn") and r.exit_ahead and r.exit_distance < 6000.0 and r.lane == 0:
			show_tip("abfahrt", "An exit is coming up. Exits are the only way out of the tunnel: press D to move to the outer lane and you'll take it automatically.",
				func() -> bool: return r.lane == 1 or r.on_ramp(), func() -> bool: return r.on_rail and not r.on_ramp())
		_first("autobahn", "Highway! You can go faster here than anywhere else on the ground. Change lanes with A or D. Flying and jumping don't work in the tunnel.",
			has.call("spur"), func() -> bool: return r.on_rail and not r.on_ramp())
		return
	if r.gear == Runner.RUN:
		_first("start", "Welcome! Press W to run and look around with the mouse.", both.call(["laufen", "umsehen"]), func() -> bool: return r.gear == Runner.RUN,
			[["W: run", has.call("laufen")], ["Mouse: look around", has.call("umsehen")]])
		if _known.has("start"):
			_first("board", "Press E to hop on your board. Q shifts back down.", riding)
		return
	var next := _hud.cities.next_city()
	if next >= 0 and _known.has("board") and not r.on_trial:
		var towers := _hud.cities.towers
		var close := towers[next].distance_to(r.up) * Planet.RADIUS < 5000.0
		var name := _hud.cities.title(next)
		_first("stadt", "%s has lost its light. Follow the marker on the minimap to get there. Out here only the sun keeps you going, so watch the clock above your energy." % name,
			func() -> bool: return towers[next].distance_to(r.up) * Planet.RADIUS < 24000.0)
		if close:
			_first("anker", "Every orange track around %s ends at a Light Anchor. Finish both, at any speed, and the Lighthouse burns again." % name,
				func() -> bool: return r.on_trial)
	if _hud.fade.drop and _hud.fade.state == Fade.AWAKE:
		_first("verloren", "You faded and your cargo stayed behind. It's marked in blue on the map. You have one chance to get it back: fade again first and it's gone.",
			func() -> bool: return _hud.fade.drop.is_empty() or _hud.map_open)
	if r.skill.night and r.skill.light < 0.3:
		_first("nacht", "Night drains your energy fast. Keep heading west and you'll catch up with the sun. M shows where it's still light.",
			func() -> bool: return r.skill.light > 0.7)
	elif r.skill.light < 0.3:
		_first("schatten", "Only the big shadows of mountains and ravines are dangerous: no sun, no energy. Techniques keep you going until you're back in the light.",
			func() -> bool: return r.skill.light > 0.7)
	if r.on_trial and r.speed > 25.0:
		_first("energie", "The sun bar is your energy. It fills in sunlight and with every technique. The fuller it is, the faster you can go.",
			func() -> bool: return r.skill.energy > 0.6, on_trial)
		_first("surfen", "Hold Ctrl while going downhill to surf the slope, then let go as it climbs again. You gain speed and energy.",
			has.call("surfen"), on_trial)
		_first("schub", "Drift through a corner until the ring is full, then let go for a boost.", has.call("schub"), on_trial)
		_first("landung", "Match the slope when you touch down. A perfect landing gives you speed and energy, a hard one costs both. Ctrl brings you down sooner.", has.call("landung"), on_trial)
		return
	if r.shift_ready >= 0.0:
		var from := r.gear
		var still := func() -> bool: return r.gear == from and r.shift_ready >= 0.0
		if from == Runner.BOARD:
			_first("bike", "Fast enough to shift! Press E and your board turns into a bike. Do it while the marker crosses the bright zone and you get an extra boost.",
				func() -> bool: return r.gear >= Runner.BIKE, still)
		elif r.no_flight:
			pass
		elif from == Runner.BIKE:
			_first("abheben", "Almost at the speed of sound! Press E and your bike takes off.", func() -> bool: return r.gear == Runner.FLIGHT, still)
	if r.on_water:
		var began := _drive_time
		_first("wasser", "Only speed carries you across water. Stay above %d km/h and don't brake." % roundi(r.sink_speed * 3.6),
			func() -> bool: return r.on_water and _drive_time > began + 2.0 or not r.on_water and not r.swimming, func() -> bool: return not r.swimming)
	if _air > 0.7 and _known.has("board"):
		_first("luft", "Airtime! Sharp crests launch you on their own. Hold Ctrl to dive straight for the ground, let go to ease out again.", has.call("tauchen"))
	if _known.has("board") and r.speed > 25.0:
		_first("drift", "Hold the left mouse button or Shift while steering to drift through tight corners.", has.call("drift"))
	if _known.has("drift") and r.speed > 25.0:
		_first("bremsen", "S brakes gently. Press S and the drift key together for an emergency stop.", has.call("bremsen"))
	if _known.has("drift") and _near_entry():
		_first("auffahrt", "An on-ramp! It's yellow on the map. Ride through the yellow arch at speed and it will take you onto the highway.",
			func() -> bool: return r.on_rail, func() -> bool: return r.on_rail or _near_entry())
	if _known.has("drift") and _drive_time > 90.0:
		_first("karte", "M opens the world map. Right-click it to set a waypoint that shows you the way.", has.call("karte"))


## Wie show_tip, nur ohne Umweg, wenn der Text schon bekannt ist
func _first(id: String, text: String, done: Callable, still := Callable(), steps: Array = []) -> void:
	if not _known.has(id):
		show_tip(id, text, done, still, steps)


func _near_entry() -> bool:
	if not _runner.roads:
		return false
	for q in _runner.roads.near:
		if not q.from_way and q.dirs[0].distance_to(_runner.up) * Planet.RADIUS < 1300.0:
			return true
	return false
