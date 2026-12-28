class_name CourierUi
extends Control
## Oben rechts Geld und Pakete, dazu Auftragsbrett, Ankunft und Inventar.

signal tool_used(good: StringName)
signal said(text: String)
signal toggled(on: bool)                   ## Ein Fenster ging auf oder zu

const CARD := Vector2(380.0, 92.0)
const GOOD := Color(0.55, 0.92, 0.55)

var courier: Courier
var panel_open := false
var store := StoreUi.new()                 ## Lager und Werkstatt
var pack: Pack
var finds: Finds
var relics: Relics
var journal: Journal
var net: Net
var team: Team
var tour: Tour
var funds: Funds
var master_done := Callable()              ## hat der Spieler die Meisterprüfung geschafft?
var fade_time := Callable()                ## Sekunden bis zur Nacht am Ort des Runners

signal told(text: String, town: int)       ## jemand erzählt, dazu gehören Silbentöne

var _strip := Control.new()
var _prompt := Label.new()
var _back := ColorRect.new()
var _box := VBoxContainer.new()
var _page := &""                           ## offenes Fenster: board, inventory, shop, storage
var _town := -1                            ## Stadt des offenen Auftragsbretts, -1 = Inventar
var _flash := {}                           ## Paket -> Restzeit des roten Blitzes
var _shown_money := 0.0
var _stale := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Über das ganze Bild, siehe Hud._dash
	_strip.set_anchors_preset(Control.PRESET_FULL_RECT)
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
	var shop := store.near_shop()
	_prompt.visible = (courier.here >= 0 or shop or finds.here != null or relics.here >= 0 or team.relay >= 0 or tour.here) and not panel_open
	if panel_open and _page == &"shop":
		store.tick()
	if _prompt.visible and team.relay >= 0:
		_prompt.text = "G  PASS THE PACKAGE TO %s" % str(net.players[team.relay].name).to_upper()
	elif _prompt.visible and courier.here < 0 and tour.here:
		_prompt.text = "G  START THE WORLD ROUND" + ("    Best %s" % Trial.clock(tour.best) if tour.best > 0.0 else "")
	elif _prompt.visible and courier.here < 0:
		_prompt.text = "G  WORKSHOP" if shop else "G  READ THE STONE" if relics.here >= 0 else "G  TAKE %s" % Goods.title(finds.here.good).to_upper()
	elif _prompt.visible:
		var due := courier.due(courier.here).size()
		_prompt.text = "G  " + ("DELIVER PACKAGE" if due == 1 else "DELIVER %d PACKAGES" % due if due else "SEE JOBS")
	# Wer weiterrollt, lässt das Brett stehen.
	if panel_open and _town >= 0 and courier.distance_to(_town) > 60.0:
		close()


## Taste G
func interact() -> void:
	if team.relay >= 0:
		team.pass_parcel()
		return
	if courier.here < 0 and tour.here:
		tour.start()
		return
	if courier.here < 0:
		if store.near_shop():
			courier.runner.move_input = Vector2.ZERO
			store.store_all()
			_open(-1)
			_page = &"shop"
			store.show(true)
		elif relics.here >= 0:
			_show_relic(relics.here)
		elif finds.here:
			finds.take(finds.here)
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
	_page = &"inventory"
	_show_inventory()
	courier.opened_inventory.emit()


func close() -> void:
	if not panel_open:
		return
	panel_open = false
	_back.visible = false
	toggled.emit(false)


## Weltdaten haben sich geändert, während ein Fenster offen ist
func refresh() -> void:
	if panel_open and _page in [&"shop", &"storage"] and not _stale:
		_stale = true
		(func() -> void:
			_stale = false
			if panel_open and _page in [&"shop", &"storage"]:
				store.show(_page == &"shop")).call_deferred()


func _open(town: int) -> void:
	_page = &"board"
	_town = town
	panel_open = true
	_back.visible = true
	toggled.emit(true)


# --- Oben rechts ---------------------------------------------------------------------

func show_strip(on: bool) -> void:
	_strip.visible = on


