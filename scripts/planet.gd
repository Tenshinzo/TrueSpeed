class_name Planet
extends Node3D
## Ein echter, runder Planet mit 200 km Umfang.
##
## Rechnen: Alle Positionen im Spiel sind lokal zu einem Ursprung (ox, oy, oz), der
## mit der Figur mitwandert. Nur der Ursprung selbst liegt in genauen 64-Bit-Zahlen.
## So bleibt alles auch 32 km vom Planetenmittelpunkt entfernt zitterfrei.
##
## Boden: height() ist eine reine Funktion, es gibt keine Physik-Kollisionen.
## Anzeige: Würfelkugel aus Kacheln, die sich in der Nähe immer feiner teilen.

signal shifted(offset: Vector3)
signal ways_open                       ## neue Highways gelten ab jetzt

const RADIUS := 200000.0 / TAU
const FACE_EDGE := RADIUS * PI * 0.5
const CELLS := 32
const ROOT_DEPTH := 2
const TREE_DEPTH := 7       ## Baumfelder: rund 390 m Kantenlänge
const GRASS_DEPTH := 11     ## Grasfelder: rund 24 m Kantenlänge
const GRASS := 0
const TREES := 1

const PASSES: Array[Vector3] = [Vector3(-0.9502, -0.1616, 0.2664), Vector3(0.0620, 0.8960, 0.4397), Vector3(0.4301, 0.0642, 0.9005),
	Vector3(0.2465, -0.9649, 0.0904), Vector3(-0.1287, 0.9712, 0.2004)]

const BASE: Array[Vector3] = [Vector3.RIGHT, Vector3.LEFT, Vector3.UP, Vector3.DOWN, Vector3.BACK, Vector3.FORWARD]
const AXIS_U: Array[Vector3] = [Vector3.UP, Vector3.BACK, Vector3.BACK, Vector3.RIGHT, Vector3.RIGHT, Vector3.UP]
const AXIS_V: Array[Vector3] = [Vector3.BACK, Vector3.UP, Vector3.RIGHT, Vector3.BACK, Vector3.UP, Vector3.RIGHT]


class Tile:
	var node: MeshInstance3D
	var dir: Vector3
	var center: PackedFloat64Array
	var size: float
	var used := 0.0
	var shown := false
	var stale := false           ## neuer Highway in der Nähe, wird im Hintergrund ersetzt


class Field:
	var node: Node3D
	var center: PackedFloat64Array
	var trees: PackedVector4Array
	var parts: Array = []         ## [MultiMesh, Art]
	var near := false


var ox := 0.0
var oy := RADIUS
var oz := 0.0
var split := 1.9            ## wie früh sich Kacheln teilen, siehe Graphics
var sight := 10000.0        ## Boden dahinter liegt ganz im Dunst
var tree_radius := 4        ## in Feldern
var grass_radius := 5
var grass_density := 1.0

var _continent := FastNoiseLite.new()
var _mountain := FastNoiseLite.new()
var _hill := FastNoiseLite.new()
var _small := FastNoiseLite.new()
var _biome := FastNoiseLite.new()
var _region := FastNoiseLite.new()
var _crag := FastNoiseLite.new()
var _canyon := FastNoiseLite.new()
var highways: Array[Highway] = []       ## dort wächst nichts
var roads: Roads

var country: Country
var courses: Courses
var _next_ways: Array[Highway] = []
var _altered: Array[Highway] = []
var _swap := false
var _tiles := {}
var _fields: Array[Dictionary] = [{}, {}]
var _pending := {}
var _wanted: Array = []
var _results: Array = []
var _mutex := Mutex.new()
var _indices := PackedInt32Array()
var _clock := 0.0
var _next_scan := 0.0
var _show := {}
var _p := Vector3.ZERO
var _ahead := Vector3.ZERO
var _max_depth := 9
var _max_tasks := 4
var _submerged := false
var ground_material: ShaderMaterial
var _sea_face := -1
var _sea_at := Vector3.ZERO
var cut_material: ShaderMaterial     ## lässt den Boden dort weg, wo eine Autobahnröhre hindurchführt
var grass_material: ShaderMaterial
var _tree_meshes: Array = []        ## nahe und ferne Fassung aller Bäume
var _tufts: Array[Mesh] = []         ## nahe und ferne Fassung des Grases


func _init() -> void:
	_setup_noise(_continent, 4, 1.0 / 42000.0)
	_setup_noise(_region, 91, 1.0 / 30000.0)
	_setup_noise(_mountain, 17, 1.0 / 7500.0)
	_setup_noise(_crag, 53, 1.0 / 1700.0)
	_setup_noise(_canyon, 29, 1.0 / 5200.0)
	_setup_noise(_hill, 23, 1.0 / 2600.0)
	_setup_noise(_small, 37, 1.0 / 500.0)
	_setup_noise(_biome, 71, 1.0 / 38000.0)
	_indices = _make_indices()
	_max_tasks = clampi(OS.get_processor_count() - 2, 2, 8)


func _setup_noise(n: FastNoiseLite, s: int, f: float) -> void:
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.fractal_type = FastNoiseLite.FRACTAL_NONE
	n.seed = s
	n.frequency = f


