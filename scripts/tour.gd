class_name Tour
extends Node
## Die Weltrunde im Flug: einmal um den Planeten, mit Landung an jedem der fünf Leuchttürme.
## Die Sonne wandert mit nach Westen. Wer ihr folgt, fliegt ohne Energieverlust.

signal begun
signal stopped_at(city: int, left: int)
signal finished(time: float, record: bool)
signal given_up

const SAVE := "user://trials.cfg"
## Reihenfolge nach Westen: Wellsdale, Starmeadow, Cranestead, Stonebridge, über die Rückseite nach Lindenwell und heim
const ROUTE: Array[int] = [4, 2, 0, 1, 3]
const HOME := 3                  ## Stadt, an der sie beginnt
const STOP := 260.0              ## so nah am Turm zählt eine Landung
const GOLD := 600.0
const PRIZE := 600

var cities: Cities
var runner: Runner
var on := false
var time := 0.0
var leg := 0
var best := 0.0
var here := false                ## am Startturm, bereit zum Losfliegen
var save_path := SAVE


func load_file() -> void:
	var f := ConfigFile.new()
	if save_path and f.load(save_path) == OK:
		best = float(f.get_value("tour", "best", 0.0))


func open() -> bool:
	return cities.towers.size() > HOME and cities.lit(HOME)


func target() -> Vector3:
	return cities.towers[ROUTE[leg]]


func start() -> void:
	on = true
	time = 0.0
	leg = 0
	begun.emit()


func stop() -> void:
	if on:
		on = false
		given_up.emit()


func update(delta: float) -> void:
	here = not on and open() and not runner.on_trial and runner.speed < 12.0 and runner.height_above() < 4.0 and _near(HOME, 45.0)
	if not on:
		return
	time += delta
	if runner.down() or runner.airborne or runner.gear == Runner.FLIGHT or runner.swimming or not _near(ROUTE[leg], STOP):
		return
	leg += 1
	if leg < ROUTE.size():
		stopped_at.emit(ROUTE[leg - 1], ROUTE.size() - leg)
		return
	on = false
	leg = 0
	var record := best <= 0.0 or time < best
	if record:
		best = time
		var f := ConfigFile.new()
		if save_path:
			f.load(save_path)
			f.set_value("tour", "best", best)
			f.save(save_path)
	finished.emit(time, record)


func _near(city: int, meters: float) -> bool:
	return cities.towers[city].distance_to(runner.up) * Planet.RADIUS < meters
