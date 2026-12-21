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


static func _finish(st: SurfaceTool) -> Mesh:
	st.generate_normals()
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/foliage.gdshader")
	mat.next_pass = outline(1.0)
	st.set_material(mat)
	return st.commit()


static func _ring_shape(st: SurfaceTool, rings: Array, sides: int, col_lo: Color, col_hi: Color) -> void:
	st.set_smooth_group(0)
	for r in rings.size() - 1:
		var lo: Vector2 = rings[r]
		var hi: Vector2 = rings[r + 1]
		var ca := col_lo.lerp(col_hi, float(r) / (rings.size() - 1))
		var cb := col_lo.lerp(col_hi, float(r + 1) / (rings.size() - 1))
		for i in sides:
			var a0 := TAU * i / sides + r * 0.35
			var a1 := TAU * (i + 1) / sides + r * 0.35
			var b0 := a0 + 0.35
			var b1 := a1 + 0.35
			var p0 := Vector3(cos(a0) * lo.x, lo.y, sin(a0) * lo.x)
			var p1 := Vector3(cos(a1) * lo.x, lo.y, sin(a1) * lo.x)
			var q0 := Vector3(cos(b0) * hi.x, hi.y, sin(b0) * hi.x)
			var q1 := Vector3(cos(b1) * hi.x, hi.y, sin(b1) * hi.x)
			for v: Array in [[p0, ca], [p1, ca], [q0, cb], [p1, ca], [q1, cb], [q0, cb]]:
				st.set_color(v[1])
				st.add_vertex(v[0])


static func pine() -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var bark := Color(0.42, 0.29, 0.22)
	_ring_shape(st, [Vector2(0.45, -0.5), Vector2(0.3, 3.0)], 6, bark, bark)
	for i in 3:
		var y := 2.0 + i * 2.4
		var r := 2.7 - i * 0.65
		_ring_shape(st, [Vector2(0.2, y + 0.3), Vector2(r, y), Vector2(0.0, y + 3.8)], 8,
			Color(0.1, 0.32, 0.27), Color(0.25, 0.56, 0.38))
	return _finish(st)


static func round_tree() -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var bark := Color(0.5, 0.36, 0.28)
	_ring_shape(st, [Vector2(0.5, -0.5), Vector2(0.28, 3.6)], 6, bark, bark)
	_ring_shape(st, [Vector2(0.3, 3.0), Vector2(2.3, 3.9), Vector2(2.9, 5.6), Vector2(2.0, 7.4), Vector2(0.0, 8.3)], 9,
		Color(0.72, 0.33, 0.24), Color(0.98, 0.7, 0.36))
	return _finish(st)


static func rock() -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_ring_shape(st, [Vector2(1.5, -0.6), Vector2(1.6, 0.5), Vector2(0.9, 1.4), Vector2(0.0, 1.6)], 6,
		Color(0.45, 0.43, 0.48), Color(0.72, 0.68, 0.68))
	return _finish(st)


static func tuft() -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 5:
		var a := TAU * i / 5.0 + i * 0.4
		var out := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-out.z, 0, out.x) * 0.07
		var base := out * 0.14
		var tip := out * 0.42 + Vector3(0, 0.75 + 0.12 * (i % 3), 0)
		for v: Array in [[base - side, 0.82], [base + side, 0.82], [tip, 1.12]]:
			st.set_normal(Vector3.UP)
			st.set_color(Color(v[1], v[1], v[1]))
			st.add_vertex(v[0])
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/grass.gdshader")
	st.set_material(mat)
	return st.commit()