func _ready() -> void:
	var noise := Models.noise()
	ground_material = ShaderMaterial.new()
	ground_material.shader = preload("res://shaders/ground.gdshader")
	ground_material.set_shader_parameter("noise_tex", noise)
	cut_material = ShaderMaterial.new()
	cut_material.shader = preload("res://shaders/ground_cut.gdshader")
	cut_material.set_shader_parameter("noise_tex", noise)
	# Reihenfolge wie in _build_trees: Nadelbaum, Herbstbaum, Fels, Laubbaum
	for i in 2:
		var kinds: Array[Mesh] = [Models.mesh("pine%d" % i), Models.mesh("maple%d" % i), Models.mesh("rock%d" % i), Models.mesh("tree%d" % i)]
		_tree_meshes.append(kinds)
	grass_material = ShaderMaterial.new()
	grass_material.shader = preload("res://shaders/grass.gdshader")
	for i in 2:
		var m: ArrayMesh = Models.mesh("tuft%d" % i)
		m.surface_set_material(0, grass_material)
		_tufts.append(m)


func _exit_tree() -> void:
	for id in _pending.values():
		WorkerThreadPool.wait_for_task_completion(id)
	_pending.clear()
	if country:
		country.finish()


# --- Form des Planeten ------------------------------------------------------

## Höhe über dem Meeresspiegel. q = Punkt auf der Kugel mit Radius RADIUS.
## Eine sehr grobe Karte (_region) entscheidet, ob es hier gebirgig, hügelig oder flach ist.
func height(q: Vector3) -> float:
	var h := _shape(q, true)
	return courses.bend(q, h) if courses else h


## Gelände ohne die Strecken, die darin gebaut sind
func natural(q: Vector3) -> float:
	return _shape(q, true)


## Unter Wasser stört die Meeresfläche des Bodens, dort zeichnet die Autobahn ihre eigene.
func set_submerged(on: bool) -> void:
	if on != _submerged:
		_submerged = on
		ground_material.set_shader_parameter("submerged", on)
		cut_material.set_shader_parameter("submerged", on)


## Richtungen der Wellen auf der Würfelseite unter der Kamera
func _aim_sea(up: Vector3) -> void:
	var face := _cell_of(up, 0).x
	if face == _sea_face and up.distance_to(_sea_at) < 0.002:
		return
	_sea_face = face
	_sea_at = up
	for m: ShaderMaterial in [ground_material, cut_material]:
		m.set_shader_parameter("sea_u", (AXIS_U[face] - up * AXIS_U[face].dot(up)).normalized())
		m.set_shader_parameter("sea_v", (AXIS_V[face] - up * AXIS_V[face].dot(up)).normalized())


## Gleiche Landschaft, aber ohne die Berge über den Tunneln. Danach richtet sich die Autobahn.
func road_height(q: Vector3) -> float:
	return _shape(q, false)


func _shape(q: Vector3, passes: bool) -> float:
	var c := _continent.get_noise_3dv(q) + 0.12
	var land := smoothstep(-0.25, 0.25, c)
	var region := _region.get_noise_3dv(q)
	var hill := _hill.get_noise_3dv(q)
	var small := _small.get_noise_3dv(q)
	var flat := smoothstep(0.0, -0.3, region) * land
	var h := c * 190.0 + hill * (30.0 + 45.0 * land) * (1.0 - 0.85 * flat) + small * (10.0 + 28.0 * land) * (1.0 - 0.9 * flat)
	var peaks := smoothstep(0.02, 0.38, region) * land
	if peaks > 0.0 or flat > 0.0:
		var away := _off_road(q)
		if passes and away < 1.0:
			away = maxf(away, _in_pass(q))
		if peaks > 0.0 and away > 0.0:
			# Gebirge: lange Grate, dazwischen Täler und Pässe
			var ridge := 1.0 - absf(_mountain.get_noise_3dv(q))
			var crag := 1.0 - absf(_crag.get_noise_3dv(q))
			ridge *= ridge
			h += peaks * away * ridge * (560.0 * ridge + 270.0 * crag * crag)
		elif flat > 0.0:
			var dry := flat * smoothstep(12.0, 45.0, h)
			var bed := _canyon.get_noise_3dv(q)
			# Dünen: Kämme, über die man abheben kann
			var dune := 1.0 - absf(small)
			h += dune * dune * 17.0 * dry
			# Tafelberge: auf einer Seite eine lange Rampe, auf der anderen eine Kante
			h += smoothstep(0.30, lerpf(0.40, 0.85, smoothstep(-0.25, 0.25, bed)), hill) * 60.0 * dry * away
			# Trockentäler: runde Rinnen, die sich kilometerweit schlängeln
			h -= (1.0 - smoothstep(0.02, 0.12, absf(bed))) * 40.0 * dry
	return h


## 0 im breiten Streifen um die Autobahnen, damit sie nicht über Berggipfel müssen
static func _off_road(q: Vector3) -> float:
	return smoothstep(0.085, 0.17, absf(q.y * 0.91309 + q.z * 0.40776) / RADIUS) \
		* smoothstep(0.075, 0.16, absf(q.x * 0.87758 + q.y * 0.19549 - q.z * 0.43776) / RADIUS)


