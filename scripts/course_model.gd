class_name CourseModel
## Baut Fahrbahn, Tore und Slalomstangen einer Strecke in Stücken, die Places in der Nähe erzeugt.

const PART := 100                ## Stützstellen pro Stück
const ACROSS := 14
const SKIRT := 4.0
const EDGE := Color(1.0, 0.42, 0.14)

static var _deck: ShaderMaterial
static var _light: StandardMaterial3D
static var _frame: ShaderMaterial
static var _white: ShaderMaterial
static var _rock: ShaderMaterial


static func put(c: Course, places: Places) -> void:
	if not _deck:
		_deck = ShaderMaterial.new()
		_deck.shader = preload("res://shaders/course.gdshader")
		_frame = MeshKit.toon(Color(0.93, 0.92, 0.90), 1.5)
		_white = MeshKit.toon(EDGE, 1.5)
		_light = StandardMaterial3D.new()
		_light.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_light.albedo_color = Color(1.0, 0.82, 0.32)
	var i := 0
	while i < c.pos.size() - 1:
		var to := mini(i + PART, c.pos.size() - 1)
		var mid := (i + to) / 2 * Course.STEP
		places._add(c.dir_at(mid), c.alt_at(mid), _make_deck.bind(c, i, to))
		i = to
	if not c.lit:
		_put_arch(c, places, c.start, c.title.to_upper(), true)
		for k in c.gates.size():
			_put_arch(c, places, c.gates[k], "FINISH" if k == c.gates.size() - 1 else "", k == c.gates.size() - 1)
	var from := -1
	for k in c.dark.size():
		var is_dark := c.dark[k] > 0
		if is_dark and from < 0:
			from = k
		elif from >= 0 and (c.dark[k] != c.dark[from] or k - from >= PART or k == c.dark.size() - 1):
			var mid := (from + k) / 2 * Course.STEP
			places._add(c.dir_at(mid), c.alt_at(mid), _make_vault.bind(c, from, k))
			from = k if is_dark else -1
	for p in c.posts:
		places._add(c.dir_at(p.x, p.y), c.alt_at(p.x, p.y), _make_post)
	for s in range(int(c.start) + 40, int(c.finish), 40):
		# Schilder an engen Kurven
		var bend := c.yaw_at(s + 40.0) - c.yaw_at(s)
		if absf(bend) > 0.13:
			var u := (c.half_at(s) + 2.5) * signf(bend)
			places._add(c.dir_at(s, u), c.alt_at(s, u), _make_chevron.bind(c.heading(s), bend < 0.0))


static func _put_arch(c: Course, places: Places, s: float, text: String, big: bool) -> void:
	places._add(c.dir_at(s), c.alt_at(s), _make_arch.bind(c, s, text, big))


static func _make_deck(center: PackedFloat64Array, c: Course, from: int, to: int) -> Node3D:
	var cv := Vector3(center[0], center[1], center[2])
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows := to - from + 1
	var wide := ACROSS + 3               ## links und rechts je eine Schürze
	var at := Course.Spot.new()
	for r in rows:
		var i := from + r
		at.i = mini(i, c.pos.size() - 2)
		at.t = float(i - at.i)
		at.half = c.half[i]
		var a := c.yaw[i]
		var side := Vector2(cos(a), sin(a))
		var lip := 0.0
		for k in 16:
			if i + k < c.hole.size() and c.hole[i + k]:
				lip = 1.0 - k / 16.0
				break
		var warm := clampf(absf(c.bank[i]) * 2.2 + c.bowl[i] / 12.0, 0.0, 1.0)
		for j in wide:
			var k := clampi(j - 1, 0, ACROSS)
			var skirt := j == 0 or j == wide - 1
			at.u = (2.0 * k / ACROSS - 1.0) * at.half
			var d := c.dir_of(c.pos[i] + side * at.u)
			var h := c.surface(at) - (SKIRT if skirt else 0.0)
			st.set_color(Color(lip, warm, 1.0 if c.dark[i] == 1 else 0.0, 0.0 if c.dark[i] == 2 else 1.0))
			st.set_uv(Vector2(at.u, i * Course.STEP))
			st.set_uv2(Vector2(at.half, 1.0 if skirt else 0.0))
			st.add_vertex((d * Planet.RADIUS - cv) + d * h)
	for r in rows - 1:
		if c.hole[from + r]:
			continue
		for j in wide - 1:
			var v := r * wide + j
			for x: int in [v, v + wide, v + 1, v + 1, v + wide, v + wide + 1]:
				st.add_index(x)
	st.generate_normals()
	var node := MeshInstance3D.new()
	node.mesh = st.commit()
	node.material_override = _deck
	_walls(node, cv, c, from, to)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Stirnwände an den Sprunglücken
	for i in range(from, to):
		var here := c.hole[i] == 1
		var last := i > 0 and c.hole[i - 1] == 1
		if here != last:
			node.add_child(_make_front(cv, c, i))
	return node


