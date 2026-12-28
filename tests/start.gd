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
	# Einführung: steht im Weg, hält die Welt an, lässt sich überspringen
	var known: Dictionary = _main.hud.guide._known.duplicate()
	_main.hud.guide.save_path = ""
	_main.hud.guide._known.clear()
	_main.hud.open_menu(true)
	_ok(_main.hud.menu._first.visible and not _main.hud.menu._lobby.visible, "Ohne Einführung kein Mitspielen")
	_main.hud.open_menu(false)
	_main._learn()
	var there := r.position
	_main._read_input(0.0)
	r.speed = 5.0
	for i in 30:
		await process_frame
	_ok(_main.bunker.on and _main.bunker.card.visible and r.position == there and _main.hud.busy(), "Das Fenster hält die Welt an")
	for i in 2:
		await create_timer(0.5).timeout
		var press := InputEventAction.new()
		press.action = "jump"
		press.pressed = true
		Input.parse_input_event(press)
		await process_frame
	_ok(not _main.bunker.card.visible, "Leertaste blättert weiter und schließt")
	for i in 30:
		await process_frame
	_ok(r.position != there or r.speed != 5.0, "danach geht es los")
	_main.hud.menu.lesson_picked.emit(false)
	_ok(not _main.bunker.on and _main.cities.haven_name(r.up) == "base", "Überspringen führt an die Basis")
	_main.hud.open_menu(true)
	_ok(not _main.hud.menu._first.visible and _main.hud.menu._lobby.visible, "und gibt das Mitspielen frei")
	_main.hud.open_menu(false)
	_main.hud.guide._known = known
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
	# Wie jeder Mensch: Bäumen und Felsen direkt voraus ausweichen
	var right := r.aim.cross(r.up)
	var near := INF
	for o in r.obstacles:
		var d := Vector3(o.x, o.y, o.z) - r.position
		var ahead := d.dot(r.aim)
		var aside := d.dot(right)
		if ahead > 0.0 and ahead < minf(near, r.speed * 1.2) and absf(aside) < Runner._wide(o.w) + 4.0:
			near = ahead
			r.aim = (r.aim * ahead - right * (signf(aside) if aside else 1.0) * (Runner._wide(o.w) + 6.0 - absf(aside))).normalized()
	r.move_input = Vector2(0, 1)
	if r.gear < Runner.BIKE and not r.down() and (r.gear == Runner.RUN or r.shift_ready >= 0.0):
		r.shift_up()
	elif r.gear == Runner.FLIGHT:
		r.shift_down()
