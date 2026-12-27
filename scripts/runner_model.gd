class_name RunnerModel
extends Node3D
## Der Kurier: Vollhelm mit Visier, offene Lederjacke, helle Hose. Alle Teile entstehen
## aus wenigen Ringen im Code und werden auch per Code animiert.

signal footstep

const LEATHER := Color(0.135, 0.105, 0.18)
const LEATHER_DARK := Color(0.07, 0.05, 0.11)
const CLOTH := Color(0.56, 0.52, 0.58)
const SHIRT := Color(0.96, 0.95, 0.99)
const SHELL := Color(0.96, 0.95, 0.99)
const SKIN := Color(0.95, 0.72, 0.56)
const GLASS := Color(0.05, 0.08, 0.20)
const SHINE := Color(0.42, 0.90, 0.96)
const ACCENT := Color(1.0, 0.42, 0.16)
const SHELL_RINGS: Array = [[-0.045, 0.085, 0.09, 0.0], [-0.02, 0.135, 0.15, -0.01], [0.05, 0.178, 0.198, -0.012],
	[0.14, 0.2, 0.22, -0.004], [0.24, 0.198, 0.218, 0.004], [0.32, 0.165, 0.182, 0.01], [0.375, 0.1, 0.11, 0.012], [0.396, 0.02, 0.02, 0.012]]
## Blitz auf dem Rücken, von hinten gesehen
const BOLT: Array[Vector2] = [Vector2(-0.085, 0.10), Vector2(0.075, 0.10), Vector2(0.035, 0.025), Vector2(0.09, 0.025),
	Vector2(-0.055, -0.13), Vector2(-0.012, -0.015), Vector2(-0.10, -0.015)]

## Farbe von Helmstreifen, Antenne, Jackenfutter, Blitz und Schuhen
var accent := ACCENT:
	set(c):
		accent = c
		for m in _accented:
			m.set_shader_parameter("color", c)

var _accented: Array[ShaderMaterial] = []

var _phase := 0.0
var _hips: Node3D
var _chest: Node3D
var _head: Node3D
var _antenna: Node3D
var _cargo: Node3D
var _legs: Array[Node3D] = []
var _knees: Array[Node3D] = []
var _arms: Array[Node3D] = []
var _elbows: Array[Node3D] = []
var _air := 0.0
var _dive := 0.0
var _idle := 0.0
var _up := Vector3.UP
var _pitch := 0.0
var _roll := 0.0


func _ready() -> void:
	add_child(craft)
	_hips = _joint(self, Vector3(0, 0.95, 0))
	_chest = _joint(_hips, Vector3(0, 0.12, 0))
	_head = _joint(_chest, Vector3(0, 0.58, 0))
	_build_body()
	_build_helmet()
	_head.scale = Vector3.ONE * 1.1
	for side: float in [-1.0, 1.0]:
		_build_leg(side)
		_build_arm(side)


func _build_body() -> void:
	# Ringe: Höhe, Breite, Tiefe, Versatz nach hinten
	_loft(_hips, [[-0.13, 0.09, 0.09, 0.0], [-0.08, 0.17, 0.125, 0.0], [0.06, 0.168, 0.12, 0.0], [0.14, 0.155, 0.11, 0.0]], CLOTH)
	_loft(_chest, [[-0.08, 0.166, 0.118, 0.0], [0.1, 0.15, 0.108, 0.0], [0.3, 0.17, 0.115, 0.0], [0.44, 0.13, 0.09, 0.0], [0.5, 0.06, 0.06, 0.0]], SHIRT)
	_loft(_chest, [[0.44, 0.058, 0.058, 0.0], [0.6, 0.055, 0.055, 0.0]], SKIN)
	# Jacke: vorne offen, das Futter schaut an der Kante heraus
	var cut: Array = [[-0.06, 0.205, 0.155, 0.01], [0.0, 0.212, 0.162, 0.01], [0.14, 0.205, 0.152, 0.01], [0.3, 0.215, 0.155, 0.012],
		[0.4, 0.205, 0.14, 0.012], [0.47, 0.15, 0.112, 0.01], [0.51, 0.09, 0.09, 0.008]]
	_loft(_chest, cut, LEATHER, 2.35)
	var inside: Array = []
	for r: Array in cut:
		inside.append([r[0], r[1] - 0.012, r[2] - 0.012, r[3]])
	_loft(_chest, inside, accent, 2.52)
	_loft(_chest, [[-0.115, 0.196, 0.147, 0.01], [-0.055, 0.210, 0.160, 0.01]], LEATHER_DARK, 2.35)
	# Hochgestellter Kragen
	_loft(_chest, [[0.47, 0.105, 0.105, 0.008], [0.53, 0.115, 0.118, 0.014], [0.59, 0.128, 0.132, 0.022]], accent, 2.2)
	_bolt()


