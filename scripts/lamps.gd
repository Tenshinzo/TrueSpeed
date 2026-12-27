class_name Lamps
extends Node3D
## Echte Lichter nur an den nächsten Laternen. Alle anderen leuchten nur für sich, das sieht man
## aus der Ferne nicht.

const GROUP := &"laternen"

var most := 8
var _lights: Array[OmniLight3D] = []
var _wait := 0.0


func update(eye: Vector3, night: float, delta: float) -> void:
	while _lights.size() < most:
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.78, 0.50)
		l.omni_range = 17.0
		l.omni_attenuation = 1.3
		l.light_energy = 0.0
		l.set_meta(&"goal", Vector3.INF)
		add_child(l)
		_lights.append(l)
	_wait -= delta
	if _wait <= 0.0:
		_wait = 0.4
		_choose(eye, night)
	for i in _lights.size():
		var l := _lights[i]
		var goal: Vector3 = l.get_meta(&"goal")
		var on := goal != Vector3.INF and i < most
		# Umziehen nur im Dunkeln, damit nichts springt
		if on and l.global_position.distance_to(goal) > 1.0:
			if l.light_energy <= 0.01:
				l.global_position = goal
			on = false
		l.light_energy = move_toward(l.light_energy, 7.0 * night if on else 0.0, delta * 16.0)
		l.visible = l.light_energy > 0.01


func shifted(offset: Vector3) -> void:
	for l in _lights:
		l.position -= offset
		if l.get_meta(&"goal") != Vector3.INF:
			l.set_meta(&"goal", l.get_meta(&"goal") - offset)


func _choose(eye: Vector3, night: float) -> void:
	var found: Array[Vector3] = []
	if night > 0.01:
		for n: Node3D in get_tree().get_nodes_in_group(GROUP):
			if n.global_position.distance_to(eye) > 260.0:
				continue
			for p: Vector3 in n.get_meta(&"lamps"):
				var at := n.global_transform * p
				if at.distance_to(eye) < 110.0:
					found.append(at)
	found.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.distance_squared_to(eye) < b.distance_squared_to(eye))
	found.resize(mini(found.size(), most))
	# Lichter behalten ihren Platz, solange er noch dazugehört.
	var free: Array[OmniLight3D] = []
	for l in _lights:
		var goal: Vector3 = l.get_meta(&"goal")
		var keep := -1
		for i in found.size():
			if found[i].distance_to(l.global_position) < 1.5:
				keep = i
		if keep >= 0:
			l.set_meta(&"goal", found[keep])
			found.remove_at(keep)
		else:
			l.set_meta(&"goal", Vector3.INF)
			free.append(l)
	for i in mini(free.size(), found.size()):
		free[i].set_meta(&"goal", found[i])
