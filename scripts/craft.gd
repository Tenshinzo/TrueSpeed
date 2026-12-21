class_name Craft
extends Node3D
## Das Wandelbike: Hoverboard, dann Bike mit Verkleidung, zuletzt mit Flügeln.
## Jedes Teil bewegt sich über einen Wert von 0 bis 1 an seinen Platz.

const WHITE := Color(0.93, 0.92, 0.9)
const DARK := Color(0.10, 0.12, 0.17)
const ORANGE := Color(1.0, 0.40, 0.18)
const GLOW := Color(0.35, 0.95, 1.0)

var board := 0.0                ## 0 = unterm Arm, 1 = unter den Füßen
var bike := 0.0
var wings := 0.0
var thrust := 0.0
var retro := 0.0                ## Bremsdüsen vorn, im Flug

var _deck: Node3D
var _nose: Node3D
var _tail: Node3D
var _bars: Node3D
var _sides: Array[Node3D] = []
var _wings: Array[Node3D] = []
var _flames: Array[MeshInstance3D] = []
var _retros: Array[MeshInstance3D] = []
var _pads: Array[MeshInstance3D] = []
var _flame_mat: StandardMaterial3D


func _ready() -> void:
	_deck = _group(Vector3(0, 0.34, 0))
	_hull(_deck, [[-1.05, 0.02, 0.02, 0.10], [-0.85, 0.17, 0.04, 0.05], [-0.4, 0.25, 0.05, 0.0],
		[0.4, 0.25, 0.05, 0.0], [0.85, 0.2, 0.05, 0.03], [1.0, 0.12, 0.03, 0.07]], WHITE)
	_hull(_deck, [[-0.7, 0.1, 0.03, 0.045], [0.75, 0.13, 0.03, 0.045]], DARK)
	for z: float in [-0.6, 0.6]:
		var pad := _part(_deck, _cylinder(0.17, 0.05), Vector3(0, -0.10, z), GLOW, true)
		_pads.append(pad)
		_part(_deck, _cylinder(0.21, 0.07), Vector3(0, -0.045, z), DARK)

	# Verkleidung vorn: spitze Nase mit dunkler Scheibe
	_nose = _group(Vector3(0, 0.42, -0.55))
	_hull(_nose, [[-1.5, 0.02, 0.02, -0.02], [-1.1, 0.13, 0.09, 0.02], [-0.6, 0.25, 0.19, 0.1],
		[-0.1, 0.29, 0.25, 0.17], [0.3, 0.2, 0.2, 0.14]], ORANGE)
	_hull(_nose, [[-0.72, 0.03, 0.02, 0.29], [-0.4, 0.15, 0.1, 0.34], [-0.05, 0.19, 0.14, 0.42], [0.08, 0.17, 0.12, 0.45]], DARK)
	_hull(_nose, [[-1.3, 0.05, 0.015, -0.09], [-0.7, 0.33, 0.02, -0.08], [0.1, 0.36, 0.03, -0.06], [0.3, 0.3, 0.02, -0.05]], WHITE)
	for s: float in [-1.0, 1.0]:
		_part(_nose, _box(Vector3(0.03, 0.03, 0.42)), Vector3(s * 0.2, 0.12, -0.72), GLOW, true).rotation = Vector3(0.15, s * 0.28, 0)

	# Heck mit zwei Düsen
	_tail = _group(Vector3(0, 0.45, 0.75))
	_hull(_tail, [[-0.75, 0.13, 0.12, 0.05], [-0.2, 0.24, 0.17, 0.1], [0.4, 0.2, 0.13, 0.17], [0.85, 0.05, 0.03, 0.3]], WHITE)
	_flame_mat = StandardMaterial3D.new()
	_flame_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_flame_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_flame_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_flame_mat.albedo_color = Color(0.5, 0.8, 1.0, 0.8)
	for s: float in [-1.0, 1.0]:
		_hull(_tail, [[-0.55, 0.08, 0.08, 0.0], [-0.1, 0.13, 0.13, 0.0], [0.55, 0.11, 0.11, 0.0]], DARK, s * 0.27)
		_part(_tail, _cylinder(0.085, 0.03), Vector3(s * 0.27, 0, 0.56), GLOW, true).rotation.x = PI * 0.5
		_flames.append(_flame(_tail, Vector3(s * 0.27, 0, 0.57), PI * 0.5))
		_retros.append(_flame(_nose, Vector3(s * 0.3, 0.05, -0.7), -PI * 0.5))

	_bars = _group(Vector3(0, 0.62, -0.62))
	_part(_bars, _box(Vector3(0.62, 0.035, 0.05)), Vector3(0, 0.16, 0), DARK)
	_part(_bars, _box(Vector3(0.05, 0.22, 0.05)), Vector3(0, 0.05, 0), DARK)

	for s: float in [-1.0, 1.0]:
		var side := _group(Vector3(s * 0.2, 0.42, 0.05))
		_hull(side, [[-0.75, 0.02, 0.03, 0.05], [-0.35, 0.05, 0.13, 0.04], [0.35, 0.06, 0.12, 0.02], [0.8, 0.02, 0.05, 0.04]], ORANGE)
		_sides.append(side)
		var wing := _group(Vector3(s * 0.25, 0.46, 0.35))
		_part(wing, _wing(s), Vector3.ZERO, WHITE)
		_part(wing, _box(Vector3(0.04, 0.05, 0.5)), Vector3(s * 1.5, 0.2, 0.55), GLOW, true)
		_wings.append(wing)
	refresh(0.0)