func _build_helmet() -> void:
	_loft(_head, SHELL_RINGS, SHELL, PI, 22)
	# Visier als eigenes Band vor der Schale
	_loft(_head, [[0.055, 0.176, 0.2, -0.016], [0.075, 0.192, 0.216, -0.018], [0.14, 0.205, 0.232, -0.013], [0.21, 0.206, 0.232, -0.007], [0.245, 0.196, 0.22, -0.003]],
		GLASS, 1.15, 18, PI)
	_loft(_head, [[0.12, 0.2045, 0.232, -0.0165], [0.21, 0.2085, 0.236, -0.009]], SHINE, 0.13, 4, PI + 0.55, 0.0)
	_loft(_head, [[0.12, 0.2045, 0.232, -0.0165], [0.21, 0.2085, 0.236, -0.009]], SHINE, 0.035, 2, PI + 0.33, 0.0)
	# Streifen von der Stirn bis in den Nacken
	_stripe(0.0, 0.036)
	_stripe(0.062, 0.009)
	for side: float in [-1.0, 1.0]:
		var ear := _disc(_head, Vector3(side * 0.2, 0.14, 0.01), 0.062, 0.03, accent)
		ear.rotation.z = PI * 0.5
		var core := _disc(_head, Vector3(side * 0.214, 0.14, 0.01), 0.03, 0.02, LEATHER_DARK)
		core.rotation.z = PI * 0.5
	# Antenne nur links, nach hinten oben gelegt
	_antenna = _joint(_head, Vector3(-0.205, 0.17, 0.03))
	_antenna.rotation = Vector3(0.85, 0, 0.32)
	_loft(_antenna, [[0.0, 0.014, 0.022, 0.0], [0.1, 0.017, 0.042, 0.0], [0.2, 0.013, 0.034, 0.0], [0.31, 0.002, 0.004, 0.0]], accent, PI, 8)


func _build_leg(side: float) -> void:
	var leg := _joint(_hips, Vector3(side * 0.095, -0.05, 0))
	_loft(leg, [[-0.45, 0.07, 0.074, 0.0], [-0.36, 0.08, 0.083, 0.0], [-0.18, 0.09, 0.096, 0.0], [0.0, 0.094, 0.108, 0.0], [0.05, 0.075, 0.09, 0.0]], CLOTH)
	var knee := _joint(leg, Vector3(0, -0.42, 0))
	# Weites Hosenbein, das über dem Schuh Falten wirft
	_loft(knee, [[-0.36, 0.062, 0.068, 0.0], [-0.33, 0.082, 0.09, 0.004], [-0.29, 0.073, 0.08, 0.004], [-0.15, 0.078, 0.084, 0.006], [0.0, 0.074, 0.078, 0.0], [0.05, 0.055, 0.06, 0.0]], CLOTH)
	if side < 0.0:
		_box(leg, Vector3(side * 0.088, -0.2, 0.0), Vector3(0.022, 0.13, 0.1), CLOTH.darkened(0.12))
	# Turnschuh: Sohle, Kappe, Schaft, Zunge
	_loft(knee, [[-0.47, 0.062, 0.145, -0.045], [-0.455, 0.07, 0.156, -0.045], [-0.42, 0.068, 0.152, -0.045]], SHELL, PI, 16)
	_loft(knee, [[-0.425, 0.06, 0.14, -0.042], [-0.385, 0.058, 0.122, -0.03], [-0.35, 0.052, 0.082, -0.002], [-0.3, 0.05, 0.06, 0.01]], SHELL.darkened(0.08), PI, 16)
	_loft(knee, [[-0.392, 0.05, 0.05, -0.085], [-0.362, 0.044, 0.05, -0.058], [-0.32, 0.036, 0.04, -0.035]], accent, PI, 10)
	_loft(knee, [[-0.405, 0.064, 0.05, 0.062], [-0.345, 0.056, 0.036, 0.044]], accent, PI, 10)
	_legs.append(leg)
	_knees.append(knee)


