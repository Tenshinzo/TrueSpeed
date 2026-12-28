class_name NightSide
extends Node3D
## Die Nachtgrenze als wandernder Vorhang und die violetten Kristalle, die dahinter wachsen.
## Der Vorhang steht genau dort, wo Shade die Nacht beginnen lässt, auf jeder Grafikstufe.

const STEPS := 72
const TALL := 900.0
const SPAN := 7000.0             ## Meter nach Norden und Süden
const SEEN := 9000.0
const CELL := 62.0
const RINGS := 8                 ## Felder rund um den Spieler, in denen Kristalle stehen
const MOST := 90

var planet: Planet
var shade: Shade
var _wall := MeshInstance3D.new()
var _mat := ShaderMaterial.new()
var _alts := PackedFloat32Array()
var _next := 0
var _spikes := MultiMeshInstance3D.new()
var _grown := {}                 ## Feld → [Richtung, Höhe, Größe, Drehung], Größe 0 = nichts
var _wait := 0.0


func setup(p: Planet, s: Shade) -> void:
	planet = p
	shade = s
	_mat.shader = preload("res://shaders/night_wall.gdshader")
	_mat.set_shader_parameter("noise_tex", Models.noise())
	_wall.mesh = ArrayMesh.new()
	_wall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_wall)
	_alts.resize(STEPS + 1)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = Models.mesh("spike")
	var glow := Models.own("solid")
	glow.set_shader_parameter("power", 4.0)
	_spikes.material_override = glow
	mm.instance_count = MOST
	mm.visible_instance_count = 0
	_spikes.multimesh = mm
	_spikes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_spikes)


func shifted(offset: Vector3) -> void:
	_spikes.position -= offset


## Stundenwinkel der näheren Nachtgrenze an diesem Breitengrad
static func edge(y: float, near: float) -> float:
	var day := PI * (1.0 - Shade.night_share(y))
	return day if near >= 0.0 else -day


func update(up: Vector3, sun_lon: float, delta: float) -> void:
	_draw_wall(up, sun_lon)
	_wait -= delta
	if _wait <= 0.0:
		_wait = 0.35
		_plant(up, sun_lon)


func _draw_wall(up: Vector3, sun_lon: float) -> void:
	var h := Shade.hour(up, sun_lon)
	var here := absf(absf(h) - edge(up.y, 1.0)) * Planet.RADIUS * sqrt(maxf(1.0 - up.y * up.y, 0.0))
	_wall.visible = not Shade.dawn and here < SEEN and up.y < Shade.EDGE - 0.01 and up.y > -Shade.EDGE + 0.01
	if not _wall.visible:
		return
	var phi := asin(clampf(up.y, -1.0, 1.0))
	var pos := PackedVector3Array()
	var uv := PackedVector2Array()
	var nrm := PackedVector3Array()
	var idx := PackedInt32Array()
	var long := 0.0
	var before := Vector3.ZERO
	for i in STEPS + 1:
		# In der Mitte dichter
		var k := i * 2.0 / STEPS - 1.0
		var p := clampf(phi + SPAN / Planet.RADIUS * k * absf(k), -1.55, 1.55)
		var lon := sun_lon + edge(sin(p), h)
		var d := Vector3(cos(p) * cos(lon), sin(p), -cos(p) * sin(lon))
		# Die Höhe des Bodens wandert reihum nach, das spart Rechenzeit.
		if i % 9 == _next or _alts[i] == 0.0:
			_alts[i] = planet.floor_height_at(d * Planet.RADIUS) + 0.001
		var foot := planet.from_dir(d, _alts[i] - 60.0)
		if i > 0:
			long += foot.distance_to(before)
		before = foot
		for t: float in [0.0, 0.2, 1.0]:
			pos.append(foot + d * t * TALL)
			uv.append(Vector2(long, t * TALL - 60.0))
			nrm.append(d)
	_next = (_next + 1) % 9
	for i in STEPS:
		for t in 2:
			var a := i * 3 + t
			idx.append_array([a, a + 3, a + 1, a + 1, a + 3, a + 4])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = pos
	arrays[Mesh.ARRAY_NORMAL] = nrm
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh := _wall.mesh as ArrayMesh
	mesh.clear_surfaces()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, _mat)
	_mat.set_shader_parameter("far", smoothstep(SEEN, SEEN * 0.6, here))


func _plant(up: Vector3, sun_lon: float) -> void:
	var mm := _spikes.multimesh
	var a := up.cross(Vector3.RIGHT if absf(up.x) < 0.8 else Vector3.UP).normalized()
	var b := up.cross(a)
	var seen := {}
	var n := 0
	if Shade.daylight(up, sun_lon) < 1.0 or _wall.visible:
		for i in range(-RINGS, RINGS + 1):
			for j in range(-RINGS, RINGS + 1):
				var cell := Vector3i(((up * Planet.RADIUS + (a * i + b * j) * CELL) / CELL).round())
				if seen.has(cell) or n >= MOST:
					continue
				seen[cell] = true
				if not _grown.has(cell):
					_grown[cell] = _seed(cell)
				var s: Array = _grown[cell]
				if s[2] <= 0.0:
					continue
				# Nach dem Dunkelwerden brechen sie aus dem Boden, im Licht zerfallen sie.
				var dark := -Shade.height_of_sun(s[0], sun_lon)
				var k: float = smoothstep(0.004, 0.05, dark) * s[2]
				if k < 0.02:
					continue
				var basis := Country._frame(s[0], s[3])
				mm.set_instance_transform(n, Transform3D(basis.scaled(Vector3.ONE * k), planet.from_dir(s[0], s[1])))
				n += 1
	mm.visible_instance_count = n
	_spikes.position = Vector3.ZERO
	if _grown.size() > 3000:
		_grown.clear()


func _seed(cell: Vector3i) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(cell)
	var d := (Vector3(cell) * CELL + Vector3(rng.randf(), rng.randf(), rng.randf()) * CELL * 0.7).normalized()
	var none := [d, 0.0, 0.0, 0.0]
	if rng.randf() > 0.42 or shade.haven(d):
		return none
	var q := d * Planet.RADIUS
	var h := planet.height(q)
	if h < 2.0 or planet.courses and planet.courses.covers(q, 10.0):
		return none
	if planet.country and (planet.country.sites_near(d, 8.0) or planet.country.lanes_near(d, 9.0)):
		return none
	return [d, h, rng.randf_range(0.35, 1.25), rng.randf() * TAU]
