class_name Runner
extends Node3D
## Bewegung in vier Gängen. Alle Werte zum Feintunen stehen hier oben.
## Einheiten: Meter und Sekunden. Mach 1 = 343 m/s.

signal landed(air: float)                 ## wie sauber, steht in landing
signal jumped
signal stepped
signal gear_changed(from: int, to: int, perfect: bool)
signal shift_denied(needed: float)
signal flight_denied                      ## Fracht muss am Boden bleiben
signal gear_locked                        ## dieser Gang kommt erst später in der Einführung
signal boomed
signal splashed(speed: float)
signal rail_changed(on: bool)
signal road_changed(text: String)          ## Abfahrt oder Autobahnkreuz
signal ceiling_reached
signal crashed(impact: float)               ## Sturz, Aufprall in m/s
signal bounced(impact: float)               ## Aufschlag während des Sturzes
signal bumped(impact: float)                ## abgeprallt, ohne zu stürzen
signal recovered                            ## wieder auf den Beinen
signal wall_changed(on: bool)              ## Wandfahrt beginnt oder endet
signal slammed(drop: float)              ## Stampfer trifft auf, aus so vielen Metern Höhe
signal tunnel_denied                        ## im Tunnel weder fliegen noch springen

const MACH := 343.0
const RUN := 0
const BOARD := 1
const BIKE := 2
const FLIGHT := 3

## Pro Gang: ab = Mindesttempo zum Hochschalten, motor = Reisetempo ohne Energie, top = Höchsttempo mit Energie,
## schub = Beschleunigung, lenken = Drehrate in rad/s, drift = Drehrate beim Driften
const DIVE_SLOPE := 1.4             ## steilster Sinkflug mit Strg: Meter hinunter je Meter voran
const GEARS: Array[Dictionary] = [
	{name = "Run", ab = 0.0, motor = 8.0, top = 8.0, schub = 16.0, lenken = 5.0, drift = 5.0},
	{name = "Board", ab = 0.0, motor = 70.0, top = 125.0, schub = 24.0, lenken = 0.55, drift = 1.9},
	{name = "Bike", ab = 58.0, motor = 208.0, top = 343.0, schub = 48.0, lenken = 0.24, drift = 0.95},
	{name = "Flight", ab = 319.0, motor = 514.0, top = 1029.0, schub = 85.0, lenken = 0.6, drift = 0.6},
]

@export var shift_pause := 0.5       ## Sekunden zwischen zwei Schaltvorgängen
@export var perfect_window := 0.9    ## Sekunden für perfektes Schalten
@export var gravity := 34.0          ## Schwerkraft im Stand ...
@export var gravity_fast := 0.15     ## ... und so viel mehr pro m/s Tempo
@export var jump_speed := 9.0
@export var brake_soft := Vector2(9.0, 0.42)    ## Sanft bremsen: m/s² im Stand und Zuwachs pro m/s Tempo
@export var brake_hard := Vector2(40.0, 1.3)    ## Vollbremsung mit der Drifttaste
@export var ease_time := 0.3         ## Sekunden, bis Gas und Bremse ganz greifen
@export var smooth_time := 0.03      ## Radstand: Über so viele Sekunden Fahrt liegt das Fahrzeug auf ...
@export var smooth_fast := 0.055     ## ... und so viele ab Mach 1
@export var sink_speed := 28.0       ## Darunter trägt das Wasser nicht mehr
@export var drift_drag := 0.035      ## Tempoverlust pro Sekunde beim Driften
@export var rail_speed := 1372.0     ## Autobahn: Mach 4
@export var rail_accel := 190.0
@export var rail_brake := 300.0      ## so bremst der Rechner vor einer Abfahrt
@export var grip := 1.35             ## An Kuppen hält der Magnet so viel mal stärker als die Schwerkraft ...
@export var grip_fast := 2.1         ## ... und so viel ab Mach 1
@export var perfect_angle := 0.13    ## Landung: Winkel zwischen Flugbahn und Boden (rad), bis hier perfekt ...
@export var hard_fall := 72.0        ## Hart ist nur ein echter Sturz: Tempo quer zum Boden in m/s im Stand ...
@export var hard_fall_fast := 0.16   ## ... und so viel mehr pro m/s Tempo. Ein normaler Sprung kommt auf rund 20
@export var wall_angle := 0.62       ## Knickt der Boden um mehr als das (rad) nach oben, ist es eine Wand
@export var crash_speed := 30.0      ## Aufprall in m/s, darunter prallt man nur ab
@export var surf_pull := 62.0        ## Hang surfen: Schub in m/s² bei senkrechtem Gefälle
@export var ceiling := 6000.0        ## Rand der Atmosphäre

## Ablauf eines Sturzes
enum { NONE, TUMBLE, LYING, RISING }
## Art der letzten Landung
enum { PLAIN, PERFECT, HARD }
const LIE_TIME := 1.1
const RISE_TIME := 0.8

const SPEED_LIMIT := 1372.0          ## Schneller geht es nirgends
const MAX_STEP := 1.0 / 120.0
const MAX_PITCH := 1.25

var planet: Planet
var courses: Courses
var fading := false                 ## verblasst gerade, sehen auch die Mitspieler
var rescuable := true
var skill := Skill.new()
var highways: Array[Highway] = []
var roads: Roads

var double_jump := false           ## durch das erste Siegel gelernt
var slam := false                  ## durch das zweite Siegel gelernt
var slamming := false              ## stürzt gerade gezielt auf den Boden
var move_input := Vector2.ZERO       ## x = rechts, y = vor
var jump_held := false
var dive_held := false
var drift_held := false
var burden := 0.0                    ## Fracht: 0 = leicht, 1 = so träge wie möglich
var no_flight := false               ## Fracht darf nicht fliegen
var gear_limit := FLIGHT             ## höchster erlaubter Gang, in der Einführung weniger
var on_trial := false                ## im Zeitlauf bleibt es beim Board
var rough := false                   ## neben der Strecke: im Zeitlauf bremst der Boden

var gear := 0
var speed := 0.0
var climb := 0.0                     ## Steigrate in m/s
var alt := 0.0                       ## Höhe über dem Meer
var up := Vector3.UP
var fwd := Vector3.FORWARD
var aim := Vector3.FORWARD           ## Blickrichtung der Kamera, waagrecht
var flight_pitch := 0.0
var airborne := false                ## nach Sprung oder Rampe
var swimming := false
var on_water := false
var on_rail := false
var lane := 0                        ## Autobahn: 0 = innere Spur, 1 = äußere Spur
var exit_ahead: Ramp                 ## nächste Ausfahrt, solange man auf der Autobahn ist
var exit_distance := 0.0
var slip := 0.0                      ## Driftwinkel des Fahrzeugs, positiv = nach links gedreht
var braking := false
var hard_brake := false              ## Vollbremsung
var air_time := 0.0
var turn := 0.0
var surface_up := Vector3.UP         ## oben aus Sicht des Fahrzeugs
var floor_height := 0.0
var shift_ready := -1.0              ## Sekunden, seit das Tempo den nächsten Gang erlaubt
var shift_cooldown := 0.0
var crash_state := NONE
var crash_time := 0.0                ## Sekunden im jetzigen Abschnitt des Sturzes
var tumble := Vector3.ZERO           ## Geschwindigkeit beim Stürzen
var landing_impact := 0.0            ## m/s der letzten Landung, senkrecht zum Boden
var landing := PLAIN
var half_trick := false              ## Die letzte Landung war hart, weil ein Trick nicht fertig war
var shaken := 0.0                    ## nach harter Landung: 1 bis 0, so lange flattert die Lenkung
var squat := 0.0                     ## Federweg in Metern, unter 0 = eingefedert
var wall_side := 0                   ## Wandfahrt: -1 links, 1 rechts, 0 = keine
var trick := 0                       ## laufender Lufttrick, siehe TRICKS
var trick_t := 0.0                   ## 0 bis 1
var last_trick := 0
var obstacles := PackedVector4Array()
var model: RunnerModel