## Stellen, an denen das Gebirge bis über die Autobahn reicht. Dort läuft sie als Tunnel durch den Fels.
static func _in_pass(q: Vector3) -> float:
	var most := 0.0
	for c in PASSES:
		most = maxf(most, smoothstep(7000.0, 3500.0, q.distance_to(c * RADIUS)))
	return most


func floor_height_at(q: Vector3) -> float:
	return maxf(height(q), 0.0)


## 0 = grüne Hügel, 0.5 = goldene Steppe, 1 = violette Heide
func biome(q: Vector3) -> float:
	return clampf(_biome.get_noise_3dv(q) * 0.95 + 0.5, 0.0, 1.0)


## Große Farbflächen im Boden, wiederholen sich nirgends
func _patches(q: Vector3) -> float:
	return 0.5 + _crag.get_noise_3dv(q * 1.3) * 0.30 + _small.get_noise_3dv(q * 0.9) * 0.24


## 1 = Sandwüste
func desert(q: Vector3) -> float:
	return smoothstep(-0.10, -0.22, _region.get_noise_3dv(q)) * (1.0 - smoothstep(0.74, 0.80, absf(q.y) / RADIUS)) * smoothstep(0.30, 0.40, biome(q))


static func face_dir(face: int, a: float, b: float) -> Vector3:
	return (BASE[face] + AXIS_U[face] * tan(a * PI * 0.25) + AXIS_V[face] * tan(b * PI * 0.25)).normalized()


# --- Lokale Koordinaten -----------------------------------------------------

func up_at(p: Vector3) -> Vector3:
	return Vector3(ox + p.x, oy + p.y, oz + p.z).normalized()


func altitude(p: Vector3) -> float:
	var x := ox + p.x
	var y := oy + p.y
	var z := oz + p.z
	return sqrt(x * x + y * y + z * z) - RADIUS


## Gleicher Ort, aber exakt in der angegebenen Höhe.
func at_altitude(p: Vector3, alt: float) -> Vector3:
	var x := ox + p.x
	var y := oy + p.y
	var z := oz + p.z
	var k := (RADIUS + alt) / sqrt(x * x + y * y + z * z)
	return Vector3(x * k - ox, y * k - oy, z * k - oz)


func from_dir(d: Vector3, alt: float) -> Vector3:
	var k := (RADIUS + alt) / sqrt(float(d.x) * d.x + float(d.y) * d.y + float(d.z) * d.z)
	return Vector3(d.x * k - ox, d.y * k - oy, d.z * k - oz)


func ground(p: Vector3) -> float:
	var q := up_at(p) * RADIUS
	if courses:
		var deck := courses.deck(q)
		if not is_nan(deck):
			return deck
	return height(q)


## Lauffläche: Land oder Wasseroberfläche.
func floor_alt(p: Vector3) -> float:
	return maxf(ground(p), 0.0)


## Bodennormale, gemessen über reach Meter in jede Richtung
func normal(p: Vector3, reach := 1.0) -> Vector3:
	var up := up_at(p)
	var a := up.cross(Vector3.RIGHT if absf(up.x) < 0.8 else Vector3.UP).normalized()
	var b := up.cross(a)
	var da := floor_alt(p + a * reach) - floor_alt(p - a * reach)
	var db := floor_alt(p + b * reach) - floor_alt(p - b * reach)
	return (up * 2.0 * reach - a * da - b * db).normalized()


## Wie normal(), aber für einen beliebigen Ort auf der Kugel
func normal_at(d: Vector3, reach: float) -> Vector3:
	var a := d.cross(Vector3.RIGHT if absf(d.x) < 0.8 else Vector3.UP).normalized()
	var b := d.cross(a)
	var q := d * RADIUS
	var da := floor_height_at(q + a * reach) - floor_height_at(q - a * reach)
	var db := floor_height_at(q + b * reach) - floor_height_at(q - b * reach)
	return (d * 2.0 * reach - a * da - b * db).normalized()


func recenter(p: Vector3) -> void:
	ox += p.x
	oy += p.y
	oz += p.z
	for t: Tile in _tiles.values():
		t.node.position = _local(t.center)
	for layer in _fields:
		for f: Field in layer.values():
			f.node.position = _local(f.center)
	shifted.emit(p)


## Setzt den Ursprung direkt an einen Ort, für Start und Neustart.
func jump_to(d: Vector3) -> void:
	recenter(from_dir(d, 0.0))


func _local(c: PackedFloat64Array) -> Vector3:
	return Vector3(c[0] - ox, c[1] - oy, c[2] - oz)


static func _center(face: int, a: float, b: float) -> PackedFloat64Array:
	var u := tan(a * PI * 0.25)
	var v := tan(b * PI * 0.25)
	var k := RADIUS / sqrt(1.0 + u * u + v * v)
	var n := BASE[face]
	var e := AXIS_U[face]
	var f := AXIS_V[face]
	return PackedFloat64Array([(n.x + e.x * u + f.x * v) * k, (n.y + e.y * u + f.y * v) * k, (n.z + e.z * u + f.z * v) * k])


# --- Nachladen --------------------------------------------------------------

static func _key(kind: int, face: int, depth: int, i: int, j: int) -> int:
	return kind | face << 2 | depth << 5 | i << 9 | j << 24


