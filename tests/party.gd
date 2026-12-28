extends SceneTree
## Schattenfangen, Duo-Strecke und Lichtspur über eine echte Verbindung. Zweimal zugleich starten:
## godot --headless --fixed-fps 60 --max-fps 60 --path . -s tests/party.gd -- host   (und: -- gast)

var _main: Node
var _host := true
var _wait := 0.0
var _t := -1.0
var _step := 0
var _steps: Array[Array] = []   ## [Zeitpunkt, Handlung]
var _fails := 0
var _its := {}                  ## wer schon Schatten war
var _winner := ""
var _together := 0
var _swaps := 0
var _light := 0.0               ## Sekunden im Licht oder mit Spiegel auf der Strecke
var _dark := 0.0
var _led := false


func _initialize() -> void:
	_host = "host" in OS.get_cmdline_user_args()
	_main = load("res://scenes/main.tscn").instantiate()
	_main.bot = _drive
	root.add_child(_main)
	_main.ghosts.folder = ""
	_main.tag.over.connect(func(who: String) -> void: _winner = who)
	_main.tag.caught.connect(func() -> void: _its[_main.tag.it] = true)
	_main.duo.together.connect(func(_f: bool) -> void: _together += 1)
	_main.duo.swapped.connect(func(_m: bool) -> void: _swaps += 1)
	_main.fade.faded.connect(func(_a: bool, _b: bool) -> void: print("verblasst"))
	_main.net.notice.connect(func(text: String) -> void: print("%s hört: %s" % ["Host" if _host else "Gast", text]))
	_open.call_deferred()


func _open() -> void:
	_main.net.my_key = "host-key" if _host else "gast-key"
	_main.runner.place(_main.cities.start, Vector3.RIGHT)
	if _host:
		_main.trial.earn_seal("stonebridge")
		_main._count_seals()
		_ok(_main.trial_block(_main.duo.course) != "", "allein ist die Duo-Strecke zu")
		_main.hud.menu.host_local()
	else:
		_main.hud.menu._join_address("127.0.0.1")
	var tag: Tag = _main.tag
	_at(1.0, func() -> void:
		if _host:
			tag.begin())
	_at(3.0, func() -> void: _ok(tag.on() and (tag.it == 1 or not _host or tag.it == _other()), "Schattenfangen läuft"))
	_at(12.0, func() -> void:
		_ok(_its.size() == 2, "beide waren schon der Schatten")
		_ok(_main.world.data.keys().any(func(k: String) -> bool: return k.begins_with("tag/t/")), "Zeiten werden gezählt")
		if _host:
			_main.world.put("tag/ends", _main.world.clock))
	_at(14.0, func() -> void:
		_ok(_winner != "" and not tag.on(), "Spiel ist aus, gewonnen hat " + _winner)
		_ok(not _main.world.data.keys().any(func(k: String) -> bool: return k.begins_with("tag/") and k != "tag/it"), "nichts bleibt in der Welt zurück")
		_ok(_main.trial_block(_main.duo.course) == "", "zu zweit ist die Duo-Strecke offen")
		_main.start_trial(_main.duo.course))
	_at(110.0, _finish)


func _other() -> int:
	return _main.net.remotes.keys()[0]


func _at(when: float, what: Callable) -> void:
	_steps.append([when, what])


func _drive(_m: Node, delta: float) -> void:
	var r: Runner = _main.runner
	var c: Course = _main.duo.course
	if _t < 14.0 or _main.trial.course != c or _main.net.remotes.is_empty():
		return
	var at := c.locate(r.up)
	var o: RemotePlayer = _main.net.remotes[_other()]
	if at == null or not o.known:
		return
	var goal := c.dir_at(minf(at.s + clampf(r.speed * 0.55, 14.0, 60.0), c.length), -3.0 if _host else 3.0)
	r.aim = (goal - r.up * goal.dot(r.up)).normalized()
	# Wer vorn ist, nimmt Gas weg, bis der andere da ist.
	var there := c.locate(o.dir)
	var ahead := at.s - there.s if there else 0.0
	r.move_input = Vector2(0, 0.0 if ahead > 18.0 or r.speed > 95.0 else 1.0)
	var duo: Duo = _main.duo
	if duo.active() and _main.trial.state == Trial.RUNNING:
		_led = _led or o.leads
		if duo.mine or duo.lit:
			_light += delta
		else:
			_dark += delta
		if duo.mine and r.skill.energy < 0.45 and o.energy() > r.skill.energy + 0.05:
			duo.swap()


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
	if _together and _t < 105.0:
		_t = 105.0
	while _step < _steps.size() and _t >= _steps[_step][0]:
		_step += 1
		_steps[_step - 1][1].call()
	return false


func _ok(good: bool, text: String) -> void:
	_fails += int(not good)
	print("%s  %s: %s" % ["ok    " if good else "FEHLER", "Host" if _host else "Gast", text])


func _finish() -> void:
	_ok(_together == 1, "gemeinsam im Ziel, Zeit %.1f s" % _main.trial.time)
	_ok(Boards.MIRROR in _main.journal.skins, "Spiegel-Board ist da")
	_ok(_swaps > 0 and _light > _dark * 4.0, "Spiegel %d mal gewechselt, %.0f s im Licht, %.0f s ohne" % [_swaps, _light, _dark])
	_ok(_led != _host, "Lichtspur zieht nur, wer ein Siegel hat")
	print("%s fertig, Fehler: %d" % ["Host" if _host else "Gast", _fails])
	quit(mini(_fails, 1))
