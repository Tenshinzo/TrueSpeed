class_name Highway
extends Node3D
## Autobahn von einer Stadt zur nächsten, Rechtsverkehr mit zwei Spuren je Richtung, in einer Glasröhre.
## Sie führt über Land auf Stützen, taucht unter tiefen Meeren hindurch und bohrt sich durch Berge.
## Der Verlauf ist eine Formel: ein Stück Großkreis mit einem weiten Bogen zur Seite. Gerechnet wird in
## Winkeln um den Planeten ab der ersten Stadt, befahrbar ist nur die Strecke zwischen lo und hi.

const SAMPLES := 4000           ## alle 50 m ein Stützpunkt
const GROUP := 20
const BEYOND := 90              ## so viele Stützpunkte sind hinter den Enden noch berechnet
const NOWHERE := 1.0e8
const HALF_WIDTH := 14.0
const INNER := 4.4             ## Mitte der inneren Spur, gemessen ab dem Mittelstreifen
const OUTER := 9.8
const CLEARANCE := 9.0
const TUBE := 16.0             ## Radius der Glasröhre ...
const TUBE_Y := 6.0            ## ... und ihre Mitte über der Fahrbahn
const DEEP := 40.0             ## Ab dieser Wassertiefe geht es unter dem Meer hindurch
const LOWEST := -46.0

var id := ""
var from := 0                   ## Städte im Country
var to := 0
var bow := 0.0                  ## größter Abstand vom Großkreis als Winkel
var span := 1.0                 ## Winkel zwischen den Städten
var lo := 0                     ## erster und letzter Stützpunkt
var hi := 0
var ramps: Array[Ramp] = []
var built := false
## Achsen des Großkreises: a zeigt zur ersten Stadt, b in Fahrtrichtung, n steht senkrecht dazu.
var a := Vector3(1, 0, 0)
var b := Vector3(0, 0, -1)
var n := Vector3(0, 1, 0)
var title := "H1"
## Ausfahrten gegen und in Zählrichtung
var exits: Array[Array] = [[], []]

var planet: Planet
var _trace := PackedVector3Array()
var _heights := PackedFloat32Array()
var _ground := PackedFloat32Array()     ## Boden unter jedem Stützpunkt, Berge und Meeresgrund eingeschlossen
var _open := {}                 ## Stützpunkt und Seite, an denen eine Rampe das Glas öffnet
var _beds: Array[MeshInstance3D] = []
var _bed_shown := false
var _groups: Array = []         ## [Node3D, PackedFloat64Array]


func between(start: Vector3, end: Vector3, side: float) -> void:
	a = start.normalized()
	n = a.cross(end).normalized()
	b = n.cross(a)
	span = start.angle_to(end)
	bow = side


func sway(phi: float) -> float:
	return bow * sin(PI * phi / span)


func inside(phi: float) -> bool:
	return phi * SAMPLES / TAU >= lo and phi * SAMPLES / TAU <= hi


## Seitlicher Abstand einer Richtung zur Strecke in Metern, riesig hinter den Enden
func side_distance(d: Vector3) -> float:
	var phi := phi_of(d)
	if not inside(phi):
		return NOWHERE
	return (asin(clampf(d.dot(n), -1.0, 1.0)) - atan(sway(phi))) * Planet.RADIUS


## Liegt ein Ort höchstens so weit von der gebauten Strecke, auch hinter ihren Enden?
func close_to(d: Vector3, meters: float) -> bool:
	return dir_at(clampf(phi_of(d), lo * TAU / SAMPLES, hi * TAU / SAMPLES)).distance_to(d) * Planet.RADIUS < meters


## Punkte für die Karte
func trace() -> PackedVector3Array:
	if _trace.is_empty():
		for i in range(lo, hi + 1, 8):
			_trace.append(dir_at(i * TAU / SAMPLES))
		_trace.append(dir_at(hi * TAU / SAMPLES))
	return _trace


func length() -> float:
	return (hi - lo) * TAU / SAMPLES * Planet.RADIUS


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