## Lufttricks nach Richtung: keine, links, rechts, vor, zurück
const TRICKS: Array[String] = ["", "BARREL ROLL", "SPIN LEFT", "SPIN RIGHT", "FRONT FLIP", "BACK FLIP"]
const TRICK_TIME := 0.62
const SLAM_HEIGHT := 5.0
const SLAM_FALL := 120.0             ## Sinkrate beim Stampfer in m/s
const WALL_FALL := 5.5               ## an der Wand zieht es nur schwach nach unten

var _wall: Course
var _wall_s := 0.0
var _wall_u := 0.0
var _wall_h := 0.0                   ## Höhe über der gedachten Bahn
var _wall_v := 0.0
var _wall_time := 0.0
var _wall_block := 0.0
var _jump_buffer := 0.0
var _second := false                 ## zweiter Sprung schon verbraucht
var _slam_from := 0.0
var _boom_armed := true
var _was_below := true
var _rail: Highway
var _ramp: Ramp
var _phi := 0.0
var _rail_dir := 1.0
var _side := 0.0                     ## Meter rechts neben dem Mittelstreifen
var _side_speed := 0.0
var _along := 0.0
var _steered := false                ## A oder D ist noch vom letzten Spurwechsel gedrückt
var _offset := Vector3.ZERO
var _track_time := 0.0
var _track_block := 0.0
var _curve := 0.0                    ## Beschleunigung nach oben, um dem Boden zu folgen
var _squat_speed := 0.0
var _load := 0.0                     ## Druck auf die Federung aus Mulden und Kuppen
var _yaw := 0.0
var _gas := 0.0                      ## 0 bis 1, baut sich weich auf
var _brake := 0.0
var _push := Vector3.ZERO            ## Rückstoß vom letzten Abprallen
var _flight_time := 0.0
var _swim_gear := BOARD


func _ready() -> void:
	model = RunnerModel.new()
	add_child(model)
	model.footstep.connect(func() -> void: stepped.emit())


func velocity() -> Vector3:
	return tumble if crash_state == TUMBLE else fwd * speed + up * climb


func height_above() -> float:
	return alt - floor_height


func on_track() -> bool:
	if wall_side:
		return true
	return on_rail


## Gerade gestürzt oder noch am Aufstehen
func down() -> bool:
	return crash_state != NONE


func on_ramp() -> bool:
	return on_rail and _ramp != null


func drifting() -> bool:
	return drift_held and (gear == BOARD or gear == BIKE) and speed > 14.0 and not (airborne or swimming or on_rail or braking)


## C am Boden: Das Fahrzeug schmiegt sich an den Hang.
func surfing() -> bool:
	return dive_held and gear in [BOARD, BIKE] and speed > 12.0 and not (airborne or swimming or on_rail or down())


## Kurzer Schub, auch über das Höchsttempo hinaus. Der Überschuss rollt danach aus.
func boost(amount: float) -> void:
	if gear != RUN and not down():
		speed = minf(speed + amount, GEARS[gear].top * 1.25)


## Absprung aus der Senke heraus: Je steiler es gerade bergauf geht, desto weiter.
func pop() -> void:
	if airborne or on_rail or climb < speed * 0.05:
		return
	airborne = true
	air_time = 0.0
	climb = climb * 1.05 + 5.0 + speed * 0.035


## Klapprampe: hebt sofort ab
func kick(rise: float) -> void:
	airborne = true
	air_time = 0.0
	climb = maxf(climb, 0.0) + rise


func press_jump() -> void:
	_jump_buffer = 0.15


## Stampfer: aus der Luft gezielt nach unten. Je höher und je steiler der Hang, desto mehr Schub.
func press_slam() -> void:
	if slam and airborne and not slamming and not on_trial and gear in [BOARD, BIKE] and height_above() > SLAM_HEIGHT:
		slamming = true
		trick = 0
		_slam_from = alt


func place(d: Vector3, heading: Vector3) -> void:
	planet.jump_to(d)
	floor_height = planet.floor_alt(Vector3.ZERO)
	alt = floor_height
	position = planet.at_altitude(Vector3.ZERO, alt)
	up = planet.up_at(position)
	fwd = (heading - up * heading.dot(up)).normalized()
	aim = fwd
	surface_up = up
	speed = 0.0
	climb = 0.0
	flight_pitch = 0.0
	airborne = false
	shaken = 0.0
	squat = 0.0
	_squat_speed = 0.0
	crash_state = NONE
	swimming = false
	on_rail = false
	wall_side = 0
	trick = 0
	_ramp = null
	_yaw = 0.0
	slip = 0.0
	_set_gear(RUN, false)


## Direkt nach place(): schon in Fahrt losrollen
func launch(g: int, v: float) -> void:
	gear = g
	speed = v
	shift_cooldown = 0.0
	shift_ready = -1.0
	model.transform_to(g)


# --- Schalten ---------------------------------------------------------------

## Darf es hier überhaupt noch einen Gang höher gehen? Das Tempo zählt dabei nicht.
func can_go_higher() -> bool:
	return gear < gear_limit and not on_track() and not (gear == BIKE and no_flight) and not (gear >= BOARD and on_trial)


func shift_up() -> void:
	if swimming or down() or gear >= FLIGHT or shift_cooldown > 0.0:
		return
	if gear >= gear_limit:
		gear_locked.emit()
		return
	if on_trial and gear >= BOARD:
		flight_denied.emit()
		return
	var next := GEARS[gear + 1]
	if speed < next.ab:
		shift_denied.emit(next.ab)
		return
	if gear + 1 == FLIGHT and no_flight:
		flight_denied.emit()
		return
	if gear + 1 == FLIGHT and on_track():
		tunnel_denied.emit()
		return
	var perfect := shift_ready >= 0.0 and shift_ready < perfect_window
	_set_gear(gear + 1, perfect)
	if perfect:
		skill.score(Skill.SHIFT)
		# Extraschub, aber nie über das Höchsttempo des neuen Gangs hinaus
		speed = maxf(speed, minf(speed * 1.08 + 8.0, GEARS[gear].top))
	if gear == FLIGHT:
		flight_pitch = 0.16
		_flight_time = 0.0
		airborne = false


func shift_down() -> void:
	if swimming or down() or gear == RUN or shift_cooldown > 0.0:
		return
	if gear == BOARD and on_track():
		return
	if gear == FLIGHT:
		airborne = true
		air_time = 0.0
	_set_gear(gear - 1, false)


