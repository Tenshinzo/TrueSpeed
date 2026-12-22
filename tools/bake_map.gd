extends SceneTree
## Zeichnet die Weltkarte neu. Nötig, wenn sich die Form des Planeten ändert:
## godot --headless --path . -s tools/bake_map.gd

const W := 2048
const H := 1024
var _planet: Planet
var _rows: Array = []


func _initialize() -> void:
	_planet = Planet.new()
	_rows.resize(H)
	var id := WorkerThreadPool.add_group_task(_row, H)
	WorkerThreadPool.wait_for_group_task_completion(id)
	var data := PackedByteArray()
	for r: PackedByteArray in _rows:
		data.append_array(r)
	Image.create_from_data(W, H, false, Image.FORMAT_RGB8, data).save_webp("res://assets/planet_map.webp", true, 0.92)
	_planet.free()
	print("Karte gespeichert")
	quit()


func _row(y: int) -> void:
	var out := PackedByteArray()
	out.resize(W * 3)
	var lat := (0.5 - (y + 0.5) / H) * PI
	for x in W:
		var lon := ((x + 0.5) / W - 0.5) * TAU
		var q := Vector3(cos(lon) * cos(lat), sin(lat), -sin(lon) * cos(lat)) * Planet.RADIUS
		var h := _planet.height(q)
		var c: Color
		if h < 0.0:
			c = Color(0.36, 0.68, 0.70).lerp(Color(0.13, 0.36, 0.52), clampf(-h / 60.0, 0.0, 1.0))
		else:
			c = Planet.grass_color(_planet.biome(q)).lerp(Color(0.93, 0.75, 0.48), smoothstep(0.35, 0.65, _planet.desert(q))).lerp(Color(0.9, 0.82, 0.6), 1.0 - smoothstep(3.0, 9.0, h))
			c = c.lerp(Color(0.60, 0.51, 0.47), smoothstep(230.0, 340.0, h))
			c = c.lerp(Color(0.94, 0.96, 1.0), smoothstep(380.0, 450.0, h + smoothstep(0.82, 0.97, absf(sin(lat))) * 420.0))
			var e := q + Vector3(60, 60, 0)
			c = c * clampf(1.0 + (h - _planet.height(e)) * 0.012, 0.75, 1.25)
		out[x * 3] = int(clampf(c.r, 0.0, 1.0) * 255.0)
		out[x * 3 + 1] = int(clampf(c.g, 0.0, 1.0) * 255.0)
		out[x * 3 + 2] = int(clampf(c.b, 0.0, 1.0) * 255.0)
	_rows[y] = out
