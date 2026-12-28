class_name Shade
extends Node
## Wo ist Licht? Die Regel für Nacht und große Schatten. Sie rechnet nur mit Ort, Uhrzeit und Gelände,
## nie mit dem gezeichneten Bild: Grafikeinstellungen ändern an der Gefahr nichts.
##
## Die Nacht ist Spielregel statt Astronomie: Am Nordpol ist es immer hell, am Äquator ein Drittel des
## Tages dunkel, nach Süden immer länger, am Südpol immer.

const EDGE := 0.92               ## ab diesem Breitengrad (Sinus) ist es im Norden immer hell, im Süden immer dunkel
const PEAK := 0.80               ## Sinus der Sonnenhöhe am Mittag am Äquator
const LEAST := 0.10              ## Schatten werden nie länger als bei dieser Sonnenhöhe
const NEAR := 45.0               ## näher als das wirft nichts einen großen Schatten
const FAR := 5200.0
const STEPS := 18
const DEPTH := 5.0               ## so viele Meter muss der Berg über den Lichtstrahl ragen

## Karte der großen Schatten rund um den Spieler, nur zum Zeichnen
const CELLS := 128
const REACH := 4200.0            ## halbe Kantenlänge in Metern
const FRESH := 2.5               ## Sekunden zwischen zwei Karten

static var dawn := false          ## nach der Meisterprüfung: Auf diesem Planeten wird es nie wieder dunkel

var planet: Planet
var camps: Camps                  ## Fackeln und Lampen der Spieler
var cities: Cities                ## Lichtinseln, in denen es nie dunkel wird
var _task := -1
var _wait := 0.0
var _job := {}
var _made := {}
var _tex: ImageTexture
var _center := PackedFloat64Array([0.0, 0.0, 0.0])


# --- Die Regel --------------------------------------------------------------------------

## Anteil des Tages, der an diesem Breitengrad dunkel ist. y = Sinus der Breite
static func night_share(y: float) -> float:
	if dawn:
		return 0.0
	if y >= 0.0:
		return (1.0 - smoothstep(0.0, EDGE, y)) / 3.0
	var k := minf(-y / EDGE, 1.0)
	return 1.0 / 3.0 + k * k * 2.0 / 3.0


## Stundenwinkel: 0 = Mittag, positiv = Nachmittag, ±PI = Mitternacht
static func hour(up: Vector3, sun_lon: float) -> float:
	return wrapf(atan2(-up.z, up.x) - sun_lon, -PI, PI)


## Sinus der Sonnenhöhe. Unter null ist Nacht.
static func height_of_sun(up: Vector3, sun_lon: float) -> float:
	var h := absf(hour(up, sun_lon))
	var night := night_share(up.y)
	var peak := lerpf(PEAK, 0.45, absf(up.y))
	var day := PI * (1.0 - night)
	# Am hellen Nordpol sinkt die Sonne nie ganz, am Südpol steigt sie nie auf.
	var glow := 0.17 if dawn else 0.22 * smoothstep(0.70, EDGE, up.y)
	if h < day:
		return lerpf(glow, peak, cos(h / day * PI * 0.5))
	return -0.6 * sqrt(night) * sin((h - day) / maxf(PI - day, 0.0001) * PI * 0.5)


## Richtung zur Sonne, wie man sie von hier aus sieht
static func sun_at(up: Vector3, sun_lon: float) -> Vector3:
	var h := hour(up, sun_lon)
	var e := height_of_sun(up, sun_lon)
	var east := Vector3.UP.cross(up)
	east = east.normalized() if east.length() > 0.0001 else Vector3.RIGHT
	var north := up.cross(east)
	var day := PI * (1.0 - night_share(up.y))
	var a := absf(h)
	var turn := a / maxf(day, 0.0001) * PI * 0.5 if a < day else PI * 0.5 * (1.0 + (a - day) / maxf(PI - day, 0.0001))
	turn = lerpf(turn * signf(h), h, 1.0 if dawn else smoothstep(0.78, EDGE - 0.02, up.y))
	return (up * e + (-east * sin(turn) - north * cos(turn)) * sqrt(maxf(0.0, 1.0 - e * e))).normalized()