## Fahrwände neben der fehlenden Bahn, mit Leuchtstreifen unten und oben
static func _walls(node: Node3D, cv: Vector3, c: Course, from: int, to: int) -> void:
	for part: Array in [[-5.0, Course.WALL_TOP, 0.0, _frame], [1.4, 1.9, 0.12, _light], [10.4, 11.0, 0.12, _light], [5.4, 6.8, 0.08, _white]]:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var n := 0
		for i in range(from, to):
			var w := c.wall[i]
			if w == 0:
				continue
			var ends := []
			for k in [i, i + 1]:
				var side := Vector2(cos(c.yaw[k]), sin(c.yaw[k]))
				var inner := c.dir_of(c.pos[k] + side * (w * (c.half[k] + Course.WALL_OUT - part[2])))
				var outer := c.dir_of(c.pos[k] + side * (w * (c.half[k] + Course.WALL_OUT + 1.0)))
				var base := c.alt[k] - c.lift[k]
				for d: Vector3 in [inner, outer]:
					for h: float in [part[0], part[1]]:
						ends.append((d * Planet.RADIUS - cv) + d * (base + h))
			# innen, oben, außen
			for q: Array in [[0, 1, 5, 4], [1, 3, 7, 5], [3, 2, 6, 7]]:
				for t: int in ([0, 1, 2, 0, 2, 3] if w > 0 else [0, 2, 1, 0, 3, 2]):
					st.add_vertex(ends[q[t]])
			n += 1
		if n > 0:
			st.generate_normals()
			var m := MeshInstance3D.new()
			m.mesh = st.commit()
			m.material_override = part[3]
			node.add_child(m)


## Felsgewölbe über einem dunklen Abschnitt, innen glimmen nur schmale Streifen
static func _make_vault(center: PackedFloat64Array, c: Course, from: int, to: int) -> Node3D:
	if not _rock:
		_rock = ShaderMaterial.new()
		_rock.shader = preload("res://shaders/vault.gdshader")
	const SIDES := 14
	var cv := Vector3(center[0], center[1], center[2])
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(from, to + 1):
		var a := c.yaw[i]
		var side := Vector2(cos(a), sin(a))
		var w := c.vault_half(i)
		var high := c.vault_high(i)
		for shell in 2:
			for j in SIDES + 1:
				var k := PI * j / SIDES
				var thick := (0.0 if shell == 0 else 5.5 + 2.5 * sin(i * 1.7 + j * 2.3) + 1.5 * sin(i * 0.6 - j * 1.1))
				var u := -cos(k) * (w + thick)
				var d := c.dir_of(c.pos[i] + side * u)
				var h := c.alt[i] - c.vault_deep() + sin(k) * (high + thick)
				st.set_uv(Vector2(float(j) / SIDES, i * Course.STEP))
				st.set_uv2(Vector2(shell, 1.0 if c.dark[mini(from + 1, c.dark.size() - 1)] == 2 else 0.0))
				st.add_vertex((d * Planet.RADIUS - cv) + d * h)
	var row := (SIDES + 1) * 2
	for r in to - from:
		for shell in 2:
			for j in SIDES:
				var v := r * row + shell * (SIDES + 1) + j
				for x: int in [v, v + 1, v + row, v + 1, v + row + 1, v + row]:
					st.add_index(x)
	# Stirnflächen
	for r: int in [0, to - from]:
		for j in SIDES:
			var v := r * row + j
			for x: int in [v, v + 1, v + SIDES + 1, v + 1, v + SIDES + 2, v + SIDES + 1]:
				st.add_index(x)
	st.generate_normals()
	var node := MeshInstance3D.new()
	node.mesh = st.commit()
	node.material_override = _rock
	if c.lit:
		# Die Sonne leuchtet dem Runner hier trotzdem, sonst stünde er blau vor hellen Wänden.
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_pit(node, cv, c, from, to)
	return node


## Boden des Bunkers neben der Bahn und unter ihren Lücken, sonst sähe man dort den Schnee
static func _pit(node: Node3D, cv: Vector3, c: Course, from: int, to: int) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ledge := SurfaceTool.new()
	ledge.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 0
	for i in range(from, to):
		if not c.hole[i]:
			for y: float in [-1.0, 1.0]:
				var strip: Array[Vector3] = []
				for k: int in [i, i + 1]:
					var out := Vector2(cos(c.yaw[k]), sin(c.yaw[k])) * y
					var high := c.alt_at(k * Course.STEP, c.half[k] * y) - 0.06
					for x: float in [c.half[k] - 0.3, c.half[k] + 17.0]:
						var d := c.dir_of(c.pos[k] + out * x)
						strip.append((d * Planet.RADIUS - cv) + d * high)
				for x: int in [0, 2, 1, 1, 2, 3]:
					ledge.add_vertex(strip[x])
			continue
		var ends: Array[Vector3] = []
		for k: int in [i, i + 1]:
			var side := Vector2(cos(c.yaw[k]), sin(c.yaw[k])) * (c.half[k] + 16.0)
			for x: float in [-1.0, 1.0]:
				var d := c.dir_of(c.pos[k] + side * x)
				ends.append((d * Planet.RADIUS - cv) + d * (c.alt[k] + 0.2))
		for x: int in [0, 2, 1, 1, 2, 3]:
			st.add_vertex(ends[x])
		n += 1
	for part: Array in [[st, Color(0.07, 0.07, 0.10), n], [ledge, Color(0.21, 0.20, 0.23), to - from - n]]:
		if part[2] == 0:
			continue
		var m := MeshInstance3D.new()
		m.mesh = part[0].commit()
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat.albedo_color = part[1]
		m.material_override = mat
		node.add_child(m)


