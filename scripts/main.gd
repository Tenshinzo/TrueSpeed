extends Node3D
## Baut die Szene auf und verbindet Eingabe, Figur, Kamera, Planet und Ton.

const RECENTER := 2000.0

var planet := Planet.new()
var master := Master.new()
var ghosts := Ghosts.new()
var tour := Tour.new()
var roads := Roads.new()
var places := Places.new()
var country := Country.new()
var runner := Runner.new()
var cam := ChaseCamera.new()
var hud := Hud.new()
var sounds := Sounds.new()
var daylight := Daylight.new()
var lamps := Lamps.new()
var night_side := NightSide.new()
var net := Net.new()
var mic := Mic.new()
var updater := Updater.new()
var courier := Courier.new()
var courses := Courses.new()
var trial := Trial.new()
var music := Music.new()
var ambience := Ambience.new()
var pack := Pack.new()
var finds := Finds.new()
var camps := Camps.new()
var relics := Relics.new()
var journal := Journal.new()
var team := Team.new()
var shade := Shade.new()
var fade := Fade.new()
var cities := Cities.new()
var world := World.new()
var graphics := Graphics.new()
var benchmark := Benchmark.new()
var motes := Motes.new()
var intro := Intro.new()
var bunker := Bunker.new()
var clicks := Clicks.new()
var lessons := Lessons.new()
var drills := Drills.new()
var tag := Tag.new()
var duo := Duo.new()
var _first_start := false
var _moved := Vector3.ZERO       ## Verschiebung des Ursprungs seit dem letzten Bild
var _eye := Vector3.ZERO         ## Kamera im letzten Bild
var _amounts := {}               ## Teilchen bei voller Einstellung
var _city_beam: MeshInstance3D   ## Lichtsäule über dem nächsten Ziel in der Stadt
var _city_goal := Vector3.ZERO   ## Punkt, den das Spiel selbst gesetzt hat
var _goal_wait := 0.0
var _light_wait := 0.0
var _light := 1.0               ## Licht am Ort des Runners, alle paar Bilder neu
var _gloom := 0.0               ## Sekunden ohne Sonne
var _dark := 0.0                ## weich: für Musik und Bild
var _beam: MeshInstance3D        ## Lichtsäule über dem Ziel der Lieferung
var _lost_beam: MeshInstance3D   ## Lichtsäule über verlorener Ladung
var _lost_box: Node3D
var auto_run := false
var _held := Vector2.ZERO       ## Eingabe, die beim Öffnen von Menü oder Karte anlag
var _was_busy := false
var _ceiling_wait := 0.0
var _home := Vector3.UP
var _home_heading := Vector3.FORWARD
var bot := Callable()           ## Nur für Tests: ersetzt die Eingabe

var _shadow: MeshInstance3D
var _trails: Array[Ribbon] = []
var _dust: CPUParticles3D
var _splash: CPUParticles3D
var _thump: CPUParticles3D        ## Staub nach harter Landung
var _cone: MeshInstance3D
var _ring: MeshInstance3D
var _boom_time := 10.0
var _flash: MeshInstance3D       ## Lichtring bei der Verwandlung
var _flash_time := 10.0
var _sparks: CPUParticles3D


func _ready() -> void:
	Controls.setup()
	add_child(daylight)
	add_child(lamps)
	add_child(night_side)
	add_child(planet)
	courses.setup(planet)
	planet.courses = courses
	shade.setup(planet)
	add_child(shade)
	places.setup(planet, roads)
	country.setup(planet, places)
	planet.country = country
	planet.roads = roads
	roads.setup(planet, PackedVector3Array(country.towns.map(func(t: Dictionary) -> Vector3: return t.dir)))
	planet.ways_open.connect(func() -> void: runner.highways = planet.highways)
	world.roads = roads
	cities.world = world
	cities.setup(planet, country, courses, places)
	shade.cities = cities
	shade.camps = camps
	night_side.setup(planet, shade)
	if bot.is_valid():
		# Die Testfahrer finden alle Highways fertig vor.
		world.save_path = ""
		for way in roads.links:
			world.data["way/" + way.id] = "Tester"
		_show_ways()
		_find_ramp()
	else:
		_home = cities.start
		_home_heading = _toward_city(_home)
	drills.planet = planet
	drills.country = country
	drills.courses = courses
	drills.runner = runner
	drills.trial = trial
	if bot.is_valid():
		drills.save_path = ""
	drills.setup(places)
	add_child(drills)
	add_child(world)
	world.setup(daylight, cities)
	for c in courses.list:
		CourseModel.put(c, places)
	if courses.bunker:
		CourseModel.put(courses.bunker, places)
	add_child(places)
	add_child(finds)
	add_child(camps)
	relics.planet = planet
	relics.country = country
	relics.journal = journal
	relics.runner = runner
	relics.setup()
	add_child(relics)
	runner.planet = planet
	runner.roads = roads
	runner.courses = courses
	add_child(runner)
	add_child(cam)
	cam.near = 0.25
	cam.far = 30000.0
	cam.make_current()
	add_child(sounds)
	add_child(music)
	ambience.planet = planet
	ambience.country = country
	add_child(ambience)
	_build_effects()
	hud.places = places
	hud.runner = runner
	hud.trial = trial
	if bot.is_valid():
		trial.save_path = ""
	add_child(trial)
	trial.setup(runner, courses)
	graphics.main = self
	hud.menu.graphics = graphics
	hud.menu.test_picked.connect(_test_pc)
	hud.menu.guide_toggled.connect(func(on: bool) -> void: hud.guide.enabled = on)
	hud.menu.guide_reset.connect(hud.guide.forget)
	if bot.is_valid():
		hud.guide.save_path = ""
	hud.menu.calm_toggled.connect(func(on: bool) -> void: cam.calm = on)
	hud.cities = cities
	hud.menu.world = world
	hud.menu.cities = cities
	_build_look()
	_build_net()
	_build_goods()
	_build_courier()
	_build_trial()
	_build_world()
	_build_fade()
	_build_team()
	_build_master()
	_build_extras()
	hud.guide.cam = cam
	lessons.setup(self)
	if not bot.is_valid():
		graphics.load_file()
	add_child(hud)
	add_child(graphics)
	graphics.fps_label = hud.fps
	graphics.apply()
	motes.planet = planet
	add_child(motes)
	benchmark.main = self
	benchmark.graphics = graphics
	add_child(benchmark)
	benchmark.finished.connect(_on_tested)
	add_child(intro)
	add_child(clicks)
	hud.menu.visibility_changed.connect(func() -> void: clicks.swing(hud.menu.visible))
	hud._globe_back.visibility_changed.connect(func() -> void: clicks.swing(hud.map_open))
	intro.finished.connect(_on_intro_over)
	hud.menu.intro_picked.connect(_play_intro)
	add_child(bunker)
	bunker.setup(self)
	bunker.finished.connect(_on_bunker_over)
	hud.menu.may_visit = bunker.open_for_friends
	hud.menu.in_lesson = func() -> bool: return bunker.on
	hud.menu.lesson_picked.connect(func(play: bool) -> void:
		hud.open_menu(false)
		if play:
			_learn()
		elif bunker.on:
			bunker.skip()
		else:
			hud.guide.learn(Bunker.KNOWN)
			hud.toast("Tutorial skipped, you can join other worlds now"))

	planet.shifted.connect(_on_shifted)
	runner.stepped.connect(sounds.step)
	runner.jumped.connect(sounds.whoosh.bind(1.6))
	runner.landed.connect(_on_landed)
	runner.gear_changed.connect(_on_gear)
	runner.shift_denied.connect(func(v: float) -> void: hud.toast("Only from %s km/h" % Hud._thousands(roundi(v * 3.6 / 10.0) * 10)))
	runner.boomed.connect(_on_boom)
	runner.splashed.connect(_on_splash)
	runner.rail_changed.connect(_on_rail)
	runner.road_changed.connect(func(text: String) -> void:
		sounds.whoosh(1.3)
		if text:
			hud.toast(text.to_upper(), Hud.CYAN))
	runner.ceiling_reached.connect(_on_ceiling)
	runner.crashed.connect(_on_crash)
	runner.bounced.connect(_on_bounce)
	runner.bumped.connect(func(impact: float) -> void:
		sounds.thud(impact)
		cam.bump(clampf(impact * 0.01, 0.02, 0.25)))
	runner.wall_changed.connect(func(on: bool) -> void:
		sounds.whoosh(1.5 if on else 1.1)
		cam.kick(0.35))
	runner.tunnel_denied.connect(func() -> void: hud.toast("The only way out of the tunnel is an exit"))
	if bot.is_valid():
		restart()
	else:
		world.load_own()
		camps.refresh()
		_show_ways()
		_set_dawn()
		if world.fresh:
			_new_world(1)
		else:
			_spawn(world.where)
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		if not graphics.values.tested and DisplayServer.get_name() != "headless":
			_first_start = true
			_test_pc.call_deferred()
		elif not hud.guide.knows("intro") and DisplayServer.get_name() != "headless":
			_play_intro.call_deferred()
		elif not hud.guide.knows(Bunker.KNOWN) and DisplayServer.get_name() != "headless":
			_learn.call_deferred()


