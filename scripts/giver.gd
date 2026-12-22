class_name Giver
extends Node3D
## Auftraggeber einer Stadt: eine Figur hinter einem kleinen Stand mit Paketen.

const PEOPLE: Array[Dictionary] = [
	{name = "Mira", spruch = "Du siehst aus, als hättest du es eilig. Perfekt."},
	{name = "Onkel Bo", spruch = "Lass dir Zeit. Aber nicht zu viel."},
	{name = "Tilda", spruch = "Ich packe, du fährst. So war das abgemacht."},
	{name = "Jaro", spruch = "Heute ist wieder alles dabei."},
	{name = "Frau Ambros", spruch = "Und bitte nicht wieder durch den Bach."},
	{name = "Pim", spruch = "Wie schnell fährt das Ding eigentlich?"},
	{name = "Selma", spruch = "Der Wind steht gut, such dir was aus."},
	{name = "Kasimir", spruch = "Nichts davon ist verflucht. Glaube ich."},
	{name = "Lotte", spruch = "Meine Pakete kommen immer an. Dank dir."},
]
const SKINS: Array[Color] = [Color(0.95, 0.76, 0.60), Color(0.70, 0.48, 0.34), Color(0.86, 0.63, 0.46), Color(0.48, 0.32, 0.24)]
const HAIR: Array[Color] = [Color(0.30, 0.18, 0.14), Color(0.86, 0.60, 0.28), Color(0.74, 0.74, 0.78), Color(0.62, 0.26, 0.18), Color(0.16, 0.14, 0.20)]
const CLOTHES: Array[Color] = [Color(0.27, 0.50, 0.62), Color(0.76, 0.40, 0.26), Color(0.44, 0.56, 0.32), Color(0.62, 0.38, 0.56), Color(0.86, 0.66, 0.28)]
const SEEN := 1400.0

var _head: Node3D
var _arm: Node3D
var _body: Node3D
var _mark: Label3D
var _t := randf() * TAU


static func person(town: int) -> Dictionary:
	return PEOPLE[town % PEOPLE.size()]


func _init(town: int, mat: Material) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 70 + town
	_stall(rng, mat)
	_body = Node3D.new()
	_body.position = Vector3(0, 0, -1.0)
	add_child(_body)
	var cloth := CLOTHES[town % CLOTHES.size()]
	var skin := SKINS[town * 7 % SKINS.size()]
	var hair := HAIR[town * 3 % HAIR.size()]
	_cone(_body, Vector3(0, 0.45, 0), 0.30, 0.20, 0.90, cloth.darkened(0.25))
	_cone(_body, Vector3(0, 1.13, 0), 0.23, 0.17, 0.56, cloth)
	_cone(_body, Vector3(0, 0.78, -0.02), 0.27, 0.25, 0.50, Color(0.93, 0.88, 0.78))
	_cone(_body, Vector3(0, 1.43, 0), 0.07, 0.06, 0.14, skin)
	for s: float in [-1.0, 1.0]:
		var arm := Node3D.new()
		arm.position = Vector3(s * 0.22, 1.36, 0)
		arm.rotation.z = s * 0.28
		_body.add_child(arm)
		_cone(arm, Vector3(0, -0.24, 0), 0.055, 0.08, 0.50, cloth)
		_ball(arm, Vector3(0, -0.53, 0), Vector3(0.062, 0.075, 0.062), skin)
		if s > 0.0:
			_arm = arm
	_head = Node3D.new()
	_head.position = Vector3(0, 1.50, 0)
	_body.add_child(_head)
	_ball(_head, Vector3(0, 0.15, 0), Vector3(0.175, 0.195, 0.175), skin)
	for s: float in [-1.0, 1.0]:
		_ball(_head, Vector3(s * 0.062, 0.15, 0.160), Vector3(0.024, 0.036, 0.016), Color(0.10, 0.08, 0.14), 0.0)
	_ball(_head, Vector3(0, 0.20, -0.04), Vector3(0.198, 0.19, 0.185), hair)
	if town % 3 == 0:
		_cone(_head, Vector3(0, 0.27, 0), 0.34, 0.31, 0.03, Color(0.86, 0.72, 0.42))
		_cone(_head, Vector3(0, 0.35, 0), 0.19, 0.15, 0.15, Color(0.86, 0.72, 0.42))
	elif town % 3 == 1:
		_ball(_head, Vector3(0, 0.38, -0.08), Vector3(0.09, 0.09, 0.09), hair)
	else:
		_cone(_head, Vector3(0, 0.32, 0), 0.20, 0.17, 0.12, cloth.darkened(0.2))
		_cone(_head, Vector3(0, 0.275, 0.13), 0.13, 0.13, 0.02, cloth.darkened(0.2))
	_mark = Label3D.new()
	_mark.text = "!"
	_mark.font_size = 160
	_mark.outline_size = 48
	_mark.modulate = Hud.ONTO
	_mark.outline_modulate = Hud.INK
	_mark.pixel_size = 0.011
	_mark.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_mark.visibility_range_end = SEEN
	add_child(_mark)


