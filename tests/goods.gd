extends SceneTree
## Sammeln, Lager, Werkstatt, Werkzeug und Rechte.
## godot --headless --path . -s tests/goods.gd

var _fails := 0
var _main: Node


func _ok(good: bool, what: String) -> void:
	_fails += int(not good)
	print("ok      " if good else "FEHLER  ", what)


func _initialize() -> void:
	_main = load("res://scenes/main.tscn").instantiate()
	_main.bot = func(_m: Node, _d: float) -> void: pass
	root.add_child(_main)
	_main.set_process(false)
	_run.call_deferred()


func _run() -> void:
	var w: World = _main.world
	var pack: Pack = _main.pack
	var finds: Finds = _main.finds
	var r: Runner = _main.runner
	w.save_path = "user://goods_test.cfg"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(w.save_path))
	w.load_own()
	_main._new_world(1)
	# Was liegt wo?
	var seen := {}
	var dirs: Array[Vector3] = []
	for i in 60:
		var a := i * 2.39996
		var y := 1.0 - (i + 0.5) / 30.0
		dirs.append(Vector3(cos(a) * sqrt(1.0 - y * y), y, sin(a) * sqrt(1.0 - y * y)))
	for x in _main.country.ruins:
		dirs.append(x.dir)
	for d in dirs:
		var c := Planet._cell_of(d, Finds.DEPTH)
		for s: Finds.Spot in finds._fill(Planet._key(3, c.x, Finds.DEPTH, c.y, c.z), c):
			seen[s.good] = seen.get(s.good, 0) + 1
	print("Fundstellen in %d Feldern: %s" % [dirs.size(), seen])
	_ok(seen.size() == Goods.RAW.size(), "alle sechs Rohstoffe kommen vor")
	# Einsammeln
	var at: Finds.Spot
	for d in dirs:
		r.place(d, d.cross(Vector3(0.3, 0.8, 0.5)))
		for i in 60:
			finds.update(0.25)
		if finds.spots():
			at = finds.spots()[0]
			break
	_ok(at != null, "in der Nähe erscheint eine Fundstelle")
	r.place(at.dir, d_any(at.dir))
	finds.update(0.3)
	_ok(finds.here != null, "daneben kann man sie einsammeln")
	finds.take(finds.here)
	_ok(pack.count() > 0, "in der Tasche: %s" % pack.bag)
	# Lager und Werkstatt
	pack.bag = {}
	for g: StringName in Goods.RAW:
		pack.bag[g] = 40
	var ui: CourierUi = _main.hud.deliveries
	ui.store.store_all()
	_ok(pack.count() == 0 and w.stock(Goods.WOOD) == 40, "alles eingelagert")
	_ok(w.craft_block(&"battery") != "" and w.craft_block(&"glass") == "", "Rezepte hängen an hellen Städten")
	w.act(&"craft", [&"glass"], "x")
	_ok(w.stock(Goods.SAND) == 32 and w.jobs().size() == 1 and w.craft_block(&"flare") != "", "ein Auftrag läuft, die Werkbank ist belegt")
	w.save()
	w.load_own()
	_ok(w.jobs().size() == 1 and w.stock(Goods.SAND) == 32, "Lager und Auftrag überstehen einen Neustart")
	w.clock += 95.0
	w.update(0.6)
	_ok(w.stock(Goods.GLASS) == 5 and w.jobs().is_empty(), "Glas ist fertig")
	w.act(&"craft", [&"bench"], "x")
	w.clock += 125.0
	w.update(0.6)
	_ok(w.slots() == 2 and w.craft_block(&"bench") == "Already built", "zweite Werkbank steht")
	w.act(&"craft", [&"bags"], "x")
	w.clock += 95.0
	w.update(0.6)
	w.act(&"take", [&"bags", 1], "x")
	_ok(pack.gear.has(&"bags") and pack.room() == 40 and w.stock(&"bags") == 0, "größere Taschen angelegt")
	# Werkzeug
	r.place(_main.country.towns[8].dir, d_any(_main.country.towns[8].dir))
	_main.daylight.start_at(r.up, 1.0)
	_main.daylight.sun_lon -= 0.15
	var s: Shade = _main.shade
	_ok(s.light(r.up, r.alt, _main.daylight.sun_lon) == 0.0, "Nacht")
	pack.add(&"flare", 1)
	pack.add(&"kicker", 1)
	_main.use_tool(&"flare")
	_ok(s.light(r.up, r.alt, _main.daylight.sun_lon) == 1.0 and not pack.has(&"flare"), "Fackel gibt Licht")
	w.clock += 46.0
	w.update(0.6)
	_ok(s.light(r.up, r.alt, _main.daylight.sun_lon) == 0.0, "nach 45 Sekunden ist sie aus")
	r.launch(Runner.BOARD, 30.0)
	_main.use_tool(&"kicker")
	var up := false
	for i in 240:
		r.speed = 30.0
		r.advance(1.0 / 60.0)
		_main.camps.update(1.0 / 60.0)
		up = up or r.airborne and r.climb > 6.0
	_ok(up, "Klapprampe hebt ab")
	# Verblassen
	pack.bag = {Goods.WOOD: 7}
	_main.fade._vanish()
	_ok(pack.count() == 0 and _main.fade.drop.bag == {Goods.WOOD: 7}, "beim Verblassen bleibt die Tasche liegen")
	# Unsinn von Gästen
	var before := w.data.duplicate()
	for bad: Array in [[{"wood": -5}], [{"wood": 9999}], [{"x": 1}], [5], [], [{&"battery": 1}]]:
		w.decide(&"store", bad, "x", 5)
	for bad: Array in [[&"wood", -1], [&"quatsch", 1], [&"wood"], [3, 3]]:
		w.decide(&"take", bad, "x", 5)
	w.decide(&"craft", ["quatsch"], "x", 5)
	w.decide(&"put", [&"flare", Vector3.INF, Vector3.UP], "x", 5)
	w.decide(&"put", [&"bombe", Vector3.UP, Vector3.UP], "x", 5)
	_ok(w.data == before, "Unsinn ändert nichts")
	pack.bag = {Goods.ORE: 3}
	w.enter({"store/wood": 3}, 1, 50.0)
	_ok(pack.count() == 0 and w.craft_block(&"glass") == "Only for friends of the host", "zu Besuch: leere Tasche, keine Rechte")
	w.go_home()
	_ok(pack.has(Goods.ORE) == 3 and w.trusted, "zu Hause ist die eigene Tasche wieder da")
	print("%d Fehler" % _fails)
	quit(mini(_fails, 1))


func d_any(d: Vector3) -> Vector3:
	return d.cross(Vector3(0.3, 0.8, 0.5)).normalized()