func update_around(p: Vector3, velocity: Vector3, delta: float) -> void:
	_clock += delta
	_p = p
	_ahead = p + velocity * 0.7
	_collect(8)
	if _clock >= _next_scan:
		_next_scan = _clock + 0.07
		_scan(velocity.length())
		_aim_sea(up_at(p))
	_start_tasks()


func load_all(p: Vector3) -> void:
	_p = p
	_ahead = p
	while true:
		_scan(0.0)
		if _wanted.is_empty() and _pending.is_empty():
			return
		_start_tasks()
		OS.delay_msec(1)
		_collect(1000)


## Andere Highways: Der Boden an den geänderten Strecken wird neu gebaut, sobald kein Bauauftrag mehr läuft.
func open_ways(all: Array[Highway], altered: Array[Highway]) -> void:
	_next_ways = all
	_altered.append_array(altered)
	_swap = true
	if _pending.is_empty():
		_swap_ways()


func _swap_ways() -> void:
	_swap = false
	highways = _next_ways
	if roads:
		roads.open(_next_ways)
	for way in _altered:
		for t: Tile in _tiles.values():
			t.stale = t.stale or way.close_to(t.dir, t.size * 0.75 + 30.0)
		for kind in 2:
			for key: int in _fields[kind].keys():
				var f: Field = _fields[kind][key]
				var d := Vector3(f.center[0], f.center[1], f.center[2]).normalized()
				if way.close_to(d, 600.0) or way.ramps.any(func(r: Ramp) -> bool: return r.middle.distance_to(d) * RADIUS < r.reach + 500.0):
					_drop_field(kind, f)
					_fields[kind].erase(key)
	_altered.clear()
	ways_open.emit()


func stats() -> Dictionary:
	return {tiles = _tiles.size(), shown = _show.size(), grass = _fields[GRASS].size(),
		trees = _fields[TREES].size(), wanted = _wanted.size(), pending = _pending.size()}


## Wie grob ist der Boden direkt unter der Figur? (für den Dauertest)
func depth_below(p: Vector3) -> int:
	var c := _cell_of(up_at(p), 9)
	for d in range(9, ROOT_DEPTH - 1, -1):
		var s := 9 - d
		if _show.has(_key(2, c.x, d, c.y >> s, c.z >> s)):
			return d
	return -1


func _scan(speed: float) -> void:
	_wanted.clear()
	_show.clear()
	# Bei hohem Tempo reicht gröberer Boden, dafür kommt er rechtzeitig.
	_max_depth = 9 if speed < 170.0 else (8 if speed < 520.0 else 7)
	var up := up_at(_p)
	var alt := maxf(altitude(_p), 0.0) + 20.0
	var reach := acos(RADIUS / (RADIUS + alt)) + acos(RADIUS / (RADIUS + 600.0))
	reach = minf(reach, (sight * 1.35 + alt * 4.0) / RADIUS)
	var n := 1 << ROOT_DEPTH
	for face in 6:
		for i in n:
			for j in n:
				var key := _key(2, face, ROOT_DEPTH, i, j)
				if _tiles.has(key):
					_visit(face, ROOT_DEPTH, i, j)
				else:
					_want(key, face, ROOT_DEPTH, i, j, 0.0)
	for key: int in _tiles.keys():
		var t: Tile = _tiles[key]
		var on := _show.has(key) and up.angle_to(t.dir) < reach + t.size / RADIUS
		if on != t.shown:
			t.shown = on
			t.node.visible = on
		if t.used < _clock - 5.0 and t.size < FACE_EDGE / (1 << ROOT_DEPTH) * 0.9:
			_drop_tile(t)
			_tiles.erase(key)
	_scan_field(TREES, TREE_DEPTH, tree_radius if speed < 500.0 else maxi(tree_radius, 5), alt < 2500.0, up)
	_scan_field(GRASS, GRASS_DEPTH, grass_radius, grass_radius > 0 and speed < 190.0 and altitude(_p) - floor_alt(_p) < 100.0, up)
	_wanted.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])


func _visit(face: int, depth: int, i: int, j: int) -> void:
	var key := _key(2, face, depth, i, j)
	var t: Tile = _tiles[key]
	t.used = _clock
	if t.stale:
		_want(key, face, depth, i, j, -1.0)
	var c := t.node.position
	var d := minf(c.distance_to(_p), c.distance_to(_ahead))
	if depth < _max_depth and d < t.size * split:
		var ready := true
		for k in 4:
			var ci := i * 2 + (k & 1)
			var cj := j * 2 + (k >> 1)
			var ck := _key(2, face, depth + 1, ci, cj)
			if not _tiles.has(ck):
				ready = false
				_want(ck, face, depth + 1, ci, cj, d / t.size)
			else:
				_tiles[ck].used = _clock
		if ready:
			for k in 4:
				_visit(face, depth + 1, i * 2 + (k & 1), j * 2 + (k >> 1))
			return
	_show[key] = true


func _want(key: int, face: int, depth: int, i: int, j: int, prio: float) -> void:
	if not _pending.has(key):
		_wanted.append([prio, key, face, depth, i, j])


