class_name Duo
extends Node3D
## Duo-Strecke: ganz im Dunkeln und nur zu zweit zu schaffen. Einer trägt den Spiegel und beleuchtet damit den
## anderen. Den Träger kostet das Energie, der andere lädt auf. Mit H wandert der Spiegel weiter.

signal swapped(mine: bool)
signal together(first: bool)             ## beide im Ziel

const ID := "duo"
const REACH := 45.0              ## so weit trägt das Licht des Spiegels
const NEAR := 300.0              ## so nah muss der zweite zum Start sein
const APART := 10.0              ## Sekunden zwischen den beiden im Ziel
const MIRROR := &"mirror"
const HOME := &"duo_home"

var net: Net
var runner: Runner
var trial: Trial
var course: Course
var partner := -1
var mine := false                ## Ich trage den Spiegel.
var lit := false

var _known := false              ## Der erste Träger steht fest.
var _me_at := -100.0
var _they_at := -100.0
var _disc: MeshInstance3D
var _beam: MeshInstance3D
var _lamp := OmniLight3D.new()


func setup(n: Net, r: Runner, t: Trial, c: Courses) -> void:
	net = n
	runner = r
	trial = t
	for k in c.list:
		if k.id == ID:
			course = k
	net.given.connect(_on_given)
	trial.finished.connect(func(_time: float, _medal: int, _record: bool) -> void:
		if trial.course == course and partner >= 0:
			_me_at = Net.clock
			net.give(partner, HOME, 1.0)
			_check())
	var disc := CylinderMesh.new()
	disc.top_radius = 0.7
	disc.bottom_radius = 0.7
	disc.height = 0.08
	disc.material = _glow(Color(1.0, 0.93, 0.72), 1.0)
	_disc = MeshInstance3D.new()
	_disc.mesh = disc
	add_child(_disc)
	var tube := CylinderMesh.new()
	tube.top_radius = 0.6
	tube.bottom_radius = 2.4
	tube.height = 1.0
	tube.material = _glow(Color(1.0, 0.82, 0.45), 0.22)
	_beam = MeshInstance3D.new()
	_beam.mesh = tube
	_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_beam)
	_lamp.light_color = Color(1.0, 0.84, 0.55)
	_lamp.omni_range = 60.0
	_lamp.light_energy = 7.0
	add_child(_lamp)
	visible = false


static func _glow(c: Color, a: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = Color(c, a)
	if a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	return m


func active() -> bool:
	return course != null and trial.course == course and trial.state in [Trial.READY, Trial.RUNNING]


## Ist jemand für den Start da?
func ready_for_two() -> bool:
	for r: RemotePlayer in net.remotes.values():
		if r.known and (r.distance_to(runner.position) < NEAR or r.dir.distance_to(course.dir) * Planet.RADIUS < NEAR):
			return true
	return false


## Licht auf der Strecke, NAN wenn sie gerade nicht gefahren wird
func light() -> float:
	if not active():
		return NAN
	if trial.state == Trial.READY:
		return 1.0
	if mine:
		return 0.5
	return 1.0 if lit else 0.0


func swap() -> void:
	if partner < 0:
		return
	mine = not mine
	net.give(partner, MIRROR, 0.0 if mine else 1.0)
	swapped.emit(mine)


func _on_given(from: int, kind: StringName, value: float) -> void:
	if from != partner:
		return
	if kind == MIRROR:
		_known = true
		mine = value > 0.5
		swapped.emit(mine)
	elif kind == HOME:
		_they_at = Net.clock
		_check()


func _check() -> void:
	if absf(_me_at - _they_at) < APART:
		var first := _me_at < _they_at
		_me_at = -100.0
		_they_at = -200.0
		together.emit(first)


func update(_delta: float) -> void:
	visible = false
	if not active():
		if trial.course != course:
			partner = -1
			_known = false
		return
	if partner < 0 or not net.remotes.has(partner):
		partner = -1
		var best := NEAR
		for id: int in net.remotes:
			var way: float = net.remotes[id].distance_to(runner.position)
			if way < best:
				best = way
				partner = id
		if partner < 0:
			mine = true
			lit = false
			return
		if not _known:
			# Beide Seiten kommen auf dasselbe Ergebnis: Die kleinere Nummer beginnt mit dem Spiegel.
			_known = true
			mine = multiplayer.get_unique_id() < partner
	var o: RemotePlayer = net.remotes[partner]
	var way := o.distance_to(runner.position)
	lit = not mine and way < REACH
	visible = o.visible and way < 400.0
	if not visible:
		return
	var up := runner.up
	var a := (runner.position if mine else o.place()) + up * 2.9
	var b := (o.place() if mine else runner.position) + up * 1.0
	var to := (b - a).normalized() if way > 1.0 else runner.fwd
	_disc.position = a
	_disc.basis = Basis(Quaternion(Vector3.UP, to))
	_beam.visible = way < REACH and way > 2.0
	_beam.position = (a + b) * 0.5
	_beam.basis = Basis(Quaternion(Vector3.UP, -to)) * Basis.from_scale(Vector3(1.0, a.distance_to(b), 1.0))
	_lamp.position = b + up * 3.0
