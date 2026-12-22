class_name Highway
extends Node3D
## Autobahn einmal rund um den Planeten, Rechtsverkehr mit zwei Spuren je Richtung.
## Der Verlauf ist eine Formel: ein Großkreis, der seitlich in weiten Bögen schwingt.

const SAMPLES := 4000           ## alle 50 m ein Stützpunkt
const GROUP := 40
const HALF_WIDTH := 14.0
const INNER := 4.4             ## Mitte der inneren Spur, gemessen ab dem Mittelstreifen
const OUTER := 9.8
const CLEARANCE := 9.0
const OVERPASS := 45.0         ## so hoch führt der zweite Highway über den ersten

## Achsen des Großkreises: a und b liegen auf der Strecke, n steht senkrecht dazu.
var a := Vector3(1, 0, 0)
var b := Vector3(0, 0.40776, -0.91309)
var n := Vector3(0, 0.91309, 0.40776)
## Seitliche Bögen: (Stärke, Bögen pro Runde, Versatz)
var wave_1 := Vector3(0.050, 3.0, 0.0)
var wave_2 := Vector3(0.022, 7.0, 1.0)
var title := "H1"
## Ausfahrten gegen und in Zählrichtung
var exits: Array[Array] = [[], []]

var planet: Planet
var _below: Highway
var _heights := PackedFloat32Array()
var _groups: Array = []         ## [Node3D, PackedFloat64Array]


## Macht daraus eine Strecke im rechten Winkel zur anderen, mit genau zwei Kreuzungen.
func across(other: Highway) -> void:
	n = (other.a * cos(0.5) + other.b * sin(0.5)).normalized()
	a = other.n
	b = n.cross(a)
	wave_1 = Vector3(0.042, 2.0, 0.7)
	wave_2 = Vector3(0.020, 5.0, 0.0)
	title = "H2"


func sway(phi: float) -> float:
	return wave_1.x * sin(phi * wave_1.y + wave_1.z) + wave_2.x * sin(phi * wave_2.y + wave_2.z)


## Seitlicher Abstand einer Richtung zur Strecke in Metern
func side_distance(d: Vector3) -> float:
	return (asin(clampf(d.dot(n), -1.0, 1.0)) - atan(sway(phi_of(d)))) * Planet.RADIUS


func dir_at(phi: float) -> Vector3:
	return (a * cos(phi) + b * sin(phi) + n * sway(phi)).normalized()


func phi_of(d: Vector3) -> float:
	return atan2(d.dot(b), d.dot(a))


func alt_at(phi: float) -> float:
	var x := fposmod(phi / TAU, 1.0) * SAMPLES
	var i := int(x)
	var t := x - i
	# Weiche Kurve durch die Stützpunkte, damit bei Mach 4 nichts ruckelt.
	var p0 := _heights[(i + SAMPLES - 1) % SAMPLES]
	var p1 := _heights[i % SAMPLES]
	var p2 := _heights[(i + 1) % SAMPLES]
	var p3 := _heights[(i + 2) % SAMPLES]
	return cubic_interpolate(p1, p2, p0, p3, t)


func point(phi: float) -> Vector3:
	return planet.from_dir(dir_at(phi), alt_at(phi))


## Bogenlänge pro Winkel, für gleichmäßiges Tempo.
func meters_per_phi(phi: float) -> float:
	return dir_at(phi - 0.0005).distance_to(dir_at(phi + 0.0005)) * 1000.0 * Planet.RADIUS


## Fahrtrichtung, dir = 1 oder -1
func heading(phi: float, dir: float) -> Vector3:
	return (dir_at(phi + 0.0004 * dir) - dir_at(phi - 0.0004 * dir)).normalized()


## Richtung zu einem Punkt rechts neben der Mitte, aus Sicht der Fahrtrichtung
func beside(phi: float, dir: float, meters: float) -> Vector3:
	var d := dir_at(phi)
	return (d + heading(phi, dir).cross(d) * (meters / Planet.RADIUS)).normalized()


## Winkel nach einer Strecke entlang der Bahn
func walk(phi: float, meters: float) -> float:
	var n := maxi(1, ceili(absf(meters) / 200.0))
	for i in n:
		phi += meters / n / meters_per_phi(phi + meters / n * 0.5 / Planet.RADIUS)
	return phi


