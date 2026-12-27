class_name Country
extends RefCounted
## Städte, Ruinen und die Landstraßen dazwischen. Die Lage kommt fertig aus assets/country.dat
## (tools/bake_country.gd), die Modelle entstehen erst in der Nähe.

const NODE := 40.0              ## Abstand der gespeicherten Straßenpunkte
const FINE := 5                 ## Zwischenschritte pro Punkt
const CHUNK := 12               ## Punkte pro Straßenstück
const TOWN_SIZE := 95.0
const RUIN_SIZE := 34.0
const ROOFS: Array[Color] = [Color(0.80, 0.38, 0.24, Mason.TILES), Color(0.27, 0.47, 0.62, Mason.TILES), Color(0.44, 0.55, 0.32, Mason.TILES), Color(0.62, 0.36, 0.44, Mason.TILES)]


class Piece:
	var dirs: PackedVector3Array    ## mit je einem Punkt Überhang vorn und hinten
	var middle: Vector3
	var reach: float


class Site:
	var dir: Vector3
	var size: float
	var solids := PackedVector4Array()   ## x, y, z auf der Kugel in Metern relativ zur Mitte, w = Radius


var planet: Planet
var towns: Array[Dictionary] = []
var ruins: Array[Dictionary] = []
var givers := PackedVector3Array()   ## je Stadt der Platz des Auftraggebers
var mason_mat := ShaderMaterial.new()
var lane_mat := ShaderMaterial.new()

var _pieces: Array[Piece] = []
var _sites: Array[Site] = []
var _jobs: Array[Dictionary] = []


func setup(p: Planet, places: Places) -> void:
	planet = p
	var noise := MeshKit.noise_texture()
	mason_mat.shader = preload("res://shaders/mason.gdshader")
	mason_mat.set_shader_parameter("noise_tex", noise)
	lane_mat.shader = preload("res://shaders/lane.gdshader")
	lane_mat.set_shader_parameter("noise_tex", noise)
	var f := FileAccess.open("res://assets/country.dat", FileAccess.READ)
	if not f:
		return
	var data: Dictionary = f.get_var()
	towns.assign(data.towns)
	ruins.assign(data.ruins)
	for l: Dictionary in data.lanes:
		_cut(l.dirs)
		_signposts(places, l)
	for piece in _pieces:
		places._add(piece.middle, planet.height(piece.middle * Planet.RADIUS), _make_lane.bind(piece))
	for i in towns.size():
		var s := _site(towns[i].dir, TOWN_SIZE)
		places._add(s.dir, planet.height(s.dir * Planet.RADIUS), _make_town.bind(s, i))
		givers.append(_giver_spot(s))
		places._add(givers[i], planet.height(givers[i] * Planet.RADIUS), _make_giver.bind(s, i))
	for i in ruins.size():
		var s := _site(ruins[i].dir, RUIN_SIZE)
		places._add(s.dir, planet.height(s.dir * Planet.RADIUS), _make_ruin.bind(s, i))


func _site(d: Vector3, size: float) -> Site:
	var s := Site.new()
	s.dir = d
	s.size = size
	_sites.append(s)
	return s


## Hält einen Platz für ein Bauwerk frei. solid = Radius als Hindernis, 0 = keins
func claim(d: Vector3, size: float, solid: float) -> void:
	var s := _site(d, size)
	if solid > 0.0:
		var p := d * planet.height(d * Planet.RADIUS)
		s.solids = PackedVector4Array([Vector4(p.x, p.y, p.z, solid)])


# --- Fragen aus anderen Teilen des Spiels --------------------------------------------

## Straßenpunkte rund um einen Ort, etwa alle 8 m. Darf aus Threads gerufen werden.
func lanes_near(d: Vector3, radius: float) -> PackedVector3Array:
	var out := PackedVector3Array()
	for p in _pieces:
		if p.middle.distance_to(d) * Planet.RADIUS < p.reach + radius:
			for i in range(1, p.dirs.size() - 2):
				for k in FINE:
					var q := _point(p, i, float(k) / FINE)
					if q.distance_to(d) * Planet.RADIUS < radius:
						out.append(q)
	return out


## Städte und Ruinen als Kreise: xyz = Richtung, w = Radius in Metern
func sites_near(d: Vector3, radius: float) -> PackedVector4Array:
	var out := PackedVector4Array()
	for s in _sites:
		if s.dir.distance_to(d) * Planet.RADIUS < s.size + radius:
			out.append(Vector4(s.dir.x, s.dir.y, s.dir.z, s.size))
	return out


