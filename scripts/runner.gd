class_name Runner
extends Node3D
## Bewegung in vier Gängen. Alle Werte zum Feintunen stehen hier oben.
## Einheiten: Meter und Sekunden. Mach 1 = 343 m/s.

signal landed(air: float)
signal jumped
signal stepped
signal gear_changed(from: int, to: int, perfect: bool)
signal shift_denied(needed: float)
signal flight_denied                      ## Fracht muss am Boden bleiben
signal boomed
signal splashed(speed: float)
signal rail_changed(on: bool)
signal road_changed(text: String)          ## Abfahrt oder Autobahnkreuz
signal ceiling_reached

const MACH := 343.0
const RUN := 0
const BOARD := 1
const BIKE := 2
const FLIGHT := 3

## Pro Gang: ab = Mindesttempo zum Hochschalten, top = Höchsttempo,
## schub = Beschleunigung, lenken = Drehrate in rad/s, drift = Drehrate beim Driften
const GEARS: Array[Dictionary] = [
	{name = "Laufen", ab = 0.0, top = 4.2, schub = 14.0, lenken = 5.0, drift = 5.0},
	{name = "Board", ab = 0.0, top = 125.0, schub = 34.0, lenken = 0.55, drift = 1.9},
	{name = "Bike", ab = 111.0, top = 343.0, schub = 48.0, lenken = 0.24, drift = 0.95},
	{name = "Flug", ab = 319.0, top = 1029.0, schub = 85.0, lenken = 0.6, drift = 0.6},
]

@export var shift_pause := 0.5       ## Sekunden zwischen zwei Schaltvorgängen
@export var perfect_window := 0.9    ## Sekunden für perfektes Schalten
@export var gravity := 26.0
@export var jump_speed := 9.0
@export var brake_rate := 3.2        ## Bremsen: Anteil des Tempos pro Sekunde ...
@export var brake_min := 95.0        ## ... aber mindestens so viele m/s²
@export var smooth_time := 0.13      ## Bodenwellen glätten: so viele Sekunden vor und zurück ...
@export var smooth_fast := 0.28      ## ... und so viele ab Mach 1
@export var sink_speed := 28.0       ## Darunter trägt das Wasser nicht mehr
@export var drift_drag := 0.10       ## Tempoverlust pro Sekunde beim Driften
@export var rail_speed := 1372.0     ## Autobahn: Mach 4
@export var rail_accel := 190.0
@export var rail_brake := 300.0      ## so bremst der Rechner vor einer Abfahrt
@export var ceiling := 6000.0        ## Rand der Atmosphäre

const SPEED_LIMIT := 1372.0          ## Schneller geht es nirgends
const MAX_STEP := 1.0 / 120.0
const MAX_PITCH := 1.25

var planet: Planet
var highways: Array[Highway] = []
var roads: Roads

var move_input := Vector2.ZERO       ## x = rechts, y = vor
var jump_held := false
var dive_held := false
var drift_held := false
var burden := 0.0                    ## Fracht: 0 = leicht, 1 = so träge wie möglich
var no_flight := false               ## Fracht darf nicht fliegen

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
var air_time := 0.0
var turn := 0.0
var surface_up := Vector3.UP         ## oben aus Sicht des Fahrzeugs
var floor_height := 0.0
var shift_ready := -1.0              ## Sekunden, seit das Tempo den nächsten Gang erlaubt
var shift_cooldown := 0.0
var obstacles := PackedVector4Array()
var model: RunnerModel

var _jump_buffer := 0.0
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
var _held := false                   ## fährt auf der Bahn über dem Boden
var _float := 0.0                    ## Abstand zu dieser Bahn, klingt aus
var _float_speed := 0.0
var _yaw := 0.0
var _flight_time := 0.0
var _swim_gear := BOARD


func _ready() -> void:
	model = RunnerModel.new()
	add_child(model)
	model.footstep.connect(func() -> void: stepped.emit())


func velocity() -> Vector3:
	return fwd * speed + up * climb


func height_above() -> float:
	return alt - floor_height


func on_track() -> bool:
	return on_rail


func on_ramp() -> bool:
	return on_rail and _ramp != null


func drifting() -> bool:
	return drift_held and (gear == BOARD or gear == BIKE) and speed > 14.0 and not (airborne or swimming or on_rail or braking)