## Zelle (Seite, i, j), in der eine Richtung liegt.
static func _cell_of(d: Vector3, depth: int) -> Vector3i:
	var face := 0
	var best := -1.0
	for f in 6:
		var k := d.dot(BASE[f])
		if k > best:
			best = k
			face = f
	var n := 1 << depth
	var a := atan(d.dot(AXIS_U[face]) / best) * 4.0 / PI
	var b := atan(d.dot(AXIS_V[face]) / best) * 4.0 / PI
	return Vector3i(face, clampi(floori((a + 1.0) * 0.5 * n), 0, n - 1), clampi(floori((b + 1.0) * 0.5 * n), 0, n - 1))


func _scan_field(kind: int, depth: int, radius: int, on: bool, up: Vector3) -> void:
	var layer := _fields[kind]
	var size := FACE_EDGE / (1 << depth)
	# Die Feldmitten liegen auf Meereshöhe, deshalb zählt der Punkt unter der Figur.
	var foot := _p - up * altitude(_p)
	for key: int in layer.keys():
		if not on or layer[key].node.position.distance_to(foot) > (radius + 2.5) * size:
			_drop_field(kind, layer[key])
			layer.erase(key)
	if not on:
		return
	# Nur die Felder in der Nähe zeigen die feine Fassung, beim Gras rund 45 m.
	var close := size * (1.0 if kind == TREES else 1.9)
	for f: Field in layer.values():
		var near := f.node.position.distance_to(foot) < close * (1.15 if f.near else 1.0)
		if near != f.near:
			f.near = near
			for part: Array in f.parts:
				part[0].mesh = _field_mesh(kind, near, part[1])
	var c := _cell_of(up, depth)
	var n := 1 << depth
	for x in range(-radius, radius + 1):
		for y in range(-radius, radius + 1):
			var r := Vector2(x, y).length()
			if r > radius + 0.5:
				continue
			var cell := Vector3i(c.x, c.y + x, c.z + y)
			if cell.y < 0 or cell.z < 0 or cell.y >= n or cell.z >= n:
				# Über die Würfelkante hinaus: passende Zelle der Nachbarseite suchen.
				cell = _cell_of(face_dir(c.x, (cell.y + 0.5) * 2.0 / n - 1.0, (cell.z + 0.5) * 2.0 / n - 1.0), depth)
			var key := _key(kind, cell.x, depth, cell.y, cell.z)
			if not layer.has(key):
				_want(key, cell.x, depth, cell.y, cell.z, 0.3 + r * 0.4)


func _field_mesh(kind: int, near: bool, k: int) -> Mesh:
	return _tufts[0 if near else 1] if kind == GRASS else _tree_meshes[0 if near else 1][k]


func _start_tasks() -> void:
	if _swap:
		if not _pending.is_empty():
			return
		_swap_ways()
	while _pending.size() < _max_tasks and not _wanted.is_empty():
		var w: Array = _wanted.pop_back()
		var key: int = w[1]
		if _pending.has(key) or _has(key):
			continue
		match key & 3:
			2: _pending[key] = WorkerThreadPool.add_task(_build_tile.bind(key, w[2], w[3], w[4], w[5]))
			TREES: _pending[key] = WorkerThreadPool.add_task(_build_trees.bind(key, w[2], w[4], w[5]))
			GRASS: _pending[key] = WorkerThreadPool.add_task(_build_grass.bind(key, w[2], w[4], w[5]))


func _has(key: int) -> bool:
	return _tiles.has(key) and not _tiles[key].stale if key & 3 == 2 else _fields[key & 3].has(key)


func _collect(limit: int) -> void:
	for i in limit:
		_mutex.lock()
		var r: Variant = _results.pop_front()
		_mutex.unlock()
		if r == null:
			return
		WorkerThreadPool.wait_for_task_completion(_pending[r.key])
		_pending.erase(r.key)
		if r.key & 3 == 2:
			_add_tile(r)
		else:
			_add_field(r)


func _push(r: Dictionary) -> void:
	_mutex.lock()
	_results.append(r)
	_mutex.unlock()


# --- Kacheln bauen (Thread) -------------------------------------------------