## Mauern und Häuser als Hindernisse, lokal wie Planet.obstacles_near
func solids_near(p: Vector3, radius: float) -> PackedVector4Array:
	var out := PackedVector4Array()
	var up := planet.up_at(p)
	for s in _sites:
		if s.solids.is_empty() or s.dir.distance_to(up) * Planet.RADIUS > s.size + radius:
			continue
		var c := planet.from_dir(s.dir, 0.0)
		for o in s.solids:
			var q := Vector3(o.x, o.y, o.z) + c
			if q.distance_squared_to(p) < (radius + o.w) * (radius + o.w):
				out.append(Vector4(q.x, q.y, q.z, o.w))
	return out


# --- Landstraßen ---------------------------------------------------------------------

func _cut(dirs: PackedVector3Array) -> void:
	var n := dirs.size()
	for from in range(0, n - 1, CHUNK):
		var to := mini(from + CHUNK, n - 1)
		var p := Piece.new()
		p.dirs.append(dirs[from - 1] if from > 0 else dirs[0] * 2.0 - dirs[1])
		for i in range(from, to + 1):
			p.dirs.append(dirs[i])
		p.dirs.append(dirs[to + 1] if to + 1 < n else dirs[n - 1] * 2.0 - dirs[n - 2])
		p.middle = dirs[(from + to) / 2]
		for d in p.dirs:
			p.reach = maxf(p.reach, d.distance_to(p.middle) * Planet.RADIUS)
		_pieces.append(p)


static func _point(p: Piece, i: int, t: float) -> Vector3:
	return p.dirs[i].cubic_interpolate(p.dirs[i + 1], p.dirs[i - 1], p.dirs[i + 2], t).normalized()


func _make_lane(center: PackedFloat64Array, p: Piece) -> Node3D:
	var cv := Vector3(center[0], center[1], center[2])
	var line := PackedVector3Array()
	for i in range(1, p.dirs.size() - 2):
		for k in FINE:
			line.append(_point(p, i, float(k) / FINE))
	line.append(p.dirs[-2])
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var last := line.size() - 1
	for i in line.size():
		var up := line[i]
		# An den Stückenden zählt der Nachbarpunkt, sonst klafft in Kurven ein Spalt.
		var ahead := line[i + 1] if i < last else _ahead(p)
		var back := line[i - 1] if i > 0 else _behind(p)
		var side := (ahead - back).cross(up).normalized()
		for x: float in [-3.4, -1.1, 1.1, 3.4]:
			var d := (up + side * (x / Planet.RADIUS)).normalized()
			st.set_normal(planet_normal(d))
			st.set_uv(Vector2(x, i * NODE / FINE))
			st.add_vertex((d * Planet.RADIUS - cv) + d * (planet.height(d * Planet.RADIUS) + 0.06))
	for i in last:
		for k in 3:
			var a := i * 4 + k
			for v: int in [a, a + 4, a + 1, a + 1, a + 4, a + 5]:
				st.add_index(v)
	var node := MeshInstance3D.new()
	node.mesh = st.commit()
	node.material_override = lane_mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node


static func _ahead(p: Piece) -> Vector3:
	var n := p.dirs.size()
	return p.dirs[n - 2] + (p.dirs[n - 1] - p.dirs[n - 3]) * (0.5 / FINE)


static func _behind(p: Piece) -> Vector3:
	return p.dirs[1] - (p.dirs[2] - p.dirs[0]) * (0.5 / FINE)


func planet_normal(d: Vector3) -> Vector3:
	var a := d.cross(Vector3.RIGHT if absf(d.x) < 0.8 else Vector3.UP).normalized()
	var b := d.cross(a)
	var q := d * Planet.RADIUS
	var h := planet.height(q)
	return (d * 3.0 - a * (planet.height(q + a * 3.0) - h) - b * (planet.height(q + b * 3.0) - h)).normalized()


## Holzschilder vor den Städten
func _signposts(places: Places, l: Dictionary) -> void:
	var n: int = l.dirs.size()
	for e: Array in [[l.from, l.to, 5, 6], [l.to, l.from, n - 6, n - 7]]:
		if n < 14:
			continue
		var d: Vector3 = l.dirs[e[2]]
		var out: Vector3 = (l.dirs[e[3]] - d).normalized()
		var side := out.cross(d).normalized()
		var spot := (d + side * (5.0 / Planet.RADIUS)).normalized()
		var km := maxi(1, roundi(n * NODE / 1000.0))
		places._add(spot, planet.height(spot * Planet.RADIUS), _make_signpost.bind(out, "%s\n%d km" % [towns[e[1]].name, km], str(towns[e[0]].name)))


