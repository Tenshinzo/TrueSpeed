extends SceneTree
## Ein Bot fährt jede Strecke ab: mit Technik und einmal nur mit Gas.
## godot --headless --path . -s tests/course.gd -- [Strecke] [Bilderordner]

const DT := 1.0 / 60.0

var _main: Node
var _skilled := true
var _shots := ""
var _only := ""
var _fails := 0
var _log := {}


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0: _only = a[0]
	if a.size() > 1: _shots = a[1]
	_main = load("res://scenes/main.tscn").instantiate()
	_main.bot = func(_m: Node, _d: float) -> void: pass
	root.add_child(_main)
	_main.set_process(false)
	_run.call_deferred()


func _run() -> void:
	_main.master.swallowed.connect(func() -> void: print("    Vom Schatten geholt"))
	_main.runner.skill.scored.connect(func(k: StringName, _c: int, _g: float) -> void: _log[k] = _log.get(k, 0) + 1)
	for c: Course in _main.courses.list:
		if _only and _only != "alle" and c.id != _only:
			continue
		var fast := _ride(c, true)
		if c.id == Master.ID:
			continue      # nur mit Gas soll sie nicht zu schaffen sein
		var slow := _ride(c, false)
		if fast >= slow:
			_fail("%s: Technik bringt nichts (%.1f gegen %.1f s)" % [c.id, fast, slow])
	print("Strecken fertig, Fehler: %d" % _fails)
	quit(mini(_fails, 1))


func _fail(text: String) -> void:
	_fails += 1
	print("FEHLER ", text)