func _build_tile(key: int, face: int, depth: int, i: int, j: int) -> void:
	var n := 1 << depth
	var step := 2.0 / (n * CELLS)
	var a0 := i * 2.0 / n - 1.0
	var b0 := j * 2.0 / n - 1.0
	var center := _center(face, a0 + 1.0 / n, b0 + 1.0 / n)
	var cv := Vector3(center[0], center[1], center[2])
	var w := CELLS + 3
	var pts := PackedVector3Array()
	var hs := PackedFloat32Array()
	pts.resize(w * w)
	hs.resize(w * w)
	var base := BASE[face]
	var au := AXIS_U[face]
	var av := AXIS_V[face]
	var row := PackedVector3Array()
	for x in w:
		row.append(base + au * tan((a0 + (x - 1) * step) * PI * 0.25))
	var k := 0
	var lo := INF
	var hi := -INF
	for y in w:
		var col := av * tan((b0 + (y - 1) * step) * PI * 0.25)
		for x in w:
			var q := (row[x] + col).normalized() * RADIUS
			var h := height(q)
			hs[k] = h
			pts[k] = (q - cv) + q * (maxf(h, 0.0) / RADIUS)
			lo = minf(lo, h)
			hi = maxf(hi, h)
			k += 1
	var m := CELLS + 1
	var count := m * m
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var cols := PackedColorArray()
	var total := count + 4 * m
	verts.resize(total)
	norms.resize(total)
	uvs.resize(total)
	uv2.resize(total)
	cols.resize(total)
	# Texturkoordinaten zählen über die ganze Würfelseite in Feldern der Stufe 8 (0 bis 256).
	var per := 256.0 / (n * CELLS)
	var u0 := i * 256.0 / n
	var v0 := j * 256.0 / n
	var bio := PackedFloat32Array()
	var dry := PackedFloat32Array()
	for c in 4:
		var corner := (row[1 + (c & 1) * CELLS] + av * tan((b0 + (c >> 1) * CELLS * step) * PI * 0.25)).normalized() * RADIUS
		bio.append(biome(corner))
		dry.append(desert(corner))
	for y in m:
		for x in m:
			var g := (y + 1) * w + x + 1
			var v := y * m + x
			var p := pts[g]
			verts[v] = p
			var nrm := (pts[g + 1] - pts[g - 1]).cross(pts[g + w] - pts[g - w]).normalized()
			norms[v] = nrm
			uvs[v] = Vector2(u0 + x * per, v0 + y * per)
			var up := (p + cv) / RADIUS
			uv2[v] = Vector2(hs[g], 1.0 - nrm.dot(up.normalized()))
			var fx := float(x) / CELLS
			cols[v] = Color(lerpf(lerpf(bio[0], bio[1], fx), lerpf(bio[2], bio[3], fx), float(y) / CELLS), absf(up.y),
				lerpf(lerpf(dry[0], dry[1], fx), lerpf(dry[2], dry[3], fx), float(y) / CELLS), _patches(p + cv))
	var skirt := FACE_EDGE / (n * CELLS) * 0.45 + 1.0
	for e in 4:
		for x in m:
			var src := _edge(e, x)
			var dst := count + e * m + x
			verts[dst] = verts[src] - (verts[src] + cv).normalized() * skirt
			norms[dst] = norms[src]
			uvs[dst] = uvs[src]
			uv2[dst] = uv2[src]
			cols[dst] = cols[src]
	var cut := _cut_map(verts, cv, FACE_EDGE / n)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	if not cut.is_empty():
		arrays[Mesh.ARRAY_CUSTOM0] = cut
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_TEX_UV2] = uv2
	arrays[Mesh.ARRAY_COLOR] = cols
	arrays[Mesh.ARRAY_INDEX] = _indices
	_push({key = key, center = center, size = FACE_EDGE / n, arrays = arrays})