# --- Vorgeschichte ----------------------------------------------------------------

func _play_intro() -> void:
	if net.active():
		hud.toast("Leave the world first, the intro stops your game")
		return
	hud.open_menu(false)
	hud.visible = false
	music.hush(true)
	intro.run()


func _on_intro_over() -> void:
	hud.guide.learn("intro")
	hud.visible = true
	music.hush(false)
	if hud.guide.knows(Bunker.KNOWN):
		hud.toast("STAY IN THE LIGHT", Beacon.FIRE)
	else:
		_learn()


# --- Einführung im Bunker -----------------------------------------------------------

func _learn() -> void:
	if net.active():
		hud.toast("Leave the world first, the tutorial is for you alone", Hud.PINK)
	elif courier.parcels:
		hud.toast("Deliver your cargo first", Hud.PINK)
	elif hud.guide.knows(Bunker.KNOWN) and _light < 0.9:
		hud.toast("Only from a bright place", Hud.PINK)
	else:
		bunker.begin(world.fresh and not hud.guide.knows(Bunker.KNOWN))


func _on_bunker_over(skipped: bool, fresh: bool) -> void:
	courier._refresh()
	if fresh:
		daylight.start_at(country.towns[Cities.ALL[0].town].dir, 0.12)
	if skipped or shade.light(runner.up, runner.alt, daylight.sun_lon) < 0.5:
		_spawn("base" if fresh else world.where)
	hud.toast("STAY IN THE LIGHT", Beacon.FIRE)


# --- Grafik ----------------------------------------------------------------------

func _test_pc() -> void:
	if net.active():
		hud.toast("Leave the world first, the test stops your game")
		return
	hud.open_menu(false)
	benchmark.run()


func _on_tested(found: Dictionary, report: String) -> void:
	# Wer abbricht, wird nicht bei jedem Start wieder gefragt.
	graphics.values.tested = true
	if _first_start:
		# Beim ersten Start zählt der gemessene Vorschlag sofort, danach beginnt die Geschichte.
		_first_start = false
		graphics.values.merge(found, true)
		graphics.apply()
		graphics.changed.emit()
		graphics.store()
		_play_intro()
		return
	graphics.store()
	hud.open_menu(true)
	hud.menu.propose(found, report)


func particle_share(part: float) -> void:
	for p: CPUParticles3D in [_dust, _splash, _thump, _sparks]:
		if not _amounts.has(p):
			_amounts[p] = p.amount
		var n := maxi(4, roundi(_amounts[p] * part))
		if p.amount != n:
			p.amount = n


## Taste R abseits der Strecken. Kein Fluchtweg aus der Nacht: Es geht nur aus dem Licht und ohne Ladung.
func go_back() -> void:
	if bunker.on:
		bunker.retry()
	elif _light < 0.9 or fade.state != Fade.AWAKE:
		hud.toast("You can only go back from a bright place", Hud.PINK)
	elif courier.parcels:
		hud.toast("Not while you're carrying cargo", Hud.PINK)
	else:
		_spawn(world.where if not world.guest else "base")


## An einen sicheren Ort: "base" oder eine helle Stadt
func _spawn(place: String) -> void:
	trial.leave()
	tour.stop()
	drills.stop()
	var d := cities.arrival(place)
	runner.place(d, _toward_city(d))
	runner.skill.reset(1.0)
	runner.skill.light = 1.0
	fade.state = Fade.AWAKE
	fade.forget_places()
	_settle()


## Neue Welt: In der ersten Stadt ist es früher Morgen.
func _new_world(pace: int) -> void:
	if bunker.on:
		bunker.leave()
	daylight.start_at(country.towns[Cities.ALL[0].town].dir, 0.12)
	pack.clear()
	world.begin(pace)
	_spawn("base")


func _toward_city(d: Vector3) -> Vector3:
	var i := maxi(cities.next_city(), 0)
	var to: Vector3 = country.towns[Cities.ALL[i].town].dir
	return (to - d * to.dot(d)).normalized()


## Darf man von hier auf diese Strecke springen? Leer = ja, sonst der Grund.
func ride_block(c: Course) -> String:
	if bunker.on:
		return "Finish or skip the tutorial first"
	if trial_block(c):
		return trial_block(c)
	if runner.up.distance_to(c.dir) * Planet.RADIUS < 5000.0 and fade.state == Fade.AWAKE:
		return ""
	if Cities.city_of(c) >= 0 and not trial.done(c):
		return "Travel there first"
	if courier.parcels:
		return "Not with cargo"
	if _light < 0.9:
		return "Only from a bright place"
	var night := Shade.until_day(c.dir, daylight.sun_lon)
	if night > 0.0 and not shade.haven(c.dir):
		return "Night there for %d:%02d" % [int(night / 60.0), int(night) % 60]
	return ""


## Tests: zurück zur Auffahrt bei gutem Licht
func restart() -> void:
	trial.leave()
	runner.place(_home, _home_heading)
	runner.skill.reset()
	_settle()
	if not net.active():
		daylight.start_at(runner.up, 0.3)


## Springt auf die Startgerade einer Strecke, bereits in Fahrt.
func start_trial(c: Course) -> void:
	# Mitspieler starten nebeneinander statt ineinander.
	trial.place(c, randf_range(-7.0, 7.0) if net.active() else 0.0)
	if c == duo.course:
		runner.skill.energy = 1.0
	_settle()
	if bot.is_valid() and not net.active():
		daylight.start_at(runner.up, 0.3)


## Nach einem Ortswechsel: Kamera, Spuren und Gelände nachziehen
func _settle() -> void:
	auto_run = false
	cam.snap(runner)
	for t in _trails:
		t.reset()
	hud.clear_trail()
	planet.load_all(runner.position)
	places.fill(runner.up)
	_light_wait = 0.0
	shade.update_now(runner.up, daylight.sun_lon)


## Baut Highways auf oder ab, passend zum Stand der Welt.
func _show_ways() -> void:
	var now: Array[Highway] = []
	var altered: Array[Highway] = []
	for way in roads.links:
		var on := world.has("way/" + way.id)
		if on:
			now.append(way)
		if on == (way.get_parent() != null):
			continue
		altered.append(way)
		if on:
			way.build()
			add_child(way)
			places.add_way(way, PackedStringArray([country.towns[way.from].name, country.towns[way.to].name]), str(world.data["way/" + way.id]))
		else:
			remove_child(way)
			places.remove_way(way)
	if altered:
		planet.open_ways(now, altered)


## Startplatz der Testfahrer: grüne Wiese vor einer Auffahrt
func _find_ramp() -> void:
	const RUN_UP := 330.0
	var score := -INF
	for r in roads.ramps:
		if r.from_way:
			continue
		var f := r.along(0.0)
		var d := (r.dirs[0] - f * (RUN_UP / Planet.RADIUS)).normalized()
		var q := d * Planet.RADIUS
		var h := planet.height(q)
		var value := f.dot(Vector3.UP.cross(d)) * -60.0
		if h < 12.0 or h > 170.0 or planet.biome(q) > 0.38 or planet.desert(q) > 0.1:
			value -= 3000.0
		for k in range(1, 9):
			var g := planet.height((d + f * (k * 50.0 / Planet.RADIUS)).normalized() * Planet.RADIUS)
			value -= absf(g - h) + maxf(g - h, 0.0) * 4.0 + (300.0 if g < 4.0 else 0.0)
		if value > score:
			score = value
			_home = d
			_home_heading = f


