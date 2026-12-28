class_name Graphics
extends Node
## Grafikeinstellungen: merken, anwenden, Voreinstellungen. Eigene Datei user://graphics.cfg.
## Keine davon ändert, was man über Gefahr oder Ziele sieht: Nachtgrenze, Leuchttürme und
## Mitspieler bleiben auf jeder Stufe gleich weit sichtbar.

signal changed

const FILE := "user://graphics.cfg"
const ENGINE := "user://engine.cfg"          ## liest Godot schon beim Start (project_settings_override)
const PRESETS: Array[String] = ["Low", "Medium", "High", "Ultra"]
const CUSTOM := 4
const FAR_GROUP := &"fernsicht"             ## Teile mit einer Sichtweite, die mitwächst

const NAMES := {
	distance = ["3 km", "6 km", "10 km", "16 km"],
	detail = ["Low", "Medium", "High", "Ultra"],
	grass = ["Off", "Short", "Medium", "Far", "Very far"],
	shadows = ["Low", "Medium", "High", "Ultra"],
	corners = ["Off", "On", "Fine"],
	particles = ["Few", "Some", "All"],
	smoothing = ["Off", "FXAA", "FSR 2", "TAA"],
	blur = ["Screen edges only", "Medium", "High", "Ultra"],
	water = ["Flat", "Waves nearby", "Waves far", "Waves very far"],
	mist = ["Beams only", "Coarse", "Fine", "Very fine"],
	mirror = ["Sky only", "Half resolution", "Full resolution"],
}
const DISTANCE: Array[float] = [3000.0, 6000.0, 10000.0, 16000.0]
const TREES: Array[int] = [3, 4, 6, 8]       ## Felder zu 390 m
const SPLIT: Array[float] = [1.6, 1.9, 2.2, 2.5]
const GRASS: Array[Vector2] = [Vector2.ZERO, Vector2(35, 0.35), Vector2(65, 0.6), Vector2(105, 1.0), Vector2(150, 1.0)]   ## Meter, Dichte
const SHADOW: Array[Vector2i] = [Vector2i(60, 1024), Vector2i(120, 2048), Vector2i(200, 4096), Vector2i(350, 4096)]
const PARTICLES: Array[float] = [0.35, 0.65, 1.0]
const SAMPLES: Array[int] = [0, 6, 10, 16]
const WAVES: Array[float] = [0.0, 150.0, 400.0, 800.0]   ## so weit bewegt sich das Meer wirklich
const MIST: Array[Vector2i] = [Vector2i.ZERO, Vector2i(64, 48), Vector2i(96, 64), Vector2i(144, 96)]   ## Raster des Nebels
const LIMITS: Array[int] = [0, 30, 60, 90, 120, 144]

## Reihe wie PRESETS. scale = interne Auflösung in Prozent
const LEVELS: Array[Dictionary] = [
	{distance = 0, detail = 0, grass = 1, shadows = 0, corners = 0, particles = 0, smoothing = 1, blur = 0, water = 0, mist = 0, mirror = 0, scale = 67.0},
	{distance = 1, detail = 1, grass = 2, shadows = 1, corners = 1, particles = 1, smoothing = 2, blur = 1, water = 1, mist = 1, mirror = 0, scale = 67.0},
	{distance = 2, detail = 2, grass = 3, shadows = 2, corners = 1, particles = 2, smoothing = 2, blur = 2, water = 2, mist = 2, mirror = 1, scale = 77.0},
	{distance = 3, detail = 3, grass = 4, shadows = 3, corners = 2, particles = 2, smoothing = 3, blur = 3, water = 3, mist = 3, mirror = 2, scale = 100.0},
]
## Gilt neben den Voreinstellungen
const OTHER := {strength = 50.0, glow = 50.0, fullscreen = true, vsync = true, limit = 0, fov = 68.0, show_fps = false, auto_scale = false, tested = false}

static var share := 1.0          ## Anteil der normalen Sichtweite für Bauteile

var values := {}
var main: Node
var fps_label: Label
var _config := ConfigFile.new()
var _scale := 1.0                ## was die automatische Auflösung gerade nimmt
var _wait := 0.0
var _blur: MotionBlur


static func modern() -> bool:
	return RenderingServer.get_current_rendering_method() != "gl_compatibility"


func _init() -> void:
	values = LEVELS[2].duplicate()
	values.merge(OTHER)


func load_file(path := FILE) -> void:
	if _config.load(path) != OK:
		# Bis zum Leistungstest eine vorsichtige Wahl nach Bildschirmgröße
		var size := DisplayServer.screen_get_size()
		values.merge(LEVELS[2 if modern() else 1], true)
		if size.y > 1500:
			values.scale = 67.0
		return
	for key: String in values:
		var v: Variant = _config.get_value("graphics", key, values[key])
		if typeof(v) == typeof(values[key]):
			if NAMES.has(key):
				v = clampi(v, 0, NAMES[key].size() - 1)
			values[key] = v
	values.scale = clampf(values.scale, 50.0, 100.0)
	values.fov = clampf(values.fov, 55.0, 90.0)
	values.limit = clampi(values.limit, 0, LIMITS.size() - 1)


func store() -> void:
	if DisplayServer.get_name() == "headless":
		return
	for key: String in values:
		_config.set_value("graphics", key, values[key])
	_config.save(FILE)


func preset() -> int:
	for i in LEVELS.size():
		if LEVELS[i].keys().all(func(k: String) -> bool: return values[k] == LEVELS[i][k]):
			return i
	return CUSTOM


func use_preset(i: int) -> void:
	values.merge(LEVELS[i], true)
	apply()
	store()
	changed.emit()


func put(key: String, value: Variant) -> void:
	values[key] = value
	apply()
	store()
	changed.emit()


