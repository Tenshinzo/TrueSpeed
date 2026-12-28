extends SceneTree
## Nimmt die kurzen Filme für die Einführung im laufenden Spiel auf und legt sie als Bildbögen ab.
## godot --path . --resolution 960x540 --windowed --fixed-fps 60 -s tools/clips.gd [-- name name ...]

const COLUMNS := LessonCard.COLUMNS
const COUNT := LessonCard.COUNT
const PLAIN := Rect2(0.13, 0.2, 0.74, 0.74)       ## Ausschnitt, damit der Runner groß genug ist
const WITH_HUD := Rect2(0.30, 0.29, 0.70, 0.70)
const EACH := 5                  ## Spielbilder je Filmbild, also 12 je Sekunde

## hall und from = Startplatz im Bunker, warm = Sekunden Anlauf vor der Aufnahme
const TAKES := {
	bunker = {hall = 9, from = 60.0, gear = 1, speed = 24.0, warm = 1.0},
	walk = {hall = 0, from = 22.0, gear = 0, speed = 8.0, warm = 0.5},
	board = {hall = 1, from = 10.0, gear = 0, speed = 8.0, warm = 1.0},
	steer = {hall = 2, from = 0.0, gear = 1, speed = 58.0, warm = 0.7},
	brake = {hall = 3, from = 10.0, gear = 1, speed = 52.0, warm = 1.0},
	drift = {hall = 4, from = 40.0, gear = 1, speed = 58.0, warm = 0.6},
	jump = {hall = 5, from = 30.0, gear = 1, speed = 50.0, warm = 0.8},
	surf = {hall = 6, from = 80.0, gear = 1, speed = 52.0, warm = 1.0},
	wall = {hall = 7, from = 20.0, gear = 1, speed = 52.0, warm = 0.6},
	energy = {hall = 8, from = 30.0, gear = 1, speed = 22.0, warm = 1.2, hud = true},
	shift = {hall = 9, from = 120.0, gear = 1, speed = 38.0, warm = 0.6, hud = true},
	fly = {speed = 420.0, height = 260.0, part = 0.3, town = 5},
	night = {speed = 300.0, height = 900.0, part = 1.02, town = 4},
	city = {speed = 45.0, height = 0.0, part = 0.97, town = 5},
}

var _main: Node
var _take := {}
var _time := 0.0


func _initialize() -> void:
	_main = load("res://scenes/main.tscn").instantiate()
	_main.bot = _play
	RenderingServer.render_loop_enabled = false
	root.add_child(_main)
	_run.call_deferred()


func _run() -> void:
	var g: Graphics = _main.graphics
	g.values.merge(Graphics.LEVELS[2], true)
	g.values.scale = 100.0
	g.apply_scene(g.values)
	DirAccess.make_dir_recursive_absolute("res://assets/clips")
	var names := OS.get_cmdline_user_args()
	for id: String in TAKES:
		if names and not names.has(id):
			continue
		_take = TAKES[id]
		_time = -float(_take.get("warm", 2.0))
		_set_up()
		await _film(id)
	quit()


func _set_up() -> void:
	var r: Runner = _main.runner
	var b: Bunker = _main.bunker
	var in_hall: bool = _take.has("hall")
	_main.hud.visible = _take.has("hud")
	if in_hall:
		if not b.on:
			_main._learn()
		_main.daylight.start_at(r.up, 0.3)
		b._enter(_take.hall)
		b.card.visible = false
		b._place_at((b.course.gates[_take.hall - 1] if _take.hall else 0.0) + _take.from, _take.gear)
		r.speed = _take.speed
		b._goal_box.modulate.a = 0.0
		return
	if b.on:
		b.leave()
	r.no_flight = false
	var town: Vector3 = _main.country.towns[_take.town].dir
	var west := town.cross(Vector3.UP).normalized()
	var d := (town - west * (2600.0 / Planet.RADIUS)).normalized()
	if _take.height == 0.0:
		# Auf den Leuchtturm zu, von außerhalb der Stadt
		var tower: Vector3 = _main.cities.towers[0]
		d = (tower + (tower - town).normalized() * (520.0 / Planet.RADIUS)).normalized()
		west = (tower - d).normalized()
	if _take.height == 0.0:
		_main.world.save_path = ""
		for c: Course in _main.cities.anchors(0):
			_main.world.decide(&"anchor", [c.id], "Runner")
	_main.daylight.start_at(d, _take.part)
	r.place(d, west)
	_main._settle()
	r.launch(Runner.FLIGHT if _take.height > 0.0 else Runner.BOARD, _take.speed)
	r.skill.energy = 1.0


