class_name Models
## Fertige Modelle aus assets/models (gebaut mit tools/models/build.py). Jedes Modell wird einmal
## geladen und trägt seine vereinfachten Fassungen für die Ferne schon in sich.

const PLAIN := "solid"

static var _meshes := {}
static var _mats := {}
static var _noise: Texture2D


static func noise() -> Texture2D:
	if not _noise:
		_noise = MeshKit.noise_texture()
	return _noise


static func mesh(title: String) -> ArrayMesh:
	if _meshes.has(title):
		return _meshes[title]
	var m := ArrayMesh.new()
	var f := FileAccess.open_compressed("res://assets/models/%s.tsm" % title, FileAccess.READ, FileAccess.COMPRESSION_ZSTD)
	var b := StreamPeerBuffer.new()
	b.data_array = f.get_buffer(f.get_length())
	for p in b.get_32():
		var kind := b.get_utf8_string()
		var n := b.get_32()
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = _take(b, n * 12).to_vector3_array()
		a[Mesh.ARRAY_NORMAL] = _take(b, n * 12).to_vector3_array()
		a[Mesh.ARRAY_TEX_UV] = _take(b, n * 8).to_vector2_array()
		a[Mesh.ARRAY_COLOR] = _take(b, n * 16).to_color_array()
		a[Mesh.ARRAY_CUSTOM0] = _take(b, n * 4)
		a[Mesh.ARRAY_INDEX] = _take(b, b.get_32() * 4).to_int32_array()
		var lods := {}
		for l in b.get_32():
			var size := b.get_float()
			lods[size] = _take(b, b.get_32() * 4).to_int32_array()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], lods, Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
		m.surface_set_name(p, kind)
		m.surface_set_material(p, material(kind))
	_meshes[title] = m
	return m


static func _take(b: StreamPeerBuffer, n: int) -> PackedByteArray:
	return b.get_data(n)[1]


static func material(kind: String) -> ShaderMaterial:
	if not _mats.has(kind):
		_mats[kind] = own(kind)
	return _mats[kind]


## Eigenes Material, wenn sich Farbe oder Leuchten ändern soll
static func own(kind: String) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	match kind:
		"glass": mat.shader = preload("res://shaders/glass.gdshader")
		"facade": mat.shader = preload("res://shaders/facade.gdshader")
		"face":
			mat.shader = preload("res://shaders/face.gdshader")
			mat.set_shader_parameter("faces", preload("res://assets/models/faces.png"))
		"leaf": mat.shader = preload("res://shaders/leaf.gdshader")
		"reveal": mat.shader = preload("res://shaders/kit_reveal.gdshader")
		_: mat.shader = preload("res://shaders/kit.gdshader")
	if kind in ["solid", "reveal"]:
		mat.set_shader_parameter("noise_tex", noise())
	return mat


## Stellt ein Modell auf. mat ersetzt das Material der festen Teile.
static func put(parent: Node3D, title: String, at := Transform3D.IDENTITY, mat: ShaderMaterial = null) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = mesh(title)
	n.transform = at
	if mat:
		for i in n.mesh.get_surface_count():
			if n.mesh.surface_get_name(i) == PLAIN:
				n.set_surface_override_material(i, mat)
	parent.add_child(n)
	return n


## Nahes Modell, ab "swap" Metern das einfache, sichtbar bis "far"
static func pair(parent: Node3D, title: String, at: Transform3D, swap: float, far: float) -> void:
	var near := put(parent, title, at)
	Graphics.ranged(near, swap)
	var away := put(parent, title + "_far", at)
	away.set_meta(&"from", swap)
	away.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	Graphics.ranged(away, far)