## Eine Einstellung wirkt nur mit der stärkeren Technik
static func needs_modern(key: String) -> bool:
	return key in ["corners", "blur", "auto_scale", "mist", "mirror"]


## Schreibt alles in Szene und Fenster
func apply() -> void:
	apply_scene(values)
	if DisplayServer.get_name() == "headless" or main.bot.is_valid():
		return
	var mode := DisplayServer.WINDOW_MODE_FULLSCREEN if values.fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
	var now := DisplayServer.window_get_mode()
	if values.fullscreen and now != mode or not values.fullscreen and now in [DisplayServer.WINDOW_MODE_FULLSCREEN, DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN]:
		DisplayServer.window_set_mode(mode)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if values.vsync else DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = LIMITS[values.limit]


## Nur das Bild, ohne Fenster: Damit probiert auch der Leistungstest.
func apply_scene(v: Dictionary) -> void:
	var view: Viewport = main.get_viewport()
	var planet: Planet = main.planet
	var sight: float = DISTANCE[v.distance]
	planet.sight = sight
	planet.split = SPLIT[v.detail]
	planet.tree_radius = TREES[v.distance]
	planet.set_grass(GRASS[v.grass].x, GRASS[v.grass].y)
	main.daylight.sight = sight
	main.places.near = clampf(sight * 0.9, 4500.0, 11000.0)
	share = clampf(sight / 10000.0, 0.55, 1.3)
	for n in get_tree().get_nodes_in_group(FAR_GROUP):
		_range(n)
	main.daylight.sun.directional_shadow_max_distance = SHADOW[v.shadows].x
	RenderingServer.directional_shadow_atlas_set_size(SHADOW[v.shadows].y, true)
	main.lamps.most = [3, 6, 10, 16][v.detail]
	main.particle_share(PARTICLES[v.particles])
	main.cam.base_fov = v.fov
	main.daylight.waves = WAVES[v.water]
	main.motes.share = PARTICLES[v.particles]
	var env: Environment = main.daylight.env
	env.glow_intensity = v.glow / 50.0 * 0.45
	env.glow_enabled = v.glow > 0.5
	_scale = v.scale / 100.0
	view.scaling_3d_scale = _scale
	view.use_taa = false
	view.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
	view.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	view.msaa_3d = Viewport.MSAA_DISABLED
	if not modern():
		view.msaa_3d = Viewport.MSAA_DISABLED if v.smoothing == 0 else (Viewport.MSAA_2X if v.smoothing == 1 else Viewport.MSAA_4X)
		main.hud.edge_blur = v.strength / 50.0
		return
	match v.smoothing:
		1: view.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
		2: view.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR2
		3:
			if v.scale < 99.0:
				view.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR2
			else:
				view.use_taa = true
	env.ssao_enabled = v.corners > 0
	RenderingServer.environment_set_ssao_quality(RenderingServer.ENV_SSAO_QUALITY_HIGH if v.corners == 2 else RenderingServer.ENV_SSAO_QUALITY_MEDIUM, v.corners < 2, 0.5, 2, 50.0, 300.0)
	env.volumetric_fog_enabled = v.mist > 0
	if v.mist:
		RenderingServer.environment_set_volumetric_fog_volume_size(MIST[v.mist].x, MIST[v.mist].y)
		RenderingServer.environment_set_volumetric_fog_filter_active(true)
	env.ssr_enabled = v.mirror > 0
	RenderingServer.environment_set_ssr_half_size(v.mirror < 2)
	if _blur == null:
		_blur = MotionBlur.new()
		var c := Compositor.new()
		c.compositor_effects = [_blur]
		main.cam.compositor = c
	_blur.samples = SAMPLES[v.blur]
	_blur.strength = v.strength / 100.0
	_blur.enabled = _blur.samples > 0 and v.strength > 0.5
	main.hud.edge_blur = v.strength / 50.0 if v.blur == 0 else 0.0


func _range(n: GeometryInstance3D) -> void:
	n.visibility_range_end = n.get_meta(&"far") * share
	n.visibility_range_begin = n.get_meta(&"from", 0.0) * share


## Sichtweite eines Bauteils, die mit der Einstellung wächst
static func ranged(n: GeometryInstance3D, far: float) -> void:
	n.set_meta(&"far", far)
	n.visibility_range_end = far * share
	n.visibility_range_begin = n.get_meta(&"from", 0.0) * share
	n.add_to_group(FAR_GROUP)


func _process(delta: float) -> void:
	if fps_label:
		fps_label.visible = values.show_fps
		if values.show_fps:
			fps_label.text = "%d fps" % Engine.get_frames_per_second()
	_auto_scale(delta)


## Hält die Bildrate, indem es die interne Auflösung nachregelt. FSR 2 gleicht das aus.
func _auto_scale(delta: float) -> void:
	if not values.auto_scale or not modern():
		return
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = 0.5
	var view := main.get_viewport()
	var rid := view.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(rid, true)
	var ms := RenderingServer.viewport_get_measured_render_time_gpu(rid)
	var goal := 1000.0 / maxf(LIMITS[values.limit] if values.limit else 60, 30) * 0.88
	var most: float = values.scale / 100.0
	if ms > goal:
		_scale = maxf(_scale - 0.05, 0.5)
	elif ms < goal * 0.75:
		_scale = minf(_scale + 0.05, most)
	if absf(view.scaling_3d_scale - _scale) > 0.01:
		view.scaling_3d_scale = _scale


## Grafiktechnik für den nächsten Start
static func set_method(use_modern: bool) -> void:
	var c := ConfigFile.new()
	c.load(ENGINE)
	c.set_value("rendering", "renderer/rendering_method", "forward_plus" if use_modern else "gl_compatibility")
	c.save(ENGINE)
