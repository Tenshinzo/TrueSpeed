class_name Places
extends Node3D
## Alles, was man in der Welt findet: Gebiete mit Namen, Rampen und Schilder.
## Modelle entstehen erst, wenn man in die Nähe kommt.

var near := 9000.0              ## bis hier entstehen Orte, siehe Graphics

const NAMES := {
	meer = ["Glass Sea", "Quiet Blue", "Mirror Lake", "Cobalt Lake", "Pearl Sea", "Deep Glow", "Shell Lake", "Wide Water", "Moon Lake"],
	gruen = ["Wind Meadows", "The Knolls", "Whisper Hills", "Swoosh Valley", "Mosslands", "Cloverland", "Tailwind", "Green Expanse"],
	gold = ["Golden Steppe", "Amberland", "Honey Fields", "Wide Grain", "Lion's Back", "Saffron Land"],
	heide = ["Violet Heath", "Lilac Land", "Purple Hills", "Twilight Heath", "Lavender Hollow", "Mallow Valley"],
	wueste = ["Ember Sands", "Sea of Dunes", "Sun Pan", "Red Expanse", "Dry Valley", "Sand's Rest", "Fata Morgana"],
	berge = ["Jagged Crest", "The Steeps", "Eagle Ridge", "Thunder Peaks", "Cloud Pass", "High Spires", "Greywatch"],
	eis = ["Frostcap", "White Peaks", "Polar Gleam", "Ice Crown", "Snowhush", "Northern Lights"],
}
const JOKES := [
	"SPEED LIMIT\\nno", "SPEED CAMERA\\ncan't keep up", "PLEASE DO NOT\\nBRAKE", "WATER AHEAD\\njust go faster",
	"CAUTION\\nthat was a corner", "YOU WERE\\nJUST HERE", "REST AREA\\nin 0.3 seconds", "DEER CROSSING\\nvery brave deer",
	"SIGN\\nread it too fast?", "SCENIC VIEW\\nwas on the left", "TRAFFIC JAM\\nsince never", "DETOUR\\naround the planet",
	"ROAD\\nmissing on purpose", "SOUND BARRIER\\nplease knock", "PARKING\\nforbidden and pointless", "ALMOST HOME\\n200 km to go",
]


class Item:
	var center: PackedFloat64Array
	var dir: Vector3
	var make: Callable
	var node: Node3D


var planet: Planet
var _of_way := {}                      ## Highway -> seine Modelle
var roads: Roads
var areas: Array[Dictionary] = []      ## {name, dir}
var towns := PackedVector3Array()      ## Städte mit Auftraggeber

var _items: Array[Item] = []
var _next := 0.0
var _ramp_mat := ShaderMaterial.new()
var _gate_mat := StandardMaterial3D.new()
var _glass_mat := ShaderMaterial.new()
var _board_mat: Material
var _pole_mat: Material



func setup(p: Planet, r: Roads) -> void:
	planet = p
	roads = r
	_ramp_mat.shader = preload("res://shaders/highway.gdshader")
	_ramp_mat.set_shader_parameter("ramp", true)
	_gate_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_gate_mat.albedo_color = Color(1.0, 0.80, 0.20)
	_gate_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_glass_mat.shader = preload("res://shaders/glass.gdshader")
	# Ohne Lichtberechnung, damit die Schrift bei jedem Sonnenstand lesbar bleibt.
	var board := StandardMaterial3D.new()
	board.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	board.albedo_color = Color(0.10, 0.24, 0.52)
	_board_mat = board
	_pole_mat = MeshKit.toon(Color(0.86, 0.86, 0.90), 1.5)
	planet.shifted.connect(func(_o: Vector3) -> void:
		for it in _items:
			if it.node:
				it.node.position = _local(it.center))
	_name_areas()


func _local(c: PackedFloat64Array) -> Vector3:
	return Vector3(c[0] - planet.ox, c[1] - planet.oy, c[2] - planet.oz)


static func center_of(d: Vector3, alt := 0.0) -> PackedFloat64Array:
	var k := (Planet.RADIUS + alt) / sqrt(float(d.x) * d.x + float(d.y) * d.y + float(d.z) * d.z)
	return PackedFloat64Array([d.x * k, d.y * k, d.z * k])


func _add(d: Vector3, alt: float, make: Callable) -> void:
	_items.append(_item_at(center_of(d, alt), d, make))


