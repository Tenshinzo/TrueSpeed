class_name MeshKit
## Kleine, im Code gebaute Modelle und die Anime-Materialien. Später leicht durch Blender-Modelle ersetzbar.


static func noise_texture() -> Texture2D:
	var n := FastNoiseLite.new()
	n.seed = 5
	n.frequency = 0.02
	n.fractal_octaves = 4
	var img := n.get_seamless_image(256, 256)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


## Farbe mit Lichtstufen und Konturlinie
static func toon(c: Color, line := 1.0) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/toon.gdshader")
	mat.set_shader_parameter("color", c)
	mat.next_pass = outline(line)
	return mat


static func outline(line: float) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/outline.gdshader")
	mat.set_shader_parameter("width", line)
	return mat


static var _leaf_tex: Texture2D


## Ein Büschel Blätter mit durchsichtigem Rand
static func leaf_texture() -> Texture2D:
	if _leaf_tex:
		return _leaf_tex
	const S := 128
	var img := Image.create(S, S, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.8, 0.8, 0.8, 0.0))
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	for i in 70:
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf()) * S * 0.38
		var mid := Vector2(S * 0.5, S * 0.5) + Vector2.from_angle(a) * r
		var along := Vector2.from_angle(a + rng.randf_range(-0.7, 0.7))
		var long := rng.randf_range(8.0, 12.5)
		var g := rng.randf_range(0.78, 1.0)
		for y in range(maxi(0, int(mid.y - long)), mini(S, int(mid.y + long) + 1)):
			for x in range(maxi(0, int(mid.x - long)), mini(S, int(mid.x + long) + 1)):
				var d := Vector2(x, y) - mid
				var u := d.dot(along) / long
				var v := absf(d.dot(along.orthogonal())) / (long * 0.42)
				if absf(u) < 1.0 and v < 1.0 - u * u:
					var c := g * (0.9 if d.dot(along.orthogonal()) > 0.0 else 1.0)
					img.set_pixel(x, y, Color(c, c, c, 1.0))
	img.generate_mipmaps()
	_leaf_tex = ImageTexture.create_from_image(img)
	return _leaf_tex


## Unregelmäßiger Klumpen: Kern der Krone. UV.x < 0 heißt: ohne Blatttextur.
static func _blob(st: SurfaceTool, c: Vector3, r: Vector3, lo: Color, hi: Color, seg: int, crown: Vector3) -> void:
	var rows := seg / 2 + 1
	var at := func(i: int, j: int) -> Vector3:
		var t := PI * i / rows
		var a := TAU * (j % seg) / seg + i * 0.4
		var n := Vector3(sin(t) * cos(a), cos(t), sin(t) * sin(a))
		return c + n * r * (1.0 + 0.13 * sin(n.x * 7.0 + c.x * 3.0) * cos(n.z * 6.0 + c.y) + 0.06 * sin(n.y * 9.0 + c.z))
	for i in rows:
		for j in seg:
			for v: Array in [[i, j], [i, j + 1], [i + 1, j], [i, j + 1], [i + 1, j + 1], [i + 1, j]]:
				var p: Vector3 = at.call(v[0], v[1])
				st.set_normal(((p - c).normalized() + (p - crown).normalized() * 0.7).normalized())
				st.set_color(lo.lerp(hi, clampf((p.y - crown.y) / 5.0 + 0.45, 0.0, 1.0)))
				st.set_uv(Vector2(-1, -1))
				st.add_vertex(p)