func _unhandled_input(event: InputEvent) -> void:
	if hud.busy():
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		cam.look(event.relative * cam.mouse_sensitivity, runner)
	elif event.is_action_pressed("jump"):
		runner.press_jump()
	elif event.is_action_pressed("shift_up"):
		runner.shift_up()
	elif event.is_action_pressed("shift_down"):
		runner.shift_down()
	elif event.is_action_pressed("auto_run"):
		auto_run = not auto_run
		hud.toast("Auto ride: " + ("on" if auto_run else "off"))
	elif event.is_action_pressed("help"):
		if duo.active():
			duo.swap()
		else:
			team.help()
	elif event.is_action_pressed("slam"):
		runner.press_slam()
	elif event.is_action_pressed("tool_1"):
		use_tool(Goods.TOOLS[0])
	elif event.is_action_pressed("tool_2"):
		use_tool(Goods.TOOLS[1])
	elif event.is_action_pressed("tool_3"):
		use_tool(Goods.TOOLS[2])
	elif event.is_action_pressed("tool_4"):
		use_tool(Goods.TOOLS[3])
	elif event.is_action_pressed("restart"):
		if trial.active():
			start_trial(trial.course)
		elif drills.on or drills.age < 12.0:
			drills.again()
			_settle()
		else:
			go_back()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and is_node_ready() and not bot.is_valid() and not hud.busy() and not benchmark.running and not intro.running:
		hud.open_menu(true)
	elif what == NOTIFICATION_PREDELETE and roads:
		# Noch nicht gebaute Highways hängen nirgends im Baum.
		for way in roads.links:
			if is_instance_valid(way) and not way.get_parent():
				way.free()


func _process(delta: float) -> void:
	if benchmark.running:
		return
	if hud.menu.visible or intro.running:
		music.calm_down(delta)
	# Allein hält das offene Menü die Welt an, mit Mitspielern läuft sie weiter.
	var halted := not bot.is_valid() and net.state == Net.SOLO and (hud.menu.visible or hud.map_open or intro.running or bunker.card.visible)
	sounds.hush(halted)
	ambience.hush(halted)
	if halted:
		hud.update(delta)
		return
	if bot.is_valid():
		bot.call(self, delta)
	else:
		_read_input(delta)
	_ceiling_wait -= delta
	var before := runner.up
	runner.advance(delta)
	bunker.guard(delta)
	if runner.position.length() > RECENTER:
		planet.recenter(runner.position)
	places.update(runner.up, delta)
	country.collect()
	country.mason_mat.set_shader_parameter("night", smoothstep(0.06, -0.12, daylight.sun_dir.dot(runner.up)))
	planet.update_around(runner.position, runner.velocity(), delta)
	cam.follow(runner, planet, delta)
	if cam.compositor:
		# Am Boden trennt der Hang Runner und Wiese, in der Luft zählt der Hang tief unten nicht mehr.
		var over := planet.normal(runner.position).lerp(runner.up, smoothstep(1.5, 5.0, runner.height_above())).normalized()
		for e: MotionBlur in cam.compositor.compositor_effects:
			e.feed(cam, runner.position, over, runner.fwd, runner.height_above(), _moved, delta)
	motes.update(cam.position, runner, cam.position - _eye + _moved, _light, 1.0 - smoothstep(-0.05, 0.12, daylight.sun_dir.dot(runner.up)), delta)
	motes.visible = not bunker.indoors()
	_eye = cam.position
	_moved = Vector3.ZERO
	var eye := planet.altitude(cam.position)
	planet.set_submerged(eye < -0.5)
	for way in planet.highways:
		way.show_seabed(eye < -0.5 or runner.on_rail)
	_watch_light(delta)
	daylight.still = bunker.on
	daylight.update(runner.up, (runner.up - before) * Planet.RADIUS, runner.alt, eye, delta)
	lamps.update(cam.global_position, smoothstep(0.10, -0.10, daylight.sun_dir.dot(runner.up)), delta)
	runner.model.energy = runner.skill.energy
	night_side.update(runner.up, daylight.sun_lon, delta)
	hud.sun_lon = daylight.sun_lon
	sounds.update(runner, delta)
	sounds.ground = ambience.ground
	ambience.update(runner, _light, Shade.until_night(runner.up, daylight.sun_lon) if not shade.haven(runner.up) else INF, fade.amount(), delta)
	music.on_course = trial.state in [Trial.READY, Trial.RUNNING]
	_dark = move_toward(_dark, 1.0 - _light if runner.skill.night else (1.0 - _light) * 0.6, delta * 0.4)
	music.panic = smoothstep(0.3, 0.05, runner.skill.energy) * (1.0 - _light)
	music.update(runner.speed, runner.skill.flow, _dark, delta)
	bunker.update(delta)
	fade.paused = master.active() or bunker.on
	fade.update(delta)
	world.update(delta)
	_guide_goal(delta)
	if not bunker.on:
		lessons.update(delta)
	net.update(delta, cam.position)
	courier.update(delta)
	finds.sun_lon = daylight.sun_lon
	finds.update(delta)
	camps.update(delta)
	relics.update(delta)
	team.update(delta)
	tag.update(delta)
	sounds.others(net.remotes.values(), cam.position)
	trial.update(delta)
	master.update(delta)
	duo.update(delta)
	drills.update(delta)
	_show_leaders()
	music.finale = mini(master.done, 4) if master.active() and trial.state == Trial.RUNNING else -1
	ghosts.update(delta)
	tour.update(delta)
	hud.update(delta)
	_update_effects(delta)


func _read_input(delta: float) -> void:
	# Menü und Karte halten nichts an: Man fährt geradeaus weiter wie beim Öffnen.
	if hud.busy():
		if not _was_busy:
			_held = Vector2(0, maxf(runner.move_input.y, 0.0))
		_was_busy = true
		runner.move_input = _held
		runner.jump_held = false
		runner.dive_held = false
		runner.drift_held = false
		return
	_was_busy = false
	var v := Input.get_vector("left", "right", "back", "forward")
	if auto_run and v.y >= 0.0:
		v.y = 1.0
	elif v.y < -0.3:
		auto_run = false
	runner.move_input = v
	runner.jump_held = Input.is_action_pressed("jump")
	runner.dive_held = Input.is_action_pressed("dive")
	runner.drift_held = Input.is_action_pressed("drift")
	var look := Input.get_vector("look_left", "look_right", "look_up", "look_down")
	if look != Vector2.ZERO:
		cam.look(look * delta * Vector2(2.8, 1.8), runner)


# --- Zeitlauf und Techniken -----------------------------------------------------

func _build_trial() -> void:
	hud.menu.ride_block = ride_block
	hud.menu.way_picked.connect(func(c: Course) -> void:
		hud.goal = c.dir
		hud.open_menu(false))
	hud.menu.trial_picked.connect(func(c: Course) -> void:
		if ride_block(c):
			return
		hud.open_menu(false)
		start_trial(c))
	runner.skill.scored.connect(func(kind: StringName, chain: int, _gain: float) -> void:
		sounds.technique(kind, chain)
		if kind == Skill.NEAR:
			sounds.swish()
		if kind == Skill.DRIFT or kind == Skill.SURF:
			cam.kick(0.6))
	trial.started.connect(func() -> void: sounds.gate(0))
	trial.passed.connect(func(gate: int, _time: float, _ahead: float) -> void: sounds.gate(gate + 1))
	trial.finished.connect(func(_time: float, medal: int, _record: bool) -> void:
		sounds.finish(medal)
		cam.kick(0.8))
	trial.failed.connect(func(why: String) -> void: hud.toast(why, Hud.PINK))


# --- Städte und Weltstand ---------------------------------------------------------