func _set_gear(g: int, perfect: bool) -> void:
	var from := gear
	gear = g
	shift_ready = -1.0
	_was_below = false
	if from != g:
		shift_cooldown = shift_pause
		gear_changed.emit(from, g, perfect)


# --- Ablauf -----------------------------------------------------------------

func advance(delta: float) -> void:
	obstacles = _find_obstacles() if not on_rail and (height_above() < 120.0 or down()) else PackedVector4Array()
	var old := fwd
	var old_speed := speed
	shift_cooldown = maxf(0.0, shift_cooldown - delta)
	if not swimming and not down() and not on_track():
		_try_tracks()
	var time := minf(delta, 0.1)
	var steps := ceili(time / MAX_STEP)
	for i in steps:
		_step(time / steps)
	# Letzte Sicherung: Kein Zusammenspiel von Schüben kommt über die Obergrenze.
	speed = clampf(speed, 0.0, SPEED_LIMIT)
	turn = lerpf(turn, old.signed_angle_to(fwd, up) / maxf(delta, 0.001), 1.0 - exp(-8.0 * delta))
	_update_shift_window(delta)
	skill.update(self, delta)
	spring(delta)
	if speed > MACH * 1.02 and old_speed <= speed and _boom_armed:
		_boom_armed = false
		boomed.emit()
	elif speed < MACH * 0.85:
		_boom_armed = true
	surface_up = surface_up.lerp(_ground_up(), 1.0 - exp(-(16.0 if gear in [BOARD, BIKE] and not airborne else 7.0) * delta)).normalized()
	model.animate(self, delta)


## Federung: Das Fahrzeug klebt am Boden, der Fahrer federt darüber. Einmal nachwippen, dann Ruhe.
func spring(delta: float) -> void:
	shaken = maxf(0.0, shaken - delta / 0.9)
	var riding := gear in [BOARD, BIKE] and not (airborne or swimming or on_rail or down())
	var goal := clampf(-_load * 0.0016, -0.16, 0.08) if riding else (0.06 if airborne else 0.0)
	var left := minf(delta, 0.1)
	while left > 0.0:
		var dt := minf(left, 1.0 / 120.0)
		_squat_speed += (300.0 * (goal - squat) - 15.0 * _squat_speed) * dt
		squat = clampf(squat + _squat_speed * dt, -0.42, 0.14)
		left -= dt


## Der Extraschub zählt nur, wenn man die Schwelle gerade erst durch Beschleunigen erreicht hat.
func _update_shift_window(delta: float) -> void:
	if gear == RUN or not can_go_higher():
		shift_ready = -1.0
		return
	var ready: bool = speed >= GEARS[gear + 1].ab
	if not ready:
		_was_below = true
		shift_ready = -1.0
	elif shift_ready >= 0.0:
		shift_ready += delta
	elif _was_below:
		shift_ready = 0.0
	else:
		shift_ready = perfect_window


func _ground_up() -> Vector3:
	if wall_side:
		return (up * 0.32 - fwd.cross(up) * wall_side * 0.95).normalized()
	if on_rail or airborne or gear == FLIGHT or swimming or down():
		return up
	# Zu Fuß steht man auch am Hang fast aufrecht. Schnell zählt nur noch der grobe Hang.
	var much := 0.3 if gear == RUN else lerpf(1.0, 0.85, clampf(speed / MACH, 0.0, 1.0))
	return up.slerp(planet.normal(position, maxf(1.0, speed * 0.045)), much)


func _step(dt: float) -> void:
	_jump_buffer = maxf(0.0, _jump_buffer - dt)
	_track_block = maxf(0.0, _track_block - dt)
	braking = move_input.y < -0.3 and not swimming
	hard_brake = braking and drift_held
	if swimming:
		_swim_step(dt)
		return
	if down():
		_crash_step(dt)
		return
	if on_rail:
		_rail_step(dt)
		return
	if not airborne:
		_second = false
		slamming = false
	_drive(dt)
	_wall_block = maxf(0.0, _wall_block - dt)
	if wall_side:
		_wall_step(dt)
		return
	_steer(dt)
	var flat := speed * cos(flight_pitch) if gear == FLIGHT else speed
	if _hit_obstacle(flat * dt):
		return
	_travel((fwd * flat + _swerve(flat) + _push) * dt)
	_push *= exp(-4.0 * dt)
	_push_out()
	if _hit_tunnel():
		return
	var h := planet.ground(position)
	floor_height = maxf(h, 0.0)
	on_water = h < 0.0
	if gear == FLIGHT:
		_fly_step(dt)
	elif airborne:
		_air_step(dt)
	elif gear == RUN:
		_run_step(dt)
	else:
		_ride_step(dt)
	if down():
		return
	position = planet.at_altitude(position, alt)
	if on_water and not airborne and gear < FLIGHT and height_above() < 16.0 and (speed < sink_speed or braking):
		_fall_in()


## Bewegt sich auf der Kugel und nimmt die Laufrichtung mit.
func _travel(d: Vector3) -> void:
	position += d
	up = planet.up_at(position)
	fwd = (fwd - up * fwd.dot(up)).normalized()
	aim = (aim - up * aim.dot(up)).normalized()


func _drive(dt: float) -> void:
	var g := GEARS[gear]
	var top := skill.top(gear)
	if rough:
		top *= 0.6
	if surfing():
		speed = clampf(speed - climb / maxf(speed, 1.0) * surf_pull * (1.0 if climb < 0.0 else 0.55) * dt, 0.0, g.top * 1.25)
	elif gear == BOARD and not airborne and speed > 3.0:
		# Rollt wie ein Skateboard: bergab schneller, bergauf langsamer
		speed = maxf(0.0, speed - climb / speed * 9.8 * dt)
	# Nur Vorwärts gibt Gas, Lenken allein lässt das Tempo ausrollen.
	var gas := clampf(move_input.y, 0.0, 1.0)
	_gas = move_toward(_gas, gas, dt / ease_time) if gas > 0.1 else 0.0
	_brake = move_toward(_brake, clampf(-move_input.y, 0.0, 1.0), dt / ease_time) if braking else 0.0
	if braking:
		speed = maxf(0.0, speed - _brake_force() * dt)
		if climb > 0.0 and gear == FLIGHT:
			climb *= exp(-(2.5 if hard_brake else 0.8) * dt)
		return
	if gas < 0.1:
		if not airborne:
			speed = maxf(0.0, speed - ((3.0 if gear != RUN else 16.0) + speed * 0.06) * dt)
	elif drifting():
		speed *= exp(-drift_drag * dt)
	elif speed < top:
		var push: float = g.schub * maxf(0.35, 1.0 - pow(speed / top, 3.0)) * (1.0 - 0.4 * burden) * _gas
		if gear != RUN:
			# Aus dem Stand sanft anfahren, damit man auch langsam durch einen Ort kommt
			push *= lerpf(0.35, 1.0, smoothstep(0.0, 32.0, speed))
		if not airborne and climb < 0.0:
			# Schweres schiebt bergab.
			push += -climb / maxf(speed, 10.0) * gravity * 4.0 * burden
		speed = minf(top, speed + push * dt)
	if speed > top:
		# Zu Fuß wird Überschuss schnell abgebaut, sonst rollt er sanft aus.
		speed = maxf(top, speed - (speed - top) * (3.0 if gear == RUN else (0.12 if surfing() else 0.3)) * dt)


