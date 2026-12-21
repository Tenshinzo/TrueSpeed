class_name Ribbon
extends MeshInstance3D
## Weiches Band durch eine Punktliste: für Lichtspuren und den Schal.

var color := Color.WHITE
var width := 0.12
var life := 0.35            ## Lichtspur: Lebensdauer in Sekunden
var strength := 1.0

var _points := PackedVector3Array()
var _ages := PackedFloat32Array()
var _im := ImmediateMesh.new()


func _init(c: Color, w: float, glow: bool) -> void:
	color = c
	width = w
	mesh = _im
	top_level = true
	cast_shadow = SHADOW_CASTING_SETTING_OFF
	# Die Form ändert sich ständig, daher nie wegen veralteter Box ausblenden.
	custom_aabb = AABB(Vector3.ONE * -20000.0, Vector3.ONE * 40000.0)
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if glow:
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	material_override = m


func shift(offset: Vector3) -> void:
	for i in _points.size():
		_points[i] -= offset


func reset() -> void:
	_points.clear()
	_ages.clear()


## Lichtspur: hängt den neuen Punkt an und lässt alte verblassen.
func trail(p: Vector3, delta: float, eye: Vector3) -> void:
	_points.append(p)
	_ages.append(0.0)
	for i in _ages.size():
		_ages[i] += delta
	while not _ages.is_empty() and _ages[0] > life:
		_ages.remove_at(0)
		_points.remove_at(0)
	_draw(eye, true)


## Schal: Kette fester Länge, die hinter dem Ankerpunkt herweht.
func chain(anchor: Vector3, wind: Vector3, delta: float, eye: Vector3) -> void:
	const N := 9
	const SEG := 0.17
	if _points.size() != N:
		_points.clear()
		for i in N:
			_points.append(anchor)
	var moved := anchor - _points[N - 1]
	_points[N - 1] = anchor
	var t := Time.get_ticks_msec() * 0.001
	for k in range(N - 2, -1, -1):
		var n := N - 1 - k
		var q := _points[k] + moved + wind * delta
		q += Vector3(0, sin(t * 17.0 - n * 0.9), cos(t * 13.0 - n * 0.8)) * 0.012 * n
		var d := q - _points[k + 1]
		if d.length_squared() < 0.0001:
			d = Vector3.BACK
		_points[k] = _points[k + 1] + d.normalized() * SEG
	_draw(eye, false)


func _draw(eye: Vector3, fade: bool) -> void:
	_im.clear_surfaces()
	var n := _points.size()
	if n < 2 or strength < 0.01:
		return
	_im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in n:
		var p := _points[i]
		var dir := _points[mini(i + 1, n - 1)] - _points[maxi(i - 1, 0)]
		var side := dir.cross(eye - p)
		side = side.normalized() if side.length_squared() > 1e-8 else Vector3.UP
		var k := float(i) / (n - 1)
		var c := color
		if fade:
			c.a = k * k * strength
		side *= width * (k if fade else lerpf(1.0, 0.6, k))
		_im.surface_set_color(c)
		_im.surface_add_vertex(p + side)
		_im.surface_set_color(c)
		_im.surface_add_vertex(p - side)
	_im.surface_end()