func _build_world() -> void:
	world.wish = net.wish
	world.spread = net.spread
	world.changed.connect(_on_world)
	world.replaced.connect(func() -> void:
		if world.guest:
			pack.visit()
		else:
			pack.home()
		fade.drop.erase("bag")
		camps.refresh()
		tag.change("tag/it", world.data.get("tag/it", 0))
		_show_ways()
		_set_dawn()
		hud.funds.refresh()
		hud.deliveries.refresh()
		cities.refresh("", false)
		if hud.goal == _city_goal:
			hud.goal = Vector3.ZERO
		_city_goal = Vector3.ZERO)
	net.went_home.connect(func() -> void: _spawn(world.where))
	hud.menu.new_world.connect(func(pace: int) -> void:
		hud.open_menu(false)
		_new_world(pace))
	trial.finished.connect(_on_finished)
	_city_beam = _pillar(Color(Hud.GOAL, 0.3))


## Im Ziel: Der Anker brennt für alle, das Siegel gibt es nur für die eigene Leistung.
func _on_finished(_time: float, _medal: int, _record: bool) -> void:
	var c := trial.course
	_check_gold()
	var city := Cities.city_of(c)
	if city < 0:
		return
	if not cities.anchor_lit(c):
		world.act(&"anchor", [c.id], net.my_name)
	var id: String = Cities.ALL[city].id
	if not trial.has_seal(id) and cities.anchors(city).all(trial.done):
		trial.earn_seal(id)
		_count_seals()
		var moves: Array[String] = ["", "New move: Double Jump. Press Space again in the air", "New move: Slam. Press X high in the air and aim for a downhill"]
		var learned := moves[journal.seals] if journal.seals < moves.size() else "You earned it yourself. It stays with you in every world."
		get_tree().create_timer(9.0 if not cities.anchor_lit(c) or world.guest else 2.5).timeout.connect(func() -> void:
			hud.city.banner("SEAL OF %s" % cities.title(city).to_upper(), learned)
			sounds.finish(4))


func _on_world(key: String, value: Variant) -> void:
	var who := Net.clean(str(value), Net.NAME_LENGTH)
	var part := key.split("/")
	match part[0]:
		"put":
			camps.change(key, value)
		"tag":
			tag.change(key, value)
		"store":
			hud.deliveries.refresh()
			if hud.deliveries.panel_open:
				sounds.stow()
		"job":
			hud.deliveries.refresh()
			if str(value) == "":
				sounds.finish(1)
				hud.toast("The workshop has finished a job", Hud.ONTO)
		"dawn":
			_set_dawn()
			if str(value) != "":
				sounds.triumph()
				hud.city.banner("THE NIGHT IS OVER", "Five Lighthouses, one ray. It never gets dark on this planet again. Thanks to %s" % who)
		"road", "build":
			hud.funds.refresh()
			if part[0] == "build" and str(value) != "":
				sounds.finish(3)
				hud.toast("HIGHWAY PAID, WORK HAS STARTED", Hud.CYAN)
		"way":
			hud.funds.refresh()
			if str(value) != "":
				_show_ways()
				var way := roads.links[Roads.number(part[1])]
				sounds.triumph()
				hud.city.banner("%s IS OPEN" % way.title.to_upper(), "%s and %s are connected. Built by %s" % [country.towns[way.from].name, country.towns[way.to].name, value])
		"base":
			hud.deliveries.refresh()
			hud.toast("THE BASE HAS GROWN", Hud.ONTO)
		"anchor":
			cities.refresh(key, true)
			var c := cities.course(part[1])
			if c:
				sounds.ignite()
				hud.toast("LIGHT ANCHOR LIT" if who == net.my_name else "%s lit the anchor of %s" % [who, c.title], Beacon.FIRE)
		"city":
			for i in Cities.ALL.size():
				if Cities.ALL[i].id == part[1]:
					get_tree().create_timer(1.8).timeout.connect(_celebrate.bind(i, key))


func _celebrate(city: int, key: String) -> void:
	cities.refresh(key, true)
	sounds.triumph()
	cam.kick(0.6)
	runner.skill.flow = 1.0
	hud.city.banner("%s IS SAFE" % cities.title(city).to_upper(), "The Lighthouse burns. Night will never reach this city again.")


## Zeigt zur nächsten Stadt und dort zum Start der nächsten Strecke. Ein selbst gesetzter Punkt geht vor.
func _guide_goal(delta: float) -> void:
	_goal_wait -= delta
	if _goal_wait > 0.0 or bot.is_valid():
		return
	_goal_wait = 1.0
	var to := Vector3.ZERO
	var city := cities.next_city()
	if tour.on:
		return
	if city < 0 and master.course and not world.has("dawn"):
		to = master.course.dir
	if city >= 0:
		to = cities.towers[city]
		if to.distance_to(runner.up) * Planet.RADIUS < 5000.0:
			var best := INF
			for c in cities.anchors(city):
				var way := c.dir.distance_to(runner.up)
				if not cities.anchor_lit(c) and way < best:
					best = way
					to = c.dir
	if to != _city_goal and (hud.goal == _city_goal or hud.goal == Vector3.ZERO):
		hud.goal = to
	_city_goal = to


# --- Licht und Verblassen --------------------------------------------------------

func _watch_light(delta: float) -> void:
	_light_wait -= delta
	if _light_wait <= 0.0:
		_light_wait = 0.1
		var before := _light
		var own := master.light()
		if is_nan(own):
			own = duo.light()
		_light = shade.light(runner.up, runner.alt, daylight.sun_lon) if is_nan(own) else own
		if _light > 0.6:
			if _gloom > 3.0:
				sounds.sunlit()
			_gloom = 0.0
		elif before < 0.3:
			_gloom += 0.1
		for i in Cities.ALL.size():
			music.cities[i] = cities.lit(i)
		var place := cities.haven_name(runner.up)
		runner.skill.night = not is_nan(own) or place == "" and Shade.daylight(runner.up, daylight.sun_lon) < 0.5
		music.calm = place == "base"
		if place and not world.guest:
			world.where = place
	runner.skill.light = move_toward(runner.skill.light, _light, delta * 4.0)
	shade.update(runner.up, daylight.sun_lon, smoothstep(-0.02, 0.05, daylight.sun_dir.dot(runner.up)), delta)


func _build_fade() -> void:
	add_child(fade)
	fade.pack = pack
	fade.setup(runner, courier, planet, daylight, shade)
	fade.drop = courier.lost
	hud.fade = fade
	_lost_box = Node3D.new()
	add_child(_lost_box)
	Places._box(_lost_box, Vector3(1.3, 1.0, 1.3), Vector3.ZERO, MeshKit.toon(SkillUi.LOST, 1.5))
	Places._box(_lost_box, Vector3(1.36, 0.16, 0.4), Vector3.ZERO, MeshKit.toon(Hud.PAPER, 1.5))
	fade.began.connect(func() -> void: sounds.dim())
	fade.saved.connect(func() -> void:
		sounds.technique(&"landing", 3)
		hud.toast("BACK IN THE LIGHT", Hud.ONTO))
	fade.faded.connect(func(lost: bool, forever: bool) -> void:
		trial.leave()
		sounds.crash(20.0)
		if forever:
			hud.toast("Your lost cargo is gone for good", Hud.PINK)
		elif lost:
			hud.toast("Your cargo stayed behind", Hud.PINK))
	fade.woke.connect(_wake)
	fade.found.connect(func(n: int) -> void:
		sounds.finish(2)
		hud.toast("CARGO RECOVERED" if n == 1 else "%d PACKAGES RECOVERED" % n, Hud.ONTO))
	fade.beeped.connect(func(near: float) -> void: sounds.beep(near))


func _wake() -> void:
	var d := fade.wake_place()
	var west := d.cross(Vector3.UP)
	runner.place(d, west.normalized() if west.length() > 0.01 else Vector3.FORWARD)
	runner.skill.reset(0.4)
	runner.skill.light = 1.0
	_settle()


# --- Lieferungen -------------------------------------------------------------

