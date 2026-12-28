class_name Trial
extends Node
## Zeitlauf auf einer Strecke: Startlinie, Zwischenzeiten, Ziel, Medaillen und Bestzeit.
## Wer von der Bahn fällt, fährt einfach weiter. Nur ausgelassene Tore zählen nicht.

signal started
signal passed(gate: int, time: float, ahead: float)       ## ahead = Vorsprung auf die Bestzeit, NAN ohne
signal finished(time: float, medal: int, record: bool)
signal failed(why: String)

enum { IDLE, READY, RUNNING, DONE, LOST }
enum { NO_MEDAL, BRONZE, SILVER, GOLD, MASTER }

const MEDALS: Array[String] = ["", "BRONZE", "SILVER", "GOLD", "MASTER"]
## Anteil an der Goldzeit
const LIMITS: Array[float] = [INF, 1.35, 1.1, 1.0, 0.92]
const ROLL := 40.0               ## Tempo beim fliegenden Start
const ASIDE := 20.0              ## so weit neben der Bahn zählt ein Tor noch
const LEAVE := 500.0

var save_path := "user://trials.cfg"
var runner: Runner
var courses: Courses
var state := IDLE
var course: Course
var time := 0.0
var gate := 0                    ## nächstes Tor
var splits := PackedFloat32Array()
var medal := NO_MEDAL
var record := false
var gap := NAN                   ## Vorsprung am letzten Tor
var before := 0.0                ## Bestzeit vor diesem Lauf, 0 = keine

var block := Callable()          ## (Strecke) -> Grund, warum sie noch zu ist

var _file := ConfigFile.new()
var _s := 0.0                    ## Ort auf der Bahn im letzten Bild


func setup(r: Runner, c: Courses) -> void:
	runner = r
	courses = c
	if save_path:
		_file.load(save_path)


func active() -> bool:
	return state != IDLE


func best(c: Course) -> float:
	return _file.get_value(c.id, "best", 0.0)


## Einmal ins Ziel gekommen, egal wie schnell
func done(c: Course) -> bool:
	return best(c) > 0.0


## Eigenes Siegel einer Stadt: gibt es nur, wer alle ihre Strecken selbst geschafft hat.
func has_seal(city: String) -> bool:
	return _file.get_value("seals", city, false)


func earn_seal(city: String) -> void:
	_file.set_value("seals", city, true)
	if save_path:
		_file.save(save_path)


static func medal_for(c: Course, t: float) -> int:
	for m in [MASTER, GOLD, SILVER, BRONZE]:
		if t <= c.par * LIMITS[m]:
			return m
	return NO_MEDAL


## Setzt den Runner mit Schwung vor die Startlinie. Der Aufrufer lädt danach das Gelände.
## u = Meter rechts der Mitte
func place(c: Course, u := 0.0) -> void:
	course = c
	_ready_up()
	runner.place(c.dir_at(4.0, u), c.heading(4.0))
	runner.launch(Runner.BOARD, ROLL)
	runner.skill.reset()
	_s = 4.0


func leave() -> void:
	state = IDLE
	course = null
	runner.on_trial = false
	runner.rough = false


## Meter ab dem Anfang der Bahn
func along() -> float:
	return _s


## Weiter an einem Lichtstrahl der Meisterprüfung, ohne die Uhr anzuhalten
func resume_at(s: float) -> void:
	runner.place(course.dir_at(s, 0.0), course.heading(s))
	runner.launch(Runner.BOARD, 62.0)
	runner.on_trial = true
	_s = s


func update(delta: float) -> void:
	if state == IDLE:
		_look_for_start()
		return
	var at := course.locate(runner.up)
	if at == null or at.over > LEAVE and state != RUNNING or runner.gear == Runner.FLIGHT:
		if state == RUNNING:
			failed.emit("You left the track")
		leave()
		return
	var s := at.s
	var step := s - _s
	# Ein Satz zurück oder ein Ortswechsel ist keine Fahrt über eine Linie.
	var real := absf(step) < maxf(runner.speed, 20.0) * delta * 3.0 + 25.0
	if state != RUNNING:
		if real and _s < course.start and s >= course.start and at.over < 2.0:
			_begin((s - course.start) / maxf(runner.speed, 1.0))
		_s = s
		return
	time += delta
	_s = s
	runner.rough = at.over > 3.0 and not runner.airborne
	if not real or gate >= course.gates.size() or s < course.gates[gate]:
		return
	if at.over > ASIDE:
		state = LOST
		failed.emit("Gate missed")
		return
	var t := time - clampf((s - course.gates[gate]) / maxf(runner.speed, 1.0), 0.0, delta)
	splits.append(t)
	var old: PackedFloat32Array = _file.get_value(course.id, "splits", PackedFloat32Array())
	gap = old[gate] - t if gate < old.size() else NAN
	gate += 1
	if gate < course.gates.size():
		passed.emit(gate - 1, t, gap)
	else:
		_end(t)


func _ready_up() -> void:
	state = READY
	time = 0.0
	gate = 0
	splits.clear()
	gap = NAN
	medal = NO_MEDAL
	record = false
	before = best(course)
	runner.rough = false
	runner.on_trial = true


func _look_for_start() -> void:
	if runner.gear == Runner.RUN or runner.gear == Runner.FLIGHT or runner.on_rail:
		return
	for c: Course in courses.near(runner.up * Planet.RADIUS):
		if c == courses.bunker:
			continue
		var at := c.locate(runner.up)
		if at and at.over <= 0.0 and at.s < c.start and runner.fwd.dot(c.heading(at.s)) > 0.5:
			if block.is_valid() and block.call(c) != "":
				continue
			course = c
			_ready_up()
			_s = at.s
			return


func _begin(late: float) -> void:
	_ready_up()
	state = RUNNING
	time = late
	started.emit()


func _end(t: float) -> void:
	state = DONE
	runner.rough = false
	time = t
	medal = medal_for(course, t)
	record = before <= 0.0 or t < before
	if record:
		_file.set_value(course.id, "best", t)
		_file.set_value(course.id, "splits", splits)
		if save_path:
			_file.save(save_path)
	finished.emit(t, medal, record)


static func clock(t: float) -> String:
	return "%d:%05.2f" % [int(t / 60.0), fmod(t, 60.0)]
