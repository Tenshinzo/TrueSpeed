class_name Ramp
extends RefCounted
## Eine Auffahrt, Abfahrt oder Verbindung im Autobahnkreuz, vom Rechner geführt.
## Am Boden öffnet sie sich als Trichter, an der Autobahn wird sie so schmal wie deren äußere Spur.

const STEP := 20.0
const MOUTH := 300.0            ## so lang ist der Trichter am Boden
const OPEN := 160.0             ## so weit davon hat er noch kein Glas
const JOIN := 4.1               ## halbe Breite an der Autobahn
const TUBE_Y := 1.6
const TOP := 8.0                ## Höhe des Glases über TUBE_Y

var title := ""
var speed := 340.0              ## so schnell darf man hier höchstens fahren
var length := 0.0
var half := 10.0                ## halbe Breite unterwegs
var flare := 38.0               ## halbe Breite ganz außen am Trichter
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
var bare := PackedVector3Array()     ## hier wächst kein Gras
var free := PackedVector3Array()     ## hier stehen keine Bäume und Felsen, auch nicht im Auslauf


func finish() -> void:
	length = (dirs.size() - 1) * STEP
	middle = dirs[dirs.size() / 2]
	for d in dirs:
		reach = maxf(reach, d.distance_to(middle) * Planet.RADIUS)
	if not from_way or not to_way:
		reach += 350.0
	for i in dirs.size():
		_across(bare, dirs[i], along(i * STEP), width_at(i * STEP))
	free = bare.duplicate()
	for k in range(1, 18):
		if not from_way:
			_across(free, dirs[0] - along(0.0) * (k * STEP / Planet.RADIUS), along(0.0), flare)
		if not to_way:
			_across(free, dirs[-1] + along(length) * (k * STEP / Planet.RADIUS), along(length), flare + k)


static func _across(out: PackedVector3Array, d: Vector3, f: Vector3, wide: float) -> void:
	var r := f.cross(d)
	var n := maxi(1, ceili(wide / 9.0))
	for k in n:
		out.append((d + r * (lerpf(-wide, wide, (k + 0.5) / n) / Planet.RADIUS)).normalized())


## Halbe Breite der Fahrbahn
func width_at(s: float) -> float:
	var w := half
	for end: Array in [[s, from_way], [length - s, to_way]]:
		if end[1]:
			w -= (half - JOIN) * (1.0 - smoothstep(0.0, 320.0, end[0]))
		else:
			w += (flare - half) * (1.0 - smoothstep(0.0, MOUTH, end[0]))
	return w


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
		var wide := width_at(i * STEP)
		var left := -wide
		for way: Highway in [from_way, to_way]:
			if way and absf(way.alt_at(way.phi_of(up)) - alts[i]) < 6.0:
				var side := absf(way.side_distance((up + r * (left / Planet.RADIUS)).normalized()))
				if side < Highway.HALF_WIDTH:
					left = minf(left + Highway.HALF_WIDTH - side, wide + 0.2)
		var right := wide + 0.4
		# Am Trichter reicht die Kante tiefer, damit am Hang kein Spalt bleibt.
		var deep := 1.0 + maxf(wide - half, 0.0) * 0.25
		for v: Array in [[left, 0.0, left], [right, 0.0, right], [right, -deep, 99.0], [left, -deep, 99.0]]:
			st.set_normal(up)
			st.set_uv(Vector2(v[2], i * STEP))
			st.set_uv2(Vector2(wide, 0))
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
	return Vector2(0.0 if from_way else OPEN, length if to_way else length - OPEN)


## Wie Highway.solid_at
func solid_at(up: Vector3, height: float) -> Vector4:
	if middle.distance_to(up) * Planet.RADIUS > reach + 10.0:
		return Vector4.ZERO
	var i := 0
	while i < dirs.size():
		var gap := dirs[i].distance_to(up) * Planet.RADIUS
		if gap > 60.0:
			i += maxi(1, int((gap - 45.0) / STEP))
			continue
		var t := along(i * STEP)
		var s := i * STEP + (up - dirs[i]).dot(t) * Planet.RADIUS
		var span := glazed()
		# Im Bogen und im breiten Trichter ist der erste nahe Punkt noch nicht der nächste.
		if absf(s - i * STEP) > STEP * 0.75 and i < dirs.size() - 1:
			i += 1
			continue
		if s < span.x or s > span.y:
			return Vector4.ZERO
		var d := dir_at(s)
		var right := t.cross(d).normalized()
		var side := (up - d).dot(right) * Planet.RADIUS
		var h := height - alt_at(s)
		# Flache Röhre: seitlich so breit wie die Fahrbahn, oben immer gleich hoch
		var flat := width_at(s) + 1.4
		var away := sqrt(side * side / (flat * flat) + (h - TUBE_Y) * (h - TUBE_Y) / (TOP * TOP))
		var deep := (1.0 - away) * TOP + 0.4
		if deep <= 0.0 or h < -1.4:
			return Vector4.ZERO
		if h + 1.4 < minf(deep, 1.0):
			return Vector4(-up.x, -up.y, -up.z, h + 1.4)
		var v := (right * side / (flat * flat) + up * (h - TUBE_Y) / (TOP * TOP)).normalized()
		return Vector4(v.x, v.y, v.z, deep)
	return Vector4.ZERO


func glass(center: PackedFloat64Array) -> Mesh:
	const WIDE := 15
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
		var flat := width_at(i * STEP) + 1.4
		for k in WIDE:
			var a := lerpf(PI + 0.2, -0.2, float(k) / (WIDE - 1))
			var v := Vector2(cos(a) * flat, TUBE_Y + sin(a) * TOP)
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


## Gelbe Bögen über dem Trichter, damit man die Auffahrt von weitem sieht
func gate(center: PackedFloat64Array) -> Mesh:
	const WIDE := 25
	var cv := Vector3(center[0], center[1], center[2])
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var q := 0
	for at: float in [0.0, 80.0]:
		var up := dir_at(at)
		var f := along(at)
		var r := f.cross(up).normalized()
		var p := (up * Planet.RADIUS - cv) + up * alt_at(at)
		var wide := width_at(at) + 3.0
		var tall := wide * 0.55
		for k in WIDE:
			var a := lerpf(PI + 0.25, -0.25, float(k) / (WIDE - 1))
			var out := r * cos(a) + up * sin(a)
			var c := p + r * cos(a) * wide + up * sin(a) * tall
			# Vierkantprofil, 1,6 m dick
			for v: Vector3 in [out - f, out + f, -out + f, -out - f]:
				st.add_vertex(c + v * 0.8)
			if k < WIDE - 1:
				for e in 4:
					var i := q + e
					var j := q + (e + 1) % 4
					for x: int in [i, i + 4, j, j, i + 4, j + 4]:
						st.add_index(x)
			q += 4
	return st.commit()
