class_name Roads
extends RefCounted
## Die Highways zwischen den Städten mit ihren Auf- und Abfahrten.
## Alle Strecken stehen fest, befahrbar und sichtbar sind nur die, die jemand gebaut hat.

## from und to = Städte im Country, bow = Bogen zur Seite
const LINKS: Array[Dictionary] = [
	{id = "first", title = "Crane Line", from = 4, to = 7, bow = -0.08},
	{id = "west", title = "Stone Line", from = 5, to = 7, bow = -0.12},
	{id = "south", title = "Harbour Line", from = 7, to = 10, bow = -0.10},
	{id = "east", title = "Linden Line", from = 4, to = 10, bow = 0.08},
	{id = "star", title = "Star Line", from = 10, to = 17, bow = 0.02},
]
const BUILD_TIME := 240.0       ## Sekunden Spielzeit
const BEND := 700.0             ## Halbmesser des Bogens zwischen Zufahrt und Autobahn
const RUN := 520.0              ## gerades Stück quer zur Autobahn
const APART := 90.0             ## Ab- und Auffahrt liegen so weit links und rechts der Mitte
const MARGIN := 400.0           ## So weit muss die Autobahn neben dem Bogen noch frei liegen.

var planet: Planet
var links: Array[Highway] = []       ## alle Strecken in der Reihenfolge von LINKS
var highways: Array[Highway] = []    ## die gebauten
var ramps: Array[Ramp] = []          ## Rampen der gebauten
var near: Array[Ramp] = []           ## Rampen in der Umgebung


func setup(p: Planet, towns: PackedVector3Array) -> void:
	planet = p
	for l in LINKS:
		var way := Highway.new()
		way.id = l.id
		way.title = l.title
		way.from = l.from
		way.to = l.to
		way.between(towns[l.from], towns[l.to], l.bow)
		way.setup(p)
		links.append(way)
	for way in links:
		_end_points(way)
		for r in way.ramps:
			way.open_for(r)
			if r.from_way:
				way.exits[int(r.from_dir > 0.0)].append(r)


static func number(id: String) -> int:
	for i in LINKS.size():
		if LINKS[i].id == id:
			return i
	return -1


## Baukosten nach Länge. Jeder feste Mitspieler macht es etwas teurer, weil auch mehr Hände helfen.
func cost(i: int, friends: int, cut := 0) -> Dictionary:
	var k := links[i].length() / 25000.0 * (1.0 - cut / 100.0) * (1.0 + 0.2 * mini(friends, 5))
	return {Goods.STONE: roundi(30 * k), Goods.ORE: roundi(20 * k), Goods.GLASS: roundi(10 * k),
		Goods.SHARD: maxi(1, roundi(5 * k)), Goods.COINS: roundi(90 * k) * 10}


## Neue Listen statt geänderter, weil die Bauarbeiter des Bodens sie nebenbei lesen
func open(which: Array[Highway]) -> void:
	highways = which
	var all: Array[Ramp] = []
	for way in which:
		all.append_array(way.ramps)
	ramps = all


func update(up: Vector3) -> void:
	near.clear()
	for r in ramps:
		if r.middle.distance_to(up) * Planet.RADIUS < r.reach + 600.0:
			near.append(r)


## Punkte aller Fahrbahnen rund um einen Ort, damit dort keine Bäume und kein Gras wachsen
func points_near(d: Vector3, radius: float, trees := false) -> PackedVector3Array:
	var out := PackedVector3Array()
	for r in ramps:
		if r.middle.distance_to(d) * Planet.RADIUS < r.reach + radius:
			for q in (r.free if trees else r.bare):
				if q.distance_to(d) * Planet.RADIUS < radius:
					out.append(q)
	return out


## Nächste Ausfahrt in Fahrtrichtung und die Entfernung dorthin
static func next_exit(way: Highway, phi: float, dir: float) -> Array:
	var best := INF
	var which: Ramp = null
	for r: Ramp in way.exits[int(dir > 0.0)]:
		var gap := fposmod((r.from_phi - phi) * dir, TAU)
		if gap < best:
			best = gap
			which = r
	return [which, best * way.meters_per_phi(phi)]


# --- Anschlussstellen ------------------------------------------------------------

## Sucht nahe jeder der beiden Städte den besten Platz für Auf- und Abfahrt.
func _end_points(way: Highway) -> void:
	var ends: Array[float] = []
	for last: bool in [false, true]:
		var best := INF
		var where := 0.0
		for k in 23:
			var phi := (1700.0 + k * 150.0) / Planet.RADIUS
			if last:
				phi = way.span - phi
			var cost := _site_cost(way, phi, last) + k * 12.0
			if cost < best:
				best = cost
				where = phi
		ends.append(where)
	var dirs: Array[float] = [1.0, -1.0]
	for e in 2:
		# Ab der ersten Stadt geht es in Zählrichtung los, die Gegenrichtung endet dort.
		way.ramps.append(_side_ramp(way, dirs[e], ends[e], false))
		way.ramps.append(_side_ramp(way, -dirs[e], ends[e], true))
	way.limit(way.walk(ends[0], BEND + APART), way.walk(ends[1], -BEND - APART))


