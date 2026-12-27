class_name Fade
extends Node
## Verblassen: Wer im Dunkeln keine Energie mehr hat, verschwindet nach drei Sekunden, wacht am letzten
## sicheren Licht auf und verliert, was er trägt. Die Ladung bleibt liegen, und es gibt genau eine Chance,
## sie zu holen. Wer vorher noch einmal verblasst, verliert sie ganz.

signal began
signal saved
signal faded(lost: bool, forever: bool)        ## lost = Ladung liegt jetzt dort, forever = die alte ist weg
signal woke
signal found(count: int)
signal beeped(near: float)                     ## Funksignal der Ladung, 1 = direkt daneben

enum { AWAKE, FADING, GONE }

const TIME := 3.0
const BLACK := 1.6                ## so lange bleibt das Bild dunkel
const RESCUE := 0.12              ## Energie nach einer Rettung in letzter Sekunde
const GRAB := 14.0
const SIGNAL := 4000.0            ## ab hier hört man die Ladung
const MEMORY := 60                ## so viele helle Orte merkt sich das Spiel

var state := AWAKE
var time := 0.0
var drop := {}                    ## {parcels, dir}: verlorene Ladung, höchstens eine
var runner: Runner
var courier: Courier
var planet: Planet
var daylight: Daylight
var shade: Shade
var home := Vector3.UP

var _safe: Array[Vector3] = []    ## helle Orte, der neueste zuletzt
var _safe_wait := 0.0
var _beep := 0.0


func setup(r: Runner, c: Courier, p: Planet, d: Daylight, s: Shade) -> void:
	runner = r
	courier = c
	planet = p
	daylight = d
	shade = s


## 0 = ganz da, 1 = verblasst
func amount() -> float:
	return 1.0 if state == GONE else (clampf(time / TIME, 0.0, 1.0) if state == FADING else 0.0)


func update(delta: float) -> void:
	var skill := runner.skill
	match state:
		AWAKE:
			if skill.energy <= 0.0 and skill.light < 0.3:
				state = FADING
				time = 0.0
				began.emit()
			else:
				_remember(delta)
		FADING:
			time += delta
			# Licht rettet, eine gelungene Technik auch.
			if skill.light > 0.5 or skill.energy > 0.03:
				state = AWAKE
				skill.energy = maxf(skill.energy, RESCUE)
				saved.emit()
			elif time >= TIME:
				_vanish()
		GONE:
			time += delta
			runner.speed = move_toward(runner.speed, 0.0, delta * 400.0)
			if time >= BLACK:
				state = AWAKE
				woke.emit()
	_seek(delta)


func _vanish() -> void:
	state = GONE
	time = 0.0
	var forever := not drop.is_empty()
	drop = {}
	var load := courier.take_all()
	if load:
		drop = {parcels = load, dir = runner.up}
	courier.lost = drop
	faded.emit(not load.is_empty(), forever)


func _remember(delta: float) -> void:
	_safe_wait -= delta
	if _safe_wait > 0.0 or runner.skill.light < 0.9 or runner.airborne or runner.gear == Runner.FLIGHT \
			or runner.on_water or runner.swimming or runner.on_rail or runner.down() or runner.on_trial:
		return
	_safe_wait = 1.0
	if _safe and _safe[-1].distance_to(runner.up) * Planet.RADIUS < 400.0:
		_safe[-1] = runner.up
		return
	_safe.append(runner.up)
	if _safe.size() > MEMORY:
		_safe.remove_at(0)


func forget_places() -> void:
	_safe.clear()


## Letzter heller Ort, an dem auch jetzt noch Sonne ist und bleibt. Sonst geht es nach Westen, der Sonne nach.
func wake_place() -> Vector3:
	for i in range(_safe.size() - 1, -1, -1):
		if _good(_safe[i]):
			return _safe[i]
	if _good(home):
		return home
	# Westlich der Sonne ist Vormittag: dort den hellen Ort nehmen, der am nächsten liegt.
	var from := _safe[-1] if _safe else home
	var best := INF
	var out := home
	for k in 260:
		var y := clampf(from.y + sin(k * 2.4) * 0.12, -0.6, 0.95)
		var lon := daylight.sun_lon - lerpf(0.15, 0.75, fmod(k * 0.618, 1.0)) * PI * (1.0 - Shade.night_share(y))
		var flat := sqrt(1.0 - y * y)
		var d := Vector3(flat * cos(lon), y, -flat * sin(lon))
		var way := d.distance_to(from)
		if way >= best:
			continue
		var h := planet.height(d * Planet.RADIUS)
		if h > 6.0 and h < 220.0 and planet.normal_at(d, 6.0).dot(d) > 0.96 and _good(d):
			best = way
			out = d
	return out


func _good(d: Vector3) -> bool:
	return Shade.until_night(d, daylight.sun_lon) > 100.0 and Shade.height_of_sun(d, daylight.sun_lon) > 0.12 \
		and shade.light(d, maxf(planet.height(d * Planet.RADIUS), 0.0), daylight.sun_lon) > 0.9


func _seek(delta: float) -> void:
	if drop.is_empty() or state != AWAKE:
		return
	var way: float = runner.up.distance_to(drop.dir) * Planet.RADIUS
	if way < GRAB and runner.height_above() < 8.0 and not runner.down():
		var n: int = drop.parcels.size()
		courier.give_back(drop.parcels)
		drop = {}
		courier.lost = drop
		found.emit(n)
		return
	if way < SIGNAL:
		_beep -= delta
		if _beep <= 0.0:
			var near := 1.0 - way / SIGNAL
			_beep = lerpf(2.4, 0.25, near * near)
			beeped.emit(near)