func _film(id: String) -> void:
	while _time < 0.0:
		await process_frame
	var size := Vector2i(LessonCard.FRAME)
	var sheet := Image.create(size.x * COLUMNS, size.y * ceili(float(COUNT) / COLUMNS), false, Image.FORMAT_RGB8)
	for k in COUNT:
		for i in EACH - 1:
			await process_frame
		RenderingServer.render_loop_enabled = true
		await process_frame
		await RenderingServer.frame_post_draw
		RenderingServer.render_loop_enabled = false
		var img := root.get_texture().get_image()
		img.convert(Image.FORMAT_RGB8)
		var cut := WITH_HUD if _take.has("hud") else PLAIN
		var full := Vector2(img.get_size())
		img = img.get_region(Rect2i(Vector2i(cut.position * full), Vector2i(cut.size * full)))
		img.resize(size.x, size.y, Image.INTERPOLATE_LANCZOS)
		sheet.blit_rect(img, Rect2i(Vector2i.ZERO, size), Vector2i(k % COLUMNS, k / COLUMNS) * size)
	sheet.save_webp("res://assets/clips/%s.webp" % id, true, 0.8)
	print("Bild ", id)


## Fährt vor, was der Film zeigen soll.
func _play(_m: Node, delta: float) -> void:
	if _take.is_empty():
		return
	_time += delta
	var r: Runner = _main.runner
	r.drift_held = false
	r.dive_held = false
	r.jump_held = false
	if not _take.has("hall"):
		var fly: bool = _take.height > 0.0
		r.move_input = Vector2(sin(_time * 1.6) * 0.8 if fly else 0.0, 1.0)
		if fly:
			r.speed = _take.speed
			if _time < 0.0:
				r.alt = maxf(r.floor_height, 0.0) + _take.height
				r.climb = 0.0
		return
	var c: Course = _main.bunker.course
	var at := c.locate(r.up)
	if at == null:
		return
	var w := c.wall[clampi(int((at.s + r.speed * 0.35) / Course.STEP), 0, c.wall.size() - 1)]
	var u := w * (at.half + 1.0) if w and not r.wall_side else 0.0
	var goal := c.dir_at(minf(at.s + clampf(r.speed * 0.5, 10.0, 60.0), c.length), u)
	r.aim = (goal - r.up * goal.dot(r.up)).normalized()
	var gas := 1.0
	match int(_take.hall):
		0: _main.cam.look(Vector2(cos(_time * 2.6) * 0.022, 0.0), r)
		1:
			if _time > 0.5 and r.gear == Runner.RUN:
				r.shift_up()
		3: gas = 1.0 if _time < 0.4 else -1.0
		4:
			var bend := absf(wrapf(c.yaw_at(at.s + 60.0) - c.yaw_at(at.s), -PI, PI))
			r.drift_held = bend > 0.15 and r.skill.charge < 0.98
		6: r.dive_held = c.alt_at(at.s + 12.0) - c.alt_at(at.s) < -0.5
		9:
			if _time > 0.6 and r.shift_ready >= 0.4 and _take.has("hud"):
				r.shift_up()
	r.move_input = Vector2(w * 0.5 if w and r.airborne else 0.0, gas)
