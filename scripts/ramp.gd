class_name Ramp
extends RefCounted
## Eine Auffahrt, Abfahrt oder Verbindung im Autobahnkreuz: einspurig, vom Rechner geführt.

const STEP := 20.0
const HALF_WIDTH := 3.6
const MOUTH := 120.0            ## so lang ist das Ende am Boden offen
const TUBE := 5.0
const TUBE_Y := 1.6

var title := ""
var speed := 340.0              ## so schnell darf man hier höchstens fahren
var length := 0.0
var dirs := PackedVector3Array()
var alts := PackedFloat32Array()
var from_way: Highway           ## null = beginnt am Boden
var from_dir := 1.0
var from_phi := 0.0
var to_way: Highway             ## null = endet am Boden
var to_dir := 1.0
var to_phi := 0.0
var middle := Vector3.UP
var reach := 0.0                ## Umkreis um die Mitte in Metern


func finish() -> void:
	length = (dirs.size() - 1) * STEP
	middle = dirs[dirs.size() / 2]
	for d in dirs:
		reach = maxf(reach, d.distance_to(middle) * Planet.RADIUS)


func dir_at(s: float) -> Vector3:
	var x := clampf(s / STEP, 0.0, dirs.size() - 1.001)
	var i := int(x)
	var a := dirs[i]
	var b := dirs[i + 1]
	# An den Enden geradeaus weitergedacht, sonst ruckt es beim Wechsel der Fahrbahn.
	var before := dirs[i - 1] if i > 0 else a * 2.0 - b
	var after := dirs[i + 2] if i + 2 < dirs.size() else b * 2.0 - a
	return a.cubic_interpolate(b, before, after, x - i).normalized()


func alt_at(s: float) -> float:
	var x := clampf(s / STEP, 0.0, alts.size() - 1.001)
	var i := int(x)
	var a := alts[i]
	var b := alts[i + 1]
	return cubic_interpolate(a, b, alts[i - 1] if i > 0 else a * 2.0 - b, alts[i + 2] if i + 2 < alts.size() else b * 2.0 - a, x - i)


func along(s: float) -> Vector3:
	var a := clampf(s - 6.0, 0.0, length - 12.0)
	return (dir_at(a + 12.0) - dir_at(a)).normalized()


func mesh(center: PackedFloat64Array) -> Mesh:
	var cv := Vector3(center[0], center[1], center[2])
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in dirs.size():
		var up := dirs[i]
		var r := along(i * STEP).cross(up).normalized()
		var p := (up * Planet.RADIUS - cv) + up * alts[i]
		# Neben der Autobahn beginnt die Fahrbahn erst an deren Rand, damit sich nichts überdeckt.
		var left := -HALF_WIDTH
		for way: Highway in [from_way, to_way]:
			if way and absf(way.alt_at(way.phi_of(up)) - alts[i]) < 6.0:
				var side := absf(way.side_distance((up + r * (left / Planet.RADIUS)).normalized()))
				if side < Highway.HALF_WIDTH:
					left = minf(left + Highway.HALF_WIDTH - side, HALF_WIDTH + 0.2)
		var right := HALF_WIDTH + 0.4
		for v: Array in [[left, 0.0, left], [right, 0.0, right], [right, -1.0, 99.0], [left, -1.0, 99.0]]:
			st.set_normal(up)
			st.set_uv(Vector2(v[2], i * STEP))
			st.add_vertex(p + r * v[0] + up * v[1])
	for i in dirs.size() - 1:
		for k in 4:
			var a := i * 4 + k
			var b := i * 4 + (k + 1) % 4
			for v: int in [a, a + 4, b, b, a + 4, b + 4]:
				st.add_index(v)
	return st.commit()


## Verglaster Teil, von und bis in Metern
func glazed() -> Vector2:
	return Vector2(0.0 if from_way else MOUTH, length if to_way else length - MOUTH)


## Wie Highway.solid_at
func solid_at(up: Vector3, height: float) -> Vector4:
	if middle.distance_to(up) * Planet.RADIUS > reach + 10.0:
		return Vector4.ZERO
	var i := 0
	while i < dirs.size():
		var gap := dirs[i].distance_to(up) * Planet.RADIUS
		if gap > 30.0:
			i += maxi(1, int((gap - 15.0) / STEP))
			continue
		var t := along(i * STEP)
		var s := i * STEP + (up - dirs[i]).dot(t) * Planet.RADIUS
		var span := glazed()
		if s < span.x or s > span.y:
			return Vector4.ZERO
		var d := dir_at(s)
		var right := t.cross(d).normalized()
		var side := (up - d).dot(right) * Planet.RADIUS
		var h := height - alt_at(s)
		var away := sqrt(side * side + (h - TUBE_Y) * (h - TUBE_Y))
		var deep := TUBE + 0.4 - away
		if deep <= 0.0 or h < -1.4:
			return Vector4.ZERO
		if h + 1.4 < minf(deep, 1.0):
			return Vector4(-up.x, -up.y, -up.z, h + 1.4)
		var v := (right * side + up * (h - TUBE_Y)) / maxf(away, 0.01)
		return Vector4(v.x, v.y, v.z, deep)
	return Vector4.ZERO


func glass(center: PackedFloat64Array) -> Mesh:
	const WIDE := 11
	var cv := Vector3(center[0], center[1], center[2])
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var span := glazed()
	var first := ceili(span.x / STEP)
	var last := floori(span.y / STEP)
	for i in range(first, last + 1):
		var up := dirs[i]
		var r := along(i * STEP).cross(up).normalized()
		var p := (up * Planet.RADIUS - cv) + up * alts[i]
		for k in WIDE:
			var v := Highway._arc(k, WIDE, TUBE, TUBE_Y)
			# In der Röhre der Autobahn braucht es kein eigenes Glas.
			var inside := false
			for way: Highway in [from_way, to_way]:
				inside = inside or way and way.solid_at((up + r * (v.x / Planet.RADIUS)).normalized(), alts[i] + v.y).w > 0.0
			st.set_color(Color(1, 1, 1, 0.0 if inside else 1.0))
			st.set_normal(-(r * v.x + up * (v.y - TUBE_Y)).normalized())
			st.set_uv(Vector2(float(k) / (WIDE - 1), i * STEP))
			st.add_vertex(p + r * v.x + up * v.y)
	for i in last - first:
		for e in WIDE - 1:
			var q := i * WIDE + e
			for v: int in [q, q + WIDE, q + 1, q + 1, q + WIDE, q + WIDE + 1]:
				st.add_index(v)
	return st.commit()