func _make_signpost(center: PackedFloat64Array, f: Vector3, ahead: String, back: String) -> Node3D:
	var up := Vector3(center[0], center[1], center[2]).normalized()
	var m := Mason.new()
	for s: float in [-1.0, 1.0]:
		m.box(Vector3(s * 1.7, -1.0, 0), Vector3(0.24, 4.2, 0.24), Mason.TIMBER)
	m.box(Vector3(0, 1.4, 0), Vector3(4.2, 1.7, 0.2), Color(0.62, 0.43, 0.27, Mason.WOOD))
	var node := MeshInstance3D.new()
	node.mesh = m.finish(mason_mat)
	node.basis = Basis.looking_at((f - up * f.dot(up)).normalized(), up)
	for i in 2:
		var t := Label3D.new()
		t.text = ahead if i == 0 else back
		t.font_size = 72
		t.outline_size = 10
		t.outline_modulate = Color(0.24, 0.15, 0.10)
		t.modulate = Color(1.0, 0.95, 0.82)
		t.double_sided = false
		t.line_spacing = -8.0
		t.pixel_size = minf(0.0085, 3.7 / (t.text.length() * 40.0)) if i == 1 else 0.0085
		t.position = Vector3(0, 2.25, 0.13 if i == 0 else -0.13)
		t.rotation.y = 0.0 if i == 0 else PI
		node.add_child(t)
	return node


# --- Städte und Ruinen ----------------------------------------------------------------

## Setzt den Baumeister auf den Boden neben der Mitte des Ortes und merkt sich ein Hindernis.
func _put(m: Mason, s: Site, solids: Array[Vector4], frame: Basis, x: float, z: float, yaw: float, solid: float) -> void:
	var d := (s.dir + (frame.x * x + frame.z * z) / Planet.RADIUS).normalized()
	var h := planet.height(d * Planet.RADIUS)
	var mid := planet.height(s.dir * Planet.RADIUS)
	var p := (d - s.dir) * Planet.RADIUS + d * h
	var inv := frame.transposed()
	m.at = Transform3D(Basis(Vector3.UP, yaw), inv * (p - s.dir * mid))
	if solid > 0.0:
		solids.append(Vector4(p.x, p.y, p.z, solid))


static func _frame(d: Vector3, yaw: float) -> Basis:
	var a := d.cross(Vector3(0.31, 0.87, 0.12)).normalized().rotated(d, yaw)
	return Basis(a, d, a.cross(d))


## Platz am Straßenrand nahe der Stadtmitte
func _giver_spot(s: Site) -> Vector3:
	var frame := _frame(s.dir, 0.0)
	var lane := lanes_near(s.dir, 40.0)
	var best := INF
	var where := s.dir
	for r: float in [8.0, 10.0, 12.0, 14.0]:
		for k in 24:
			var a := TAU * k / 24.0
			var d := (s.dir + (frame.x * cos(a) + frame.z * sin(a)) * (r / Planet.RADIUS)).normalized()
			var gap := 9.0
			for q in lane:
				gap = minf(gap, q.distance_to(d) * Planet.RADIUS)
			var score := absf(gap - 8.0) * 3.0 + r * 0.2
			if score < best:
				best = score
				where = d
	return where


func _make_giver(_center: PackedFloat64Array, s: Site, id: int) -> Node3D:
	var node := Giver.new(id, mason_mat)
	var up := givers[id]
	# Schaut zur Straße, ohne Straße zur Stadtmitte
	var to := s.dir
	var near := INF
	for q in lanes_near(up, 30.0):
		if q.distance_to(up) < near:
			near = q.distance_to(up)
			to = q
	var f := to - up
	node.basis = Basis.looking_at(-(f - up * f.dot(up)).normalized(), up)
	return node


## Eine Stadt hat über 30 Häuser, deshalb entsteht sie nebenher in einem Thread.
func _make_town(_center: PackedFloat64Array, s: Site, id: int) -> Node3D:
	var node := MeshInstance3D.new()
	node.basis = _frame(s.dir, 0.0)
	node.visibility_range_end = 6500.0
	# Der Thread schreibt nur in "out", der Hauptthread liest es erst danach.
	var out := {}
	_jobs.append({node = weakref(node), site = s, out = out,
		task = WorkerThreadPool.add_task(_build_town.bind(s, id, out))})
	return node


