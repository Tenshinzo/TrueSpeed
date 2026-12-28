extends SceneTree
## Ein Bot lernt im Bunker: Er macht jede Übung und muss am Ende draußen stehen.
## godot --headless --path . -s tests/bunker.gd [-- Bilderordner]

const DT := 1.0 / 60.0

var _main: Node
var _fails := 0
var _shots := ""


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0: _shots = a[0]
	_main = load("res://scenes/main.tscn").instantiate()
	_main.bot = func(_m: Node, _d: float) -> void: pass
	root.add_child(_main)
	_main.set_process(false)
	_run.call_deferred()


func _ok(good: bool, what: String) -> void:
	print("ok      " if good else "FEHLER  ", what)
	if not good:
		_fails += 1


func _run() -> void:
	var b: Bunker = _main.bunker
	var r: Runner = _main.runner
	var c := b.course
	var over := []
	b.finished.connect(func(skipped: bool, _f: bool) -> void: over.append(skipped))
	_main._learn()
	_ok(b.on and b.card.visible and b.step == 0, "Der Bunker beginnt mit einem Fenster")
	_ok(not b.open_for_friends() or _main.bot.is_valid(), "Mitspielen ist bis dahin gesperrt")
	_ok(_main.ride_block(_main.courses.list[0]) != "", "Kein Sprung auf andere Strecken")

	# Ohne Übung bleibt die Tür zu.
	b.card.close()
	for k in 1800:
		r.aim = _toward(c, r, 0.0)
		r.move_input = Vector2(0, 1)
		_tick()
	var at := c.locate(r.up)
	_ok(b.step == 0 and at.s < c.gates[0], "Ohne Umsehen bleibt die erste Tür zu (s %.0f, Tür %.0f)" % [at.s, c.gates[0]])
	_main.cam.looked += 1.0

	var last := 0
	var clock := 0.0
	var since := 0.0
	while over.is_empty() and clock < 900.0:
		if b.card.visible:
			b.card._go_on()
			continue
		clock += DT
		since += DT
		if b.step != last:
			print("  Halle %d nach %.1f s, Energie %.2f" % [last + 1, since, r.skill.energy])
			last = b.step
			since = 0.0
		if since > 70.0:
			at = c.locate(r.up)
			print("  hängt in Halle %d bei s %.0f u %.1f, %.0f km/h, Gang %d, Fortschritt %.2f" % [b.step + 1, at.s if at else -1.0, at.u if at else 0.0, r.speed * 3.6, r.gear, b.progress()])
			b.retry()
			since = 0.0
			_fails += 1
		_play(b, c, r)
		_tick()
	_ok(over == [false], "Durch den Bunker in %.0f s" % clock)
	_ok(not b.on and not _main.hud.guide.hushed and _main.hud.guide.knows(Bunker.KNOWN), "Danach ist alles wieder frei")
	at = c.locate(r.up)
	_ok(at == null or at.s > c.finish or _main._light > 0.5, "Der Runner steht draußen")

	# Noch einmal und dann überspringen
	_main._learn()
	_ok(b.on, "Der Bunker lässt sich wiederholen")
	b.card.skipped.emit()
	_ok(not b.on and over == [false, true], "und überspringen")
	print("Bunker fertig, Fehler: %d" % _fails)
	quit(mini(_fails, 1))


func _tick() -> void:
	_main._process(DT)


func _toward(c: Course, r: Runner, u: float) -> Vector3:
	var at := c.locate(r.up)
	if at == null:
		return r.aim
	var goal := c.dir_at(minf(at.s + clampf(r.speed * 0.5, 10.0, 60.0), c.length), u)
	return (goal - r.up * goal.dot(r.up)).normalized()


func _play(b: Bunker, c: Course, r: Runner) -> void:
	var at := c.locate(r.up)
	if at == null:
		return
	var w := c.wall[clampi(int((at.s + r.speed * 0.35) / Course.STEP), 0, c.wall.size() - 1)]
	var u := 0.0
	if w and not r.wall_side:
		u = w * (at.half + 1.0)
	r.aim = _toward(c, r, u)
	var gas := 1.0
	r.drift_held = false
	r.dive_held = false
	if b.step >= 1 and r.gear < Runner.BOARD:
		r.shift_up()
	match b.step:
		2: gas = 1.0 if r.speed < 40.0 else 0.0
		3: gas = 1.0 if r.speed < 25.0 and not b._event.has("fast") or b.ready_to_go else -1.0
		4:
			var bend := absf(wrapf(c.yaw_at(minf(at.s + 60.0, c.length)) - c.yaw_at(at.s), -PI, PI))
			r.drift_held = bend > 0.15 and r.skill.charge < 0.98
			gas = 1.0 if r.speed < 45.0 else 0.0
		6:
			var slope := (c.alt_at(at.s + 12.0) - c.alt_at(at.s)) / 12.0
			r.dive_held = slope < -0.04
		9:
			if r.shift_ready >= 0.0:
				r.shift_up()
	r.move_input = Vector2(w * 0.5 if w and r.airborne else 0.0, gas)