## Sammeln, Lager, Werkstatt und Werkzeug
func _build_goods() -> void:
	if bot.is_valid():
		pack.save_path = ""
	add_child(pack)
	finds.planet = planet
	finds.country = country
	finds.courses = courses
	finds.world = world
	finds.pack = pack
	finds.runner = runner
	camps.planet = planet
	camps.world = world
	camps.runner = runner
	hud.camps = camps
	var ui := hud.deliveries
	ui.pack = pack
	ui.finds = finds
	ui.store.ui = ui
	ui.store.pack = pack
	ui.store.world = world
	ui.store.net = net
	ui.store.cities = cities
	ui.store.runner = runner
	courier.pack = pack
	courier.cities = cities
	world.grant = net.grant
	courier.delivered.connect(func(o: Dictionary, _pay: int) -> void:
		if o.has("haul"):
			world.act(&"haul", [str(o.haul), bool(o.pair)], net.my_name))
	hud.funds.pack = pack
	hud.funds.world = world
	hud.funds.net = net
	hud.funds.roads = roads
	hud.funds.cities = cities
	hud.funds.runner = runner
	hud.funds.courier = courier
	hud.funds.said.connect(func(text: String) -> void: hud.toast(text, Hud.PINK))
	hud.funds.given.connect(sounds.donate)
	net.granted.connect(func(g: StringName, n: int) -> void:
		if g == Goods.COINS:
			courier.earn(n)
			return
		pack.add(g, n, true)
		hud.toast(("Now yours: %s" if g in Goods.GEAR else "Taken: %s") % Goods.title(g), Hud.ONTO)
		sounds.finish(2))
	net.trust_changed.connect(ui.refresh)
	pack.changed.connect(func() -> void:
		runner.skill.battery = 1.33 if pack.gear.has(&"battery") else 1.0
		runner.skill.lamp = 0.75 if pack.gear.has(&"lamp") else 1.0
		ui.refresh())
	finds.taken.connect(func(g: StringName, _n: int) -> void: sounds.gather(g))
	finds.full.connect(func() -> void: hud.toast("Your bag is full. Store it at the base or in a lit city", Hud.PINK))
	ui.said.connect(func(text: String) -> void: hud.toast(text, Hud.PINK))
	ui.tool_used.connect(use_tool)
	camps.launched.connect(func() -> void:
		sounds.whoosh(1.7)
		cam.kick(0.8))
	pack.load_file()


## Fackel, Lampe, Rampe oder Polster benutzen
func use_tool(g: StringName) -> void:
	if not pack.has(g) or runner.down() or runner.swimming or fade.state == Fade.GONE:
		return
	if g == &"padding":
		if courier.parcels.is_empty():
			hud.toast("You carry no packages")
			return
		pack.use(g)
		for o in courier.parcels:
			o.padded = true
		hud.toast("PACKAGES PADDED", Hud.ONTO)
	else:
		if runner.on_rail or runner.on_trial or runner.on_water or g != &"flare" and runner.height_above() > 4.0:
			hud.toast("Not here", Hud.PINK)
			return
		pack.use(g)
		# Die Rampe steht ein Stück voraus, sonst fährt man schon daran vorbei.
		var ahead := 22.0 + runner.speed * 0.6 if g == &"kicker" else 0.0
		world.act(&"put", [g, (runner.up + runner.fwd * (ahead / Planet.RADIUS)).normalized(), runner.fwd], net.my_name)
	sounds.technique(&"landing", 2)


func _build_courier() -> void:
	if bot.is_valid():
		courier.save_path = "user://courier_test.cfg"
	add_child(courier)
	places.towns = country.givers
	hud.deliveries.courier = courier
	courier.changed.connect(_aim_courier)
	courier.setup(planet, country, runner)
	courier.accepted.connect(func(o: Dictionary) -> void:
		sounds.shift(2, false)
		hud.toast("OFF TO " + courier.town_name(o.to).to_upper(), Hud.ONTO))
	courier.delivered.connect(func(_o: Dictionary, _pay: int) -> void: sounds.whoosh(1.5))
	courier.parcel_hurt.connect(func(o: Dictionary, why: String) -> void:
		hud.toast("%s: %s, %d%% left" % [why, o.name, roundi(o.state)], Hud.PINK))
	courier.jumped.connect(func() -> void: hud.toast("Jumped with cargo: half pay"))
	_teach_courier()
	runner.gear_locked.connect(bunker.explain_lock)
	runner.flight_denied.connect(func() -> void:
		hud.toast("This track is board only" if runner.on_trial else "Your cargo is not allowed to fly"))

	_beam = _pillar(Color(Hud.GOAL, 0.34))
	_lost_beam = _pillar(Color(SkillUi.LOST, 0.4))


func _pillar(c: Color) -> MeshInstance3D:
	var m := CylinderMesh.new()
	m.top_radius = 5.0
	m.bottom_radius = 5.0
	m.height = 1500.0
	m.radial_segments = 16
	m.cap_top = false
	m.cap_bottom = false
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.albedo_color = c
	mat.disable_fog = true
	m.material = mat
	var n := MeshInstance3D.new()
	n.mesh = m
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.visible = false
	add_child(n)
	return n


## Infotexte zum ersten Auftrag
func _teach_courier() -> void:
	var guide: Variant = hud.get(&"guide")
	if guide == null:
		return
	var seen := {}
	courier.accepted.connect(func(_o: Dictionary) -> void:
		seen.accepted = true
		guide.show_tip("fracht", "Your target is marked on the map and with a pillar of light. I opens your inventory.", func() -> bool: return seen.has("inventory")))
	courier.opened_inventory.connect(func() -> void: seen.inventory = true)
	courier.giver_near.connect(func() -> void:
		guide.show_tip("auftrag", "There are jobs here. Stop at the stand with the exclamation mark and press G.", func() -> bool: return seen.has("accepted")))


## Setzt den Navigationspunkt auf das Ziel. Einen selbst gesetzten Punkt lässt es ohne Fracht stehen.
func _aim_courier() -> void:
	if courier.parcels:
		hud.goal = courier.giver_dir(courier.parcels[courier.target].to)
	elif hud.goal in country.givers:
		hud.goal = _city_goal


func _show_beam() -> void:
	_beam.visible = false
	_city_beam.visible = false
	if _city_goal != Vector3.ZERO and hud.goal == _city_goal and not trial.active():
		var off := runner.up.distance_to(_city_goal) * Planet.RADIUS
		if off > 40.0 and off < 12000.0:
			_stand_beam(_city_beam, _city_goal, off)
	_lost_beam.visible = false
	_lost_box.visible = not fade.drop.is_empty()
	if fade.drop:
		var d: Vector3 = fade.drop.dir
		var far := runner.up.distance_to(d) * Planet.RADIUS
		_lost_box.visible = far < 1500.0
		if _lost_box.visible:
			_lost_box.position = planet.from_dir(d, maxf(planet.ground(planet.from_dir(d, 0.0)), 0.0) + 1.0 + 0.25 * sin(Time.get_ticks_msec() * 0.002))
			_lost_box.basis = Basis(Quaternion(Vector3.UP, d)) * Basis(Vector3.UP, Time.get_ticks_msec() * 0.0006)
		if far < 12000.0 and far > 25.0:
			_stand_beam(_lost_beam, d, far)
	if courier.parcels.is_empty():
		return
	var town: int = courier.parcels[courier.target].to
	var way := courier.distance_to(town)
	if way > 12000.0 or way < 40.0:
		return
	_stand_beam(_beam, courier.giver_dir(town), way)


func _stand_beam(beam: MeshInstance3D, d: Vector3, way: float) -> void:
	beam.visible = true
	beam.position = planet.from_dir(d, planet.height(d * Planet.RADIUS) + 740.0)
	beam.basis = Basis(Quaternion(Vector3.UP, d)) * Basis.from_scale(Vector3(1.0 + way / 700.0, 1.0, 1.0 + way / 700.0))


