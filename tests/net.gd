extends SceneTree
## Zwei Spiele in getrennten Prozessen fahren zusammen eine Strecke. Zweimal starten:
## godot --headless --fixed-fps 60 --max-fps 60 --path . -s tests/net.gd -- host
## godot --headless --fixed-fps 60 --max-fps 60 --path . -s tests/net.gd -- gast

var _main: Node
var _host := true
var _t := 0.0
var _met := 0.0                 ## Sekunden, in denen der andere zu sehen war
var _closest := INF
var _top := 0.0                 ## höchstes Tempo, das vom anderen ankam
var _under := 0                 ## Bilder, in denen er im Boden steckte. Drei von Tausenden sieht niemand.
var _started := false
var _done := false
var _said := false
var _since := 0.0               ## Sekunden seit dem Start


func _initialize() -> void:
	_host = "host" in OS.get_cmdline_user_args()
	_main = load("res://scenes/main.tscn").instantiate()
	_main.bot = _drive
	root.add_child(_main)
	_main.net.said.connect(func(_who: String, _text: String, _c: Color) -> void: _said = true)
	_main.trial.save_path = ""
	_main.trial.finished.connect(func(_z: float, _m: int, _r: bool) -> void: _done = true)
	_main.net.notice.connect(func(text: String) -> void: print("%s hört: %s" % ["Host" if _host else "Gast", text]))
	_open.call_deferred()


func _open() -> void:
	if _host:
		# Diesen Anker bringt der Gast nicht mit, er muss ihn beim Betreten bekommen.
		_main.world.decide(&"anchor", ["stonebridge_2"], "Host")
		_main.hud.menu.host_local()
	else:
		_main.hud.menu._join_address("127.0.0.1")


func _drive(_m: Node, _delta: float) -> void:
	var r: Runner = _main.runner
	var t: Trial = _main.trial
	if not _started or not t.course:
		return
	var c := t.course
	var at := c.locate(r.up)
	if at == null:
		return
	var goal := c.dir_at(minf(at.s + clampf(r.speed * 0.55, 14.0, 60.0), c.length))
	r.aim = (goal - r.up * goal.dot(r.up)).normalized()
	r.move_input = Vector2(0, 1 if t.state != Trial.DONE else -1)


func _process(delta: float) -> bool:
	_t += delta
	var net: Net = _main.net
	if not _started and net.remotes.size() > 0 and _t > 3.0:
		_started = true
		# Hell genug, sonst holt sie unterwegs der Schatten.
		_main.daylight.start_at(_main.cities.anchors(0)[0].dir_at(0.0), 0.4)
		_main.start_trial(_main.cities.anchors(0)[0])
		net.say("ready")
	for p: RemotePlayer in net.remotes.values():
		if not p.visible or not _started:
			continue
		_met += delta
		_top = maxf(_top, p.speed())
		var away := p.distance_to(_main.runner.position)
		_closest = minf(_closest, away)
		if away < 400.0 and _main.planet.altitude(p.place()) < _main.planet.floor_alt(p.place()) - 0.1:
			_under += 1
	_since += delta * float(_started)
	if _since < (70.0 if _host else 62.0) and _t < 95.0:
		return false
	var ok: bool = _done and _met > 40.0 and _closest < 100.0 and _top > 80.0 and _under <= 3 and _said and _main.cities.lit(0) and _main.world.data.keys().filter(func(k: String) -> bool: return not k.begins_with("way/")).size() == 3 and _main.world.guest != _host
	print("%s: %s | Ziel %s, sichtbar %.0f s, nächster Abstand %.0f m, Tempo des anderen %.0f km/h, im Boden %d, Chat %s, Welt %s" % [
		"Host" if _host else "Gast", "ok" if ok else "FEHLER", _done, _met, _closest, _top * 3.6, _under, _said, _main.world.data])
	quit(0 if ok else 1)
	return true
