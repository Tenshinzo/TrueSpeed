class_name Stunt
extends RefCounted
## Magnetstrecke mit Looping, Spirale, Schraube oder Brücke. Das Bike folgt ihr
## auch kopfüber. Die Form wird wie mit einer Schildkröte gezeichnet:
## immer ein kleines Stück vor, dabei nicken, gieren und rollen.

const STEP := 8.0
const HALF_WIDTH := 11.0
const LOOPING := 0
const SPIRAL := 1
const SCREW := 2
const BRIDGE := 3
const COASTER := 4
const TITLES := ["Looping", "Aufwärtsspirale", "Schraube", "Brücke", "Achterbahn"]

var kind := 0
var title := ""
var length := 0.0
var launch := false             ## endet in der Luft
var center: PackedFloat64Array
var middle := Vector3.UP
var reach := 0.0
var points := PackedVector3Array()      ## relativ zu center
var ups := PackedVector3Array()
var dirs := PackedVector3Array()        ## Richtung vom Planetenmittelpunkt, für die Karte
var start_dir := Vector3.UP
var start_heading := Vector3.FORWARD

# Schildkröte im flachen Entwurf: x = rechts, y = oben, z = vorwärts
var _pos := Vector3.ZERO
var _f := Vector3(0, 0, 1)
var _u := Vector3.UP
var _flat := PackedVector3Array()
var _flat_up := PackedVector3Array()


func build(planet: Planet, start: Vector3, heading: Vector3, which: int) -> void:
	kind = which
	title = TITLES[which]
	_design()
	var d0 := start.normalized()
	var f0 := (heading - d0 * heading.dot(d0)).normalized()
	start_dir = d0
	start_heading = f0
	var r0 := f0.cross(d0).normalized()
	var count := _flat.size()
	length = (count - 1) * STEP

	# Geländeprofil unter der Strecke, geglättet. Anfang und Ende liegen am Boden.
	var where := PackedVector3Array()
	var ground := PackedFloat32Array()
	for p in _flat:
		var a := p.z / Planet.RADIUS
		var b := p.x / Planet.RADIUS
		var d := (d0 * cos(a) + f0 * sin(a)) * cos(b) + r0 * sin(b)
		where.append(d.normalized())
		ground.append(planet.floor_height_at(where[-1] * Planet.RADIUS))
	var base := PackedFloat32Array()
	for i in count:
		var m := 0.0
		for k in range(-24, 25, 4):
			m = maxf(m, ground[clampi(i + k, 0, count - 1)])
		base.append(m + 2.0)
	for turn in 3:
		var next := PackedFloat32Array()
		for i in count:
			var sum := 0.0
			for k in range(-24, 25, 4):
				sum += base[clampi(i + k, 0, count - 1)]
			next.append(sum / 13.0)
		base = next
	if kind == LOOPING or kind == COASTER or kind == SPIRAL:
		# Unter Loopings und Spiralen bleibt die Grundhöhe gleich, sonst verbiegt das Gelände den Kreis.
		var top := 0.0
		for i in range(40, count - (0 if launch else 40)):
			top = maxf(top, base[i])
		for i in count:
			base[i] = top
	middle = where[count / 2]
	center = Places.center_of(middle, base[count / 2])
	var cv := Vector3(center[0], center[1], center[2])
	for i in count:
		var from := smoothstep(0.0, 300.0, i * STEP)
		var to := 1.0 if launch else smoothstep(0.0, 300.0, length - i * STEP)
		var h := lerpf(ground[i] + 0.3, maxf(base[i], ground[i] + 0.3) if _flat[i].y < 30.0 else base[i], from * to)
		var d := where[i]
		points.append((d * Planet.RADIUS - cv) + d * (h + _flat[i].y))
		dirs.append(d)
	for i in count:
		var d := dirs[i]
		var a := _flat[i].z / Planet.RADIUS
		var fwd := (f0 * cos(a) - d0 * sin(a)).normalized()
		var right := fwd.cross(d).normalized()
		fwd = d.cross(right).normalized()
		var v := _flat_up[i]
		var t := (points[mini(i + 1, count - 1)] - points[maxi(i - 1, 0)]).normalized()
		var up := right * v.x + d * v.y + fwd * v.z
		ups.append((up - t * up.dot(t)).normalized())
	for p in points:
		reach = maxf(reach, p.length())
	_flat.clear()
	_flat_up.clear()


