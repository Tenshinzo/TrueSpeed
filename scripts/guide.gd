class_name Guide
extends PanelContainer
## Infotexte am unteren Bildrand: Jede neue Lage wird einmal erklärt.
## Ein Text verschwindet, sobald die passende Aktion gelungen ist, aber nie vor LEAST Sekunden.

const SAVE := "user://infotexte.cfg"
const LEAST := 8.0
const PATIENCE := 25.0       ## So lange wartet ein Text höchstens, wenn der nächste drängt.
const URGENT: Array[String] = ["sturz", "schwimmen", "flug", "autobahn", "abfahrt"]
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
	_known.clear()
	_did.clear()
	_queue.clear()
	_drop()
	_file.clear()
	if save_path:
		_file.save(save_path)


func showing() -> String:
	return _now.get("id", "")


func update(delta: float) -> void:
	_watch(delta)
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
	var riding := func() -> bool: return r.gear >= Runner.BOARD and not r.down()

	if r.down():
		_first("sturz", "Gestürzt! Bäume, Felsen, Mauern und zu steile Hänge werfen dich ab. Steh kurz auf, dann bringt dich E zurück aufs Board.",
			riding)
		return
	if r.swimming:
		_first("schwimmen", "Zu langsam auf dem Wasser, und du gehst unter. Mit der Leertaste springst du wieder heraus.",
			func() -> bool: return not r.swimming)
		return
	if r.gear == Runner.FLIGHT:
		_first("flug", "Du fliegst! Lenk einmal in jede Richtung.", both.call(["hoch", "runter", "links", "rechts"]),
			func() -> bool: return r.gear == Runner.FLIGHT,
			[["Leertaste: hoch", has.call("hoch")], ["Strg: runter", has.call("runter")], ["A: links", has.call("links")], ["D: rechts", has.call("rechts")]])
		return
	if r.on_rail:
		if r.on_ramp():
			return
		if _known.has("autobahn") and r.exit_ahead and r.exit_distance < 6000.0 and r.lane == 0:
			show_tip("abfahrt", "Eine Abfahrt kommt. Nur sie führt aus dem Tunnel: Zieh mit D auf die äußere Spur, dann fährst du von selbst ab.",
				func() -> bool: return r.lane == 1 or r.on_ramp(), func() -> bool: return r.on_rail and not r.on_ramp())
		_first("autobahn", "Autobahn! Hier wirst du schneller als überall sonst am Boden. Wechsle mit A oder D die Spur. Fliegen und springen geht im Tunnel nicht.",
			has.call("spur"), func() -> bool: return r.on_rail and not r.on_ramp())
		return
	if r.gear == Runner.RUN:
		_first("start", "Willkommen! Lauf mit W los und schau dich mit der Maus um.", both.call(["laufen", "umsehen"]), func() -> bool: return r.gear == Runner.RUN,
			[["W: laufen", has.call("laufen")], ["Maus: umsehen", has.call("umsehen")]])
		if _known.has("start"):
			_first("board", "Drück E und spring auf dein Board. Mit Q schaltest du wieder herunter.", riding)
		return
	if r.shift_ready >= 0.0:
		var from := r.gear
		var still := func() -> bool: return r.gear == from and r.shift_ready >= 0.0
		if from == Runner.BOARD:
			_first("bike", "Schnell genug zum Schalten! Drück E, dann wird aus dem Board ein Bike. Triffst du den Moment genau, gibt es Extraschub.",
				func() -> bool: return r.gear >= Runner.BIKE, still)
		elif r.no_flight:
			pass
		elif from == Runner.BIKE:
			_first("abheben", "Fast Schallgeschwindigkeit! Drück E, und dein Bike hebt ab.", func() -> bool: return r.gear == Runner.FLIGHT, still)
	if r.on_water:
		var began := _drive_time
		_first("wasser", "Übers Wasser trägt dich nur das Tempo. Bleib über %d km/h und brems nicht." % roundi(r.sink_speed * 3.6),
			func() -> bool: return r.on_water and _drive_time > began + 2.0 or not r.on_water and not r.swimming, func() -> bool: return not r.swimming)
	if _air > 0.7 and _known.has("board"):
		_first("luft", "Airtime! An spitzen Kuppen hebst du von selbst ab. Mit Strg drückst du dich früher zurück auf den Boden.", has.call("tauchen"))
	if _known.has("board") and r.speed > 25.0:
		_first("drift", "Halt die linke Maustaste oder Umschalt und lenk dazu: So driftest du durch enge Kurven.", has.call("drift"))
	if _known.has("drift") and r.speed > 25.0:
		_first("bremsen", "S bremst sanft. Mit S und der Drifttaste zusammen legst du eine Vollbremsung hin.", has.call("bremsen"))
	if _known.has("drift") and _near_entry():
		_first("auffahrt", "Eine Auffahrt! Auf der Karte ist sie gelb. Fahr mit Schwung durch den gelben Bogen, dann führt sie dich von selbst auf die Autobahn.",
			func() -> bool: return r.on_rail, func() -> bool: return r.on_rail or _near_entry())
	if _known.has("drift") and _drive_time > 90.0:
		_first("karte", "M öffnet die Weltkarte. Ein Rechtsklick darauf setzt ein Ziel, das dir den Weg zeigt.", has.call("karte"))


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
