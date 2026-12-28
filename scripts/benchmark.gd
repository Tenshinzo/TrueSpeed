class_name Benchmark
extends CanvasLayer
## Leistungstest: drei Orte, an denen das Bild besonders teuer ist, und je Ort die Suche nach der
## höchsten Stufe, die 60 Bilder pro Sekunde mit etwas Luft schafft. Das Spiel steht solange.

signal finished(levels: Dictionary, report: String)      ## leer = abgebrochen

const TARGET_MS := 13.0          ## 60 Bilder pro Sekunde wären 16,7 ms
const SHOT := 0.8                ## Sekunden Messung je Versuch
const SETTLE := 0.35

## Zwischenstufen von schwach nach stark, jeweils nur die Änderungen zur Stufe davor
const STEPS: Array[Dictionary] = [
	{distance = 0, detail = 0, grass = 1, shadows = 0, corners = 0, particles = 0, smoothing = 1, blur = 0, water = 0, mist = 0, mirror = 0, scale = 50.0},
	{scale = 67.0, smoothing = 2},
	{distance = 1, detail = 1, grass = 2, shadows = 1, particles = 1, blur = 1, water = 1},
	{corners = 1, detail = 2, distance = 2, particles = 2, mist = 1},
	{shadows = 2, grass = 3, blur = 2, water = 2},
	{scale = 77.0, mist = 2, mirror = 1},
	{distance = 3, detail = 3, grass = 4, shadows = 3, blur = 3, water = 3, mist = 3},
	{corners = 2, scale = 100.0, smoothing = 3, mirror = 2},
]

var running := false
var main: Node
var graphics: Graphics
var _skip := false
var _title := Label.new()
var _bar := ProgressBar.new()


func _ready() -> void:
	layer = 60
	visible = false
	var back := ColorRect.new()
	back.color = Color(0.05, 0.05, 0.12, 0.72)
	back.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	back.offset_top = -170.0
	add_child(back)
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 24)
	box.add_theme_constant_override("separation", 12)
	back.add_child(box)
	_title.add_theme_font_size_override("font_size", 28)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_title)
	_bar.show_percentage = false
	_bar.custom_minimum_size.y = 10
	box.add_child(_bar)
	var hint := Label.new()
	hint.text = "Finding the best graphics settings for your PC. Esc skips the test."
	hint.modulate.a = 0.7
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size", 20)
	box.add_child(hint)


func _input(event: InputEvent) -> void:
	if running:
		if event.is_action_pressed("ui_cancel"):
			_skip = true
		get_viewport().set_input_as_handled()


static func level(i: int) -> Dictionary:
	var v := {}
	for k in i + 1:
		v.merge(STEPS[k], true)
	return v


func run() -> void:
	if running:
		return
	running = true
	_skip = false
	visible = true
	var before := graphics.values.duplicate()
	var planet: Planet = main.planet
	var cam: Camera3D = main.cam
	var at := PackedFloat64Array([planet.ox, planet.oy, planet.oz])
	var view := cam.global_transform
	var fov := cam.fov
	var lon: float = main.daylight.sun_lon
	main.hud.visible = false
	main.runner.visible = false
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var rid := cam.get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(rid, true)
	var towns: Array = main.country.towns
	# [Name, Ort, Höhe, Tempo, Anteil des Tages]
	var scenes: Array[Array] = [["City at night", towns[5].dir, 14.0, 20.0, 1.25], ["Grass at dusk", (towns[0].dir as Vector3 + Vector3(0.018, 0.0, 0.012)).normalized(), 3.0, 60.0, 0.97],
		["Flight at Mach 3", (towns[0].dir as Vector3 + Vector3(-0.02, 0.05, 0.03)).normalized(), 260.0, 1000.0, 0.4]]
	var best := STEPS.size() - 1
	var cpu := 0.0
	for s in scenes.size():
		var low := 0
		var top := best
		while low < top and not _skip:
			var mid := (low + top + 1) >> 1
			var ms := await _measure(scenes[s], mid, rid, s)
			cpu = maxf(cpu, ms.y)
			if ms.x <= TARGET_MS:
				low = mid
			else:
				top = mid - 1
			_bar.value = 100.0 * (s + 1.0 - float(top - low) / STEPS.size()) / scenes.size()
		best = low
		if _skip:
			break
	var sound := _sound_cost()
	RenderingServer.viewport_set_measure_render_time(rid, false)
	graphics.values = before
	graphics.apply()
	planet.recenter(Vector3(at[0] - planet.ox, at[1] - planet.oy, at[2] - planet.oz))
	main.daylight.sun_lon = lon
	cam.global_transform = view
	cam.fov = fov
	main.runner.visible = true
	main.hud.visible = true
	planet.load_all(main.runner.position)
	main.places.fill(main.runner.up)
	visible = false
	running = false
	var report := "Graphics card: %s\nSound needs %.1f%% of one processor core." % [RenderingServer.get_video_adapter_name(), sound * 100.0]
	if cpu > TARGET_MS:
		report += "\nYour processor is the limit here, not the graphics card (%.0f ms per frame)." % cpu
	finished.emit({} if _skip else level(best), report)


