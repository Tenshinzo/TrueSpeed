extends SceneTree
## Nacht, große Schatten und Verblassen.
## godot --headless --path . -s tests/shade.gd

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


## Dunkler Anteil eines Tages, durch Abzählen
func _dark(y: float) -> float:
	var up := Vector3(sqrt(1.0 - y * y), y, 0.0)
	var n := 0
	for k in 720:
		n += int(Shade.height_of_sun(up, k * TAU / 720.0) < 0.0)
	return n / 720.0


func _drain(night: bool, gear: int) -> float:
	var s: Skill = _main.runner.skill
	s.reset(1.0)
	s.light = 0.0
	s.night = night
	_main.runner.gear = gear
	_main.runner.speed = 10.0
	var t := 0.0
	while s.energy > 0.0 and t < 100.0:
		s.update(_main.runner, DT)
		t += DT
	return t


func _run() -> void:
	var r: Runner = _main.runner
	var d: Daylight = _main.daylight
	var f: Fade = _main.fade
	var c: Courier = _main.courier
	_ok(_dark(0.97) == 0.0, "Nordpol immer hell")
	_ok(absf(_dark(0.0) - 1.0 / 3.0) < 0.01, "Äquator ein Drittel dunkel")
	_ok(_dark(0.6) < 0.2 and _dark(-0.5) > 0.45 and _dark(-0.97) > 0.99, "Nacht wächst nach Süden: %.2f, %.2f" % [_dark(0.6), _dark(-0.5)])
	var up := Vector3(0.8, 0.1, 0.59).normalized()
	d.start_at(up, 0.5)
	_ok(absf(Shade.hour(up, d.sun_lon)) < 0.01, "Mitte des Tages")
	d.start_at(up, 0.9)
	var left := Shade.until_night(up, d.sun_lon)
	d.sun_lon -= TAU / Daylight.DAY * (left + 2.0)
	_ok(Shade.height_of_sun(up, d.sun_lon) < 0.0 and left > 60.0, "Vorhersage der Nacht stimmt (%d s)" % left)
	var back := Shade.until_day(up, d.sun_lon)
	d.sun_lon -= TAU / Daylight.DAY * (back + 2.0)
	_ok(Shade.height_of_sun(up, d.sun_lon) > 0.0, "Vorhersage des Morgens stimmt (%d s)" % back)
	var jump := 0.0
	var old := Shade.sun_at(up, 0.0)
	for k in 1441:
		var now := Shade.sun_at(up, k * TAU / 1440.0)
		jump = maxf(jump, now.angle_to(old))
		old = now
	_ok(jump < 0.03, "Sonne wandert ohne Sprung (%.3f)" % jump)

	_ok(absf(_drain(false, Runner.BOARD) - 30.0) < 1.0, "Schatten: 30 Sekunden")
	_ok(absf(_drain(true, Runner.BOARD) - 15.0) < 1.0, "Nacht am Boden: 15 Sekunden")
	_ok(absf(_drain(true, Runner.FLIGHT) - 10.0) < 1.0, "Nacht im Flug: 10 Sekunden")

	# Verblassen mit Ladung
	r.gear = Runner.BOARD
	c.parcels.clear()
	c.offers(0)
	c.accept(0, 0)
	_main.restart()
	f.update(2.0)
	var money := c.money
	var bright := r.up
	r.place((r.up + r.fwd * 0.12).normalized(), r.fwd)
	_fade_out()
	_ok(f.state == Fade.AWAKE and c.parcels.is_empty() and f.drop.parcels.size() == 1 and c.money == money, "Ladung bleibt liegen, Geld nicht")
	_ok(_main.shade.light(r.up, r.alt, d.sun_lon) > 0.9 and r.up.distance_to(bright) * Planet.RADIUS < 60000.0, "aufgewacht im Licht")
	var spot: Vector3 = f.drop.dir
	r.place(spot, r.fwd)
	r.skill.reset(0.5)
	r.skill.light = 1.0
	f.update(DT)
	_ok(c.parcels.size() == 1 and f.drop.is_empty(), "Ladung zurückgeholt")
	r.place((r.up + r.fwd * 0.12).normalized(), r.fwd)
	_fade_out()
	r.place((r.up + r.fwd * 0.12).normalized(), r.fwd)
	_fade_out()
	_ok(f.drop.is_empty() and c.parcels.is_empty(), "zweites Verblassen: Ladung ist weg")
	# In letzter Sekunde gerettet
	r.skill.energy = 0.0
	r.skill.light = 0.0
	f.update(DT)
	f.update(2.5)
	r.skill.light = 1.0
	f.update(DT)
	_ok(f.state == Fade.AWAKE and r.skill.energy > 0.05, "Licht rettet in letzter Sekunde")
	# Die gezeichnete Karte und die Regel sollen übereinstimmen.
	_compare(Vector3(0.35, 0.42, 0.84).normalized())
	print("Fehler gesamt: %d" % _fails)
	quit(mini(_fails, 1))


func _fade_out() -> void:
	var f: Fade = _main.fade
	_main.runner.skill.energy = 0.0
	_main.runner.skill.light = 0.0
	for k in 180:
		f.update(DT)
		if f.state == Fade.AWAKE and k > 10:
			break


func _compare(near: Vector3) -> void:
	var p: Planet = _main.planet
	var s: Shade = _main.shade
	# bergigste Stelle in der Nähe suchen
	var best := near
	var most := 0.0
	for k in 400:
		var a := k * 2.4
		var d := (near + Vector3(sin(a), cos(a * 1.3), cos(a)) * 0.4 * sqrt(k / 400.0)).normalized()
		var h := p.natural(d * Planet.RADIUS)
		if h > most:
			most = h
			best = d
	var lon := atan2(-best.z, best.x) - PI * (1.0 - Shade.night_share(best.y)) * 0.75
	var t := Time.get_ticks_usec()
	s.update_now(best, lon)
	t = Time.get_ticks_usec() - t
	var img: Image = s._made.image
	var same := 0
	var dark := 0
	var n := 0
	for y in range(20, 108, 6):
		for x in range(20, 108, 6):
			var cell := Shade.REACH * 2.0 / Shade.CELLS
			var d: Vector3 = (best + (s._made.u * ((x + 0.5) * cell - Shade.REACH) + s._made.v * ((y + 0.5) * cell - Shade.REACH)) / Planet.RADIUS).normalized()
			var rule := s.open_sky(d, maxf(p.natural(d * Planet.RADIUS), 0.0) + 1.0, lon) < 0.5
			var drawn := img.get_pixel(x, y).r > 0.5
			same += int(rule == drawn)
			dark += int(rule)
			n += 1
	var t2 := Time.get_ticks_usec()
	for k in 200:
		s.open_sky(best, most, lon)
	t2 = Time.get_ticks_usec() - t2
	print("Karte %.0f ms, eine Abfrage %.2f ms, Gipfel %.0f m bei %s, im Schatten %d von %d" % [t / 1000.0, t2 / 200000.0, most, best, dark, n])
	_ok(same > n * 0.88 and dark > 5, "Bild und Regel stimmen überein (%d %%)" % (100.0 * same / n))