## Fertige Städte einhängen, einmal pro Bild vom Spiel gerufen
func collect() -> void:
	for job: Dictionary in _jobs.duplicate():
		if not WorkerThreadPool.is_task_completed(job.task):
			continue
		WorkerThreadPool.wait_for_task_completion(job.task)
		_jobs.erase(job)
		var out: Dictionary = job.out
		job.site.solids = out.solids
		var node: MeshInstance3D = job.node.get_ref()
		if not node:
			continue
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out.arrays)
		mesh.surface_set_material(0, mason_mat)
		node.mesh = mesh
		if out.has("mill"):
			var wings := MeshInstance3D.new()
			var w := Mason.new()
			w.sails()
			wings.mesh = w.finish(mason_mat)
			wings.position = out.mill + Vector3(0, 12.4, 3.4)
			wings.visibility_range_end = 6500.0
			node.add_child(wings)
			wings.create_tween().set_loops().tween_property(wings, "rotation:z", TAU, 14.0).from(0.0)


func finish() -> void:
	for job: Dictionary in _jobs:
		WorkerThreadPool.wait_for_task_completion(job.task)
	_jobs.clear()


func _build_town(s: Site, id: int, out: Dictionary) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 900 + id
	var frame := _frame(s.dir, 0.0)
	var inv := frame.transposed()
	var solids: Array[Vector4] = []
	var lane := PackedVector2Array()
	for q in lanes_near(s.dir, TOWN_SIZE + 20.0):
		var v := inv * ((q - s.dir) * Planet.RADIUS)
		lane.append(Vector2(v.x, v.z))
	var m := Mason.new()
	var col := ROOFS[id % ROOFS.size()]
	var taken: Array[Vector3] = [Vector3(0, 0, 11.0)]
	var stand := inv * ((givers[id] - s.dir) * Planet.RADIUS)
	taken.append(Vector3(stand.x, stand.z, 4.0))
	_put(m, s, solids, frame, stand.x, stand.z, 0.0, 1.9)
	# Brunnen am Platz, Wahrzeichen daneben
	var spot := _free_spot(rng, lane, taken, 14.0, 34.0, 7.0)
	if spot != Vector2.INF:
		taken.append(Vector3(spot.x, spot.y, 7.0))
		var mill := id % 2 == 0
		_put(m, s, solids, frame, spot.x, spot.y, 0.0, 4.2)
		m.landmark(mill, col)
		if mill:
			out.mill = m.at.origin
	for k in 12:
		spot = _free_spot(rng, lane, taken, 6.0, 16.0, 2.2)
		if spot != Vector2.INF:
			taken.append(Vector3(spot.x, spot.y, 3.0))
			_put(m, s, solids, frame, spot.x, spot.y, rng.randf() * TAU, 1.6)
			m.well()
			break
	for i in 34:
		spot = _free_spot(rng, lane, taken, 14.0, TOWN_SIZE - 8.0, 7.0)
		if spot == Vector2.INF:
			continue
		taken.append(Vector3(spot.x, spot.y, 7.0))
		# Haustür zur Straße
		var to := -spot
		var near := INF
		for q in lane:
			if q.distance_to(spot) < near:
				near = q.distance_to(spot)
				to = q - spot
		_put(m, s, solids, frame, spot.x, spot.y, atan2(to.x, to.y) + rng.randf_range(-0.12, 0.12), 0.0)
		var place := m.at.origin
		var r := m.house(rng, col.lerp(ROOFS[rng.randi() % ROOFS.size()], 0.18 if rng.randf() < 0.8 else 0.8))
		var p := frame * place + s.dir * planet.height(s.dir * Planet.RADIUS)
		solids.append(Vector4(p.x, p.y, p.z, r))
	out.solids = PackedVector4Array(solids)
	out.arrays = m.arrays()


## Freier Fleck zwischen zwei Abständen von der Mitte, weg von Straße und Nachbarn
static func _free_spot(rng: RandomNumberGenerator, lane: PackedVector2Array, taken: Array[Vector3], from: float, to: float, size: float) -> Vector2:
	for t in 24:
		var p := Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf_range(from * from, to * to))
		var ok := true
		for o in taken:
			if Vector2(o.x, o.y).distance_to(p) < o.z + size - (4.0 if o.z == 11.0 else 0.0):
				ok = false
				break
		if ok:
			for q in lane:
				if q.distance_to(p) < size + 4.0:
					ok = false
					break
		if ok:
			return p
	return Vector2.INF


