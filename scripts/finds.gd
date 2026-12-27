class_name Finds
extends Node3D
## Fundstellen für Rohstoffe. Wo etwas liegt, folgt aus dem Gelände und ist bei allen gleich, aber jeder
## Spieler hat seinen eigenen Anteil. Nach einem Tag wächst die Stelle nach.

signal taken(good: StringName, count: int)
signal full

const DEPTH := 7                 ## Felder wie bei den Bäumen, rund 390 m
const SEEN := 380.0
const REACH := 6.0               ## so nah muss man stehen ...
const CALM := 6.0                ## ... und so langsam sein, in m/s
const PULL := 15.0               ## Reichweite des Magnetgreifers
const DUSK := 170.0              ## Splitter der Nacht: so viele Sekunden nach Sonnenuntergang

class Spot:
	var id := 0
	var good := &""
	var dir := Vector3.UP
	var alt := 0.0
	var count := 0
	var night := false
	var node: Node3D

var planet: Planet
var country: Country
var courses: Courses
var world: World
var pack: Pack
var runner: Runner
var here: Spot                   ## Fundstelle zum Einsammeln
var sun_lon := 0.0

var _cells := {}
var _gone := {}                  ## Fundstelle -> Weltzeit, ab der sie wieder da ist
var _wait := 0.0
var _turn := 0.0


func update(delta: float) -> void:
	_turn += delta
	_wait -= delta
	if _wait <= 0.0:
		_wait = 0.2
		_scan()
	here = null
	var best := REACH
	var slow := runner.speed < CALM and runner.height_above() < 3.0 and not runner.swimming and not runner.down()
	var pull := pack.gear.has(&"magnet") and runner.height_above() < 6.0 and runner.speed < 130.0 and not runner.on_trial and not runner.down()
	for cell: Array in _cells.values():
		for s: Spot in cell:
			if s.node == null:
				continue
			s.node.position = planet.from_dir(s.dir, s.alt)
			var way := s.dir.distance_to(runner.up) * Planet.RADIUS
			if s.good == Goods.SHARD:
				s.node.position += s.dir * (0.35 + 0.12 * sin(_turn * 1.7 + s.id))
				s.node.rotate(s.dir, delta * 0.6)
			if slow and way < best:
				best = way
				here = s
			elif pull and way < PULL and pack.room() > 0:
				take(s)


func spots() -> Array[Spot]:
	var out: Array[Spot] = []
	for cell: Array in _cells.values():
		for s: Spot in cell:
			if s.node:
				out.append(s)
	return out


func take(s: Spot) -> void:
	var n := pack.add(s.good, s.count)
	if n == 0:
		full.emit()
		return
	_gone[s.id] = world.clock + Daylight.day
	_hide(s)
	if here == s:
		here = null
	taken.emit(s.good, n)


func _hide(s: Spot) -> void:
	if s.node:
		s.node.queue_free()
		s.node = null


func _scan() -> void:
	var up := runner.up
	var side := up.cross(Vector3(0.3, 0.5, 0.8)).normalized()
	var fore := side.cross(up)
	var want := {}
	if runner.height_above() < 250.0:
		for a in range(-1, 2):
			for b in range(-1, 2):
				var c := Planet._cell_of((up + (side * a + fore * b) * (300.0 / Planet.RADIUS)).normalized(), DEPTH)
				want[Planet._key(3, c.x, DEPTH, c.y, c.z)] = c
	for key: int in _cells.keys():
		if not want.has(key):
			for s: Spot in _cells[key]:
				_hide(s)
			_cells.erase(key)
	for key: int in want:
		if not _cells.has(key):
			_cells[key] = _fill(key, want[key])
			break
	for cell: Array in _cells.values():
		for s: Spot in cell:
			var on: bool = s.dir.distance_to(up) * Planet.RADIUS < SEEN and world.clock >= _gone.get(s.id, 0.0) and (not s.night or _fresh_night(s.dir))
			if on and s.node == null:
				s.node = Models.put(self, Goods.RAW[s.good].model)
				s.node.basis = Basis(Quaternion(Vector3.UP, planet.normal_at(s.dir, 1.5).lerp(s.dir, 0.4).normalized())) * Basis(Vector3.UP, s.id % 628 * 0.01)
				s.node.position = planet.from_dir(s.dir, s.alt)
			elif not on:
				_hide(s)