## Sekunden, bis hier die Nacht beginnt. 0 = es ist Nacht, INF = es wird nie dunkel
static func until_night(up: Vector3, sun_lon: float) -> float:
	var night := night_share(up.y)
	if night < 0.004:
		return INF
	var day := PI * (1.0 - night)
	return maxf(0.0, day - hour(up, sun_lon)) / TAU * Daylight.day if absf(hour(up, sun_lon)) < day else 0.0


## Sekunden, bis es hier wieder hell wird. 0 = es ist hell
static func until_day(up: Vector3, sun_lon: float) -> float:
	var day := PI * (1.0 - night_share(up.y))
	var h := hour(up, sun_lon)
	return 0.0 if absf(h) < day else wrapf(-day - h, 0.0, TAU) / TAU * Daylight.day


## 1 = volles Tageslicht, 0 = Nacht
static func daylight(up: Vector3, sun_lon: float) -> float:
	return smoothstep(-0.02, 0.03, height_of_sun(up, sun_lon))


## 1 = Sonne trifft diesen Ort, 0 = ein Berg steht davor. alt = Höhe über dem Meer
func open_sky(up: Vector3, alt: float, sun_lon: float) -> float:
	var sun := sun_at(up, sun_lon)
	var e := maxf(sun.dot(up), LEAST)
	var flat := (sun - up * sun.dot(up)).normalized()
	var rise := e / sqrt(1.0 - e * e)
	var most := -INF
	for i in STEPS:
		var s := NEAR * pow(FAR / NEAR, float(i) / (STEPS - 1))
		var ray := alt + s * rise + s * s / (2.0 * Planet.RADIUS)
		if ray > 900.0:
			break
		var d := (up + flat * (s / Planet.RADIUS)).normalized()
		most = maxf(most, planet.natural(d * Planet.RADIUS) - ray)
	return 1.0 - smoothstep(DEPTH * 0.4, DEPTH * 1.6, most)


## true im Licht der Basis oder eines brennenden Leuchtturms
func haven(up: Vector3) -> bool:
	return cities != null and cities.haven_name(up) != ""


## Licht am Ort des Runners: Nacht, Berge und dunkle Abschnitte von Strecken
func light(up: Vector3, alt: float, sun_lon: float) -> float:
	if planet.courses:
		for c: Course in planet.courses.near(up * Planet.RADIUS):
			var at := c.locate(up)
			if at and at.over < 6.0 and c.roofed_at(at) and alt < c.surface(at) + Course.ROOF:
				return 0.0 if c.dark_at(at) else 1.0
	if haven(up) or camps and camps.lit(up, alt):
		return 1.0
	var day := daylight(up, sun_lon)
	if day <= 0.0:
		return 0.0
	return day * open_sky(up, alt + 1.0, sun_lon)


# --- Zeichnen ------------------------------------------------------------------------------

func setup(p: Planet) -> void:
	planet = p
	planet.shifted.connect(func(_o: Vector3) -> void: _place())


func _exit_tree() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1


## Die nächste Lichtinsel für die Shader, sie leuchtet bei Nacht
func _show_haven(up: Vector3, night: float) -> void:
	var best := INF
	var show := Vector4.ZERO
	if cities:
		for h in cities.havens():
			var d := Vector3(h.x, h.y, h.z)
			var way := d.distance_to(up) * Planet.RADIUS - h.w
			if way < best and way < 9000.0:
				best = way
				var p := planet.from_dir(d, 0.0)
				show = Vector4(p.x, p.y, p.z, h.w)
	RenderingServer.global_shader_parameter_set("haven", show)
	RenderingServer.global_shader_parameter_set("haven_on", night if show.w > 0.0 else 0.0)


