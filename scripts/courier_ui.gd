class_name CourierUi
extends Control
## Oben rechts Geld und Pakete, dazu Auftragsbrett, Ankunft und Inventar.

signal toggled(on: bool)                   ## Ein Fenster ging auf oder zu

const CARD := Vector2(380.0, 92.0)
const GOOD := Color(0.55, 0.92, 0.55)

var courier: Courier
var panel_open := false

var _strip := Control.new()
var _prompt := Label.new()
var _back := ColorRect.new()
var _box := VBoxContainer.new()
var _town := -1                            ## Stadt des offenen Auftragsbretts, -1 = Inventar
var _flash := {}                           ## Paket -> Restzeit des roten Blitzes
var _shown_money := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_strip.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_strip.draw.connect(_draw_strip)
	add_child(_strip)

	_prompt.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_prompt.offset_left = -500
	_prompt.offset_right = 500
	_prompt.offset_top = -262
	_prompt.offset_bottom = -210
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style(_prompt, 34, Hud.ONTO)
	add_child(_prompt)

	_back.color = Color(0.07, 0.08, 0.18, 0.80)
	_back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_back.visible = false
	add_child(_back)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_back.add_child(center)
	_box.custom_minimum_size.x = 1060
	_box.add_theme_constant_override("separation", 16)
	center.add_child(_box)

	_shown_money = courier.money
	courier.parcel_hurt.connect(func(o: Dictionary, _why: String) -> void: _flash[o.id] = 0.8)


func update(delta: float) -> void:
	_shown_money = move_toward(_shown_money, courier.money, maxf(absf(courier.money - _shown_money) * 4.0, 30.0) * delta)
	for id: int in _flash.keys():
		_flash[id] -= delta
		if _flash[id] <= 0.0:
			_flash.erase(id)
	_strip.visible = not panel_open
	_strip.queue_redraw()
	_prompt.visible = courier.here >= 0 and not panel_open
	if _prompt.visible:
		var due := courier.due(courier.here).size()
		_prompt.text = "G  " + ("PAKET ABGEBEN" if due == 1 else "%d PAKETE ABGEBEN" % due if due else "AUFTRÄGE ANSEHEN")
	# Wer weiterrollt, lässt das Brett stehen.
	if panel_open and _town >= 0 and courier.distance_to(_town) > 60.0:
		close()


## Taste G
func interact() -> void:
	if courier.here < 0:
		return
	courier.runner.move_input = Vector2.ZERO
	var town := courier.here
	var got := courier.deliver(town)
	_open(town)
	if got:
		_show_arrival(town, got)
	else:
		_show_board(town)


## Taste I
func toggle_inventory() -> void:
	if panel_open:
		close()
		return
	_open(-1)
	_show_inventory()
	courier.opened_inventory.emit()


func close() -> void:
	if not panel_open:
		return
	panel_open = false
	_back.visible = false
	toggled.emit(false)


func _open(town: int) -> void:
	_town = town
	panel_open = true
	_back.visible = true
	toggled.emit(true)


# --- Oben rechts ---------------------------------------------------------------------

func _draw_strip() -> void:
	var font := _strip.get_theme_default_font()
	_write(font, Vector2(-CARD.x - 32.0, 64.0), "%s Taler" % Hud._thousands(roundi(_shown_money)), 30, Hud.ONTO, CARD.x, HORIZONTAL_ALIGNMENT_RIGHT)
	var y := 84.0
	for i in courier.parcels.size():
		_draw_card(font, Vector2(-CARD.x - 32.0, y), courier.parcels[i], i == courier.target)
		y += CARD.y + 10.0


