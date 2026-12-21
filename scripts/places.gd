class_name Places
extends Node3D
## Alles, was man in der Welt findet: Gebiete mit Namen, Pipelines und Schilder.
## Modelle entstehen erst, wenn man in die Nähe kommt.

const NEAR := 9000.0
const FAR := 11000.0
const PIPES := 80
const STUNTS := 64

const NAMES := {
	meer = ["Glasmeer", "Stilles Blau", "Spiegelsee", "Kobaltsee", "Perlenmeer", "Tiefes Leuchten", "Muschelsee", "Weites Wasser", "Mondsee"],
	gruen = ["Windwiesen", "Kuppenland", "Flüsterhügel", "Sausetal", "Moosland", "Kleeland", "Rückenwind", "Grüne Weite"],
	gold = ["Goldsteppe", "Bernsteinland", "Honigfelder", "Weites Korn", "Löwenrücken", "Safranland"],
	heide = ["Violetta-Heide", "Fliederland", "Purpurhügel", "Dämmerheide", "Lavendelgrund", "Malvental"],
	eis = ["Frostkappe", "Weißspitzen", "Polarglanz", "Eiskrone", "Schneestille", "Nordlicht"],
}
const JOKES := [
	"TEMPOLIMIT\\nnein", "BLITZER\\nkommt nicht hinterher", "BITTE NICHT\\nBREMSEN", "WASSER VORAUS\\neinfach schneller fahren",
	"ACHTUNG\\nKurve war gerade", "SIE WAREN\\nEBEN HIER", "RASTPLATZ\\nin 0,3 Sekunden", "WILDWECHSEL\\nsehr mutiges Wild",
	"SCHILD\\nzu schnell gelesen?", "AUSSICHTSPUNKT\\nwar links", "STAU\\nseit nie", "UMLEITUNG\\num den Planeten",
	"FAHRBAHN\\nfehlt absichtlich", "SCHALLMAUER\\nbitte anklopfen", "PARKEN\\nverboten und sinnlos", "BALD ZUHAUSE\\nnoch 200 km",
]


class Item:
	var center: PackedFloat64Array
	var dir: Vector3
	var make: Callable
	var node: Node3D


var planet: Planet
var highways: Array[Highway] = []
var pipes: Array[Pipeline] = []
var areas: Array[Dictionary] = []      ## {name, dir}
var near_pipes: Array[Pipeline] = []
var stunts: Array[Stunt] = []
var near_stunts: Array[Stunt] = []

var _items: Array[Item] = []
var _next := 0.0
var _pipe_mat := ShaderMaterial.new()
var _stunt_mat := ShaderMaterial.new()
var _board_mat: Material
var _pole_mat: Material



func setup(p: Planet, h: Array[Highway], home: Vector3, heading: Vector3) -> void:
	planet = p
	highways = h
	_pipe_mat.shader = preload("res://shaders/pipe.gdshader")
	_stunt_mat.shader = preload("res://shaders/stunt.gdshader")
	# Ohne Lichtberechnung, damit die Schrift bei jedem Sonnenstand lesbar bleibt.
	var board := StandardMaterial3D.new()
	board.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	board.albedo_color = Color(0.10, 0.24, 0.52)
	board.next_pass = MeshKit.outline(2.0)
	_board_mat = board
	_pole_mat = MeshKit.toon(Color(0.86, 0.86, 0.90), 1.5)
	planet.shifted.connect(func(_o: Vector3) -> void:
		for it in _items:
			if it.node:
				it.node.position = _local(it.center))
	_name_areas()
	_welcome(home, heading)
	_lay_stunts()
	_lay_pipes()
	_put_signs()


func _local(c: PackedFloat64Array) -> Vector3:
	return Vector3(c[0] - planet.ox, c[1] - planet.oy, c[2] - planet.oz)


static func center_of(d: Vector3, alt := 0.0) -> PackedFloat64Array:
	var k := (Planet.RADIUS + alt) / sqrt(float(d.x) * d.x + float(d.y) * d.y + float(d.z) * d.z)
	return PackedFloat64Array([d.x * k, d.y * k, d.z * k])


func _add(d: Vector3, alt: float, make: Callable) -> void:
	_items.append(_item_at(center_of(d, alt), d, make))