func press_jump() -> void:
	_jump_buffer = 0.15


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
	_held = false
	swimming = false
	on_rail = false
	_ramp = null
	_yaw = 0.0
	slip = 0.0
	_set_gear(RUN, false)


# --- Schalten ---------------------------------------------------------------

func shift_up() -> void:
	if swimming or gear >= FLIGHT or shift_cooldown > 0.0:
		return
	var next := GEARS[gear + 1]
	if speed < next.ab:
		shift_denied.emit(next.ab)
		return
	if gear + 1 == FLIGHT and no_flight:
		flight_denied.emit()
		return
	if gear + 1 == FLIGHT and on_track():
		_leave_track()
	var perfect := shift_ready >= 0.0 and shift_ready < perfect_window
	_set_gear(gear + 1, perfect)
	if perfect:
		# Extraschub, aber nie über das Höchsttempo des neuen Gangs hinaus
		speed = maxf(speed, minf(speed * 1.08 + 8.0, GEARS[gear].top))
	if gear == FLIGHT:
		flight_pitch = 0.16
		_flight_time = 0.0
		airborne = false


func shift_down() -> void:
	if swimming or gear == RUN or shift_cooldown > 0.0:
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
	obstacles = planet.obstacles_near(position, 60.0) if speed < 300.0 and height_above() < 20.0 else PackedVector4Array()
	var old := fwd
	var old_speed := speed
	shift_cooldown = maxf(0.0, shift_cooldown - delta)
	if not swimming and not on_track():
		_try_tracks()
	var time := minf(delta, 0.1)
	var steps := ceili(time / MAX_STEP)
	for i in steps:
		_step(time / steps)
	# Letzte Sicherung: Kein Zusammenspiel von Schüben kommt über die Obergrenze.
	speed = clampf(speed, 0.0, SPEED_LIMIT)
	turn = lerpf(turn, old.signed_angle_to(fwd, up) / maxf(delta, 0.001), 1.0 - exp(-8.0 * delta))
	_update_shift_window(delta)
	if speed > MACH * 1.02 and old_speed <= speed and _boom_armed:
		_boom_armed = false
		boomed.emit()
	elif speed < MACH * 0.85:
		_boom_armed = true
	surface_up = surface_up.lerp(_ground_up(), 1.0 - exp(-7.0 * delta)).normalized()
	model.animate(self, delta)


## Der Extraschub zählt nur, wenn man die Schwelle gerade erst durch Beschleunigen erreicht hat.
func _update_shift_window(delta: float) -> void:
	if gear >= FLIGHT or gear == RUN or (gear == BIKE and no_flight):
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
	if on_rail or airborne or gear == FLIGHT or swimming:
		return up
	# Zu Fuß steht man auch am Hang fast aufrecht. Schnell zählt nur noch der grobe Hang.
	var much := 0.3 if gear == RUN else lerpf(0.9, 0.6, clampf(speed / MACH, 0.0, 1.0))
	return up.slerp(planet.normal(position, maxf(1.0, speed * 0.08)), much)


func _step(dt: float) -> void:
	if swimming or on_rail:
		_held = false
	_jump_buffer = maxf(0.0, _jump_buffer - dt)
	_track_block = maxf(0.0, _track_block - dt)
	braking = move_input.y < -0.3 and not swimming
	if swimming:
		_swim_step(dt)
		return
	if on_rail:
		_rail_step(dt)
		return
	_drive(dt)
	_steer(dt)
	var flat := speed * cos(flight_pitch) if gear == FLIGHT else speed
	_travel(fwd * flat * dt + _swerve(flat) * dt)
	var h := planet.ground(position)
	floor_height = maxf(h, 0.0)
	on_water = h < 0.0
	var riding := false
	if gear == FLIGHT:
		_fly_step(dt)
	elif airborne:
		_air_step(dt)
	elif gear == RUN:
		_run_step(dt)
	else:
		_ride_step(dt)
		riding = not airborne
	_held = riding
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
	if braking:
		speed = maxf(0.0, speed - maxf(brake_min if gear != RUN else 14.0, speed * brake_rate) * (1.0 - 0.35 * burden) * dt)
		if climb > 0.0 and gear == FLIGHT:
			climb *= exp(-brake_rate * dt)
		return
	if move_input.length() < 0.15:
		if not airborne:
			speed = maxf(0.0, speed - ((5.0 if gear != RUN else 16.0) + speed * 0.06) * dt)
	elif drifting():
		speed *= exp(-drift_drag * dt)
	elif speed < g.top:
		var push: float = g.schub * maxf(0.35, 1.0 - pow(speed / g.top, 3.0)) * (1.0 - 0.4 * burden)
		if not airborne and climb < 0.0:
			# Schweres schiebt bergab.
			push += -climb / maxf(speed, 10.0) * gravity * 4.0 * burden
		speed = minf(g.top, speed + push * dt)
	if speed > g.top:
		# Zu Fuß wird Überschuss schnell abgebaut, sonst rollt er sanft aus.
		speed = maxf(g.top, speed - (speed - g.top) * (3.0 if gear == RUN else 0.5) * dt)


