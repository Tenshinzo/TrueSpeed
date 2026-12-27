extends SceneTree
## Das echte Spiel ohne Testfahrer: neue Welt, Menü hält an, Reise von der Basis in die erste Stadt.
## godot --headless --fixed-fps 60 --path . -s tests/start.gd

var _main: Node
var _fails := 0


func _ok(good: bool, what: String) -> void:
	_fails += int(not good)
	print("ok      " if good else "FEHLER  ", what)


func _initialize() -> void:
	_main = load("res://scenes/main.tscn").instantiate()
	_main.world.save_path = "user://start_test.cfg"
	_main.trial.save_path = ""
	DirAccess.remove_absolute(ProjectSettings.globalize_path(_main.world.save_path))
	root.add_child(_main)
	_run.call_deferred()


func _run() -> void:
	var r: Runner = _main.runner
	var w: World = _main.world
	_main.updater.set_automatic(false)
	for i in 90:
		await process_frame
	_ok(FileAccess.file_exists(w.save_path) and _main.cities.haven_name(r.up) == "base", "neue Welt an der Basis, gleich gespeichert")
	_ok(_main.hud.goal.distance_to(_main.cities.towers[0]) < 0.001, "Wegpunkt zeigt zur ersten Stadt")
	_main.hud.open_menu(true)
	await process_frame
	var sun: float = _main.daylight.sun_lon
	for i in 60:
		await process_frame
	_ok(_main.daylight.sun_lon == sun, "Menü hält die Zeit an")
	_main.hud.open_menu(false)
	await process_frame
	await process_frame
	_ok(_main.daylight.sun_lon != sun, "danach geht es weiter")
	_main.go_back()
	_ok(_main.cities.haven_name(r.up) == "base", "R bringt zurück an den sicheren Ort")
	# Reise: Board, dann Bike, immer auf das Ziel zu. Die Eingabe kommt vom Test.
	_main.bot = _ride
	var time := 0.0
	var dark := 0.0
	var least := 1.0
	var fades := [0]
	var crashes := [0]
	_main.fade.faded.connect(func(_a: bool, _b: bool) -> void: fades[0] += 1)
	r.crashed.connect(func(_i: float) -> void: crashes[0] += 1)
	while time < 600.0 and r.up.distance_to(_main.cities.towers[0]) * Planet.RADIUS > 700.0:
		await process_frame
		time += 1.0 / 60.0
		dark += (1.0 - r.skill.light) / 60.0
		least = minf(least, r.skill.energy)
	print("Reise %.0f s, davon %.0f s im Schatten, Energie mindestens %.2f, Stürze %d, verblasst %d, noch %d s Tag" % [time, dark, least, crashes[0], fades[0],
		Shade.until_night(r.up, _main.daylight.sun_lon)])
	_ok(time < 420.0 and fades[0] == 0, "Die Stadt ist am ersten Tag ohne Karte und Können zu erreichen")
	w.save_path = ""
	print("Fehler gesamt: %d" % _fails)
	quit(mini(_fails, 1))


func _ride(_m: Node, _d: float) -> void:
	var r: Runner = _main.runner
	var to: Vector3 = _main.cities.towers[0]
	r.aim = (to - r.up * to.dot(r.up)).normalized()
	r.move_input = Vector2(0, 1)
	if r.gear < Runner.BIKE and not r.down() and (r.gear == Runner.RUN or r.shift_ready >= 0.0):
		r.shift_up()
	elif r.gear == Runner.FLIGHT:
		r.shift_down()