func _draw_strip() -> void:
	# Alles hier ist von der oberen rechten Ecke aus gemessen.
	_strip.draw_set_transform(Vector2(_strip.size.x, 0.0))
	var font := _strip.get_theme_default_font()
	_write(font, Vector2(-CARD.x - 32.0, 64.0), "%s Coins" % Hud._thousands(roundi(_shown_money)), 30, Hud.ONTO, CARD.x, HORIZONTAL_ALIGNMENT_RIGHT)
	var y := 84.0
	var n := pack.count()
	if n > 0:
		_write(font, Vector2(-CARD.x - 32.0, 98.0), "Bag %d/%d" % [n, n + pack.room()], 21, Hud.PAPER if pack.room() > 0 else Hud.ACCENT.lightened(0.3), CARD.x, HORIZONTAL_ALIGNMENT_RIGHT)
		y = 112.0
		var x := -32.0
		for g: StringName in pack.bag:
			var text := "%s %d" % [Goods.title(g), pack.bag[g]]
			var key := Goods.TOOLS.find(g)
			if key >= 0:
				text = "[%d] %s" % [key + 1, text]
			var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x + 16.0
			if x - w < -CARD.x - 60.0:
				x = -32.0
				y += 25.0
			x -= w
			_write(font, Vector2(x + 16.0, y + 14.0), text, 18, Goods.info(g).color, w)
		y += 30.0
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
	_write(font, Vector2(x, p.y + 27.0), "%d%%" % roundi(o.state), 21, state_color(o.state), wide, HORIZONTAL_ALIGNMENT_RIGHT)
	var way := courier.distance_to(o.to)
	_write(font, Vector2(x, p.y + 53.0), "%s, %s" % [courier.town_name(o.to), distance_text(way)], 19, Hud.GOAL.lightened(0.45), wide)
	if o.limit > 0.0:
		var left: float = o.limit - o.time
		_write(font, Vector2(x, p.y + 53.0), clock(left) if left > 0.0 else "too late", 19, Hud.ACCENT.lightened(0.3) if left < 20.0 else Hud.PAPER, wide, HORIZONTAL_ALIGNMENT_RIGHT)
	var tags := PackedStringArray()
	for t: StringName in o.traits:
		if t != Orders.EXPRESS:
			tags.append(Orders.TRAITS[t].name)
	_write(font, Vector2(x, p.y + 77.0), "  ".join(tags) if tags else "Nothing special" if o.limit <= 0.0 else "Express", 16, Color(Hud.PAPER, 0.8), wide)