func update(p: Vector3, up: Vector3, delta: float) -> void:
	_next -= delta
	if _next > 0.0:
		return
	_next = 0.12
	near_pipes.clear()
	for q in pipes:
		if q.middle.angle_to(up) * Planet.RADIUS < q.reach + 700.0:
			near_pipes.append(q)
	near_stunts.clear()
	for s in stunts:
		if s.middle.angle_to(up) * Planet.RADIUS < s.reach + 700.0:
			near_stunts.append(s)
	# Höchstens zwei neue Modelle pro Durchgang, damit nichts ruckelt.
	var budget := 2
	for it in _items:
		var d := it.dir.angle_to(up) * Planet.RADIUS
		if it.node and d > FAR:
			it.node.queue_free()
			it.node = null
		elif not it.node and d < NEAR and budget > 0:
			budget -= 1
			it.node = it.make.call(it.center)
			it.node.position = _local(it.center)
			add_child(it.node)


# --- Gebiete ------------------------------------------------------------------

func _name_areas() -> void:
	var used := {}
	const COUNT := 26
	for i in COUNT:
		var y := 1.0 - 2.0 * (i + 0.5) / COUNT
		var r := sqrt(1.0 - y * y)
		var a := i * 2.39996
		var d := Vector3(cos(a) * r, y, sin(a) * r)
		var kind := _kind(d)
		var list: Array = NAMES[kind]
		var k: int = used.get(kind, 0)
		used[kind] = k + 1
		if k < list.size():
			areas.append({name = list[k], dir = d})


## Welche Landschaft überwiegt rund um einen Punkt?
func _kind(d: Vector3) -> String:
	if absf(d.y) > 0.9:
		return "eis"
	var wet := 0
	var high := 0.0
	var bio := 0.0
	for k in 24:
		var side := d.cross(Vector3(0.31, 0.87, 0.12)).normalized().rotated(d, k * 2.4)
		var q := (d + side * 0.16 * sqrt((k + 0.5) / 24.0)).normalized() * Planet.RADIUS
		var h := planet.height(q)
		wet += int(h < 0.0)
		high += maxf(h, 0.0)
		bio += planet.biome(q)
	if wet > 12:
		return "meer"
	if high / maxf(24 - wet, 1.0) > 260.0:
		return "eis"
	bio /= 24.0
	return "gruen" if bio < 0.42 else ("gold" if bio < 0.66 else "heide")


func area_at(d: Vector3) -> int:
	var best := -2.0
	var where := 0
	for i in areas.size():
		var k: float = areas[i].dir.dot(d)
		if k > best:
			best = k
			where = i
	return where


# --- Pipelines ------------------------------------------------------------------

func _lay_pipes() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2026
	for i in PIPES:
		var y := 1.0 - 2.0 * (i + 0.5) / PIPES
		var r := sqrt(1.0 - y * y)
		var a := i * 2.39996 + 1.0
		var d := Vector3(cos(a) * r, y, sin(a) * r)
		var side := d.cross(Vector3(0.2, 0.9, 0.3)).normalized().rotated(d, rng.randf() * TAU)
		_try_pipe(d, side, rng.randi() % 4, rng.randf_range(2400.0, 5200.0))


## Gleich hinter dem Start: erst ein Looping, dann eine Pipeline, dann eine Spirale in den Himmel.
func _welcome(home: Vector3, heading: Vector3) -> void:
	var f := (heading - home * heading.dot(home)).normalized()
	var ahead := func(m: float) -> Vector3: return (home * cos(m / Planet.RADIUS) + f * sin(m / Planet.RADIUS)).normalized()
	_try_stunt(ahead.call(700.0), f, Stunt.LOOPING, true)
	# Die Kurve biegt von den Highways weg, damit sich nichts kreuzt.
	var loop := stunts[-1]
	f = loop.along(loop.length)
	var start := loop.dirs[-1]
	f = (f - start * f.dot(start)).normalized()
	start = (start + f * (1500.0 / Planet.RADIUS)).normalized()
	f = (f - start * f.dot(start)).normalized()
	var kind := 1 if _room(start, f, 1) > _room(start, f, 0) else 0
	_try_pipe(start, f, kind, 2800.0, true)
	var last := pipes[-1]
	var g := last.along(last.length)
	var d := last.dirs[-1]
	_try_stunt((d + g * (3200.0 / Planet.RADIUS)).normalized(), g, Stunt.SPIRAL, true)


## Kleinster Abstand einer Pipeline zu beiden Highways
func _room(start: Vector3, heading: Vector3, kind: int) -> float:
	var q := Pipeline.new()
	q.build(planet, start, heading, kind, 2800.0)
	var least := INF
	for d in q.dirs:
		for way in highways:
			least = minf(least, absf(way.side_distance(d)))
	return least


# --- Loopings, Spiralen, Schrauben, Brücken ---------------------------------------

