extends SceneTree
## Übungsplätze, neue Bewegungen, Belohnungen für Gold und lichtscheue Fracht.
## godot --headless --fixed-fps 60 --path . -s tests/extras.gd

const DT := 1.0 / 60.0

var _main: Node
var _fails := 0


func _initialize() -> void:
	_main = load("res://scenes/main.tscn").instantiate()
	_main.bot = func(_m: Node, _d: float) -> void: pass
	root.add_child(_main)
	_main.set_process(false)
	_run.call_deferred()


func _ok(good: bool, text: String) -> void:
	print("  ok  " if good else "FEHLER  ", text)
	_fails += int(not good)


func _run() -> void:
	_moves()
	_drills()
	_rewards()
	_shy()
	_main.courier.save_path = "user://courier_test.cfg"
	print("Extras fertig, Fehler: %d" % _fails)
	quit(mini(_fails, 1))


func _start(s: Drills.Spot) -> void:
	var r: Runner = _main.runner
	_main.drills.spot = s
	_main.drills.again()
	_main._settle()
	r.skill.reset(1.0)
	r.skill.light = 1.0


func _step() -> void:
	var r: Runner = _main.runner
	r.advance(DT)
	if r.position.length() > 2000.0:
		_main.planet.recenter(r.position)
	_main.drills.update(DT)


## Höchster Punkt über dem Start und Flugzeit eines Sprungs
func _leap(double: bool, stamp: bool, trial := false) -> Array[float]:
	var r: Runner = _main.runner
	_start(_main.drills.spots.filter(func(s: Drills.Spot) -> bool: return s.kind == Drills.TRICK)[0])
	r.on_trial = trial
	r.launch(Runner.BOARD, 50.0)
	r.move_input = Vector2(0, 1)
	for i in 30:
		_step()
	r.press_jump()
	var from := r.alt
	var most := 0.0
	var air := 0.0
	for i in 600:
		_step()
		most = maxf(most, r.alt - from)
		air += DT
		if double and i == 24:
			r.press_jump()
		if stamp and i == 40:
			r.press_slam()
		if i > 5 and not r.airborne:
			break
	r.on_trial = false
	return [most, air, r.speed]


func _moves() -> void:
	var r: Runner = _main.runner
	var plain := _leap(true, true)
	r.double_jump = true
	r.slam = true
	var twice := _leap(true, false)
	var hit := [0]
	r.slammed.connect(func(_d: float) -> void: hit[0] += 1)
	var down := _leap(true, true)
	var fair := _leap(true, true, true)
	print("  Sprung %s, doppelt %s, Stampfer %s, Zeitlauf %s" % [plain, twice, down, fair])
	_ok(twice[0] > plain[0] * 1.4, "Doppelsprung geht höher")
	_ok(down[1] < twice[1] - 0.4 and hit[0] == 1 and r.crash_state == Runner.NONE, "Stampfer bringt schnell und heil nach unten")
	_ok(absf(fair[0] - plain[0]) < 1.0 and absf(fair[1] - plain[1]) < 0.2, "Im Zeitlauf gelten beide nicht")


