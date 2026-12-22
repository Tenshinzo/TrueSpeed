extends SceneTree
## Sucht Plätze für Städte und Ruinen und legt die Landstraßen dazwischen.
## Nötig, wenn sich die Form des Planeten oder die Autobahnen ändern:
## godot --headless --path . -s tools/bake_country.gd

const NAMES: Array[String] = ["Windfurt", "Moosbach", "Hohenruh", "Abendrot", "Lindquell", "Steinbruck", "Sommerau", "Kranichstett",
	"Silberfeld", "Weitblick", "Brunnthal", "Ostermühl", "Falkenried", "Honigdorf", "Birkenrast", "Nebelsteg", "Kieselhafen", "Sternwang"]
const GRID := 200.0
const NODE := 40.0

var planet := Planet.new()
var ways: Array[Highway] = [Highway.new(), Highway.new()]
var roads := Roads.new()
var towns: Array[Dictionary] = []
var ruins: Array[Dictionary] = []


func _initialize() -> void:
	ways[1].across(ways[0])
	ways[0].setup(planet, ways[1])
	ways[1].setup(planet, ways[0], true)
	roads.setup(planet, ways)
	var main := preload("res://scripts/main.gd").new()
	main.planet.free()
	main.planet = planet
	main.highways = ways
	main.roads = roads
	main._find_home()
	var home: Vector3 = main._home
	var ahead: Vector3 = main._home_heading.normalized()
	# In Sichtweite des Starts: eine Ruine am Weg und dahinter die erste Stadt
	_look(ruins, (home + ahead * (420.0 / Planet.RADIUS)).normalized(), 260.0, 45.0, 14.0, 60)
	_look(towns, (home + ahead * (2300.0 / Planet.RADIUS)).normalized(), 1300.0, 90.0, 16.0, 260)
	for i in 30:
		if towns.size() < NAMES.size():
			_look(towns, _spread(i, 30, 0.7), 5000.0, 90.0, 13.0, 160)
	for i in 130:
		_look(ruins, _spread(i, 130, 2.1), 2500.0, 45.0, 13.0, 50)
	for i in towns.size():
		towns[i].name = NAMES[i]
	var lanes: Array = []
	var done := {}
	for i in towns.size():
		var order := range(towns.size())
		order.sort_custom(func(a: int, b: int) -> bool: return towns[a].dir.distance_to(towns[i].dir) < towns[b].dir.distance_to(towns[i].dir))
		var found := 0
		for k: int in order.slice(1, 6):
			var key := Vector2i(mini(i, k), maxi(i, k))
			if done.has(key):
				found += int(done[key])
			elif found < 2:
				var path := _route(towns[i].dir, towns[k].dir)
				done[key] = not path.is_empty()
				if done[key]:
					found += 1
					lanes.append({from = i, to = k, dirs = path})
	var f := FileAccess.open("res://assets/country.dat", FileAccess.WRITE)
	f.store_var({towns = towns, ruins = ruins, lanes = lanes})
	f.close()
	var km := 0.0
	for l: Dictionary in lanes:
		km += l.dirs.size() * NODE / 1000.0
	print("%d Städte, %d Ruinen, %d Landstraßen mit %.0f km" % [towns.size(), ruins.size(), lanes.size(), km])
	print("Start bis zur ersten Stadt: %.0f m" % (home.distance_to(towns[0].dir) * Planet.RADIUS))
	main.free()
	planet.free()
	for w in ways:
		w.free()
	quit()


static func _spread(i: int, count: int, turn: float) -> Vector3:
	var y := 1.0 - 2.0 * (i + 0.5) / count
	var a := i * 2.39996 + turn
	return Vector3(cos(a) * sqrt(1.0 - y * y), y, sin(a) * sqrt(1.0 - y * y))


## Ebenster freier Platz im Umkreis
func _look(list: Array[Dictionary], d: Vector3, reach: float, size: float, limit: float, tries: int) -> void:
	var a := d.cross(Vector3(0.31, 0.87, 0.12)).normalized()
	var best := limit
	var where := Vector3.ZERO
	for i in tries:
		var q := (d + a.rotated(d, i * 2.39996) * (reach * sqrt((i + 0.5) / tries) / Planet.RADIUS)).normalized()
		var rough := _rough(q, size)
		if rough < best and _free(q, size):
			best = rough
			where = q
	if where != Vector3.ZERO:
		list.append({dir = where})