func _lay_stunts() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	for i in STUNTS:
		var y := 1.0 - 2.0 * (i + 0.5) / STUNTS
		var r := sqrt(1.0 - y * y)
		var a := i * 2.39996 + 4.0
		var d := Vector3(cos(a) * r, y, sin(a) * r)
		var side := d.cross(Vector3(0.4, 0.8, 0.1)).normalized().rotated(d, rng.randf() * TAU)
		var wet := planet.height((d + side * (2200.0 / Planet.RADIUS)).normalized() * Planet.RADIUS) < 0.0
		_try_stunt(d, side, Stunt.BRIDGE if wet else [0, 1, 2, 4][i % 4])


func _try_stunt(d: Vector3, heading: Vector3, kind: int, force := false) -> void:
	var h := planet.height(d.normalized() * Planet.RADIUS)
	if not force and h > 260.0:
		return
	var s := Stunt.new()
	s.build(planet, d, heading, kind)
	if not force:
		for k in range(0, s.dirs.size(), 8):
			for way in highways:
				if absf(way.side_distance(s.dirs[k])) < 120.0:
					return
	stunts.append(s)
	_items.append(_item_at(s.center, s.middle, _make_stunt.bind(s)))
	var f := s.start_heading
	var side := f.cross(d).normalized()
	_sign(d - f * (60.0 / Planet.RADIUS) - side * (46.0 / Planet.RADIUS), f,
		"%s\n%s" % [s.title.to_upper(), "Magnet hält. Versprochen." if kind != Stunt.SPIRAL else "Oben hochschalten!"], 1.0)


func _item_at(center: PackedFloat64Array, d: Vector3, make: Callable) -> Item:
	var it := Item.new()
	it.dir = d
	it.center = center
	it.make = make
	return it


func _make_stunt(_center: PackedFloat64Array, s: Stunt) -> Node3D:
	var node := MeshInstance3D.new()
	node.mesh = s.mesh()
	node.material_override = _stunt_mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var cv := Vector3(s.center[0], s.center[1], s.center[2])
	for i in range(20, s.points.size() - 10, 24):
		var d := s.dirs[i]
		if s.ups[i].dot(d) < 0.6:
			continue
		var low := planet.height(d * Planet.RADIUS) - 6.0
		var foot := (d * Planet.RADIUS - cv) + d * low
		var top := s.points[i] - s.ups[i] * 1.5
		if top.distance_to(foot) > 12.0:
			_pole(node, foot, top, d, 1.1, 1.8)
	return node


func _pole(node: Node3D, foot: Vector3, top: Vector3, up: Vector3, thin: float, thick: float) -> void:
	var pole := MeshInstance3D.new()
	var m := CylinderMesh.new()
	m.top_radius = thin
	m.bottom_radius = thick
	m.height = foot.distance_to(top)
	m.radial_segments = 12
	m.material = _pole_mat
	pole.mesh = m
	pole.basis = Basis(Quaternion(Vector3.UP, up))
	pole.position = (foot + top) * 0.5
	pole.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(pole)


func _try_pipe(d: Vector3, heading: Vector3, kind: int, meters: float, force := false) -> void:
	var h := planet.height(d.normalized() * Planet.RADIUS)
	if not force and (h < 4.0 or h > 300.0):
		return
	var q := Pipeline.new()
	q.id = pipes.size() + 1
	q.build(planet, d, heading, kind, meters if kind != 3 else 1500.0)
	if not force:
		# Nicht quer durch einen Highway bauen
		for s in q.dirs:
			for way in highways:
				if absf(way.side_distance(s)) < 120.0:
					return
	pipes.append(q)
	_add(q.middle, q.alts[q.alts.size() / 2], _make_pipe.bind(q))
	var what: String = ["Linkskurve", "Rechtskurve", "S-Kurve", "Rampe"][kind]
	var f := q.along(0.0)
	var side := f.cross(d).normalized()
	_sign(d - f * (60.0 / Planet.RADIUS) + side * (62.0 / Planet.RADIUS), f,
		"%s\n%s" % [q.title.to_upper(), what + (" mit Absprung" if kind != 3 else " voraus")], 1.0)


func _make_pipe(center: PackedFloat64Array, q: Pipeline) -> Node3D:
	var node := MeshInstance3D.new()
	node.mesh = q.mesh(center)
	node.material_override = _pipe_mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var cv := Vector3(center[0], center[1], center[2])
	# Stützen bis zum Boden
	for i in range(14, q.dirs.size(), 10):
		var up := q.dirs[i]
		var low := planet.height(up * Planet.RADIUS) - 4.0
		var top := q.alts[i] - 0.4
		if top - low < 7.0:
			continue
		var root := up * Planet.RADIUS - cv
		_pole(node, root + up * low, root + up * top, up, 3.0, 5.0)
	return node


# --- Schilder -------------------------------------------------------------------