## strength = wie stark die Sonne hier gerade scheint
func update(up: Vector3, sun_lon: float, strength: float, delta: float) -> void:
	_show_haven(up, smoothstep(0.16, -0.08, height_of_sun(up, sun_lon)))
	RenderingServer.global_shader_parameter_set("shade_on", strength if _tex else 0.0)
	_wait -= delta
	if _task >= 0:
		if not WorkerThreadPool.is_task_completed(_task):
			return
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		_show()
	var gone: float = _job.up.distance_to(up) * Planet.RADIUS if _job else INF
	if strength > 0.0 and (_wait <= 0.0 or gone > REACH * 0.3):
		_start(up, sun_lon)


## Nach einem Ortswechsel sofort, ohne auf den Hintergrund zu warten
func update_now(up: Vector3, sun_lon: float) -> void:
	_exit_tree()
	_start(up, sun_lon)
	_exit_tree()
	_show()


func _start(up: Vector3, sun_lon: float) -> void:
	_wait = FRESH
	var u := up.cross(Vector3.UP if absf(up.y) < 0.9 else Vector3.RIGHT).normalized()
	_job = {up = up, u = u, v = u.cross(up), sun = sun_at(up, sun_lon)}
	_task = WorkerThreadPool.add_task(_paint.bind(_job), false, "Große Schatten")


## Läuft im Hintergrund: Geländehöhen im Raster lesen, dann von jeder Zelle zur Sonne schauen.
func _paint(job: Dictionary) -> void:
	var up: Vector3 = job.up
	var u: Vector3 = job.u
	var v: Vector3 = job.v
	var sun: Vector3 = job.sun
	var cell := REACH * 2.0 / CELLS
	var hs := PackedFloat32Array()
	hs.resize(CELLS * CELLS)
	for y in CELLS:
		for x in CELLS:
			var d := (up + (u * ((x + 0.5) * cell - REACH) + v * ((y + 0.5) * cell - REACH)) / Planet.RADIUS).normalized()
			hs[y * CELLS + x] = maxf(planet.natural(d * Planet.RADIUS), 0.0)
	var e := maxf(sun.dot(up), LEAST)
	var rise := e / sqrt(1.0 - e * e) * cell
	var way := Vector2(sun.dot(u), sun.dot(v)).normalized()
	var out := PackedByteArray()
	out.resize(CELLS * CELLS)
	var bend := cell * cell / (2.0 * Planet.RADIUS)
	for y in CELLS:
		for x in CELLS:
			var h := hs[y * CELLS + x]
			var most := -INF
			var px := x + 0.5
			var py := y + 0.5
			var s := 1.0
			while s < 64.0:
				var ray := h + s * rise + s * s * bend
				var qx := px + way.x * s - 0.5
				var qy := py + way.y * s - 0.5
				if ray > 900.0 or qx < 0.0 or qy < 0.0 or qx >= CELLS - 1 or qy >= CELLS - 1:
					break
				var i := int(qy) * CELLS + int(qx)
				var fx := qx - int(qx)
				var fy := qy - int(qy)
				var there := lerpf(lerpf(hs[i], hs[i + 1], fx), lerpf(hs[i + CELLS], hs[i + CELLS + 1], fx), fy)
				most = maxf(most, there - ray)
				s += 1.0 if s < 8.0 else s * 0.13
			out[y * CELLS + x] = int(255.0 * smoothstep(DEPTH * 0.4, DEPTH * 1.6, most))
	job.image = Image.create_from_data(CELLS, CELLS, false, Image.FORMAT_R8, out)


func _show() -> void:
	_made = _job
	if _tex:
		_tex.update(_made.image)
	else:
		_tex = ImageTexture.create_from_image(_made.image)
		RenderingServer.global_shader_parameter_set("shade_map", _tex)
	_center = Places.center_of(_made.up)
	RenderingServer.global_shader_parameter_set("shade_u", _made.u / (REACH * 2.0))
	RenderingServer.global_shader_parameter_set("shade_v", _made.v / (REACH * 2.0))
	_place()


func _place() -> void:
	RenderingServer.global_shader_parameter_set("shade_center", Vector3(_center[0] - planet.ox, _center[1] - planet.oy, _center[2] - planet.oz))
