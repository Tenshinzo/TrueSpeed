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


## Einfache Farbe für kleine Teile
static func toon(c: Color, _line := 1.0) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/toon.gdshader")
	mat.set_shader_parameter("color", c)
	return mat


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