## Alles rund um einen neuen Ort sofort aufbauen
func fill(up: Vector3) -> void:
	_next = 0.0
	update(up, 0.0, 1000)


## Höchstens zwei neue Modelle pro Durchgang, damit nichts ruckelt.
func update(up: Vector3, delta: float, budget := 2) -> void:
	_next -= delta
	if _next > 0.0:
		return
	_next = 0.12
	roads.update(up)
	for it in _items:
		var d := it.dir.angle_to(up) * Planet.RADIUS
		if it.node and d > near * 1.22:
			it.node.queue_free()
			it.node = null
		elif not it.node and d < near and budget > 0:
			budget -= 1
			it.node = it.make.call(it.center)
			it.node.position = _local(it.center)
			add_child(it.node)


# --- Gebiete ------------------------------------------------------------------

func _name_areas() -> void:
	var used := {}
	const COUNT := 44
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
	var dry := 0.0
	for k in 24:
		var side := d.cross(Vector3(0.31, 0.87, 0.12)).normalized().rotated(d, k * 2.4)
		var q := (d + side * 0.12 * sqrt((k + 0.5) / 24.0)).normalized() * Planet.RADIUS
		var h := planet.height(q)
		wet += int(h < 0.0)
		high += maxf(h, 0.0)
		bio += planet.biome(q)
		dry += planet.desert(q)
	if wet > 12:
		return "meer"
	if high / maxf(24 - wet, 1.0) > 210.0:
		return "berge"
	if dry > 12.0:
		return "wueste"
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


# --- Highways -------------------------------------------------------------------

## Rampen und Schilder einer neu gebauten Strecke
func add_way(way: Highway, names: PackedStringArray, builders: String) -> void:
	var first := _items.size()
	_put_ramps(way, names, builders)
	_put_signs(way, names)
	_of_way[way] = _items.slice(first)


func remove_way(way: Highway) -> void:
	for it: Item in _of_way.get(way, []):
		if it.node:
			it.node.queue_free()
		_items.erase(it)
	_of_way.erase(way)


# --- Rampen ---------------------------------------------------------------------

func _item_at(center: PackedFloat64Array, d: Vector3, make: Callable) -> Item:
	var it := Item.new()
	it.dir = d
	it.center = center
	it.make = make
	return it


func _put_ramps(way: Highway, names: PackedStringArray, builders: String) -> void:
	for r in way.ramps:
		_add(r.middle, r.alts[r.alts.size() / 2], _make_ramp.bind(r))
		if r.from_way:
			r.title = "Exit  " + names[1 if r.from_dir > 0.0 else 0]
			# Ankündigung und Tafel direkt an der Abfahrt
			for m: float in [1600.0, 60.0]:
				var phi := way.walk(r.from_phi, -m * r.from_dir)
				var text := r.title.replace("  ", "\n") + ("\n1.6 km" if m > 100.0 else "")
				_add(way.beside(phi, r.from_dir, 6.0), way.alt_at(phi), _make_hanging.bind(way.heading(phi, r.from_dir), text, "", Vector2(11.0, 4.6), 13.4))
		else:
			r.title = "%s  %s" % [way.title, names[1 if r.to_dir > 0.0 else 0]]
			var f := r.along(0.0)
			var d := r.dirs[0]
			_road_sign(d + f.cross(d) * ((r.flare + 12.0) / Planet.RADIUS), r.alts[0], f, r.title.replace("  ", "\nto "))
			if builders:
				_road_sign(d - f.cross(d) * ((r.flare + 12.0) / Planet.RADIUS), r.alts[0], f, "Built by\n" + builders)


func _make_ramp(center: PackedFloat64Array, r: Ramp) -> Node3D:
	var node := MeshInstance3D.new()
	node.mesh = r.mesh(center)
	node.material_override = _ramp_mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var glass := MeshInstance3D.new()
	glass.mesh = r.glass(center)
	glass.material_override = _glass_mat
	glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(glass)
	if not r.from_way:
		var gate := MeshInstance3D.new()
		gate.mesh = r.gate(center)
		gate.material_override = _gate_mat
		node.add_child(gate)
	var cv := Vector3(center[0], center[1], center[2])
	for i in range(3, r.dirs.size(), 5):
		var up := r.dirs[i]
		var low := planet.height(up * Planet.RADIUS) - 3.0
		var top := r.alts[i] - 0.9
		if top - low < 6.0:
			continue
		var pole := MeshInstance3D.new()
		var m := CylinderMesh.new()
		m.top_radius = 0.9
		m.bottom_radius = 1.3
		m.height = top - low
		m.radial_segments = 10
		m.material = _pole_mat
		pole.mesh = m
		pole.basis = Basis(Quaternion(Vector3.UP, up))
		pole.position = (up * Planet.RADIUS - cv) + up * (low + top) * 0.5
		pole.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.add_child(pole)
	return node