func _build_arm(side: float) -> void:
	var arm := _joint(_chest, Vector3(side * 0.205, 0.41, 0.01))
	_loft(arm, [[-0.31, 0.052, 0.056, 0.0], [-0.22, 0.061, 0.066, 0.0], [-0.08, 0.068, 0.075, 0.0], [0.0, 0.07, 0.078, 0.0], [0.045, 0.05, 0.056, 0.0], [0.06, 0.01, 0.01, 0.0]], LEATHER, PI, 12)
	var elbow := _joint(arm, Vector3(0, -0.29, 0))
	_loft(elbow, [[-0.225, 0.043, 0.046, 0.0], [-0.19, 0.057, 0.06, 0.0], [-0.1, 0.056, 0.06, 0.0], [0.0, 0.055, 0.06, 0.0], [0.045, 0.035, 0.04, 0.0]], LEATHER, PI, 12)
	_loft(elbow, [[-0.25, 0.041, 0.044, 0.0], [-0.212, 0.044, 0.047, 0.0]], LEATHER_DARK, PI, 12)
	# Hand: Fläche, Finger, Daumen
	_loft(elbow, [[-0.385, 0.012, 0.02, -0.012], [-0.35, 0.02, 0.036, -0.008], [-0.29, 0.024, 0.042, 0.0], [-0.24, 0.024, 0.028, 0.0]], SKIN, PI, 10)
	var thumb := _joint(elbow, Vector3(-side * 0.012, -0.275, -0.03))
	thumb.rotation.x = 0.5
	_loft(thumb, [[-0.07, 0.006, 0.006, 0.0], [-0.04, 0.012, 0.013, 0.0], [0.0, 0.014, 0.014, 0.0]], SKIN, PI, 8)
	_arms.append(arm)
	_elbows.append(elbow)


## Reihenfolge der Posenwerte: Hüfthöhe, Hüfte vor/zurück, Hüfte kippen, Hüfte drehen,
## Brust kippen, Kopf kippen, Kopf drehen, dann links/rechts: Bein vor, Bein seitlich,
## Knie, Arm vor, Arm seitlich, Ellbogen
const BOARD_POSE: Array[float] = [1.20, 0.0, 0.0, -1.15, -0.2, 0.1, 1.05,
	0.35, 0.35, -0.42, -0.42, -0.6, -0.6, 0.15, 0.25, -0.85, 0.75, 0.35, 0.35]
const BOARD_FAST: Array[float] = [1.04, 0.1, -0.4, -0.85, -0.45, 0.5, 0.75,
	1.15, 0.95, -0.4, -0.4, -1.35, -1.2, 0.9, -0.5, -0.5, 0.55, 0.3, 0.2]
const PRONE_POSE: Array[float] = [0.98, 0.42, -1.12, 0.0, -0.32, 1.25, 0.0,
	0.35, 0.35, -0.16, -0.16, -0.75, -0.75, 1.95, 1.95, -0.28, 0.28, 0.35, 0.35]
const SWIM_POSE: Array[float] = [0.95, 0.0, -0.25, 0.0, -0.1, 0.3, 0.0,
	0.2, -0.2, -0.1, 0.1, -0.4, -0.4, 0.9, 0.9, -0.9, 0.9, 0.3, 0.3]
## Bremsen zu Fuß: Fersen in den Boden, Oberkörper zurück
const RUN_BRAKE: Array[float] = [0.80, 0.22, 0.42, 0.0, 0.12, -0.45, 0.0,
	0.75, 0.45, -0.12, 0.12, -0.15, -0.35, 0.2, 0.9, -0.45, 1.1, 0.6, 0.5]
## Bremsen auf dem Board: quer, tief in den Knien, eine Hand am Schnee
const BOARD_BRAKE: Array[float] = [0.94, 0.0, -0.1, -1.3, -0.35, 0.35, 0.2,
	1.25, 1.25, -0.5, 0.5, -1.55, -1.55, 0.3, 0.1, -1.35, 1.2, 0.15, 0.15]
## Slide mit dem Bike: aufgerichtet, Blick in Fahrtrichtung, ein Bein draußen
const BIKE_BRAKE: Array[float] = [1.0, 0.38, -0.62, 0.0, -0.25, 0.75, 0.0,
	0.75, 0.75, -0.3, 0.3, -1.1, -1.1, 1.5, 1.5, -0.3, 0.3, 0.3, 0.3]
## Bremsen im Flug: Oberkörper im Wind
const FLIGHT_BRAKE: Array[float] = [1.02, 0.45, -0.7, 0.0, 0.1, 0.65, 0.0,
	0.7, 0.7, -0.2, 0.2, -1.1, -1.1, 1.35, 1.35, -0.3, 0.3, 0.1, 0.1]

var craft := Craft.new()
var _pose: Array[float] = []
var _ride := 0.0
var _brake := 0.0
var _side := 1.0
var _spin := 0.0
var _spin_dir := 1.0
var _frame := Basis.IDENTITY


## Startet die Verwandlung beim Hochschalten.
func transform_to(gear: int) -> void:
	if gear >= Runner.BIKE:
		_spin = 1.0
		_spin_dir = -_spin_dir