## Verzögerung in m/s²
func _brake_force() -> float:
	var b := brake_hard if hard_brake else brake_soft
	return (b.x + b.y * speed) * _brake * (1.0 - 0.35 * burden)


func _steer(dt: float) -> void:
	if speed < 0.1 and move_input.length() < 0.15:
		return
	var offset := 0.0
	if move_input.length() > 0.15:
		offset = atan2(-move_input.x, absf(move_input.y))
		if speed > 12.0:
			offset = clampf(offset, -1.1, 1.1)
	var want := aim.rotated(up, offset)
	var drift := drifting()
	var rate: float = GEARS[gear].drift if drift else GEARS[gear].lenken
	if gear == BIKE:
		rate *= lerpf(1.35, 0.85, clampf(speed / MACH, 0.0, 1.0))
	rate *= (1.0 - 0.3 * burden) * (1.0 - 0.6 * shaken)
	# Nur im Schritttempo wendig genug zum Rangieren
	rate = lerpf(3.4, rate, smoothstep(0.0, 45.0, speed)) if gear != RUN else 7.0
	var diff := fwd.signed_angle_to(want, up)
	var goal := clampf(diff * (5.0 if speed < 12.0 or drift else 2.5), -rate, rate)
	# Die Lenkung baut sich weich auf und ab.
	if courses and speed > 15.0 and gear != RUN and not airborne:
		# Steilkurve und Halfpipe: Die Schräge schiebt das Fahrzeug von selbst herum.
		var lean := courses.lean(up, fwd)
		goal += lean / sqrt(1.0 + lean * lean) * (22.0 + speed * 0.28) / speed
	_yaw = lerpf(_yaw, goal, 1.0 - exp(-(16.0 if speed < 12.0 else (7.0 if drift else 5.0)) * dt))
	fwd = fwd.rotated(up, _yaw * dt).normalized()
	slip = lerpf(slip, clampf(_yaw / rate, -1.0, 1.0) * 0.75 if drift else 0.0, 1.0 - exp(-(6.0 if drift else 4.0) * dt))


# --- Zu Fuß -------------------------------------------------------------------

func _run_step(dt: float) -> void:
	alt = floor_height
	climb = 0.0
	if _jump_buffer > 0.0:
		_hop(jump_speed)


func _hop(strength: float) -> void:
	_jump_buffer = 0.0
	airborne = true
	air_time = 0.0
	climb = maxf(climb, 0.0) + strength
	jumped.emit()


# --- Board und Bike: kleben am Boden, bis die Fliehkraft an einer Kuppe stärker ist ---------------------------------------

## Wie früh der Flug über dem Boden abfängt. Langsam zügig, schnell weich.
func _tightness() -> float:
	return lerpf(12.0, 1.7, pow(clampf(speed / 750.0, 0.0, 1.0), 0.28))


## So hoch schwebt das Fahrzeug über dem Boden.
func _clearance() -> float:
	return lerpf(0.0, 3.0 if gear == FLIGHT else 0.7, smoothstep(60.0, 700.0, speed))


## Bahn direkt über dem Boden: x = Höhe, y = Steigrate. Gemittelt wird nur über den Radstand, gleich weit
## nach vorn und hinten. So klebt das Fahrzeug am Boden, ohne an jeder Kante zu zittern.
func _track_height() -> Vector2:
	const N := 6
	var gap := maxf(speed * lerpf(smooth_time, smooth_fast, clampf(speed / MACH, 0.0, 1.0)), 1.5) / 2.5
	var hs := PackedFloat64Array()
	for i in range(-N - 1, N + 2):
		hs.append(planet.floor_alt(position + fwd * gap * i))
	var wide := Vector3.ZERO      # Höhe, Steigung, Gewicht
	var bend := Vector2.ZERO
	var near := Vector3.ZERO
	for i in range(1, 2 * N + 2):
		var x := float(i - N - 1) / 2.5
		var v := Vector3(hs[i], (hs[i + 1] - hs[i - 1]) / (2.0 * gap), 1.0)
		wide += v * exp(-0.5 * x * x)
		var k := exp(-2.5 * x * x)
		near += v * k
		bend += Vector2((hs[i + 1] - 2.0 * hs[i] + hs[i - 1]) / (gap * gap), 1.0) * k
	wide /= wide.z
	_curve = bend.x / bend.y * speed * speed
	# Auf Kuppen läge das breite Mittel im Boden: Dort zählt weich der Boden direkt darunter.
	var bump := near / near.z - wide
	var clear := _clearance()
	var soft := 0.3 + clear * 2.0
	var root := sqrt(bump.x * bump.x + soft * soft)
	return Vector2(wide.x + (bump.x + root - soft) * 0.5 + clear, (wide.y + bump.y * 0.5 * (1.0 + bump.x / root)) * speed)


## Für den Flug: weicher Höchstwert des Geländes in einem Fenster voraus.
func _ride_height(w: float) -> float:
	const N := 13
	var clear := _clearance()
	var span := speed * 4.4 / w
	var soft := 0.4 + clear * 0.75
	var hs: Array[float] = []
	var top := -INF
	for i in N:
		var h := planet.floor_alt(position + fwd * span * (float(i) / (N - 1) - 0.04))
		hs.append(h)
		top = maxf(top, h)
	var sum := 0.0
	var weight := 0.0
	for i in N:
		# Der Rand des Fensters blendet weich ein, damit neue Kuppen nicht springen.
		var x := float(i) / (N - 1)
		var k := smoothstep(0.0, 0.22, x + 0.10) * (1.0 - smoothstep(0.45, 1.0, x)) + 0.002
		sum += k * exp((hs[i] - top) / soft)
		weight += k
	return top + soft * log(sum / weight) + clear


func _ride_step(dt: float) -> void:
	if _jump_buffer > 0.0:
		_hop(14.0 + speed * 0.06)
		_air_step(dt)
		return
	var lip := courses.lip(up, fwd, speed * 0.55) if courses and speed > 30.0 else -1.0
	if lip >= 0.0:
		_climb_lip(lip, dt)
		return
	if speed > 30.0 and _edge_ahead():
		# Der Boden bricht weg: Die Kante wird zur Absprungrampe.
		_take_off()
		_air_step(dt)
		return
	var track := _track_height()
	if speed > crash_speed and _wall_ahead():
		return
	# An einer Kuppe fällt der Boden schneller weg, als der Magnet ziehen kann: abheben.
	if speed > 20.0 and not dive_held and _curve < -_weight() * lerpf(grip, grip_fast, clampf(speed / MACH, 0.0, 1.0)) and climb > -speed * 0.25:
		_take_off()
		_air_step(dt)
		return
	_load = lerpf(_load, clampf(_curve, -120.0, 120.0), 1.0 - exp(-20.0 * dt))
	alt = maxf(track.x, floor_height)
	climb = track.y


## Schwerkraft auf das Fahrzeug, nimmt mit dem Tempo zu, damit Sprünge überschaubar bleiben
func _weight() -> float:
	return gravity + speed * gravity_fast