func _stall(rng: RandomNumberGenerator, mat: Material) -> void:
	var m := Mason.new()
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.7, 0.45]:
			m.box(Vector3(x * 1.55, -1.5, z), Vector3(0.14, 4.0 if z > 0.0 else 4.4, 0.14), Mason.TIMBER)
	m.box(Vector3(0, -1.5, 0.15), Vector3(2.9, 2.35, 0.6), Color(0.62, 0.43, 0.27, Mason.WOOD))
	m.box(Vector3(0, 0.85, 0.15), Vector3(3.2, 0.09, 0.85), Mason.TIMBER)
	# Gestreiftes Stoffdach
	for i in 6:
		var x := -1.8 + i * 0.6
		var col := Color(0.95, 0.90, 0.80, Mason.PLAIN) if i % 2 else Color(0.90, 0.42, 0.22, Mason.PLAIN)
		var a := Vector3(x, 2.95, -1.9)
		var b := Vector3(x + 0.6, 2.95, -1.9)
		var c := Vector3(x + 0.6, 2.48, 0.85)
		var d := Vector3(x, 2.48, 0.85)
		m.quad(a, b, c, d, col)
		# Unterseite mit etwas Abstand, sonst flimmert der Stoff.
		var low := Vector3(0, -0.06, 0)
		m.quad(d + low, c + low, b + low, a + low, col.darkened(0.25))
		m.quad(d, c, c - Vector3(0, 0.26, 0), d - Vector3(0, 0.26, 0), col)
		var back := Vector3(0, 0, -0.05)
		m.quad(d - Vector3(0, 0.26, 0) + back, c - Vector3(0, 0.26, 0) + back, c + back, d + back, col.darkened(0.25))
	# Pakete auf und neben dem Tresen
	for p: Vector3 in [Vector3(-1.1, 0.94, 0.1), Vector3(-0.72, 0.94, 0.15), Vector3(1.15, 0.94, 0.1), Vector3(-0.95, 1.28, 0.1),
			Vector3(2.2, 0.0, -0.2), Vector3(2.35, 0.0, 0.7), Vector3(2.25, 0.62, 0.0)]:
		var big := 1.9 if p.x > 2.0 else 1.0
		var col: Color = Orders.PARCELS[rng.randi() % Orders.PARCELS.size()].color
		col.a = Mason.PLAIN
		var size := Vector3(0.34, 0.32, 0.32) * big
		var yaw := rng.randf_range(-0.2, 0.2)
		m.box(p, size, col, yaw)
		m.box(p - Vector3(0, 0.005, 0), Vector3(size.x * 0.2, size.y + 0.02, size.z + 0.02), Color(0.98, 0.94, 0.84, Mason.PLAIN), yaw)
	var node := MeshInstance3D.new()
	node.mesh = m.finish(mat)
	node.visibility_range_end = SEEN * 2.0
	add_child(node)


func _process(delta: float) -> void:
	_t += delta
	_head.rotation = Vector3(sin(_t * 0.7) * 0.05, sin(_t * 0.43) * 0.35, 0)
	_body.scale.y = 1.0 + sin(_t * 1.8) * 0.006
	# Winkt alle paar Sekunden
	var wave := smoothstep(0.55, 0.75, sin(_t * 0.6))
	_arm.rotation.z = lerpf(0.28, 2.55 + sin(_t * 9.0) * 0.28, wave)
	_mark.position = Vector3(0, 3.9 + sin(_t * 2.2) * 0.14, 0)


func _cone(parent: Node3D, p: Vector3, low: float, high: float, h: float, c: Color) -> void:
	var m := CylinderMesh.new()
	m.bottom_radius = low
	m.top_radius = high
	m.height = h
	m.radial_segments = 14
	m.rings = 1
	_part(parent, p, m, c, 0.75)


func _ball(parent: Node3D, p: Vector3, size: Vector3, c: Color, line := 0.75) -> void:
	var m := SphereMesh.new()
	m.radius = 1.0
	m.height = 2.0
	m.radial_segments = 16
	m.rings = 9
	_part(parent, p, m, c, line).scale = size


func _part(parent: Node3D, p: Vector3, m: Mesh, c: Color, line: float) -> MeshInstance3D:
	var mat := MeshKit.toon(c, line)
	if line <= 0.0:
		mat.next_pass = null
	var n := MeshInstance3D.new()
	n.mesh = m
	n.material_override = mat
	n.position = p
	n.visibility_range_end = 400.0
	parent.add_child(n)
	return n
