class_name Runner
extends Node3D
## Bewegung in vier Gängen. Alle Werte zum Feintunen stehen hier oben.
## Einheiten: Meter und Sekunden. Mach 1 = 343 m/s.

signal landed(air: float)
signal jumped
signal launched
signal stepped
signal gear_changed(from: int, to: int, perfect: bool)
signal shift_denied(needed: float)
signal boomed
signal splashed(speed: float)
signal rail_changed(on: bool)
signal pipe_changed(on: bool)
signal stunt_changed(on: bool, title: String)
signal ceiling_reached

const MACH := 343.0
const RUN := 0
const BOARD := 1
const BIKE := 2
const FLIGHT := 3

## Pro Gang: ab = Mindesttempo zum Hochschalten, top = Höchsttempo,
## schub = Beschleunigung, lenken = Drehrate in rad/s
const GEARS: Array[Dictionary] = [
	{name = "Laufen", ab = 0.0, top = 4.2, schub = 14.0, lenken = 5.0},
	{name = "Board", ab = 0.0, top = 125.0, schub = 34.0, lenken = 1.9},
	{name = "Bike", ab = 111.0, top = 343.0, schub = 48.0, lenken = 1.25},
	{name = "Flug", ab = 319.0, top = 1029.0, schub = 85.0, lenken = 0.75},
]

@export var shift_pause := 0.5       ## Sekunden zwischen zwei Schaltvorgängen
@export var perfect_window := 0.9    ## Sekunden für perfektes Schalten
@export var gravity := 26.0
@export var jump_speed := 9.0
@export var brake_rate := 3.2        ## Bremsen: Anteil des Tempos pro Sekunde ...
@export var brake_min := 95.0        ## ... aber mindestens so viele m/s²
@export var sink_speed := 28.0       ## Darunter trägt das Wasser nicht mehr
@export var rail_speed := 1372.0     ## Highway: Mach 4
@export var rail_accel := 190.0
@export var ceiling := 6000.0        ## Rand der Atmosphäre

const SPEED_LIMIT := 1372.0          ## Schneller geht es nirgends
const MAX_STEP := 1.0 / 120.0
const MAX_PITCH := 1.25

var planet: Planet
var highways: Array[Highway] = []
var places: Places

var move_input := Vector2.ZERO       ## x = rechts, y = vor
var jump_held := false
var dive_held := false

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
var on_pipe := false
var on_stunt := false
var ride_frame := Basis.IDENTITY    ## Lage auf Loopings und Co.
var braking := false
var air_time := 0.0
var turn := 0.0
var surface_up := Vector3.UP         ## oben aus Sicht des Fahrzeugs, in Pipelines gekippt
var floor_height := 0.0
var shift_ready := -1.0              ## Sekunden, seit das Tempo den nächsten Gang erlaubt
var shift_cooldown := 0.0
var obstacles := PackedVector4Array()
var model: RunnerModel

var _jump_buffer := 0.0
var _boom_armed := true
var _was_below := true
var _rail: Highway
var _phi := 0.0
var _rail_dir := 1.0
var _offset := Vector3.ZERO
var _track_time := 0.0
var _track_block := 0.0
var _track_steer := 0.0
var _pipe: Pipeline
var _stunt: Stunt
var _lateral := 0.0
var _lateral_speed := 0.0
var _along := 0.0
var _angle := 0.0
var _angle_speed := 0.0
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
	return on_rail or on_pipe or on_stunt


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
	swimming = false
	on_rail = false
	on_pipe = false
	on_stunt = false
	_set_gear(RUN, false)


# --- Schalten ---------------------------------------------------------------

func shift_up() -> void:
	if swimming or gear >= FLIGHT or shift_cooldown > 0.0:
		return
	var next := GEARS[gear + 1]
	if speed < next.ab:
		shift_denied.emit(next.ab)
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
	if not on_pipe and not on_stunt:
		surface_up = surface_up.lerp(_ground_up(), 1.0 - exp(-7.0 * delta)).normalized()
	model.animate(self, delta)


