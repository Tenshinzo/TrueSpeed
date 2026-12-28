class_name Skill
extends RefCounted
## Fahrkönnen: erkennt gelungene Techniken und verwaltet Energie und Flow.
## Energie ist der Treibstoff für alles über dem Reisetempo. Flow misst, wie gut die letzten
## Sekunden waren, und steuert nur Musik und Aussehen.

signal scored(kind: StringName, chain: int, gain: float)

const SURF := &"surf"
const LANDING := &"landing"
const DRIFT := &"drift"
const NEAR := &"near"
const SHIFT := &"shift"
const WALL := &"wall"
const TRICK := &"trick"
const SLAM := &"slam"

const NAMES := {SURF: "SLOPE SURF", LANDING: "PERFECT LANDING", DRIFT: "DRIFT BOOST", NEAR: "NEAR MISS", SHIFT: "PERFECT SHIFT",
	WALL: "WALL RIDE", TRICK: "AIR TRICK", SLAM: "SLAM"}
## Energie für eine gelungene Technik
const GAIN := {SURF: 0.16, LANDING: 0.11, DRIFT: 0.15, NEAR: 0.06, SHIFT: 0.05, WALL: 0.14, TRICK: 0.08, SLAM: 0.09}
## Dieselbe Technik direkt hintereinander bringt immer weniger.
const REPEAT: Array[float] = [1.0, 0.6, 0.4]
const FRESH := 9.0                ## Sekunden, bis eine Technik wieder voll zählt
const CHAIN_TIME := 6.0

var sun_fill := 1.0 / 60.0        ## leere Anzeige ist in der Sonne nach so vielen Sekunden voll
var full_drain := 1.0 / 24.0      ## volles Tempo leert sie ohne Technik in 24 Sekunden
var crash_cost := 0.35
var shadow_drain := 1.0 / 30.0    ## großer Schatten am Tag
var night_drain := 1.0 / 15.0     ## Nacht am Boden
var night_flight := 1.0 / 10.0    ## Flug bei Nacht

var battery := 1.0                ## Ausrüstung: 1.33 = hält ein Drittel länger
var lamp := 1.0                   ## Ausrüstung: Anteil des Verlusts bei Nacht

var draft := 0.0                 ## Windschatten, siehe Team
var chain_light := 0.0           ## Lichtkette: zusammen hält man länger durch

var energy := 0.5
var flow := 0.0
var chain := 0
var charge := 0.0                 ## Drift, 1 = voller Schub
var light := 1.0                  ## 1 = Sonne, 0 = Schatten oder Nacht
var night := false                ## dunkel, weil Nacht ist, nicht wegen eines Schattens
var surfing := false

var jumps := 0                   ## perfekte Sprünge ohne lange Pause am Boden

var _repeats := 0
var _ground := 100.0             ## Sekunden seit der letzten Landung
var _last := &""
var _since := 100.0
var _surf_drop := 0.0
var _near_wait := 0.0


## 0 = nur Motor, 1 = volles Tempo
func power() -> float:
	return smoothstep(0.0, 0.75, energy)


func top(gear: int) -> float:
	var g := Runner.GEARS[gear]
	return lerpf(g.motor, g.top, power()) * (1.0 + Team.TOP * draft)


func update(r: Runner, delta: float) -> void:
	_since += delta
	_near_wait -= delta
	_ground = 0.0 if r.airborne else _ground + delta
	if _ground > 3.5:
		jumps = 0
	if _since > CHAIN_TIME:
		chain = 0
	if _since > 2.5:
		flow = maxf(0.0, flow - delta / 16.0)
	var g := Runner.GEARS[r.gear]
	var extra := clampf((r.speed - g.motor) / maxf(g.top - g.motor, 1.0), 0.0, 1.0)
	if r.gear == Runner.RUN or r.on_rail or r.gear == Runner.FLIGHT and light > 0.5:
		extra = 0.0
	# Im Dunkeln zählt nur der Verlust durch die Dunkelheit, nicht auch noch der durch das Tempo.
	var dark := shadow_drain if not night else (night_flight if r.gear == Runner.FLIGHT else night_drain)
	# Auf Prüfungsstrecken fahren alle mit derselben Ausrüstung.
	if night and not r.on_trial:
		dark *= lamp
	# Mitspieler sparen zusammen höchstens ein Drittel, egal wie viele Vorteile gleichzeitig gelten.
	var lasts := 1.0 if r.on_trial else battery * (1.0 + 0.5 * clampf(maxf(draft, chain_light * 0.67), 0.0, 1.0))
	energy = clampf(energy + (sun_fill * light - maxf(full_drain * extra, dark * (1.0 - light)) / lasts) * delta, 0.0, 1.0)
	_watch_surf(r, delta)
	_watch_drift(r, delta)
	_watch_near(r, delta)