## Neue Version eingebaut: Wer noch zu Fuß am Start steht und allein ist, startet gleich neu.
## Mitten in der Fahrt gilt sie erst ab dem nächsten Start.
func _on_update() -> void:
	match updater.state:
		Updater.LOADING:
			hud.toast("Downloading version %s" % updater.version, Hud.CYAN)
		Updater.READY:
			if _untouched():
				hud.toast("UPDATED TO %s, RESTARTING" % updater.version, Hud.CYAN)
				await get_tree().create_timer(2.0).timeout
				if _untouched():
					updater.restart()
					return
			hud.toast("Version %s is ready, it starts next time" % updater.version, Hud.CYAN)


func _untouched() -> bool:
	return not net.active() and not hud.busy() and runner.gear == Runner.RUN and runner.up.distance_to(_home) * Planet.RADIUS < 250.0


# --- Figur, Geschichten und Buffs -------------------------------------------

func _build_look() -> void:
	if bot.is_valid():
		journal.save_path = ""
	add_child(journal)
	hud.menu.journal = journal
	hud.deliveries.journal = journal
	hud.deliveries.relics = relics
	hud.deliveries.net = net
	hud.deliveries.fade_time = func() -> float: return INF if shade.haven(runner.up) else Shade.until_night(runner.up, daylight.sun_lon)
	hud.deliveries.told.connect(sounds.speak)
	journal.changed.connect(func() -> void:
		var look := journal.look()
		runner.model.face = look.face
		runner.model.hat = look.hat
		runner.model.craft.skin = look.skin
		if look != net.my_look:
			net.dress(look))
	journal.learned.connect(func(_id: String) -> void:
		sounds.stow()
		if journal.complete():
			hud.city.banner("LOGBOOK COMPLETE", "You know the whole story now. The Halo and the Keeper face are yours.")
			sounds.triumph())
	journal.load_file()


# --- Weltrunde, Geister und Meisterprüfung ----------------------------------------

func _build_master() -> void:
	tour.cities = cities
	tour.runner = runner
	tour.save_path = "" if bot.is_valid() else Tour.SAVE
	tour.load_file()
	add_child(tour)
	hud.city.tour = tour
	tour.begun.connect(func() -> void:
		sounds.finish(2)
		hud.goal = tour.target()
		hud.city.banner("WORLD ROUND", "Once around the planet. Land at all five Lighthouses. Follow the sun and flying costs nothing."))
	tour.stopped_at.connect(func(city: int, left: int) -> void:
		sounds.gate(5 - left)
		hud.goal = tour.target()
		hud.toast("%s, %d to go" % [cities.title(city).to_upper(), left], Hud.ONTO))
	tour.finished.connect(func(time: float, record: bool) -> void:
		sounds.triumph()
		hud.goal = Vector3.ZERO
		var prize := Tour.PRIZE if time < Tour.GOLD else Tour.PRIZE / 2
		courier.earn(prize)
		hud.city.banner("AROUND THE WORLD IN %s" % Trial.clock(time), ("New best. " if record else "Best %s. " % Trial.clock(tour.best)) + "%d Coins" % prize))
	if bot.is_valid():
		ghosts.folder = ""
	add_child(ghosts)
	ghosts.setup(trial, net)
	hud.menu.ghosts = ghosts
	add_child(master)
	master.setup(planet, runner, trial, courses)
	hud.skill.master = master
	hud.deliveries.master_done = func() -> bool: return master.course != null and trial.done(master.course)
	hud.city.master = master
	if not bot.is_valid():
		trial.block = trial_block
	master.section.connect(func(i: int) -> void:
		sounds.ignite()
		cam.kick(0.4))
	master.swallowed.connect(func() -> void:
		cam.snap(runner)
		planet.load_all(runner.position)
		sounds.whoosh(0.7)
		hud.toast("THE SHADOW GOT YOU. Back to the last ray", Hud.PINK))
	trial.finished.connect(_on_mastered)


## Warum eine Strecke noch zu ist, "" = offen
func trial_block(c: Course) -> String:
	if c == duo.course:
		return "" if duo.ready_for_two() else "Needs a friend next to you or at the start"
	if master.course != c:
		return ""
	var seals := 0
	for city in Cities.ALL:
		seals += int(trial.has_seal(city.id))
	if seals < Cities.ALL.size():
		return "You need all five seals, you have %d" % seals
	return "" if world.has("dawn") or cities.count_lit() == Cities.ALL.size() else "All five Lighthouses must burn in this world"


func _on_mastered(_time: float, _medal: int, _record: bool) -> void:
	if trial.course != master.course:
		return
	world.act(&"dawn", [], net.my_name)
	if Journal.CROWN not in journal.hats:
		journal.give_face(18)
		journal.give_hat(Journal.CROWN)
		get_tree().create_timer(9.0).timeout.connect(func() -> void:
			hud.city.banner("THE CROWN OF LIGHT", "It's yours, and so is the Champion face. A trader now sells boards in every town.")
			sounds.triumph())


## Nach der Meisterprüfung bleibt es auf diesem Planeten für immer hell.
func _set_dawn() -> void:
	Shade.dawn = world.has("dawn")
	hud.show_dawn(Shade.dawn)


# --- Siegel, Übungen, Schattenfangen und Duo-Strecke -------------------------------

func _build_extras() -> void:
	_count_seals()
	_check_gold(true)
	hud.drills = drills
	hud.menu.drills = drills
	hud.skill.drills = drills
	hud.skill.tag = tag
	hud.skill.duo = duo
	hud.menu.tag = tag
	hud.menu.played.connect(func() -> void: hud.open_menu(false))
	hud.menu.spot_picked.connect(func(d: Vector3) -> void:
		hud.goal = d
		hud.open_menu(false))
	drills.begun.connect(func(_s: Drills.Spot) -> void: sounds.gate(0))
	drills.finished.connect(_on_drilled)
	runner.slammed.connect(func(drop: float) -> void:
		sounds.thud(30.0)
		cam.bump(clampf(0.3 + drop * 0.006, 0.3, 0.9))
		_burst())
	tag.net = net
	tag.world = world
	tag.runner = runner
	add_child(tag)
	world.catch = tag.pass_on
	tag.told.connect(func(text: String, good: bool) -> void: hud.toast(text, Hud.ONTO if good else Hud.PINK))
	tag.caught.connect(func() -> void: sounds.dim())
	tag.over.connect(func(who: String) -> void:
		sounds.triumph()
		hud.city.banner("%s WINS" % who.to_upper(), "Nobody was the Shadow for a shorter time."))
	add_child(duo)
	duo.setup(net, runner, trial, courses)
	duo.swapped.connect(func(mine: bool) -> void:
		sounds.technique(&"shift", 3)
		hud.toast("YOU HOLD THE MIRROR" if mine else "YOUR FRIEND HOLDS THE MIRROR", Hud.CYAN))
	duo.together.connect(func(_first: bool) -> void:
		sounds.triumph()
		if journal.earn_skin(Boards.MIRROR):
			hud.city.banner("TWO RUNNERS, ONE LIGHT", "The Mirror board is yours. You find it on the Character page.")
		else:
			hud.toast("TOGETHER TO THE END", Hud.ONTO))


## Mit den ersten beiden Siegeln lernt man neue Bewegungen. Im Zeitlauf sind sie aus, damit alle gleich fahren.
func _count_seals() -> void:
	var n := 0
	for city in Cities.ALL:
		n += int(trial.has_seal(city.id))
	journal.seals = n
	runner.double_jump = n >= 1
	runner.slam = n >= 2
	journal.changed.emit()


## Gold auf allen Strecken einer Stadt oder auf der Strecke der Basis: ein Stück, das niemand verkauft
func _check_gold(quiet := false) -> void:
	var won := {}
	for i in Cities.ALL.size():
		won[Boards.CITY + i] = cities.anchors(i)
	won[Boards.POLAR] = courses.list.filter(func(c: Course) -> bool: return c.id == "base")
	for skin: int in won:
		if won[skin].is_empty() or won[skin].any(func(c: Course) -> bool: return not trial.done(c) or Trial.medal_for(c, trial.best(c)) < Trial.GOLD):
			continue
		if journal.earn_skin(skin) and not quiet:
			hud.city.banner("BOARD UNLOCKED: %s" % str(Boards.ALL[skin].title).to_upper(), "%s. You find it on the Character page." % Boards.ALL[skin].earn)
			sounds.finish(4)