## Lage jedes Punktes zur nächsten Autobahn (Meter seitlich, Meter über der Fahrbahn), leer wenn keine den Boden berührt
func _cut_map(verts: PackedVector3Array, cv: Vector3, size: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var mid := cv.normalized()
	var ways: Array[Highway] = []
	for way in highways:
		if way.close_to(mid, size * 0.75 + 30.0) and way.meets_ground(way.phi_of(mid), size * 0.8):
			ways.append(way)
	if ways.is_empty():
		return out
	out.resize(verts.size() * 2)
	for i in verts.size():
		var p := verts[i] + cv
		var d := p.normalized()
		var side := 9999.0
		var high := 9999.0
		for way in ways:
			var x := way.side_distance(d)
			if absf(x) < absf(side):
				side = x
				high = p.length() - RADIUS - way.alt_at(way.phi_of(d))
		out[i * 2] = side
		out[i * 2 + 1] = high
	return out


static func _edge(e: int, i: int) -> int:
	match e:
		0: return i
		1: return CELLS * (CELLS + 1) + i
		2: return i * (CELLS + 1)
	return i * (CELLS + 1) + CELLS


static func _make_indices() -> PackedInt32Array:
	var idx := PackedInt32Array()
	var m := CELLS + 1
	for y in CELLS:
		for x in CELLS:
			var a := y * m + x
			var b := a + m
			idx.append_array([a, b, a + 1, a + 1, b, b + 1])
	for e in 4:
		for x in CELLS:
			var a := _edge(e, x)
			var b := _edge(e, x + 1)
			var c := m * m + e * m + x
			idx.append_array([a, b, c, b, c + 1, c, a, c, b, b, c, c + 1])
	return idx


func _build_trees(key: int, face: int, i: int, j: int) -> void:
	var n := 1 << TREE_DEPTH
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(key)
	var a0 := i * 2.0 / n - 1.0
	var b0 := j * 2.0 / n - 1.0
	var center := _center(face, a0 + 1.0 / n, b0 + 1.0 / n)
	var cv := Vector3(center[0], center[1], center[2])
	var bufs: Array[PackedFloat32Array] = [PackedFloat32Array(), PackedFloat32Array(), PackedFloat32Array(), PackedFloat32Array()]
	var trees := PackedVector4Array()
	var density := clampf(_hill.get_noise_3dv(cv * 1.7) * 0.9 + 0.12, 0.03, 0.75)
	var bio := biome(cv)
	density = lerpf(density, 0.0, desert(cv))
	var clear := _roads_near(cv, 420.0, true)
	for t in 170:
		var q := face_dir(face, a0 + rng.randf() * 2.0 / n, b0 + rng.randf() * 2.0 / n) * RADIUS
		var roll := rng.randf()
		var s := rng.randf_range(0.8, 1.7)
		var yaw := rng.randf() * TAU
		if roll > 0.05 + density:
			continue
		if _on_road(q, clear, 26.0, 18.0) or courses and (courses.covers(q, 14.0) or courses.roofed(q)):
			continue
		var h := height(q)
		var kind := 2
		if roll >= 0.05:
			var high := h + rng.randf_range(-45.0, 45.0) > 130.0
			kind = 0 if high or rng.randf() < 0.12 else (3 if bio < 0.42 else 1)
		if h < 3.0 or h > 330.0:
			continue
		var tint := rng.randf_range(0.85, 1.12)
		var c := Color(tint, tint, tint)
		if kind == 1 and bio > 0.66:
			c = Color(tint * 0.9, tint * 0.75, tint * 1.25)
		var p := (q - cv) + q * (h / RADIUS)
		_append_instance(bufs[kind], p - q / RADIUS * 0.2, q / RADIUS, yaw, s, c)
		trees.append(Vector4(p.x, p.y, p.z, 1.6 * s if kind == 2 else 0.6 * s))
	_push({key = key, center = center, bufs = bufs, trees = trees})


func _build_grass(key: int, face: int, i: int, j: int) -> void:
	var n := 1 << GRASS_DEPTH
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(key)
	var a0 := i * 2.0 / n - 1.0
	var b0 := j * 2.0 / n - 1.0
	var center := _center(face, a0 + 1.0 / n, b0 + 1.0 / n)
	var cv := Vector3(center[0], center[1], center[2])
	var buf := PackedFloat32Array()
	if desert(cv) > 0.5:
		_push({key = key, center = center, bufs = [buf], trees = PackedVector4Array()})
		return
	var col := grass_color(biome(cv))
	var clear := _roads_near(cv, 60.0, false)
	for t in 420:
		var q := face_dir(face, a0 + rng.randf() * 2.0 / n, b0 + rng.randf() * 2.0 / n) * RADIUS
		var h := height(q)
		# Im Schnee wächst nichts, gleiche Grenze wie in ground.gdshaderinc
		if h < 2.5 or h + smoothstep(0.82, 0.97, absf(q.y) / RADIUS) * 420.0 > 400.0 or _on_road(q, clear, 0.0, 8.0) or _in_tunnel(q, h, clear) or courses and (courses.covers(q, 0.5) or courses.roofed(q)):
			continue
		# Gleiche Farbflächen wie der Boden darunter
		var patch := smoothstep(0.34, 0.64, _patches(q))
		var c := col.darkened(0.16).lerp(col.lightened(0.16), patch).lerp(col.lightened(0.3), rng.randf() * 0.5)
		var s := rng.randf_range(0.4, 0.95)
		if rng.randf() < 0.06:
			c = [Color(1.0, 0.86, 0.4), Color(1.0, 0.6, 0.55), Color(0.95, 0.93, 1.0)][rng.randi() % 3]
			s *= 0.8
		_append_instance(buf, (q - cv) + q * ((h - 0.05) / RADIUS), q / RADIUS, rng.randf() * TAU, s, c)
	_push({key = key, center = center, bufs = [buf], trees = PackedVector4Array()})


## Autobahnen und Rampen in der Umgebung eines Feldes
func _roads_near(cv: Vector3, radius: float, trees: bool) -> Dictionary:
	var d := cv.normalized()
	var ways: Array[Highway] = []
	for way in highways:
		if way.close_to(d, radius):
			ways.append(way)
	return {ways = ways, points = roads.points_near(d, radius, trees) if roads else PackedVector3Array(),
		lanes = country.lanes_near(d, radius) if country else PackedVector3Array(),
		sites = country.sites_near(d, radius) if country else PackedVector4Array()}


static func _on_road(q: Vector3, clear: Dictionary, wide: float, narrow: float) -> bool:
	var d := q / RADIUS
	for way: Highway in clear.ways:
		if absf(way.side_distance(d)) < wide:
			return true
	for p: Vector3 in clear.points:
		if p.distance_squared_to(d) * RADIUS * RADIUS < narrow * narrow:
			return true
	# Landstraßen sind schmaler, Bäume halten trotzdem etwas Abstand.
	var lane := 4.6 if wide <= 0.0 else 9.0
	for p: Vector3 in clear.lanes:
		if p.distance_squared_to(d) * RADIUS * RADIUS < lane * lane:
			return true
	if wide > 0.0:
		for s: Vector4 in clear.sites:
			if Vector3(s.x, s.y, s.z).distance_to(d) * RADIUS < s.w:
				return true
	return false


static func _in_tunnel(q: Vector3, h: float, clear: Dictionary) -> bool:
	for way: Highway in clear.ways:
		if absf(way.side_distance(q / RADIUS)) < 18.0 and h > way.alt_at(way.phi_of(q)) - 3.0:
			return true
	return false


static func grass_color(b: float) -> Color:
	var green := Color(0.42, 0.51, 0.21)
	var gold := Color(0.74, 0.61, 0.33)
	var heath := Color(0.55, 0.44, 0.52)
	return green.lerp(gold, smoothstep(0.35, 0.55, b)).lerp(heath, smoothstep(0.6, 0.78, b))


static func _append_instance(buf: PackedFloat32Array, p: Vector3, up: Vector3, yaw: float, s: float, c: Color) -> void:
	var b := (Basis(Quaternion(Vector3.UP, up)) if up.y > -0.9999 else Basis(Vector3.RIGHT, PI)) \
		* Basis(Vector3.UP, yaw) * Basis.from_scale(Vector3.ONE * s)
	buf.append_array([b.x.x, b.y.x, b.z.x, p.x, b.x.y, b.y.y, b.z.y, p.y, b.x.z, b.y.z, b.z.z, p.z, c.r, c.g, c.b, 1.0])


# --- Einhängen (Hauptthread) ------------------------------------------------

# Ausgediente Knoten und Netze wandern in einen Vorrat statt in den Müll. Das spart bei hohem
# Tempo hunderte Neuanlagen pro Sekunde.
var _spare_tiles: Array[MeshInstance3D] = []
var _spare_fields: Array[Array] = [[], []]


func _drop_tile(t: Tile) -> void:
	if _spare_tiles.size() > 160:
		t.node.queue_free()
		return
	t.node.visible = false
	_spare_tiles.append(t.node)


func _drop_field(kind: int, f: Field) -> void:
	if _spare_fields[kind].size() > 40:
		f.node.queue_free()
		return
	f.node.visible = false
	_spare_fields[kind].append(f.node)


## Reichweite in Metern und Dichte des Grases
func set_grass(far: float, density: float) -> void:
	grass_radius = ceili(far / (FACE_EDGE / (1 << GRASS_DEPTH)))
	grass_density = density
	grass_material.set_shader_parameter("reach", far)
	for f: Field in _fields[GRASS].values():
		for part: Array in f.parts:
			part[0].visible_instance_count = _grass_count(part[0].instance_count)


func _grass_count(all: int) -> int:
	return -1 if grass_density > 0.99 else int(all * grass_density)


func _add_tile(r: Dictionary) -> void:
	var node: MeshInstance3D = _spare_tiles.pop_back() if _spare_tiles else null
	if not node:
		node = MeshInstance3D.new()
		node.mesh = ArrayMesh.new()
		add_child(node)
	var mesh: ArrayMesh = node.mesh
	mesh.clear_surfaces()
	var cut: bool = r.arrays[Mesh.ARRAY_CUSTOM0] != null
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, r.arrays, [], {},
		Mesh.ARRAY_CUSTOM_RG_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT if cut else 0)
	mesh.surface_set_material(0, cut_material if cut else ground_material)
	var t := Tile.new()
	t.node = node
	t.size = r.size
	t.center = r.center
	t.dir = Vector3(r.center[0], r.center[1], r.center[2]).normalized()
	t.used = _clock
	t.node.visible = false
	t.node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if r.size < 250.0 \
		else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	t.node.position = _local(t.center)
	t.node.reset_physics_interpolation()
	if _tiles.has(r.key):
		t.shown = _tiles[r.key].shown
		t.node.visible = t.shown
		_drop_tile(_tiles[r.key])
	_tiles[r.key] = t


