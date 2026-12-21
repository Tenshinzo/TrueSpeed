class_name Pipeline
extends RefCounted
## Eine riesige, oben offene Röhre. Man fährt innen, in Kurven die Wand hinauf,
## und wird am Ende über eine Rampe in die Luft geworfen.

const STEP := 40.0
const RADIUS := 26.0
const RAMP := 520.0             ## Länge der Absprungrampe
const RAMP_SLOPE := 0.36
const FUNNEL := 240.0           ## Trichter am Eingang

var id := 0
var title := ""
var length := 0.0
var dirs := PackedVector3Array()
var alts := PackedFloat32Array()        ## Höhe der Röhrensohle
var bends := PackedFloat32Array()       ## Krümmung in 1/m, positiv = links
var middle := Vector3.UP
var reach := 0.0


func build(planet: Planet, start: Vector3, heading: Vector3, kind: int, meters: float) -> void:
	var count := int(meters / STEP) + 1
	length = (count - 1) * STEP
	var d := start.normalized()
	var f := (heading - d * heading.dot(d)).normalized()
	var turn: float = [1.0, -1.0, 1.0, 0.0][kind]
	for i in count:
		var x := float(i) / (count - 1)
		dirs.append(d)
		# Kurven beginnen und enden weich, die Rampe selbst ist gerade.
		var k := smoothstep(0.08, 0.25, x) * (1.0 - smoothstep(0.68, 0.84, x)) * turn / 850.0
		if kind == 2:
			k *= cos(smoothstep(0.38, 0.54, x) * PI)
		bends.append(k)
		f = f.rotated(d, k * STEP)
		var next := (d + f * (STEP / Planet.RADIUS)).normalized()
		f = (f - next * f.dot(next)).normalized()
		d = next
	var raw := PackedFloat32Array()
	for q in dirs:
		raw.append(planet.floor_height_at(q * Planet.RADIUS))
	for i in count:
		var m := 0.0
		for k in range(-5, 6):
			m = maxf(m, raw[clampi(i + k, 0, count - 1)])
		alts.append(m + 3.0)
	for turn_i in 3:
		var next := PackedFloat32Array()
		for i in count:
			var sum := 0.0
			for k in range(-4, 5):
				sum += alts[clampi(i + k, 0, count - 1)]
			next.append(sum / 9.0)
		alts = next
	for i in count:
		var u := i * STEP
		# Eingang liegt am Boden, danach steigt die Röhre auf ihre Bahn.
		alts[i] = lerpf(raw[i] + 0.5, maxf(alts[i], raw[i] + 1.0), smoothstep(0.0, 500.0, u))
		var r := maxf(0.0, u - (length - RAMP))
		alts[i] += r * r / RAMP * RAMP_SLOPE * 0.5
	middle = dirs[count / 2]
	reach = length * 0.5 + 200.0
	title = "Pipeline %d" % id


func _at(u: float) -> Vector2:
	var x := clampf(u / STEP, 0.0, dirs.size() - 1.001)
	return Vector2(int(x), x - int(x))


func dir_at(u: float) -> Vector3:
	var p := _at(u)
	return dirs[int(p.x)].lerp(dirs[int(p.x) + 1], p.y).normalized()


func alt_at(u: float) -> float:
	var p := _at(u)
	var i := int(p.x)
	var last := alts.size() - 1
	return cubic_interpolate(alts[i], alts[i + 1], alts[maxi(i - 1, 0)], alts[mini(i + 2, last)], p.y)


func bend_at(u: float) -> float:
	var p := _at(u)
	return lerpf(bends[int(p.x)], bends[int(p.x) + 1], p.y)


func radius_at(u: float) -> float:
	return RADIUS * lerpf(1.9, 1.0, smoothstep(0.0, FUNNEL, u))


## Laufrichtung an der Stelle u
func along(u: float) -> Vector3:
	var a := clampf(u, 4.0, length - 4.0)
	return (dir_at(a + 3.0) - dir_at(a - 3.0)).normalized()


## Nächste Stelle zu einer Richtung, oder -1
func nearest(d: Vector3) -> float:
	var best := 0.0
	var where := -1
	for i in dirs.size():
		var k := d.dot(dirs[i])
		if k > best:
			best = k
			where = i
	if where < 0:
		return -1.0
	var f := along(where * STEP)
	return where * STEP + (d - dirs[where]).dot(f) * Planet.RADIUS


## Netz der Röhre relativ zu center. UV.x = Winkel, UV.y = Meter.
func mesh(center: PackedFloat64Array) -> ArrayMesh:
	const SIDES := 22
	var cv := Vector3(center[0], center[1], center[2])
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var idx := PackedInt32Array()
	for i in dirs.size():
		var up := dirs[i]
		var u := i * STEP
		var f := along(u)
		var r := f.cross(up).normalized()
		var rad := radius_at(u) + 0.8
		var axis := (up * Planet.RADIUS - cv) + up * (alts[i] + rad - 0.8)
		# Am Eingang flach geöffnet, danach zieht sich die Röhre höher.
		var open := lerpf(0.9, 1.95, smoothstep(0.0, 500.0, u)) * lerpf(1.0, 0.55, smoothstep(length - RAMP, length, u))
		for s in SIDES + 1:
			var a := lerpf(-open, open, float(s) / SIDES)
			var n := r * sin(a) - up * cos(a)
			verts.append(axis + n * rad)
			norms.append(-n)
			uvs.append(Vector2(a / open, u))
	var m := SIDES + 1
	for i in dirs.size() - 1:
		for s in SIDES:
			var a := i * m + s
			idx.append_array([a, a + m, a + 1, a + 1, a + m, a + m + 1])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = idx
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return out