func _put_signs() -> void:
	for way in highways:
		for i in 32:
			var phi := (i + 0.5) * TAU / 32.0
			var d := way.dir_at(phi)
			var f := (way.dir_at(phi + 0.001) - way.dir_at(phi - 0.001)).normalized()
			_add(d, way.alt_at(phi), _make_gantry.bind(f, _route_text(way, phi, 1.0), _route_text(way, phi, -1.0)))
		for i in 26:
			var phi := (i + 0.2) * TAU / 26.0
			var d := way.dir_at(phi)
			var f := (way.dir_at(phi + 0.001) - way.dir_at(phi - 0.001)).normalized()
			var side := f.cross(d) * (1.0 if i % 2 == 0 else -1.0)
			var text: String = JOKES[(i * 7 + (3 if way.title == "H2" else 0)) % JOKES.size()].replace("\\n", "\n")
			# Eine Seite liest, wer mitfährt, die andere der Gegenverkehr.
			_sign(d + side * (70.0 / Planet.RADIUS), f, text, 1.3)


## Nächste Gebiete und Kreuzungen in Fahrtrichtung
func _route_text(way: Highway, phi: float, dir: float) -> String:
	var rows: Array[String] = []
	var last := area_at(way.dir_at(phi))
	var other := highways[1] if way == highways[0] else highways[0]
	var before := other.side_distance(way.dir_at(phi))
	for k in range(1, 260):
		var at := way.dir_at(phi + dir * k * TAU / 400.0)
		var km := k * 0.5
		var a := area_at(at)
		if a != last:
			last = a
			rows.append("%s  %d km" % [areas[a].name, maxi(1, roundi(km))])
		var now := other.side_distance(at)
		if now * before < 0.0 and absf(now) < 3000.0:
			rows.append("Kreuz %s  %d km" % [other.title, maxi(1, roundi(km))])
		before = now
		if rows.size() >= 2:
			break
	return "\n".join(rows.slice(0, 2))


func _make_gantry(center: PackedFloat64Array, f: Vector3, ahead: String, back: String) -> Node3D:
	var up := Vector3(center[0], center[1], center[2]).normalized()
	var node := Node3D.new()
	node.basis = Basis.looking_at(f, up)
	for s: float in [-1.0, 1.0]:
		_box(node, Vector3(1.4, 36.0, 1.4), Vector3(s * 21.0, 14.0, 0), _pole_mat)
	_panel(node, Vector2(46.0, 15.0), 28.0, ahead, back)
	return node


func _sign(d: Vector3, f: Vector3, text: String, size: float) -> void:
	var dir := d.normalized()
	var h := planet.floor_height_at(dir * Planet.RADIUS)
	_add(dir, h, _make_sign.bind(f, text, size))


func _make_sign(center: PackedFloat64Array, f: Vector3, text: String, size: float) -> Node3D:
	var up := Vector3(center[0], center[1], center[2]).normalized()
	var node := Node3D.new()
	node.basis = Basis.looking_at((f - up * f.dot(up)).normalized(), up).scaled_local(Vector3.ONE * size)
	for s: float in [-1.0, 1.0]:
		_box(node, Vector3(0.9, 24.0, 0.9), Vector3(s * 11.0, 6.0, 0), _pole_mat)
	_panel(node, Vector2(32.0, 11.0), 21.0, text, text)
	return node


## Tafel mit Schrift auf beiden Seiten
func _panel(node: Node3D, size: Vector2, y: float, front: String, back: String) -> void:
	_box(node, Vector3(size.x, size.y, 0.8), Vector3(0, y, 0), _board_mat)
	for side in 2:
		var l := Label3D.new()
		l.text = front if side == 0 else back
		l.font_size = 96
		l.outline_size = 0
		# So groß, wie die längste Zeile auf die Tafel passt
		var longest := 1
		for row in l.text.split("\n"):
			longest = maxi(longest, row.length())
		l.pixel_size = minf(size.y * 0.0042, size.x * 0.92 / (longest * 52.0))
		l.line_spacing = -6.0
		l.modulate = Color(1.0, 0.98, 0.93)
		l.double_sided = false
		# Lange Namen verkleinern, damit sie auf die Tafel passen
		var widest := 0
		for row in l.text.split("\n"):
			widest = maxi(widest, row.length())
		l.pixel_size = minf(l.pixel_size, size.x * 0.92 / (widest * 56.0))
		l.position = Vector3(0, y, 0.45 if side == 0 else -0.45)
		l.rotation.y = 0.0 if side == 0 else PI
		node.add_child(l)


static func _box(node: Node3D, size: Vector3, p: Vector3, mat: Material) -> void:
	var m := BoxMesh.new()
	m.size = size
	m.material = mat
	var n := MeshInstance3D.new()
	n.mesh = m
	n.position = p
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(n)