func _write(font: Font, p: Vector2, text: String, size: int, c: Color, width: float, align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	_strip.draw_string_outline(font, p, text, align, width, size, 7, Hud.INK)
	_strip.draw_string(font, p, text, align, width, size, c)


static func state_color(v: float) -> Color:
	return GOOD if v >= 90.0 else (Hud.ONTO if v >= 70.0 else Color(1.0, 0.5, 0.42))


static func distance_text(m: float) -> String:
	return "%d m" % (roundi(m / 10.0) * 10) if m < 1000.0 else ("%.1f km" % (m / 1000.0))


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
	_text(head, "%s Coins" % Hud._thousands(courier.money), 30, Hud.ONTO).size_flags_vertical = Control.SIZE_SHRINK_END
	if line:
		_text(_box, line, 22, Color(Hud.PAPER, 0.85))


func _show_board(town: int) -> void:
	var who := Giver.person(town)
	_clear("%s in %s" % [who.name, courier.town_name(town)], "“%s”" % _greeting(town, who.spruch))
	var full := courier.parcels.size() >= Courier.SLOTS
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	_box.add_child(row)
	var first: Button
	var all := courier.offers(town)
	for i in all.size():
		var o: Dictionary = all[i]
		var card := _card(row, o)
		_text(card, "to %s, %s" % [courier.town_name(o.to), distance_text(o.meters)], 20, Hud.GOAL.lightened(0.45))
		_traits(card, o)
		var gap := Control.new()
		gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
		card.add_child(gap)
		if o.limit > 0.0:
			_text(card, "Time: %s minutes" % clock(o.limit), 20, Orders.TRAITS[Orders.EXPRESS].color)
		_text(card, "%d Coins" % o.pay, 28, Hud.ONTO)
		if o.get("count", 0) > 0:
			_text(card, "+ %d %s" % [o.count, Goods.title(o.good)], 20, Goods.info(o.good).color)
		var b := _button(card, "Accept", func() -> void:
			if courier.accept(town, i):
				close())
		b.disabled = full
		if not first:
			first = b
	var foot := _text(_box, "You are carrying %d of %d packages.%s" % [courier.parcels.size(), Courier.SLOTS, " Deliver one first." if full else ""], 20, Color(Hud.PAPER, 0.75))
	foot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if courier.lit(town):
		_button(_box, "Open storage", func() -> void:
			_page = &"storage"
			store.show(false))
	_haul_buttons(town)
	var more := HBoxContainer.new()
	more.add_theme_constant_override("separation", 12)
	_box.add_child(more)
	var talk := _button(more, "Listen to a story" if journal.next_tale(town) else "No new stories here", _show_tale.bind(town))
	talk.disabled = journal.next_tale(town) == ""
	talk.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_button(more, "Hats and faces", _show_hats.bind(town)).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if master_done.is_valid() and master_done.call():
		_button(more, "Boards", _show_boards.bind(town)).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var leave := _button(_box, "Keep riding", close)
	(leave if full else first).grab_focus()


## Bauteile für Highways, die von hier ausgehen und noch Geld brauchen
func _haul_buttons(town: int) -> void:
	for i in Roads.LINKS.size():
		var l: Dictionary = Roads.LINKS[i]
		if funds.world.road_state(i) != 1 or town not in [l.from, l.to]:
			continue
		var to: int = l.to if town == l.from else l.from
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		_box.add_child(row)
		var small := _button(row, "Building part to %s  (%s -%d%%)" % [courier.town_name(to), l.title, World.SMALL_CUT], func() -> void:
			if courier.haul(l.id, l.title, town, to, false):
				close())
		var mate := team.helper()
		var big := _button(row, "Big girder, carried by two  (-%d%%)" % World.BIG_CUT if mate >= 0 else "Big girder: needs a friend next to you", func() -> void:
			if courier.haul(l.id, l.title, town, to, true):
				team.lift(mate)
				close())
		var full := courier.parcels.size() >= Courier.SLOTS or courier.parcels.any(func(o: Dictionary) -> bool: return o.has("haul"))
		small.disabled = full
		big.disabled = full or mate < 0
		for b: Button in [small, big]:
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL


func _show_arrival(town: int, got: Array[Dictionary]) -> void:
	_clear("Arrived in " + courier.town_name(town), "")
	for r in got:
		var o: Dictionary = r.order
		var card := _card(_box, o, false)
		_text(card, "“%s”" % (o.dank if o.state >= 75.0 else "Oh well. It's here, and that's what counts."), 22, Color(Hud.PAPER, 0.9))
		_line(card, "Condition", "%d%%" % roundi(o.state), state_color(o.state))
		_line(card, "Travel time", clock(o.time) + (" of %s" % clock(o.limit) if o.limit > 0.0 else ""), Hud.PAPER)
		if Orders.late(o):
			_line(card, "Too late", "Pay cut to %d%%" % roundi(Orders.LATE_PAY * 100.0), Hud.ACCENT.lightened(0.3))
		if o.jumped:
			_line(card, "Jumped on the way", "Pay cut to %d%%" % roundi(Orders.JUMP_PAY * 100.0), Hud.ACCENT.lightened(0.3))
		_line(card, "Pay", "+%d Coins" % r.pay, Hud.ONTO)
		if o.get("count", 0) > 0:
			_line(card, "Material", "+%d %s" % [o.count, Goods.title(o.good)], Goods.info(o.good).color)
	_button(_box, "See new jobs", func() -> void: _show_board(town)).grab_focus()
	_button(_box, "Keep riding", close)


func _show_inventory() -> void:
	_clear("Inventory", "%d packages delivered" % courier.done if courier.done != 1 else "1 package delivered")
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	_box.add_child(row)
	for i in Courier.SLOTS:
		if i >= courier.parcels.size():
			var empty := _frame(row, Color(Hud.PAPER, 0.25))
			var l := _text(empty, "Empty", 22, Color(Hud.PAPER, 0.4))
			l.size_flags_vertical = Control.SIZE_EXPAND_FILL
			l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			continue
		var o := courier.parcels[i]
		var card := _card(row, o)
		_text(card, "to %s, %s to go" % [courier.town_name(o.to), distance_text(courier.distance_to(o.to))], 20, Hud.GOAL.lightened(0.45))
		_traits(card, o)
		var gap := Control.new()
		gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
		card.add_child(gap)
		_line(card, "Condition", "%d%%" % roundi(o.state), state_color(o.state))
		_line(card, "Pay", "%d Coins" % Orders.payout(o), Hud.ONTO)
		var aim := _button(card, "Shown on the map" if i == courier.target else "Set as target", func() -> void:
			courier.aim_at(i)
			_show_inventory())
		aim.disabled = i == courier.target
		_button(card, "Give back", func() -> void:
			courier.drop(i)
			_show_inventory())
	var gear := PackedStringArray()
	for g in Goods.GEAR:
		if pack.gear.has(g):
			gear.append(Goods.title(g))
	_text(_box, "Gear: " + (", ".join(gear) if gear else "nothing yet, the workshop at the base makes some"), 20, Color(Hud.PAPER, 0.85))
	var tools := HBoxContainer.new()
	tools.add_theme_constant_override("separation", 12)
	_box.add_child(tools)
	for i in Goods.TOOLS.size():
		var g := Goods.TOOLS[i]
		if pack.has(g):
			_button(tools, "%s (%d), key %d" % [Goods.title(g), pack.has(g), i + 1], func() -> void:
				close()
				tool_used.emit(g)).tooltip_text = Goods.info(g).hint
	_button(_box, "Logbook  %d / %d" % [journal.tales.size(), Tales.total()], show_logbook)
	_button(_box, "Close", close).grab_focus()


# --- Geschichten und Hüte ---------------------------------------------------------------

## Begrüßung, die zur Lage passt: Nacht, Leuchtturm, Hut, sonst der übliche Spruch
func _greeting(town: int, usual: String) -> String:
	var k := courier.done + town
	var left: float = fade_time.call() if fade_time.is_valid() else INF
	if left < 150.0 and not courier.lit(town):
		return Tales.NIGHT[k % Tales.NIGHT.size()]
	if journal.hat >= 0 and journal.hat != town and journal.hat < Tales.TOWNS.size() and k % 2 == 0:
		return Tales.HATS[k % Tales.HATS.size()] % courier.town_name(journal.hat)
	if courier.lit(town) and k % 3 > 0:
		return Tales.LIT[k % Tales.LIT.size()]
	return usual


func _show_tale(town: int) -> void:
	var id := journal.next_tale(town)
	if id == "":
		return
	var text := Tales.text(id, courier.country)
	_clear(Giver.person(town).name, "")
	_story(text)
	journal.learn(id)
	net.share_tale(id)
	told.emit(text, town)
	_button(_box, "Back", _show_board.bind(town)).grab_focus()


func _show_relic(k: int) -> void:
	_open(-1)
	_page = &"tale"
	_clear("An old stone", "")
	var id := Tales.RUIN % k
	_story(Tales.text(id, courier.country))
	if journal.learn(id):
		net.share_tale(id)
	_button(_box, "Close", close).grab_focus()


func _story(text: String) -> void:
	var card := _frame(_box, Hud.ONTO, false)
	var l := _text(card, text, 28)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(900, 130)
	_text(card, "Added to your logbook", 18, Color(Hud.PAPER, 0.6))


## Alles Gehörte, nach Orten sortiert
func show_logbook() -> void:
	_page = &"logbook"
	_clear("Logbook", "Every story of this planet is in here. The Halo is yours." if journal.complete() else "%d of %d entries. Talk to the people in the towns and read the stones in the ruins." % [journal.tales.size(), Tales.total()])
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(1060, 560)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_box.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 7)
	scroll.add_child(list)
	for town in Tales.TOWNS.size():
		_entry(list, courier.town_name(town), [Tales.VILLAGE % [town, 0], Tales.VILLAGE % [town, 1]])
	var stones := []
	for k in Tales.RELICS.size():
		stones.append(Tales.RUIN % k)
	_entry(list, "Ruins", stones)
	_button(_box, "Back", func() -> void:
		_page = &"inventory"
		_show_inventory()).grab_focus()