## Der Extraschub zählt nur, wenn man die Schwelle gerade erst durch Beschleunigen erreicht hat.
func _update_shift_window(delta: float) -> void:
	if gear >= FLIGHT or gear == RUN:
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
	if airborne or gear >= BIKE or swimming or speed > 90.0:
		return up
	return planet.normal(position)


func _step(dt: float) -> void:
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
	if on_pipe:
		_pipe_step(dt)
		return
	if on_stunt:
		_stunt_step(dt)
		return
	_steer(dt)
	var flat := speed * cos(flight_pitch) if gear == FLIGHT else speed
	_travel(fwd * flat * dt + _swerve(flat) * dt)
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
		speed = maxf(0.0, speed - maxf(brake_min if gear != RUN else 14.0, speed * brake_rate) * dt)
		if climb > 0.0 and gear == FLIGHT:
			climb *= exp(-brake_rate * dt)
		return
	if move_input.length() < 0.15:
		if not airborne:
			speed = maxf(0.0, speed - ((5.0 if gear != RUN else 16.0) + speed * 0.06) * dt)
	elif speed < g.top:
		var push: float = g.schub * maxf(0.35, 1.0 - pow(speed / g.top, 3.0))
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
	var rate: float = GEARS[gear].lenken
	if gear == BIKE:
		rate = lerpf(1.7, 0.55, clampf(speed / 600.0, 0.0, 1.0))
	rate = lerpf(7.0, rate, clampf(speed / 46.0, 0.0, 1.0))
	var diff := fwd.signed_angle_to(want, up)
	fwd = fwd.rotated(up, clampf(diff * 5.0, -rate, rate) * dt).normalized()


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

## Wie straff das Fahrzeug der Bahn folgt. Langsam eng am Boden, schnell wie auf Schienen.
func _tightness() -> float:
	return lerpf(12.0, 1.7, pow(clampf(speed / 750.0, 0.0, 1.0), 0.28))


func _clearance() -> float:
	return lerpf(0.0, 20.0, smoothstep(40.0, 700.0, speed))


## Ruhige Zielhöhe: weicher Höchstwert des Geländes in einem Fenster voraus.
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
	var w := _tightness()
	var goal := _ride_height(w)
	# Kritisch gedämpfte Feder: folgt ohne nachzuschwingen.
	climb += (w * w * (goal - alt) - 2.0 * w * climb) * dt
	alt += climb * dt
	_stay_above(dt)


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
	var w := _tightness()
	# Der Magnet fängt genau so früh ab, dass man ohne Aufprall ausschwingt.
	if climb < 0.0 and alt - _ride_height(w) <= -climb / w:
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


# --- Highway und Pipelines ----------------------------------------------------

func _try_tracks() -> void:
	if gear == RUN or gear == FLIGHT or _track_block > 0.0 or dive_held:
		return
	for way in highways:
		if absf(way.side_distance(up)) < 24.0:
			_try_rail(way)
			if on_rail:
				return
	if speed < 15.0:
		return
	for s in places.near_stunts:
		_try_stunt(s)
		if on_stunt:
			return
	for q in places.near_pipes:
		_try_pipe(q)
		if on_pipe:
			return


func _try_rail(way: Highway) -> void:
	var phi := way.phi_of(up)
	var p := way.point(phi)
	var off := position - p
	var high := off.dot(up)
	if (off - up * high).length() > 22.0 or high > 40.0 or high < -50.0:
		return
	var tangent := (way.point(phi + 0.0004) - way.point(phi - 0.0004)).normalized()
	var match := tangent.dot(fwd)
	if absf(match) < 0.7:
		return
	on_rail = true
	airborne = false
	_rail = way
	_phi = phi
	_rail_dir = signf(match)
	_offset = off
	_track_time = 0.0
	_track_steer = 0.0
	rail_changed.emit(true)


