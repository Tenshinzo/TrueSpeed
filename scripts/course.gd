class_name Course
extends RefCounted
## Eine Parkour-Strecke: ein Band aus Fahrbahn, das in die Landschaft hineingebaut ist.
##
## Die Form entsteht aus einer Liste von Bausteinen (siehe CoursePlans). Alles bleibt ein Höhenfeld,
## deshalb fährt man darauf mit derselben Physik wie im Gelände. Das Gelände selbst wird rund um die
## Bahn angehoben oder abgetragen, siehe bend(). Nach setup() ändert sich nichts mehr, Threads dürfen lesen.

const STEP := 4.0                ## Abstand der Stützstellen
const CELL := 32.0
const COARSE := 4                ## nur jede vierte Stützstelle steht im Suchgitter
const SHOULDER := 78.0           ## so weit reicht die Böschung höchstens
const SINK := 0.9                ## so tief liegt das Gelände unter der Fahrbahn
const RUN_UP := 70.0             ## Anlauf vor der Startlinie
const ROOF := 24.0               ## so hoch reicht ein dunkler Abschnitt über die Fahrbahn
const RUN_OUT := 130.0           ## Auslauf hinter dem Ziel


class Spot:
	var s := 0.0                 ## Meter ab dem Anfang der Bahn
	var u := 0.0                 ## Meter rechts der Mitte
	var over := 0.0              ## Meter jenseits des Randes, 0 auf der Bahn
	var half := 0.0
	var i := 0
	var t := 0.0


var id := ""
var title := ""
var town := -1
var plan: Array = []
var dir := Vector3.UP            ## Anfang der Bahn
var ahead := Vector3.FORWARD
var side := Vector3.RIGHT        ## rechts
var middle := Vector3.UP
var reach := 0.0                 ## Meter um die Mitte, in denen die Strecke das Gelände ändert
var length := 0.0
var start := RUN_UP
var finish := 0.0
var gates := PackedFloat32Array()
var solids := PackedVector4Array()       ## xyz auf der Kugel relativ zur Mitte in Metern, w wie Runner._top
var posts: Array[Vector2] = []           ## Slalomstangen als (s, u)
var trace := PackedVector3Array()        ## Verlauf für die Karten
var lowest := 0.0                ## tiefster Punkt der Bahn
var par := 60.0                  ## Goldzeit in Sekunden

var pos := PackedVector2Array()  ## x rechts, y voraus in der Ebene am Anfang
var yaw := PackedFloat32Array()  ## Richtung, positiv = nach links
var alt := PackedFloat32Array()
var lift := PackedFloat32Array() ## Anteil der Bausteine an der Höhe
var bank := PackedFloat32Array() ## Querneigung als Steigung, positiv = rechts höher
var half := PackedFloat32Array()
var bowl := PackedFloat32Array() ## Höhe der Halfpipe-Wände
var hole := PackedByteArray()    ## 1 = hier fehlt die Fahrbahn
const WALL_OUT := 1.2           ## so weit steht die Wand neben dem Rand
const WALL_TOP := 12.0
var wall := PackedInt32Array()   ## Fahrwand: -1 links, 1 rechts, 0 keine
var lit := false                 ## ganz überbaut, aber beleuchtet: der Bunker
var dark := PackedByteArray()    ## 1 = Schattenabschnitt, 2 = beleuchtetes Gewölbe
var _grid := {}


## Legt Lage und Grundriss fest. natural(q) liefert die unberührte Geländehöhe.
func setup(d: Vector3, heading: Vector3, natural: Callable) -> void:
	dir = d.normalized()
	ahead = (heading - dir * heading.dot(dir)).normalized()
	side = ahead.cross(dir)
	_lay_out()
	var n := pos.size()
	var ground := PackedFloat32Array()
	ground.resize(n)
	for i in n:
		ground[i] = natural.call(dir_of(pos[i]) * Planet.RADIUS)
	# Die Bahn folgt der groben Form der Landschaft, nicht jeder Bodenwelle.
	const REACH := 48
	alt.resize(n)
	lowest = INF
	for i in n:
		var sum := 0.0
		var weight := 0.0
		for k in range(-REACH, REACH + 1, 3):
			var w := exp(-k * k / 700.0)
			sum += maxf(ground[clampi(i + k, 0, n - 1)], 2.0) * w
			weight += w
		alt[i] = maxf(sum / weight, 7.0) + 1.5 + lift[i]
	for i in n:
		alt[i] = maxf(alt[i], 3.0)
		lowest = minf(lowest, alt[i])
	var mid := Vector3.ZERO
	for i in range(0, n, 10):
		mid += dir_of(pos[i])
	middle = mid.normalized()
	for i in range(0, n, 12):
		trace.append(dir_of(pos[i]))
	reach = 0.0
	for i in range(0, n, 5):
		reach = maxf(reach, dir_of(pos[i]).distance_to(middle) * Planet.RADIUS)
	reach += SHOULDER + 60.0
	_fill_grid()
	for p in posts:
		_add_solid(p.x, p.y, 0.45, 7.0)
	for g in gates:
		var w := half_at(g) + 1.6
		for x: float in [-w, w]:
			_add_solid(g, x, 0.6, 9.0)