func _steer(dt: float) -> void:
	if speed < 0.1 and move_input.length() < 0.15:
		return
	var offset := 0.0
	if not braking and move_input.length() > 0.15:
		offset = atan2(-move_input.x, maxf(move_input.y, 0.0) if speed > 12.0 else move_input.y)
		if speed > 12.0:
			offset = clampf(offset, -1.1, 1.1)
	var want := aim.rotated(up, offset)
	var drift := drifting()
	var rate: float = GEARS[gear].drift if drift else GEARS[gear].lenken
	if gear == BIKE:
		rate *= lerpf(1.35, 0.85, clampf(speed / MACH, 0.0, 1.0))
	rate *= 1.0 - 0.3 * burden
	# Nur im Schritttempo wendig genug zum Rangieren
	rate = lerpf(7.0, rate, smoothstep(0.0, 30.0 if gear != RUN else 200.0, speed))
	var diff := fwd.signed_angle_to(want, up)
	var goal := clampf(diff * (5.0 if speed < 12.0 or drift else 2.5), -rate, rate)
	# Die Lenkung baut sich weich auf und ab.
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


# --- Board und Bike: Der Magnet hält immer ---------------------------------------

## Wie straff Landungen und Übergänge ausschwingen. Langsam zügig, schnell weich.
func _tightness() -> float:
	return lerpf(12.0, 1.7, pow(clampf(speed / 750.0, 0.0, 1.0), 0.28))


## So hoch schwebt das Fahrzeug über dem Boden.
func _clearance() -> float:
	return lerpf(0.0, 3.0, smoothstep(60.0, 700.0, speed))


## Bahn direkt über dem Boden: x = Höhe, y = Steigrate. Das Gelände wird gleich weit nach vorn und
## hinten geglättet, dadurch steigt und sinkt das Fahrzeug zusammen mit dem Boden unter ihm.
func _track_height() -> Vector2:
	const N := 6
	var gap := maxf(speed * lerpf(smooth_time, smooth_fast, clampf(speed / MACH, 0.0, 1.0)), 1.5) / 2.5
	var hs := PackedFloat64Array()
	for i in range(-N - 1, N + 2):
		hs.append(planet.floor_alt(position + fwd * gap * i))
	var wide := Vector3.ZERO      # Höhe, Steigung, Gewicht
	var near := Vector3.ZERO
	for i in range(1, 2 * N + 2):
		var x := float(i - N - 1) / 2.5
		var v := Vector3(hs[i], (hs[i + 1] - hs[i - 1]) / (2.0 * gap), 1.0)
		wide += v * exp(-0.5 * x * x)
		near += v * exp(-2.5 * x * x)
	wide /= wide.z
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
	if speed > 30.0 and _edge_ahead():
		# Der Boden bricht weg: Die Kante wird zur Absprungrampe.
		airborne = true
		air_time = 0.0
		_air_step(dt)
		return
	var track := _track_height()
	if not _held:
		_held = true
		_float = alt - track.x
		_float_speed = climb - track.y
	# Was von Sprung oder Übergang übrig ist, klingt kritisch gedämpft aus.
	var w := _tightness()
	_float_speed -= (w * w * _float + 2.0 * w * _float_speed) * dt
	_float += _float_speed * dt
	alt = maxf(track.x + _float, floor_height)
	climb = track.y + _float_speed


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
	var g := gravity + speed * 0.12 + minf(height_above() * 0.05, 150.0)
	if dive_held:
		g += 90.0 + speed * 0.2
	climb = maxf(climb - g * dt, -clampf(60.0 + height_above() * 0.7, 140.0, 900.0))
	alt += climb * dt
	if gear == RUN:
		if alt <= floor_height:
			alt = floor_height
			_land()
		return
	# Der Magnet fängt genau so früh ab, dass man ohne Aufprall ausschwingt.
	var track := _track_height()
	var fall := track.y - climb
	if fall > 0.0 and alt - track.x <= fall / _tightness():
		_land()
	_stay_above(dt)