func _on_drilled(s: Drills.Spot, _value: float, medal: int, _better: bool) -> void:
	sounds.finish(medal)
	var prize := drills.prize(s, medal)
	if prize[0] > 0:
		var good := Goods.of_town(planet, s.dir, s.town)
		pack.add(good, prize[0], true)
		hud.toast("%s: %d x %s" % [Trial.MEDALS[medal], prize[0], Goods.title(good)], SkillUi.MEDAL_TINTS[medal])
	if prize[1] > 0:
		courier.earn(prize[1])
		hud.toast("MASTER: %d Coins" % prize[1], SkillUi.MEDAL_TINTS[medal])


## Wer ein Siegel hat und auf derselben Strecke fährt, zieht für die anderen eine Lichtspur.
func _show_leaders() -> void:
	for r: RemotePlayer in net.remotes.values():
		var at := trial.course.locate(r.dir) if trial.active() and r.known and r.seals > 0 else null
		r.leads = at != null and at.over < 30.0


func _build_team() -> void:
	add_child(team)
	team.courier = courier
	hud.deliveries.team = team
	hud.deliveries.tour = tour
	hud.deliveries.funds = hud.funds
	team.setup(net, runner, fade)
	hud.skill.team = team
	const TITLES := {Team.DRAFT: "DRAFT", Team.CHAIN: "LIGHT CHAIN", Team.SYNC: "SYNC"}
	team.gained.connect(func(kind: StringName) -> void:
		sounds.buff(kind)
		if TITLES.has(kind):
			hud.skill.pop(TITLES[kind], Hud.CYAN))
	team.told.connect(func(text: String, good: bool) -> void: hud.toast(text, Hud.ONTO if good else Hud.PINK))
	net.told_tale.connect(func(from: int, id: String) -> void:
		if journal.learn(id):
			hud.toast("%s heard a story. It's in your logbook too" % net.players[from].name, Hud.ONTO))


# --- Mehrspieler ------------------------------------------------------------

func _build_net() -> void:
	net.name = "Net"
	net.planet = planet
	net.daylight = daylight
	net.runner = runner
	net.world = world
	net.voice_bus = Sounds.voice_bus()
	add_child(net)
	add_child(mic)
	add_child(updater)
	hud.net = net
	hud.mic = mic
	hud.menu.mic = mic
	hud.menu.updater = updater
	updater.changed.connect(_on_update)
	hud.menu.visit.connect(_visit)
	hud.menu.color_picked.connect(func(c: Color) -> void: runner.model.accent = c)
	hud.chat.sent.connect(net.say)
	mic.packet.connect(net.send_voice)
	net.said.connect(hud.chat.add)
	net.notice.connect(hud.chat.note)
	net.welcomed.connect(func(at: Dictionary) -> void:
		_arrive(at.up, at.fwd))


## Setzt die eigene Figur neben einen anderen Platz.
func _arrive(d: Vector3, heading: Vector3) -> void:
	d = d.normalized()
	var f := (heading - d * heading.dot(d)).normalized()
	if not f.is_normalized():
		f = d.cross(Vector3(0.3, 0.8, 0.5)).normalized()
	var side := f.cross(d) * randf_range(5.0, 9.0) * (1.0 if randf() < 0.5 else -1.0)
	trial.leave()
	runner.place((d + (side - f * 8.0) / Planet.RADIUS).normalized(), f)
	_settle()


## Zu einem Mitspieler springen und gleich sein Tempo mitnehmen
func _visit(id: int) -> void:
	var r: RemotePlayer = net.remotes.get(id)
	if r == null or not r.visible:
		hud.toast("Can't be reached right now")
		return
	# Sonst könnte man der Nacht einfach entkommen.
	if courier.parcels:
		hud.toast("You can't jump with cargo", Hud.PINK)
		return
	if not shade.haven(runner.up) or not shade.haven(r.dir):
		hud.toast("Jumping only works between safe places: the base and lit cities", Hud.PINK)
		return
	var gear := r.gear()
	var speed := r.speed()
	var alt := planet.altitude(r.place())
	_arrive(r.dir, r.fwd)
	hud.open_menu(false)
	if gear == Runner.RUN:
		return
	runner.gear = gear
	runner.speed = minf(speed, float(Runner.GEARS[gear].top))
	if gear == Runner.FLIGHT:
		runner.alt = clampf(alt, runner.floor_height + 60.0, runner.ceiling)
	else:
		runner.alt = runner.floor_height + 1.0
	runner.position = planet.at_altitude(runner.position, runner.alt)


# --- Ereignisse -------------------------------------------------------------

func _on_shifted(offset: Vector3) -> void:
	runner.position -= offset
	cam.position -= offset
	_moved += offset
	for t in _trails:
		t.shift(offset)
	_ring.position -= offset
	_splash.position -= offset
	_thump.position -= offset
	night_side.shifted(offset)
	lamps.shifted(offset)
	_sparks.position -= offset
	_dust.restart()


func _on_landed(air: float) -> void:
	var kind := runner.landing if runner.gear != Runner.RUN else Runner.PLAIN
	sounds.land(runner.landing_impact if runner.gear != Runner.RUN else 10.0, kind)
	match kind:
		Runner.PERFECT:
			cam.kick(0.7)
			_flash_time = 0.0
			_sparks.restart()
		Runner.HARD:
			cam.bump(0.75)
			_burst()
			hud.toast("TRICK NOT FINISHED" if runner.half_trick else "HARD LANDING", Hud.PINK)
		_:
			cam.bump(clampf(runner.landing_impact * 0.012, 0.03, 0.4))
	if kind == Runner.PLAIN and air > 1.2 and not trial.active():
		hud.toast(("%.1f seconds in the air" % air))


## Staubwolke unter dem Runner
func _burst() -> void:
	_thump.position = planet.at_altitude(runner.position, runner.floor_height + 0.2) + runner.fwd * minf(runner.speed * 0.05, 8.0)
	_thump.direction = runner.up
	_thump.gravity = -runner.up * 14.0
	_thump.color = _dust.color
	_thump.restart()


func _on_gear(from: int, to: int, perfect: bool) -> void:
	if to > from:
		sounds.shift(to, perfect)
		runner.model.transform_to(to)
		if to >= Runner.BIKE:
			_flash_time = 0.0
			_sparks.restart()
		cam.kick(0.9 if perfect else 0.5)
	elif from > Runner.RUN:
		sounds.fold()


func _on_boom() -> void:
	_boom_time = 0.0
	sounds.boom()
	hud.shock()
	hud.toast("SOUND BARRIER", Hud.CYAN)
	cam.kick(1.0)
	cam.bump(0.5)
	_ring.position = planet.at_altitude(runner.position, maxf(runner.floor_height + 1.0, runner.alt - 1.0))
	_ring.basis = Basis(Quaternion(Vector3.UP, runner.up))


func _on_crash(impact: float) -> void:
	auto_run = false
	sounds.crash(impact)
	cam.bump(0.9)
	runner.model.fall(runner)
	_sparks.position = runner.position + runner.up * 0.8
	_sparks.restart()
	_flash_time = 10.0


func _on_bounce(impact: float) -> void:
	sounds.thud(impact)
	cam.bump(clampf(impact * 0.012, 0.0, 0.35))
	runner.model.knock(impact)


func _on_splash(speed: float) -> void:
	sounds.splash()
	cam.bump(0.4)
	_splash.position = planet.at_altitude(runner.position, 0.2)
	_splash.direction = (runner.up + runner.fwd * clampf(speed / 60.0, 0.0, 1.2)).normalized()
	_splash.gravity = -runner.up * 22.0
	_splash.initial_velocity_max = clampf(8.0 + speed * 0.1, 8.0, 40.0)
	_splash.restart()


func _on_ceiling() -> void:
	if _ceiling_wait <= 0.0:
		_ceiling_wait = 8.0
		hud.toast("Edge of the atmosphere")


func _on_rail(on: bool) -> void:
	sounds.whoosh(1.7 if on else 1.1)
	if on:
		cam.kick(0.8)
		hud.toast("HIGHWAY", Hud.CYAN)