func _road_sign(d: Vector3, alt: float, f: Vector3, text: String) -> void:
	_add(d.normalized(), alt, _make_road_sign.bind(f, text))


## Leuchtender Ring am Boden mit einer Tafel dahinter
func add_ring(d: Vector3, alt: float, reach: float, c: Color, f: Vector3, text: String) -> void:
	_add(d, alt, func(_center: PackedFloat64Array) -> Node3D:
		var n := Node3D.new()
		n.basis = Basis(f.cross(d), d, -f)
		n.add_child(Camps.ring(planet, n.basis, d, alt, reach, c))
		# Niedriger Lichtvorhang, damit man den Ring auch hinter hohem Gras sieht
		var veil := CylinderMesh.new()
		veil.top_radius = reach
		veil.bottom_radius = reach
		veil.height = 7.0
		veil.cap_top = false
		veil.cap_bottom = false
		veil.material = Duo._glow(c, 0.22)
		var m := MeshInstance3D.new()
		m.mesh = veil
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.add_child(m)
		return n)
	_road_sign(d + (f.cross(d) * (reach + 10.0)) / Planet.RADIUS, planet.height((d + (f.cross(d) * (reach + 10.0)) / Planet.RADIUS).normalized() * Planet.RADIUS), f, text)


## Tafel rechts neben der Fahrbahn
func _make_road_sign(center: PackedFloat64Array, f: Vector3, text: String) -> Node3D:
	var up := Vector3(center[0], center[1], center[2]).normalized()
	var node := Node3D.new()
	node.basis = Basis.looking_at((f - up * f.dot(up)).normalized(), up)
	for s: float in [-1.0, 1.0]:
		_box(node, Vector3(0.5, 40.0, 0.5), Vector3(s * 5.5, -12.0, 0), _pole_mat)
	_panel(node, Vector2(16.0, 7.0), 8.5, text, "")
	return node


# --- Schilder -------------------------------------------------------------------

func _put_signs(way: Highway, names: PackedStringArray) -> void:
	var km := way.length() / 1000.0
	var count := maxi(1, roundi(km / 6.0))
	for i in count:
		var part := (i + 0.5) / count
		var phi := lerpf(way.lo, way.hi, part) * TAU / Highway.SAMPLES
		_add(way.dir_at(phi), way.alt_at(phi), _make_hanging.bind(way.heading(phi, 1.0),
			"%s  %d km" % [names[1], maxi(1, roundi(km * (1.0 - part)))], "%s  %d km" % [names[0], maxi(1, roundi(km * part))], Vector2(20.0, 5.0), 15.6))
	count = maxi(1, roundi(km / 7.0))
	for i in count:
		var phi := lerpf(way.lo, way.hi, (i + 0.8) / (count + 0.5)) * TAU / Highway.SAMPLES
		var d := way.dir_at(phi)
		var f := way.heading(phi, 1.0)
		var side := f.cross(d) * (1.0 if i % 2 == 0 else -1.0)
		var text: String = JOKES[(i * 7 + way.from + way.to) % JOKES.size()].replace("\\n", "\n")
		# Eine Seite liest, wer mitfährt, die andere der Gegenverkehr.
		_sign(d + side * (70.0 / Planet.RADIUS), f, text, 1.3)


## Tafel unter dem Glasdach
func _make_hanging(center: PackedFloat64Array, f: Vector3, ahead: String, back: String, size: Vector2, y: float) -> Node3D:
	var up := Vector3(center[0], center[1], center[2]).normalized()
	var node := Node3D.new()
	node.basis = Basis.looking_at((f - up * f.dot(up)).normalized(), up)
	_panel(node, size, y, ahead, back)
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
		l.pixel_size = minf(size.y * 0.0084 / maxi(2, l.text.split("\n").size()), size.x * 0.92 / (longest * 52.0))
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
