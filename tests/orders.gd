extends SceneTree
## Prüft die Lieferungen: annehmen, Schäden, abgeben, Lohn, Speichern.
## godot --headless --path . -s tests/orders.gd
## Mit Zielordner macht er zusätzlich Bilder (braucht einen Bildschirm): ... -- ordner

var _main: Node
var _shots := ""
var _bad := 0
var _step := 0
var _wait := 0


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0: _shots = a[0]
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://courier_test.cfg"))
	_main = load("res://scenes/main.tscn").instantiate()
	_main.bot = func(_m: Node, _d: float) -> void: pass
	root.add_child(_main)


func _check(ok: bool, what: String) -> void:
	print(("ok      " if ok else "FEHLER  ") + what)
	_bad += int(not ok)


func _stand_at(town: int, meters := 6.0) -> void:
	var c: Courier = _main.courier
	var d := c.giver_dir(town)
	var side: Vector3 = (c.country.towns[town].dir - d).normalized()
	side = (side - d * side.dot(d)).normalized()
	var at := (d + side * (meters / Planet.RADIUS)).normalized()
	_main.runner.place(at, (d - at).normalized())
	_main.cam.snap(_main.runner)
	_main.planet.load_all(_main.runner.position)
	_main.places.fill(_main.runner.up)


func _order(traits: Array[StringName], to: int, kg := 10) -> Dictionary:
	return {name = "Test", color = Color.RED, dank = "Danke", kg = kg, traits = traits, from = 0, to = to, meters = _main.courier._between(0, to),
		pay = 100, limit = 100.0 if Orders.EXPRESS in traits else 0.0, time = 0.0, state = 100.0, jumped = false, id = randi()}


func _shot(title: String) -> void:
	if _shots:
		root.get_texture().get_image().save_jpg("%s/%s.jpg" % [_shots, title], 0.9)


func _process(_delta: float) -> bool:
	if _wait > 0:
		_wait -= 1
		return false
	_step += 1
	_wait = 40
	var c: Courier = _main.courier
	var r: Runner = _main.runner
	var ui: CourierUi = _main.hud.deliveries
	match _step:
		1:
			_check(c.country.givers.size() == c.country.towns.size(), "jede Stadt hat einen Auftraggeber")
			_rules()
			_stand_at(0)
		2:
			_check(c.here == 0, "am Stand ansprechbar")
			_shot("stand")
			ui.interact()
		3:
			_check(ui.panel_open and c.offers(0).size() == 3, "Brett offen mit drei Aufträgen")
			_shot("brett")
			c.accept(0, 0)
			ui.close()
			c.parcels.append(_order([Orders.FRAGILE, Orders.SPILLS], 1))
			c.parcels.append(_order([Orders.HEAVY, Orders.EXPRESS], 1, 150))
			c._refresh()
			_check(r.no_flight and r.burden > 0.4, "Schweres verbietet Flug und macht träge")
			r.gear = Runner.BIKE
			r.speed = 330.0
			r.shift_cooldown = 0.0
			r.shift_up()
			_check(r.gear == Runner.BIKE, "Hochschalten in den Flug gesperrt")
			_wait = 2
		4:
			var o := c.parcels[1]
			# Mit 330 m/s mitten in der Stadt endet die Fahrt sonst vorher an einer Hauswand.
			r.crash_state = Runner.NONE
			r.speed = 330.0
			for q in c.parcels:
				q.state = 100.0
			r.braking = true
			c.update(1.0)
			_check(o.state == 100.0, "Sanftes Bremsen verschüttet nichts")
			r.hard_brake = true
			c.update(1.0)
			r.braking = false
			r.hard_brake = false
			_check(o.state < 96.0 and c.parcels[2].state == 100.0, "Bremsen verschüttet nur, was schwappt")
			c._on_crashed(200.0)
			_check(o.state < 70.0 and c.parcels[2].state < 100.0, "Sturz trifft alles, Zerbrechliches stärker")
			for i in 20:
				c._on_crashed(300.0)
			_check(o.state == Orders.LOWEST, "nie unter 50 %")
			c._refresh()
			_shot("unterwegs")
			ui.toggle_inventory()
		5:
			_shot("inventar")
			ui.close()
			c._store()
			var other := Courier.new()
			other.save_path = c.save_path
			other.country = c.country
			other._load()
			_check(other.parcels.size() == 3 and other.parcels[1].state == 50.0, "Spielstand wird gelesen")
			other.free()
			r.place(r.up, r.fwd)
			_stand_at(1)
		6:
			_check(c.parcels[1].jumped, "Springen mit Fracht wird bemerkt")
			c.parcels[1].jumped = false
			c.parcels[2].jumped = false
			c.parcels[2].state = 100.0
			c.parcels[2].time = 200.0
			var first: bool = c.parcels[0].to == 1
			var before := c.money
			ui.interact()
			_check(c.parcels.size() == (0 if first else 1), "Pakete für die Stadt sind weg")
			_check(c.money - before >= 110, "Lohn: 50 % Zustand plus 60 % verspätet")
		7:
			_shot("ankunft")
			ui.close()
			for i in range(c.parcels.size() - 1, -1, -1):
				c.drop(i)
			_check(not r.no_flight and r.burden == 0.0 and _main.hud.goal == Vector3.ZERO, "ohne Fracht wieder frei")
			_main.hud.set_map(true)
			_main.hud._zoom = 1.6
		8:
			_shot("karte")
			_main.hud.set_map(false)
			c.parcels.append(_order([Orders.FRAGILE], 0))
			c._refresh()
			_stand_at(0, 1800.0)
			_main.cam.snap(r)
		9:
			_shot("lichtsaeule")
			print("Fehler gesamt: %d" % _bad)
			quit(int(_bad > 0))
	return false


func _rules() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	var seen := {}
	var broken := 0
	for i in 5000:
		var o := Orders.make(rng, 0, 1, 20000.0, 2)
		seen[o.name + str(o.traits)] = true
		broken += int(o.traits.size() > 3 or Orders.HEAVY in o.traits and Orders.GROUND in o.traits or o.pay <= 0)
	_check(broken == 0, "5000 Aufträge ohne widersprüchliche Eigenschaften, %d verschiedene" % seen.size())