func setup(p: Planet) -> void:
	planet = p
	_heights.resize(SAMPLES)
	_ground.resize(SAMPLES)
	var count := ceili(span / TAU * SAMPLES) + BEYOND * 2
	hi = count - BEYOND * 2
	var raw := PackedFloat32Array()
	var high := PackedFloat32Array()
	for k in count:
		var phi := TAU * (k - BEYOND) / SAMPLES
		var top := -INF
		for side: float in [-14.0, 0.0, 14.0]:
			top = maxf(top, planet.road_height(beside(phi, 1.0, side) * Planet.RADIUS))
		raw.append(top)
		high.append(maxf(top + 4.0, LOWEST) if top < -DEEP else maxf(top, 0.0) + CLEARANCE)
	# Schmale Berge werden durchbohrt statt überquert: Was in einem Fenster von 1,8 km als Spitze herausragt, zählt nicht.
	var low := PackedFloat32Array()
	for i in count:
		var m := INF
		for k in range(-18, 19):
			m = minf(m, high[clampi(i + k, 0, count - 1)])
		low.append(m)
	for i in count:
		var m := -INF
		for k in range(-18, 19):
			m = maxf(m, low[clampi(i + k, 0, count - 1)])
		if high[i] - m > 42.0:
			high[i] = m
			raw[i] = -INF
	# Erst über alle Kuppen heben, dann stark glätten.
	var lifted := PackedFloat32Array()
	for i in count:
		var m := -INF
		for k in range(-8, 9):
			m = maxf(m, high[clampi(i + k, 0, count - 1)])
		lifted.append(m)
	high = lifted
	for turn in 3:
		var next := PackedFloat32Array()
		for i in count:
			var sum := 0.0
			for k in range(-6, 7):
				sum += high[clampi(i + k, 0, count - 1)]
			next.append(sum / 13.0)
		high = next
	# Das Glätten darf die Bahn nirgends in den Boden drücken.
	for k in count:
		var i := (k - BEYOND + SAMPLES) % SAMPLES
		_heights[i] = maxf(high[k], raw[k] + 3.0)
		_ground[i] = planet.height(dir_at(TAU * i / SAMPLES) * Planet.RADIUS)


## Legt fest, wo die Röhre beginnt und endet. Dort stehen Auf- und Abfahrt.
func limit(first: float, last: float) -> void:
	lo = floori(first / TAU * SAMPLES) - 2
	hi = ceili(last / TAU * SAMPLES) + 2


# --- Röhre --------------------------------------------------------------------------

## Berührt der Boden oder das Meer die Röhre im Umkreis?
func meets_ground(phi: float, reach: float) -> bool:
	var span := ceili(reach / 50.0) + 1
	var mid := roundi(fposmod(phi / TAU, 1.0) * SAMPLES)
	for k in range(-span, span + 1):
		var i := (mid + k + SAMPLES) % SAMPLES
		if maxf(_ground[i], 0.0) > _heights[i] - 14.0:
			return true
	return false


## Unter Wasser oder im Berg: 1 = Meer, 2 = Fels, 0 = im Freien
func surroundings(phi: float) -> int:
	var i := roundi(fposmod(phi / TAU, 1.0) * SAMPLES) % SAMPLES
	if _ground[i] > _heights[i] + 14.0:
		return 2
	return 1 if _heights[i] < -14.0 else 0


## Steckt ein Punkt in der Röhre? xyz = Richtung nach außen, w = Tiefe in Metern
func solid_at(up: Vector3, height: float) -> Vector4:
	var side := side_distance(up)
	if absf(side) > TUBE + 1.0:
		return Vector4.ZERO
	var h := height - alt_at(phi_of(up))
	if h < -1.9 or h > TUBE + TUBE_Y + 1.0:
		return Vector4.ZERO
	var away := sqrt(side * side + (h - TUBE_Y) * (h - TUBE_Y))
	var deep := TUBE + 0.4 - away
	if deep <= 0.0:
		return Vector4.ZERO
	if h + 1.9 < minf(deep, 1.5):
		return Vector4(-up.x, -up.y, -up.z, h + 1.9)
	var v := ((n - up * n.dot(up)).normalized() * side + up * (h - TUBE_Y)) / maxf(away, 0.01)
	return Vector4(v.x, v.y, v.z, deep)


## Stützen in der Nähe als Hindernisse wie in Planet.obstacles_near
func pillars_near(up: Vector3, out: PackedVector4Array) -> void:
	if absf(side_distance(up)) > 90.0:
		return
	var mid := roundi(fposmod(phi_of(up) / TAU, 1.0) * SAMPLES / 2.0) * 2
	for k in range(-2, 3):
		var i := (mid + k * 2 + SAMPLES) % SAMPLES
		if _has_pillar(i):
			var p := planet.from_dir(dir_at(TAU * i / SAMPLES), _ground[i])
			out.append(Vector4(p.x, p.y, p.z, post(_heights[i] - _ground[i], 1.8)))


