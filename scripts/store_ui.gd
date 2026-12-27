class_name StoreUi
extends RefCounted
## Fenster für Lager und Werkstatt, gezeichnet in den Rahmen von CourierUi.

const COLUMNS := 8

var ui: CourierUi
var pack: Pack
var world: World
var net: Net
var cities: Cities
var runner: Runner
var _jobs: Array[Label] = []


func near_shop() -> bool:
	return runner.up.distance_to(cities.workshop) * Planet.RADIUS < 13.0 and runner.speed < Courier.CALM and runner.height_above() < 4.0


## Am hellen Ort alles aus der Tasche einlagern. Werkzeug behält man.
func store_all() -> void:
	var load := pack.take_all(true)
	if load:
		world.act(&"store", [load], net.my_name)


func show(at_base: bool) -> void:
	ui._clear("Workshop" if at_base else "Storage", "Everything here belongs to this world and never gets lost." if world.trusted
		else "You're a guest here: you can add materials. Taking and building is for friends of the host.")
	_jobs.clear()
	var grid := GridContainer.new()
	grid.columns = COLUMNS
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	ui._box.add_child(grid)
	for g: StringName in Goods.RAW.keys() + Goods.MADE.keys():
		var n := world.stock(g)
		if n > 0 or Goods.RAW.has(g):
			_tile(grid, g, n)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	ui._box.add_child(row)
	var mine := 0
	for g: StringName in pack.bag:
		if not g in Goods.TOOLS:
			mine += pack.bag[g]
	var put := ui._button(row, "Store your materials (%d)" % mine if mine else "Your bag holds no materials", store_all)
	put.disabled = mine == 0
	put.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if at_base:
		_recipes()
	var leave := ui._button(ui._box, "Close", ui.close)
	(leave if put.disabled else put).grab_focus.call_deferred()


func _tile(grid: Container, g: StringName, n: int) -> void:
	var info := Goods.info(g)
	var b := Button.new()
	b.custom_minimum_size = Vector2(123, 46)
	b.text = "%s  %d" % [info.name, n]
	b.add_theme_font_size_override("font_size", 15)
	b.clip_text = true
	b.add_theme_color_override("font_color", info.color)
	b.add_theme_color_override("font_disabled_color", Color(info.color, 0.55))
	# Aus dem Lager nimmt man nur, was man am Körper trägt oder verbraucht.
	var useful := g in Goods.TOOLS or g in Goods.GEAR
	b.disabled = n == 0 or not useful or not world.trusted or pack.gear.has(g)
	b.tooltip_text = info.get("hint", "") + (". Click to take one" if useful else "")
	b.pressed.connect(func() -> void:
		if g in Goods.TOOLS and pack.room() <= 0:
			ui.said.emit("Your bag is full")
			return
		world.act(&"take", [g, 1], net.my_name))
	grid.add_child(b)


func _recipes() -> void:
	for j in world.jobs():
		_jobs.append(ui._text(ui._box, "", 21, Hud.ONTO))
	tick()
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 8)
	ui._box.add_child(grid)
	for id: StringName in Goods.RECIPES:
		var r: Dictionary = Goods.RECIPES[id]
		var block := world.craft_block(id)
		var frame := PanelContainer.new()
		var s := StyleBoxFlat.new()
		s.bg_color = Color(0.13, 0.12, 0.24, 0.96)
		s.set_corner_radius_all(6)
		s.set_content_margin_all(10)
		frame.add_theme_stylebox_override("panel", s)
		frame.custom_minimum_size.x = 524
		grid.add_child(frame)
		var line := HBoxContainer.new()
		frame.add_child(line)
		var left := VBoxContainer.new()
		left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		left.add_theme_constant_override("separation", 0)
		line.add_child(left)
		ui._text(left, Goods.recipe_title(id), 21)
		var hint: String = r.get("hint", Goods.info(r.gives).get("hint", "For lamps and highways"))
		ui._text(left, hint, 15, Color(Hud.PAPER, 0.7))
		var costs := HBoxContainer.new()
		costs.add_theme_constant_override("separation", 12)
		left.add_child(costs)
		for g: StringName in r.cost:
			ui._text(costs, "%s %d/%d" % [Goods.title(g), world.stock(g), r.cost[g]], 15, CourierUi.GOOD if world.stock(g) >= r.cost[g] else Color(1.0, 0.55, 0.48))
		var b := ui._button(line, "Make  %s" % CourierUi.clock(r.time) if block == "" else block, func() -> void: world.act(&"craft", [id], net.my_name))
		b.disabled = block != ""
		b.custom_minimum_size = Vector2(178, 44)
		b.add_theme_font_size_override("font_size", 16 if block else 19)
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


## Restzeiten laufen im offenen Fenster weiter.
func tick() -> void:
	var list := world.jobs()
	for i in mini(_jobs.size(), list.size()):
		_jobs[i].text = "Making %s, ready in %s" % [Goods.recipe_title(list[i].recipe), CourierUi.clock(maxf(list[i].ends - world.clock, 0.0))]
