extends SceneTree
## Sucht für jede Strecke aus CoursePlans den besten Platz bei ihrer Stadt.
## Nötig, wenn sich Baupläne, Städte oder die Form des Planeten ändern:
## godot --headless --path . -s tools/bake_courses.gd [-- all]

var planet := Planet.new()
var ways: Array[Highway] = []
var roads := Roads.new()
var country := Country.new()


func _initialize() -> void:
	var places := Places.new()
	country.setup(planet, places)
	planet.country = country
	roads.setup(planet, PackedVector3Array(country.towns.map(func(t: Dictionary) -> Vector3: return t.dir)))
	# Platz bleibt auch für Highways, die noch niemand gebaut hat.
	ways = roads.links
	roads.open(ways)
	var spots := {}
	var done: Array[Course] = []
	# Ohne "all" bleiben vorhandene Strecken, wo sie sind. Mit ihrer id setzt man einzelne neu.
	var old := FileAccess.open("res://assets/courses.dat", FileAccess.READ)
	var kept: Dictionary = {} if "all" in OS.get_cmdline_user_args() or not old else old.get_var()
	for id in OS.get_cmdline_user_args():
		kept.erase(id)
	var plans: Array[Dictionary] = [CoursePlans.BUNKER]
	plans.append_array(CoursePlans.ALL)
	for p in plans:
		if kept.has(p.id):
			spots[p.id] = kept[p.id]
			var c := Courses.make(p)
			c.setup(kept[p.id][0], kept[p.id][1], planet.natural)
			done.append(c)
	for p in plans:
		if kept.has(p.id):
			continue
		var best := INF
		var at := []
		var town: Vector3 = country.towns[p.town].dir if p.town >= 0 else (Vector3.UP if p.has("pole") else Vector3.DOWN)
		var frame := Country._frame(town, 0.0)
		for k in 700:
			var a := k * 2.39996
			var r := lerpf(420.0, 2600.0, fmod(k * 0.618, 1.0))
			var d := (town + (frame.x * cos(a) + frame.z * sin(a)) * (r / Planet.RADIUS)).normalized()
			var h := frame.x.rotated(town, k * 1.37)
			var c := Courses.make(p)
			if p.id == "bunker":
				# Rückwärts gerechnet: Das Ende liegt kurz vor der Basis und zeigt auf sie.
				c.dir = town
				c.ahead = h
				c.side = h.cross(town)
				c._lay_out()
				var end := c.dir_of(c.pos[-1])
				var out := (end - c.dir_of(c.pos[-9])).normalized()
				d = (town * 2.0 - out * (lerpf(260.0, 520.0, fmod(k * 0.618, 1.0)) / Planet.RADIUS) - end).normalized()
				c = Courses.make(p)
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
	if c.id == "bunker":
		# Er endet kurz vor der Basis und zeigt auf sie, sonst hält er Abstand.
		var out := c.dir_of(c.pos[-1])
		var far := out.distance_to(town) * Planet.RADIUS
		var way := (out - c.dir_of(c.pos[-20])).normalized()
		if far < 200.0 or far > 650.0 or way.dot((town - out).normalized()) < 0.8:
			return INF
	elif c.id == "base":
		# Die Strecke der Basis liegt ganz auf einer Seite, statt sie einzukreisen.
		var away := (c.dir_of(c.pos[c.pos.size() / 2]) - town).normalized()
		for i in range(0, c.pos.size(), 12):
			var d := c.dir_of(c.pos[i])
			if d.distance_to(town) * Planet.RADIUS < 330.0 or (d - town).normalized().dot(away) < 0.3:
				return INF
	var low := INF
	var top := -INF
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
		low = minf(low, h)
		top = maxf(top, h)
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
	# Viel Höhenunterschied macht aus Kurven Hänge, von denen man abrutscht.
	return sum + maxf(top - low - 40.0, 0.0) * 40.0
