extends SceneTree
## Erste Stadt: Anker, Leuchtturm, Siegel, Speichern, Licht. Mit Ordner macht er Bilder (braucht einen Bildschirm).
## godot --headless --path . -s tests/city.gd

const DT := 1.0 / 30.0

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
	var c: Cities = _main.cities
	var t: Trial = _main.trial
	var s: Shade = _main.shade
	var p: Planet = _main.planet
	w.save_path = "user://world_test.cfg"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(w.save_path))
	w.load_own()
	_ok(w.fresh, "ohne Datei beginnt eine neue Welt")
	_main._new_world(1)
	var r: Runner = _main.runner
	_ok(s.light(r.up, r.alt, 2.0) == 1.0 and c.haven_name(r.up) == "base", "Start an der hellen Basis, %.0f m vom Pol" % (r.up.distance_to(Vector3.UP) * Planet.RADIUS))
	_ok(p.normal_at(c.start, 6.0).dot(c.start) > 0.9, "Startplatz ist eben genug (%.2f)" % p.normal_at(c.start, 6.0).dot(c.start))
	var town: Vector3 = _main.country.towns[Cities.ALL[0].town].dir
	print("Leuchtturm %.0f m neben %s, Höhe %.0f, Licht bis %.0f m, %.1f km ab Basis" % [c.towers[0].distance_to(town) * Planet.RADIUS, c.title(0),
		p.height(c.towers[0] * Planet.RADIUS), c.reach[0], c.towers[0].angle_to(c.base) * Planet.RADIUS / 1000.0])
	_ok(Shade.until_night(town, _main.daylight.sun_lon) > 1000.0, "am Anfang ist Morgen in der Stadt")
	# Um Mitternacht in der Stadt
	_main.daylight.start_at(town, 1.0)
	_main.daylight.sun_lon -= 0.12
	_ok(s.light(town, 40.0, _main.daylight.sun_lon) == 0.0, "Nacht in der dunklen Stadt")
	var run := c.anchors(0)
	_ok(_main.ride_block(run[0]) != "", "keine Abkürzung zu Strecken, die man noch nie gefahren ist: %s" % _main.ride_block(run[0]))
	_finish(run[0])
	_ok(c.anchor_lit(run[0]) and not c.lit(0) and not t.has_seal("stonebridge"), "erster Anker brennt, Leuchtturm noch nicht")
	_finish(run[1])
	_ok(c.lit(0) and t.has_seal("stonebridge"), "Leuchtturm brennt, Siegel verdient")
	_ok(s.light(town, 40.0, _main.daylight.sun_lon) == 1.0, "nachts hell in der gesicherten Stadt")
	var ends := true
	for k in run:
		for d in k.trace:
			ends = ends and s.haven(d)
	_ok(ends, "beide Strecken liegen im Licht")
	r.place(town, r.fwd)
	_ok(c.haven_name(_main.fade.wake_place()) != "", "nachts wacht man an einem hellen Ort auf")
	# Speichern und neu laden
	w.where = "stonebridge"
	w.save()
	var sun: float = _main.daylight.sun_lon
	w.data = {}
	_main.daylight.sun_lon = 0.0
	w.load_own()
	_ok(c.lit(0) and w.where == "stonebridge" and absf(_main.daylight.sun_lon - sun) < 0.001, "Stand und Uhrzeit überstehen einen Neustart")
	_ok(c.arrival("stonebridge").distance_to(town) * Planet.RADIUS < 400.0, "Weiter geht es in der hellen Stadt")
	# Besuch
	var bad := {"anchor/stonebridge_1": "Gast", 7: "x", "lang": "y".repeat(999), "objekt": Node}
	w.enter(bad, 2)
	_ok(w.data == {"anchor/stonebridge_1": "Gast"} and Daylight.day == 1200.0, "fremder Stand wird geprüft übernommen")
	w.receive("anchor/stonebridge_2", "Gast")
	w.save()
	w.go_home()
	_ok(w.data.get("anchor/stonebridge_1") != "Gast" and c.lit(0) and Daylight.day == 1800.0, "zurück in der eigenen Welt ist alles wie vorher")
	var before := w.data.size()
	w.decide(&"anchor", ["windford_1"], "x")
	w.decide(&"anchor", [5], "x")
	w.decide(&"anchor", [], "x")
	w.decide(&"unsinn", ["a"], "x")
	_ok(w.data.size() == before, "unsinnige Wünsche ändern nichts")
	_main._new_world(0)
	_ok(not c.lit(0) and t.has_seal("stonebridge") and Daylight.day == 2700.0, "neue Welt ist dunkel, das Siegel bleibt")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(w.save_path))
	w.save_path = ""
	print("Fehler gesamt: %d" % _fails)
	quit(mini(_fails, 1))


func _finish(c: Course) -> void:
	var t: Trial = _main.trial
	_main.start_trial(c)
	t._begin(0.0)
	t._end(60.0)