## Halbmesser und Höhe eines Pfeilers in einer Zahl, passend zu Runner._wide und Runner._top
static func post(tall: float, radius: float) -> float:
	return maxf(ceilf(tall), 1.0) * 100.0 + radius


func _has_pillar(i: int) -> bool:
	return i % 2 == 0 and i >= lo and i <= hi and _ground[i] < _heights[i] - 2.0


## Lässt das Glas dort weg, wo Rampen aus der Röhre heraus- oder in sie hineinführen.
func open_for(r: Ramp) -> void:
	for i in r.dirs.size():
		var side := side_distance(r.dirs[i])
		var phi := phi_of(r.dirs[i])
		if absf(side) < TUBE + r.width_at(i * Ramp.STEP) + 2.0 and absf(alt_at(phi) - r.alts[i]) < 6.0:
			# In den Kurven des Querschnitts zählt "rechts" in Zählrichtung.
			var right := signf(heading(phi, 1.0).cross(r.dirs[i]).dot(n) * side)
			var at := fposmod(phi / TAU, 1.0) * SAMPLES
			for k: int in [floori(at), ceili(at)]:
				_open[Vector2i(k % SAMPLES, int(right))] = true


# --- Modelle ------------------------------------------------------------------------

## Erster Stützpunkt eines Stücks und seine Länge
func _from(g: int) -> int:
	return lo + g * GROUP


func _long(g: int) -> int:
	return mini(GROUP, hi - _from(g))


func build() -> void:
	if built:
		return
	built = true
	var road := ShaderMaterial.new()
	road.shader = preload("res://shaders/highway.gdshader")
	var glass := ShaderMaterial.new()
	glass.shader = preload("res://shaders/tube.gdshader")
	var rock := ShaderMaterial.new()
	rock.shader = preload("res://shaders/cave.gdshader")
	rock.set_shader_parameter("noise_tex", MeshKit.noise_texture())
	var sea := ShaderMaterial.new()
	sea.shader = preload("res://shaders/seabed.gdshader")
	sea.set_shader_parameter("noise_tex", MeshKit.noise_texture())
	var pillar := CylinderMesh.new()
	pillar.top_radius = 1.3
	pillar.bottom_radius = 1.8
	pillar.height = 1.0
	pillar.radial_segments = 10
	pillar.rings = 0
	pillar.material = MeshKit.toon(Color(0.66, 0.62, 0.59), 1.5)
	for g in ceili(float(hi - lo) / GROUP):
		var mid := (_from(g) + _long(g) * 0.5) / SAMPLES * TAU
		var c := dir_at(mid)
		var k := Planet.RADIUS / sqrt(float(c.x) * c.x + float(c.y) * c.y + float(c.z) * c.z)
		var center := PackedFloat64Array([c.x * k, c.y * k, c.z * k])
		var cv := Vector3(center[0], center[1], center[2])
		var node := _shell(_deck_mesh(g, cv), road)
		node.add_child(_shell(_glass_mesh(g, cv), glass))
		var pillars: Array[Transform3D] = []
		var wet := false
		var buried := false
		for i in range(_from(g), _from(g) + _long(g) + 1):
			var q := i % SAMPLES
			wet = wet or _heights[q] < -12.0
			for side: float in [-TUBE, 0.0, TUBE]:
				buried = buried or planet.height(beside(TAU * q / SAMPLES, 1.0, side) * Planet.RADIUS) > _heights[q] + 1.0
			if i < _from(g) + _long(g) and _has_pillar(q):
				var up := dir_at(TAU * q / SAMPLES)
				var r := heading(TAU * q / SAMPLES, 1.0).cross(up).normalized()
				var tall := _heights[q] - _ground[q] + 2.0
				pillars.append(Transform3D(Basis(r, up * tall, r.cross(up)), (up * Planet.RADIUS - cv) + up * (_heights[q] - tall * 0.5 - 1.0)))
		if not pillars.is_empty():
			_many(node, pillar, pillars, 0.0)
		if buried:
			node.add_child(_shell(_cave_mesh(g, cv), rock))
		if wet:
			var bed := _shell(_seabed_mesh(g, cv), sea)
			bed.visible = false
			node.add_child(bed)
			_plant(bed, g, cv)
			_beds.append(bed)
		if g == 0:
			node.add_child(_cap(lo, cv))
		if _from(g) + _long(g) >= hi:
			node.add_child(_cap(hi, cv))
		add_child(node)
		_groups.append([node, center])
	_place()
	planet.shifted.connect(func(_o: Vector3) -> void: _place())


