class_name Beacon
extends Node3D
## Leuchtturm, Lichtanker und die Lampen der Basis. Aus oder an, mit einem kurzen Moment dazwischen.

const DEAD := Color(0.30, 0.28, 0.42)
const FIRE := Color(1.0, 0.80, 0.36)
const LAMP := 47.0               ## Höhe der Lampe im Leuchtturm
const CORAL := Color(0.86, 0.36, 0.24, Mason.PLAIN)
const WHITE := Color(0.95, 0.92, 0.86, Mason.PLAIN)
## Häuser der Basis: Meter rechts, voraus, Radius als Hindernis
const HUTS: Array[Array] = [[-27.0, -14.0, 5.2], [29.0, -10.0, 5.2], [4.0, -33.0, 5.2]]

static var _hum: AudioStreamWAV

var _heart: MeshInstance3D       ## Lampe oder Kristall
var _heart_mat := StandardMaterial3D.new()
var _beams: Array[MeshInstance3D] = []
var _beam_mat := StandardMaterial3D.new()
var _sweep := Node3D.new()
var _turn := 0.0
var _strength := 0.0
var _goal := 0.0
var _voice: AudioStreamPlayer3D
var _loud := 0.0


func _init() -> void:
	_heart_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_heart_mat.albedo_color = DEAD
	_beam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_beam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_beam_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_beam_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_beam_mat.vertex_color_use_as_albedo = true
	_beam_mat.disable_fog = true


func set_lit(on: bool, show: bool) -> void:
	_goal = 1.0 if on else 0.0
	if not show:
		_strength = _goal
	_shine()


func _process(delta: float) -> void:
	_turn += delta * 0.35
	_sweep.rotation.y = _turn
	if _heart and _heart.get_meta(&"floats", false):
		_heart.rotation.y = _turn * 2.0
		_heart.position.y = _heart.get_meta(&"high") + 0.25 * sin(_turn * 4.0)
	if _strength != _goal:
		_strength = move_toward(_strength, _goal, delta * 0.45)
		_shine()


func _shine() -> void:
	# Beim Anzünden kurz überstrahlen
	var flare := sin(clampf(_strength, 0.0, 1.0) * PI)
	_heart_mat.albedo_color = DEAD.lerp(FIRE, _strength).lerp(Color.WHITE, flare * 0.7)
	_beam_mat.albedo_color = Color(FIRE, _strength * (0.42 + flare * 0.5))
	for b in _beams:
		b.visible = _strength > 0.01
	if _voice:
		_voice.volume_db = linear_to_db(maxf(_strength * _loud, 0.0001))
		if _strength > 0.0 and not _voice.playing:
			_voice.play.call_deferred()


# --- Bauen ---------------------------------------------------------------------------------

static func _facing(up: Vector3, f: Vector3) -> Basis:
	return Basis.looking_at((f - up * f.dot(up)).normalized(), up)


func _stone(m: Mason, mat: Material) -> void:
	var n := MeshInstance3D.new()
	n.mesh = m.finish(mat)
	add_child(n)


func _put_heart(mesh: PrimitiveMesh, y: float, floats: bool) -> void:
	mesh.material = _heart_mat
	_heart = MeshInstance3D.new()
	_heart.mesh = mesh
	_heart.position.y = y
	_heart.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_heart.set_meta(&"floats", floats)
	_heart.set_meta(&"high", y)
	add_child(_heart)


## Lichtkegel aus zwei gekreuzten Flächen, am Ende durchsichtig
func _ray(to: Vector3, from: float, w0: float, w1: float, parent: Node3D) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var f := to.normalized()
	var a := f.cross(Vector3.UP if absf(f.y) < 0.9 else Vector3.RIGHT).normalized()
	for side: Vector3 in [a, a.cross(f)]:
		for s: float in [-1.0, 1.0]:
			# Zur Seite hin weich
			var p := [f * from, f * from + side * w0 * s, to + side * w1 * s, to]
			var c := [Color(1, 1, 1, 1), Color(1, 1, 1, 0), Color(1, 1, 1, 0), Color(1, 1, 1, 0)]
			for i: int in [0, 1, 2, 0, 2, 3]:
				st.set_color(c[i])
				st.add_vertex(p[i])
	var n := MeshInstance3D.new()
	n.mesh = st.commit()
	n.material_override = _beam_mat
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(n)
	_beams.append(n)


