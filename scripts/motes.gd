class_name Motes
extends MultiMeshInstance3D
## Teilchen in der Luft rund um die Kamera. Sie zeigen Gegend und Tageszeit und machen das Tempo sichtbar.
## Alles bewegt der Shader, der Prozessor wählt nur die Art.

const MOST := 700
const BOX := 44.0
## Farbe, Größe, Leuchten, Schwanken, Fallen in m/s, Wind in m/s, Anteil der Menge
const KINDS := {
	pollen = [Color(1.0, 0.95, 0.78, 0.55), 0.035, 0.0, 0.8, 0.05, 0.6, 0.35],
	firefly = [Color(0.75, 1.0, 0.35, 1.0), 0.045, 1.0, 1.6, 0.0, 0.2, 0.16],
	snow = [Color(1.0, 1.0, 1.0, 0.85), 0.055, 0.0, 0.7, 1.5, 1.8, 1.0],
	sand = [Color(0.95, 0.76, 0.50, 0.45), 0.030, 0.0, 0.4, 0.2, 7.0, 0.7],
	ember = [Color(0.72, 0.40, 1.0, 1.0), 0.040, 1.0, 0.9, -0.8, 0.8, 0.30],
	bubble = [Color(0.75, 0.95, 1.0, 0.5), 0.05, 0.0, 0.3, -0.9, 0.1, 0.5],
}

var planet: Planet
var share := 1.0                 ## Partikelregler
var _mat := ShaderMaterial.new()
var _kind := ""
var _fade := 0.0
var _drift := Vector3.ZERO
var _wait := 0.0
var _goal := "pollen"


func _ready() -> void:
	_mat.shader = preload("res://shaders/mote.gdshader")
	_mat.set_shader_parameter("box", BOX)
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * 2.0
	quad.material = _mat
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = quad
	multimesh.instance_count = MOST
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in MOST:
		multimesh.set_instance_transform(i, Transform3D.IDENTITY)
		multimesh.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), rng.randf(), rng.randf()))
	custom_aabb = AABB(Vector3.ONE * -BOX, Vector3.ONE * BOX * 2.0)
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## moved = Weg der Kamera in diesem Bild, light = Licht am Ort, dusk = 0 am Tag bis 1 in der Nacht
func update(eye: Vector3, r: Runner, moved: Vector3, light: float, night: float, delta: float) -> void:
	_wait -= delta
	if _wait <= 0.0:
		_wait = 0.5
		_goal = _choose(eye, r, light, night)
	if _goal != _kind:
		_fade = move_toward(_fade, 0.0, delta * 1.5)
		if _fade == 0.0:
			_kind = _goal
			if _kind:
				_mat.set_shader_parameter("tint", KINDS[_kind][0])
				_mat.set_shader_parameter("size", KINDS[_kind][1])
				_mat.set_shader_parameter("glow", KINDS[_kind][2])
				_mat.set_shader_parameter("sway", KINDS[_kind][3])
	elif _kind:
		_fade = move_toward(_fade, 1.0, delta)
	visible = _kind != "" and _fade > 0.0
	if not _kind:
		return
	var up := planet.up_at(eye)
	# Die Achsen drehen sich mit dem Planeten mit, ohne an den Polen zu springen.
	var f := basis.z - up * basis.z.dot(up)
	f = f.normalized() if f.length() > 0.1 else up.cross(Vector3(0.3, 0.7, 0.2)).normalized()
	basis = Basis(up.cross(f), up, f)
	position = eye
	var k: Array = KINDS[_kind]
	var wind := Vector3(k[5], -k[4], k[5] * 0.4) * delta
	var step := basis.inverse() * moved - wind
	_drift = (_drift + step).posmod(BOX)
	_mat.set_shader_parameter("drift", _drift)
	_mat.set_shader_parameter("streak", step * minf(0.012 / maxf(delta, 0.004), 1.0))
	_mat.set_shader_parameter("fade", _fade * (1.0 - smoothstep(140.0, 420.0, r.speed)))
	multimesh.visible_instance_count = roundi(MOST * float(k[6]) * share)


func _choose(eye: Vector3, r: Runner, light: float, night: float) -> String:
	if planet.altitude(eye) < -0.5:
		return "bubble"
	if r.on_rail:
		return ""
	var q := planet.up_at(eye) * Planet.RADIUS
	var h := planet.height(q)
	if absf(q.y) / Planet.RADIUS > 0.90 or h > 400.0:
		return "snow"
	if planet.altitude(eye) - maxf(h, 0.0) > 60.0:
		return ""
	if light < 0.45:
		return "ember"
	if planet.desert(q) > 0.55:
		return "sand"
	if h < 1.0:
		return ""
	return "firefly" if night > 0.45 else "pollen"
