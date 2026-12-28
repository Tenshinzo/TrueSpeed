class_name MotionBlur
extends CompositorEffect
## Bewegungsunschärfe der Umgebung. Die Bewegung kommt aus der Tiefe und der Kamera des letzten
## Bildes; der Runner selbst bleibt scharf.

const GROUP := 8

var samples := 10
var strength := 0.5
var _rd: RenderingDevice
var _shader: RID
var _pipe: RID
var _linear: RID
var _nearest: RID
var _mutex := Mutex.new()
var _push := PackedFloat32Array()      ## vom Spiel, je Bild
var _last := Transform3D()
var _last_tan := 0.0
var _live := false


func _init() -> void:
	effect_callback_type = CompositorEffect.EFFECT_CALLBACK_TYPE_POST_TRANSPARENT
	access_resolved_color = true
	access_resolved_depth = true
	RenderingServer.call_on_render_thread(_build)


## Vom Hauptthread nach dem Bewegen der Kamera. shift = Verschiebung des Ursprungs seit dem letzten Bild
## spot = Runner, up = oben für seinen Kasten, high = Höhe über dem Boden
func feed(cam: Camera3D, spot: Vector3, up: Vector3, fwd: Vector3, high: float, shift: Vector3, delta: float) -> void:
	var now := cam.global_transform
	var tang := tan(deg_to_rad(cam.fov) * 0.5)
	_last.origin -= shift
	var move := _last.affine_inverse() * now
	# Nach einem Sprung der Kamera gibt es nichts zu verwischen.
	var calm := not _live or move.origin.length() > 120.0
	var p := now.affine_inverse() * spot
	var u := now.basis.inverse() * up
	var f := now.basis.inverse() * fwd
	# Belichtung wie bei 60 Bildern pro Sekunde, egal wie schnell das Spiel läuft
	var open := 0.0 if calm else strength * clampf(0.0167 / maxf(delta, 0.001), 0.2, 4.0)
	var b := move.basis
	_mutex.lock()
	_push = PackedFloat32Array([b.x.x, b.x.y, b.x.z, f.x, b.y.x, b.y.y, b.y.z, f.y, b.z.x, b.z.y, b.z.z, f.z,
		move.origin.x, move.origin.y, move.origin.z, high, p.x, p.y, p.z, 0, tang, _last_tan if _live else tang, cam.near, cam.far,
		open, samples, 0, 0, u.x, u.y, u.z, 0])
	_mutex.unlock()
	_last = now
	_last_tan = tang
	_live = true


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and _rd:
		for r: RID in [_shader, _linear, _nearest]:
			if r.is_valid():
				_rd.free_rid(r)


func _build() -> void:
	_rd = RenderingServer.get_rendering_device()
	if not _rd:
		return
	var file: RDShaderFile = load("res://shaders/motion_blur.glsl")
	_shader = _rd.shader_create_from_spirv(file.get_spirv())
	if not _shader.is_valid():
		return
	_pipe = _rd.compute_pipeline_create(_shader)
	var s := RDSamplerState.new()
	_nearest = _rd.sampler_create(s)
	s.min_filter = RenderingDevice.SAMPLER_FILTER_LINEAR
	s.mag_filter = RenderingDevice.SAMPLER_FILTER_LINEAR
	_linear = _rd.sampler_create(s)


func _render_callback(_type: int, data: RenderData) -> void:
	_mutex.lock()
	var push := _push.duplicate()
	_mutex.unlock()
	if not _pipe.is_valid() or push.is_empty() or push[24] < 0.01:
		return
	var buffers: RenderSceneBuffersRD = data.get_render_scene_buffers()
	if not buffers:
		return
	var size := buffers.get_internal_size()
	if size.x == 0 or size.y == 0:
		return
	if not buffers.has_texture(&"blur", &"copy"):
		buffers.create_texture(&"blur", &"copy", RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT,
			RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT | RenderingDevice.TEXTURE_USAGE_STORAGE_BIT, RenderingDevice.TEXTURE_SAMPLES_1, size, 1, 1, true, false)
	var color := buffers.get_color_layer(0)
	var depth := buffers.get_depth_layer(0)
	var copy := buffers.get_texture_slice(&"blur", &"copy", 0, 0, 1, 1)
	push[26] = size.x
	push[27] = size.y
	_run(push, color, depth, copy, size)
	push[25] = 0.0
	_run(push, copy, depth, color, size)


## samples = 0 kopiert nur zurück
func _run(push: PackedFloat32Array, from: RID, depth: RID, to: RID, size: Vector2i) -> void:
	var a := RDUniform.new()
	a.uniform_type = RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE
	a.binding = 0
	a.add_id(_linear)
	a.add_id(from)
	var b := RDUniform.new()
	b.uniform_type = RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE
	b.binding = 1
	b.add_id(_nearest)
	b.add_id(depth)
	var c := RDUniform.new()
	c.uniform_type = RenderingDevice.UNIFORM_TYPE_IMAGE
	c.binding = 2
	c.add_id(to)
	var bytes := push.to_byte_array()
	var list := _rd.compute_list_begin()
	_rd.compute_list_bind_compute_pipeline(list, _pipe)
	_rd.compute_list_bind_uniform_set(list, UniformSetCacheRD.get_cache(_shader, 0, [a, b, c]), 0)
	_rd.compute_list_set_push_constant(list, bytes, bytes.size())
	_rd.compute_list_dispatch(list, ceili(float(size.x) / GROUP), ceili(float(size.y) / GROUP), 1)
	_rd.compute_list_end()