# --- Grundriss aus Bausteinen ---------------------------------------------------------

func _lay_out() -> void:
	var p := Vector2.ZERO
	var a := 0.0
	var width := 13.0
	_flat(p, a, width, RUN_UP)
	p = pos[-1]
	for piece: Array in plan:
		var from := pos.size()
		match piece[0]:
			"wide":
				width = piece[1]
				continue
			"gate":
				gates.append((from - 1) * STEP)
				continue
			"dark":
				# Die letzten Meter Bahn liegen im Schatten.
				for i in range(maxi(0, from - int(piece[1] / STEP)), from):
					dark[i] = 1
				continue
			"straight":
				_run(width, piece[1], 0.0, func(_x: float) -> float: return 0.0)
			"hills":
				# Täler zum Surfen: bergab C halten, vor der Kuppe loslassen
				var n: int = piece[2]
				var deep: float = piece[3]
				_run(width, piece[1], 0.0, func(x: float) -> float: return -deep * 0.5 * (1.0 - cos(TAU * n * x)))
			"turn":
				# Winkel in Grad (positiv = rechts), Radius, Schräglage in Grad
				var angle := deg_to_rad(piece[1])
				_run(width, absf(angle) * piece[2], -angle, func(_x: float) -> float: return 0.0, tan(deg_to_rad(piece[3])) * -signf(angle))
			"pipe":
				_run(piece[4] if piece.size() > 4 else 20.0, piece[1], -deg_to_rad(piece[2]), func(_x: float) -> float: return 0.0, 0.0, piece[3])
			"jump":
				_jump(width, piece[1], piece[2], piece[3] if piece.size() > 3 else 110.0)
			"wall":
				# Länge je Wand, Anzahl, Seite der ersten (1 = rechts)
				_walls(width, piece[1], piece[2], piece[3])
			"slalom":
				_run(width, piece[1], 0.0, func(_x: float) -> float: return 0.0)
				var n: int = piece[2]
				for k in n:
					posts.append(Vector2((from + (k + 0.5) / n * piece[1] / STEP) * STEP, width * 0.3 * (1.0 if k % 2 else -1.0)))
		# Bausteine gehen weich ineinander über.
	_smooth(bank, 9)
	_smooth(half, 7)
	_smooth(bowl, 9)
	finish = (pos.size() - 1) * STEP
	gates.append(finish)
	if lit:
		for i in pos.size():
			if dark[i] == 0:
				dark[i] = 2
	_run(width, RUN_OUT, 0.0, func(_x: float) -> float: return 0.0)
	length = (pos.size() - 1) * STEP


func _flat(p: Vector2, a: float, w: float, l: float) -> void:
	_push(p, a, 0.0, 0.0, w, 0.0, 0)
	_run(w, l, 0.0, func(_x: float) -> float: return 0.0)


func _run(w: float, l: float, angle: float, rise: Callable, tilt := 0.0, wall := 0.0) -> void:
	var n := maxi(1, roundi(l / STEP))
	var a := yaw[-1]
	var p := pos[-1]
	for k in range(1, n + 1):
		var x := float(k) / n
		var b := a + angle * (x - 0.5 / n)
		p += Vector2(-sin(b), cos(b)) * STEP
		_push(p, a + angle * x, rise.call(x), tilt * smoothstep(0.0, 0.16, x) * smoothstep(1.0, 0.84, x), w,
			wall * smoothstep(0.0, 0.12, x) * smoothstep(1.0, 0.88, x), 0)


## Absprung, Lücke und eine Landung, die bergab in eine Senke zum Surfen führt
func _jump(w: float, rise: float, gap: float, land: float) -> void:
	var ramp := maxf(rise * 7.0, 48.0)
	_run(w, ramp, 0.0, func(x: float) -> float: return rise * pow(x, 1.7))
	var from := pos.size()
	# Wer zu kurz springt, rollt durch die Senke und die Rückseite wieder hoch.
	_run(w, gap, 0.0, func(x: float) -> float: return lerpf(minf(-1.0, rise * 0.45 - 6.0), rise * 0.45, smoothstep(0.0, 0.95, x)))
	for i in range(from, pos.size() - 2):
		hole[i] = 1
	# Das Gefälle entspricht der Flugbahn: Wer die Mitte trifft, setzt perfekt auf.
	_run(w + 3.0, land, 0.0, func(x: float) -> float: return rise * (lerpf(0.45, -1.3, smoothstep(0.0, 0.45, x)) if x < 0.45 else -1.3 * (1.0 - smoothstep(0.48, 1.0, x))))