func _land() -> void:
	airborne = false
	if air_time > 0.3:
		landed.emit(air_time)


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
	if gear == RUN or gear == FLIGHT or _track_block > 0.0 or dive_held:
		return
	for way in highways:
		if absf(way.side_distance(up)) < Highway.HALF_WIDTH:
			_try_rail(way)
			if on_rail:
				return
	if speed > 6.0:
		for r in roads.near:
			_try_ramp(r)
			if on_rail:
				return


## Wer auf der Fahrbahn landet, wird mitgenommen.
func _try_rail(way: Highway) -> void:
	var phi := way.phi_of(up)
	var high := alt - way.alt_at(phi)
	if high > 9.0 or high < -2.5:
		return
	var match := way.heading(phi, 1.0).dot(fwd)
	if absf(match) < 0.6:
		return
	_start_track(null)
	_join(way, phi, signf(match), 0)
	_side = way.side_distance(up) * -_rail_dir
	_offset = position - planet.from_dir(way.beside(_phi, _rail_dir, _side), way.alt_at(_phi))


func _try_ramp(r: Ramp) -> void:
	# Auffahren geht im vorderen Teil, solange die Rampe noch nah am Boden ist.
	var i := 0
	while i * Ramp.STEP < r.length * 0.6:
		var d := r.dirs[i]
		var gap := d.distance_to(up) * Planet.RADIUS
		if gap > 60.0:
			i += maxi(1, int(gap / Ramp.STEP) - 1)
			continue
		var s := i * Ramp.STEP
		var t := r.along(s)
		s += (up - d).dot(t) * Planet.RADIUS
		var off := position - planet.from_dir(r.dir_at(s), r.alt_at(s))
		i += 1
		if s < 0.0 or t.dot(fwd) < 0.6 or absf(off.dot(t.cross(up))) > 11.0 or absf(off.dot(up)) > 9.0:
			continue
		_start_track(r)
		_along = s
		_offset = off
		return


func _start_track(r: Ramp) -> void:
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
		if lane == 1 and exit_ahead:
			most = minf(most, sqrt(exit_ahead.speed * exit_ahead.speed + 2.0 * rail_brake * maxf(exit_distance - 60.0, 0.0)))
	if braking:
		speed = maxf(0.0, speed - maxf(brake_min, speed * 0.8) * dt)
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
	elif lane == 1 and exit_ahead and go >= exit_distance and absf(_side - Highway.OUTER) < 3.0:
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
	position += _offset * exp(-_track_time * 3.5)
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
		# Mit einem Satz über die rechte Leitplanke
		fwd = fwd.rotated(up, -0.14)
		_leave_track()
		_hop(32.0)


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

## Statt gegen Bäume zu prallen, gleitet die Figur sanft daran vorbei.
func _swerve(s: float) -> Vector3:
	if s < 1.0 or obstacles.is_empty():
		return Vector3.ZERO
	var r := fwd.cross(up)
	var push := 0.0
	for t in obstacles:
		var d := Vector3(t.x, t.y, t.z) - position
		var ahead := d.dot(fwd)
		if ahead < -1.0 or ahead > maxf(4.0, s * 0.35) or d.dot(up) < -9.0:
			continue
		var side := d.dot(r)
		var gap := t.w + 0.9 - absf(side)
		if gap > 0.0:
			push += (-1.0 if side > 0.0 else 1.0) * gap / maxf(ahead / s, 0.06)
	return r * clampf(push, -28.0, 28.0) * clampf(s / 10.0, 0.2, 1.0)