func _draw_card(font: Font, p: Vector2, o: Dictionary, aimed: bool) -> void:
	var hurt: float = _flash.get(o.id, 0.0)
	_strip.draw_rect(Rect2(p, CARD), Color(Hud.INK, 0.66).lerp(Color(0.75, 0.12, 0.2, 0.85), clampf(hurt, 0.0, 1.0)))
	_strip.draw_rect(Rect2(p, Vector2(7.0, CARD.y)), o.color)
	if aimed:
		_strip.draw_rect(Rect2(p, CARD), Hud.GOAL, false, 3.0)
	var x := p.x + 20.0
	var wide := CARD.x - 34.0
	_write(font, Vector2(x, p.y + 27.0), o.name, 21, Hud.PAPER, wide - 74.0)
	_write(font, Vector2(x, p.y + 27.0), "%d %%" % roundi(o.state), 21, state_color(o.state), wide, HORIZONTAL_ALIGNMENT_RIGHT)
	var way := courier.distance_to(o.to)
	_write(font, Vector2(x, p.y + 53.0), "%s, %s" % [courier.town_name(o.to), distance_text(way)], 19, Hud.GOAL.lightened(0.45), wide)
	if o.limit > 0.0:
		var left: float = o.limit - o.time
		_write(font, Vector2(x, p.y + 53.0), clock(left) if left > 0.0 else "zu spät", 19, Hud.ACCENT.lightened(0.3) if left < 20.0 else Hud.PAPER, wide, HORIZONTAL_ALIGNMENT_RIGHT)
	var tags := PackedStringArray()
	for t: StringName in o.traits:
		if t != Orders.EXPRESS:
			tags.append(Orders.TRAITS[t].name)
	_write(font, Vector2(x, p.y + 77.0), "  ".join(tags) if tags else "Keine Besonderheiten" if o.limit <= 0.0 else "Express", 16, Color(Hud.PAPER, 0.8), wide)


