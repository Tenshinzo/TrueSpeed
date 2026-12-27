extends SceneTree
## Sucht für jede Strecke aus CoursePlans den besten Platz bei ihrer Stadt.
## Nötig, wenn sich Baupläne, Städte oder die Form des Planeten ändern:
## godot --headless --path . -s tools/bake_courses.gd

var planet := Planet.new()
var ways: Array[Highway] = [Highway.new(), Highway.new()]
var roads := Roads.new()
var country := Country.new()


func _initialize() -> void:
	ways[1].across(ways[0])
	ways[0].setup(planet, ways[1])
	ways[1].setup(planet, ways[0], true)
	roads.setup(planet, ways)
	var places := Places.new()
	places.highways = ways
	country.setup(planet, places)
	var spots := {}
	var done: Array[Course] = []
	for p: Dictionary in CoursePlans.ALL:
		var best := INF
		var at := []
		var town: Vector3 = country.towns[p.town].dir
		var frame := Country._frame(town, 0.0)
		for k in 420:
			var a := k * 2.39996
			var r := lerpf(420.0, 1900.0, fmod(k * 0.618, 1.0))
			var d := (town + (frame.x * cos(a) + frame.z * sin(a)) * (r / Planet.RADIUS)).normalized()
			var h := frame.x.rotated(town, k * 1.37)
			var c := Courses.make(p)
			c.dir = d
			c.ahead = (h - d * h.dot(d)).normalized()
			c.side = c.ahead.cross(d)
			c._lay_out()
			var cost := _cost(c, done, town, best)
			if cost < best:
				best = cost
				at = [d, c.ahead]
		if at.is_empty():
			print("%s: kein Platz" % p.id)
			continue
		spots[p.id] = at
		var c := Courses.make(p)
		c.setup(at[0], at[1], planet.natural)
		done.append(c)
		print("%s: Kosten %.0f, %.0f m, %.0f m von der Stadt, Höhe %.0f bis %.0f" % [p.id, best, c.length,
			at[0].distance_to(town) * Planet.RADIUS, c.lowest, Array(c.alt).max()])
	var f := FileAccess.open("res://assets/courses.dat", FileAccess.WRITE)
	f.store_var(spots)
	f.close()
	planet.free()
	places.free()
	for w in ways:
		w.free()
	quit()


func _cost(c: Course, done: Array[Course], town: Vector3, best: float) -> float:
	var sum := c.dir_of(c.pos[-1]).distance_to(town) * Planet.RADIUS * 0.15
	var last := NAN
	for i in range(0, c.pos.size(), 8):
		var d := c.dir_of(c.pos[i])
		for w in ways:
			if absf(w.side_distance(d)) < 130.0:
				return INF
		var h := planet.natural(d * Planet.RADIUS)
		if h < 5.0:
			sum += 260.0
		if not is_nan(last):
			sum += absf(h - last) * 6.0 + maxf(absf(h - last) - 6.0, 0.0) * 30.0
		last = h
		if sum > best:
			return INF
	for i in range(0, c.pos.size(), 14):
		var d := c.dir_of(c.pos[i])
		if not country.sites_near(d, 70.0).is_empty() or not roads.points_near(d, 90.0, true).is_empty():
			return INF
		for o in done:
			var near := o.locate(d)
			if near and near.over < Course.SHOULDER:
				return INF
		if not country.lanes_near(d, 30.0).is_empty():
			sum += 120.0
	return sum
