class_name Courier
extends Node
## Lieferungen: Aufträge in den Städten, Zustand der Pakete unterwegs, Lohn und Spielstand.

signal giver_near                          ## zum ersten Mal in der Nähe eines Auftraggebers
signal accepted(order: Dictionary)
signal parcel_hurt(order: Dictionary, why: String)
signal delivered(order: Dictionary, pay: int)
signal opened_inventory
signal jumped                              ## mit Fracht gesprungen
signal changed                             ## Pakete, Geld oder Ziel sind anders

const SAVE := "user://courier.cfg"
const SLOTS := 3
const OFFERS := 3
const REACH := 16.0                        ## So nah am Auftraggeber kann man reden ...
const CALM := 9.0                          ## ... und höchstens so schnell, in m/s
const NEAR := 220.0
const JUMP := 1000.0                       ## Weiter kommt man in einem Bild nur durch Springen

## Schäden in Prozent
const SOFT_LANDING := 13.0                 ## m/s, die auch ein Teller aushält
const LANDING_HURT := 0.9                  ## pro m/s darüber
const SPILL_BRAKE := 5.0                   ## pro Sekunde
const SPILL_DRIFT := 3.5
const WATER_HURT := 2.5
const SWIM_HURT := 15.0
const BOOM_HURT := 15.0
const SUN_HURT := 0.4                      ## Lichtscheues in der Sonne, pro Sekunde

var planet: Planet
var country: Country
var runner: Runner
var pack: Pack
var cities: Cities
var money := 0
var done := 0                              ## abgelieferte Pakete
var parcels: Array[Dictionary] = []
var target := 0                            ## Paket, dessen Ziel auf der Karte steht
var here := -1                             ## Stadt, mit deren Auftraggeber man gerade reden kann
var lost := {}                             ## Ladung, die nach dem Verblassen liegen blieb: {parcels, dir}
var save_path := SAVE                      ## Tests schreiben woanders hin

var _offers := {}
var _rng := RandomNumberGenerator.new()
var _last := Vector3.ZERO
var _climb := 0.0
var _was_near := false
var _pending := {}                         ## Paket -> {sum, why, wait}: Schäden gesammelt melden
var _swam := false


func setup(p: Planet, c: Country, r: Runner) -> void:
	planet = p
	country = c
	runner = r
	_rng.randomize()
	runner.landed.connect(_on_landed)
	runner.boomed.connect(func() -> void: _hurt_all(Orders.ASLEEP, BOOM_HURT, "The boom woke it up"))
	if runner.has_signal(&"crashed"):
		runner.connect(&"crashed", _on_crashed)
	_load()
	_refresh()


func giver_dir(town: int) -> Vector3:
	return country.givers[town]


## Brennt hier ein Leuchtturm?
func lit(town: int) -> bool:
	for i in Cities.ALL.size():
		if Cities.ALL[i].town == town:
			return cities.lit(i)
	return false


func town_name(town: int) -> String:
	return country.towns[town].name


func distance_to(town: int) -> float:
	return runner.up.angle_to(giver_dir(town)) * Planet.RADIUS


## Geld ausgeben. false = zu wenig
func spend(cost: int) -> bool:
	if money < cost:
		return false
	money -= cost
	_store()
	return true


func earn(n: int) -> void:
	money += n
	_store()


## Pakete, die in diese Stadt gehören
func due(town: int) -> Array[Dictionary]:
	return parcels.filter(func(o: Dictionary) -> bool: return o.to == town)


## Bauteil für einen Highway aufladen
func haul(road: String, title: String, from: int, to: int, big: bool) -> bool:
	if parcels.size() >= SLOTS or parcels.any(func(o: Dictionary) -> bool: return o.has("haul")):
		return false
	var o := Orders.girder(road, title, from, to, _between(from, to), big)
	o.id = _rng.randi()
	_take(o)
	return true


## Paket von einem Mitspieler übernehmen
func take_over(o: Dictionary) -> void:
	_take(o)


func _take(o: Dictionary) -> void:
	parcels.append(o)
	target = parcels.size() - 1
	_refresh()
	_store()


## Der Partner ist zu weit weg: Aus dem großen Träger wird ein kleines Bauteil.
func split_girder() -> void:
	for o in parcels:
		if o.get("pair", false):
			o.pair = false
			o.name = "Building Part"
			o.kg = 90
	_refresh()
	_store()