func refresh(t: float) -> void:
	# Board: Wurf unterm Arm hervor, eine Drehung um die Längsachse, Landung unter den Füßen
	var b := smoothstep(0.0, 1.0, board)
	_deck.position = Vector3(-0.37, 1.0, 0.02).lerp(Vector3(0, 0.34, 0), b) + Vector3(-0.35, 0.45, -0.3) * sin(b * PI)
	_deck.basis = Basis(Vector3.BACK, lerpf(PI * 0.5, TAU, b)) * Basis(Vector3.RIGHT, 0.18 * (1.0 - b)) \
		* Basis.from_scale(Vector3.ONE * lerpf(0.8, 1.0, b))

	# Bike: Die Teile fliegen nacheinander von außen heran und rasten ein.
	_fly_in(_sides[0], _part_of(0.0, 0.5), Vector3(-0.22, 0.42, 0.05), Vector3(-2.6, 0.9, 0.4), Vector3(0, 0, 4.0))
	_fly_in(_sides[1], _part_of(0.08, 0.58), Vector3(0.22, 0.42, 0.05), Vector3(2.6, 0.9, 0.4), Vector3(0, 0, -4.0))
	_fly_in(_tail, _part_of(0.25, 0.78), Vector3(0, 0.45, 0.75), Vector3(0, 0.8, 3.6), Vector3(3.0, 0, 0))
	_fly_in(_nose, _part_of(0.42, 0.95), Vector3(0, 0.42, -0.55), Vector3(0, 1.4, -3.4), Vector3(-3.4, 0, 0))
	_fly_in(_bars, _part_of(0.7, 1.0), Vector3(0, 0.62, -0.62), Vector3(0, 0.6, 0), Vector3.ZERO)

	var w := _ease(wings)
	for i in 2:
		var s := -1.0 if i == 0 else 1.0
		_wings[i].visible = wings > 0.01
		_wings[i].scale = Vector3(maxf(w, 0.01), 1, lerpf(0.4, 1.0, w))
		_wings[i].rotation.z = s * (1.0 - w) * 1.2
		var l := thrust * (1.0 + 0.15 * sin(t * 60.0 + i))
		_flames[i].scale = Vector3(1, maxf(l * 2.6, 0.01), 1)
		_flames[i].position.z = 0.57 + l * 1.3
		var k := retro * (1.0 + 0.2 * sin(t * 70.0 + i * 2.0))
		_retros[i].visible = retro > 0.02
		_retros[i].scale = Vector3(1.5, maxf(k * 2.2, 0.01), 1.5)
		_retros[i].position.z = -0.7 - k * 1.1
	_flame_mat.albedo_color = Color(0.45, 0.8, 1.0, 0.8).lerp(Color(1.0, 0.62, 0.3, 0.9), clampf(thrust - 0.6, 0.0, 0.4) * 2.0)