func _entry(list: Container, title: String, ids: Array) -> void:
	var known := ids.filter(func(id: String) -> bool: return journal.tales.has(id))
	_text(list, "%s   %d / %d" % [title, known.size(), ids.size()], 23, Hud.ONTO if known.size() == ids.size() else Color(Hud.PAPER, 0.9 if known else 0.45))
	for id: String in known:
		var l := _text(list, "    " + Tales.text(id, courier.country), 19, Color(Hud.PAPER, 0.85))
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


## Jeder Ort verkauft einen eigenen Hut und ein eigenes Gesicht.
func _show_hats(town: int) -> void:
	_clear("Hats and faces of " + courier.town_name(town), "You only find these two here.")
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 24)
	_box.add_child(row)
	var booth := Booth.new(Vector2(380, 440), 1.75, 1.62)
	booth.dress(Net.COLORS[net.my_color], {hat = town, face = town + 1})
	row.add_child(booth)
	var side := VBoxContainer.new()
	side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	side.add_theme_constant_override("separation", 18)
	row.add_child(side)
	_offer(side, town, Journal.HATS[town].title, "hat", town, town in journal.hats, Journal.hat_price(town), journal.give_hat)
	_offer(side, town, "Face: " + Journal.FACES[town + 1], "face", town + 1, town + 1 in journal.faces, Journal.face_price(town), journal.give_face)
	_button(_box, "Back", _show_board.bind(town)).grab_focus()


