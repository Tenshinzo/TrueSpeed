class_name Drills
extends Node
## Übungsplätze in der Landschaft: Wer mit dem Board durch den Ring fährt, hat eine halbe Minute für genau eine
## Technik. Jede neue Medaille bringt Material. Die Meisterwerte stehen erst da, wenn man Gold hat.

signal begun(spot: Spot)
signal finished(spot: Spot, value: float, medal: int, better: bool)

const SAVE := "user://drills.cfg"
const TIME := 30.0
const RING := 9.0
const DRIFT_SPEED := 55.6
const LEAVE := 3500.0
const JUMP := &"jump"
const DRIFT := &"drift"
const SURF := &"surf"
const TRICK := &"trick"
const CHAIN := &"chain"

## limits = Bronze, Silber, Gold, Meister
const KINDS := {
	JUMP: {title = "Long Jump", hint = "One jump, as far as you can", unit = "%d m", limits = [90.0, 150.0, 220.0, 300.0]},
	DRIFT: {title = "Drift Circle", hint = "Drift as much as you can. It counts above 200 km/h, so fire your boosts", unit = "%d degrees", limits = [400.0, 1000.0, 1800.0, 2700.0]},
	SURF: {title = "Slope Surf", hint = "Surf downhill and collect height", unit = "%d m down", limits = [35.0, 75.0, 115.0, 160.0]},
	TRICK: {title = "Trick Field", hint = "As many air tricks as you can", unit = "%d tricks", limits = [2.0, 5.0, 9.0, 13.0]},
	CHAIN: {title = "Chain Ride", hint = "Link techniques without a pause", unit = "%d in a chain", limits = [4.0, 7.0, 11.0, 16.0]},
}
const ORDER: Array[StringName] = [SURF, DRIFT, JUMP, TRICK, CHAIN]
const PRIZE: Array[int] = [0, 2, 3, 5, 0]        ## Ware je neuer Medaille
const COINS := 150                               ## für den Meisterwert

class Spot:
	var id := ""
	var town := 0
	var kind := &""
	var dir := Vector3.UP
	var fwd := Vector3.FORWARD
	var alt := 0.0

var planet: Planet
var country: Country
var courses: Courses
var runner: Runner
var trial: Trial
var spots: Array[Spot] = []
var spot: Spot                   ## laufende oder gerade beendete Übung
var on := false
var time := 0.0
var value := 0.0
var medal := 0
var better := false
var age := INF                   ## Sekunden seit dem Ergebnis
var near: Spot                   ## Ring, neben dem man gerade steht
var save_path := SAVE

var _file := ConfigFile.new()
var _armed := true
var _from := Vector3.ZERO
var _last_fwd := Vector3.FORWARD
var _was_air := false


func setup(places: Places) -> void:
	if save_path:
		_file.load(save_path)
	for i in country.towns.size():
		var s := _find(i, ORDER[i % ORDER.size()])
		if s == null:
			continue
		spots.append(s)
		country.claim(s.dir, RING + 3.0, 0.0)
		places.add_ring(s.dir, s.alt, RING, Hud.ONTO, s.fwd, "%s\n%d seconds" % [KINDS[s.kind].title, int(TIME)])
	runner.landed.connect(_on_landed)
	runner.skill.scored.connect(func(kind: StringName, chain: int, _gain: float) -> void:
		if on and spot.kind == TRICK and kind == Skill.TRICK:
			value += 1.0
		elif on and spot.kind == CHAIN:
			value = maxf(value, chain))


## Bester Platz bei einem Ort: Surfen und Weitsprung brauchen einen Hang, der Rest eine Wiese.
func _find(town: int, kind: StringName) -> Spot:
	var mid: Vector3 = country.towns[town].dir
	var frame := Country._frame(mid, 0.0)
	var out: Spot
	var best := INF
	for k in 48:
		var a := k * 2.39996
		var d := (mid + (frame.x * cos(a) + frame.z * sin(a)) * (lerpf(260.0, 1300.0, k / 47.0) / Planet.RADIUS)).normalized()
		var q := d * Planet.RADIUS
		var h := planet.height(q)
		if h < 6.0 or courses.covers(q, 40.0) or not country.sites_near(d, 30.0).is_empty() or not country.lanes_near(d, 14.0).is_empty():
			continue
		var down := frame.x
		var fall := -INF
		for n in 8:
			var f := frame.x.rotated(mid, TAU * n / 8.0)
			var far := h - maxf(planet.height((d + f * (320.0 / Planet.RADIUS)).normalized() * Planet.RADIUS), 0.0)
			var half := h - planet.height((d + f * (150.0 / Planet.RADIUS)).normalized() * Planet.RADIUS)
			if minf(far, half * 2.0) > fall:
				fall = minf(far, half * 2.0)
				down = f
		var cost := k * 0.4 + (absf(fall - 55.0) if kind in [SURF, JUMP] else absf(fall) * 0.8)
		if cost < best:
			best = cost
			out = Spot.new()
			out.dir = d
			out.alt = h
			out.fwd = (down - d * down.dot(d)).normalized()
	if out:
		out.id = "%d_%s" % [town, kind]
		out.town = town
		out.kind = kind
	return out


