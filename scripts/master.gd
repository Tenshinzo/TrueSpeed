class_name Master
extends Node3D
## Die Meisterprüfung am Südpol. Eine Schattenwelle jagt den Runner durch fünf Abschnitte, je einer mit der
## Technik einer Stadt. Lichtstrahlen an den Toren füllen die Energie und sind die Punkte, an denen es nach
## einem Sturz ins Dunkel weitergeht. Nach dem fünften kommt die Welle von vorn, und man muss durch sie hindurch.

signal section(index: int)               ## Tor erreicht, 1 bis 5
signal swallowed                         ## vom Schatten geholt, es geht am letzten Strahl weiter

const ID := "master"
const PARTS: Array[String] = ["SURF", "DRIFT", "WALL RIDE", "AIR TRICKS", "IN THE DARK", "TURN AROUND. RIDE THROUGH IT"]
const WAIT := 5.0                ## Vorsprung in Sekunden
const PACE := 82.0               ## Tempo der Welle in m/s
const HUNT := 60.0               ## so weit hinter einem Strahl setzt sie neu an, in Metern
const DEEP := 320.0              ## Dicke der Welle beim Durchfahren
const MEET := 38.0
const BEAM := 55.0

var trial: Trial
var runner: Runner
var planet: Planet
var course: Course
var wave := -1000.0              ## Ort der Wellenfront auf der Bahn
var inside := false              ## Runner steckt in der Welle
var done := 0                    ## erreichte Strahlen

var _wall := Node3D.new()
var _beams: Array[MeshInstance3D] = []
var _hum := AudioStreamPlayer3D.new()
var _shown := false
var _late := 0.0
var _grace := 0.0


func setup(p: Planet, r: Runner, t: Trial, c: Courses) -> void:
	planet = p
	runner = r
	trial = t
	for k in c.list:
		if k.id == ID:
			course = k
	if course == null:
		return
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/night_wall.gdshader")
	mat.set_shader_parameter("noise_tex", Models.noise())
	for k in 5:
		var sheet := MeshInstance3D.new()
		sheet.mesh = _sheet(k)
		sheet.material_override = mat
		sheet.position.z = k * DEEP / 5.0
		sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_wall.add_child(sheet)
	_hum.stream = Sounds.wave_loop()
	_hum.bus = Sounds.bus(&"Effekte")
	_hum.unit_size = 60.0
	_hum.max_distance = 1500.0
	_hum.max_db = 2.0
	_wall.add_child(_hum)
	_wall.visible = false
	add_child(_wall)
	for g in course.gates.size():
		_beams.append(_beam())
	visible = false


## Vorhang quer zur Bahn, seitlich nach vorn gebogen wie eine Welle
static func _sheet(k: int) -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const N := 24
	var wide := 420.0 + k * 60.0
	for i in N + 1:
		var x := lerpf(-1.0, 1.0, float(i) / N)
		for t: float in [0.0, 0.25, 1.0]:
			st.set_normal(Vector3.UP)
			st.set_uv(Vector2(x * wide + k * 370.0, t * 420.0 - 60.0))
			st.add_vertex(Vector3(x * wide, t * 420.0 - 60.0, -x * x * 160.0 + 26.0 * sin(x * 9.0 + k)))
	for i in N:
		for t in 2:
			var a := i * 3 + t
			for v: int in [a, a + 3, a + 1, a + 1, a + 3, a + 4]:
				st.add_index(v)
	return st.commit()


func _beam() -> MeshInstance3D:
	var m := CylinderMesh.new()
	m.top_radius = 7.0
	m.bottom_radius = 11.0
	m.height = 700.0
	m.cap_top = false
	m.cap_bottom = false
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.disable_fog = true
	mat.albedo_color = Color(1.0, 0.74, 0.34, 0.20)
	m.material = mat
	var n := MeshInstance3D.new()
	n.mesh = m
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(n)
	return n


func active() -> bool:
	return course != null and trial.course == course and trial.state in [Trial.READY, Trial.RUNNING]


## Licht auf der Strecke: Nur an den Strahlen ist es hell. NAN = hier gilt die normale Regel.
func light() -> float:
	if not active():
		return NAN
	if inside:
		return 0.0
	for g in course.gates:
		if absf(trial.along() - g) < BEAM:
			return 1.0
	return 0.0


func _front() -> bool:
	return done >= 5


func update(delta: float) -> void:
	visible = course != null and course.middle.distance_to(runner.up) * Planet.RADIUS < 9000.0
	if not visible:
		return
	for g in _beams.size():
		var d := course.dir_at(course.gates[g], 0.0)
		_beams[g].position = planet.from_dir(d, course.alt_at(course.gates[g]) + 330.0)
		_beams[g].basis = Basis(Quaternion(Vector3.UP, d))
	inside = false
	if not active() or trial.state == Trial.READY:
		done = 0
		wave = -200.0
		_late = 0.0
		_show(false)
		if active():
			runner.skill.energy = 1.0
		return
	_grace -= delta
	_late += delta
	if trial.gate > done:
		done = trial.gate
		runner.skill.energy = 1.0
		_grace = 1.0
		if _front():
			wave = course.finish - 120.0
		section.emit(done)
	var s := trial.along()
	if _front():
		wave = maxf(wave - MEET * delta, course.gates[4] + 300.0)
		inside = s > wave - 20.0 and s < wave + DEEP
	else:
		if _late > WAIT:
			# Wer weit voraus ist, hört sie trotzdem im Nacken.
			wave = maxf(wave + PACE * delta, s - 520.0)
		inside = s < wave
	if inside and _grace <= 0.0:
		# Technik hält einen auch hier am Leben, reines Durchrollen nicht.
		runner.skill.energy = maxf(0.0, runner.skill.energy - (0.12 if _front() else 0.45) * delta)
	if runner.skill.energy <= 0.0 and not runner.down():
		_back()
	_show(true)


## Zurück zum letzten Strahl, die Uhr läuft weiter.
func _back() -> void:
	var from := course.gates[done - 1] if done > 0 else course.start
	trial.resume_at(from + 6.0)
	runner.skill.energy = 0.8
	runner.skill.light = 1.0
	wave = course.finish - 120.0 if _front() else from - HUNT
	_late = WAIT - 1.5
	_grace = 1.5
	swallowed.emit()


func _show(on: bool) -> void:
	if on != _shown:
		_shown = on
		_wall.visible = on
		if on:
			_hum.play()
		else:
			_hum.stop()
	if not on:
		return
	var s := clampf(wave, 0.0, course.length)
	var d := course.dir_at(s, 0.0)
	var f := course.heading(s) * (-1.0 if _front() else 1.0)
	_wall.position = planet.from_dir(d, course.alt_at(s))
	_wall.basis = Basis.looking_at((f - d * f.dot(d)).normalized(), d)
	if wave < 0.0:
		_wall.position += _wall.basis.z * -wave


## Anzeige: Abstand der Welle
func gap() -> float:
	return absf(trial.along() - wave)
