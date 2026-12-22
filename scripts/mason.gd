class_name Mason
## Baut Häuser und Ruinen aus Quadern, Säulen und Dächern in ein einziges Netz.

const STONE := 0.25
const WOOD := 0.5
const TILES := 0.75
const PLAIN := 1.0

const GREY := Color(0.60, 0.58, 0.54, STONE)
const PALE := Color(0.74, 0.70, 0.62, STONE)
const PLASTER := Color(0.93, 0.87, 0.74, PLAIN)
const TIMBER := Color(0.42, 0.28, 0.19, WOOD)
const WINDOW := Color(1.0, 0.80, 0.30, PLAIN)

var at := Transform3D.IDENTITY   ## gilt für alles, was danach gebaut wird
var _st := SurfaceTool.new()


func _init() -> void:
	_st.begin(Mesh.PRIMITIVE_TRIANGLES)


func finish(mat: Material) -> Mesh:
	_st.set_material(mat)
	return _st.commit()


func arrays() -> Array:
	return _st.commit_to_arrays()


func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color) -> void:
	tri(a, b, c, col)
	tri(a, c, d, col)


func tri(a: Vector3, b: Vector3, c: Vector3, col: Color) -> void:
	var n := (at.basis * (c - a).cross(b - a)).normalized()
	for v: Vector3 in [a, b, c]:
		_st.set_color(col)
		_st.set_normal(n)
		_st.add_vertex(at * v)


## Quader mit der Mitte seiner Unterseite bei p, oben um taper schmaler
func box(p: Vector3, size: Vector3, col: Color, yaw := 0.0, taper := 0.0) -> void:
	var b := Basis(Vector3.UP, yaw)
	var v: Array[Vector3] = []
	for y: float in [0.0, 1.0]:
		var k := 0.5 * (1.0 - taper * y)
		for c: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			v.append(p + b * Vector3(c.x * size.x * k, y * size.y, c.y * size.z * k))
	for i in 4:
		var j := (i + 1) % 4
		quad(v[i], v[i + 4], v[j + 4], v[j], col)
	quad(v[4], v[7], v[6], v[5], col)


## Satteldach, First längs der Z-Achse
func roof(p: Vector3, w: float, h: float, l: float, col: Color, over := 0.5) -> void:
	var x := w * 0.5 + over
	var z := l * 0.5 + over
	var low := -over * h / (w * 0.5)
	var thick := Vector3(0, 0.22, 0)
	for s: float in [-1.0, 1.0]:
		var a := p + Vector3(s * x, low, -z)
		var b := p + Vector3(s * x, low, z)
		var c := p + Vector3(0, h, z)
		var d := p + Vector3(0, h, -z)
		if s > 0.0:
			quad(b + thick, a + thick, d + thick, c + thick, col)
		else:
			quad(a + thick, b + thick, c + thick, d + thick, col)
		quad(a, b, b + thick, a + thick, TIMBER)
		for e: Array in [[a, d], [c, b]]:
			quad(e[0], e[0] + thick, e[1] + thick, e[1], TIMBER)


func cylinder(p: Vector3, r0: float, r1: float, h: float, col: Color, sides := 10, cap := true) -> void:
	for i in sides:
		var a := TAU * i / sides
		var b := TAU * (i + 1) / sides
		var u := Vector3(cos(a), 0, sin(a))
		var v := Vector3(cos(b), 0, sin(b))
		var top := Vector3(0, h, 0)
		quad(p + v * r0, p + v * r1 + top, p + u * r1 + top, p + u * r0, col)
		if cap and r1 > 0.0:
			tri(p + top, p + u * r1 + top, p + v * r1 + top, col)