## Sprungrampe: bis zur Kante genau der Fahrbahn folgen, damit die volle Steigung im Absprung steckt
func _climb_lip(lip: float, dt: float) -> void:
	if lip <= speed * dt * 1.5 + 0.5:
		_take_off()
		_air_step(dt)
		return
	var rise := (floor_height - planet.floor_alt(position - fwd * 8.0)) / 8.0
	climb = lerpf(climb, rise * speed, 1.0 - exp(-20.0 * dt))
	alt = floor_height + _clearance()


## Hebt ab. An einer Kante zählt die Steigung der Rampe davor, nicht das geglättete Gelände.
func _take_off() -> void:
	airborne = true
	air_time = 0.0
	var lip := planet.floor_alt(position - fwd * 4.0)
	var rise := (lip - planet.floor_alt(position - fwd * 14.0)) / 10.0
	if rise > 0.0 and lip - planet.floor_alt(position + fwd * 14.0) > 3.0:
		climb = maxf(climb, minf(rise, 0.5) * speed)


## Knickt der Boden direkt voraus hart nach oben, wird es ein Aufprall.
func _wall_ahead() -> bool:
	var far := maxf(speed * 0.03, 3.0)
	var here := planet.floor_alt(position)
	if alt - here > 6.0:
		return false
	var rise := atan((planet.floor_alt(position + fwd * far) - here) / far)
	if rise < 0.45 or rise - atan((here - planet.floor_alt(position - fwd * far)) / far) < wall_angle:
		return false
	crash((up * cos(rise) - fwd * sin(rise)).normalized())
	return true


## true, wenn der Boden direkt voraus viel steiler abfällt als unter dem Fahrzeug
func _edge_ahead() -> bool:
	if height_above() > _clearance() + 6.0:
		return false
	var far := maxf(speed * 0.12, 14.0)
	var drop := floor_height - planet.floor_alt(position + fwd * far)
	if drop < maxf(far * 0.32, 9.0):
		return false
	return drop - (planet.floor_alt(position - fwd * far) - floor_height) > far * 0.4


## Sanfter Boden: Je näher, desto stärker schiebt er weg, ohne harten Anschlag.
func _stay_above(dt: float) -> void:
	var least := _clearance() * 0.22
	if alt < floor_height + least:
		var gap := floor_height + least - alt
		alt += gap * (1.0 - exp(-14.0 * dt))
		climb = maxf(climb, 0.0) if alt < floor_height else climb
	alt = maxf(alt, floor_height)


func _air_step(dt: float) -> void:
	air_time += dt
	if _catch_wall():
		return
	if _jump_buffer > 0.0 and double_jump and not _second and not slamming and not on_trial and not drift_held and trick == 0 \
			and air_time > 0.12 and height_above() > 2.0:
		_second = true
		_hop(16.0 + speed * 0.08)
	if not slamming:
		_trick_step(dt)
	var g := _weight() + minf(height_above() * 0.05, 150.0)
	if dive_held:
		g += 90.0 + speed * 0.2
	climb -= g * dt
	if dive_held:
		# Gerade hinunter bis zum Boden. Die Grenze hängt nie von der Höhe ab, sonst würde die Bahn von selbst flacher.
		climb = maxf(climb, minf(climb + g * dt, -maxf(140.0, speed * DIVE_SLOPE)))
	else:
		# Ohne Strg fängt sich der Fall weich, je tiefer, desto mehr.
		var most := -clampf(60.0 + height_above() * 0.7, 140.0, 900.0)
		if climb < most:
			climb = lerpf(climb, most, 1.0 - exp(-4.0 * dt))
	if slamming:
		climb = minf(climb, -SLAM_FALL)
	alt += climb * dt
	if gear == RUN:
		if alt <= floor_height:
			alt = floor_height
			_land()
		return
	# Kein Abfangen: Es geht im freien Fall weiter, bis die Räder den Boden berühren.
	var track := _track_height()
	if alt > maxf(track.x, floor_height):
		return
	if slamming:
		_stamp(track.y)
		alt = maxf(track.x, floor_height)
		climb = track.y
		return
	if _too_steep(track.y):
		alt = floor_height + 0.6
		crash(planet.normal(position, maxf(2.0, speed * 0.02)))
		return
	_touch_down(maxf(track.y - climb, 0.0))
	alt = maxf(track.x, floor_height)
	climb = track.y


## Der Stampfer trifft auf: Die Wucht geht bergab in Tempo über, auf flachem Boden nur ein Teil davon.
func _stamp(slope: float) -> void:
	var drop := maxf(_slam_from - floor_height, 0.0)
	var steep := clampf(-slope / maxf(speed, 10.0), 0.0, 0.5)
	landing_impact = minf(slope - climb, 60.0)
	landing = PLAIN
	touch(-landing_impact)
	boost(5.0 + minf(drop * 0.08, 8.0) + steep * 40.0)
	skill.score(Skill.SLAM, clampf(0.4 + drop * 0.012 + steep, 0.4, 1.4))
	slammed.emit(drop)
	_land()


## Aufsetzen: fall = Tempo quer zum Boden. Was die Flugbahn nicht mitbringt, frisst die Federung.
func _touch_down(fall: float) -> void:
	landing_impact = fall
	var angle := atan2(fall, speed)
	landing = PLAIN
	touch(-fall)
	if air_time > 0.3 and speed > 12.0:
		if angle < perfect_angle and air_time > 0.5:
			landing = PERFECT
		elif fall > hard_fall + speed * hard_fall_fast:
			landing = HARD
			shaken = 1.0
			speed *= 0.85
		elif fall > 26.0:
			speed *= 1.0 - minf((fall - 26.0) * 0.0025, 0.10)
	half_trick = false
	if trick:
		# Nicht fertig geworden: Das Fahrzeug steht noch quer.
		if trick_t < 0.6 and speed > 12.0:
			landing = HARD
			half_trick = true
			shaken = 1.0
			speed *= 0.85
		trick = 0
	skill.landed(self, air_time)
	_land()


## Trifft die Flugbahn zu frontal auf den Boden? slope = Steigrate, die der Boden hier verlangt
func _too_steep(slope: float) -> bool:
	if speed < crash_speed:
		return false
	var hit := atan2(slope, speed) - atan2(climb, speed)
	# In einen Hang hinein geht es schneller schief als auf flachem Boden.
	var uphill := slope > speed * 0.2
	return hit > (0.72 if uphill else 1.05) and (slope - climb) * cos(atan2(slope, speed)) > (26.0 if uphill else 58.0)


## Stoß in die Federung, rate = Sinkrate in m/s
func touch(rate: float) -> void:
	_squat_speed -= clampf(-rate, 0.0, 34.0) * 0.32


func _land() -> void:
	airborne = false
	if air_time > 0.3:
		landed.emit(air_time)


# --- Wandfahrt und Lufttricks --------------------------------------------------------------

