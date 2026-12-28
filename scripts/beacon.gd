class_name Beacon
extends Node3D
## Leuchtturm, Lichtanker und die Lampen der Basis. Aus oder an, mit einem kurzen Moment dazwischen.

const FIRE := Color(1.0, 0.80, 0.36)
const TALL := 1.33              ## Maßstab des Leuchtturms
const LAMP := 47.0               ## Höhe der Lampe im Leuchtturm
## Häuser der Basis: Meter rechts, voraus, Radius als Hindernis
const HUTS: Array[Array] = [[-27.0, -14.0, 5.2], [29.0, -10.0, 5.2], [4.0, -33.0, 5.2]]

const SHOP: Array[float] = [21.0, 15.0]
const STORE: Array[float] = [31.0, 5.0]

static var _hum: AudioStreamWAV

var _lights: Array[ShaderMaterial] = []   ## leuchtende Teile der Modelle
var _beams: Array[MeshInstance3D] = []
var _beam_mat := StandardMaterial3D.new()
var _sweep := Node3D.new()
var _turn := 0.0
var _strength := 0.0
var _goal := 0.0
var _voice: AudioStreamPlayer3D
var _loud := 0.0


func _init() -> void:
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
	if _strength != _goal:
		_strength = move_toward(_strength, _goal, delta * 0.45)
		_shine()


func _shine() -> void:
	# Beim Anzünden kurz überstrahlen
	var flare := sin(clampf(_strength, 0.0, 1.0) * PI)
	_beam_mat.albedo_color = Color(FIRE, _strength * (0.42 + flare * 0.5))
	for m in _lights:
		m.set_shader_parameter("power", 0.02 + _strength + flare * 1.6)
	for b in _beams:
		b.visible = _strength > 0.01
	if _voice:
		Sounds.loud(_voice, linear_to_db(maxf(_strength * _loud, 0.0001)))
		if _strength > 0.0 and not _voice.playing:
			_voice.play.call_deferred()


# --- Bauen ---------------------------------------------------------------------------------

static func _facing(up: Vector3, f: Vector3) -> Basis:
	return Basis.looking_at((f - up * f.dot(up)).normalized(), up)


func _stone(m: Mason, mat: Material) -> void:
	var n := MeshInstance3D.new()
	n.mesh = m.finish(mat)
	add_child(n)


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


## Modell mit eigenem Leuchten
func _model(title: String, at := Transform3D.IDENTITY) -> void:
	var mat := Models.own("solid")
	var n := Models.put(self, title, at, mat)
	_lights.append(mat)
	for i in n.mesh.get_surface_count():
		if n.mesh.surface_get_name(i) == "glass":
			var glass := Models.own("glass")
			n.set_surface_override_material(i, glass)
			_lights.append(glass)


func build_tower(up: Vector3, town: Vector3) -> void:
	basis = _facing(up, town)
	_model("lighthouse", Transform3D(Basis.from_scale(Vector3.ONE * TALL), Vector3(0, 0.2, 0)))
	# Der Sockel reicht in den Hang hinein.
	Models.put(self, "plinth", Transform3D(Basis.from_scale(Vector3(13.0, 1.4, 13.0)), Vector3(0, 0.2, 0)))
	_sweep.position.y = LAMP
	add_child(_sweep)
	for s: float in [-1.0, 1.0]:
		_ray(Vector3(0, -18.0, s * 620.0), 1.5, 1.6, 34.0, _sweep)
	_ray(Vector3(0, 420.0, 0), LAMP, 2.6, 9.0, self)
	_add_hum(LAMP, 0.9, 60.0, 2600.0)


func build_anchor(up: Vector3, f: Vector3) -> void:
	basis = _facing(up, f)
	_model("gate", Transform3D(Basis.from_scale(Vector3.ONE * 0.62), Vector3.ZERO))
	for s: float in [-1.0, 1.0]:
		Models.put(self, "plinth", Transform3D(Basis.from_scale(Vector3(1.7, 0.8, 2.0)), Vector3(s * 5.33, 0.05, 0)))
	_ray(Vector3(0, 260.0, 0), 6.0, 1.3, 4.0, self)
	_add_hum(5.0, 0.35, 14.0, 420.0)


## Lager am Nordpol: drei Hütten, ein Kreis aus Lampen, ein Wegweiser
func build_base(planet: Planet, mat: Material, up: Vector3, ahead: Vector3, sign_text: String) -> void:
	basis = _facing(up, ahead)
	var mid := planet.height(up * Planet.RADIUS)
	var ground := func(x: float, z: float) -> Vector3:
		var d := Cities._offset(up, ahead, x, z)
		return Vector3(x, planet.height(d * Planet.RADIUS) - mid, -z)
	var m := Mason.new()
	for i in HUTS.size():
		var p: Vector3 = ground.call(HUTS[i][0], HUTS[i][1])
		_model("hut", Transform3D(Basis(Vector3.UP, atan2(p.x, p.z)), p + Vector3(0, 0.5, 0)))
	_model("dish", Transform3D(Basis(Vector3.UP, 0.6), ground.call(-24.0, 14.0)))
	var shop: Vector3 = ground.call(SHOP[0], SHOP[1])
	_model("workshop", Transform3D(Basis(Vector3.UP, atan2(-shop.x, -shop.z)), shop + Vector3(0, 0.1, 0)))
	shop = ground.call(STORE[0], STORE[1])
	_model("store", Transform3D(Basis(Vector3.UP, atan2(-shop.x, -shop.z)), shop))
	for k in 10:
		var a := TAU * (k + 0.5) / 10.0
		var p: Vector3 = ground.call(cos(a) * 21.0, sin(a) * 21.0)
		_model("lamp", Transform3D(Basis(Vector3.UP, atan2(p.x, p.z)), p))
	var p: Vector3 = ground.call(6.0, 27.0)
	m.at = Transform3D(Basis.IDENTITY, p)
	for s: float in [-1.0, 1.0]:
		m.box(Vector3(s * 1.9, -1.0, 0), Vector3(0.24, 4.4, 0.24), Mason.TIMBER)
	m.box(Vector3(0, 1.5, 0), Vector3(4.6, 1.9, 0.2), Color(0.62, 0.43, 0.27, Mason.WOOD))
	_stone(m, mat)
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