func house(rng: RandomNumberGenerator, roof_col: Color) -> float:
	var w := rng.randf_range(5.5, 7.5)
	var l := rng.randf_range(7.0, 10.5)
	var floors := 1 if rng.randf() < 0.55 else 2
	var h := 3.0 * floors
	box(Vector3(0, -5.0, 0), Vector3(w + 0.5, 5.7, l + 0.5), GREY)
	box(Vector3(0, 0.7, 0), Vector3(w, h, l), PLASTER)
	for s: float in [-1.0, 1.0]:
		var z := s * l * 0.5
		if s > 0.0:
			tri(Vector3(-w * 0.5, 0.7 + h, z), Vector3(0, 0.7 + h + w * 0.55, z), Vector3(w * 0.5, 0.7 + h, z), PLASTER)
		else:
			tri(Vector3(w * 0.5, 0.7 + h, z), Vector3(0, 0.7 + h + w * 0.55, z), Vector3(-w * 0.5, 0.7 + h, z), PLASTER)
		for e: float in [-1.0, 1.0]:
			box(Vector3(e * w * 0.5, 0.6, z), Vector3(0.34, h + 0.2, 0.34), TIMBER)
		for k in floors:
			box(Vector3(0, 0.6 + 3.0 * (k + 1), z), Vector3(w + 0.1, 0.28, 0.2), TIMBER)
		box(Vector3(s * w * 0.5, 0.6 + h, 0), Vector3(0.2, 0.28, l + 0.1), TIMBER)
		# Fenster an den Längsseiten und oben im Giebel
		for k in floors:
			for i: float in [-0.27, 0.27]:
				_window(Vector3(s * w * 0.5, 1.7 + k * 3.0, i * l), PI * 0.5)
		_window(Vector3(0, 0.95 + h, z), 0.0)
	roof(Vector3(0, 0.7 + h, 0), w, w * 0.55, l, roof_col, 0.65)
	box(Vector3(0, 0.6, l * 0.5), Vector3(1.3, 2.2, 0.24), TIMBER)
	box(Vector3(0, -2.0, l * 0.5 + 0.7), Vector3(2.0, 2.4, 1.2), GREY)
	box(Vector3(w * 0.25, 1.0 + h, -l * 0.25), Vector3(0.9, w * 0.55 + 0.9, 0.9), GREY)
	return maxf(w, l) * 0.5


func _window(p: Vector3, yaw: float) -> void:
	box(p, Vector3(1.25, 1.35, 0.16), TIMBER, yaw)
	box(p + Vector3(0, 0.14, 0), Vector3(0.95, 1.05, 0.24), WINDOW, yaw)


## Wahrzeichen einer Stadt: runder Wachturm oder Windmühle, beide von weitem zu sehen
func landmark(mill: bool, roof_col: Color) -> void:
	if mill:
		cylinder(Vector3(0, -5, 0), 4.2, 3.9, 6.0, GREY, 14)
		cylinder(Vector3(0, 1, 0), 3.7, 2.6, 13.0, PLASTER, 14)
		cylinder(Vector3(0, 13.9, 0), 3.3, 0.0, 4.0, roof_col, 14)
		box(Vector3(0, 0.8, 3.6), Vector3(1.4, 2.4, 0.5), TIMBER)
		_window(Vector3(0, 7.0, 3.12), 0.0)
	else:
		cylinder(Vector3(0, -5, 0), 4.0, 3.2, 21.0, PALE, 14)
		cylinder(Vector3(0, 16, 0), 4.2, 4.2, 0.6, TIMBER, 14)
		for i in 7:
			var a := TAU * i / 7.0
			box(Vector3(cos(a) * 3.7, 16.6, sin(a) * 3.7), Vector3(0.35, 3.0, 0.35), TIMBER, -a)
		cylinder(Vector3(0, 16.6, 0), 1.1, 1.0, 1.4, WINDOW, 8)
		cylinder(Vector3(0, 19.4, 0), 5.0, 0.0, 5.0, roof_col, 14)


