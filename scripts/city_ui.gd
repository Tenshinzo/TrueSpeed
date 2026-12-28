class_name CityUi
extends Control
## Oben links steht das nächste Ziel: welche Stadt Licht braucht und welche Anker schon brennen.
## In der Mitte erscheint ein großer Schriftzug, wenn ein Leuchtturm angeht.

const DARK := Color(0.62, 0.60, 0.78)
const SHOW := 6.5

var cities: Cities
var trial: Trial
var runner: Runner
var hud: Hud
var tour: Tour
var master: Master

var _title := ""
var _line := ""
var _age := INF


func setup(c: Cities, h: Hud) -> void:
	cities = c
	hud = h
	trial = h.trial
	runner = h.runner
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func banner(title: String, line: String) -> void:
	_title = title
	_line = line
	_age = 0.0


func update(delta: float) -> void:
	_age += delta
	queue_redraw()


func _draw() -> void:
	if not cities or cities.towers.is_empty():
		return
	if not hud.map_open:
		_draw_goal()
	if _age < SHOW:
		_draw_banner()


func _draw_goal() -> void:
	var city := cities.next_city()
	if trial.state == Trial.RUNNING:
		return
	var font := get_theme_default_font()
	var p := Vector2(44, 58)
	if tour.on:
		_write(font, p, "World round  %s" % Trial.clock(tour.time), 27, Hud.PAPER)
		_write(font, p + Vector2(0, 32), "Land in %s, %s" % [cities.title(Tour.ROUTE[tour.leg]), RemotePlayer.distance_text(tour.target().angle_to(runner.up) * Planet.RADIUS)], 22, Hud.GOAL.lightened(0.35))
		return
	if city < 0:
		if master.course and not cities.world.has("dawn"):
			var seals := 0
			for c in Cities.ALL:
				seals += int(trial.has_seal(c.id))
			_write(font, p, "The Master Trial waits at the South Pole", 27, Hud.PAPER)
			_write(font, p + Vector2(0, 32), "Your seals: %d / 5" % seals if seals < 5 else RemotePlayer.distance_text(master.course.dir.angle_to(runner.up) * Planet.RADIUS), 22, Hud.GOAL.lightened(0.35))
		return
	_write(font, p, "Light up %s" % cities.title(city), 27, Hud.PAPER)
	var way := cities.towers[city].angle_to(runner.up) * Planet.RADIUS
	if way > 5000.0:
		_write(font, p + Vector2(0, 32), RemotePlayer.distance_text(way), 22, Hud.GOAL.lightened(0.35))
		return
	var y := 34.0
	for c in cities.anchors(city):
		var on := cities.anchor_lit(c)
		gem(self, p + Vector2(9, y - 7), 9.0, on)
		_write(font, p + Vector2(28, y), c.title, 22, Beacon.FIRE if on else DARK)
		y += 32.0


func _draw_banner() -> void:
	var font := get_theme_default_font()
	var a := clampf(_age * 3.0, 0.0, 1.0) * clampf((SHOW - _age) * 1.5, 0.0, 1.0)
	var mid := Vector2(size.x * 0.5, size.y * 0.33)
	var w := size.x * 0.5 * (1.0 - pow(1.0 - clampf(_age * 1.6, 0.0, 1.0), 3.0))
	draw_rect(Rect2(mid.x - w, mid.y - 66.0, w * 2.0, 122.0), Color(Hud.INK, 0.62 * a))
	draw_rect(Rect2(mid.x - w, mid.y - 66.0, w * 2.0, 4.0), Color(Beacon.FIRE, a))
	draw_rect(Rect2(mid.x - w, mid.y + 52.0, w * 2.0, 4.0), Color(Beacon.FIRE, a))
	for row: Array in [[_title, 58, 4.0, Beacon.FIRE], [_line, 25, 38.0, Hud.PAPER]]:
		var x: float = mid.x - font.get_string_size(row[0], HORIZONTAL_ALIGNMENT_LEFT, -1, row[1]).x * 0.5
		_write(font, Vector2(x, mid.y + row[2]), row[0], row[1], Color(row[3], a))


func _write(font: Font, p: Vector2, text: String, s: int, c: Color) -> void:
	draw_string_outline(font, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, s, maxi(7, s / 4), Color(Hud.INK, c.a))
	draw_string(font, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, s, c)


## Kristall eines Lichtankers
static func gem(on: Control, p: Vector2, s: float, lit: bool) -> void:
	var pts := PackedVector2Array([p + Vector2(0, -s * 1.25), p + Vector2(s * 0.75, 0), p + Vector2(0, s * 1.25), p + Vector2(-s * 0.75, 0)])
	on.draw_polyline(pts + PackedVector2Array([pts[0], pts[1]]), Hud.INK, 6.0, true)
	on.draw_colored_polygon(pts, Beacon.FIRE if lit else DARK.darkened(0.45))
	if not lit:
		on.draw_polyline(pts + PackedVector2Array([pts[0]]), DARK, 2.0, true)


## Leuchtturm auf den Karten
static func tower(on: Control, p: Vector2, s: float, lit: bool) -> void:
	var body := PackedVector2Array([p + Vector2(-s * 0.55, s), p + Vector2(-s * 0.32, -s * 0.5), p + Vector2(s * 0.32, -s * 0.5), p + Vector2(s * 0.55, s)])
	var c := Beacon.FIRE if lit else DARK
	if lit:
		for k in 8:
			var d := Vector2.from_angle(k * TAU / 8.0)
			on.draw_line(p + Vector2(0, -s) + d * s * 0.8, p + Vector2(0, -s) + d * s * 1.35, c, 2.5, true)
	on.draw_circle(p + Vector2(0, -s), s * 0.5 + 3.0, Hud.INK)
	on.draw_polyline(body + PackedVector2Array([body[0], body[1]]), Hud.INK, 6.0, true)
	on.draw_colored_polygon(body, Hud.PAPER)
	on.draw_circle(p + Vector2(0, -s), s * 0.5, c)