## Kurz hinter der Nachtgrenze liegen die Splitter offen, später holt sie der Schatten.
func _fresh_night(d: Vector3) -> bool:
	var share := Shade.night_share(d.y)
	if share < 0.02:
		return false
	var since := Shade.hour(d, sun_lon) - PI * (1.0 - share)
	return since > 0.0 and since / TAU * Daylight.day < DUSK


func _fill(key: int, c: Vector3i) -> Array:
	var out := []
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(key) + 17
	var n := 1 << DEPTH
	for t in 11:
		var d := Planet.face_dir(c.x, (c.y + rng.randf()) * 2.0 / n - 1.0, (c.z + rng.randf()) * 2.0 / n - 1.0)
		var luck := rng.randf()
		var size := rng.randf()
		var found := _what(d, luck, t == 0)
		if found[0] != &"":
			_add(out, key * 32 + t, found[0], d, size, found[1])
	# In Ruinen liegen Altteile.
	var mid := Planet.face_dir(c.x, (c.y + 0.5) * 2.0 / n - 1.0, (c.z + 0.5) * 2.0 / n - 1.0)
	for i in country.ruins.size():
		var r: Vector3 = country.ruins[i].dir
		if r.distance_to(mid) * Planet.RADIUS < 420.0 and Planet._cell_of(r, DEPTH) == c:
			var frame := Country._frame(r, 0.0)
			for k in 6:
				var a := k * 2.39996 + i
				var d := (r + (frame.x * cos(a) + frame.z * sin(a)) * (lerpf(9.0, 30.0, rng.randf()) / Planet.RADIUS)).normalized()
				_add(out, key * 32 + 16 + k, Goods.SCRAP, d, rng.randf(), false)
	return out


## [Ware, nur nachts]
func _what(d: Vector3, luck: float, first: bool) -> Array:
	var q := d * Planet.RADIUS
	var h := planet.height(q)
	if h < 3.0 or courses.covers(q, 8.0) or not country.sites_near(d, 6.0).is_empty() or not country.lanes_near(d, 7.0).is_empty():
		return [&"", false]
	if first:
		return [Goods.SHARD if luck < 0.75 else &"", true]
	var steep := 1.0 - planet.normal_at(d, 4.0).dot(d)
	if planet.desert(q) > 0.45:
		if absf(planet._canyon.get_noise_3dv(q)) < 0.05 and luck < 0.35:
			return [Goods.SHARD, false]
		if steep > 0.05 and luck < 0.55:
			return [Goods.ORE, false]
		return [Goods.SAND if luck < 0.7 else &"", false]
	if h > 170.0 or steep > 0.14:
		return [Goods.STONE if luck < 0.42 else (Goods.ORE if luck < 0.68 else &""), false]
	var woods := planet._hill.get_noise_3dv(q * 1.7) * 0.9 + 0.12
	if woods > 0.12:
		return [Goods.WOOD if luck < 0.6 else &"", false]
	return [Goods.STONE if luck < 0.10 else (Goods.WOOD if luck < 0.24 else &""), false]


func _add(out: Array, id: int, good: StringName, d: Vector3, size: float, night: bool) -> void:
	var s := Spot.new()
	s.id = id
	s.good = good
	s.dir = d
	s.alt = planet.height(d * Planet.RADIUS)
	var span: Vector2i = Goods.RAW[good].take
	s.count = roundi(lerpf(span.x, span.y, size))
	s.night = night
	out.append(s)