func build_tower(mat: Material, up: Vector3, town: Vector3) -> void:
	basis = _facing(up, town)
	var m := Mason.new()
	m.cylinder(Vector3(0, -7, 0), 7.6, 7.0, 9.4, Mason.GREY, 18)
	m.cylinder(Vector3(0, 2.4, 0), 7.3, 7.3, 0.5, Mason.PALE, 18)
	const BANDS := 6
	for k in BANDS:
		var y := 2.9 + k * 6.6
		m.cylinder(Vector3(0, y, 0), lerpf(5.6, 3.5, float(k) / BANDS), lerpf(5.6, 3.5, float(k + 1) / BANDS), 6.6, WHITE if k % 2 == 0 else CORAL, 18, false)
	m.cylinder(Vector3(0, 42.2, 0), 3.6, 5.3, 1.3, Mason.TIMBER, 18)
	m.cylinder(Vector3(0, 43.5, 0), 5.3, 5.3, 0.4, Mason.PALE, 18)
	for i in 14:
		var a := TAU * i / 14.0
		m.box(Vector3(cos(a) * 4.9, 43.9, sin(a) * 4.9), Vector3(0.16, 1.2, 0.16), Mason.TIMBER, -a)
	for i in 6:
		var a := TAU * (i + 0.5) / 6.0
		m.box(Vector3(cos(a) * 3.1, 43.9, sin(a) * 3.1), Vector3(0.34, 6.0, 0.34), Mason.TIMBER, -a)
	m.cylinder(Vector3(0, 49.9, 0), 4.1, 0.0, 4.6, Color(0.27, 0.47, 0.62, Mason.TILES), 18)
	m.box(Vector3(0, 54.2, 0), Vector3(0.18, 3.0, 0.18), Mason.TIMBER)
	m.box(Vector3(0, 2.4, -5.4), Vector3(2.0, 3.4, 0.8), Mason.TIMBER)
	for k in 4:
		m.box(Vector3(0, 9.5 + k * 8.2, -lerpf(5.2, 3.7, k / 3.0)), Vector3(1.0, 1.6, 0.6), Mason.WINDOW)
	_stone(m, mat)
	var lamp := CylinderMesh.new()
	lamp.top_radius = 1.9
	lamp.bottom_radius = 1.9
	lamp.height = 4.6
	lamp.radial_segments = 14
	_put_heart(lamp, LAMP, false)
	_sweep.position.y = LAMP
	add_child(_sweep)
	for s: float in [-1.0, 1.0]:
		_ray(Vector3(0, -18.0, s * 620.0), 1.5, 1.6, 34.0, _sweep)
	_ray(Vector3(0, 420.0, 0), LAMP, 2.6, 9.0, self)
	_add_hum(LAMP, 0.9, 60.0, 2600.0)


func build_anchor(mat: Material, up: Vector3, f: Vector3) -> void:
	basis = _facing(up, f)
	var m := Mason.new()
	m.cylinder(Vector3(0, -5, 0), 3.4, 3.0, 6.0, Mason.GREY, 10)
	m.cylinder(Vector3(0, 1.0, 0), 2.4, 2.2, 0.7, Mason.PALE, 10)
	for i in 3:
		m.at = Transform3D(Basis(Vector3.UP, TAU * i / 3.0), Vector3.ZERO)
		m.box(Vector3(0, 0.6, 2.2), Vector3(0.8, 3.4, 0.8), Mason.PALE, 0.0, 0.2)
		m.at = m.at * Transform3D(Basis(Vector3.RIGHT, -0.32), Vector3(0, 3.8, 2.2))
		m.box(Vector3.ZERO, Vector3(0.64, 4.4, 0.64), Mason.PALE, 0.0, 0.7)
	m.at = Transform3D.IDENTITY
	_stone(m, mat)
	var gem := CylinderMesh.new()
	gem.top_radius = 0.0
	gem.bottom_radius = 0.95
	gem.height = 1.7
	gem.radial_segments = 6
	gem.rings = 0
	_put_heart(gem, 5.6, true)
	var low := MeshInstance3D.new()
	low.mesh = gem
	low.rotation.x = PI
	low.position.y = -1.7
	_heart.add_child(low)
	_ray(Vector3(0, 260.0, 0), 5.0, 1.3, 4.0, self)
	_add_hum(5.0, 0.35, 14.0, 420.0)


