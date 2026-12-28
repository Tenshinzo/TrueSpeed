class_name Cities
extends RefCounted
## Städte mit Leuchtturm und ihre Lichtanker, dazu die Basis am Nordpol. Wo es Licht gibt, das nie ausgeht,
## steht hier: Die Basis leuchtet immer, eine Stadt, sobald alle ihre Anker brennen.

## town = Nummer im Country, courses = je Anker eine Strecke
const ALL: Array[Dictionary] = [
	{id = "stonebridge", town = 5, courses = ["stonebridge_1", "stonebridge_2"]},
	{id = "lindenwell", town = 4, courses = ["lindenwell_1", "lindenwell_2"]},
	{id = "cranestead", town = 7, courses = ["cranestead_1", "cranestead_2"]},
	{id = "wellsdale", town = 10, courses = ["wellsdale_1", "wellsdale_2"]},
	{id = "starmeadow", town = 17, courses = ["starmeadow_1", "starmeadow_2"]},
]
const BASE_REACH := 420.0        ## so weit reicht das Licht der Basis
const MARGIN := 220.0            ## Licht der Stadt über ihre Strecken hinaus

var towers := PackedVector3Array()       ## je Stadt der Platz des Leuchtturms
var spots := {}                          ## Strecke -> Platz des Ankers
var reach := PackedFloat32Array()        ## je Stadt der Radius ihres Lichts in Metern
var base := Vector3.UP                   ## Mitte der Basis
var start := Vector3.UP                  ## Startplatz
var workshop := Vector3.UP               ## Werkstatt der Basis
var world: World
var country: Country
var courses: Courses
var planet: Planet

var _models := {}                        ## Schlüssel -> WeakRef auf das Modell, solange es steht


func setup(p: Planet, c: Country, k: Courses, places: Places) -> void:
	planet = p
	country = c
	courses = k
	if c.towns.is_empty():
		return
	for i in ALL.size():
		var town: Vector3 = c.towns[ALL[i].town].dir
		var far := 600.0
		for course in anchors(i):
			for d in course.trace:
				far = maxf(far, d.distance_to(town) * Planet.RADIUS)
			var spot := _anchor_spot(course)
			spots[course.id] = spot
			c.claim(spot, 9.0, 0.0)
			for side: float in [-5.33, 5.33]:
				c.claim(_offset(spot, course.heading(course.finish), side, 0.0), 3.0, 1.5)
			places._add(spot, planet.height(spot * Planet.RADIUS), _make_anchor.bind(course))
		reach.append(far + MARGIN)
		var tower := _tower_spot(town)
		towers.append(tower)
		c.claim(tower, 18.0, 10.0)
		places._add(tower, planet.height(tower * Planet.RADIUS), _make_tower.bind(i))
	# Die Basis liegt am Pol, der Startplatz ein Stück davor mit Blick zur ersten Stadt.
	var to := (towers[0] - Vector3.UP * towers[0].y).normalized()
	start = (Vector3.UP + to * (16.0 / Planet.RADIUS)).normalized()
	for h: Array in Beacon.HUTS:
		c.claim(_offset(base, to, h[0], h[1]), 9.0, h[2])
	workshop = _offset(base, to, Beacon.SHOP[0], Beacon.SHOP[1])
	c.claim(workshop, 9.0, 4.2)
	c.claim(_offset(base, to, Beacon.STORE[0], Beacon.STORE[1]), 6.0, 3.4)
	c.claim(base, 46.0, 0.0)
	places._add(base, planet.height(base * Planet.RADIUS), _make_base.bind(to))


## Meter rechts und voraus von einem Ort
static func _offset(d: Vector3, ahead: Vector3, x: float, z: float) -> Vector3:
	return (d + (ahead.cross(d) * x + ahead * z) / Planet.RADIUS).normalized()


# --- Fragen -----------------------------------------------------------------------------------

func anchors(city: int) -> Array[Course]:
	var out: Array[Course] = []
	for id: String in ALL[city].courses:
		var c := course(id)
		if c:
			out.append(c)
	return out


func course(id: String) -> Course:
	if city_with(id) >= 0:
		for c in courses.list:
			if c.id == id:
				return c
	return null


static func city_with(id: String) -> int:
	for i in ALL.size():
		if id in ALL[i].courses:
			return i
	return -1