## x = Grafikkarte, y = Prozessor, beide in Millisekunden
func _measure(scene: Array, step: int, rid: RID, number: int) -> Vector2:
	_title.text = "%d / 3   %s" % [number + 1, scene[0]]
	var planet: Planet = main.planet
	var v := graphics.values.duplicate()
	v.merge(level(step), true)
	graphics.apply_scene(v)
	var d: Vector3 = scene[1]
	var ground := maxf(planet.height(d * Planet.RADIUS), 0.0)
	planet.recenter(planet.from_dir(d, ground + scene[2]))
	planet.load_all(Vector3.ZERO)
	main.places.fill(d)
	main.daylight.start_at(d, scene[4])
	var cam: Camera3D = main.cam
	var ahead := d.cross(Vector3.UP).normalized()
	var t := 0.0
	var gpu := 0.0
	var cpu := 0.0
	var n := 0
	while t < SETTLE + SHOT and not _skip:
		await get_tree().process_frame
		var delta := get_process_delta_time()
		t += minf(delta, 0.1)
		var p: Vector3 = ahead * scene[3] * t
		p = planet.at_altitude(p, maxf(planet.floor_alt(p), ground) + scene[2])
		cam.global_transform = Transform3D(Basis.looking_at(ahead, d) * Basis(Vector3.RIGHT, -0.08), p)
		cam.fov = graphics.values.fov + minf(scene[3] * 0.03, 29.0)
		planet.update_around(p, ahead * scene[3], delta)
		main.country.collect()
		main.daylight.update(d, Vector3.ZERO, ground + scene[2], ground + scene[2], delta)
		if t > SETTLE:
			gpu += RenderingServer.viewport_get_measured_render_time_gpu(rid)
			cpu += RenderingServer.viewport_get_measured_render_time_cpu(rid) + RenderingServer.get_frame_setup_time_cpu()
			n += 1
	if n == 0:
		return Vector2.ZERO
	# Manche Treiber melden keine Grafikzeit, dann zählt die ganze Bilddauer.
	gpu /= n
	cpu /= n
	return Vector2(gpu if gpu > 0.05 else SHOT * 1000.0 / n, cpu)


## Anteil eines Prozessorkerns, den die Musik braucht
func _sound_cost() -> float:
	var player: AudioStreamPlayer = main.music.find_children("*", "AudioStreamPlayer", true, false).front() if main.music.get_child_count() else null
	if not player or not player.stream:
		return 0.0
	var play := player.stream.instantiate_playback()
	if not play:
		return 0.0
	play.start(0.0)
	var from := Time.get_ticks_usec()
	play.mix_audio(1.0, int(AudioServer.get_mix_rate()))
	return (Time.get_ticks_usec() - from) / 1000000.0
