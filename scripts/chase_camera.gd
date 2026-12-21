class_name ChaseCamera
extends Camera3D
## Verfolgerkamera: richtet sich von selbst hinter der Figur aus.

const PITCH := -0.16

var mouse_sensitivity := 0.0025
var calm := false               ## Ruhige Kamera: weniger Sichtfeld-Zoom, kein Wackeln
var ahead := Vector3.FORWARD    ## Blickrichtung, waagrecht
var pitch := PITCH
var _look_idle := 10.0
var _lag := 0.0
var _last_alt := 0.0
var _fast := 0.0
var _far := 0.0
var _track := 0.0
var _bump := 0.0
var _kick := 0.0
var _slope := 0.0
var _ride := Basis.IDENTITY
var _lean := 0.0


func look(rel: Vector2, r: Runner) -> void:
	ahead = ahead.rotated(r.up, -rel.x).normalized()
	if r.gear == Runner.FLIGHT:
		r.flight_pitch = clampf(r.flight_pitch - rel.y, -Runner.MAX_PITCH, Runner.MAX_PITCH)
	else:
		pitch = clampf(pitch - rel.y, -1.1, 0.45)
	_look_idle = 0.0


func bump(amount: float) -> void:
	_bump = minf(_bump + amount, 0.9)


## Kurzer Sichtfeld-Stoß beim Schalten und beim Schallknall
func kick(amount: float) -> void:
	_kick = minf(_kick + amount, 1.0)


func snap(r: Runner) -> void:
	ahead = r.fwd
	pitch = PITCH
	_lag = 0.0
	_last_alt = r.alt


func follow(r: Runner, planet: Planet, delta: float) -> void:
	_look_idle += delta
	var s := r.speed
	var up := r.up
	ahead = (ahead - up * ahead.dot(up)).normalized()
	if (_look_idle > 0.7 and s > 4.0) or r.on_track():
		var k := smoothstep(0.7, 1.6, _look_idle)
		var a := ahead.signed_angle_to(r.fwd, up)
		ahead = ahead.rotated(up, a * (1.0 - exp(-2.4 * k * delta))).normalized()
		pitch = lerpf(pitch, PITCH, 1.0 - exp(-1.2 * k * delta))
	r.aim = ahead

	_fast = lerpf(_fast, pow(clampf((s - 15.0) / 1100.0, 0.0, 1.0), 0.45), 1.0 - exp(-2.5 * delta))
	_slope = lerpf(_slope, clampf(atan2(r.climb, maxf(s, 10.0)), -1.2, 1.2), 1.0 - exp(-3.0 * delta))
	# Höhe weich nachziehen, damit Bodenwellen nicht als Zittern ankommen.
	var reach := lerpf(2.0, 3.5, _fast)
	_lag = clampf(_lag + _last_alt - r.alt, -reach, reach)
	_last_alt = r.alt
	_lag = lerpf(_lag, 0.0, 1.0 - exp(-11.0 * delta))
	_bump = lerpf(_bump, 0.0, 1.0 - exp(-7.0 * delta))
	_kick = lerpf(_kick, 0.0, 1.0 - exp(-3.0 * delta))

	var p := clampf(pitch + _slope * (0.95 if r.gear == Runner.FLIGHT else 0.6), -1.2, 0.9)
	var frame := Basis.looking_at(ahead, up)
	var b := frame * Basis(Vector3.RIGHT, p)
	var focus := r.position + up * (_lag + 1.7)
	# Je schneller, desto weiter weg, damit man den Überblick behält.
	_far = lerpf(_far, clampf(s / 1000.0, 0.0, 1.3), 1.0 - exp(-1.6 * delta))
	var dist := 5.2 + 3.4 * _fast + 6.0 * _far + _kick * 1.6
	var eye := focus + b * Vector3(0, 0.5 + dist * 0.05, dist)
	# Auf Loopings und in Pipelines kippt die Kamera mit.
	_track = move_toward(_track, 1.0 if r.on_stunt else 0.0, delta * 3.0)
	if r.on_stunt:
		_ride = r.ride_frame
	if _track > 0.0:
		var tilt := Basis(b.get_rotation_quaternion().slerp((_ride * Basis(Vector3.RIGHT, PITCH)).get_rotation_quaternion(), smoothstep(0.0, 1.0, _track)))
		b = tilt
		eye = focus.lerp(r.position + _ride.y * 1.9, _track) + b * Vector3(0, 0.5, dist)
	if r.on_pipe or _lean != 0.0:
		var side := -r.surface_up.dot(b.x) if r.on_pipe else 0.0
		_lean = lerpf(_lean, side * 0.55, 1.0 - exp(-5.0 * delta))
		b = b * Basis(Vector3.BACK, _lean)
		if absf(_lean) < 0.001 and not r.on_pipe:
			_lean = 0.0
	var low := planet.floor_alt(eye) + 0.9
	if planet.altitude(eye) < low:
		eye = planet.at_altitude(eye, low)
	position = eye
	basis = b
	if not calm:
		position -= up * _bump
		var t := Time.get_ticks_msec() * 0.001
		var shake := _fast * _fast * 0.005 + _kick * 0.008
		rotate_object_local(Vector3.RIGHT, sin(t * 31.0) * shake)
		rotate_object_local(Vector3.BACK, sin(t * 23.0) * shake + clampf(r.turn * 0.12, -0.12, 0.12))
	fov = lerpf(68.0, 82.0 if calm else 97.0, _fast) + (0.0 if calm else _kick * 9.0)