## Lager am Nordpol: drei Hütten, ein Kreis aus Lampen, ein Wegweiser
func build_base(planet: Planet, mat: Material, up: Vector3, ahead: Vector3, sign_text: String) -> void:
	basis = _facing(up, ahead)
	var mid := planet.height(up * Planet.RADIUS)
	var ground := func(x: float, z: float) -> Vector3:
		var d := Cities._offset(up, ahead, x, z)
		return Vector3(x, planet.height(d * Planet.RADIUS) - mid, -z)
	var m := Mason.new()
	var rng := RandomNumberGenerator.new()
	for i in HUTS.size():
		rng.seed = 31 + i
		var p: Vector3 = ground.call(HUTS[i][0], HUTS[i][1])
		m.at = Transform3D(Basis(Vector3.UP, atan2(-p.x, -p.z)), p)
		m.house(rng, Country.ROOFS[1])
	var lamps := Mason.new()
	for k in 10:
		var a := TAU * (k + 0.5) / 10.0
		var p: Vector3 = ground.call(cos(a) * 21.0, sin(a) * 21.0)
		m.at = Transform3D(Basis.IDENTITY, p)
		m.box(Vector3(0, -1.5, 0), Vector3(0.9, 2.0, 0.9), Mason.GREY)
		m.box(Vector3(0, 0.4, 0), Vector3(0.22, 3.0, 0.22), Mason.TIMBER)
		m.box(Vector3(0, 3.95, 0), Vector3(0.9, 0.16, 0.9), Mason.TIMBER)
		lamps.at = m.at
		lamps.box(Vector3(0, 3.35, 0), Vector3(0.55, 0.6, 0.55), Mason.WINDOW)
	var p: Vector3 = ground.call(6.0, 27.0)
	m.at = Transform3D(Basis.IDENTITY, p)
	for s: float in [-1.0, 1.0]:
		m.box(Vector3(s * 1.9, -1.0, 0), Vector3(0.24, 4.4, 0.24), Mason.TIMBER)
	m.box(Vector3(0, 1.5, 0), Vector3(4.6, 1.9, 0.2), Color(0.62, 0.43, 0.27, Mason.WOOD))
	_stone(m, mat)
	var glow := MeshInstance3D.new()
	glow.mesh = lamps.finish(_heart_mat)
	add_child(glow)
	var t := Label3D.new()
	t.text = sign_text
	t.font_size = 72
	t.outline_size = 10
	t.outline_modulate = Color(0.24, 0.15, 0.10)
	t.modulate = Color(1.0, 0.95, 0.82)
	t.line_spacing = -8.0
	t.pixel_size = 0.0085
	t.double_sided = false
	t.position = p + Vector3(0, 2.45, 0.13)
	add_child(t)
	set_lit(true, false)


## Warmes Summen, aus der Ferne zu hören
func _add_hum(y: float, loud: float, size: float, far: float) -> void:
	if not _hum:
		_hum = Sounds._wav(Sounds._level(Sounds._tones(4.0, [[146.75, 1.0], [220.0, 0.6], [293.5, 0.35], [440.0, 0.12]], 0.5), 0.10), true)
	_voice = AudioStreamPlayer3D.new()
	_voice.stream = _hum
	_voice.unit_size = size
	_voice.max_distance = far
	_voice.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	_voice.bus = Sounds.bus(&"Effekte")
	_voice.position.y = y
	_loud = loud
	add_child(_voice)