## Windmühlenflügel, drehen sich um die Z-Achse
func sails() -> void:
	box(Vector3(0, -0.4, 0), Vector3(0.8, 0.8, 1.0), TIMBER)
	for i in 4:
		at = Transform3D(Basis(Vector3.BACK, TAU * i / 4.0), Vector3.ZERO)
		box(Vector3(0, 0, 0.3), Vector3(0.26, 9.0, 0.2), TIMBER)
		quad(Vector3(0.12, 1.6, 0.35), Vector3(0.12, 8.8, 0.35), Vector3(1.9, 8.8, 0.35), Vector3(1.9, 1.6, 0.35), Color(0.97, 0.93, 0.84, PLAIN))
	at = Transform3D.IDENTITY


func well() -> void:
	cylinder(Vector3(0, -3, 0), 1.5, 1.5, 3.9, GREY, 12)
	cylinder(Vector3(0, 0.75, 0), 1.15, 1.15, 0.2, Color(0.22, 0.45, 0.60, PLAIN), 12)
	for s: float in [-1.0, 1.0]:
		box(Vector3(s * 1.4, 0, 0), Vector3(0.22, 3.0, 0.22), TIMBER)
	roof(Vector3(0, 2.8, 0), 3.0, 1.1, 2.2, Color(0.55, 0.36, 0.26, WOOD), 0.3)


# --- Ruinen ------------------------------------------------------------------------

func column(h: float, broken: bool) -> void:
	box(Vector3(0, -2.5, 0), Vector3(2.0, 3.1, 2.0), GREY)
	cylinder(Vector3(0, 0.6, 0), 0.72, 0.62, h, PALE, 10)
	if not broken:
		box(Vector3(0, 0.6 + h, 0), Vector3(1.9, 0.6, 1.9), GREY)


## Mauer mit ausgebrochener Oberkante
func wall(rng: RandomNumberGenerator, l: float, h: float, windows := true) -> void:
	var n := maxi(3, roundi(l / 1.6))
	var step := l / n
	var top := h
	for i in n:
		top = clampf(top + rng.randf_range(-1.5, 1.3), h * 0.18, h)
		var x := (i + 0.5) * step - l * 0.5
		if windows and i % 3 == 1 and top > 4.2:
			box(Vector3(x, -3, 0), Vector3(step, 4.4, 1.1), GREY)
			box(Vector3(x, 3.4, 0), Vector3(step, top - 3.4, 1.1), GREY)
		else:
			box(Vector3(x, -3, 0), Vector3(step, 3.0 + top, 1.1), GREY)


func arch(w: float, h: float) -> void:
	for s: float in [-1.0, 1.0]:
		box(Vector3(s * w * 0.5, -3, 0), Vector3(1.8, h + 3.0, 1.8), GREY)
		box(Vector3(s * w * 0.5, h, 0), Vector3(2.2, 0.5, 2.2), PALE)
	const N := 7
	for i in N:
		var a := PI * i / N
		var b := PI * (i + 1) / N
		var r := w * 0.5 - 0.9
		var o := w * 0.5 + 0.8
		var y := Vector3(0, h + 0.5, 0)
		var p := [Vector3(cos(a), sin(a), 0), Vector3(cos(b), sin(b), 0)]
		for z: float in [-0.8, 0.8]:
			var f := Vector3(0, 0, z)
			if z > 0.0:
				quad(y + p[0] * r + f, y + p[1] * r + f, y + p[1] * o + f, y + p[0] * o + f, GREY)
			else:
				quad(y + p[0] * o + f, y + p[1] * o + f, y + p[1] * r + f, y + p[0] * r + f, GREY)
		var d := Vector3(0, 0, 0.8)
		quad(y + p[0] * o - d, y + p[0] * o + d, y + p[1] * o + d, y + p[1] * o - d, GREY)
		quad(y + p[1] * r - d, y + p[1] * r + d, y + p[0] * r + d, y + p[0] * r - d, GREY)