static func _make_front(cv: Vector3, c: Course, i: int) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var at := Course.Spot.new()
	at.i = mini(i, c.pos.size() - 2)
	at.half = c.half[i]
	var side := Vector2(cos(c.yaw[i]), sin(c.yaw[i]))
	for j in ACROSS + 1:
		at.u = (2.0 * j / ACROSS - 1.0) * at.half
		var d := c.dir_of(c.pos[i] + side * at.u)
		for low in 2:
			st.set_color(Color(0, 0, 0))
			st.set_normal(c.heading(i * Course.STEP))
			st.set_uv(Vector2(0, 0))
			st.set_uv2(Vector2(50, 1))
			st.add_vertex((d * Planet.RADIUS - cv) + d * (c.surface(at) - low * 18.0))
	for j in ACROSS:
		for x: int in [j * 2, j * 2 + 1, j * 2 + 2, j * 2 + 2, j * 2 + 1, j * 2 + 3]:
			st.add_index(x)
	var node := MeshInstance3D.new()
	node.mesh = st.commit()
	node.material_override = _deck
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node


static func _stand(center: PackedFloat64Array, f: Vector3) -> Node3D:
	var up := Vector3(center[0], center[1], center[2]).normalized()
	var node := Node3D.new()
	node.basis = Basis.looking_at((f - up * f.dot(up)).normalized(), up)
	return node


static func _make_arch(center: PackedFloat64Array, c: Course, s: float, text: String, big: bool) -> Node3D:
	var node := _stand(center, c.heading(s))
	var w := c.half_at(s) + 1.6
	var high := 13.0 if big else 9.5
	var base := c.alt_at(s)
	for x: float in [-w, w]:
		# Die Pfosten stehen am Rand, der in Kurven höher oder tiefer liegt.
		var foot := c.alt_at(s, c.half_at(s) * signf(x)) - base
		_box(node, Vector3(1.1, high - foot + 6.0, 1.1), Vector3(x, (high + foot - 6.0) * 0.5, 0), _frame)
		_box(node, Vector3(0.5, high - foot - 2.0, 0.25), Vector3(x, (high + foot) * 0.5, 0.62), _light)
	_box(node, Vector3(w * 2.0 + 2.2, 1.0, 1.3), Vector3(0, high, 0), _white)
	_box(node, Vector3(w * 2.0, 0.22, 1.5), Vector3(0, high - 0.72, 0), _light)
	if text:
		_box(node, Vector3(minf(w * 1.7, 20.0), 3.6, 0.6), Vector3(0, high + 2.3, 0), _frame)
		var l := Label3D.new()
		l.text = text
		l.font_size = 128
		l.pixel_size = minf(0.019, minf(w * 1.7, 20.0) * 0.9 / (text.length() * 84.0))
		l.modulate = Color(0.10, 0.08, 0.16)
		l.outline_size = 0
		l.position = Vector3(0, high + 2.3, 0.34)
		node.add_child(l)
	return node


static func _make_post(center: PackedFloat64Array) -> Node3D:
	var node := _stand(center, Vector3(0.3, 0.5, 0.8))
	for k in 5:
		var m := CylinderMesh.new()
		m.top_radius = 0.38
		m.bottom_radius = 0.38
		m.height = 1.4
		m.radial_segments = 10
		m.material = _white if k % 2 == 0 else _frame
		var n := MeshInstance3D.new()
		n.mesh = m
		n.position.y = 0.7 + k * 1.4
		node.add_child(n)
	var top := SphereMesh.new()
	top.radius = 0.6
	top.height = 1.2
	top.material = _light
	var ball := MeshInstance3D.new()
	ball.mesh = top
	ball.position.y = 7.3
	node.add_child(ball)
	return node


static func _make_chevron(center: PackedFloat64Array, f: Vector3, right: bool) -> Node3D:
	var node := _stand(center, f)
	_box(node, Vector3(0.3, 5.0, 0.3), Vector3(0, 1.0, 0), _frame)
	_box(node, Vector3(3.6, 2.4, 0.3), Vector3(0, 3.6, 0), _white)
	for y: float in [-1.0, 1.0]:
		var bar := BoxMesh.new()
		bar.size = Vector3(1.5, 0.42, 0.1)
		bar.material = _light
		var n := MeshInstance3D.new()
		n.mesh = bar
		n.position = Vector3(0, 3.6 + y * 0.45, 0.2)
		n.rotation.z = -0.72 * y * (1.0 if right else -1.0)
		node.add_child(n)
	return node


static func _box(node: Node3D, size: Vector3, p: Vector3, mat: Material) -> void:
	var m := BoxMesh.new()
	m.size = size
	m.material = mat
	var n := MeshInstance3D.new()
	n.mesh = m
	n.position = p
	node.add_child(n)
