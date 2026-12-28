extends SceneTree
## Alles, was nur zu zweit geht, über eine echte Verbindung: Lager und Rechte, Spenden, Bauteil,
## Highway-Bau, Geister, Geschichten, Aussehen, Staffel, Träger, Energie, Zugleich, Rettung.
## Zweimal starten, der Host zuerst:
## godot --headless --fixed-fps 60 --max-fps 60 --path . -s tests/pair.gd -- host
## godot --headless --fixed-fps 60 --max-fps 60 --path . -s tests/pair.gd -- gast

const PACE := 26.0              ## schnell genug für die Staffel, zu langsam für einen Sturz

var _main: Node
var _host := true
var _wait := 0.0                ## Sekunden bis zur Verbindung
var _t := -1.0                  ## Sekunden seit der Verbindung
var _step := 0
var _steps: Array[Array] = []   ## [Zeitpunkt, Handlung]
var _fails := 0
var _start := Vector3.ZERO      ## hier draußen, im Dunkeln
var _way := Vector3.ZERO
var _drained := false
var _got := {}                  ## was team, net und fade gemeldet haben
var _ghost := {}
var _energy := 0.0


func _initialize() -> void:
	_host = "host" in OS.get_cmdline_user_args()
	_main = load("res://scenes/main.tscn").instantiate()
	_main.bot = _drive
	root.add_child(_main)
	_main.trial.save_path = ""
	_main.ghosts.folder = ""
	_main.team.gained.connect(func(kind: StringName) -> void: _note(kind))
	_main.team.rescued.connect(func() -> void: _note(&"rescued"))
	_main.fade.began.connect(func() -> void: _note(&"began"))
	_main.fade.faded.connect(func(_a: bool, _b: bool) -> void: _note(&"faded"))
	# Der Gast geht nach der Uhr des Hosts, damit ein langsamer Rechner nichts verschiebt.
	_main.net.given.connect(func(_f: int, kind: StringName, value: float) -> void:
		if kind == &"clock" and _t >= 0.0:
			_t = value)
	_main.net.told_tale.connect(func(_f: int, id: String) -> void: _note(StringName(id)))
	_main.net.ghost.connect(func(_w: String, course: String, time: float, tape: PackedByteArray) -> void:
		_ghost = {course = course, time = time, size = tape.size()})
	_main.net.notice.connect(func(text: String) -> void: print("%s hört: %s" % ["Host" if _host else "Gast", text]))
	_open.call_deferred()


func _note(what: StringName) -> void:
	_got[what] = int(_got.get(what, 0)) + 1


func _open() -> void:
	var w: World = _main.world
	_main.net.my_key = "host-key" if _host else "gast-key"
	_main.runner.place(_main.cities.start, Vector3.RIGHT)
	if _host:
		# Testfahrer finden sonst alle Highways fertig vor.
		for l: Dictionary in Roads.LINKS:
			w.put("way/" + str(l.id), "")
		for c: Dictionary in Cities.ALL:
			w.put("city/" + str(c.id), "Host")
		w.put("store/stone", 50)
		_main.hud.menu.host_local()
		_plan_host()
	else:
		_main.hud.menu._join_address("127.0.0.1")
		_plan_guest()


func _other() -> int:
	return _main.net.remotes.keys()[0]


func _road() -> String:
	return Roads.LINKS[0].id