## Aus der Luft an eine Fahrwand: Man muss zu ihr hinlenken oder schon dicht daneben sein.
func _catch_wall() -> bool:
	if courses == null or _wall_block > 0.0 or speed < 22.0 or gear != BOARD and gear != BIKE:
		return false
	for c: Course in courses.near(up * Planet.RADIUS):
		var at := c.locate(up)
		if at == null or c.wall[at.i] == 0:
			continue
		var w := c.wall[at.i]
		var gap := at.half + Course.WALL_OUT - at.u * w
		var h := alt - c.base_at(at)
		if gap < -1.0 or gap > (16.0 if move_input.x * w > 0.3 else 4.0) or h < -4.0 or h > Course.WALL_TOP + 3.0 or fwd.dot(c.heading(at.s)) < 0.6:
			continue
		wall_side = w
		_wall = c
		_wall_s = at.s
		_wall_u = at.u
		# Sinkt man im selben Augenblick unter die Bahn, beginnt die Wandfahrt auf ihr.
		_wall_h = h + maxf(floor_height - alt, 0.0)
		alt = maxf(alt, floor_height)
		_wall_v = clampf(climb * 0.45, 4.0 if h < 3.0 else -2.0, 9.0)
		_wall_time = 0.0
		airborne = false
		trick = 0
		wall_changed.emit(true)
		return true
	return false


func _wall_step(dt: float) -> void:
	_wall_time += dt
	_wall_s += speed * dt
	var i := clampi(int(_wall_s / Course.STEP), 0, _wall.wall.size() - 1)
	_wall_v -= WALL_FALL * dt
	_wall_h += _wall_v * dt
	if _wall_h > Course.WALL_TOP - 2.0:
		_wall_h = Course.WALL_TOP - 2.0
		_wall_v = minf(_wall_v, 0.0)
	var edge := wall_side * (_wall.half_at(_wall_s) + Course.WALL_OUT - 0.35)
	_wall_u = lerpf(_wall_u, edge, 1.0 - exp(-9.0 * dt))
	var before := alt
	up = _wall.dir_at(_wall_s, _wall_u)
	fwd = _wall.heading(_wall_s)
	fwd = (fwd - up * fwd.dot(up)).normalized()
	aim = (aim - up * aim.dot(up)).normalized()
	var x := clampf(_wall_s / Course.STEP - i, 0.0, 1.0)
	var j := mini(i + 1, _wall.alt.size() - 1)
	alt = lerpf(_wall.alt[i] - _wall.lift[i], _wall.alt[j] - _wall.lift[j], x) + _wall_h
	position = planet.from_dir(up, alt)
	floor_height = planet.floor_alt(position)
	if alt < floor_height:
		_wall_h += floor_height - alt
		alt = floor_height
		position = planet.from_dir(up, alt)
	on_water = false
	climb = (alt - before) / maxf(dt, 0.0001)
	_yaw = 0.0
	slip = 0.0
	if _jump_buffer > 0.0 or _wall.wall[i] != wall_side or speed < 15.0 or _wall_h < 0.3 and _wall_time > 0.7:
		_leave_wall(_jump_buffer > 0.0)


## strong = abgestoßen, sonst rutscht man unten heraus
func _leave_wall(strong: bool) -> void:
	var away := fwd.cross(up) * -wall_side
	wall_side = 0
	_jump_buffer = 0.0
	_wall_block = 0.3
	airborne = true
	air_time = 0.0
	climb = 10.0 + speed * 0.05 if strong else 3.0
	_push = away * (46.0 if strong else 26.0)
	wall_changed.emit(false)
	if _wall_time > 0.5:
		skill.score(Skill.WALL, clampf(0.6 + _wall_time * 0.35, 0.6, 1.5))
	if strong:
		jumped.emit()


## In der Luft Drift halten und eine Richtung wählen. Wer nicht fertig wird, landet hart.
func _trick_step(dt: float) -> void:
	if gear != BOARD and gear != BIKE:
		trick = 0
		return
	if trick == 0:
		if drift_held and air_time > 0.12 and height_above() > 2.5 and climb > -60.0:
			trick = 1
			if absf(move_input.x) > 0.3:
				trick = 2 if move_input.x < 0.0 else 3
			elif move_input.y < -0.3:
				trick = 5
			elif jump_held or dive_held:
				trick = 4
			trick_t = 0.0
		return
	trick_t += dt / TRICK_TIME
	if trick_t >= 1.0:
		last_trick = trick
		trick = 0
		skill.score(Skill.TRICK)


# --- Flug ---------------------------------------------------------------------

func _fly_step(dt: float) -> void:
	_flight_time += dt
	var push := float(jump_held) - float(dive_held)
	flight_pitch = clampf(flight_pitch + push * 1.1 * dt, -MAX_PITCH, MAX_PITCH)
	# Rand der Atmosphäre: Die Nase wird weich auf waagrecht gedrückt.
	var room := clampf((ceiling - alt) / 1400.0, 0.0, 1.0)
	var most := MAX_PITCH * room
	if flight_pitch > most:
		if room < 0.25:
			ceiling_reached.emit()
		flight_pitch = most
	# Unter etwa 700 km/h tragen die Flügel nicht mehr, man sinkt langsam.
	var sink := 45.0 * (1.0 - smoothstep(60.0, 200.0, speed))
	var want := speed * sin(flight_pitch) - sink
	climb = lerpf(climb, want, 1.0 - exp(-6.0 * dt))
	alt = minf(alt + climb * dt, ceiling)
	if _flight_time > 1.5 and climb < 2.0:
		# Zu nah am Boden: automatisch zurück aufs Bike.
		var w := _tightness()
		if alt - _ride_height(w) <= maxf(-climb / w, 0.0) + 6.0:
			_set_gear(BIKE, false)
			flight_pitch = 0.0
			airborne = true
			air_time = 0.0
	if alt < floor_height + 1.0 and speed > crash_speed:
		var slope := _track_height().y
		if atan2(slope, speed) - atan2(climb, speed) > 0.42:
			alt = floor_height + 0.6
			crash(planet.normal(position, maxf(2.0, speed * 0.02)))
			return
	_stay_above(dt)


# --- Wasser -----------------------------------------------------------------

func _fall_in() -> void:
	swimming = true
	_swim_gear = maxi(gear, BOARD)
	splashed.emit(speed)


func _swim_step(dt: float) -> void:
	# Wasser bremst sehr stark, danach langsames Schwimmen.
	var goal := 6.0 if move_input.length() > 0.15 else 0.0
	speed = lerpf(speed, goal, 1.0 - exp(-(4.5 if speed > goal else 1.5) * dt))
	_steer(dt)
	_travel(fwd * speed * dt)
	var h := planet.ground(position)
	on_water = h < 0.0
	floor_height = maxf(h, 0.0)
	var bob := -1.15 + sin(Time.get_ticks_msec() * 0.002) * 0.06
	climb = lerpf(climb, clampf((bob - alt) * 4.0, -30.0, 9.0), 1.0 - exp(-6.0 * dt))
	alt = maxf(alt + climb * dt, maxf(h, -3.0))
	if _jump_buffer > 0.0:
		# Raus aus dem Wasser und direkt weiter
		swimming = false
		speed = maxf(speed, 62.0)
		alt = 0.1
		climb = 0.0
		_set_gear(_swim_gear, false)
		_hop(16.0)
	elif h > -0.9:
		swimming = false
		climb = 0.0
		alt = floor_height
	position = planet.at_altitude(position, alt)


# --- Autobahn -----------------------------------------------------------------