## Stadt, zu der eine Strecke gehört, -1 bei Übungsstrecken
static func city_of(c: Course) -> int:
	return city_with(c.id)


func title(city: int) -> String:
	return country.towns[ALL[city].town].name


func lit(city: int) -> bool:
	return world.has("city/" + ALL[city].id)


func count_lit() -> int:
	var n := 0
	for i in ALL.size():
		n += int(lit(i))
	return n


func anchor_lit(c: Course) -> bool:
	return world.has("anchor/" + c.id)


## Erste Stadt ohne Licht, -1 wenn alle brennen
func next_city() -> int:
	for i in ALL.size():
		if not lit(i):
			return i
	return -1


## Lichtinseln als xyz = Richtung, w = Radius in Metern
func havens() -> Array[Vector4]:
	var out: Array[Vector4] = [Vector4(base.x, base.y, base.z, BASE_REACH)]
	for i in towers.size():
		if lit(i):
			var d: Vector3 = country.towns[ALL[i].town].dir
			out.append(Vector4(d.x, d.y, d.z, reach[i]))
	return out


## "base", die Kennung einer hellen Stadt oder ""
func haven_name(up: Vector3) -> String:
	if up.distance_to(base) * Planet.RADIUS < BASE_REACH:
		return "base"
	for i in towers.size():
		if lit(i) and up.distance_to(country.towns[ALL[i].town].dir) * Planet.RADIUS < reach[i]:
			return ALL[i].id
	return ""


## Aufwachplatz an einem sicheren Ort
func arrival(place: String) -> Vector3:
	for i in towers.size():
		if ALL[i].id == place and lit(i):
			var town: Vector3 = country.towns[ALL[i].town].dir
			return (towers[i] + (towers[i] - town).normalized() * (24.0 / Planet.RADIUS)).normalized()
	return start


# --- Plätze ------------------------------------------------------------------------------------

## Neben dem Auslauf hinter dem Ziel, auf der Seite, die höher liegt
func _anchor_spot(c: Course) -> Vector3:
	var s := c.finish + 45.0
	var u := c.half_at(s) + 11.0
	var a := c.dir_at(s, u)
	var b := c.dir_at(s, -u)
	return a if planet.height(a * Planet.RADIUS) >= planet.height(b * Planet.RADIUS) else b


## Hoher, freier Platz am Stadtrand
func _tower_spot(town: Vector3) -> Vector3:
	var frame := Country._frame(town, 0.0)
	var best := -INF
	var out := town
	for k in 90:
		var a := k * 2.39996
		var r := lerpf(122.0, 240.0, fmod(k * 0.618, 1.0))
		var d := (town + (frame.x * cos(a) + frame.z * sin(a)) * (r / Planet.RADIUS)).normalized()
		var h := planet.height(d * Planet.RADIUS)
		if h < 5.0 or courses.covers(d * Planet.RADIUS, 30.0) or not country.lanes_near(d, 22.0).is_empty() \
				or not country.sites_near(d, 18.0).is_empty():
			continue
		var value := h - (1.0 - planet.normal_at(d, 9.0).dot(d)) * 260.0
		if value > best:
			best = value
			out = d
	return out


# --- Modelle -------------------------------------------------------------------------------------

func _make_anchor(_center: PackedFloat64Array, c: Course) -> Node3D:
	var b := Beacon.new()
	b.build_anchor(spots[c.id], c.heading(c.finish))
	return _keep("anchor/" + c.id, b)


func _make_tower(_center: PackedFloat64Array, i: int) -> Node3D:
	var b := Beacon.new()
	b.build_tower(towers[i], country.towns[ALL[i].town].dir - towers[i])
	return _keep("city/" + ALL[i].id, b)


func _make_base(_center: PackedFloat64Array, to: Vector3) -> Node3D:
	var b := Beacon.new()
	b.build_base(planet, country.mason_mat, base, to, "%s\n%d km" % [title(0), roundi(towers[0].angle_to(base) * Planet.RADIUS / 1000.0)])
	return b


func _keep(key: String, b: Beacon) -> Beacon:
	_models[key] = weakref(b)
	b.set_lit(world.has(key), false)
	return b


## Nach einer Änderung der Welt. show = mit Anzünden, sonst nur der neue Stand
func refresh(key: String, show: bool) -> void:
	for k: String in _models:
		var b: Beacon = _models[k].get_ref()
		if b and (key == "" or key == k):
			b.set_lit(world.has(k), show)
