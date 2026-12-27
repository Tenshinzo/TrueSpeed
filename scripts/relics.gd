class_name Relics
extends Node3D
## Zehn Fundstücke in Ruinen. Jedes ergänzt, was in den Orten erzählt wird, oder widerspricht ihm.

const SEEN := 500.0
const REACH := 7.0

var planet: Planet
var country: Country
var journal: Journal
var runner: Runner
var here := -1                   ## Fundstück in Griffweite

var _dirs := PackedVector3Array()
var _nodes := {}


func setup() -> void:
	for k in Tales.RELICS.size():
		var r: Vector3 = country.ruins[Tales.ruin_of(k, country.ruins.size())].dir
		var frame := Country._frame(r, k * 1.3)
		var best := r
		var flat := INF
		# Neben der Mitte, wo es am ebensten ist
		for i in 10:
			var a := i * TAU / 10.0
			var d := (r + (frame.x * cos(a) + frame.z * sin(a)) * (25.0 / Planet.RADIUS)).normalized()
			var steep := 1.0 - planet.normal_at(d, 3.0).dot(d) + (1.0 if planet.height(d * Planet.RADIUS) < 2.0 else 0.0)
			if steep < flat:
				flat = steep
				best = d
		_dirs.append(best)
		country.claim(best, 3.0, 0.9)


func update(_delta: float) -> void:
	here = -1
	for k in _dirs.size():
		var way := _dirs[k].distance_to(runner.up) * Planet.RADIUS
		if way < SEEN:
			if not _nodes.has(k):
				var n := Models.put(self, "relic")
				n.basis = Basis(Quaternion(Vector3.UP, _dirs[k])) * Basis(Vector3.UP, k * 1.7)
				_nodes[k] = n
			_nodes[k].position = planet.from_dir(_dirs[k], planet.height(_dirs[k] * Planet.RADIUS))
			if way < REACH and runner.speed < 8.0 and runner.height_above() < 3.0 and not runner.down():
				here = k
		elif _nodes.has(k):
			_nodes[k].queue_free()
			_nodes.erase(k)
