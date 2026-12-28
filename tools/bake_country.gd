extends SceneTree
## Sucht Plätze für Städte und Ruinen und legt die Landstraßen dazwischen.
## Nötig, wenn sich die Form des Planeten ändert. Stonebridge bleibt, wo es ist, denn dorthin führt die erste
## Reise vom Nordpol. Alle anderen Städte liegen so weit auseinander, wie es der Planet hergibt.
## Danach tools/bake_courses.gd -- all laufen lassen:
## godot --headless --path . -s tools/bake_country.gd

const NAMES: Array[String] = ["Windford", "Mossbrook", "Highrest", "Evenglow", "Lindenwell", "Stonebridge", "Summermead", "Cranestead",
	"Silverfield", "Farview", "Wellsdale", "Eastermill", "Falconreed", "Honeyham", "Birchrest", "Mistwalk", "Pebbleport", "Starmeadow"]
const FIXED := 5                 ## Stonebridge
const BIG: Array[int] = [4, 7, 10, 17]   ## die anderen Städte mit Leuchtturm, die letzte liegt am weitesten im Süden
const LINKS: Array[Vector2i] = [Vector2i(4, 7), Vector2i(5, 7), Vector2i(7, 10), Vector2i(4, 10), Vector2i(10, 17)]   ## wie Roads.LINKS
const SOUTH := -0.66             ## Sinus der südlichsten Breite, darunter ist der Tag zu kurz
const GRID := 200.0
const NODE := 40.0

var planet := Planet.new()
var towns: Array[Dictionary] = []
var ruins: Array[Dictionary] = []


func _initialize() -> void:
	var old: Dictionary = FileAccess.open("res://assets/country.dat", FileAccess.READ).get_var()
	_spread_towns(old.towns[FIXED].dir)
	ruins.append({dir = old.ruins[0].dir})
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
	planet.free()
	quit()


## Verteilt die Städte über den ganzen Planeten: Jede wandert, bis die nächste Nachbarin möglichst weit weg ist.
func _spread_towns(first: Vector3) -> void:
	var sites := PackedVector3Array()
	for i in 900:
		var here: Array[Dictionary] = []
		_look(here, _spread(i, 900, 0.7), 2400.0, 90.0, 13.0, 50)
		if here and here[0].dir.y > SOUTH and here[0].dir.y < 0.80:
			sites.append(here[0].dir)
	var at := PackedVector3Array([first])
	while at.size() < NAMES.size():
		at.append(_loneliest(sites, at, -1))
	for round in 40:
		for i in range(1, at.size()):
			at[i] = _loneliest(sites, at, i)
	# Die vier Städte mit Leuchtturm: möglichst weit voneinander und von Stonebridge entfernt
	var best := -INF
	var four: Array[int] = []
	for a in range(1, at.size()):
		for b in range(a + 1, at.size()):
			for c in range(b + 1, at.size()):
				for d in range(c + 1, at.size()):
					var all: Array[int] = [0, a, b, c, d]
					var gap := INF
					for x in 5:
						for y in x:
							gap = minf(gap, at[all[x]].angle_to(at[all[y]]))
					if gap > best:
						best = gap
						four = [a, b, c, d]
	four.sort_custom(func(a: int, b: int) -> bool: return at[a].y > at[b].y)
	# Unter den Reihenfolgen gewinnt die mit den kürzesten Highways.
	var place := {FIXED: 0, BIG[3]: four[3]}
	var short := INF
	for k in 6:
		var rest: Array[int] = [four[0], four[1], four[2]]
		var order: Array[int] = [rest.pop_at(k % 3)]
		order.append(rest.pop_at(k / 3))
		order.append(rest[0])
		var spot := {FIXED: 0, BIG[0]: order[0], BIG[1]: order[1], BIG[2]: order[2], BIG[3]: four[3]}
		var sum := 0.0
		for l in LINKS:
			sum += at[spot[l.x]].angle_to(at[spot[l.y]])
		if sum < short:
			short = sum
			place = spot
	# Die Geschichten einiger Orte brauchen die passende Gegend.
	var free: Array[int] = []
	for i in at.size():
		if i not in place.values():
			free.append(i)
	for wish: Array in [[8, func(d: Vector3) -> float: return planet.desert(d * Planet.RADIUS)], [16, _shore],
			[2, func(d: Vector3) -> float: return planet.height(d * Planet.RADIUS)]]:
		free.sort_custom(func(a: int, b: int) -> bool: return wish[1].call(at[a]) > wish[1].call(at[b]))
		place[wish[0]] = free.pop_front()
	free.sort_custom(func(a: int, b: int) -> bool: return at[a].y > at[b].y)
	for i in NAMES.size():
		if not place.has(i):
			place[i] = free.pop_front()
		towns.append({dir = at[place[i]]})
	print("Leuchttürme mindestens %.0f km auseinander, Highways zusammen %.0f km" % [best * Planet.RADIUS / 1000.0, short * Planet.RADIUS / 1000.0])


## Platz, dessen nächste Stadt am weitesten weg ist. skip = diese Stadt zählt nicht, sie zieht gerade um
func _loneliest(sites: PackedVector3Array, at: PackedVector3Array, skip: int) -> Vector3:
	var best := -INF
	var where := at[skip] if skip >= 0 else sites[0]
	for d in sites:
		var gap := INF
		for i in at.size():
			if i != skip:
				gap = minf(gap, d.distance_to(at[i]))
		if gap > best:
			best = gap
			where = d
	return where


## Anteil Wasser in drei Kilometern Umkreis
func _shore(d: Vector3) -> float:
	var a := d.cross(Vector3(0.31, 0.87, 0.12)).normalized()
	var wet := 0.0
	for k in 40:
		wet += float(planet.height((d + a.rotated(d, k * 2.39996) * (3000.0 * sqrt((k + 0.5) / 40.0) / Planet.RADIUS)).normalized() * Planet.RADIUS) < 0.0)
	return wet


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
	if long > 280:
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
