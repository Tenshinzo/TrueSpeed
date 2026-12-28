class_name Courses
extends RefCounted
## Alle Strecken des Planeten und schnelle Fragen danach. Die Lage steht in assets/courses.dat
## (tools/bake_courses.gd), die Form in CoursePlans.

const CELL := 4096.0

var list: Array[Course] = []
var bunker: Course                ## steht nicht in der Liste, sein Boden gilt aber genauso
var _grid := {}


func setup(planet: Planet) -> void:
	var f := FileAccess.open("res://assets/courses.dat", FileAccess.READ)
	if not f:
		return
	var spots: Dictionary = f.get_var()
	for p: Dictionary in CoursePlans.ALL:
		if spots.has(p.id):
			add(make(p), spots[p.id][0], spots[p.id][1], planet.natural)
	if spots.has(CoursePlans.BUNKER.id):
		bunker = make(CoursePlans.BUNKER)
		add(bunker, spots.bunker[0], spots.bunker[1], planet.natural)
		list.erase(bunker)


static func make(p: Dictionary) -> Course:
	var c := Course.new()
	c.id = p.id
	c.title = p.title
	c.town = p.town
	c.plan = p.plan
	c.par = p.par
	c.lit = p.get("lit", false)
	return c


func add(c: Course, d: Vector3, heading: Vector3, natural: Callable) -> void:
	c.setup(d, heading, natural)
	list.append(c)
	var r := ceili(c.reach / CELL)
	var mid := Vector3i((c.middle * Planet.RADIUS / CELL).floor())
	for x in range(-r, r + 1):
		for y in range(-r, r + 1):
			for z in range(-r, r + 1):
				var key := mid + Vector3i(x, y, z)
				if not _grid.has(key):
					_grid[key] = []
				_grid[key].append(c)


## Strecken, die den Ort berühren könnten
func near(q: Vector3) -> Array:
	return _grid.get(Vector3i((q / CELL).floor()), [])


func bend(q: Vector3, h: float) -> float:
	for c: Course in near(q):
		h = c.bend(q / Planet.RADIUS, h)
	return h


## Fahrbahnhöhe oder NAN
func deck(q: Vector3) -> float:
	for c: Course in near(q):
		var h := c.deck(q / Planet.RADIUS)
		if not is_nan(h):
			return h
	return NAN


## true auf der Bahn und bis margin Meter daneben
func covers(q: Vector3, margin: float) -> bool:
	for c: Course in near(q):
		var at := c.locate(q / Planet.RADIUS)
		if at and at.over < margin:
			return true
	return false


## true unter einem Gewölbe
func roofed(q: Vector3) -> bool:
	for c: Course in near(q):
		var at := c.locate(q / Planet.RADIUS)
		if at and at.over < 7.0 and c.roofed_at(at):
			return true
	return false


## Stangen und Torpfosten, wie Planet.obstacles_near
func solids_near(planet: Planet, p: Vector3, radius: float, out: PackedVector4Array) -> void:
	for c: Course in near(planet.up_at(p) * Planet.RADIUS):
		var o := planet.from_dir(c.middle, 0.0)
		for s in c.solids:
			var q := Vector3(s.x, s.y, s.z) + o
			if q.distance_squared_to(p) < radius * radius:
				out.append(Vector4(q.x, q.y, q.z, s.w))


## Meter bis zur nächsten Absprungkante voraus, -1 wenn keine in Reichweite ist
func lip(d: Vector3, fwd: Vector3, far: float) -> float:
	for c: Course in near(d * Planet.RADIUS):
		var at := c.locate(d)
		if at == null or at.over > 0.0 or c.open_at(at) or c.heading(at.s).dot(fwd) < 0.7:
			continue
		for i in range(at.i + 1, mini(at.i + 2 + int(far / Course.STEP), c.hole.size())):
			if c.hole[i]:
				return maxf(i * Course.STEP - at.s, 0.0)
	return -1.0


## Gewölbte Bahn lenkt: Seitliche Neigung unter dem Fahrzeug als Steigung nach rechts, 0 neben der Bahn
func lean(d: Vector3, fwd: Vector3) -> float:
	for c: Course in near(d * Planet.RADIUS):
		var at := c.locate(d)
		if at and at.over <= 0.0 and not c.open_at(at):
			var a := Course.Spot.new()
			a.i = at.i
			a.t = at.t
			a.half = at.half
			a.u = at.u - 1.0
			var h := c.surface(a)
			a.u = at.u + 1.0
			var k := (c.surface(a) - h) * 0.5
			return k * c.heading(at.s).dot(fwd)
	return 0.0