func _part_of(from: float, to: float) -> float:
	return clampf((bike - from) / (to - from), 0.0, 1.0)


static func _fly_in(n: Node3D, k: float, home: Vector3, off: Vector3, spin: Vector3) -> void:
	n.visible = k > 0.01
	var e := _ease(k)
	var rest := 1.0 - e
	n.position = home + off * rest
	n.rotation = spin * rest
	n.scale = Vector3.ONE * clampf(0.3 + k * 1.4, 0.3, 1.0)


static func _ease(x: float) -> float:
	# Leichtes Überschwingen: Teile rasten sichtbar ein.
	return x * x * (3.0 - 2.0 * x) + sin(x * PI) * x * 0.18


func _flame(parent: Node3D, p: Vector3, tilt: float) -> MeshInstance3D:
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = 0.1
	cone.height = 1.0
	cone.material = _flame_mat
	var fl := MeshInstance3D.new()
	fl.mesh = cone
	fl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fl.position = p
	fl.rotation.x = tilt
	parent.add_child(fl)
	return fl


func _group(p: Vector3) -> Node3D:
	var n := Node3D.new()
	n.position = p
	add_child(n)
	return n


## Rumpf aus Querschnitten: [z, halbe Breite, halbe Höhe, y]
func _hull(parent: Node3D, rows: Array, c: Color, x := 0.0) -> void:
	const SIDES := 14
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)
	for r in rows.size():
		for i in SIDES:
			var a := TAU * i / SIDES
			var ca := cos(a)
			var sa := sin(a)
			# Superellipse: etwas kantiger als ein Kreis
			var px: float = signf(ca) * pow(absf(ca), 0.75) * rows[r][1]
			var py: float = signf(sa) * pow(absf(sa), 0.75) * rows[r][2]
			st.add_vertex(Vector3(px + x, py + rows[r][3], rows[r][0]))
	for r in rows.size() - 1:
		for i in SIDES:
			var a := r * SIDES + i
			var b := r * SIDES + (i + 1) % SIDES
			for v: int in [a, a + SIDES, b, b, a + SIDES, b + SIDES]:
				st.add_index(v)
	for e in 2:
		var o := 0 if e == 0 else (rows.size() - 1) * SIDES
		for i in range(1, SIDES - 1):
			for v: int in ([o, o + i, o + i + 1] if e == 0 else [o, o + i + 1, o + i]):
				st.add_index(v)
	st.generate_normals()
	_part(parent, st.commit(), Vector3.ZERO, c)


static func _wing(s: float) -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	var a := Vector3(0, 0, -0.5)
	var b := Vector3(s * 1.5, 0.2, 0.35)
	var c := Vector3(s * 1.5, 0.2, 0.75)
	var d := Vector3(0, 0, 0.5)
	var t := Vector3(0, 0.035, 0)
	for tri: Array in [[a + t, b, c], [a + t, c, d + t], [a - t, c, b], [a - t, d - t, c], [d + t, c, d - t]]:
		var flip := s < 0.0
		for v: Vector3 in ([tri[0], tri[2], tri[1]] if flip else tri):
			st.add_vertex(v)
	st.generate_normals()
	return st.commit()


static func _cylinder(r: float, h: float) -> Mesh:
	var m := CylinderMesh.new()
	m.top_radius = r
	m.bottom_radius = r
	m.height = h
	m.radial_segments = 20
	m.rings = 1
	return m


static func _box(size: Vector3) -> Mesh:
	var m := BoxMesh.new()
	m.size = size
	return m


func _part(parent: Node3D, mesh: Mesh, p: Vector3, c: Color, glow := false) -> MeshInstance3D:
	var mat: Material = MeshKit.toon(c)
	if glow:
		mat = StandardMaterial3D.new()
		mat.albedo_color = c
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var n := MeshInstance3D.new()
	n.mesh = mesh
	n.material_override = mat
	n.position = p
	parent.add_child(n)
	return n