## Breiter Laubbaum. Nah mit Blattbüscheln rund um die Krone, fern nur als Klumpen.
static func broad_tree(lo: Color, hi: Color, near: bool) -> Mesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var bark := Color(0.40, 0.30, 0.24)
	_trunk(st, Vector3(0, -0.6, 0), Vector3(0.15, 3.6, 0.1), 0.5, 0.3, bark, 7 if near else 4)
	if near:
		for b: Vector3 in [Vector3(2.0, 5.0, 0.7), Vector3(-1.9, 5.2, -0.5), Vector3(0.1, 5.4, -1.8)]:
			_trunk(st, Vector3(0.12, 3.1, 0.08), b, 0.24, 0.1, bark, 5)
	var crown := Vector3(0, 5.6, 0)
	var blobs: Array = [[Vector3(0, 6.7, 0), Vector3(2.5, 1.7, 2.4)], [Vector3(2.3, 5.4, 0.7), Vector3(1.9, 1.35, 1.8)],
		[Vector3(-2.2, 5.6, -0.4), Vector3(2.0, 1.4, 1.8)], [Vector3(0.2, 5.5, -2.1), Vector3(1.8, 1.3, 1.7)], [Vector3(-0.4, 5.2, 2.1), Vector3(1.8, 1.25, 1.7)]]
	for b: Array in blobs:
		_blob(st, b[0], b[1] * (0.84 if near else 1.08), lo, hi, 8 if near else 6, crown)
		if not near:
			continue
		for i in 22:
			var y := 1.0 - 1.75 * (i + 0.5) / 22.0
			var a := i * 2.39996
			var n := Vector3(cos(a) * sqrt(1.0 - y * y), y, sin(a) * sqrt(1.0 - y * y))
			var p: Vector3 = b[0] + n * b[1] * 0.96
			var out: Vector3 = ((p - b[0]).normalized() + (p - crown).normalized() * 0.7).normalized()
			# Karten stehen schräg zur Oberfläche, so franst der Umriss aus.
			var u := n.cross(Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.4, 1), rng.randf_range(-1, 1))).normalized()
			var w: Vector3 = (u.cross(n) + n * rng.randf_range(-0.7, 0.7)).normalized()
			var s := rng.randf_range(0.75, 1.05)
			var c := lo.lerp(hi, clampf((p.y - crown.y) / 5.0 + rng.randf_range(0.42, 0.62), 0.0, 1.0))
			for v: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				st.set_normal(out)
				st.set_color(c)
				st.set_uv(v * 0.5 + Vector2(0.5, 0.5))
				st.add_vertex(p + (u * v.x + w * v.y) * s)
	return _leafy(st)


static func _trunk(st: SurfaceTool, a: Vector3, b: Vector3, ra: float, rb: float, c: Color, sides: int) -> void:
	for i in sides:
		var u := Vector3(cos(TAU * i / sides), 0, sin(TAU * i / sides))
		var v := Vector3(cos(TAU * (i + 1) / sides), 0, sin(TAU * (i + 1) / sides))
		for p: Array in [[a + u * ra, u], [b + u * rb, u], [a + v * ra, v], [a + v * ra, v], [b + u * rb, u], [b + v * rb, v]]:
			st.set_normal(p[1])
			st.set_color(c)
			st.set_uv(Vector2(-1, -1))
			st.add_vertex(p[0])


static func _leafy(st: SurfaceTool) -> Mesh:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/foliage.gdshader")
	mat.set_shader_parameter("leaves", leaf_texture())
	st.set_material(mat)
	return st.commit()


## Nadelbaum aus überhängenden Astkränzen
static func pine(near: bool) -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_trunk(st, Vector3(0, -0.6, 0), Vector3(0, 9.0, 0), 0.36, 0.08, Color(0.37, 0.27, 0.22), 6 if near else 3)
	var rows := 7 if near else 4
	var sides := 11 if near else 6
	for i in rows:
		var t := float(i) / rows
		var y := 1.9 + 7.4 * t
		var r := 2.7 * (1.0 - t) + 0.45
		var h := 2.5 - 1.0 * t
		var lo := Color(0.10, 0.27, 0.19).lerp(Color(0.17, 0.38, 0.23), t)
		var hi := Color(0.24, 0.47, 0.25).lerp(Color(0.40, 0.60, 0.29), t)
		for j in sides:
			var a := TAU * (j + 0.5 * (i % 2)) / sides
			var b := TAU * (j + 1.0 + 0.5 * (i % 2)) / sides
			var m := (a + b) * 0.5
			var pa := Vector3(cos(a) * r * 0.74, y + 0.25, sin(a) * r * 0.74)
			var pb := Vector3(cos(b) * r * 0.74, y + 0.25, sin(b) * r * 0.74)
			var tip := Vector3(cos(m) * r, y - 0.35, sin(m) * r)
			var top := Vector3(0, y + h, 0)
			for v: Array in [[pa, lo], [top, hi], [tip, lo.lerp(hi, 0.35)], [tip, lo.lerp(hi, 0.35)], [top, hi], [pb, lo]]:
				var p: Vector3 = v[0]
				st.set_normal((Vector3(p.x, 0, p.z).normalized() * (0.0 if p == top else 1.0) + Vector3(cos(m), 1.1, sin(m)) * 0.6).normalized())
				st.set_color(v[1])
				st.set_uv(Vector2(-1, -1))
				st.add_vertex(p)
	return _leafy(st)