## Rampe, dann fehlt der Boden, und nur die Wände daneben führen weiter. Zwischen zwei Wänden wechselt man im Sprung.
func _walls(w: float, each: float, count: int, first: int) -> void:
	const RISE := 6.0
	const GAP := 28.0
	_run(w, 52.0, 0.0, func(x: float) -> float: return RISE * pow(x, 1.7))
	var from := pos.size()
	var long := count * each + (count - 1) * GAP
	_run(w, long, 0.0, func(x: float) -> float: return lerpf(-9.0, RISE * 0.3, smoothstep(0.82, 1.0, x)))
	for i in range(from, pos.size() - 2):
		hole[i] = 1
		var along := (i - from) * STEP
		if fmod(along, each + GAP) < each:
			wall[i] = first * (1 if int(along / (each + GAP)) % 2 == 0 else -1)
	_run(w + 3.0, 190.0, 0.0, func(x: float) -> float: return RISE * (lerpf(0.3, -1.3, smoothstep(0.0, 0.45, x)) if x < 0.45 else -1.3 * (1.0 - smoothstep(0.48, 1.0, x))))


func _push(p: Vector2, a: float, h: float, tilt: float, w: float, rim: float, open: int) -> void:
	pos.append(p)
	yaw.append(a)
	lift.append(h)
	bank.append(tilt)
	half.append(w)
	bowl.append(rim)
	hole.append(open)
	dark.append(0)
	wall.append(0)


static func _smooth(list: PackedFloat32Array, r: int) -> void:
	var old := list.duplicate()
	for i in list.size():
		var sum := 0.0
		for k in range(-r, r + 1):
			sum += old[clampi(i + k, 0, old.size() - 1)]
		list[i] = sum / (2 * r + 1)


func _fill_grid() -> void:
	var r := ceili((SHOULDER + 24.0) / CELL)
	for i in range(0, pos.size(), COARSE):
		var c := Vector2i((pos[i] / CELL).floor())
		for x in range(-r, r + 1):
			for y in range(-r, r + 1):
				var key := c + Vector2i(x, y)
				if not _grid.has(key):
					_grid[key] = PackedInt32Array()
				_grid[key].append(i)


# --- Fragen aus dem Spiel ---------------------------------------------------------------

## Punkt der Ebene als Richtung vom Planetenmittelpunkt
func dir_of(p: Vector2) -> Vector3:
	return (dir + (side * p.x + ahead * p.y) / Planet.RADIUS).normalized()


## Nächster Ort auf der Bahn, null wenn die Strecke weit weg ist
func locate(d: Vector3) -> Spot:
	var k := d.dot(dir)
	if k < 0.5:
		return null
	var p := Vector2(d.dot(side), d.dot(ahead)) * (Planet.RADIUS / k)
	var near: Variant = _grid.get(Vector2i((p / CELL).floor()))
	if near == null:
		return null
	var best := INF
	var i := 0
	for c: int in near:
		var gap := pos[c].distance_squared_to(p)
		if gap < best:
			best = gap
			i = c
	var n := pos.size()
	for c in range(maxi(0, i - COARSE + 1), mini(n, i + COARSE)):
		var gap := pos[c].distance_squared_to(p)
		if gap < best:
			best = gap
			i = c
	var f := Vector2(-sin(yaw[i]), cos(yaw[i]))
	var off := p - pos[i]
	var x := off.dot(f) / STEP
	var out := Spot.new()
	out.i = i
	out.t = x
	if x < 0.0 and i > 0:
		out.i = i - 1
		out.t = clampf(x + 1.0, 0.0, 1.0)
	elif i == n - 1:
		out.i = n - 2
		out.t = 1.0
	out.t = clampf(out.t, 0.0, 1.0)
	out.s = (i + x) * STEP
	out.u = off.dot(Vector2(f.y, -f.x))
	out.half = lerpf(half[out.i], half[out.i + 1], out.t)
	var past := maxf(-out.s, out.s - length)
	out.over = Vector2(maxf(past, 0.0), maxf(absf(out.u) - out.half, 0.0)).length()
	return out


## Höhe der Fahrbahn an einem Ort, seitlich begrenzt auf ihre Breite
func surface(at: Spot) -> float:
	var i := at.i
	var t := at.t
	var u := clampf(at.u, -at.half, at.half)
	var h := lerpf(alt[i], alt[i + 1], t) + lerpf(bank[i], bank[i + 1], t) * u
	var tilt := lerpf(bank[i], bank[i + 1], t)
	if tilt != 0.0:
		# Außen wird die Steilkurve steiler, innen läuft sie flach aus.
		var x := u * signf(tilt) / at.half
		h += absf(tilt) * at.half * (0.55 * maxf(x, 0.0) * maxf(x, 0.0) + 0.4 * minf(x, 0.0) * minf(x, 0.0))
	var wall := lerpf(bowl[i], bowl[i + 1], t)
	if wall > 0.0:
		h += wall * pow(absf(u) / at.half, 2.6)
	return h