func _write(font: Font, p: Vector2, text: String, size: int, c: Color, width: float, align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	_strip.draw_string_outline(font, p, text, align, width, size, 7, Hud.INK)
	_strip.draw_string(font, p, text, align, width, size, c)


static func state_color(v: float) -> Color:
	return GOOD if v >= 90.0 else (Hud.ONTO if v >= 70.0 else Color(1.0, 0.5, 0.42))


static func distance_text(m: float) -> String:
	return "%d m" % (roundi(m / 10.0) * 10) if m < 1000.0 else ("%.1f km" % (m / 1000.0)).replace(".", ",")


static func clock(s: float) -> String:
	return "%d:%02d" % [ceili(s) / 60, ceili(s) % 60]


# --- Fenster -----------------------------------------------------------------------

func _clear(title: String, line: String) -> void:
	for c in _box.get_children():
		_box.remove_child(c)
		c.queue_free()
	var head := HBoxContainer.new()
	_box.add_child(head)
	_text(head, title, 42).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_text(head, "%s Taler" % Hud._thousands(courier.money), 30, Hud.ONTO).size_flags_vertical = Control.SIZE_SHRINK_END
	if line:
		_text(_box, line, 22, Color(Hud.PAPER, 0.85))


func _show_board(town: int) -> void:
	var who := Giver.person(town)
	_clear("%s in %s" % [who.name, courier.town_name(town)], "„%s“" % who.spruch)
	var full := courier.parcels.size() >= Courier.SLOTS
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	_box.add_child(row)
	var first: Button
	var all := courier.offers(town)
	for i in all.size():
		var o: Dictionary = all[i]
		var card := _card(row, o)
		_text(card, "nach %s, %s" % [courier.town_name(o.to), distance_text(o.meters)], 20, Hud.GOAL.lightened(0.45))
		_traits(card, o)
		var gap := Control.new()
		gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
		card.add_child(gap)
		if o.limit > 0.0:
			_text(card, "Zeit: %s Minuten" % clock(o.limit), 20, Orders.TRAITS[Orders.EXPRESS].color)
		_text(card, "%d Taler" % o.pay, 28, Hud.ONTO)
		var b := _button(card, "Annehmen", func() -> void:
			if courier.accept(town, i):
				close())
		b.disabled = full
		if not first:
			first = b
	var foot := _text(_box, "Du trägst %d von %d Paketen.%s" % [courier.parcels.size(), Courier.SLOTS, " Liefere erst eins ab." if full else ""], 20, Color(Hud.PAPER, 0.75))
	foot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var leave := _button(_box, "Weiterfahren", close)
	(leave if full else first).grab_focus()


func _show_arrival(town: int, got: Array[Dictionary]) -> void:
	_clear("Angekommen in " + courier.town_name(town), "")
	for r in got:
		var o: Dictionary = r.order
		var card := _card(_box, o, false)
		_text(card, "„%s“" % (o.dank if o.state >= 75.0 else "Na ja. Es ist da, und das zählt."), 22, Color(Hud.PAPER, 0.9))
		_line(card, "Zustand", "%d %%" % roundi(o.state), state_color(o.state))
		_line(card, "Fahrzeit", clock(o.time) + (" von %s" % clock(o.limit) if o.limit > 0.0 else ""), Hud.PAPER)
		if Orders.late(o):
			_line(card, "Zu spät", "Lohn auf %d %%" % roundi(Orders.LATE_PAY * 100.0), Hud.ACCENT.lightened(0.3))
		if o.jumped:
			_line(card, "Unterwegs gesprungen", "Lohn auf %d %%" % roundi(Orders.JUMP_PAY * 100.0), Hud.ACCENT.lightened(0.3))
		_line(card, "Lohn", "+%d Taler" % r.pay, Hud.ONTO)
	_button(_box, "Neue Aufträge ansehen", func() -> void: _show_board(town)).grab_focus()
	_button(_box, "Weiterfahren", close)


func _show_inventory() -> void:
	_clear("Inventar", "%d Pakete abgeliefert" % courier.done if courier.done != 1 else "1 Paket abgeliefert")
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	_box.add_child(row)
	for i in Courier.SLOTS:
		if i >= courier.parcels.size():
			var empty := _frame(row, Color(Hud.PAPER, 0.25))
			var l := _text(empty, "Leer", 22, Color(Hud.PAPER, 0.4))
			l.size_flags_vertical = Control.SIZE_EXPAND_FILL
			l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			continue
		var o := courier.parcels[i]
		var card := _card(row, o)
		_text(card, "nach %s, noch %s" % [courier.town_name(o.to), distance_text(courier.distance_to(o.to))], 20, Hud.GOAL.lightened(0.45))
		_traits(card, o)
		var gap := Control.new()
		gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
		card.add_child(gap)
		_line(card, "Zustand", "%d %%" % roundi(o.state), state_color(o.state))
		_line(card, "Lohn", "%d Taler" % Orders.payout(o), Hud.ONTO)
		var aim := _button(card, "Ziel auf der Karte" if i == courier.target else "Als Ziel setzen", func() -> void:
			courier.aim_at(i)
			_show_inventory())
		aim.disabled = i == courier.target
		_button(card, "Zurückgeben", func() -> void:
			courier.drop(i)
			_show_inventory())
	_button(_box, "Schließen", close).grab_focus()


# --- Bausteine -----------------------------------------------------------------------

func _card(parent: Container, o: Dictionary, tall := true) -> VBoxContainer:
	var box := _frame(parent, o.color, tall)
	var name_label := _text(box, o.name, 25)
	name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return box


func _frame(parent: Container, edge: Color, tall := true) -> VBoxContainer:
	var frame := PanelContainer.new()
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0.13, 0.12, 0.24, 0.96)
	s.border_color = edge
	s.border_width_top = 8
	s.set_corner_radius_all(8)
	s.set_content_margin_all(20)
	frame.add_theme_stylebox_override("panel", s)
	frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	frame.custom_minimum_size = Vector2(342, 430) if tall else Vector2.ZERO
	parent.add_child(frame)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	frame.add_child(box)
	return box


func _traits(box: Container, o: Dictionary) -> void:
	if o.traits.is_empty():
		_text(box, "Keine Besonderheiten", 20, Color(Hud.PAPER, 0.7))
	for t: StringName in o.traits:
		_text(box, Orders.TRAITS[t].name, 20, Orders.TRAITS[t].color)
		var hint := _text(box, Orders.TRAITS[t].hint, 16, Color(Hud.PAPER, 0.75))
		hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text(box, "%d kg" % o.kg, 18, Color(Hud.PAPER, 0.6))


func _line(box: Container, left: String, right: String, c: Color) -> void:
	var row := HBoxContainer.new()
	box.add_child(row)
	_text(row, left, 20, Color(Hud.PAPER, 0.8)).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_text(row, right, 20, c)


func _text(box: Container, text: String, size: int, c := Hud.PAPER) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", c)
	box.add_child(l)
	return l


func _button(box: Container, text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size.y = 46
	b.add_theme_font_size_override("font_size", 21)
	b.pressed.connect(action)
	box.add_child(b)
	return b


func _style(l: Label, size: int, c: Color) -> void:
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", c)
	l.add_theme_color_override("font_outline_color", Hud.INK)
	l.add_theme_constant_override("outline_size", 10)