func animate(r: Runner, delta: float) -> void:
	var s := r.speed
	var on_foot := r.gear == Runner.RUN or r.swimming
	_air = move_toward(_air, 1.0 if r.airborne and on_foot and not r.swimming and r.air_time > 0.08 else 0.0, delta * 6.0)
	_dive = move_toward(_dive, 1.0 if r.dive_held and r.airborne else 0.0, delta * 7.0)
	_ride = move_toward(_ride, 0.0 if on_foot else 1.0, delta * 3.5)

	var slow := r.braking and s > (0.5 if on_foot else 4.0) and not r.on_track()
	if slow and _brake <= 0.0:
		_side = -1.0 if r.turn < 0.0 else 1.0
	_brake = move_toward(_brake, (1.0 if r.hard_brake or on_foot else 0.3) if slow else 0.0, delta * (6.0 if slow else 3.5))

	craft.visible = not r.swimming
	craft.board = move_toward(craft.board, 0.0 if on_foot else 1.0, delta * 2.6)
	craft.bike = move_toward(craft.bike, 1.0 if r.gear >= Runner.BIKE else 0.0, delta * 1.25)
	craft.wings = move_toward(craft.wings, 1.0 if r.gear == Runner.FLIGHT else 0.0, delta * 2.0)
	var push := 0.0
	if r.gear >= Runner.BIKE and not r.braking:
		push = lerpf(0.3, 1.0, clampf(s / 800.0, 0.0, 1.0)) * (1.0 if r.move_input.y > 0.1 or r.on_rail else 0.35)
	craft.thrust = lerpf(craft.thrust, push, 1.0 - exp(-6.0 * delta))
	craft.retro = lerpf(craft.retro, _brake if r.gear == Runner.FLIGHT else 0.0, 1.0 - exp(-12.0 * delta))
	craft.refresh(Time.get_ticks_msec() * 0.001)

	if r.down():
		_fall_pose(r, delta)
		return
	if _fallen:
		_fallen = false
		craft.top_level = false
		craft.transform = Transform3D.IDENTITY

	# Ausrichtung: folgt Laufrichtung, Hang und Kurvenlage.
	var want_up := r.surface_up
	_up = _up.lerp(want_up, 1.0 - exp(-10.0 * delta)).normalized()
	var f := (r.fwd - _up * r.fwd.dot(_up)).normalized()
	var bank := 0.0 if on_foot else r.turn * (0.7 if r.gear == Runner.BOARD else 1.7)
	var most := 0.6 if r.gear < Runner.BIKE else 1.1
	_roll = lerpf(_roll, clampf(bank, -most, most) * (1.0 - _brake), 1.0 - exp(-9.0 * delta))
	var want_pitch := 0.0
	if not r.swimming and not on_foot:
		# f liegt schon am Hang, dazu kommt nur, was die Bahn davon abweicht.
		want_pitch = clampf(atan2(r.climb, maxf(s, 12.0)) - asin(clampf(f.dot(r.up), -1.0, 1.0)), -1.2, 1.2)
	_pitch = lerpf(_pitch, want_pitch, 1.0 - exp(-7.0 * delta))
	var frame := Basis.looking_at(f, _up) * Basis(Vector3.RIGHT, _pitch)
	_frame = Basis(_frame.get_rotation_quaternion().slerp(frame.get_rotation_quaternion(), 1.0 - exp(-24.0 * delta)))

	# Querstellen beim Bremsen: erst nach hinten lehnen, dann das Fahrzeug drehen
	var e := smoothstep(0.0, 1.0, _brake)
	var lean := 0.0
	var yaw := 0.0
	match r.gear:
		Runner.BOARD:
			lean = 0.42 * e
			yaw = 0.35 * e
		Runner.BIKE:
			lean = 0.55 * e
			yaw = 1.42 * e * _side
		Runner.FLIGHT:
			lean = 0.38 * e
	if r.gear == Runner.BOARD:
		# Der Fahrer steht schon seitlich, das Board dreht unter ihm quer.
		yaw = 1.45 * e * _side
	_spin = move_toward(_spin, 0.0, delta / 0.8)
	var turn_over := smoothstep(0.0, 1.0, 1.0 - _spin) * TAU * _spin_dir if _spin > 0.0 else 0.0
	basis = _frame * Basis(Vector3.RIGHT, lean) * Basis(Vector3.UP, yaw + r.slip) * Basis(Vector3.BACK, _roll + turn_over + sin(Time.get_ticks_msec() * 0.034) * 0.13 * r.shaken * r.shaken)
	# Rolle um den Schwerpunkt statt um die Füße, mit kleinem Hüpfer
	var heart := Vector3(0, 0.8, 0)
	position = _frame * (heart - Basis(Vector3.BACK, turn_over) * heart + Vector3(0, sin(_spin * PI) * 0.9, 0))

	var target := _run_pose(s, r, delta)
	if on_foot and not r.swimming:
		_blend(target, RUN_BRAKE, e)
	if _ride > 0.0:
		var ride := BOARD_POSE.duplicate()
		_blend(ride, BOARD_FAST, smoothstep(45.0, 110.0, s))
		_blend(ride, PRONE_POSE, smoothstep(0.3, 0.9, craft.bike))
		if e > 0.0:
			var stop := BOARD_BRAKE.duplicate()
			if r.gear == Runner.BIKE:
				stop = BIKE_BRAKE.duplicate()
				stop[6] = -1.15 * _side
				# Das Bein auf der Seite, zu der es rutscht, geht raus.
				var leg := 8 if _side > 0.0 else 7
				stop[leg] = 0.35
				stop[leg + 2] = 0.95 * _side
				stop[leg + 4] = -0.15
			elif r.gear == Runner.FLIGHT:
				stop = FLIGHT_BRAKE.duplicate()
			_blend(ride, stop, e)
		_blend(target, ride, _ride)
		target[0] += sin(Time.get_ticks_msec() * 0.0022) * 0.02 * _ride
	if r.swimming:
		var t := Time.get_ticks_msec() * 0.004
		target = SWIM_POSE.duplicate()
		target[7] += sin(t) * 0.5
		target[8] -= sin(t) * 0.5
		target[13] += sin(t) * 0.4
		target[14] += sin(t) * 0.4
	if _pose.is_empty():
		_pose = target
	# Laufen folgt sofort, damit der Schritt nicht verwischt. Alles andere gleitet.
	var k := 1.0 - exp(-lerpf(30.0, 9.0, 1.0 if r.swimming else _ride) * delta)
	for i in target.size():
		_pose[i] = lerpf(_pose[i], target[i], k)
	_idle = move_toward(_idle, 1.0 if on_foot and s < 0.4 and not r.airborne and not r.swimming else 0.0, delta * (1.6 if s < 0.4 else 6.0))
	_apply_pose()
	_sag(r.squat * _ride, smoothstep(0.3, 0.9, craft.bike))