func _try_tracks() -> void:
	if gear == RUN or _track_block > 0.0 or dive_held:
		return
	if speed > 6.0:
		for r in roads.near:
			if not r.from_way:
				_try_ramp(r)
			if on_rail:
				return


func _try_ramp(r: Ramp) -> void:
	# Auffahren geht nur vorn, wo die Röhre noch offen ist.
	var i := 0
	while i * Ramp.STEP < Ramp.MOUTH:
		var d := r.dirs[i]
		var gap := d.distance_to(up) * Planet.RADIUS
		if gap > 80.0:
			i += maxi(1, int((gap - 60.0) / Ramp.STEP))
			continue
		var s := i * Ramp.STEP
		var t := r.along(s)
		s += (up - d).dot(t) * Planet.RADIUS
		var off := position - planet.from_dir(r.dir_at(s), r.alt_at(s))
		i += 1
		if s < 0.0 or s > (i - 0.4) * Ramp.STEP or t.dot(fwd) < 0.5 or absf(off.dot(t.cross(up))) > r.width_at(s) or off.dot(up) < -6.0 or off.dot(up) > (Ramp.TOP if s > Ramp.OPEN else 14.0):
			continue
		_start_track(r)
		_along = s
		_offset = off
		return


func _start_track(r: Ramp) -> void:
	if gear == FLIGHT:
		# Wer tief genug in den Trichter hineinfliegt, landet als Bike in der Röhre.
		_set_gear(BIKE, false)
		flight_pitch = 0.0
	on_rail = true
	airborne = false
	_ramp = r
	_track_time = 0.0
	_steered = true
	_yaw = 0.0
	slip = 0.0
	rail_changed.emit(true)


func _join(way: Highway, phi: float, dir: float, to_lane: int) -> void:
	_ramp = null
	_rail = way
	_phi = phi
	_rail_dir = dir
	_side_speed = 0.0
	lane = to_lane


func _rail_step(dt: float) -> void:
	_track_time += dt
	var most := rail_speed
	if _ramp:
		most = _ramp.speed
		exit_ahead = null
	else:
		var next := Roads.next_exit(_rail, _phi, _rail_dir)
		exit_ahead = next[0]
		exit_distance = next[1]
		_change_lane()
		# Am Ende der Strecke geht es für alle hinaus.
		if exit_distance < (speed * speed - 115000.0) / (2.0 * rail_brake) + 1500.0:
			lane = 1
		if lane == 1 and exit_ahead:
			most = minf(most, sqrt(exit_ahead.speed * exit_ahead.speed + 2.0 * rail_brake * maxf(exit_distance - 60.0, 0.0)))
	if braking:
		_brake = move_toward(_brake, clampf(-move_input.y, 0.0, 1.0), dt / ease_time)
		speed = maxf(0.0, speed - (_brake_force() + 25.0 * _brake) * dt)
	elif speed > most:
		speed = maxf(most, speed - rail_brake * 1.3 * dt)
	else:
		speed = minf(most, speed + rail_accel * dt)
	var go := speed * dt
	if _ramp:
		_along += go
		if _along >= _ramp.length:
			var over := _along - _ramp.length
			if not _ramp.to_way:
				_leave_ramp()
				_travel(fwd * go)
				return
			# Von der Rampe geht es gleich weiter auf die innere Spur.
			_join(_ramp.to_way, _ramp.to_way.walk(_ramp.to_phi, over * _ramp.to_dir), _ramp.to_dir, 0)
			_side = Highway.OUTER
			road_changed.emit("")
	elif exit_ahead and go >= exit_distance:
		_ramp = exit_ahead
		_along = go - exit_distance
		road_changed.emit(_ramp.title)
	else:
		_phi = wrapf(_phi + _rail_dir * go / _rail.meters_per_phi(_phi), -PI, PI)
		# Spurwechsel: weich hinüberziehen, ohne zu überschwingen
		var goal := Highway.INNER if lane == 0 else Highway.OUTER
		_side_speed += (16.0 * (goal - _side) - 8.0 * _side_speed) * dt
		_side += _side_speed * dt
	var before := alt
	var ahead: Vector3
	if _ramp:
		position = planet.from_dir(_ramp.dir_at(_along), _ramp.alt_at(_along))
		ahead = _ramp.along(_along)
	else:
		position = planet.from_dir(_rail.beside(_phi, _rail_dir, _side), _rail.alt_at(_phi))
		ahead = _rail.heading(_phi, _rail_dir)
	position += _offset * exp(-_track_time * 2.3)
	up = planet.up_at(position)
	alt = planet.altitude(position) + 0.12
	position = planet.at_altitude(position, alt)
	climb = lerpf(climb, (alt - before) / dt, 1.0 - exp(-10.0 * dt))
	_turn_to(ahead, 8.0 if _track_time < 0.8 else 30.0, dt)
	floor_height = planet.floor_alt(position)
	on_water = false
	if gear == BOARD and speed > 300.0:
		_set_gear(BIKE, false)
	if _jump_buffer > 0.0:
		_jump_buffer = 0.0
		tunnel_denied.emit()


func _change_lane() -> void:
	if absf(move_input.x) < 0.3:
		_steered = false
	elif absf(move_input.x) > 0.6 and not _steered:
		_steered = true
		lane = 1 if move_input.x > 0.0 else 0


func _turn_to(dir: Vector3, rate: float, dt: float) -> void:
	var flat := (dir - up * dir.dot(up)).normalized()
	fwd = fwd.lerp(flat, 1.0 - exp(-rate * dt)).normalized()
	fwd = (fwd - up * fwd.dot(up)).normalized()
	aim = (aim - up * aim.dot(up)).normalized()


## Ende einer Abfahrt: am Boden einfach weiterfahren
func _leave_ramp() -> void:
	_leave_track()
	airborne = false
	if gear == BOARD:
		speed = minf(speed, GEARS[BOARD].top)


func _leave_track() -> void:
	_track_block = 2.5
	airborne = true
	air_time = 0.0
	on_rail = false
	_ramp = null
	exit_ahead = null
	rail_changed.emit(false)


# --- Hindernisse ------------------------------------------------------------

func _find_obstacles() -> PackedVector4Array:
	var out := PackedVector4Array()
	if height_above() < 30.0 or down():
		out = planet.obstacles_near(position, maxf(60.0, velocity().length() * 0.12 + 20.0))
	if courses:
		courses.solids_near(planet, position, maxf(60.0, velocity().length() * 0.12 + 20.0), out)
	if roads:
		for way in highways:
			way.pillars_near(up, out)
	return out


## Bäume, Mauern und Pfeiler ragen hoch auf, über Felsen kann man springen.
static func _top(w: float) -> float:
	if w >= 100.0:
		return floorf(w / 100.0)
	return 8.0 if w < 1.05 or w > 3.0 else w * 1.25


## Halbmesser. Pfeiler tragen in w zusätzlich ihre Höhe, siehe Highway.post.
static func _wide(w: float) -> float:
	return fmod(w, 100.0) + 0.35


