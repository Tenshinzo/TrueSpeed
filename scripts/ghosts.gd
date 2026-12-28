class_name Ghosts
extends Node3D
## Beste Läufe als durchsichtige Mitfahrer. Aufgezeichnet werden dieselben Pakete, die Mitspieler sonst
## über das Netz schicken, deshalb bewegt sich ein Geist genau wie ein echter Mitspieler.

const FOLDER := "user://ghosts"
const EVERY := 0.15
const MOST := 4                  ## je Strecke: der eigene und die von Mitspielern
const LARGEST := 260000          ## Bytes je Lauf
const TINT := Color(0.55, 0.92, 1.0)

var folder := FOLDER
var trial: Trial
var runner: Runner
var planet: Planet
var net: Net
var on := true

var _tape := PackedByteArray()
var _wait := 0.0
var _runs := {}                  ## Strecke -> {Name: {time, tape}}
var _riders: Array[Dictionary] = []


func setup(t: Trial, n: Net) -> void:
	trial = t
	runner = t.runner
	planet = runner.planet
	net = n
	trial.started.connect(_on_started)
	trial.finished.connect(_on_finished)
	net.ghost.connect(_on_ghost)
	net.ghost_wanted.connect(func(id: int, course: String) -> void:
		var mine: Dictionary = _load(course).get("", {})
		if mine:
			net.send_ghost(id, course, mine.time, mine.tape))


func update(delta: float) -> void:
	if trial.state != Trial.RUNNING:
		if _riders and trial.state != Trial.DONE:
			_clear()
	else:
		_wait -= delta
		if _wait <= 0.0:
			_wait += EVERY
			if _tape.size() < LARGEST:
				var here: Array[float] = [runner.position.x + planet.ox, runner.position.y + planet.oy, runner.position.z + planet.oz]
				_tape.append_array(RemotePlayer.pack(runner, here, runner.velocity()))
	for r in _riders:
		var o: RemotePlayer = r.node
		r.clock += delta
		while r.next < r.count and r.clock >= r.next * EVERY:
			var b: PackedByteArray = r.tape.slice(r.next * RemotePlayer.BYTES, (r.next + 1) * RemotePlayer.BYTES)
			b.encode_u32(0, int((Net.clock - r.clock + r.next * EVERY) * 10000.0))
			o.receive(b)
			r.next += 1
		o.update(delta, runner.position, runner)


func _on_started() -> void:
	_tape.clear()
	_wait = 0.0
	_clear()
	if not on:
		return
	var id := trial.course.id
	net.want_ghosts(id)
	var runs := _load(id)
	for who: String in runs:
		var o := RemotePlayer.new()
		o.planet = planet
		o.color = TINT if who == "" else Color(1.0, 0.72, 0.9)
		o.title = "%s  %s" % ["Your best" if who == "" else who, Trial.clock(runs[who].time)]
		add_child(o)
		_fade_out(o)
		var tape: PackedByteArray = runs[who].tape
		_riders.append({node = o, tape = tape, count = tape.size() / RemotePlayer.BYTES, next = 0, clock = trial.time})


static func _fade_out(n: Node) -> void:
	for c in n.get_children():
		if c is MeshInstance3D:
			c.transparency = 0.6
			c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_fade_out(c)


func _clear() -> void:
	for r in _riders:
		r.node.queue_free()
	_riders.clear()


func _on_finished(time: float, _medal: int, record: bool) -> void:
	if record:
		_keep(trial.course.id, "", time, _tape.duplicate())
		net.send_ghost(0, trial.course.id, time, _tape)


func _on_ghost(who: String, course: String, time: float, tape: PackedByteArray) -> void:
	if tape.size() % RemotePlayer.BYTES or tape.size() < RemotePlayer.BYTES * 20 or tape.size() > LARGEST or not is_finite(time) or time <= 0.0:
		return
	if trial.courses.list.any(func(c: Course) -> bool: return c.id == course):
		_keep(course, who, time, tape)


func _keep(course: String, who: String, time: float, tape: PackedByteArray) -> void:
	var runs := _load(course)
	if runs.has(who) and runs[who].time <= time and who != "":
		return
	runs.erase(who)
	runs[who] = {time = time, tape = tape}
	while runs.size() > MOST:
		for k: String in runs:
			if k != "":
				runs.erase(k)
				break
	if folder:
		DirAccess.make_dir_recursive_absolute(folder)
		var f := FileAccess.open("%s/%s.dat" % [folder, course], FileAccess.WRITE)
		if f:
			f.store_var(runs)


func _load(course: String) -> Dictionary:
	if not _runs.has(course):
		var runs: Variant = null
		var path := "%s/%s.dat" % [folder, course]
		if folder and FileAccess.file_exists(path):
			runs = FileAccess.open(path, FileAccess.READ).get_var()
		_runs[course] = runs if runs is Dictionary else {}
	return _runs[course]
