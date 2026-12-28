class_name RunnerModel
extends Node3D
## Der Läufer: ein Roboter mit gemaltem Gesicht und einem Sonnenkern in der Brust.
## Die Teile kommen aus assets/models und hängen an Gelenken, bewegt wird per Code.

signal footstep

const ACCENT := Color(1.0, 0.384, 0.212)
const CASE := Color(0.925, 0.894, 0.863)

## Farbe von Streifen, Ohren, Knien und Fahrzeugkanten
var accent := ACCENT:
	set(c):
		accent = c
		_paint()
## Farbe des Gehäuses
var case_color := CASE:
	set(c):
		case_color = c
		_paint()
## Welches Gesicht aufgemalt ist, 0 bis 5
var face := 0:
	set(i):
		face = i
		_face_mat.set_shader_parameter("who", i)
## Nummer in Journal.HATS, -1 = keiner
var hat := -1:
	set(i):
		if hat != i:
			hat = i
			_wear()
## Ladung des Sonnenkerns, 0 bis 1
var energy := 1.0

var _mat := Models.own("solid")
var _core_mat := Models.own("solid")
var _face_mat := Models.own("face")
var _phase := 0.0
var _hips: Node3D
var _chest: Node3D
var _head: Node3D
var _cargo: Node3D
var _hat: Node3D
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
	_head = _joint(_chest, Vector3(0, 0.46, 0))
	_face_mat.set_shader_parameter("who", face)
	Models.put(_hips, "r_hips", Transform3D.IDENTITY, _mat)
	Models.put(_chest, "r_chest", Transform3D.IDENTITY, _core_mat)
	var h := Models.put(_head, "r_head", Transform3D.IDENTITY, _mat)
	for i in h.mesh.get_surface_count():
		if h.mesh.surface_get_name(i) == "face":
			h.set_surface_override_material(i, _face_mat)
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		var leg := _joint(_hips, Vector3(side * 0.115, -0.03, 0))
		var knee := _joint(leg, Vector3(0, -0.42, 0))
		var arm := _joint(_chest, Vector3(side * 0.265, 0.38, 0.0))
		var elbow := _joint(arm, Vector3(0, -0.27, 0))
		Models.put(leg, "r_thigh", Transform3D.IDENTITY, _mat)
		Models.put(knee, "r_shin", Transform3D.IDENTITY, _mat)
		Models.put(arm, "r_arm_l" if i == 0 else "r_arm_r", Transform3D.IDENTITY, _mat)
		Models.put(elbow, "r_fore_l" if i == 0 else "r_fore_r", Transform3D.IDENTITY, _mat)
		_legs.append(leg)
		_knees.append(knee)
		_arms.append(arm)
		_elbows.append(elbow)
	_wear()
	_paint()


func _wear() -> void:
	if _hat:
		_hat.queue_free()
		_hat = null
	if hat >= 0 and _head:
		_hat = Models.put(_head, "hat_" + Journal.HATS[hat].id, Transform3D.IDENTITY, _mat)


func _paint() -> void:
	for m: ShaderMaterial in [_mat, _core_mat, craft.mat]:
		m.set_shader_parameter("accent", accent)
		m.set_shader_parameter("body", case_color)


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
	# Der Kern glüht mit der Energie und flackert, wenn sie zur Neige geht.
	var low := smoothstep(0.35, 0.1, energy)
	_core_mat.set_shader_parameter("power", lerpf(0.12, 2.2, energy) * (1.0 - low * 0.45 * (0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.012))))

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
	# Im Schritttempo dreht er sich nur, in die Kurve legt er sich erst mit Schwung.
	var bank := 0.0 if on_foot else r.turn * (0.7 if r.gear == Runner.BOARD else 1.7) * smoothstep(3.0, 30.0, s)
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
	var over := Basis(Vector3.BACK, turn_over)
	if r.trick:
		var a := smoothstep(0.0, 1.0, r.trick_t) * TAU
		over = [over, Basis(Vector3.BACK, a), Basis(Vector3.UP, a), Basis(Vector3.UP, -a), Basis(Vector3.RIGHT, -a), Basis(Vector3.RIGHT, a)][r.trick]
		basis = basis * over
	position = _frame * (heart - over * heart + Vector3(0, sin(_spin * PI) * 0.9, 0))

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
		_box(_cargo, p, size * Vector3(0.18, 1.03, 1.03), CASE)


func shoulder(i: int) -> Vector3:
	return _elbows[i].to_global(Vector3(0, -0.29, 0))


## Ausgangspunkt der Lichtspuren: Hände, am Bike die Flügelspitzen oder Düsen
func trail_point(i: int) -> Vector3:
	if craft.bike < 0.5:
		return shoulder(i)
	var side := -1.0 if i == 0 else 1.0
	return craft.to_global(Vector3(side * lerpf(0.24, 2.3, craft.wings), lerpf(0.86, 0.85, craft.wings), 1.25))


func _joint(parent: Node3D, p: Vector3) -> Node3D:
	var n := Node3D.new()
	n.position = p
	parent.add_child(n)
	return n


func _box(parent: Node3D, p: Vector3, size: Vector3, c: Color) -> void:
	var m := BoxMesh.new()
	m.size = size
	var n := MeshInstance3D.new()
	n.mesh = m
	n.material_override = MeshKit.toon(c)
	n.position = p
	parent.add_child(n)
