class_name Roads
extends RefCounted
## Auf- und Abfahrten beider Autobahnen und die zwei Kreuze dazwischen.
## Ein Kreuz ist ein Kleeblatt: vor der Brücke rechts ab, hinter der Brücke über die Schleife links ab.

const SLOTS := 24               ## Anschlussstellen pro Autobahn
const RAMP := 1500.0
const SPREAD := 95.0            ## so weit neben der Autobahn erreicht die Abfahrt den Boden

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
func points_near(d: Vector3, radius: float) -> PackedVector3Array:
	var out := PackedVector3Array()
	for r in ramps:
		if r.middle.distance_to(d) * Planet.RADIUS < r.reach + radius:
			for q in r.dirs:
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
			for m: float in [-400.0, -1000.0, 400.0, 1900.0, 1100.0]:
				var at := way.walk(phi, m * dir)
				var ground := planet.height(way.beside(at, dir, SPREAD) * Planet.RADIUS)
				cost += absf(way.alt_at(at) - ground) + (4000.0 if ground < 4.0 else 0.0)
			# Keine Anschlussstelle mitten im Berg oder unter dem Meer
			for m in range(0, 2001, 200):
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
		ramps.append(_side_ramp(way, dir, way.walk(where, -1900.0 * dir), true))
		ramps.append(_side_ramp(way, dir, way.walk(where, 400.0 * dir), false))


func _side_ramp(way: Highway, dir: float, phi: float, off: bool) -> Ramp:
	var r := Ramp.new()
	var count := int(RAMP / Ramp.STEP) + 1
	var at := phi
	for i in count:
		var x := float(i) / (count - 1)
		var k := x if off else 1.0 - x
		var d := way.beside(at, dir, Highway.OUTER + (SPREAD - Highway.OUTER) * k * k)
		var ground := planet.floor_height_at(d * Planet.RADIUS) + 0.35
		r.dirs.append(d)
		r.alts.append(lerpf(way.alt_at(at), ground, smoothstep(0.12, 0.97, k)))
		if i < count - 1:
			at = way.walk(at, Ramp.STEP * dir)
	_clear_ground(r, off, not off)
	if off:
		r.from_way = way
		r.from_dir = dir
		r.from_phi = phi
	else:
		r.to_way = way
		r.to_dir = dir
		r.to_phi = at
	r.finish()
	return r


## Hebt die Fahrbahn über Kuppen, die Enden bleiben, wo sie sind.
func _clear_ground(r: Ramp, keep_start: bool, keep_end: bool) -> void:
	var n := r.alts.size()
	var ground := PackedFloat32Array()
	for d in r.dirs:
		ground.append(planet.floor_height_at(d * Planet.RADIUS))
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