# --- Effekte ----------------------------------------------------------------

func _build_effects() -> void:
	for i in 2:
		var t := Ribbon.new(Color(0.55, 0.95, 1.0), 0.08, true)
		_trails.append(t)
		add_child(t)

	# Runder Schatten direkt unter der Figur: zeigt im Flug den Landepunkt.
	var q := CylinderMesh.new()
	q.top_radius = 0.75
	q.bottom_radius = 0.75
	q.height = 0.01
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.10, 0.08, 0.2, 0.4)
	q.material = m
	_shadow = MeshInstance3D.new()
	_shadow.mesh = q
	_shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_shadow)

	_dust = _puffs(44, 0.6, 0.5, 1.6)
	_dust.initial_velocity_min = 2.0
	_dust.initial_velocity_max = 6.0
	_splash = _puffs(90, 1.3, 1.0, 3.4)
	_splash.one_shot = true
	_splash.explosiveness = 0.95
	_splash.emitting = false
	_splash.spread = 55.0
	_splash.initial_velocity_min = 4.0

	_thump = _puffs(40, 0.9, 1.2, 4.0)
	_thump.one_shot = true
	_thump.explosiveness = 1.0
	_thump.emitting = false
	_thump.spread = 80.0
	_thump.initial_velocity_min = 5.0
	_thump.initial_velocity_max = 18.0

	_sparks = _puffs(46, 0.7, 0.4, 1.3)
	_sparks.one_shot = true
	_sparks.explosiveness = 1.0
	_sparks.emitting = false
	_sparks.spread = 180.0
	_sparks.initial_velocity_min = 6.0
	_sparks.initial_velocity_max = 16.0
	_sparks.gravity = Vector3.ZERO
	_sparks.color = Color(1.0, 0.72, 0.35)
	((_sparks.mesh as QuadMesh).material as ShaderMaterial).set_shader_parameter("glow", 1.0)
	_flash = _vapor([[0.80, 0.0], [0.92, 0.02], [1.0, 0.0]])

	# Schallknall: Dampfkegel um die Figur und Ring über dem Boden
	_cone = _vapor([[1.6, -1.6], [2.6, -0.4], [4.4, 1.6]])
	(_cone.material_override as ShaderMaterial).set_shader_parameter("strength", 0.5)
	_ring = _vapor([[0.75, 0.0], [0.9, 0.08], [1.0, 0.03]])


func _puffs(amount: int, life: float, small: float, big: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = amount
	p.lifetime = life
	p.local_coords = false
	p.spread = 50.0
	p.scale_amount_min = small
	p.scale_amount_max = big
	# Wölkchen wachsen und lösen sich auf.
	var grow := Curve.new()
	grow.add_point(Vector2(0, 0.35))
	grow.add_point(Vector2(1, 1.0))
	p.scale_amount_curve = grow
	var fade_out := Gradient.new()
	fade_out.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0)])
	p.color_ramp = fade_out
	var puff := QuadMesh.new()
	puff.size = Vector2.ONE * 0.75
	var pm := ShaderMaterial.new()
	pm.shader = preload("res://shaders/puff.gdshader")
	pm.set_shader_parameter("noise_tex", Models.noise())
	puff.material = pm
	p.mesh = puff
	add_child(p)
	return p


## Drehkörper aus [Radius, Höhe], UV.y läuft von innen nach außen.
func _vapor(rows: Array) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const SIDES := 40
	for r in rows.size():
		for i in SIDES + 1:
			var a := TAU * i / SIDES
			st.set_uv(Vector2(float(i) / SIDES, float(r) / (rows.size() - 1)))
			st.add_vertex(Vector3(cos(a) * rows[r][0], rows[r][1], sin(a) * rows[r][0]))
	for r in rows.size() - 1:
		for i in SIDES:
			var a := r * (SIDES + 1) + i
			for v: int in [a, a + 1, a + SIDES + 1, a + 1, a + SIDES + 2, a + SIDES + 1]:
				st.add_index(v)
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/vapor.gdshader")
	mat.set_shader_parameter("noise_tex", Models.noise())
	var n := MeshInstance3D.new()
	n.mesh = st.commit()
	n.material_override = mat
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.visible = false
	add_child(n)
	return n


func _update_effects(delta: float) -> void:
	_show_beam()
	var s := runner.speed
	var eye := cam.position
	var up := runner.up
	for i in 2:
		_trails[i].strength = clampf((s - 45.0) / 40.0, 0.0, 1.0) * 0.55
		_trails[i].width = lerpf(0.05, 0.09, clampf(s / 900.0, 0.0, 1.0))
		_trails[i].trail(runner.model.trail_point(i), delta, eye)

	var p := runner.position
	var n := planet.normal(p)
	_shadow.visible = not runner.swimming and not runner.on_track()
	_shadow.position = planet.at_altitude(p, runner.floor_height) + n * 0.1
	var k := clampf(1.0 + runner.height_above() * 0.05, 1.0, 5.0)
	_shadow.basis = Basis(Quaternion(Vector3.UP, n)) * Basis.from_scale(Vector3(k, 1, k))

	# Staub oder Gischt, solange man tief genug ist
	_dust.position = planet.at_altitude(p, runner.floor_height + 0.1) + runner.fwd * minf(s * 0.02, 12.0)
	_dust.direction = up
	_dust.gravity = -up * 9.0
	_dust.emitting = s > 25.0 and runner.height_above() < 3.0 + s * 0.012 and not runner.on_track() and not runner.swimming
	# Beim Querstellen fliegt richtig Dreck.
	var skid := runner.hard_brake and s > 8.0 and runner.gear in [Runner.BOARD, Runner.BIKE] and not runner.airborne and not runner.on_track()
	skid = skid or runner.wall_side != 0 or runner.drifting() and absf(runner.slip) > 0.15
	sounds.skid(skid)
	_dust.emitting = _dust.emitting or skid
	var fast := clampf(s / 600.0, 0.0, 1.0)
	_dust.initial_velocity_max = lerpf(6.0, 26.0, fast)
	_dust.scale_amount_max = lerpf(1.6, 7.0, fast) + (1.2 if skid else 0.0)
	_dust.color = (Color(0.93, 0.99, 1.0) if runner.on_water else Color(0.80, 0.72, 0.58))
	_splash.color = Color(0.93, 0.99, 1.0)

	var grass := planet.grass_material
	grass.set_shader_parameter("pusher", p)
	grass.set_shader_parameter("up_dir", up)
	grass.set_shader_parameter("push", clampf(s / 60.0, 0.0, 1.2))

	_flash_time += delta
	_flash.visible = _flash_time < 0.6
	if _flash.visible:
		var t := _flash_time / 0.6
		_flash.position = p + up * 0.8
		_flash.basis = Basis.looking_at(runner.fwd, up) * Basis(Vector3.RIGHT, PI * 0.5) * Basis.from_scale(Vector3.ONE * (0.8 + t * 4.5))
		(_flash.material_override as ShaderMaterial).set_shader_parameter("fade", 1.0 - t * t)
		if not _sparks.emitting or t < 0.1:
			_sparks.position = p + up * 0.8

	_boom_time += delta
	_cone.visible = _boom_time < 0.75
	# Im Tunnel ist kein Platz für den Ring, der sich über den Boden ausbreitet.
	_ring.visible = _boom_time < 1.6 and not runner.on_rail
	if _cone.visible:
		var t := _boom_time / 0.75
		_cone.position = p + up * 0.8 + runner.fwd * (1.5 - t * 3.0)
		_cone.basis = Basis.looking_at(runner.fwd, up) * Basis(Vector3.RIGHT, -PI * 0.5) \
			* Basis.from_scale(Vector3(0.5 + t * 1.2, 1.0, 0.5 + t * 1.2))
		(_cone.material_override as ShaderMaterial).set_shader_parameter("fade", 1.0 - t * t)
	if _ring.visible:
		var t := _boom_time / 1.6
		var size := 10.0 + 900.0 * t
		_ring.scale = Vector3(size, 60.0, size)
		(_ring.material_override as ShaderMaterial).set_shader_parameter("fade", 1.0 - t)