func _rail_step(dt: float) -> void:
	_track_time += dt
	speed = minf(rail_speed, speed + rail_accel * dt)
	_phi = wrapf(_phi + _rail_dir * speed * dt / _rail.meters_per_phi(_phi), -PI, PI)
	var before := alt
	position = _rail.point(_phi) + _offset * exp(-_track_time * 3.5)
	up = planet.up_at(position)
	alt = planet.altitude(position) + 0.8
	position = planet.at_altitude(position, alt)
	climb = lerpf(climb, (alt - before) / dt, 1.0 - exp(-10.0 * dt))
	_turn_to(_rail.point(_phi + _rail_dir * 0.0015) - _rail.point(_phi - _rail_dir * 0.0015), 8.0, dt)
	floor_height = planet.floor_alt(position)
	on_water = false
	if gear == BOARD and speed > 300.0:
		_set_gear(BIKE, false)
	_track_steer = _track_steer + dt if absf(move_input.x) > 0.6 else 0.0
	if _jump_buffer > 0.0:
		_leave_track()
		_hop(45.0)
	elif move_input.y < -0.3 or _track_steer > 0.35:
		_leave_track()


func _turn_to(dir: Vector3, rate: float, dt: float) -> void:
	var flat := (dir - up * dir.dot(up)).normalized()
	fwd = fwd.lerp(flat, 1.0 - exp(-rate * dt)).normalized()
	fwd = (fwd - up * fwd.dot(up)).normalized()
	aim = (aim - up * aim.dot(up)).normalized()


func _leave_track() -> void:
	_track_block = 2.5
	airborne = true
	air_time = 0.0
	if on_rail:
		on_rail = false
		rail_changed.emit(false)
	if on_pipe:
		on_pipe = false
		pipe_changed.emit(false)
	if on_stunt:
		on_stunt = false
		stunt_changed.emit(false, "")


## Loopings und Co.: Der Magnet hält in jeder Lage, seitlich hat man etwas Spielraum.
func _try_stunt(s: Stunt) -> void:
	var c := s.center
	var here := position - Vector3(c[0] - planet.ox, c[1] - planet.oy, c[2] - planet.oz)
	# Einstieg nur auf dem flachen Anlauf
	for i in range(0, 44, 2):
		var off := here - s.points[i]
		if off.length_squared() > 900.0:
			continue
		var t := s.along(i * Stunt.STEP)
		var u := s.ups[i]
		var r := t.cross(u)
		# Erst ab dem Anfang einrasten, sonst gäbe es einen Ruck nach vorn.
		if off.dot(t) < 0.0 or t.dot(fwd) < 0.75 or absf(off.dot(r)) > Stunt.HALF_WIDTH + 4.0 or absf(off.dot(u)) > 14.0:
			continue
		on_stunt = true
		airborne = false
		_stunt = s
		_along = maxf(i * Stunt.STEP + off.dot(t), 0.0)
		_lateral = clampf(off.dot(r), -Stunt.HALF_WIDTH + 2.0, Stunt.HALF_WIDTH - 2.0)
		_lateral_speed = 0.0
		_track_time = 0.0
		_offset = here - _stunt_point()
		stunt_changed.emit(true, s.title)
		return


func _stunt_point() -> Vector3:
	var t := _stunt.along(_along)
	var u := _stunt.up_at(_along)
	return _stunt.point(_along) + t.cross(u).normalized() * _lateral + u * (0.15 + _hover_gap() * 0.6)


func _stunt_step(dt: float) -> void:
	_track_time += dt
	_along += speed * dt
	_lateral_speed = lerpf(_lateral_speed, (0.0 if braking else move_input.x) * 17.0, 1.0 - exp(-7.0 * dt))
	_lateral += _lateral_speed * dt
	var most := Stunt.HALF_WIDTH - 2.0
	if absf(_lateral) > most:
		_lateral = signf(_lateral) * most
		_lateral_speed = 0.0
	var c := _stunt.center
	var before := alt
	position = Vector3(c[0] - planet.ox, c[1] - planet.oy, c[2] - planet.oz) + _stunt_point() + _offset * exp(-_track_time * 6.0)
	up = planet.up_at(position)
	alt = planet.altitude(position)
	climb = lerpf(climb, (alt - before) / dt, 1.0 - exp(-20.0 * dt))
	var t := _stunt.along(_along)
	surface_up = _stunt.up_at(_along)
	ride_frame = Basis.looking_at(t, surface_up)
	# Kopfüber zeigt die Fahrt rückwärts über den Boden, die Laufrichtung bleibt dabei stehen.
	if surface_up.dot(up) > 0.35:
		_turn_to(t, 14.0, dt)
	else:
		fwd = (fwd - up * fwd.dot(up)).normalized()
		aim = (aim - up * aim.dot(up)).normalized()
	floor_height = planet.floor_alt(position)
	on_water = false
	if _along >= _stunt.length - 3.0:
		var steep := t.dot(up)
		_turn_to(t, 1000.0, dt)
		var open := _stunt.launch
		_leave_track()
		climb = speed * steep
		if open:
			launched.emit()
		else:
			airborne = false
	elif _jump_buffer > 0.0:
		var push := surface_up
		_leave_track()
		climb = speed * t.dot(up) + push.dot(up) * 26.0
		_jump_buffer = 0.0
		jumped.emit()