func _plan_host() -> void:
	var w: World = _main.world
	_at(3.0, func() -> void:
		_ok(w.stock(Goods.STONE) == 50, "Gast ohne Rechte bekommt nichts aus dem Lager")
		_main.net.set_trust(_other(), true))
	_at(6.0, func() -> void:
		_ok(w.stock(Goods.STONE) == 45, "Freund hat 5 Steine geholt")
		_ok(w.road_given(0, Goods.STONE) == 3 and str(_main.net.players[_other()].name) in str(w.data.get("road/%s/by" % _road(), "")), "Spende des Gastes steht mit Namen da")
		_ok(int(w.data.get("road/%s/cut" % _road(), 0)) > 0, "Bauteil des Gastes senkt die Kosten")
		for g: StringName in w.road_cost(0):
			w.act(&"donate", [_road(), {g: 20000}], "Host")
		_ok(w.road_state(0) == 2, "Alles bezahlt, der Bau läuft")
		w.clock += Roads.BUILD_TIME)
	_at(8.0, func() -> void:
		_ok(w.road_state(0) == 3 and _main.roads.highways.size() == 1, "Highway steht")
		var tape := PackedByteArray()
		tape.resize(RemotePlayer.BYTES * 600)
		for i in tape.size():
			tape[i] = hash(i) & 255
		_main.net.send_ghost(0, "windford_1", 41.5, tape)
		_main.net.share_tale("town/1/0")
		_main.net.dress({hat = 1, face = 1, skin = 1}))
	_at(10.0, _go_out)
	_at(19.0, func() -> void:
		var rng := RandomNumberGenerator.new()
		var o := Orders.make(rng, 4, 5, 9000.0, 0, true)
		o.id = 1
		_main.courier.take_over(o))
	_at(20.0, func() -> void:
		_ok(_main.team.relay == _other(), "Staffel: Mitspieler ist nah und schnell genug")
		_main.team.pass_parcel())
	_at(21.5, func() -> void:
		_ok(_main.courier.parcels.is_empty(), "Staffel: Paket ist weg")
		_main.courier.haul(_road(), Roads.LINKS[0].title, 4, 7, true)
		_main.team.lift(_main.team.helper()))
	_at(23.5, func() -> void:
		_ok(_main.team.bearer == _other() and _main.team._girder.visible, "Träger hängt zwischen beiden")
		_main.courier.drop(0))
	_at(25.0, func() -> void:
		_ok(_main.team.bearer == -1, "Träger abgelegt")
		_ok(_got.has(&"chain"), "Lichtkette im Dunkeln")
		_got.erase(&"sync")
		_main.runner.skill.scored.emit(&"landing", 1, 0.1))
	_at(26.5, func() -> void:
		_ok(_got.has(&"sync"), "Zugleich eine Technik")
		_main.runner.skill.energy = 0.4
		_energy = 0.4)
	_at(28.0, func() -> void:
		_ok(_main.runner.skill.energy > _energy + 0.1, "Energie vom Gast ist da"))
	_at(35.0, func() -> void: _ok(_got.has(&"rescue"), "verblassenden Gast mit H zurückgeholt"))
	_at(36.0, _finish)


func _plan_guest() -> void:
	var w: World = _main.world
	_at(1.5, func() -> void:
		_ok(w.guest and _main.cities.lit(4) and w.stock(Goods.STONE) == 50, "Stand der Welt ist da")
		w.act(&"take", [Goods.STONE, 5], _main.net.my_name))
	_at(4.0, func() -> void:
		_ok(w.trusted, "Rechte vom Host")
		_ok(_main.pack.has(Goods.STONE) == 0, "ohne Rechte nichts bekommen")
		w.act(&"take", [Goods.STONE, 5], _main.net.my_name))
	_at(4.8, func() -> void:
		_ok(_main.pack.has(Goods.STONE) == 5, "mit Rechten 5 Steine bekommen")
		_main.pack.use(Goods.STONE, 3)
		w.act(&"donate", [_road(), {Goods.STONE: 3}], _main.net.my_name)
		w.act(&"haul", [_road(), false], _main.net.my_name)
		w.act(&"dawn", [], _main.net.my_name))
	_at(9.5, func() -> void:
		_ok(not w.has("dawn"), "Morgen lässt sich nicht aus der Ferne auslösen")
		_ok(w.road_state(0) == 3 and _main.roads.highways.size() == 1, "Highway steht auch beim Gast")
		_ok(_ghost.get("size", 0) == RemotePlayer.BYTES * 600 and is_equal_approx(_ghost.get("time", 0.0), 41.5), "Geist ist ganz angekommen")
		_ok(_got.has(&"town/1/0"), "Geschichte mitgehört")
		_ok(int(_main.net.players[_other()].look.hat) == 1, "neuer Hut ist zu sehen"))
	_at(10.0, _go_out)
	_at(21.5, func() -> void:
		var list: Array = _main.courier.parcels
		_ok(list.size() == 1 and int(list[0].get("relay", 0)) == 1, "Staffel: Paket ist da, mit Aufschlag")
		if list:
			_main.courier.drop(0))
	_at(22.8, func() -> void: _ok(_main.team.bearer == _other(), "Gast trägt mit"))
	_at(25.1, func() -> void:
		_ok(_main.team.bearer == -1, "Träger auch beim Gast abgelegt")
		_got.erase(&"sync")
		_main.runner.skill.scored.emit(&"landing", 1, 0.1))
	_at(26.5, func() -> void:
		_ok(_got.has(&"sync"), "Zugleich eine Technik"))
	_at(27.0, func() -> void:
		_main.runner.skill.energy = 0.9
		_ok(_main.team.partner == _other(), "Host ist in Reichweite")
		_main.team.help())
	_at(28.5, func() -> void: _drained = true)
	_at(36.0, func() -> void:
		_ok(_got.has(&"began"), "ohne Energie im Dunkeln beginnt das Verblassen")
		_ok(_got.has(&"rescued") and not _got.has(&"faded"), "Host hat gerettet")
		_finish())