## Fährt die Mittellinie entlang und gibt die Zeit zurück.
func _ride(c: Course, skilled: bool) -> float:
	var r: Runner = _main.runner
	var t: Trial = _main.trial
	_log.clear()
	_main.start_trial(c)
	var crashes := [0]
	var count := func(i: float) -> void:
		crashes[0] += 1
		print("    Sturz bei %.0f m, Aufprall %.0f" % [c.locate(r.up).s, i])
		for o in r.obstacles:
			var way := Vector3(o.x, o.y, o.z) - r.position
			if way.length() < 14.0:
				var at := c.locate(_main.planet.up_at(Vector3(o.x, o.y, o.z)))
				print("      Hindernis Breite %.2f, s %.0f u %.1f, unter mir %.1f m, von der Strecke: %s" % [o.w, at.s if at else -1.0, at.u if at else 0.0,
					-way.dot(r.up), not _main.planet.obstacles_near(r.position, 80.0).has(o)])
	r.crashed.connect(count)
	var kinds := [0, 0, 0]
	var touch := func(time: float) -> void:
		kinds[r.landing] += 1
		if _only and _only != "alle":
			print("    %s nach %.2f s, Winkel %.1f Grad, Boden %.1f Grad" % [["normal", "perfekt", "hart"][r.landing], time, rad_to_deg(atan2(r.landing_impact, r.speed)), rad_to_deg(atan2(r.climb + r.landing_impact, r.speed))])
	r.landed.connect(touch)
	var air := 0.0
	var low := 0.0
	var clock := 0.0
	var top := 0.0
	var next := 0.0
	var gloom := 0.0
	var least := 1.0
	while t.state != Trial.DONE and clock < 240.0:
		if t.state == Trial.IDLE or t.state == Trial.LOST:
			_fail("%s: Lauf abgebrochen bei %.0f m" % [c.id, clock])
			break
		var at := c.locate(r.up)
		var ahead := at.s + clampf(r.speed * 0.55, 14.0, 60.0)
		var u := 0.0
		for p in c.posts:
			# Stangen knapp außen umfahren
			if p.x > at.s - 4.0 and p.x < at.s + r.speed * 1.1 + 20.0:
				u = p.y - signf(p.y) * 3.2
				break
		# Fahrwand voraus: hinlenken, dort fährt sie von selbst
		var w := c.wall[clampi(int((at.s + r.speed * 0.35) / Course.STEP), 0, c.wall.size() - 1)]
		if w and not r.wall_side:
			u = w * (at.half + 1.0)
			ahead = at.s + clampf(r.speed * 0.5, 14.0, 40.0)
		var goal := c.dir_at(minf(ahead, c.length), u)
		r.aim = (goal - r.up * goal.dot(r.up)).normalized()
		# Weit neben der Richtung geht jeder Mensch vom Gas.
		var off := r.fwd.angle_to(r.aim)
		var gas := 1.0 if off < 0.3 or r.airborne or r.wall_side or r.speed < 45.0 else (0.0 if off < 0.5 else -1.0)
		r.move_input = Vector2(w * 0.5 if w and r.airborne else 0.0, gas)
		var bend := absf(wrapf(c.yaw_at(minf(at.s + 60.0, c.length)) - c.yaw_at(at.s), -PI, PI))
		var slope := (c.alt_at(minf(at.s + 12.0, c.length)) - c.alt_at(at.s)) / 12.0
		r.drift_held = skilled and r.airborne and not w and r.climb > 8.0 or skilled and bend > 0.15 and not r.airborne and r.skill.charge < 0.98
		# Über Sprunglücken nicht nach unten ziehen
		var gap := c.hole[clampi(int(at.s / Course.STEP) + 2, 0, c.hole.size() - 1)] == 1 or c.hole[clampi(int((at.s + r.speed * 0.5) / Course.STEP), 0, c.hole.size() - 1)] == 1
		r.dive_held = skilled and slope < -0.04 and not gap
		var was := r.airborne
		var own: float = _main.master.light() if c.id == Master.ID else NAN
		r.skill.night = c.id == Master.ID
		r.skill.light = own if not is_nan(own) else _main.shade.light(r.up, r.alt, _main.daylight.sun_lon)
		r.advance(DT)
		if r.position.length() > 2000.0:
			_main.planet.recenter(r.position)
		t.update(DT)
		if c.id == Master.ID:
			var had: int = _main.master.done
			_main.master.update(DT)
			if _main.master.done != had:
				print("    Strahl %d bei %.1f s, Welle %.0f m" % [_main.master.done, clock, _main.master.gap()])
		if r.airborne: air += DT
		if _only and _only != "alle" and was != r.airborne:
			print("    %s bei %.0f m, %.0f km/h, Steigen %.0f m/s, Flugzeit %.2f s, Loch %s" % ["Absprung" if r.airborne else "Landung", at.s, r.speed * 3.6, r.climb, r.air_time, gap])
		top = maxf(top, r.speed)
		low = maxf(low, r.floor_height - r.alt)
		clock += DT
		gloom += DT * (1.0 - r.skill.light)
		least = minf(least, r.skill.energy)
		if clock > next and _only and _only != "alle":
			next += 2.0
			print("  %5.1f s | s %5.0f u %5.1f | %3.0f km/h | Energie %.2f Flow %.2f | Höhe %5.1f über Boden %4.1f | %s%s%s" % [clock, at.s, at.u, r.speed * 3.6, r.skill.energy, r.skill.flow, r.alt, r.height_above(),
				"Luft " if r.airborne else "", "Drift " if r.drifting() else "", "Wand" if r.wall_side else ("Surf" if r.surfing() else "")])
	r.crashed.disconnect(count)
	r.landed.disconnect(touch)
	print("    Landungen: %d perfekt, %d normal, %d hart" % [kinds[Runner.PERFECT], kinds[Runner.PLAIN], kinds[Runner.HARD]])
	print("%s %s: %s, Spitze %.0f km/h, Luft %.1f s, Stürze %d, im Dunkeln %.1f s, Energie mindestens %.2f, Techniken %s, Medaille %s" % [c.id, "mit Technik" if skilled else "nur Gas",
		Trial.clock(t.time), top * 3.6, air, crashes[0], gloom, least, _log, Trial.MEDALS[t.medal]])
	if t.state != Trial.DONE:
		_fail("%s: kein Ziel" % c.id)
	if low > 0.05:
		_fail("%s: %.2f m im Boden" % [c.id, low])
	if crashes[0] > 0 and skilled:
		_fail("%s: Sturz" % c.id)
	return t.time