## Federung: Knie geben nach, das Fahrzeug sackt ein Stück mit. Auf dem Bike federt vor allem das Fahrwerk.
func _sag(way: float, bike: float) -> void:
	craft.position.y = way * lerpf(0.35, 0.6, bike)
	_hips.position.y += way * lerpf(1.0, 0.75, bike)
	var bend := acos(clampf(1.0 + minf(way, 0.0) * 0.65 / 0.9, 0.0, 1.0)) * (1.0 - bike)
	for i in 2:
		_legs[i].rotation.x += bend
		_knees[i].rotation.x -= bend * 2.0
		_arms[i].rotation.z += bend * 0.35 * (1.0 if i == 1 else -1.0)
	_chest.rotation.x -= bend * 0.4


# --- Sturz ---------------------------------------------------------------------------

const FLOP: Array[float] = [0.95, 0.0, 0.0, 0.0, 0.15, 0.1, 0.0,
	0.35, -0.25, -0.35, 0.45, -0.75, -0.45, -0.3, 0.6, -0.9, 1.0, 0.5, 0.7]

var _fallen := false
var _turn := Quaternion.IDENTITY     ## Lage des Körpers beim Stürzen
var _limbs: Array[float] = []        ## Schwung der Gelenke
var _gear_at := Vector3.ZERO         ## Fahrzeug, gemessen von der Figur aus
var _gear_v := Vector3.ZERO
var _gear_turn := Quaternion.IDENTITY
var _gear_spin := Vector3.ZERO


## Beginn eines Sturzes: Figur und Fahrzeug trennen sich.
func fall(r: Runner) -> void:
	_fallen = true
	_turn = basis.get_rotation_quaternion()
	_limbs.resize(19)
	for i in 19:
		_limbs[i] = randf_range(-9.0, 9.0)
	_spin = 0.0
	craft.top_level = true
	_gear_at = r.up * 0.4
	var side := r.fwd.cross(r.up) * (1.0 if randf() < 0.5 else -1.0)
	_gear_v = r.tumble * randf_range(0.7, 1.05) + side * randf_range(3.0, 8.0) + r.up * randf_range(2.0, 6.0)
	_gear_turn = _turn
	_gear_spin = Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * 12.0


## Ein Aufschlag schleudert Arme und Beine neu herum.
func knock(impact: float) -> void:
	for i in _limbs.size():
		_limbs[i] += randf_range(-1.0, 1.0) * minf(impact, 25.0) * 0.8


