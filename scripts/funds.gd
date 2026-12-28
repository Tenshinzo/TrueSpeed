class_name Funds
extends PanelContainer
## Spenden für Highways, neben der Weltkarte: Strecke wählen, Balken je Ware, ein Klick gibt.

signal said(text: String)
signal given

const PLAN := Color(0.62, 0.80, 0.95)
const WORK := Color(1.0, 0.72, 0.28)
const GOODS: Array[StringName] = [Goods.STONE, Goods.ORE, Goods.GLASS, Goods.SHARD, Goods.COINS]

var pack: Pack
var world: World
var net: Net
var roads: Roads
var cities: Cities
var runner: Runner
var courier: Courier

var _box := VBoxContainer.new()
var _picked := 0
var _clock: Label


func _ready() -> void:
	set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	grow_horizontal = Control.GROW_DIRECTION_BEGIN
	grow_vertical = Control.GROW_DIRECTION_BOTH
	offset_right = -36
	offset_left = -36
	offset_top = 0
	offset_bottom = 0
	custom_minimum_size.x = 430
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0.09, 0.09, 0.19, 0.94)
	s.set_corner_radius_all(8)
	s.set_content_margin_all(20)
	add_theme_stylebox_override("panel", s)
	_box.add_theme_constant_override("separation", 8)
	add_child(_box)


func _process(_delta: float) -> void:
	if is_visible_in_tree() and _clock and world.road_state(_picked) == 2:
		_clock.text = _work_text()


func refresh() -> void:
	if not is_visible_in_tree():
		return
	for c in _box.get_children():
		_box.remove_child(c)
		c.queue_free()
	_clock = null
	_text("Highways", 30, Hud.PAPER)
	for i in Roads.LINKS.size():
		var state := world.road_state(i)
		var way := roads.links[i]
		var b := Button.new()
		b.text = "%s   %s" % [way.title, ["both cities need light", "%d%% paid" % roundi(_share(i) * 100.0), "being built", "open"][state]]
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.toggle_mode = true
		b.button_pressed = i == _picked
		b.add_theme_font_size_override("font_size", 19)
		b.add_theme_color_override("font_color", [Color(PLAN, 0.6), PLAN, WORK, Hud.CYAN][state])
		b.pressed.connect(func() -> void:
			_picked = i
			refresh())
		_box.add_child(b)
	_details()


## Anteil der Kosten, der schon da ist
func _share(i: int) -> float:
	var cost := world.road_cost(i)
	var sum := 0.0
	for g: StringName in cost:
		sum += minf(float(world.road_given(i, g)) / cost[g], 1.0)
	return sum / cost.size()


func _details() -> void:
	var way := roads.links[_picked]
	var state := world.road_state(_picked)
	_text("%s to %s, %d km" % [courier.town_name(way.from), courier.town_name(way.to), roundi(way.length() / 1000.0)], 21, Hud.PAPER)
	if state == 0:
		_text("A highway needs light at both ends. Light the Lighthouses of both cities first.", 17, Color(Hud.PAPER, 0.75))
		return
	if state == 3:
		_text("Built by %s\nMach 4, and the night can't get in." % world.data["way/" + way.id], 17, Color(Hud.PAPER, 0.75))
		return
	if state == 2:
		_clock = _text(_work_text(), 19, WORK)
		return
	var near := world.near_site(way.id, runner.up)
	var cost := world.road_cost(_picked)
	for g in GOODS:
		_row(way.id, g, world.road_given(_picked, g), cost[g], near)
	_text("Coins can be sent from anywhere. Hand in materials in any safe place or at the building site." if not near
		else "You can hand in materials from your bag here.", 15, Color(Hud.PAPER, 0.7))
	var cut := int(world.data.get("road/%s/cut" % way.id, 0))
	_text("Building parts brought here saved %d%% so far." % cut if cut else "Bring building parts from one city to the other and it gets cheaper. Ask at the job board.", 15, Color(Hud.PAPER, 0.7))
	var by := str(world.data.get("road/%s/by" % way.id, ""))
	if by:
		_text("Donors: " + by, 15, Hud.ONTO)


func _row(id: String, g: StringName, have: int, need: int, near: bool) -> void:
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 8)
	_box.add_child(line)
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 2)
	line.add_child(left)
	var color: Color = Hud.ONTO if g == Goods.COINS else Goods.info(g).color
	var l := Label.new()
	l.text = "%s  %d/%d" % ["Coins" if g == Goods.COINS else Goods.title(g), have, need]
	l.add_theme_font_size_override("font_size", 17)
	l.add_theme_color_override("font_color", color)
	left.add_child(l)
	var bar := ProgressBar.new()
	bar.max_value = need
	bar.value = have
	bar.show_percentage = false
	bar.custom_minimum_size.y = 9
	var fill := StyleBoxFlat.new()
	fill.bg_color = color
	fill.set_corner_radius_all(4)
	bar.add_theme_stylebox_override("fill", fill)
	left.add_child(bar)
	var open := need - have
	if g == Goods.COINS:
		for part: int in [100, open]:
			var n := mini(mini(part, open), courier.money)
			_button(line, "Give %d" % n, n > 0 and (part == 100 or n > 100), func() -> void:
				if courier.spend(n):
					_send(id, g, n))
		return
	var mine := mini(int(pack.bag.get(g, 0)), open)
	_button(line, "Bag %d" % mine, mine > 0 and near, func() -> void:
		var n := mini(mine, int(pack.bag.get(g, 0)))
		if n > 0:
			pack.use(g, n)
			_send(id, g, n))
	var stored := mini(world.stock(g), open)
	_button(line, "Storage %d" % stored, stored > 0 and world.trusted, func() -> void:
		world.act(&"fund", [id, g, stored], net.my_name)
		given.emit())


func _send(id: String, g: StringName, n: int) -> void:
	world.act(&"donate", [id, {g: n}], net.my_name)
	given.emit()


func _work_text() -> String:
	var left := float(world.data.get("build/" + roads.links[_picked].id, 0.0)) - world.clock
	return "Everything is paid. Opens in %s" % CourierUi.clock(maxf(left, 0.0))


func _text(text: String, size: int, c: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", c)
	_box.add_child(l)
	return l


func _button(line: Control, text: String, on: bool, action: Callable) -> void:
	var b := Button.new()
	b.text = text
	b.disabled = not on
	b.custom_minimum_size.x = 84
	b.add_theme_font_size_override("font_size", 15)
	b.pressed.connect(action)
	line.add_child(b)


## Strecken auf dem Globus: gebaute kräftig, geplante blass, die gewählte breiter
func draw_ways(on: Control, line: Callable) -> void:
	for i in roads.links.size():
		var state := world.road_state(i)
		var c: Color = [Color(PLAN, 0.28), Color(PLAN, 0.6), WORK, Hud.CYAN][state]
		var wide := 5.0 if i == _picked else 3.0
		line.call(roads.links[i].trace(), 1, Color(Hud.INK, c.a), wide + 4.0)
		line.call(roads.links[i].trace(), 1, c, wide)