func _make_ruin(_center: PackedFloat64Array, s: Site, id: int) -> Node3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4400 + id
	var frame := _frame(s.dir, rng.randf() * TAU)
	var solids: Array[Vector4] = []
	var m := Mason.new()
	match id % 4:
		0:
			# Tempel: Säulenreihen auf Stufen, ein Teil steht noch unter dem Gebälk
			_put(m, s, solids, frame, 0, 0, 0, 0.0)
			for k in 3:
				m.box(Vector3(0, -4.0, 0), Vector3(19.0 - k * 1.6, 4.0 + (k + 1) * 0.42, 33.0 - k * 1.6), Mason.PALE)
			for x: float in [-6.5, 6.5]:
				for i in 6:
					var z := (i - 2.5) * 5.4
					var broken := rng.randf() < 0.42
					_put(m, s, solids, frame, x, z, 0, 1.1)
					m.at.origin.y = 1.0
					m.column(rng.randf_range(1.5, 5.0) if broken else 7.5, broken)
			_put(m, s, solids, frame, -6.5, 0, 0, 0.0)
			m.at.origin.y = 1.0
			m.box(Vector3(0, 8.7, -8.1), Vector3(1.8, 1.1, 12.5), Mason.GREY)
			m.at = Transform3D(Basis(Vector3.UP, 0.4), Vector3(1.0, 1.2, 4.0))
			m.box(Vector3.ZERO, Vector3(1.8, 1.1, 7.0), Mason.GREY)
		1:
			# Burgrest: Mauern um einen Hof und ein Turmstumpf
			for i in 5:
				var a := TAU * i / 6.0
				var x := cos(a) * 17.0
				var z := sin(a) * 17.0
				_put(m, s, solids, frame, x, z, PI * 0.5 - a, 0.0)
				m.wall(rng, 15.5, 7.5)
				for e: float in [-5.0, 0.0, 5.0]:
					var t := m.at
					_put(m, s, solids, frame, x - sin(a) * e, z + cos(a) * e, 0, 2.6)
					m.at = t
			_put(m, s, solids, frame, cos(-PI / 3.0) * 17.0, sin(-PI / 3.0) * 17.0, 0, 4.6)
			m.cylinder(Vector3(0, -4, 0), 4.6, 4.0, 16.0, Mason.GREY, 14)
			for i in 8:
				var a := TAU * i / 14.0
				m.box(Vector3(cos(a) * 3.5, 12.0, sin(a) * 3.5), Vector3(1.1, rng.randf_range(0.8, 4.5), 1.7), Mason.GREY, -a)
		2:
			# Bogenreihe eines alten Aquädukts
			for i in 5:
				if i == 3:
					continue
				_put(m, s, solids, frame, (i - 2) * 10.0, 0, 0, 0.0)
				m.at.origin.y = minf(m.at.origin.y, 1.0)
				m.arch(10.0, 9.0)
				if i < 3:
					m.box(Vector3(0, 15.2, 0), Vector3(10.0, 1.8, 2.4), Mason.PALE)
				for e: float in [-5.0, 5.0]:
					var t := m.at
					_put(m, s, solids, frame, (i - 2) * 10.0 + e, 0, 0, 1.3)
					m.at = t
		3:
			# Steinkreis um einen Altar
			for i in 9:
				var a := TAU * i / 9.0
				_put(m, s, solids, frame, cos(a) * 13.0, sin(a) * 13.0, -a, 1.5)
				m.at.basis = m.at.basis * Basis(Vector3.BACK, rng.randf_range(-0.14, 0.14))
				m.box(Vector3(0, -2.5, 0), Vector3(1.5, rng.randf_range(5.0, 9.5), 2.6), Mason.GREY, 0.0, 0.3)
			_put(m, s, solids, frame, 0, 0, 0.3, 2.4)
			m.cylinder(Vector3(0, -3, 0), 6.0, 5.6, 3.4, Mason.PALE, 16)
			m.box(Vector3(0, 0.4, 0), Vector3(3.4, 1.3, 1.9), Mason.GREY)
	# Herabgefallene Blöcke
	for i in 14:
		_put(m, s, solids, frame, rng.randf_range(-24, 24), rng.randf_range(-24, 24), rng.randf() * TAU, 0.0)
		m.at.basis = m.at.basis * Basis(Vector3.RIGHT, rng.randf_range(-0.5, 0.5))
		var k := rng.randf_range(0.7, 1.7)
		m.box(Vector3(0, -0.4, 0), Vector3(k * 1.4, k, k), Mason.GREY)
	s.solids = PackedVector4Array(solids)
	var node := MeshInstance3D.new()
	node.mesh = m.finish(mason_mat)
	node.basis = frame
	node.visibility_range_end = 5000.0
	return node
