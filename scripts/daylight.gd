class_name Daylight
extends Node3D
## Sonne, Himmel, Nebel und Umgebungslicht. Die Sonne umrundet den Planeten normal in 30 Minuten.
## Wie lange es wo dunkel ist, bestimmt Shade.

static var day := 1800.0         ## Sekunden pro Tag, je Welt wählbar (World.PACES)

var waves := 400.0                ## So weit bewegt sich das Meer wirklich
var sight := 10000.0              ## Sichtweite aus den Grafikeinstellungen
var sun_dir := Vector3.UP
var sun_lon := 0.0
var still := false                ## im Bunker bleibt die Zeit stehen
var sun: DirectionalLight3D
var env := Environment.new()
var _sky := ShaderMaterial.new()
var _moon: DirectionalLight3D
var _drift := Vector2.ZERO


func _ready() -> void:
	_sky.shader = preload("res://shaders/sky.gdshader")
	_sky.set_shader_parameter("noise_tex", Models.noise())
	var sky := Sky.new()
	sky.sky_material = _sky
	sky.radiance_size = Sky.RADIANCE_SIZE_32
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	# Das Himmelslicht rechnen die Materialien selbst (look.gdshaderinc). Das hier gilt nur für den Rest.
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_white = 6.0
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.05
	env.adjustment_saturation = 1.08
	env.glow_enabled = true
	env.glow_intensity = 0.45
	env.glow_bloom = 0.02
	env.glow_hdr_threshold = 1.3
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	env.ssao_radius = 1.4
	env.ssao_intensity = 2.0
	# Sichtbares Licht in der Luft, nur nah. In der Ferne übernimmt der gewöhnliche Dunst.
	env.volumetric_fog_length = 260.0
	env.volumetric_fog_detail_spread = 2.2
	env.volumetric_fog_gi_inject = 0.0
	env.volumetric_fog_ambient_inject = 0.0
	env.volumetric_fog_sky_affect = 0.0
	env.volumetric_fog_anisotropy = 0.55
	env.volumetric_fog_temporal_reprojection_amount = 0.85
	# Gespiegelt wird, was schon im Bild ist: Küste und Häuser im Wasser, Laternen in Pfützen
	env.ssr_max_steps = 48
	env.ssr_fade_in = 0.12
	env.ssr_fade_out = 2.0
	env.ssr_depth_tolerance = 0.6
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
	to_screen(env)


## Das ältere Verfahren gibt das linear gerechnete Bild unverändert aus, es käme zu dunkel an.
## Eine Farbkurve am Ende gleicht das aus.
static func to_screen(e: Environment) -> void:
	if Graphics.modern():
		return
	var g := Gradient.new()
	var at := PackedFloat32Array()
	var tones := PackedColorArray()
	for i in 65:
		var x := pow(i / 64.0, 2.2)
		at.append(x)
		tones.append(Color(x, x, x).linear_to_srgb())
	g.offsets = at
	g.colors = tones
	var curve := GradientTexture1D.new()
	curve.width = 1024
	curve.gradient = g
	e.adjustment_enabled = true
	e.adjustment_color_correction = curve


## Farben des Moodboards: Tag, Dämmerung, Nacht
static var _tones := {
	zenith = _three("2a63b8", "2b3a78", "1a1548"), mid = _three("6ea6dd", "7a6bb0", "46358a"),
	horizon = _three("f1dcc0", "ff9d6b", "8a5fa6"), floor = _three("8a7a5c", "4a3340", "3a2d5c"),
	lit = _three("fff3df", "ffb59a", "8a78b8"), dim = _three("8f9fc4", "4b4478", "2c2358"),
	glow = _three("ffe2b0", "ff9a50", "3a2c60"), sun = _three("fff0d2", "ffb074", "ffb074"),
}


static func _three(a: String, b: String, c: String) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for t: String in [a, b, c]:
		var l := Color(t).srgb_to_linear()
		out.append(Vector3(l.r, l.g, l.b))
	return out


## Stellt die Uhr: part = Anteil des hellen Tages, der hier schon vorbei ist
func start_at(up: Vector3, part: float) -> void:
	sun_lon = atan2(-up.z, up.x) - (part * 2.0 - 1.0) * PI * (1.0 - Shade.night_share(up.y))