## Geschichteter Fels mit Gras auf der flachen Oberseite
static func rock() -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const SIDES := 9
	var rings: Array = [[-0.8, 1.75], [0.5, 1.65], [0.62, 1.45], [1.35, 1.3], [1.45, 1.05], [2.0, 0.85]]
	var at := func(k: int, i: int) -> Vector3:
		var a := TAU * (i % SIDES) / SIDES
		var w := 1.0 + 0.24 * sin(a * 2.0 + 0.8) + 0.13 * sin(a * 3.0 + k * 0.35) + 0.06 * sin(a * 7.0)
		return Vector3(cos(a) * rings[k][1] * w + rings[k][0] * 0.14, rings[k][0] * (1.0 + 0.10 * sin(a + 1.0)), sin(a) * rings[k][1] * w)
	for k in rings.size() - 1:
		var c := Color(0.47, 0.46, 0.47) if k % 2 == 0 else Color(0.64, 0.62, 0.59)
		for i in SIDES:
			var p := [at.call(k, i), at.call(k + 1, i), at.call(k, i + 1), at.call(k + 1, i + 1)]
			_facet(st, p[0], p[1], p[2], c.lightened(0.06 * (i % 3)))
			_facet(st, p[2], p[1], p[3], c.lightened(0.06 * (i % 3)))
	var top := Vector3(0.28, 2.12, 0)
	for i in SIDES:
		_facet(st, at.call(rings.size() - 1, i), top, at.call(rings.size() - 1, i + 1), Color(0.55, 0.68, 0.30))
	return _leafy(st)


static func _facet(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, col: Color) -> void:
	var n := (c - a).cross(b - a).normalized()
	for p: Vector3 in [a, b, c]:
		st.set_normal(n)
		st.set_color(col)
		st.set_uv(Vector2(-1, -1))
		st.add_vertex(p)


## Dichtes Büschel aus gebogenen Halmen: unten dunkel, Spitzen hell.
## Fern reichen weniger, dafür breitere Halme aus je einem Dreieck.
static func tuft(near: bool, mat: Material) -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var blades := 9 if near else 6
	for i in blades:
		var a := i * 2.39996
		var root := Vector3(cos(a), 0, sin(a)) * 0.62 * sqrt((i + 0.5) / blades)
		var bend := Vector3.RIGHT.rotated(Vector3.UP, rng.randf() * TAU)
		var side := bend.cross(Vector3.UP) * rng.randf_range(0.045, 0.07)
		var h := rng.randf_range(0.6, 1.0)
		var mid := root + Vector3(0, h * 0.55, 0) + bend * h * 0.10
		var tip := root + Vector3(0, h, 0) + bend * h * 0.36
		var g := rng.randf_range(0.94, 1.06)
		if not near:
			side *= 1.6
			for v: Array in [[root - side, 0.80], [root + side, 0.80], [tip, 1.26]]:
				st.set_normal(Vector3.UP)
				st.set_color(Color(v[1] * g, v[1] * g, v[1] * g * 0.96))
				st.add_vertex(v[0])
			continue
		for v: Array in [[root - side, 0.74], [root + side, 0.74], [mid + side * 0.7, 1.0], [root - side, 0.74], [mid + side * 0.7, 1.0], [mid - side * 0.7, 1.0],
				[mid - side * 0.7, 1.0], [mid + side * 0.7, 1.0], [tip, 1.26]]:
			st.set_normal(Vector3.UP)
			st.set_color(Color(v[1] * g, v[1] * g, v[1] * g * 0.96))
			st.add_vertex(v[0])
	st.set_material(mat)
	return st.commit()


# --- Unter Wasser -------------------------------------------------------------------

static var _sea_life := {}