func _rough(d: Vector3, size: float) -> float:
	var a := d.cross(Vector3(0.31, 0.87, 0.12)).normalized()
	var h := planet.height(d * Planet.RADIUS)
	if h < 6.0 or h > 260.0 or absf(d.y) > 0.9:
		return INF
	var lo := h
	var hi := h
	for k in 12:
		var e := planet.height((d + a.rotated(d, k * TAU / 6.0) * (size * (0.5 if k < 6 else 1.0) / Planet.RADIUS)).normalized() * Planet.RADIUS)
		lo = minf(lo, e)
		hi = maxf(hi, e)
	return INF if lo < 4.0 else hi - lo


func _free(d: Vector3, size: float) -> bool:
	for w in ways:
		if absf(w.side_distance(d)) < size + 90.0:
			return false
	if not roads.points_near(d, size + 60.0, true).is_empty():
		return false
	for list: Array[Dictionary] in [towns, ruins]:
		for s in list:
			if s.dir.distance_to(d) * Planet.RADIUS < size * 2.0 + 120.0:
				return false
	return true


## Weg über ein Gitter zwischen zwei Orten: meidet Wasser und Steilhänge.
func _route(a: Vector3, b: Vector3) -> PackedVector3Array:
	var arc := a.angle_to(b)
	var n := a.cross(b).normalized()
	var long := ceili(arc * Planet.RADIUS / GRID)
	if long > 230:
		return PackedVector3Array()
	var wide := clampi(long / 3, 12, 45)
	var grid := AStarGrid2D.new()
	grid.region = Rect2i(-8, -wide, long + 17, wide * 2 + 1)
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ALWAYS
	grid.update()
	var at := func(c: Vector2) -> Vector3:
		var phi := arc * c.x / long
		return ((a.rotated(n, phi)) + n * (c.y * GRID / Planet.RADIUS)).normalized()
	var hs := {}
	for x in range(-9, long + 10):
		for y in range(-wide - 1, wide + 2):
			hs[Vector2i(x, y)] = planet.height(at.call(Vector2(x, y)) * Planet.RADIUS)
	for x in range(-8, long + 9):
		for y in range(-wide, wide + 1):
			var c := Vector2i(x, y)
			if hs[c] < 3.5:
				grid.set_point_solid(c)
				continue
			var slope := Vector2(hs[c + Vector2i.RIGHT] - hs[c + Vector2i.LEFT], hs[c + Vector2i.DOWN] - hs[c + Vector2i.UP]).length() / (GRID * 2.0)
			grid.set_point_weight_scale(c, 1.0 + slope * slope * 260.0)
	grid.set_point_solid(Vector2i(0, 0), false)
	grid.set_point_solid(Vector2i(long, 0), false)
	var ids := grid.get_id_path(Vector2i(0, 0), Vector2i(long, 0))
	if ids.is_empty():
		return PackedVector3Array()
	var pts: Array[Vector3] = []
	for c in ids:
		pts.append(at.call(Vector2(c)))
	for turn in 3:
		var next: Array[Vector3] = [pts[0]]
		for i in pts.size() - 1:
			next.append(pts[i].lerp(pts[i + 1], 0.25))
			next.append(pts[i].lerp(pts[i + 1], 0.75))
		next.append(pts[-1])
		pts = next
	# Gleichmäßige Abstände
	var out := PackedVector3Array([pts[0].normalized()])
	var rest := NODE
	for i in pts.size() - 1:
		var step := pts[i].distance_to(pts[i + 1]) * Planet.RADIUS
		var s := rest
		while s < step:
			var d := pts[i].lerp(pts[i + 1], s / step).normalized()
			if planet.height(d * Planet.RADIUS) < 1.5:
				return PackedVector3Array()
			out.append(d)
			s += NODE
		rest = s - step
	out.append(pts[-1].normalized())
	return out
