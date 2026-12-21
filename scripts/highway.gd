class_name Highway
extends Node3D
## Magnetbahn einmal rund um den Planeten. Der Verlauf ist eine Formel:
## ein Großkreis, der seitlich in weiten Bögen schwingt.

const SAMPLES := 4000           ## alle 50 m ein Stützpunkt
const GROUP := 40
const HALF_WIDTH := 9.0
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

var planet: Planet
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


func setup(p: Planet, below: Highway = null) -> void:
	planet = p
	planet.shifted.connect(func(_o: Vector3) -> void: _place())
	var raw := PackedFloat32Array()
	for i in SAMPLES:
		raw.append(maxf(planet.height(dir_at(TAU * i / SAMPLES) * Planet.RADIUS), 0.0))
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
	var ring := TorusMesh.new()
	ring.inner_radius = 13.0
	ring.outer_radius = 13.7
	ring.rings = 40
	ring.ring_segments = 6
	var rm := StandardMaterial3D.new()
	rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rm.albedo_color = Color(0.55, 0.95, 1.0)
	ring.material = rm
	for g in SAMPLES / GROUP:
		var mid := (g + 0.5) * GROUP / SAMPLES * TAU
		var c := dir_at(mid)
		var k := Planet.RADIUS / sqrt(float(c.x) * c.x + float(c.y) * c.y + float(c.z) * c.z)
		var center := PackedFloat64Array([c.x * k, c.y * k, c.z * k])
		var cv := Vector3(center[0], center[1], center[2])
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		var frames: Array[Transform3D] = []
		for i in GROUP + 1:
			var phi := (g * GROUP + i) * TAU / SAMPLES
			var up := dir_at(phi)
			var f := (dir_at(phi + 0.0004) - dir_at(phi - 0.0004)).normalized()
			var r := f.cross(up).normalized()
			var p := (up * Planet.RADIUS - cv) + up * alt_at(phi)
			for side: float in [-1.0, 1.0]:
				st.set_normal(up)
				st.set_uv(Vector2(side, i))
				st.add_vertex(p + r * side * HALF_WIDTH)
			if i % 10 == 5:
				frames.append(Transform3D(Basis(r, f, r.cross(f)), p + up * 3.0))
		var node := MeshInstance3D.new()
		node.mesh = st.commit()
		node.material_override = mat
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = ring
		mm.instance_count = frames.size()
		for i in frames.size():
			mm.set_instance_transform(i, frames[i])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.add_child(mmi)
		add_child(node)
		_groups.append([node, center])
	_place()


func _place() -> void:
	for g: Array in _groups:
		var c: PackedFloat64Array = g[1]
		var p := Vector3(c[0] - planet.ox, c[1] - planet.oy, c[2] - planet.oz)
		g[0].position = p
		g[0].visible = p.length() < 26000.0