func _fall_pose(r: Runner, delta: float) -> void:
	if not _fallen:
		fall(r)
	delta = minf(delta, 0.05)
	var up := r.up
	var fast := r.tumble.length()
	var standing := Basis.looking_at((r.fwd - up * r.fwd.dot(up)).normalized(), up).get_rotation_quaternion()
	# Flach auf dem Rücken oder dem Bauch, je nachdem, was gerade näher ist
	var face := signf((_turn * Vector3.FORWARD).dot(up))
	var lying := Basis.looking_at(up * (1.0 if face >= 0.0 else -1.0), (_turn * Vector3.UP - up * (_turn * Vector3.UP).dot(up) + r.fwd * 0.01).normalized()).get_rotation_quaternion()
	var rise := 0.0
	if r.crash_state == Runner.TUMBLE:
		var axis := up.cross(r.tumble)
		if axis.length() > 0.5:
			_turn = (Quaternion(axis.normalized(), minf(fast * 0.55, 13.0) * delta) * _turn).normalized()
		if fast < 7.0 and r.alt < r.floor_height + 0.3:
			_turn = _turn.slerp(lying, 1.0 - exp(-(7.0 - fast) * delta))
	elif r.crash_state == Runner.LYING:
		_turn = _turn.slerp(lying, 1.0 - exp(-9.0 * delta))
	else:
		rise = smoothstep(0.0, 1.0, r.crash_time / Runner.RISE_TIME)
		_turn = _turn.slerp(standing, 1.0 - exp(-(2.0 + 14.0 * rise) * delta))
	basis = Basis(_turn)
	# Gedreht wird um die Körpermitte, im Liegen kommt sie bis kurz über den Boden herunter.
	var flat := 1.0 - absf((_turn * Vector3.UP).dot(up))
	position = up * lerpf(0.95, 0.24, flat) - basis * Vector3(0, 0.95, 0)

	# Gelenke hängen an weichen Federn und schlenkern im Takt der Drehung nach.
	if _pose.is_empty():
		_pose = FLOP.duplicate()
	var stand := _run_pose(0.0, r, delta)
	for i in range(3, 19):
		var goal := lerpf(FLOP[i], stand[i], rise)
		_limbs[i] += ((goal - _pose[i]) * lerpf(30.0, 160.0, rise) - _limbs[i] * lerpf(3.0, 22.0, rise)) * delta
		_limbs[i] += sin(r.crash_time * (7.0 + i * 1.3) + i) * minf(fast, 30.0) * 1.6 * delta
		_pose[i] = clampf(_pose[i] + _limbs[i] * delta, -2.4, 2.4)
	for i: int in [11, 12]:
		_pose[i] = clampf(_pose[i], -2.2, 0.0)
	for i: int in [17, 18]:
		_pose[i] = clampf(_pose[i], 0.0, 2.2)
	for i in 3:
		_pose[i] = lerpf(_pose[i], FLOP[i], 1.0 - exp(-10.0 * delta))
	_idle = 0.0
	_apply_pose()
	_throw_craft(r, delta, rise)
	_up = up
	_pitch = 0.0
	_roll = 0.0
	_frame = Basis(standing)


## Das Fahrzeug überschlägt sich für sich allein und kommt beim Aufstehen zurück unter den Arm.
func _throw_craft(r: Runner, delta: float, rise: float) -> void:
	var up := r.up
	craft.visible = true
	_gear_v -= up * 24.0 * delta
	_gear_at += (_gear_v - r.tumble) * delta
	var at := r.position + _gear_at
	var low := r.planet.floor_alt(at) + 0.25 - r.planet.altitude(at)
	if low > 0.0:
		_gear_at += up * low
		var n := r.planet.normal(at, 1.5)
		var into := -_gear_v.dot(n)
		if into > 0.0:
			_gear_v += n * into * (1.4 if into > 3.0 else 1.0)
			_gear_spin *= 0.7
		_gear_v *= exp(-1.6 * delta)
		_gear_spin *= exp(-1.8 * delta)
	if _gear_spin.length() > 0.01:
		_gear_turn = (Quaternion(_gear_spin.normalized(), _gear_spin.length() * delta) * _gear_turn).normalized()
	var free := Transform3D(Basis(_gear_turn), r.position + _gear_at)
	craft.global_transform = free.interpolate_with(global_transform, rise) if rise > 0.0 else free


static func _blend(into: Array[float], other: Array[float], k: float) -> void:
	for i in into.size():
		into[i] = lerpf(into[i], other[i], k)