func _add_field(r: Dictionary) -> void:
	var kind: int = r.key & 3
	var f := Field.new()
	var spare: Array = _spare_fields[kind]
	f.node = spare.pop_back() if spare else null
	if f.node:
		f.node.visible = true
	else:
		f.node = Node3D.new()
		for k in r.bufs.size():
			var fresh := MultiMeshInstance3D.new()
			fresh.multimesh = MultiMesh.new()
			fresh.multimesh.transform_format = MultiMesh.TRANSFORM_3D
			fresh.multimesh.use_colors = true
			if kind == GRASS:
				fresh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			f.node.add_child(fresh)
		add_child(f.node)
	f.center = r.center
	f.trees = r.trees
	f.node.position = _local(f.center)
	for k in r.bufs.size():
		var mmi: MultiMeshInstance3D = f.node.get_child(k)
		mmi.visible = not r.bufs[k].is_empty()
		if not mmi.visible:
			continue
		var mm := mmi.multimesh
		mm.mesh = _field_mesh(kind, false, k)
		mm.visible_instance_count = -1
		mm.instance_count = r.bufs[k].size() / 16
		mm.buffer = r.bufs[k]
		if kind == GRASS:
			mm.visible_instance_count = _grass_count(mm.instance_count)
		f.parts.append([mm, k])
	_fields[kind][r.key] = f


## Bäume und Felsen im Umkreis, lokal (w = Radius).
func obstacles_near(p: Vector3, radius: float) -> PackedVector4Array:
	var out := PackedVector4Array()
	for f: Field in _fields[TREES].values():
		var o := f.node.position
		if o.distance_to(p) > 300.0 + radius:
			continue
		for t in f.trees:
			var q := Vector3(t.x, t.y, t.z) + o
			if q.distance_squared_to(p) < radius * radius:
				out.append(Vector4(q.x, q.y, q.z, t.w))
	if country:
		out.append_array(country.solids_near(p, radius))
	return out
