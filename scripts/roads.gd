class_name Roads
extends RefCounted
## Auf- und Abfahrten beider Autobahnen und die zwei Kreuze dazwischen.
## Ein Kreuz ist ein Kleeblatt: vor der Brücke rechts ab, hinter der Brücke über die Schleife links ab.

const SLOTS := 24               ## Anschlussstellen pro Autobahn
const BEND := 700.0             ## Halbmesser des Bogens zwischen Zufahrt und Autobahn
const RUN := 520.0              ## gerades Stück quer zur Autobahn
const APART := 90.0             ## Ab- und Auffahrt liegen so weit links und rechts der Mitte
const MARGIN := 400.0           ## So weit muss die Autobahn neben dem Bogen noch frei liegen.

var planet: Planet
var highways: Array[Highway] = []
var ramps: Array[Ramp] = []
var near: Array[Ramp] = []      ## Rampen in der Umgebung
var crossings := PackedVector3Array()


func setup(p: Planet, h: Array[Highway]) -> void:
	planet = p
	highways = h
	_lay_crossings()
	for way in highways:
		for i in SLOTS:
			_try_exit(way, i)
	for r in ramps:
		for way: Highway in [r.from_way, r.to_way]:
			if way:
				way.open_for(r)
		if r.from_way:
			r.from_way.exits[int(r.from_dir > 0.0)].append(r)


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

func _try_exit(way: Highway, slot: int) -> void:
	var best := INF
	var where := 0.0
	for k in 11:
		var phi := (slot + 0.5 + (k - 5) * 0.06) * TAU / SLOTS
		var cost := absf(k - 5) * 2.0
		for dir: float in [-1.0, 1.0]:
			var high := way.alt_at(phi)
			for m: float in [-APART, APART]:
				for side: float in [120.0, 350.0, 700.0, 1000.0, 1220.0, 1500.0]:
					# Zufahrt über möglichst ebenes Land
					var at := way.walk(phi, m * dir)
					var ground := planet.height(way.beside(at, dir, side) * Planet.RADIUS)
					cost += absf(high - ground) * 0.7 + (4000.0 if ground < 4.0 else 0.0)
					if side > 1000.0:
						for w: float in [-40.0, 40.0]:
							cost += absf(planet.height(way.beside(way.walk(at, w), dir, side) * Planet.RADIUS) - ground) * 3.0
			# Keine Anschlussstelle mitten im Berg oder unter dem Meer
			for m in range(0, int(BEND + APART + MARGIN), 150):
				for back: float in [-1.0, 1.0]:
					var at := way.walk(phi, m * back)
					var rock := planet.height(way.beside(at, dir, Highway.OUTER) * Planet.RADIUS)
					if rock > way.alt_at(at) + 1.0 or way.alt_at(at) < 3.0:
						cost += 5000.0
		for c in crossings:
			if c.distance_to(way.dir_at(phi)) * Planet.RADIUS < 6500.0:
				cost += 9000.0
		if cost < best:
			best = cost
			where = phi
	if best > 900.0:
		return
	for dir: float in [-1.0, 1.0]:
		ramps.append(_side_ramp(way, dir, where, true))
		ramps.append(_side_ramp(way, dir, where, false))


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


# --- Kreuze ----------------------------------------------------------------------

func _lay_crossings() -> void:
	var a := highways[0]
	var b := highways[1]
	const N := 2000
	var before := b.side_distance(a.dir_at(0.0))
	for i in range(1, N + 1):
		var now := b.side_distance(a.dir_at(TAU * i / N))
		if now * before < 0.0 and absf(now) < 3000.0:
			var lo := TAU * (i - 1) / N
			var hi := TAU * i / N
			for k in 24:
				var mid := (lo + hi) * 0.5
				if b.side_distance(a.dir_at(mid)) * before > 0.0:
					lo = mid
				else:
					hi = mid
			_cross(a.dir_at(lo))
		before = now


func _cross(c: Vector3) -> void:
	crossings.append(c)
	for k in 2:
		var way := highways[k]
		var other := highways[1 - k]
		for dir: float in [-1.0, 1.0]:
			var right := way.heading(way.phi_of(c), dir).cross(c)
			var turn := signf(other.heading(other.phi_of(c), 1.0).dot(right))
			_connect(c, way, dir, -2600.0, other, turn, 2600.0, 1300.0, 420.0)
			_connect(c, way, dir, 380.0, other, -turn, -380.0, 950.0, 260.0)


## Weicher Bogen von der äußeren Spur der einen auf die äußere Spur der anderen Autobahn
func _connect(c: Vector3, way: Highway, dir: float, start: float, other: Highway, to: float, end: float, pull: float, speed: float) -> void:
	var r := Ramp.new()
	r.speed = speed
	r.half = 7.0
	r.from_way = way
	r.from_dir = dir
	r.from_phi = way.walk(way.phi_of(c), start * dir)
	r.to_way = other
	r.to_dir = to
	r.to_phi = other.walk(other.phi_of(c), end * to)
	# Gerechnet wird flach in der Ebene, die den Planeten am Kreuz berührt.
	var e := c.cross(Vector3(0.3, 0.8, 0.5)).normalized()
	var f := e.cross(c)
	var flat := func(d: Vector3) -> Vector2: return Vector2(d.dot(e), d.dot(f)) / d.dot(c) * Planet.RADIUS
	var p0: Vector2 = flat.call(way.beside(r.from_phi, dir, Highway.OUTER))
	var p3: Vector2 = flat.call(other.beside(r.to_phi, to, Highway.OUTER))
	var q0: Vector2 = flat.call(way.beside(way.walk(r.from_phi, 20.0 * dir), dir, Highway.OUTER))
	var q3: Vector2 = flat.call(other.beside(other.walk(r.to_phi, -20.0 * to), to, Highway.OUTER))
	var p1 := p0 + (q0 - p0).normalized() * pull
	var p2 := p3 + (q3 - p3).normalized() * pull
	const N := 500
	var pts := PackedVector2Array()
	var total := 0.0
	for i in N + 1:
		pts.append(p0.bezier_interpolate(p1, p2, p3, float(i) / N))
		if i > 0:
			total += pts[i].distance_to(pts[i - 1])
	var count := int(total / Ramp.STEP) + 1
	var gap := total / (count - 1)
	var i := 0
	var done := 0.0
	for n in count:
		var goal := minf(n * gap, total - 0.001)
		while i < N - 1 and done + pts[i].distance_to(pts[i + 1]) < goal:
			done += pts[i].distance_to(pts[i + 1])
			i += 1
		var p := pts[i].lerp(pts[i + 1], (goal - done) / pts[i].distance_to(pts[i + 1]))
		var d := (c + (e * p.x + f * p.y) / Planet.RADIUS).normalized()
		r.dirs.append(d)
		# Solange die Fahrbahnen nebeneinander liegen, muss auch die Höhe übereinstimmen.
		r.alts.append(lerpf(way.alt_at(way.phi_of(d)), other.alt_at(other.phi_of(d)), smoothstep(0.15, 0.85, float(n) / (count - 1))))
	_clear_ground(r, true, true)
	r.finish()
	ramps.append(r)
