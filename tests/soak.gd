extends SceneTree
## Dauertest ohne Eingabe: ein Bot fährt durch alle Gänge.
## godot --headless --max-fps 60 --path . -s tests/soak.gd -- 60
## Mit Zielordner macht er zusätzlich Bilder: ... -- 60 ordner

var _t := 0.0
var _limit := 60.0
var _shots := ""
var _next_shot := 0.5
var _top := 0.0
var _dist := 0.0
var _errors := 0
var _missing := 0
var _coarse := 0
var _frames := 0
var _slowest := 0
var _last := 0
var _rail := 0.0
var _ramps := 0
var _drift := 0.0
var _seen := {}
var _booms := 0
var _swims := 0
var _crashes := 0
var _main: Node


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0: _limit = float(a[0])
	if a.size() > 1: _shots = a[1]
	_main = load("res://scenes/main.tscn").instantiate()
	_main.bot = _drive
	root.add_child(_main)
	_main.runner.boomed.connect(func() -> void: _booms += 1)
	_main.runner.road_changed.connect(func(text: String) -> void: _ramps += int(text != ""))
	_main.runner.crashed.connect(func(_i: float) -> void: _crashes += 1)
	_main.runner.splashed.connect(func(_s: float) -> void: _swims += 1)


func _drive(m: Node, _delta: float) -> void:
	var r: Runner = m.runner
	var c := fmod(_t, 75.0)
	r.move_input = Vector2(cos(_t * 0.8) * 0.2, 1.0) if c > 50.0 else Vector2(0, 1)
	r.jump_held = r.gear == Runner.FLIGHT and c > 45.0 and c < 50.0
	r.dive_held = r.gear == Runner.FLIGHT and c > 56.0
	if _t > 1.0 and (r.gear < Runner.BIKE or (c > 40.0 and c < 45.0)):
		r.shift_up()
	r.drift_held = c > 60.0 and c < 64.0
	if r.on_rail:
		# Zwischen den Spuren wechseln, damit auch Abfahrten vorkommen
		r.move_input.x = signf(sin(_t * 0.4)) if fmod(_t, 2.0) > 1.0 else 0.0
	if c > 68.0:
		r.move_input = Vector2(0, -1)
	if r.swimming:
		r.press_jump()


func _process(delta: float) -> bool:
	_t += delta
	var r: Runner = _main.runner
	_frames += 1
	_top = maxf(_top, r.speed)
	_dist += r.speed * delta
	_rail += delta * float(r.on_rail)
	_drift += delta * float(r.drifting())
	_seen[r.gear + 1] = true
	var real: float = _main.planet.altitude(r.position)
	var low: float = -3.1 if r.swimming else _main.planet.floor_alt(r.position) - 0.05
	if r.on_rail:
		# Der Tunnel führt auch unter Meer und Bergen hindurch.
		low = -60.0
	if not r.position.is_finite() or not is_finite(r.speed) or real < low or absf(r.fwd.dot(r.up)) > 0.01 or r.speed > Runner.SPEED_LIMIT:
		_errors += 1
	var d: int = _main.planet.depth_below(r.position)
	_missing += int(d < 0)
	_coarse += int(d < 6 and r.height_above() < 300.0)
	var now := Time.get_ticks_usec()
	if _last > 0 and _t > 1.0: _slowest = maxi(_slowest, now - _last)
	_last = now
	if _shots != "" and _t > _next_shot:
		_next_shot += 3.0
		root.get_texture().get_image().save_jpg("%s/%03d.jpg" % [_shots, int(_t)])
	if _t < _limit:
		return false
	var gears := _seen.keys()
	gears.sort()
	print("Sekunden %d | %.0f km | Spitze Mach %.2f | Gänge %s | Autobahn %.0f s, Rampen %d, Drift %.0f s | Knalle %d | Wasser %d | Stürze %d" % [
		_t, _dist / 1000.0, _top / 343.0, gears, _rail, _ramps, _drift, _booms, _swims, _crashes])
	print("Fehler %d | Boden fehlte %d, zu grob %d von %d | längstes Bild %.1f ms | Speicher %.0f MB | Nodes %d | %s" % [
		_errors, _missing, _coarse, _frames, _slowest / 1000.0, OS.get_static_memory_usage() / 1e6,
		Performance.get_monitor(Performance.OBJECT_NODE_COUNT), _main.planet.stats()])
	return true
