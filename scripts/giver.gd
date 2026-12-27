class_name Giver
extends Node3D
## Auftraggeber einer Stadt: eine Figur hinter einem kleinen Stand mit Paketen.

const PEOPLE: Array[Dictionary] = [
	{name = "Mira", spruch = "You look like you're in a hurry. Perfect."},
	{name = "Uncle Bo", spruch = "Take your time. Just not too much of it."},
	{name = "Tilda", spruch = "I pack, you ride. That was the deal."},
	{name = "Jaro", spruch = "A bit of everything today, as usual."},
	{name = "Mrs. Ambrose", spruch = "And please, not through the creek again."},
	{name = "Pim", spruch = "How fast does that thing go, anyway?"},
	{name = "Selma", spruch = "The wind is good. Take your pick."},
	{name = "Casimir", spruch = "None of it is cursed. I think."},
	{name = "Lottie", spruch = "My packages always arrive. Thanks to you."},
]
const SKINS: Array[Color] = [Color(0.95, 0.76, 0.60), Color(0.70, 0.48, 0.34), Color(0.86, 0.63, 0.46), Color(0.48, 0.32, 0.24)]
const HAIR: Array[Color] = [Color(0.30, 0.18, 0.14), Color(0.86, 0.60, 0.28), Color(0.74, 0.74, 0.78), Color(0.62, 0.26, 0.18), Color(0.16, 0.14, 0.20)]
const CLOTHES: Array[Color] = [Color(0.27, 0.50, 0.62), Color(0.76, 0.40, 0.26), Color(0.44, 0.56, 0.32), Color(0.62, 0.38, 0.56), Color(0.86, 0.66, 0.28)]
const SEEN := 1400.0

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
	var kind := town % 6
	# Höhe und Breite der Schulter je Bauart, siehe tools/models/build.py
	var round_build: bool = kind in [0, 3, 5]
	Models.put(_body, "vill%d" % kind).visibility_range_end = 400.0
	_arm = Node3D.new()
	_arm.position = Vector3(0.31, 1.13, 0) if round_build else Vector3(0.297, 1.32, 0)
	_body.add_child(_arm)
	Models.put(_arm, "vill%d_arm" % kind).visibility_range_end = 400.0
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
	_body.rotation.y = sin(_t * 0.43) * 0.16
	_body.scale.y = 1.0 + sin(_t * 1.8) * 0.006
	# Winkt alle paar Sekunden
	var wave := smoothstep(0.55, 0.75, sin(_t * 0.6))
	_arm.rotation.z = lerpf(0.28, 2.55 + sin(_t * 9.0) * 0.28, wave)
	_mark.position = Vector3(0, 3.9 + sin(_t * 2.2) * 0.14, 0)