## Wand am Ende der Röhre. Der Verkehr ist dort schon auf der Abfahrt.
func _cap(i: int, cv: Vector3) -> MeshInstance3D:
	const WIDE := 25
	var phi := float(i) * TAU / SAMPLES
	var up := dir_at(phi)
	var r := heading(phi, 1.0).cross(up).normalized()
	var p := (up * Planet.RADIUS - cv) + up * alt_at(phi)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(heading(phi, -1.0 if i == lo else 1.0))
	for k in WIDE - 1:
		var u := _arc(k, WIDE, TUBE + 0.4, TUBE_Y)
		var v := _arc(k + 1, WIDE, TUBE + 0.4, TUBE_Y)
		for q: Vector2 in [Vector2(0, -1.4), u, v]:
			st.add_vertex(p + r * q.x + up * q.y)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.20, 0.22, 0.32)
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return _shell(st.commit(), mat)


## Der Meeresgrund ist nur von innen zu sehen.
func show_seabed(on: bool) -> void:
	if on != _bed_shown:
		_bed_shown = on
		for bed in _beds:
			bed.visible = on


func _shell(mesh: Mesh, mat: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node


## Baut eine Haut über count + 1 Querschnitten mit je wide Punkten. ring(phi, meters, p, up, r) fügt die Punkte an.
func _skin(g: int, cv: Vector3, count: int, wide: int, ring: Callable) -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in count + 1:
		var x := _from(g) + float(i) * _long(g) / count
		var phi := x * TAU / SAMPLES
		var up := dir_at(phi)
		var r := heading(phi, 1.0).cross(up).normalized()
		ring.call(st, x, (up * Planet.RADIUS - cv) + up * alt_at(phi), up, r)
	for i in count:
		for e in wide - 1:
			var q := i * wide + e
			for v: int in [q, q + wide, q + 1, q + 1, q + wide, q + wide + 1]:
				st.add_index(v)
	return st.commit()


## Querschnitt: Fahrbahn mit Kanten, in der Mitte eine niedrige Leitwand
func _deck_mesh(g: int, cv: Vector3) -> Mesh:
	const PROFILE: Array[Vector2] = [Vector2(-14.9, -1.4), Vector2(-14.9, 0), Vector2(-0.45, 0), Vector2(-0.3, 0.9),
		Vector2(0.3, 0.9), Vector2(0.45, 0), Vector2(14.9, 0), Vector2(14.9, -1.4), Vector2(-14.9, -1.4)]
	return _skin(g, cv, _long(g), PROFILE.size(), func(st: SurfaceTool, x: float, p: Vector3, up: Vector3, r: Vector3) -> void:
		for v in PROFILE:
			st.set_normal(up)
			st.set_uv(Vector2(v.x if v.y >= 0.0 else 99.0, (x - _from(g)) * 50.0))
			st.add_vertex(p + r * v.x + up * v.y))


## Punkt k von wide auf dem Bogen über der Fahrbahn
static func _arc(k: int, wide: int, radius: float, center: float) -> Vector2:
	var low := -asin(center / radius)
	var a := lerpf(PI - low, low, float(k) / (wide - 1))
	return Vector2(cos(a) * radius, center + sin(a) * radius)


func _glass_mesh(g: int, cv: Vector3) -> Mesh:
	const WIDE := 17
	return _skin(g, cv, _long(g), WIDE, func(st: SurfaceTool, x: float, p: Vector3, up: Vector3, r: Vector3) -> void:
		for k in WIDE:
			var v := _arc(k, WIDE, TUBE, TUBE_Y)
			var open := v.y < 9.0 and _open.has(Vector2i(roundi(x) % SAMPLES, int(signf(v.x))))
			st.set_color(Color(1, 1, 1, 0.0 if open else 1.0))
			st.set_normal(-(r * v.x + up * (v.y - TUBE_Y)).normalized())
			st.set_uv(Vector2(float(k) / (WIDE - 1), (x - _from(g)) * 50.0))
			st.add_vertex(p + r * v.x + up * v.y))


## Felswand rund um das Glas. UV2.x = so tief liegt der Punkt unter dem Gelände, darüber bleibt es offen.
func _cave_mesh(g: int, cv: Vector3) -> Mesh:
	const WIDE := 19
	return _skin(g, cv, _long(g) * 4, WIDE, func(st: SurfaceTool, x: float, p: Vector3, up: Vector3, r: Vector3) -> void:
		for k in WIDE:
			var v := _arc(k, WIDE, TUBE + 1.2, TUBE_Y)
			var q := p + r * v.x + up * v.y
			var d := (q + cv).normalized()
			# Zackig, aber nur nach außen, damit nichts durchs Glas ragt
			var rough := 2.6 * absf(sin(x * 1.7 + k * 2.3) * sin(x * 0.61 - k * 1.1))
			st.set_uv(Vector2(float(k) / (WIDE - 1), (x - _from(g)) * 50.0))
			st.set_uv2(Vector2(planet.height(d * Planet.RADIUS) - ((q + cv).length() - Planet.RADIUS), 0))
			st.set_normal(-(r * v.x + up * (v.y - TUBE_Y)).normalized())
			st.add_vertex(q + (r * v.x + up * (v.y - TUBE_Y)).normalized() * rough))


## Meeresboden links und rechts der Röhre und darüber die Wasseroberfläche von unten. UV2.x = Höhe
func _seabed_mesh(g: int, cv: Vector3) -> Mesh:
	const WIDE := 23
	return _skin(g, cv, _long(g) * 2, WIDE + 5, func(st: SurfaceTool, x: float, p: Vector3, up: Vector3, r: Vector3) -> void:
		var base := p - up * alt_at(x * TAU / SAMPLES)
		for k in WIDE + 5:
			var side := lerpf(-260.0, 260.0, float(k) / (WIDE - 1)) if k < WIDE else lerpf(420.0, -420.0, (k - WIDE) / 4.0)
			var h := 0.0
			if k < WIDE:
				h = _bed(x * TAU / SAMPLES, side)
				h -= smoothstep(200.0, 260.0, absf(side)) * 30.0
			st.set_normal(up if k < WIDE else -up)
			st.set_uv(Vector2(side, (x - _from(g)) * 50.0))
			st.set_uv2(Vector2(h, float(k >= WIDE)))
			st.add_vertex(base + r * side + up * h))


## Meeresboden neben der Röhre: Über tiefem Wasser liegt sie auf einem Rücken, damit man etwas zu sehen bekommt.
func _bed(phi: float, side: float) -> float:
	var away := maxf(absf(side) - TUBE, 0.0)
	var ridge := minf(alt_at(phi), 0.0) - 4.0 - away * 0.22 + minf(away * 0.12, 5.0) * sin(phi * 900.0 + side * 0.05)
	return minf(maxf(planet.height(beside(phi, 1.0, side) * Planet.RADIUS), ridge), -2.0)


## Korallen, Tang und Fische, in kurzen Stücken, damit nur die nächsten gezeichnet werden
func _plant(parent: Node3D, g: int, cv: Vector3) -> void:
	const PARTS := 4
	var rng := RandomNumberGenerator.new()
	rng.seed = g * 7 + from
	for part in PARTS:
		for kind in 3:
			var places: Array[Transform3D] = []
			for i in [55, 65, 14][kind]:
				var phi := (_from(g) + (part + rng.randf()) / PARTS * _long(g)) * TAU / SAMPLES
				if alt_at(phi) > -15.0:
					continue
				var side := (TUBE + 3.0 + 75.0 * pow(rng.randf(), 2.0)) * (1.0 if rng.randf() < 0.5 else -1.0)
				var h := _bed(phi, side) - 0.3
				if kind == 2:
					h = lerpf(maxf(h + 5.0, alt_at(phi) - 2.0), minf(-5.0, alt_at(phi) + 24.0), rng.randf())
				var up := beside(phi, 1.0, side)
				var b := Basis(Quaternion(Vector3.UP, up)) * Basis(Vector3.UP, rng.randf() * TAU) if kind < 2 \
					else Basis.looking_at(heading(phi, 1.0 if rng.randf() < 0.5 else -1.0), up)
				var size: float = rng.randf_range(0.9, 2.8) if kind == 0 else rng.randf_range(0.8, 1.7)
				places.append(Transform3D(b.scaled_local(Vector3.ONE * size), (up * Planet.RADIUS - cv) + up * h))
			if not places.is_empty():
				_many(parent, MeshKit.sea_life(kind), places, 520.0)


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
