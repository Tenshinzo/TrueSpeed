class_name Craft
extends Node3D
## Das Wandelgefährt: Hoverboard, Schwebebike, Jet. Beim Schalten schiebt sich eine glühende Naht
## über das Gefährt, dahinter steht schon das nächste.

const LONG := 2.7                ## so weit reicht das längste Modell nach vorn und hinten

var board := 0.0                ## 0 = unterm Arm, 1 = unter den Füßen
var bike := 0.0
var wings := 0.0
var thrust := 0.0
var retro := 0.0                ## Bremsdüsen vorn, im Flug
var mat := Models.own("reveal") ## Farben, gilt für alle drei

## Nummer in Boards.ALL
var skin := 0

var _mats: Array[ShaderMaterial] = []
var _forms: Array[MeshInstance3D] = []
var _flames: Array[MeshInstance3D] = []
var _retros: Array[MeshInstance3D] = []
var _flame_mat := ShaderMaterial.new()


func _ready() -> void:
	for title: String in ["board", "bike", "jet"]:
		var m := Models.own("reveal")
		_mats.append(m)
		_forms.append(Models.put(self, title, Transform3D.IDENTITY, m))
	_forms[2].scale = Vector3.ONE * 0.86
	_flame_mat.shader = preload("res://shaders/flame.gdshader")
	for p: Vector4 in [Vector4(0, 0.10, 1.62, 1.25), Vector4(-0.42, 0.0, 1.33, 0.8), Vector4(0.42, 0.0, 1.33, 0.8)]:
		_flames.append(_flame(Vector3(p.x, p.y, p.z), p.w, PI * 0.5))
	for s: float in [-1.0, 1.0]:
		_retros.append(_flame(Vector3(s * 0.42, 0.0, -0.55), 0.7, -PI * 0.5))
	refresh(0.0)


func refresh(t: float) -> void:
	for m in _mats:
		for key: String in ["accent", "body"]:
			m.set_shader_parameter(key, Boards.ALL[skin].get("glow" if key == "accent" else key, mat.get_shader_parameter(key)))

	# Board: Wurf unterm Arm hervor, eine Drehung um die Längsachse, Landung unter den Füßen
	var b := smoothstep(0.0, 1.0, board)
	var deck := _forms[0]
	deck.position = Vector3(-0.40, 0.98, 0.02).lerp(Vector3(0, 0.30, 0), b) + Vector3(-0.35, 0.45, -0.3) * sin(b * PI)
	deck.basis = Basis(Vector3.BACK, lerpf(PI * 0.5, TAU, b)) * Basis(Vector3.RIGHT, 0.18 * (1.0 - b)) \
		* Basis.from_scale(Vector3.ONE * lerpf(0.82, 1.15, b))
	_forms[1].position.y = lerpf(0.22, 0.10, smoothstep(0.2, 0.9, bike)) + 0.015 * sin(t * 2.1)
	_forms[2].position.y = 0.52 + 0.02 * sin(t * 1.7)

	# Die Naht läuft von der Mitte nach außen: innen das neue Gefährt, außen noch das alte.
	var a := smoothstep(0.0, 1.0, bike) * (LONG + 0.2)
	var c := smoothstep(0.0, 1.0, wings) * (LONG + 0.5)
	_show(0, bike < 0.999, a if bike > 0.001 else -1.0, false)
	_show(1, bike > 0.001 and wings < 0.999, a if wings <= 0.001 else c, wings <= 0.001)
	_show(2, wings > 0.001, c, true)

	for i in _flames.size():
		var on := maxf(wings, bike * 0.55 if i > 0 else 0.0)
		var l := thrust * on * (1.0 + 0.12 * sin(t * 60.0 + i * 2.0))
		var home: Vector3 = _flames[i].get_meta(&"home")
		# Am Bike sitzen die beiden äußeren Düsen enger und höher.
		var at := Vector3(home.x * 0.48, 0.88, 1.22).lerp(home * 0.86 + Vector3(0, _forms[2].position.y, 0), smoothstep(0.3, 0.8, wings))
		_push(_flames[i], at, l * 2.6 * float(_flames[i].get_meta(&"size")), 1.0, 1.0)
	for i in 2:
		var k := retro * (1.0 + 0.2 * sin(t * 70.0 + i * 2.0))
		_push(_retros[i], (_retros[i].get_meta(&"home") as Vector3) * 0.86 + Vector3(0, _forms[2].position.y, 0), k * 2.0, 1.3, -1.0)
	_flame_mat.set_shader_parameter("heat", clampf(thrust, 0.0, 1.0))


## Welcher Teil einer Form zu sehen ist. inner = nur bis zur Naht, sonst nur dahinter
func _show(i: int, on: bool, edge: float, inner: bool) -> void:
	_forms[i].visible = on
	var k := edge / _forms[i].scale.z
	if edge < 0.0:
		_mats[i].set_shader_parameter("cut", Vector2(-9, 9))
		_mats[i].set_shader_parameter("inner", 0.0)
		return
	_mats[i].set_shader_parameter("cut", Vector2(-k, k))
	_mats[i].set_shader_parameter("inner", 0.0 if inner else 1.0)


func _push(fl: MeshInstance3D, at: Vector3, long: float, wide: float, way: float) -> void:
	fl.visible = long > 0.05
	fl.scale = Vector3(wide, maxf(long, 0.01), wide)
	fl.position = at + Vector3(0, 0, way * long * 0.5)


func _flame(p: Vector3, size: float, tilt: float) -> MeshInstance3D:
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = 0.105 * size
	cone.height = 1.0
	cone.radial_segments = 14
	cone.rings = 6
	cone.cap_bottom = false
	cone.material = _flame_mat
	var fl := MeshInstance3D.new()
	fl.mesh = cone
	fl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fl.rotation.x = tilt
	fl.set_meta(&"home", p)
	fl.set_meta(&"size", size)
	add_child(fl)
	return fl