func _go(meters: float, nod := 0.0, yaw := 0.0, roll := 0.0, drift := Vector3.ZERO) -> void:
	var n := maxi(1, roundi(meters / STEP))
	for i in n:
		_flat.append(_pos)
		_flat_up.append(_u)
		_pos += _f * STEP + drift * (1.0 - cos(TAU * (i + 0.5) / n)) / n
		if nod != 0.0:
			var side := _f.cross(_u).normalized()
			_f = _f.rotated(side, nod / n)
			_u = _u.rotated(side, nod / n)
		if yaw != 0.0:
			_f = _f.rotated(Vector3.UP, yaw / n)
			_u = _u.rotated(Vector3.UP, yaw / n)
		if roll != 0.0:
			# Weich an- und abrollen
			_u = _u.rotated(_f, roll / n * (1.0 - cos(TAU * (i + 0.5) / n)))
		_f = _f.normalized()
		_u = (_u - _f * _u.dot(_f)).normalized()


func _design() -> void:
	match kind:
		LOOPING:
			_go(560)
			_loop(135.0)
			_go(560)
		SPIRAL:
			launch = true
			_go(420)
			_go(240, 0.13)
			_go(200, 0.0, 0.0, -0.75)
			_go(4100, 0.0, 4100.0 / 260.0)
			_go(200, 0.0, 0.0, 0.75)
			_go(240, 0.22)
		SCREW:
			_go(400)
			_go(200, 0.22)
			_go(200, -0.22)
			_go(1100, 0.0, 0.0, TAU)
			_go(240)
			_go(1100, 0.0, 0.0, -TAU)
			_go(200, -0.22)
			_go(200, 0.22)
			_go(400)
		BRIDGE:
			_go(400)
			_go(500, 0.16)
			_go(1000, -0.16)
			_go(700)
			_go(1000, -0.16)
			_go(500, 0.16)
			_go(400)
		COASTER:
			_go(480)
			_loop(115.0)
			_go(400)
			_go(240, 0.25)
			_go(240, -0.25)
			_go(900, 0.0, 0.0, TAU)
			_go(240, -0.25)
			_go(240, 0.25)
			_go(400)
			_loop(150.0)
			_go(560)


## Voller Kreis mit seitlichem Versatz, damit die Ausfahrt neben der Einfahrt liegt.
func _loop(r: float) -> void:
	var f := _f
	var u := _u
	var side := f.cross(u).normalized()
	var y := _pos.y
	_go(TAU * r, TAU, 0.0, 0.0, side * 46.0)
	_f = f
	_u = u
	_pos.y = y


func _split(u: float) -> Vector2:
	var x := clampf(u / STEP, 0.0, points.size() - 1.001)
	return Vector2(int(x), x - int(x))


func point(u: float) -> Vector3:
	var s := _split(u)
	var i := int(s.x)
	var n := points.size() - 1
	return points[i].cubic_interpolate(points[i + 1], points[maxi(i - 1, 0)], points[mini(i + 2, n)], s.y)


func up_at(u: float) -> Vector3:
	var s := _split(u)
	return ups[int(s.x)].lerp(ups[int(s.x) + 1], s.y).normalized()


func along(u: float) -> Vector3:
	var a := clampf(u, 3.0, length - 3.0)
	return (point(a + 2.5) - point(a - 2.5)).normalized()


## Fahrbahn mit Dicke und leuchtenden Kanten. UV.x = quer (-1 bis 1), UV.y = Meter
func mesh() -> ArrayMesh:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var idx := PackedInt32Array()
	for i in points.size():
		var t := (points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)]).normalized()
		var up := ups[i]
		var r := t.cross(up).normalized() * HALF_WIDTH
		var p := points[i]
		var low := p - up * 1.6
		for v: Array in [[p - r, up, -1.0], [p + r, up, 1.0], [p + r, r, 2.0], [low + r * 0.8, r, 2.0],
				[low + r * 0.8, -up, 3.0], [low - r * 0.8, -up, 3.0], [low - r * 0.8, -r, 2.0], [p - r, -r, 2.0]]:
			verts.append(v[0])
			norms.append((v[1] as Vector3).normalized())
			uvs.append(Vector2(v[2], i * STEP))
	for i in points.size() - 1:
		for s in [0, 2, 4, 6]:
			var a: int = i * 8 + s
			idx.append_array([a, a + 8, a + 1, a + 1, a + 8, a + 9])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = idx
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return out