func _at(when: float, what: Callable) -> void:
	_steps.append([when, what])


## Beide nebeneinander hinaus ins Dunkle, in dieselbe Richtung
func _go_out() -> void:
	var tower: Vector3 = _main.cities.towers[0]
	_way = (tower * tower.y - Vector3.UP).normalized()
	# So weit weg, dass kein Licht einer Stadt oder der Basis hinreicht
	_start = tower
	while _main.cities.havens().any(func(h: Vector4) -> bool: return Vector3(h.x, h.y, h.z).distance_to(_start) * Planet.RADIUS < h.w + 3000.0):
		_start = _start.rotated(tower.cross(_way).normalized(), 0.02)
	_way = (_way - _start * _way.dot(_start)).normalized()
	_main.daylight.sun_lon = atan2(-_start.z, _start.x) + PI
	var r: Runner = _main.runner
	var side := _start.cross(_way).normalized() * ((0.0 if _host else 5.0) / Planet.RADIUS)
	r.place((_start + side).normalized(), _way)
	r.launch(Runner.BOARD, PACE)


func _drive(_m: Node, _delta: float) -> void:
	var r: Runner = _main.runner
	if _t < 10.0:
		return
	r.aim = (_way - r.up * _way.dot(r.up)).normalized()
	r.move_input = Vector2(0, 1)
	if _drained and not _got.has(&"rescued"):
		r.skill.energy = 0.0
	elif not _drained and _t < 26.0:
		r.skill.energy = maxf(r.skill.energy, 0.5)
	r.speed = PACE
	if _host and _t > 28.5 and _main.team.saving and not _got.has(&"rescue"):
		r.skill.energy = 0.9
		_main.team.help()
	# Der Gast hält den Anschluss.
	if not _host and _main.net.remotes:
		var o: RemotePlayer = _main.net.remotes[_other()]
		if o.known:
			# Dicht beieinander schützt die Lichtkette. Zum Verblassen bleibt der Gast zurück, aber in Reichweite.
			var ahead := (o.place() - r.position).dot(r.fwd) - (32.0 if _drained else 0.0)
			var goal := o.place() + r.fwd * 40.0 + r.fwd.cross(r.up) * 5.0 - r.position
			r.aim = (goal - r.up * goal.dot(r.up)).normalized()
			r.move_input.y = 1.0 if ahead > -1.0 else 0.0
			r.speed = clampf(o.speed() + ahead * 0.5, 5.0, PACE + 15.0)


func _process(delta: float) -> bool:
	if _t < 0.0:
		_wait += delta
		if _wait > 50.0:
			print("FEHLER: keine Verbindung")
			quit(1)
			return true
		var net: Net = _main.net
		if net.remotes.size() > 0 and net.remotes.values()[0].known:
			_t = 0.0
		return false
	_t += delta
	if _host and Engine.get_process_frames() % 15 == 0:
		_main.net.give(_other(), &"clock", _t)
	while _step < _steps.size() and _t >= _steps[_step][0]:
		_step += 1
		_steps[_step - 1][1].call()
	return false


func _ok(good: bool, text: String) -> void:
	_fails += int(not good)
	print("%s  %s: %s" % ["ok    " if good else "FEHLER", "Host" if _host else "Gast", text])


func _finish() -> void:
	print("%s fertig, Fehler: %d %s" % ["Host" if _host else "Gast", _fails, _got])
	quit(mini(_fails, 1))