func _drills() -> void:
	var d: Drills = _main.drills
	var r: Runner = _main.runner
	print("  %d Übungsplätze" % d.spots.size())
	_ok(d.spots.size() >= 15, "Fast jeder Ort hat einen Übungsplatz")
	for kind: StringName in Drills.KINDS:
		if OS.get_cmdline_user_args() and String(kind) not in OS.get_cmdline_user_args():
			continue
		var all := d.spots.filter(func(s: Drills.Spot) -> bool: return s.kind == kind)
		var most := 0.0
		for s: Drills.Spot in all:
			_start(s)
			var began := false
			for i in 3000:
				var t := d.time
				r.move_input = Vector2(0, 1)
				r.drift_held = false
				r.dive_held = false
				match kind:
					Drills.DRIFT:
						r.drift_held = began and (r.speed > 66.0 or r.drifting() and r.speed > Drills.DRIFT_SPEED + 1.0)
						r.move_input.x = 1.0 if r.drift_held else 0.0
						if r.drift_held:
							r.aim = r.fwd.rotated(r.up, -0.6)
					Drills.SURF:
						r.dive_held = r.climb < 0.0 and began
					Drills.JUMP:
						if began and not r.airborne and t > 2.0:
							r.press_jump()
					_:
						if began and not r.airborne and fmod(t, 2.0) < 0.1:
							r.press_jump()
						r.drift_held = r.airborne and r.air_time > 0.15 and (r.trick == 0 and r.climb > 0.0)
				_step()
				began = began or d.on
				if began and not d.on:
					break
			_ok(began and not d.on, "%s: beginnt und endet" % s.id) if not began or d.on else null
			most = maxf(most, d.value)
			print("    %s %s: %.0f, Medaille %s" % [_main.country.towns[s.town].name, kind, d.value, Trial.MEDALS[d.medal]])
		_ok(Drills.medal_for(kind, most) >= Trial.BRONZE, "%s: ein einfacher Bot schafft mindestens Bronze (%.0f)" % [kind, most])
	var s := d.spots[0]
	d._file.set_value("best", s.id, 0.0)
	_ok(d.prize(s, Trial.GOLD) == [10, 0] and d.prize(s, Trial.MASTER) == [10, Drills.COINS], "Alle Medaillen auf einmal zahlen zusammen")
	d._file.set_value("best", s.id, Drills.KINDS[s.kind].limits[2])
	_ok(d.prize(s, Trial.GOLD) == [0, 0], "Dieselbe Medaille zahlt nur einmal")


func _rewards() -> void:
	var t: Trial = _main.trial
	var j: Journal = _main.journal
	for c: Course in _main.cities.anchors(1):
		t._file.set_value(c.id, "best", c.par * 1.05)
	_main._check_gold()
	_ok(Boards.CITY + 1 not in j.skins, "Silber gibt kein Stück")
	for c: Course in _main.cities.anchors(1):
		t._file.set_value(c.id, "best", c.par * 0.99)
	_main._check_gold()
	_ok(Boards.CITY + 1 in j.skins and Boards.CITY not in j.skins, "Gold auf beiden Strecken gibt genau das Stück dieser Stadt")
	t.earn_seal("stonebridge")
	_main._count_seals()
	_ok(_main.runner.double_jump and not _main.runner.slam and _main.net.my_look.seals == 1, "Ein Siegel: Doppelsprung, sonst nichts")
	t.earn_seal("lindenwell")
	_main._count_seals()
	_ok(_main.runner.slam, "Zwei Siegel: Stampfer")
	_ok(_main.trial_block(_main.duo.course) != "", "Duo-Strecke bleibt allein zu")


func _shy() -> void:
	var c: Courier = _main.courier
	var r: Runner = _main.runner
	var o := {}
	var rng := RandomNumberGenerator.new()
	for i in 300:
		o = Orders.make(rng, 0, 1, 20000.0, 0)
		if Orders.SHY in o.traits:
			break
	o.id = 5
	_ok(Orders.SHY in o.traits, "Lichtscheue Pakete kommen vor")
	c.parcels.assign([o])
	c._was_near = false
	r.place((_main.country.towns[0].dir + Vector3(0.02, 0, 0)).normalized(), Vector3.UP)
	c._last = r.up
	r.skill.light = 0.0
	for i in 600:
		c.update(DT)
	_ok(o.state == 100.0, "Im Dunkeln bleibt es heil")
	r.skill.light = 1.0
	for i in 600:
		c.update(DT)
	_ok(absf(o.state - (100.0 - Courier.SUN_HURT * 10.0)) < 0.2, "Zehn Sekunden Sonne kosten %.1f" % (100.0 - o.state))
	c.parcels.clear()