func open_at(at: Spot) -> bool:
	return hole[at.i] == 1


## Höhe der Bahn ohne ihre Bausteine, daran messen die Wände
func base_at(at: Spot) -> float:
	return lerpf(alt[at.i] - lift[at.i], alt[at.i + 1] - lift[at.i + 1], at.t)


func dark_at(at: Spot) -> bool:
	return dark[at.i] == 1


## Decke über der Bahn, egal ob mit Licht oder ohne
func roofed_at(at: Spot) -> bool:
	return dark[at.i] > 0


## Gelände rund um die Bahn: darunter etwas tiefer, daneben eine Böschung bis zur alten Höhe h
func bend(d: Vector3, h: float) -> float:
	var at := locate(d)
	if at == null or at.over > SHOULDER:
		return h
	var top := surface(at)
	if at.over <= 0.0:
		return top - SINK * (1.0 if open_at(at) else smoothstep(0.0, 1.6, at.half - absf(at.u)) * 0.9 + 0.1)
	var wide := clampf(absf(top - h) * 1.8, 14.0, SHOULDER)
	# Im Bunker bleibt der Fels hinter den Wänden.
	var free := 17.0 if lit else 0.0
	return lerpf(top - SINK * (1.0 if lit else 0.1), h, smoothstep(free, maxf(wide, free + 14.0), at.over))


## Fahrbahnhöhe, NAN wenn hier keine Bahn liegt
func deck(d: Vector3) -> float:
	var at := locate(d)
	if at == null or at.over > 0.0 or open_at(at):
		return NAN
	return surface(at)


## Halbe Breite des Gewölbes am Boden. Neben einer Fahrwand rückt es nach außen.
func vault_half(i: int) -> float:
	var walled := vault_walled(i)
	return half[i] + (6.0 + 9.0 * walled if lit else 1.5 + 5.0 * walled)


func vault_walled(i: int) -> float:
	var walled := 0.0
	for k in range(maxi(0, i - 6), mini(wall.size(), i + 7)):
		if wall[k]:
			walled = maxf(walled, 1.0 - absf(k - i) / 7.0)
	return walled


func vault_high(i: int) -> float:
	return ROOF + (13.0 + 6.0 * vault_walled(i) if lit else 4.0)


func vault_deep() -> float:
	return 16.0 if lit else 7.0


## So weit darf eine Kamera h Meter über der Fahrbahn zur Seite, ohne das Gewölbe zu berühren.
func room(i: int, h: float) -> float:
	var y := clampf((h + vault_deep() + 0.6) / (vault_high(i) * 0.97), 0.0, 1.0)
	return vault_half(i) * 0.97 * sqrt(1.0 - y * y) - 0.6


func half_at(s: float) -> float:
	return half[clampi(roundi(s / STEP), 0, half.size() - 1)]


func point(s: float) -> Vector2:
	var x := clampf(s / STEP, 0.0, pos.size() - 1.001)
	return pos[int(x)].lerp(pos[int(x) + 1], fmod(x, 1.0))


func dir_at(s: float, u := 0.0) -> Vector3:
	var a := yaw_at(s)
	return dir_of(point(s) + Vector2(cos(a), sin(a)) * u)


func yaw_at(s: float) -> float:
	var x := clampf(s / STEP, 0.0, pos.size() - 1.001)
	return lerpf(yaw[int(x)], yaw[int(x) + 1], fmod(x, 1.0))


func heading(s: float) -> Vector3:
	var a := yaw_at(s)
	var up := dir_of(point(s))
	var f := side * -sin(a) + ahead * cos(a)
	return (f - up * f.dot(up)).normalized()


func alt_at(s: float, u := 0.0) -> float:
	var at := Spot.new()
	var x := clampf(s / STEP, 0.0, pos.size() - 1.001)
	at.i = int(x)
	at.t = fmod(x, 1.0)
	at.half = lerpf(half[at.i], half[at.i + 1], at.t)
	at.u = u
	return surface(at)


func _add_solid(s: float, u: float, r: float, high: float) -> void:
	var d := dir_at(s, u)
	var h := alt_at(s, u) if absf(u) <= half_at(s) else alt_at(s, half_at(s) * signf(u))
	var p := (d - middle) * Planet.RADIUS + d * h
	solids.append(Vector4(p.x, p.y, p.z, high * 100.0 + r))