func _run_pose(s: float, r: Runner, delta: float) -> Array[float]:
	var fast := 0.35 * smoothstep(3.0, 8.0, s)
	var run := clampf(s / 3.0, 0.0, 1.0)
	var before := floori(_phase / PI)
	_phase += delta * TAU * lerpf(0.7, 1.75, clampf(s / 6.0, 0.0, 1.0)) * run
	if r.gear == Runner.RUN and not r.airborne and not r.swimming and s > 1.0 and floori(_phase / PI) != before:
		footstep.emit()
	var ground := 1.0 - _air
	var lean := lerpf(0.12, 0.75, fast) * run
	var out: Array[float] = []
	out.resize(19)
	out[0] = 0.95 - 0.1 * fast * ground + absf(sin(_phase)) * 0.09 * run * ground
	out[2] = -lean * 0.45 * ground - _air * 0.35
	out[3] = sin(_phase) * 0.12 * run * ground
	out[4] = -lean * 0.55 * ground - _air * 0.25
	out[5] = lean * 0.75 * ground + _air * 0.5
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		var p := _phase + (PI if i == 1 else 0.0)
		var swing := sin(p) * lerpf(0.75, 1.15, fast) * run
		var bend := maxf(0.0, cos(p)) * lerpf(1.1, 1.9, fast) * run + 0.12
		out[7 + i] = lerpf(swing + lean * 0.45, 0.75 if i == 0 else -0.25, _air)
		out[11 + i] = -lerpf(bend, 1.25 if i == 0 else 0.45, _air)
		# Langsam pumpen die Arme, bei hohem Tempo liegen sie nach hinten an.
		var arm_x := lerpf(-sin(p) * 0.9 * run, -1.25 + sin(p) * 0.08, fast)
		out[13 + i] = lerpf(arm_x, -0.7, _air)
		out[15 + i] = lerpf(side * lerpf(0.12, 0.3, fast), side * lerpf(1.25, 0.25, _dive), _air)
		out[17 + i] = lerpf(lerpf(1.4 * run + 0.1, 0.15, fast), 0.2, _air)
	# Linker Arm klemmt das Board an die Seite.
	out[13] = -0.05 + sin(_phase) * 0.08 * run
	out[15] = -0.42
	out[17] = 0.75
	return out


func _apply_pose() -> void:
	_hips.position = Vector3(0, _pose[0], _pose[1])
	_hips.rotation = Vector3(_pose[2], _pose[3], 0)
	_chest.rotation = Vector3(_pose[4], 0, 0)
	_head.rotation = Vector3(_pose[5], _pose[6], 0)
	for i in 2:
		_legs[i].rotation = Vector3(_pose[7 + i], 0, _pose[9 + i])
		_knees[i].rotation.x = _pose[11 + i]
		_arms[i].rotation = Vector3(_pose[13 + i], 0, _pose[15 + i])
		_elbows[i].rotation = Vector3(_pose[17 + i], 0, 0)
	_relax()


## Wie im Entwurf: Gewicht auf einem Bein, eine Hand in der Tasche, Kopf leicht schräg.
func _relax() -> void:
	var k := smoothstep(0.0, 1.0, _idle)
	if k <= 0.0:
		return
	var t := Time.get_ticks_msec() * 0.001
	var breath := sin(t * 1.7) * 0.012
	_hips.position += Vector3(0.035, -0.012, 0.0) * k
	_hips.rotation.z += 0.075 * k
	_chest.rotation += Vector3(0.07 + breath, 0.05, -0.12) * k
	_head.rotation += Vector3(-0.1 + breath, 0.16 + sin(t * 0.37) * 0.16, 0.07) * k
	_legs[0].rotation += Vector3(0.24, 0.3, -0.2) * k
	_knees[0].rotation.x -= 0.3 * k
	_legs[1].rotation += Vector3(0.0, -0.1, -0.075) * k
	_arms[1].rotation = _arms[1].rotation.lerp(Vector3(-0.52, 0.0, 0.42), k)
	_elbows[1].rotation = _elbows[1].rotation.lerp(Vector3(0.95, 0.0, -0.62), k)


## Pakete auf dem Rücken, das größte unten
func show_cargo(colors: Array) -> void:
	if _cargo:
		_cargo.queue_free()
	_cargo = _joint(_chest, Vector3(0, 0.06, 0.26))
	for i in colors.size():
		var size := Vector3(0.38, 0.24, 0.24) * (1.0 - i * 0.14)
		var p := Vector3(0, i * 0.235, -i * 0.012)
		_box(_cargo, p, size, colors[i])
		_box(_cargo, p, size * Vector3(0.18, 1.03, 1.03), SHIRT)


func shoulder(i: int) -> Vector3:
	return _elbows[i].to_global(Vector3(0, -0.29, 0))


## Ausgangspunkt der Lichtspuren: Hände, am Bike die Flügelspitzen oder Düsen
func trail_point(i: int) -> Vector3:
	if craft.bike < 0.5:
		return shoulder(i)
	var side := -1.0 if i == 0 else 1.0
	return craft.to_global(Vector3(side * lerpf(0.3, 1.75, craft.wings), lerpf(0.45, 0.66, craft.wings), 1.1))


func _joint(parent: Node3D, p: Vector3) -> Node3D:
	var n := Node3D.new()
	n.position = p
	parent.add_child(n)
	return n