func _site_cost(way: Highway, phi: float, last: bool) -> float:
	var out := -1.0 if last else 1.0        # so geht es von der Stadt weg
	var high := way.alt_at(phi)
	var cost := 0.0
	for on: bool in [true, false]:
		var dir := out if on else -out
		var at := way.walk(phi, APART * out)
		for side: float in [120.0, 350.0, 700.0, 1000.0, 1220.0, 1500.0]:
			# Zufahrt über möglichst ebenes Land
			var d := way.beside(at, dir, side)
			var ground := planet.height(d * Planet.RADIUS)
			cost += absf(high - ground) * 0.7 + (4000.0 if ground < 4.0 else 0.0)
			if side > 1000.0:
				for w: float in [-40.0, 40.0]:
					cost += absf(planet.height(way.beside(way.walk(at, w), dir, side) * Planet.RADIUS) - ground) * 3.0
			for other in links:
				if other != way:
					for r in other.ramps:
						if r.middle.distance_to(d) * Planet.RADIUS < r.reach + 100.0:
							cost += 3000.0
			if planet.country and not planet.country.sites_near(d, 60.0).is_empty():
				cost += 2500.0
	# Keine Anschlussstelle mitten im Berg oder unter dem Meer
	for m in range(0, int(BEND + APART + MARGIN), 150):
		var at := way.walk(phi, m * out)
		if planet.height(way.dir_at(at) * Planet.RADIUS) > way.alt_at(at) + 1.0 or way.alt_at(at) < 3.0:
			cost += 5000.0
	return cost


## Zufahrt quer zur Autobahn mit einem weiten Bogen auf die äußere Spur, die Abfahrt spiegelbildlich davor
func _side_ramp(way: Highway, dir: float, middle: float, off: bool) -> Ramp:
	# Gezeichnet wird die Auffahrt: x = Meter entlang der Autobahn ab dem Ende der Geraden, y = Meter daneben
	var pts := PackedVector2Array([Vector2(0, BEND + RUN), Vector2(0, BEND)])
	for i in range(1, 101):
		# Längere Griffe als beim Kreis: Die Kurve setzt weich ein und läuft weich aus.
		pts.append(Vector2(0, BEND).bezier_interpolate(Vector2(0, BEND * 0.32), Vector2(BEND * 0.32, 0), Vector2(BEND, 0), i / 100.0))
	var total := 0.0
	for i in range(1, pts.size()):
		total += pts[i].distance_to(pts[i - 1])
	var r := Ramp.new()
	r.speed = 340.0 if off else 420.0
	r.flare = 26.0 if off else 38.0
	var count := roundi(total / Ramp.STEP) + 1
	var gap := total / (count - 1)
	var k := 0
	var done := 0.0
	for n in count:
		var goal := minf(n * gap, total - 0.001)
		while done + pts[k].distance_to(pts[k + 1]) < goal:
			done += pts[k].distance_to(pts[k + 1])
			k += 1
		var p := pts[k].lerp(pts[k + 1], (goal - done) / pts[k].distance_to(pts[k + 1]))
		var at := way.walk(middle, (p.x + APART) * dir * (-1.0 if off else 1.0))
		var d := way.beside(at, dir, Highway.OUTER + p.y)
		r.dirs.append(d)
		r.alts.append(lerpf(planet.floor_height_at(d * Planet.RADIUS) + 0.35, way.alt_at(at), smoothstep(0.08, 0.86, float(n) / (count - 1))))
	if off:
		r.dirs.reverse()
		r.alts.reverse()
		r.from_way = way
		r.from_dir = dir
		r.from_phi = way.walk(middle, -(BEND + APART) * dir)
	else:
		r.to_way = way
		r.to_dir = dir
		r.to_phi = way.walk(middle, (BEND + APART) * dir)
	_clear_ground(r, off, not off)
	r.finish()
	return r


## Hebt die Fahrbahn über Kuppen, die Enden bleiben, wo sie sind.
func _clear_ground(r: Ramp, keep_start: bool, keep_end: bool) -> void:
	var n := r.alts.size()
	var ground := PackedFloat32Array()
	r.length = (n - 1) * Ramp.STEP
	for i in n:
		# Die ganze Breite muss frei liegen, nur ganz außen am Boden zählt allein die Mitte.
		var here := planet.floor_height_at(r.dirs[i] * Planet.RADIUS)
		var side := r.along(i * Ramp.STEP).cross(r.dirs[i]) * (r.width_at(i * Ramp.STEP) / Planet.RADIUS)
		var most := here
		for k: float in [-1.0, -0.5, 0.5, 1.0]:
			most = maxf(most, planet.floor_height_at((r.dirs[i] + side * k).normalized() * Planet.RADIUS))
		var end := minf(99.0 if keep_start else float(i), 99.0 if keep_end else float(n - 1 - i))
		ground.append(lerpf(here, most, clampf(end / 6.0, 0.0, 1.0)))
	for turn in 6:
		for i in range(1, n - 1):
			var edge := minf(float(i) if keep_start else 99.0, float(n - 1 - i) if keep_end else 99.0)
			r.alts[i] = maxf(r.alts[i], ground[i] + minf(0.35 + edge * 0.1, 2.0))
		var next := r.alts.duplicate()
		for i in range(2, n - 2):
			next[i] = (r.alts[i - 2] + r.alts[i - 1] + r.alts[i] + r.alts[i + 1] + r.alts[i + 2]) * 0.2
		r.alts = next
	for i in range(1, n - 1):
		var edge := minf(float(i) if keep_start else 99.0, float(n - 1 - i) if keep_end else 99.0)
		r.alts[i] = maxf(r.alts[i], ground[i] + minf(0.3 + minf(i, n - 1 - i) * 0.1, 0.8 if edge > 3.0 else 0.5))