## 0 = Korallenbusch, 1 = Tang, 2 = kleiner Fischschwarm
static func sea_life(kind: int) -> Mesh:
	if _sea_life.has(kind):
		return _sea_life[kind]
	var rng := RandomNumberGenerator.new()
	rng.seed = 11 + kind
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var face := func(pts: Array[Vector3], sway: Array[float], c: Color) -> void:
		var n := (pts[2] - pts[0]).cross(pts[1] - pts[0]).normalized()
		for i in 3:
			st.set_normal(n)
			st.set_color(c)
			st.set_uv(Vector2(0, sway[i]))
			st.add_vertex(pts[i])
	match kind:
		0:
			for i in 9:
				var a := i * 2.4
				var lean := Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.3, 1.5)
				var top := lean + Vector3.UP * rng.randf_range(1.2, 3.0)
				var c: Color = [Color(1.0, 0.45, 0.50), Color(1.0, 0.66, 0.35), Color(0.80, 0.45, 0.95)][i % 3]
				for k in 4:
					var p := Vector3(cos(k * TAU / 4), 0, sin(k * TAU / 4)) * 0.28
					var q := Vector3(cos((k + 1) * TAU / 4), 0, sin((k + 1) * TAU / 4)) * 0.28
					face.call([p + lean * 0.2, q + lean * 0.2, top + p] as Array[Vector3], [0.0, 0.0, 0.0] as Array[float], c)
					face.call([q + lean * 0.2, top + q, top + p] as Array[Vector3], [0.0, 0.0, 0.0] as Array[float], c.lightened(0.15))
					face.call([top + p, top + q, top + Vector3.UP * 0.35] as Array[Vector3], [0.0, 0.0, 0.0] as Array[float], c.lightened(0.4))
		1:
			for i in 6:
				var a := i * 2.4
				var foot := Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.1, 0.9)
				var side := Vector3(-sin(a), 0, cos(a)) * 0.28
				var tall := rng.randf_range(4.0, 8.5)
				for k in 4:
					var lo := k / 4.0
					var hi := (k + 1) / 4.0
					var p := foot + Vector3.UP * tall * lo
					var q := foot + Vector3.UP * tall * hi
					var c := Color(0.13, 0.42, 0.30).lerp(Color(0.45, 0.80, 0.42), hi)
					face.call([p - side * (1.0 - lo), p + side * (1.0 - lo), q - side * (1.0 - hi)] as Array[Vector3], [lo * 3.0, lo * 3.0, hi * 3.0] as Array[float], c)
					face.call([p + side * (1.0 - lo), q + side * (1.0 - hi), q - side * (1.0 - hi)] as Array[Vector3], [lo * 3.0, hi * 3.0, hi * 3.0] as Array[float], c)
		2:
			for i in 9:
				var m := Vector3(rng.randf_range(-3, 3), rng.randf_range(-1.2, 1.2), rng.randf_range(-3.5, 3.5))
				var c: Color = [Color(1.0, 0.72, 0.25), Color(0.95, 0.96, 1.0), Color(0.35, 0.85, 1.0)][i % 3]
				var nose := m + Vector3(0, 0, -0.75)
				var back := m + Vector3(0, 0, 0.5)
				for s: float in [-1.0, 1.0]:
					var flank := m + Vector3(0.14 * s, 0, -0.1)
					face.call([nose, m + Vector3(0, 0.32, -0.05), flank] as Array[Vector3], [0.0, 0.0, 0.0] as Array[float], c.lightened(0.2))
					face.call([nose, flank, m + Vector3(0, -0.32, -0.05)] as Array[Vector3], [0.0, 0.0, 0.0] as Array[float], c)
					face.call([m + Vector3(0, 0.32, -0.05), back, flank] as Array[Vector3], [0.0, 1.0, 0.0] as Array[float], c)
					face.call([flank, back, m + Vector3(0, -0.32, -0.05)] as Array[Vector3], [0.0, 1.0, 0.0] as Array[float], c.darkened(0.1))
				face.call([back, m + Vector3(0, 0.3, 0.95), m + Vector3(0, -0.3, 0.95)] as Array[Vector3], [1.0, 2.5, 2.5] as Array[float], c.darkened(0.15))
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/sea_life.gdshader")
	mat.set_shader_parameter("swims", kind == 2)
	st.set_material(mat)
	_sea_life[kind] = st.commit()
	return _sea_life[kind]