func offers(town: int) -> Array:
	if not _offers.has(town):
		_offers[town] = []
	while _offers[town].size() < OFFERS:
		_offers[town].append(_new_offer(town, _offers[town]))
	return _offers[town]


func accept(town: int, i: int) -> bool:
	if parcels.size() >= SLOTS:
		return false
	var o: Dictionary = _offers[town][i]
	_offers[town][i] = {}
	parcels.append(o)
	_offers[town][i] = _new_offer(town, _offers[town])
	target = parcels.size() - 1
	_refresh()
	_store()
	accepted.emit(o)
	return true


## Alle Pakete für diese Stadt abgeben. Liefert je Paket {order, pay}
func deliver(town: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if due(town).is_empty():
		return out
	var goal: Dictionary = parcels[target] if target < parcels.size() else {}
	for o in due(town):
		var pay := Orders.payout(o)
		money += pay
		done += 1
		parcels.erase(o)
		_pending.erase(o.get("id", 0))
		if o.get("count", 0) > 0 and Goods.known(o.get("good", &"")):
			pack.add(o.good, o.count, true)
		out.append({order = o, pay = pay})
	target = maxi(0, parcels.find(goal))
	_refresh()
	_store()
	for r in out:
		delivered.emit(r.order, r.pay)
	return out


## Auftrag zurückgeben: kein Lohn, sonst keine Folgen
func drop(i: int) -> void:
	parcels.remove_at(i)
	if target > i or target >= parcels.size():
		target = maxi(0, target - 1)
	_refresh()
	_store()


## Gibt alle Pakete heraus und trägt danach nichts mehr
func take_all() -> Array[Dictionary]:
	var out := parcels.duplicate()
	parcels.clear()
	target = 0
	_refresh()
	_store.call_deferred()
	return out


func give_back(list: Array) -> void:
	for o: Dictionary in list:
		parcels.append(o)
	_refresh()
	_store.call_deferred()


func aim_at(i: int) -> void:
	target = i
	changed.emit()


func update(delta: float) -> void:
	# Mit Fracht gesprungen: Der Weg zählt nicht mehr ganz.
	if _last != Vector3.ZERO and _last.angle_to(runner.up) * Planet.RADIUS > JUMP:
		for o in parcels:
			o.jumped = true
		if parcels:
			jumped.emit()
	_last = runner.up
	for o in parcels:
		o.time += delta
	if runner.on_water and not runner.airborne and runner.gear != Runner.FLIGHT and not runner.swimming:
		_hurt_all(Orders.DRY, WATER_HURT * delta, "Splashing water")
	if runner.swimming and not _swam:
		_hurt_all(Orders.DRY, SWIM_HURT, "Fell into the water")
	_swam = runner.swimming
	if runner.hard_brake and runner.speed > 20.0 and not runner.airborne:
		_hurt_all(Orders.SPILLS, SPILL_BRAKE * delta, "Braked too hard")
	elif runner.drifting() and absf(runner.slip) > 0.25:
		_hurt_all(Orders.SPILLS, SPILL_DRIFT * delta, "Spilled while drifting")
	# In den Orten und im Tunnel zählt das Licht nicht, sonst wäre schon das Aufladen ein Schaden.
	if runner.skill.light > 0.6 and not runner.on_rail and not _was_near and not Shade.dawn:
		_hurt_all(Orders.SHY, SUN_HURT * delta, "Too much sunlight")
	_climb = runner.climb
	_tell(delta)
	_look_around()


func _look_around() -> void:
	here = -1
	var near := false
	for i in country.givers.size():
		var d := distance_to(i)
		if d < NEAR:
			near = runner.height_above() < 60.0
			if d < REACH and runner.speed < CALM and runner.height_above() < 4.0 and not runner.swimming:
				here = i
			break
	if near and not _was_near:
		giver_near.emit()
	_was_near = near


# --- Aufträge ----------------------------------------------------------------------

func _new_offer(town: int, others: Array) -> Dictionary:
	# Der erste Platz bleibt immer einfach, die anderen werden mit der Erfahrung kniffliger.
	var easy := not others.any(func(o: Dictionary) -> bool: return o.get("easy", false))
	var order := range(country.towns.size())
	order.erase(town)
	order.sort_custom(func(a: int, b: int) -> bool: return _between(town, a) < _between(town, b))
	var reach := 3 if easy else (6 if done < 5 else order.size())
	var o := {}
	for attempt in 12:
		var to: int = order[_rng.randi() % mini(reach, order.size())]
		o = Orders.make(_rng, town, to, _between(town, to), 0 if easy else _rng.randi_range(0, 1 if done < 3 else 2), easy)
		if not others.any(func(x: Dictionary) -> bool: return x.get("name", "") == o.name):
			break
	o.easy = easy
	o.good = Goods.of_town(planet, giver_dir(o.to), o.to)
	o.count = clampi(2 + roundi(o.meters / 14000.0), 2, 8)
	o.id = _rng.randi()
	return o


func _between(a: int, b: int) -> float:
	return giver_dir(a).angle_to(giver_dir(b)) * Planet.RADIUS


# --- Schäden -----------------------------------------------------------------------

func _on_landed(_air: float) -> void:
	var impact := _impact()
	if impact > SOFT_LANDING:
		_hurt_all(Orders.FRAGILE, minf((impact - SOFT_LANDING) * LANDING_HURT, 25.0), "Hard landing")


## Wie schnell der Boden beim Aufsetzen entgegenkam, in m/s
func _impact() -> float:
	var known: Variant = runner.get(&"landing_impact")
	if known != null:
		return known
	var step := 3.0
	var rise := (planet.floor_alt(runner.position + runner.fwd * step) - planet.floor_alt(runner.position)) / step * runner.speed
	return rise - _climb


func _on_crashed(impact: float) -> void:
	for o in parcels:
		_hurt(o, clampf(6.0 + impact * 0.08, 6.0, 20.0) * (1.8 if Orders.FRAGILE in o.traits else 1.0), "Crash")


func _hurt_all(t: StringName, amount: float, why: String) -> void:
	for o in parcels:
		if t in o.traits:
			_hurt(o, amount, why)


func _hurt(o: Dictionary, amount: float, why: String) -> void:
	var lost := Orders.hurt(o, amount)
	if lost <= 0.0:
		return
	var p: Dictionary = _pending.get_or_add(o.id, {order = o, sum = 0.0, why = why, wait = 0.0})
	p.sum += lost
	p.why = why


## Meldet Schäden gesammelt, damit langes Bremsen nicht in jedem Bild einen Text zeigt.
func _tell(delta: float) -> void:
	for id: int in _pending.keys():
		var p: Dictionary = _pending[id]
		p.wait -= delta
		if p.sum >= 1.0 and p.wait <= 0.0:
			parcel_hurt.emit(p.order, p.why)
			p.sum = 0.0
			p.wait = 3.0


# --- Fahrzeug und Spielstand -------------------------------------------------------------

func _refresh() -> void:
	var kg := 0.0
	runner.no_flight = false
	for o in parcels:
		kg += o.kg
		runner.no_flight = runner.no_flight or Orders.grounded(o.traits)
	runner.burden = clampf((kg - 20.0) / Orders.FULL_LOAD, 0.0, 1.0)
	runner.model.show_cargo(parcels.map(func(o: Dictionary) -> Color: return o.color))
	changed.emit()


func _notification(what: int) -> void:
	if what in [NOTIFICATION_EXIT_TREE, NOTIFICATION_WM_CLOSE_REQUEST] and runner:
		_store()


func _store() -> void:
	var f := ConfigFile.new()
	f.set_value("kurier", "geld", money)
	f.set_value("kurier", "geliefert", done)
	f.set_value("kurier", "pakete", parcels)
	f.set_value("kurier", "ziel", target)
	f.set_value("kurier", "verloren", lost)
	f.save(save_path)


func _load() -> void:
	var f := ConfigFile.new()
	if f.load(save_path) != OK:
		return
	money = f.get_value("kurier", "geld", 0)
	done = f.get_value("kurier", "geliefert", 0)
	# Städte können nach einem Update woanders liegen, dann verfällt der Auftrag.
	for o: Dictionary in f.get_value("kurier", "pakete", []):
		if o.has_all(["name", "id", "to", "traits", "state", "pay"]) and o.to < country.towns.size() and o.from < country.towns.size() \
				and absf(_between(o.from, o.to) - o.meters) < 500.0 and parcels.size() < SLOTS:
			Orders.rename(o)
			parcels.append(o)
	lost = f.get_value("kurier", "verloren", {})
	target = clampi(f.get_value("kurier", "ziel", 0), 0, maxi(0, parcels.size() - 1))