## Prüft den Weg der nächsten Schritte gegen Stämme, Felsen, Häuser und Pfeiler.
func _hit_obstacle(way: float) -> bool:
	if speed < crash_speed:
		return false
	var r := fwd.cross(up)
	for t in obstacles:
		var d := Vector3(t.x, t.y, t.z) - position
		var ahead := d.dot(fwd)
		var side := d.dot(r)
		var wide := _wide(t.w)
		if ahead < -wide or absf(side) >= wide or ahead - sqrt(wide * wide - side * side) > way:
			continue
		# Vom Fuß des Hindernisses aus gemessen
		var h := -d.dot(up)
		if h > _top(t.w) or h < -4.0:
			continue
		# Nur was wirklich in das Hindernis hineinzeigt, zählt als Aufprall.
		if absf(side) > wide * 0.86 or speed * sqrt(1.0 - side * side / (wide * wide)) < crash_speed:
			continue
		crash((-d + up * d.dot(up)).normalized())
		return true
	return false


## Hält die Figur aus Hindernissen heraus. Was für einen Sturz zu langsam ist, prallt ab.
func _push_out() -> void:
	for t in obstacles:
		var d := position - Vector3(t.x, t.y, t.z)
		var high := d.dot(up)
		d -= up * high
		var gap := _wide(t.w) - d.length()
		if gap <= 0.0 or high > _top(t.w) or high < -4.0 or d.length() < 0.01:
			continue
		var n := d.normalized()
		position += n * gap
		_bump(n)


func _bump(n: Vector3) -> void:
	var into := -(fwd * speed + _push).dot(n)
	if into <= 0.0:
		return
	# Seitlich geht es am Hindernis entlang weiter, frontal bleibt vom Tempo nichts übrig.
	var along := fwd - n * fwd.dot(n)
	speed *= clampf(along.length(), 0.0, 1.0)
	if along.length() > 0.5:
		fwd = along.normalized()
	_push -= n * minf(_push.dot(n), 0.0)
	if into > 2.5:
		_push += n * (1.5 + into * 0.45)
		_gas = 0.0
		bumped.emit(into)


## Im Schritttempo gleitet die Figur sanft an Hindernissen vorbei.
func _swerve(s: float) -> Vector3:
	if s < 1.0 or s > 13.0 or obstacles.is_empty():
		return Vector3.ZERO
	var r := fwd.cross(up)
	var push := 0.0
	for t in obstacles:
		var d := Vector3(t.x, t.y, t.z) - position
		var ahead := d.dot(fwd)
		if ahead < -1.0 or ahead > 4.0 or d.dot(up) < -_top(t.w):
			continue
		var side := d.dot(r)
		var gap := _wide(t.w) + 0.55 - absf(side)
		if gap > 0.0:
			push += (-1.0 if side > 0.0 else 1.0) * gap / maxf(ahead / s, 0.06)
	return r * clampf(push, -28.0, 28.0) * clampf(s / 10.0, 0.2, 1.0)


## Glasröhre von außen: frontal gibt es einen Sturz, flach gleitet man daran entlang.
func _hit_tunnel() -> bool:
	var here := planet.altitude(position) if gear == FLIGHT or airborne else alt
	var hit := _tunnel_at(here)
	if hit.w <= 0.0:
		return false
	var n := Vector3(hit.x, hit.y, hit.z)
	var into := -velocity().dot(n)
	if into > maxf(crash_speed, speed * 0.3):
		position += n * hit.w
		crash(n)
		return true
	position += n * hit.w
	alt = planet.altitude(position)
	if into > 2.5:
		_push += n * (1.5 + into * 0.4)
		bumped.emit(into)
	if into > 0.0:
		var v := velocity() + n * into
		climb = v.dot(up)
		var flat := v - up * climb
		if flat.length() > 1.0:
			fwd = flat.normalized()
			speed = minf(speed, flat.length())
	return false


## Steckt der Punkt in einer Röhre? xyz = Richtung nach außen, w = Tiefe
func _tunnel_at(height: float) -> Vector4:
	for way in highways:
		var hit := way.solid_at(up, height)
		if hit.w > 0.0:
			return hit
	if roads:
		for r in roads.near:
			var hit := r.solid_at(up, height)
			if hit.w > 0.0:
				return hit
	return Vector4.ZERO


# --- Sturz ------------------------------------------------------------------

## n zeigt vom Hindernis weg. Die Figur fliegt los, das Fahrzeug macht sich selbständig.
func crash(n: Vector3) -> void:
	if down() or swimming:
		return
	var v := velocity()
	var into := maxf(0.0, -v.dot(n))
	var out := (v + n * into * 1.3) * 0.6
	out += up * (6.0 + minf(v.length() * 0.1, 18.0))
	tumble = out.limit_length(85.0)
	_push = Vector3.ZERO
	_gas = 0.0
	crash_state = TUMBLE
	crash_time = 0.0
	gear = RUN
	airborne = false
	flight_pitch = 0.0
	slip = 0.0
	_yaw = 0.0
	_was_below = false
	shift_ready = -1.0
	on_water = false
	skill.crash()
	crashed.emit(maxf(into, 1.0))


func _crash_step(dt: float) -> void:
	crash_time += dt
	if crash_state == TUMBLE:
		_tumble_step(dt)
	elif crash_state == LYING and crash_time > LIE_TIME:
		crash_state = RISING
		crash_time = 0.0
	elif crash_state == RISING and crash_time > RISE_TIME:
		crash_state = NONE
		recovered.emit()


func _tumble_step(dt: float) -> void:
	tumble -= up * 24.0 * dt
	_travel(tumble * dt)
	alt = planet.altitude(position)
	var h := planet.ground(position)
	floor_height = maxf(h, 0.0)
	if h < 0.0 and alt < 0.3:
		# Ins Wasser gefallen: Das dämpft, weiter geht es schwimmend.
		speed = tumble.length()
		climb = clampf(tumble.dot(up), -20.0, 0.0)
		crash_state = NONE
		on_water = true
		_fall_in()
		recovered.emit()
		return
	var touching := alt < floor_height + 0.05
	if touching:
		alt = floor_height
		_bounce(planet.normal(position, 1.5), 0.42)
		tumble *= exp(-1.5 * dt) if tumble.length() > 8.0 else exp(-4.0 * dt)
	for t in obstacles:
		var d := position - Vector3(t.x, t.y, t.z)
		var high := d.dot(up)
		d -= up * high
		if d.length() < _wide(t.w) and high < _top(t.w) and high > -4.0 and d.length() > 0.01:
			position += d.normalized() * (_wide(t.w) - d.length())
			_bounce(d.normalized(), 0.4)
	var hit := _tunnel_at(alt)
	if hit.w > 0.0:
		position += Vector3(hit.x, hit.y, hit.z) * hit.w
		alt = maxf(planet.altitude(position), floor_height)
		_bounce(Vector3(hit.x, hit.y, hit.z), 0.45)
	position = planet.at_altitude(position, alt)
	climb = tumble.dot(up)
	speed = (tumble - up * climb).length()
	if (touching and tumble.length() < 3.0 and crash_time > 0.7) or crash_time > 6.0 and touching:
		crash_state = LYING
		crash_time = 0.0
		tumble = Vector3.ZERO
		speed = 0.0
		climb = 0.0


func _bounce(n: Vector3, back: float) -> void:
	var into := -tumble.dot(n)
	if into <= 0.0:
		return
	tumble += n * into * (1.0 + (back if into > 4.0 else 0.0))
	if into > 4.0:
		bounced.emit(into)