## Technik gelungen. worth = wie gut, 0 bis 1.5
func score(kind: StringName, worth := 1.0) -> void:
	_repeats = _repeats + 1 if kind == _last and _since < FRESH else 0
	_last = kind
	_since = 0.0
	chain += 1
	var gain: float = GAIN[kind] * worth * REPEAT[mini(_repeats, REPEAT.size() - 1)]
	energy = minf(1.0, energy + gain)
	flow = minf(1.0, flow + gain * 1.15)
	scored.emit(kind, chain, gain)


## Zugabe ohne eigene Technik
func bonus(gain: float) -> void:
	energy = minf(1.0, energy + gain)
	flow = minf(1.0, flow + gain)


func crash() -> void:
	energy = maxf(0.0, energy - crash_cost)
	flow = 0.0
	chain = 0
	charge = 0.0
	_surf_drop = 0.0
	surfing = false


func reset(to := 0.35) -> void:
	energy = to
	flow = 0.0
	chain = 0
	charge = 0.0
	_last = &""
	_since = 100.0
	_surf_drop = 0.0
	surfing = false


# --- Techniken erkennen ------------------------------------------------------------------

## Hang surfen: bergab C halten, dann loslassen. Es zählt, wie tief es hinunterging.
func _watch_surf(r: Runner, delta: float) -> void:
	surfing = r.surfing() and r.climb < -r.speed * 0.03
	if r.surfing():
		_surf_drop = maxf(0.0, _surf_drop - r.climb * delta) if r.climb < 0.0 else _surf_drop
		return
	if _surf_drop > 9.0 and not r.down():
		score(SURF, clampf(_surf_drop / 24.0, 0.5, 1.4))
		r.pop()
	_surf_drop = 0.0


func _watch_drift(r: Runner, delta: float) -> void:
	if r.drifting():
		charge = minf(1.0, charge + absf(r.slip) / 0.75 * delta / 1.0)
		return
	if charge > 0.35 and not r.down() and not r.airborne:
		r.boost(lerpf(8.0, 24.0, charge))
		score(DRIFT, charge * 1.2)
	charge = 0.0


func _watch_near(r: Runner, delta: float) -> void:
	if _near_wait > 0.0 or r.speed < 40.0 or r.down():
		return
	var right := r.fwd.cross(r.up)
	for t in r.obstacles:
		var d := Vector3(t.x, t.y, t.z) - r.position
		var past := -d.dot(r.fwd)
		if past < 0.0 or past > r.speed * delta:
			continue
		var gap := absf(d.dot(right)) - Runner._wide(t.w)
		if gap > 0.0 and gap < 2.8 and -d.dot(r.up) < Runner._top(t.w):
			_near_wait = 0.5
			score(NEAR, lerpf(1.4, 0.8, gap / 2.8))
			return


## Perfekt gelandet: Die Flugbahn lag am Hang. Hart gelandet kostet Energie und bricht die Kette.
func landed(r: Runner, air: float) -> void:
	if r.gear == Runner.RUN:
		return
	if r.landing == Runner.PERFECT:
		# Sprungkette: Jede perfekte Landung kurz nach der letzten schiebt stärker.
		jumps += 1
		r.boost(6.0 + r.speed * 0.06 + mini(jumps - 1, 4) * 2.0)
		score(LANDING, clampf(0.8 + air * 0.3, 0.8, 1.5) + mini(jumps - 1, 4) * 0.15)
	elif r.landing == Runner.HARD:
		energy = maxf(0.0, energy - 0.06)
		flow *= 0.5
		chain = 0
		jumps = 0