## Der Händler für Boards kommt erst, wenn die Nacht besiegt ist.
func _show_boards(town: int) -> void:
	_clear("Boards", "Paint for people who rode through the Shadow. They all ride the same.")
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 24)
	_box.add_child(row)
	var booth := Booth.new(Vector2(380, 440))
	booth.dress(Net.COLORS[net.my_color], journal.look())
	row.add_child(booth)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	row.add_child(grid)
	for i in Boards.ALL.size():
		var b: Dictionary = Boards.ALL[i]
		var own := i in journal.skins
		var worn := journal.skin == i
		var button := _button(grid, "%s\n%s" % [b.title, "in use" if worn else "Use it" if own else str(b.earn) if b.has("earn") else "%d Coins" % b.price], func() -> void:
			if own or not b.has("earn") and courier.spend(b.price):
				journal.give_skin(i)
				told.emit("Ride well", town)
				_show_boards(town))
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.add_theme_color_override("font_color", b.get("glow", Hud.PAPER))
		button.disabled = worn or not own and (b.has("earn") or courier.money < b.price)
	_button(_box, "Back", _show_board.bind(town)).grab_focus()


func _offer(side: Container, town: int, title: String, what: String, i: int, own: bool, cost: int, give: Callable) -> void:
	var card := _frame(side, Hud.CYAN, false)
	_text(card, title, 27)
	var worn: bool = journal.get(what) == i
	var b := _button(card, "You're wearing it" if worn else "Wear it" if own else "Buy for %d Coins" % cost, func() -> void:
		if own or courier.spend(cost):
			give.call(i)
			told.emit("Suits you well", town)
			_show_hats(town))
	b.disabled = worn or not own and courier.money < cost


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
		_text(box, "Nothing special", 20, Color(Hud.PAPER, 0.7))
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
