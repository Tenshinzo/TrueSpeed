class_name Camps
extends Node3D
## Aufgestelltes: Leuchtfackeln, Lampen von Außenposten und Klapprampen. Es steht in den Weltdaten und
## damit bei allen gleich. Licht von hier zählt wie Sonne.

signal launched

const KICK_REACH := 3.4

class Thing:
	var key := ""
	var kind := &""
	var dir := Vector3.UP
	var fwd := Vector3.FORWARD
	var reach := 0.0
	var node: Node3D
	var alt := 0.0

var planet: Planet
var world: World
var runner: Runner
var list: Array[Thing] = []
var _block := 0.0


## Wert in den Weltdaten: Art|x|y|z|Ende der Spielzeit|Blickrichtung
static func write(kind: StringName, d: Vector3, ends: float, f: Vector3) -> String:
	return "%s|%.7f|%.7f|%.7f|%.1f|%.4f|%.4f|%.4f" % [kind, d.x, d.y, d.z, ends, f.x, f.y, f.z]


static func read(key: String, text: String) -> Thing:
	var p := text.split("|")
	if p.size() != 8 or not StringName(p[0]) in [&"flare", &"camp", &"kicker"]:
		return null
	var t := Thing.new()
	t.key = key
	t.kind = StringName(p[0])
	t.dir = Vector3(float(p[1]), float(p[2]), float(p[3]))
	t.fwd = Vector3(float(p[5]), float(p[6]), float(p[7]))
	if not t.dir.is_finite() or absf(t.dir.length() - 1.0) > 0.01 or not t.fwd.is_finite():
		return null
	t.dir = t.dir.normalized()
	t.reach = Goods.FLARE_REACH if t.kind == &"flare" else (Goods.CAMP_REACH if t.kind == &"camp" else 0.0)
	return t


func refresh() -> void:
	for t in list:
		if t.node:
			t.node.queue_free()
	list.clear()
	for key: String in world.data:
		if key.begins_with("put/"):
			_add(key, str(world.data[key]))


func change(key: String, value: Variant) -> void:
	for t in list:
		if t.key == key:
			if t.node:
				t.node.queue_free()
			list.erase(t)
			break
	if str(value):
		_add(key, str(value))


func _add(key: String, text: String) -> void:
	var t := read(key, text)
	if t:
		t.alt = maxf(planet.height(t.dir * Planet.RADIUS), 0.0)
		var deck: float = planet.courses.deck(t.dir * Planet.RADIUS)
		if not is_nan(deck):
			t.alt = deck
		list.append(t)


## true, wo eine Fackel oder Lampe leuchtet
func lit(up: Vector3, alt: float) -> bool:
	for t in list:
		if t.reach > 0.0 and t.dir.distance_to(up) * Planet.RADIUS < t.reach and absf(alt - t.alt) < 60.0:
			return true
	return false


func update(delta: float) -> void:
	_block -= delta
	for t in list:
		var way := t.dir.distance_to(runner.up) * Planet.RADIUS
		if way < 1800.0 and t.node == null:
			t.node = _build(t)
		elif way > 2200.0 and t.node:
			t.node.queue_free()
			t.node = null
		if t.node:
			t.node.position = planet.from_dir(t.dir, t.alt)
		if t.kind == &"kicker" and _block <= 0.0 and way < KICK_REACH and runner.speed > 12.0 and runner.height_above() < 2.0 \
				and not runner.airborne and not runner.on_trial and runner.fwd.dot(t.fwd) > 0.6 and runner.gear in [Runner.BOARD, Runner.BIKE]:
			_block = 1.0
			runner.kick(10.0 + runner.speed * 0.13)
			launched.emit()


func _build(t: Thing) -> Node3D:
	var n := Node3D.new()
	add_child(n)
	var up := t.dir if t.kind != &"kicker" else planet.normal_at(t.dir, 2.0)
	var f := (t.fwd - up * t.fwd.dot(up)).normalized()
	if not f.is_normalized():
		f = up.cross(Vector3(0.3, 0.8, 0.5)).normalized()
	n.basis = Basis(f.cross(up), up, -f)
	Models.put(n, {&"flare": "flare", &"camp": "camplight", &"kicker": "kicker"}[t.kind])
	if t.reach > 0.0:
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.50, 0.36) if t.kind == &"flare" else Color(1.0, 0.80, 0.50)
		l.omni_range = 45.0
		l.omni_attenuation = 0.9
		l.light_energy = 9.0
		l.position.y = 1.2 if t.kind == &"flare" else 3.6
		n.add_child(l)
		# Der Rand des sicheren Lichts liegt als Ring am Boden.
		n.add_child(ring(planet, n.basis, t.dir, t.alt, t.reach, Color(l.light_color, 0.6)))
	return n


## Ring, der dem Gelände folgt
static func ring(p: Planet, basis: Basis, d: Vector3, alt: float, reach: float, c: Color) -> MeshInstance3D:
	var out := MeshInstance3D.new()
	var m := ImmediateMesh.new()
	m.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for k in 65:
		var a := TAU * k / 64.0
		for r: float in [reach - 0.6, reach]:
			var off := basis.x * cos(a) * r + basis.z * sin(a) * r
			var h := maxf(p.floor_height_at((d + off / Planet.RADIUS).normalized() * Planet.RADIUS), 0.0) - alt + 0.35 - r * r / (2.0 * Planet.RADIUS)
			m.surface_add_vertex(Vector3(cos(a) * r, h, sin(a) * r))
	m.surface_end()
	out.mesh = m
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.albedo_color = c
	out.material_override = mat
	out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return out
