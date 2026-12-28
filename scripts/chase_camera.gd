class_name ChaseCamera
extends Camera3D
## Verfolgerkamera: richtet sich von selbst hinter der Figur aus.

const PITCH := -0.10

var mouse_sensitivity := 0.0025
var calm := false               ## Ruhige Kamera: weniger Sichtfeld-Zoom, kein Wackeln
var base_fov := 68.0            ## Sichtfeld im Stand
var ahead := Vector3.FORWARD    ## Blickrichtung, waagrecht
var pitch := PITCH
var _look_idle := 10.0
var _lag := 0.0
var _last_alt := 0.0
var _fast := 0.0
var _far := 0.0
var _bump := 0.0
var _kick := 0.0
var _slope := 0.0
var _hill := 0.0                ## Steigung in Blickrichtung
var _roll := 0.0
var _lift := 0.0


var looked := 0.0      ## so viel wurde schon umgesehen (rad)


func look(rel: Vector2, r: Runner) -> void:
	ahead = ahead.rotated(r.up, -rel.x).normalized()
	if r.gear == Runner.FLIGHT:
		r.flight_pitch = clampf(r.flight_pitch - rel.y, -Runner.MAX_PITCH, Runner.MAX_PITCH)
	else:
		pitch = clampf(pitch - rel.y, -1.1, 0.45)
	_look_idle = 0.0
	looked += rel.length()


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
	_hill = 0.0
	_lift = 0.0


func follow(r: Runner, planet: Planet, delta: float) -> void:
	_look_idle += delta
	var s := r.speed
	var up := r.up
	ahead = (ahead - up * ahead.dot(up)).normalized()
	if (_look_idle > 0.7 and s > 4.0 and not r.down()) or r.on_track():
		var k := smoothstep(0.7, 1.6, _look_idle)
		var a := ahead.signed_angle_to(r.fwd, up)
		ahead = ahead.rotated(up, a * (1.0 - exp(-(4.5 if r.drifting() else 2.4) * k * delta))).normalized()
		pitch = lerpf(pitch, PITCH, 1.0 - exp(-1.2 * k * delta))
	r.aim = ahead

	_fast = lerpf(_fast, pow(clampf((s - 15.0) / 1100.0, 0.0, 1.0), 0.45), 1.0 - exp(-2.5 * delta))
	_slope = lerpf(_slope, clampf(atan2(r.climb, maxf(s, 10.0)), -1.2, 1.2), 1.0 - exp(-3.0 * delta))
	# Höhe weich nachziehen, damit Bodenwellen nicht als Zittern ankommen.
	var reach := lerpf(2.0, 3.5, _fast)
	_lag = clampf(_lag + _last_alt - r.alt, -reach, reach)
	_last_alt = r.alt
	_lag = lerpf(_lag, 0.0, 1.0 - exp(-15.0 * delta))
	_bump = lerpf(_bump, 0.0, 1.0 - exp(-7.0 * delta))
	_kick = lerpf(_kick, 0.0, 1.0 - exp(-3.0 * delta))

	# Am Hang neigt sich die Kamera mit dem Gelände. Gemessen wird weit und träge, damit beim
	# Umsehen bergauf und bergab gleich ruhig bleiben.
	var hill := 0.0
	if r.gear != Runner.FLIGHT and not r.on_rail and not r.airborne:
		hill = atan2(planet.floor_alt(r.position + ahead * 9.0) - planet.floor_alt(r.position - ahead * 9.0), 18.0)
	_hill = lerpf(_hill, clampf(hill, -0.5, 0.5), 1.0 - exp(-2.2 * delta))
	var tilt := _slope * 0.95 if r.gear == Runner.FLIGHT else lerpf(_hill * 0.8, _slope * 0.6, smoothstep(10.0, 60.0, s))
	var p := clampf(pitch + tilt, -1.2, 0.9)
	var frame := Basis.looking_at(ahead, up)
	var b := frame * Basis(Vector3.RIGHT, p)
	var focus := r.position + up * (_lag + 1.25)
	# Je schneller, desto weiter weg, damit man den Überblick behält.
	_far = lerpf(_far, clampf(s / 1000.0, 0.0, 1.3), 1.0 - exp(-1.6 * delta))
	# Tief hinter der Figur: Je näher das Auge am Boden, desto schneller wirkt dasselbe Tempo.
	var dist := 4.6 + 1.9 * _fast + 4.5 * _far + _kick * 1.6
	var eye := focus + b * Vector3(0, 0.55 + dist * 0.03, dist)
	# Boden zwischen Kamera und Figur: zügig ausweichen, langsam zurücksinken.
	# In der Röhre zählt nur die Fahrbahn, der Boden darüber ist weggeschnitten.
	var need := 0.0
	for k: float in ([] if r.on_rail else [1.0, 0.65]):
		var q := focus.lerp(eye, k)
		need = maxf(need, planet.floor_alt(q) + 0.7 - planet.altitude(q))
	_lift = lerpf(_lift, need, 1.0 - exp(-(14.0 if need > _lift else 2.5) * delta))
	eye += up * _lift
	var low := planet.floor_alt(eye) + 0.3
	if planet.altitude(eye) < low and not r.on_rail:
		eye = planet.at_altitude(eye, low)
	position = _inside(focus, eye, r, planet) if not r.on_rail else eye
	basis = b
	if not calm:
		position -= up * _bump
		var t := Time.get_ticks_msec() * 0.001
		var shake := _fast * _fast * 0.005 + _kick * 0.008
		rotate_object_local(Vector3.RIGHT, sin(t * 31.0) * shake)
		# In der Kurve neigt sich nur der Runner. Die Kamera deutet es bei hohem Tempo gerade so an.
		_roll = lerpf(_roll, clampf(r.turn * 0.06, -0.02, 0.02) * smoothstep(50.0, 200.0, s), 1.0 - exp(-3.0 * delta))
		rotate_object_local(Vector3.BACK, sin(t * 23.0) * shake + _roll)
	fov = minf(base_fov + (14.0 if calm else 29.0) * _fast, 112.0) + (0.0 if calm else _kick * 9.0)


## Unter einem Gewölbe rückt die Kamera so weit heran, dass sie vor der Wand bleibt.
func _inside(focus: Vector3, eye: Vector3, r: Runner, planet: Planet) -> Vector3:
	if not planet.courses:
		return eye
	for c: Course in planet.courses.near(r.up * Planet.RADIUS):
		var from := c.locate(r.up)
		var to := c.locate(planet.up_at(eye))
		if from == null or to == null or (c.dark[to.i] == 0 and c.dark[from.i] == 0) or from.over > 14.0:
			continue
		var room := minf(c.room(from.i, planet.altitude(eye) - c.alt_at(from.s)), c.room(to.i, planet.altitude(eye) - c.alt_at(to.s)))
		if absf(to.u) <= room:
			continue
		var way := to.u - from.u
		var part := clampf((room * signf(to.u) - from.u) / way, 0.15, 1.0) if absf(way) > 0.05 else 1.0
		eye = focus.lerp(eye, part)
	return eye
