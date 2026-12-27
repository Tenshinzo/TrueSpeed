class_name Daylight
extends Node3D
## Sonne, Himmel, Nebel und Umgebungslicht. Die Sonne umrundet den Planeten normal in 30 Minuten.
## Wie lange es wo dunkel ist, bestimmt Shade.

static var day := 1800.0         ## Sekunden pro Tag, je Welt wählbar (World.PACES)

var sight := 10000.0              ## Sichtweite aus den Grafikeinstellungen
var sun_dir := Vector3.UP
var sun_lon := 0.0
var sun: DirectionalLight3D
var env := Environment.new()
var _sky := ShaderMaterial.new()
var _moon: DirectionalLight3D
var _drift := Vector2.ZERO


func _ready() -> void:
	_sky.shader = preload("res://shaders/sky.gdshader")
	_sky.set_shader_parameter("noise_tex", MeshKit.noise_texture())
	var sky := Sky.new()
	sky.sky_material = _sky
	sky.radiance_size = Sky.RADIANCE_SIZE_32
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	if Graphics.modern():
		# Die Farben sind so abgestimmt, wie sie das ältere Verfahren zeigt.
		env.adjustment_enabled = true
		env.adjustment_color_correction = tone()
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_depth_begin = 120.0
	env.fog_depth_curve = 0.62
	env.fog_sky_affect = 0.0
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 170.0
	sun.directional_shadow_split_1 = 0.18
	add_child(sun)
	_moon = DirectionalLight3D.new()
	_moon.light_color = Color(0.55, 0.68, 1.0)
	add_child(_moon)


static func tone() -> GradientTexture1D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array()
	var at := PackedFloat32Array()
	var tones := PackedColorArray()
	for i in 65:
		var x := pow(i / 64.0, 1.5)
		var y := pow((x + 0.055) / 1.055, 2.4) if x > 0.04045 else x / 12.92
		at.append(x)
		tones.append(Color(y, y, y))
	g.offsets = at
	g.colors = tones
	var t := GradientTexture1D.new()
	t.use_hdr = true
	t.width = 1024
	t.gradient = g
	return t


## Stellt die Uhr: part = Anteil des hellen Tages, der hier schon vorbei ist
func start_at(up: Vector3, part: float) -> void:
	sun_lon = atan2(-up.z, up.x) - (part * 2.0 - 1.0) * PI * (1.0 - Shade.night_share(up.y))


## eye = Höhe der Kamera, unter null ist sie im Meer
func update(up: Vector3, move: Vector3, alt: float, eye: float, delta: float) -> void:
	sun_lon -= TAU / Daylight.day * delta
	sun_lon = wrapf(sun_lon, -PI, PI)
	sun_dir = Shade.sun_at(up, sun_lon)
	var e := sun_dir.dot(up)
	var day := smoothstep(0.12, 0.5, e)
	var night := smoothstep(0.02, -0.22, e)
	var dusk := (1.0 - day) * (1.0 - night)

	_aim(sun, sun_dir, up)
	sun.light_energy = 0.82 * smoothstep(-0.03, 0.08, e)
	sun.visible = sun.light_energy > 0.01
	sun.light_color = Color(1.0, 0.72, 0.50).lerp(Color(1.0, 0.95, 0.84), day)
	_aim(_moon, (up * 1.2 - sun_dir).normalized(), up)
	_moon.light_energy = 0.27 * night
	_moon.visible = night > 0.01

	var horizon := _mix3(Color(0.70, 0.87, 0.95), Color(1.0, 0.70, 0.55), Color(0.20, 0.23, 0.42), day, dusk, night)
	var zenith := _mix3(Color(0.20, 0.50, 0.88), Color(0.40, 0.42, 0.74), Color(0.05, 0.06, 0.18), day, dusk, night)
	env.ambient_light_color = _mix3(Color(0.62, 0.72, 0.95), Color(0.74, 0.62, 0.86), Color(0.30, 0.34, 0.72), day, dusk, night)
	env.ambient_light_energy = lerpf(0.55, 0.45, night)
	env.fog_light_color = Color(pow(horizon.r, 1.2), pow(horizon.g, 1.2), pow(horizon.b, 1.2))
	env.fog_depth_begin = 120.0
	env.fog_depth_end = sight * 1.05 + maxf(alt, 0.0) * 3.0
	env.fog_depth_curve = 0.62
	env.fog_sky_affect = 0.0
	if eye < -0.5:
		# Unter Wasser: blaugrün, mit der Tiefe dunkler, Sicht nur ein paar hundert Meter
		env.fog_light_color = Color(0.05, 0.36, 0.50).lerp(Color(0.02, 0.17, 0.33), clampf(-eye / 60.0, 0.0, 1.0)) * lerpf(1.0, 0.45, night)
		env.fog_depth_begin = 4.0
		env.fog_depth_end = 420.0
		env.fog_depth_curve = 0.8
		env.fog_sky_affect = 1.0

	var east := Vector3.UP.cross(up)
	east = east.normalized() if east.length() > 0.01 else Vector3.RIGHT
	var north := up.cross(east)
	_drift += Vector2(move.dot(east), move.dot(north)) * 0.00003
	_sky.set_shader_parameter("up_dir", up)
	_sky.set_shader_parameter("east", east)
	_sky.set_shader_parameter("north", north)
	_sky.set_shader_parameter("sun_dir", sun_dir)
	_sky.set_shader_parameter("horizon_color", Vector3(horizon.r, horizon.g, horizon.b))
	_sky.set_shader_parameter("zenith_color", Vector3(zenith.r, zenith.g, zenith.b))
	_sky.set_shader_parameter("glow_color", Vector3(1.0, 0.62, 0.35).lerp(Vector3(1.0, 0.9, 0.7), day))
	_sky.set_shader_parameter("night", night)
	_sky.set_shader_parameter("drift", _drift)


static func _aim(l: DirectionalLight3D, dir: Vector3, up: Vector3) -> void:
	var side := up if absf(dir.dot(up)) < 0.98 else up.cross(Vector3(0.3, 0.7, 0.2)).normalized()
	l.basis = Basis.looking_at(-dir, side)


static func _mix3(a: Color, b: Color, c: Color, x: float, y: float, z: float) -> Color:
	var s := x + y + z * (1.0 - x)
	return Color((a.r * x + b.r * y + c.r * z) / s, (a.g * x + b.g * y + c.g * z) / s, (a.b * x + b.b * y + c.b * z) / s)