func best(s: Spot) -> float:
	return _file.get_value("best", s.id, 0.0)


static func medal_for(kind: StringName, v: float) -> int:
	var m := 0
	for limit: float in KINDS[kind].limits:
		if v >= limit:
			m += 1
	return m


static func text(kind: StringName, v: float) -> String:
	return KINDS[kind].unit % roundi(v)


## Nächstes Ziel. Der Meisterwert bleibt verborgen, bis Gold geschafft ist.
func aim(s: Spot, v: float) -> String:
	var m := maxi(medal_for(s.kind, v), mini(medal_for(s.kind, best(s)), Trial.GOLD))
	if m >= Trial.MASTER or m == Trial.GOLD and medal_for(s.kind, best(s)) < Trial.GOLD:
		return ""
	return "%s at %s" % [Trial.MEDALS[m + 1].capitalize(), text(s.kind, KINDS[s.kind].limits[m])]


func stop() -> void:
	on = false
	age = INF


## Noch einmal, sofort ab dem Ring
func again() -> void:
	runner.place((spot.dir - spot.fwd * (30.0 / Planet.RADIUS)).normalized(), spot.fwd)
	runner.launch(Runner.BOARD, 25.0)
	runner.skill.energy = maxf(runner.skill.energy, 0.35)
	on = false
	age = INF
	_armed = true


func update(delta: float) -> void:
	age += delta
	near = null
	if trial.active() or runner.on_rail:
		stop()
		return
	if not on:
		_look()
		return
	time += delta
	var turned := absf(_last_fwd.signed_angle_to(runner.fwd, runner.up))
	_last_fwd = runner.fwd
	match spot.kind:
		DRIFT:
			if runner.drifting() and turned < 0.5 and runner.speed > DRIFT_SPEED:
				value += rad_to_deg(turned)
		SURF:
			if runner.surfing() and runner.climb < 0.0:
				value -= runner.climb * delta
		JUMP:
			if runner.airborne and not _was_air:
				_from = runner.up
	_was_air = runner.airborne
	# Ein Sprung, der gerade läuft, darf noch landen.
	var far := runner.up.distance_to(spot.dir) * Planet.RADIUS
	if time > TIME and not (spot.kind == JUMP and runner.airborne and time < TIME + 8.0) or far > LEAVE or runner.gear == Runner.FLIGHT:
		_end()


func _on_landed(_air: float) -> void:
	# Mit dem Bike käme jeder weit genug, deshalb zählt nur das Board.
	if on and spot.kind == JUMP and runner.gear == Runner.BOARD:
		value = maxf(value, _from.distance_to(runner.up) * Planet.RADIUS)


func _look() -> void:
	var gap := INF
	for s in spots:
		var way := s.dir.distance_to(runner.up) * Planet.RADIUS
		if way < gap:
			gap = way
			near = s
	if gap > 60.0:
		near = null
		_armed = true
	elif gap < RING and _armed and runner.gear == Runner.BOARD and runner.height_above() < 3.0 and runner.speed > 5.0:
		_begin(near)


func _begin(s: Spot) -> void:
	spot = s
	on = true
	_armed = false
	time = 0.0
	value = 0.0
	medal = 0
	_last_fwd = runner.fwd
	_was_air = runner.airborne
	_from = runner.up
	runner.skill.chain = 0
	begun.emit(s)


func _end() -> void:
	on = false
	age = 0.0
	var old := best(spot)
	medal = medal_for(spot.kind, value)
	better = value > old
	finished.emit(spot, value, medal, better)
	if better:
		_file.set_value("best", spot.id, value)
		if save_path:
			_file.save(save_path)


## Lohn für jede Medaille, die man hier noch nicht hatte: [Anzahl Ware, Münzen]. Vor dem Speichern fragen.
func prize(s: Spot, m: int) -> Array[int]:
	var goods := 0
	var coins := 0
	for k in range(medal_for(s.kind, best(s)) + 1, m + 1):
		goods += PRIZE[k]
		coins += COINS if k == Trial.MASTER else 0
	return [goods, coins]