## eye = Höhe der Kamera, unter null ist sie im Meer
func update(up: Vector3, move: Vector3, alt: float, eye: float, delta: float) -> void:
	if not still:
		sun_lon -= TAU / Daylight.day * delta
	sun_lon = wrapf(sun_lon, -PI, PI)
	sun_dir = Shade.sun_at(up, sun_lon)
	var e := sun_dir.dot(up)
	var day := smoothstep(0.06, 0.42, e)
	var night := smoothstep(0.02, -0.22, e)
	var now := {}
	for key: String in _tones:
		var t: Array[Vector3] = _tones[key]
		now[key] = t[1].lerp(t[0], day).lerp(t[2], night)

	_aim(sun, sun_dir, up)
	sun.light_energy = lerpf(2.6, 3.1, day) * smoothstep(-0.03, 0.10, e)
	sun.visible = sun.light_energy > 0.01
	sun.light_color = _color(now.sun)
	_aim(_moon, (up * 1.2 - sun_dir).normalized(), up)
	_moon.light_energy = 0.75 * night
	_moon.visible = night > 0.01
	env.tonemap_exposure = lerpf(lerpf(0.80, 0.78, day), 1.35, night)

	env.ambient_light_color = _color((now.mid as Vector3).lerp(now.zenith, 0.35))
	env.ambient_light_energy = 1.0
	env.fog_light_color = _color((now.horizon as Vector3).lerp(now.mid, 0.45))
	env.fog_sun_scatter = 0.25 * (1.0 - night)
	# Tief stehende Sonne und Laternen bei Nacht zeichnen Strahlen, mittags ist die Luft klar.
	env.volumetric_fog_density = lerpf(0.0034, 0.0009, day)
	env.volumetric_fog_albedo = _color((now.horizon as Vector3).lerp(Vector3.ONE, 0.5))
	env.fog_depth_begin = 120.0
	env.fog_depth_end = sight * 1.05 + maxf(alt, 0.0) * 3.0
	env.fog_depth_curve = 0.62
	env.fog_sky_affect = 0.0
	if eye < -0.5:
		# Unter Wasser: blaugrün, mit der Tiefe dunkler, Sicht nur ein paar hundert Meter
		env.fog_light_color = Color(0.05, 0.36, 0.50).lerp(Color(0.03, 0.20, 0.38), clampf(-eye / 60.0, 0.0, 1.0)) * lerpf(1.0, 0.45, night)
		env.fog_depth_begin = 4.0
		env.fog_depth_end = 420.0
		env.fog_depth_curve = 0.8
		env.fog_sky_affect = 1.0

	var east := Vector3.UP.cross(up)
	east = east.normalized() if east.length() > 0.01 else Vector3.RIGHT
	var north := up.cross(east)
	_drift += Vector2(move.dot(east), move.dot(north)) * 0.00003
	_sky.set_shader_parameter("east", east)
	_sky.set_shader_parameter("north", north)
	_sky.set_shader_parameter("drift", _drift)
	_sky.set_shader_parameter("cloud_lit", now.lit)
	_sky.set_shader_parameter("cloud_dim", now.dim)
	_sky.set_shader_parameter("air", 0.55 * day + 0.15 * (1.0 - night) * (1.0 - day))
	RenderingServer.global_shader_parameter_set("sea_state", Vector3(fposmod(-sun_lon / TAU, 1.0) * Daylight.day, Daylight.day, waves))
	for g: Array in [["sky_up", up], ["sky_sun", sun_dir], ["sky_zenith", now.zenith], ["sky_mid", now.mid], ["sky_horizon", now.horizon],
			["sky_floor", now.floor], ["sky_glow", now.glow * (1.0 - night * 0.7)], ["sky_night", night]]:
		RenderingServer.global_shader_parameter_set(g[0], g[1])


static func _color(v: Vector3) -> Color:
	return Color(v.x, v.y, v.z).linear_to_srgb()


static func _aim(l: DirectionalLight3D, dir: Vector3, up: Vector3) -> void:
	var side := up if absf(dir.dot(up)) < 0.98 else up.cross(Vector3(0.3, 0.7, 0.2)).normalized()
	l.basis = Basis.looking_at(-dir, side)