func setup(p: Planet, below: Highway = null) -> void:
	planet = p
	_below = below
	planet.shifted.connect(func(_o: Vector3) -> void: _place())
	var raw := PackedFloat32Array()
	for i in SAMPLES:
		var top := 0.0
		for side: float in [-14.0, 0.0, 14.0]:
			top = maxf(top, planet.height(beside(TAU * i / SAMPLES, 1.0, side) * Planet.RADIUS))
		raw.append(top)
	# Erst über alle Kuppen heben, dann stark glätten.
	var high := PackedFloat32Array()
	for i in SAMPLES:
		var m := 0.0
		for k in range(-8, 9):
			m = maxf(m, raw[(i + k + SAMPLES) % SAMPLES])
		if below:
			var d := dir_at(TAU * i / SAMPLES)
			if absf(below.side_distance(d)) < 900.0:
				m = maxf(m, below.alt_at(below.phi_of(d)) + OVERPASS)
		high.append(m + CLEARANCE)
	for turn in 3:
		var sum := 0.0
		for k in range(-6, 7):
			sum += high[(k + SAMPLES) % SAMPLES]
		var next := PackedFloat32Array()
		for i in SAMPLES:
			next.append(sum / 13.0)
			sum += high[(i + 7) % SAMPLES] - high[(i - 6 + SAMPLES) % SAMPLES]
		high = next
	# Das Glätten darf die Bahn nirgends in den Boden drücken.
	for i in SAMPLES:
		high[i] = maxf(high[i], raw[i] + 4.0)
	_heights = high
	_build()


func _build() -> void:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/highway.gdshader")
	var post := BoxMesh.new()
	post.size = Vector3(0.25, 1.3, 0.25)
	post.material = MeshKit.toon(Color(0.95, 0.95, 0.97))
	var pillar := CylinderMesh.new()
	pillar.top_radius = 1.3
	pillar.bottom_radius = 1.8
	pillar.height = 1.0
	pillar.radial_segments = 10
	pillar.rings = 0
	pillar.material = MeshKit.toon(Color(0.80, 0.80, 0.85), 1.5)
	for g in SAMPLES / GROUP:
		var mid := (g + 0.5) * GROUP / SAMPLES * TAU
		var c := dir_at(mid)
		var k := Planet.RADIUS / sqrt(float(c.x) * c.x + float(c.y) * c.y + float(c.z) * c.z)
		var center := PackedFloat64Array([c.x * k, c.y * k, c.z * k])
		var cv := Vector3(center[0], center[1], center[2])
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var posts: Array[Transform3D] = []
		var pillars: Array[Transform3D] = []
		# Querschnitt: Fahrbahn mit Kanten, in der Mitte eine niedrige Leitwand
		const PROFILE: Array[Vector2] = [Vector2(-14, -1.4), Vector2(-14, 0), Vector2(-0.45, 0), Vector2(-0.3, 0.9),
			Vector2(0.3, 0.9), Vector2(0.45, 0), Vector2(14, 0), Vector2(14, -1.4), Vector2(-14, -1.4)]
		var wide := PROFILE.size()
		for i in GROUP + 1:
			var phi := (g * GROUP + i) * TAU / SAMPLES
			var up := dir_at(phi)
			var f := heading(phi, 1.0)
			var r := f.cross(up).normalized()
			var p := (up * Planet.RADIUS - cv) + up * alt_at(phi)
			for v in PROFILE:
				st.set_normal(up)
				st.set_uv(Vector2(v.x if v.y >= 0.0 else 99.0, i * 50.0))
				st.add_vertex(p + r * v.x + up * v.y)
			if i == GROUP:
				continue
			for side: float in [-1.0, 1.0]:
				posts.append(Transform3D(Basis(r, up, r.cross(up)), p + r * side * (HALF_WIDTH - 0.35) + up * 0.65))
			# Keine Stütze mitten auf der unteren Autobahn
			if i % 2 == 0 and not (_below and absf(_below.side_distance(up)) < HALF_WIDTH + 4.0):
				var tall := alt_at(phi) - planet.height(up * Planet.RADIUS) + 2.0
				pillars.append(Transform3D(Basis(r, up * tall, r.cross(up)), p - up * (tall * 0.5 + 1.0)))
		for i in GROUP:
			for e in wide - 1:
				var q := i * wide + e
				for v: int in [q, q + wide, q + 1, q + 1, q + wide, q + wide + 1]:
					st.add_index(v)
		var node := MeshInstance3D.new()
		node.mesh = st.commit()
		node.material_override = mat
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_many(node, post, posts, 4000.0)
		_many(node, pillar, pillars, 0.0)
		add_child(node)
		_groups.append([node, center])
	_place()


func _place() -> void:
	for g: Array in _groups:
		var c: PackedFloat64Array = g[1]
		var p := Vector3(c[0] - planet.ox, c[1] - planet.oy, c[2] - planet.oz)
		g[0].position = p
		g[0].visible = p.length() < 26000.0


func _many(parent: Node3D, mesh: Mesh, places: Array[Transform3D], far: float) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = places.size()
	for i in places.size():
		mm.set_instance_transform(i, places[i])
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	node.visibility_range_end = far
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