func _try_pipe(q: Pipeline) -> void:
	var u := q.nearest(up)
	if u < 0.0 or u > q.length - Pipeline.RAMP - 200.0:
		return
	var f := q.along(u)
	if f.dot(fwd) < 0.6:
		return
	var d := q.dir_at(u)
	var rad := q.radius_at(u)
	var x := (position - planet.from_dir(d, q.alt_at(u))).dot(f.cross(d).normalized())
	var y := alt - q.alt_at(u)
	if absf(x) > rad * 0.95 or y < -20.0 or y > rad * 1.5:
		return
	on_pipe = true
	airborne = false
	_pipe = q
	_along = u
	_angle = asin(clampf(x / rad, -0.95, 0.95))
	_angle_speed = 0.0
	_track_time = 0.0
	_offset = position - _pipe_point()
	pipe_changed.emit(true)


func _pipe_point() -> Vector3:
	var d := _pipe.dir_at(_along)
	var f := _pipe.along(_along)
	var r := f.cross(d).normalized()
	var rad := _pipe.radius_at(_along)
	return planet.from_dir(d, _pipe.alt_at(_along) + rad) + (r * sin(_angle) - d * cos(_angle)) * (rad - _hover_gap())


func _hover_gap() -> float:
	return lerpf(0.0, 1.0, clampf(speed / 200.0, 0.0, 1.0))


## In der Röhre: vorwärts wie auf Schienen, seitlich frei die Wände hinauf.
func _pipe_step(dt: float) -> void:
	_track_time += dt
	_along += speed * dt
	var rad := _pipe.radius_at(_along)
	# Fliehkraft drückt nach außen, der Magnet zieht zur Sohle zurück.
	var pull := 40.0 + speed * 0.28
	var out := speed * speed * _pipe.bend_at(_along)
	var push := move_input.x * (45.0 + speed * 0.22) if not braking else 0.0
	_angle_speed += ((out + push) * cos(_angle) - pull * sin(_angle)) / rad * dt
	_angle_speed *= exp(-2.2 * dt)
	_angle += _angle_speed * dt
	if absf(_angle) > 1.6:
		_angle = signf(_angle) * 1.6
		_angle_speed = 0.0
	var before := alt
	position = _pipe_point() + _offset * exp(-_track_time * 5.0)
	up = planet.up_at(position)
	alt = planet.altitude(position)
	climb = lerpf(climb, (alt - before) / dt, 1.0 - exp(-12.0 * dt))
	_turn_to(_pipe.along(_along), 9.0, dt)
	floor_height = planet.floor_alt(position)
	on_water = false
	var r := fwd.cross(up).normalized()
	var tilt := up * cos(_angle) - r * sin(_angle)
	surface_up = surface_up.lerp(tilt, 1.0 - exp(-12.0 * dt)).normalized()
	if _along >= _pipe.length - 2.0:
		_leave_track()
		climb = maxf(climb, speed * Pipeline.RAMP_SLOPE * 0.94)
		launched.emit()
	elif _jump_buffer > 0.0:
		_leave_track()
		_hop(26.0)
	elif speed < 8.0 and _track_time > 1.0:
		_leave_track()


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