## Hülle um Ringe [Höhe, Breite, Tiefe, Versatz nach hinten]. arc < PI lässt sie offen,
## turn dreht ihre Mitte (0 = hinten, PI = vorn).
func _loft(parent: Node3D, shape: Array, c: Color, arc := PI, sides := 14, turn := 0.0, line := 0.75) -> MeshInstance3D:
	var rings := _smooth(shape)
	var closed := arc >= PI
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := sides if closed else sides + 1
	for r: Array in rings:
		for i in n:
			var a := turn - arc + 2.0 * arc * i / sides
			st.add_vertex(Vector3(sin(a) * r[1], r[0], cos(a) * r[2] + r[3]))
	for k in rings.size() - 1:
		for i in sides:
			var p := k * n + i
			var q := k * n + (i + 1) % n
			for v: int in [p, p + n, q, q, p + n, q + n]:
				st.add_index(v)
	if closed:
		for k: int in [0, rings.size() - 1]:
			var r: Array = rings[k]
			var mid := rings.size() * n + (0 if k == 0 else 1)
			st.add_vertex(Vector3(0, r[0], r[3]))
			for i in n:
				var p := k * n + i
				var q := k * n + (i + 1) % n
				for v: int in ([mid, p, q] if k == 0 else [mid, q, p]):
					st.add_index(v)
	st.generate_normals()
	return _part(parent, Vector3.ZERO, st.commit(), c, line)


## Rundet die Stufen zwischen den Ringen aus.
static func _smooth(rings: Array) -> Array:
	var out: Array = []
	for i in rings.size() - 1:
		var before: Array = rings[maxi(i - 1, 0)]
		var after: Array = rings[mini(i + 2, rings.size() - 1)]
		for t: float in [0.0, 0.5]:
			var r: Array = []
			for k in 4:
				r.append(cubic_interpolate(rings[i][k], rings[i + 1][k], before[k], after[k], t))
			out.append(r)
	out.append(rings[-1])
	return out


static func _ring_at(rings: Array, y: float) -> Array:
	for r: Array in rings:
		if is_equal_approx(r[0], y):
			return r
	return rings[0]


## Schmaler Streifen längs über den Helm, x = Abstand von der Mitte
func _stripe(x: float, half: float) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Von der Stirn über den Scheitel in den Nacken, immer knapp über der Schale
	var path: Array[Vector3] = []
	var rings := _smooth(SHELL_RINGS)
	for r: Array in rings:
		if r[0] > 0.25:
			path.append(Vector3(r[0], -1.0, 0.0))
	rings.reverse()
	for r: Array in rings:
		if r[0] > -0.02:
			path.append(Vector3(r[0], 1.0, 0.0))
	for q in path:
		var r := _ring_at(rings, q.x)
		for e: float in [-half, half]:
			var w := sqrt(maxf(0.0, 1.0 - pow(minf(absf(x + e) / r[1], 1.0), 2.0)))
			var at := Vector3(x + e, q.x, r[3] + q.y * r[2] * w)
			var out := (at - Vector3(0, 0.16, 0)).normalized()
			st.set_normal(out)
			st.add_vertex(at + out * 0.007)
	for i in path.size() - 1:
		for v: int in [0, 1, 2, 1, 3, 2]:
			st.add_index(i * 2 + v)
	_part(_head, Vector3.ZERO, st.commit(), accent, 0.0)


func _bolt() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for p in BOLT:
		st.set_normal(Vector3(p.x * 2.0, 0, 1).normalized())
		st.add_vertex(Vector3(p.x, 0.22 + p.y, 0.022 + 0.156 * sqrt(1.0 - pow(p.x / 0.21, 2.0))))
	var tris := Geometry2D.triangulate_polygon(PackedVector2Array(BOLT))
	# Außenseite nach hinten drehen, sonst liegt der Blitz im Schatten
	tris.reverse()
	for i in tris:
		st.add_index(i)
	_part(_chest, Vector3.ZERO, st.commit(), accent, 0.0)


func _disc(parent: Node3D, p: Vector3, radius: float, h: float, c: Color) -> MeshInstance3D:
	var m := CylinderMesh.new()
	m.top_radius = radius * 0.86
	m.bottom_radius = radius
	m.height = h
	m.radial_segments = 16
	return _part(parent, p, m, c)


func _box(parent: Node3D, p: Vector3, size: Vector3, c: Color) -> MeshInstance3D:
	var m := BoxMesh.new()
	m.size = size
	return _part(parent, p, m, c)


func _part(parent: Node3D, p: Vector3, m: Mesh, c: Color, line := 0.75) -> MeshInstance3D:
	var mat := MeshKit.toon(c, line)
	if line <= 0.0:
		mat.next_pass = null
	if c == accent:
		_accented.append(mat)
	var n := MeshInstance3D.new()
	n.mesh = m
	n.material_override = mat
	n.position = p
	parent.add_child(n)
	return n
