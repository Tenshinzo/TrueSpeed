class_name Menu
extends ColorRect
## Menü mit fünf Seiten: Mitspieler, Ton und Mikrofon, Spiel, Steuerung, Fehler melden.

signal grass_toggled(on: bool)
signal calm_toggled(on: bool)
signal effects_toggled(on: bool)
signal guide_toggled(on: bool)
signal guide_reset
signal closed
signal visit(id: int)
signal color_picked(c: Color)

const SETTINGS := "user://settings.cfg"
const HELP := [
	["W A S D", "Fahren, lenken, bremsen. Autobahntunnel: A und D wechseln die Spur"],
	["Maus", "Umsehen und lenken, im Flug auch hoch und runter"],
	["Linke Maustaste oder Shift", "Driften, für enge Kurven mit Board und Bike"],
	["S und Drifttaste", "Vollbremsung. S allein bremst sanft, das schadet keinem Paket"],
	["E oder Mausrad", "Hochschalten"],
	["Q", "Herunterschalten"],
	["Leertaste", "Springen, im Flug steigen"],
	["Strg oder rechte Maustaste", "Schneller landen, im Flug sinken"],
	["F", "Automatisch fahren"],
	["M", "Weltkarte, dort setzt ein Rechtsklick den Navigationspunkt"],
	["G", "Mit dem Auftraggeber reden, Pakete abgeben"],
	["I", "Inventar mit Geld und Paketen"],
	["R", "Zurück zum Start"],
	["Enter oder T", "Chat schreiben"],
	["V", "Mikrofon an und aus"],
	["Gamepad", "RT Gas, LT driften, RB / LB schalten, A springen, B abtauchen"],
]
const SIZE := 22

var net: Net
var mic: Mic
var updater: Updater
var lan := Lan.new()
var online := Online.new()
var reporter := Reporter.new()
var describe := Callable()               ## liefert die Lage im Spiel als Zeilen

var _config := ConfigFile.new()
var _resume: Button
var _me: HBoxContainer                  ## Name und Farbe, gelten beim Betreten
var _lobby := VBoxContainer.new()       ## solange man allein ist
var _room := VBoxContainer.new()        ## in einer Sitzung
var _list := VBoxContainer.new()
var _people := VBoxContainer.new()
var _status := Label.new()
var _room_title := Label.new()
var _name := LineEdit.new()
var _world := LineEdit.new()
var _password := LineEdit.new()
var _address := LineEdit.new()
var _public: CheckButton
var _update := Button.new()
var _meter := ProgressBar.new()
var _devices := OptionButton.new()
var _echo := VoiceOut.new()
var _test: CheckButton
var _mic_on: CheckButton
var _swatches: Array[Button] = []
var _report := TextEdit.new()
var _details: CheckButton
var _preview := Label.new()
var _send: Button
var _answer := Label.new()
var _ticket: Button
var _wait := 0.0


func _ready() -> void:
	_config.load(SETTINGS)
	color = Color(0.07, 0.08, 0.18, 0.86)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	add_child(lan)
	add_child(online)
	add_child(_echo)
	add_child(reporter)
	_echo.bus = Sounds.voice_bus()
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var box := VBoxContainer.new()
	box.custom_minimum_size.x = 900
	box.add_theme_constant_override("separation", 14)
	center.add_child(box)
	var head := HBoxContainer.new()
	box.add_child(head)
	var title := _text(head, "TrueSpeed", 48)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_text(head, "Version " + Updater.current(), 19, 0.7).size_flags_vertical = Control.SIZE_SHRINK_END
	_update.add_theme_font_size_override("font_size", SIZE)
	_update.visible = false
	_update.pressed.connect(_on_update)
	box.add_child(_update)
	updater.changed.connect(_show_update)

	var tabs := TabContainer.new()
	tabs.custom_minimum_size.y = 560
	tabs.add_theme_font_size_override("font_size", SIZE)
	box.add_child(tabs)
	_build_players(_page(tabs, "Mitspieler"))
	_build_sound(_page(tabs, "Ton und Mikrofon"))
	var game := _page(tabs, "Spiel")
	_check(game, "gras", "Gras anzeigen", true, func(on: bool) -> void: grass_toggled.emit(on))
	_check(game, "effekte", "Tempo-Effekte am Bildrand", true, func(on: bool) -> void: effects_toggled.emit(on))
	_check(game, "ruhig", "Ruhige Kamera", false, func(on: bool) -> void: calm_toggled.emit(on))
	_check(game, "infotexte", "Infotexte bei neuen Situationen", true, func(on: bool) -> void: guide_toggled.emit(on))
	_button(game, "Alle Infotexte noch einmal zeigen", func() -> void: guide_reset.emit(), 420).size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var help := GridContainer.new()
	help.columns = 2
	help.add_theme_constant_override("h_separation", 28)
	help.add_theme_constant_override("v_separation", 8)
	_page(tabs, "Steuerung").add_child(help)
	for row: Array in HELP:
		for i in 2:
			_text(help, row[i], 20, 1.0 if i == 0 else 0.8)

	_build_report(_page(tabs, "Fehler melden"))

	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 14)
	box.add_child(foot)
	_resume = _button(foot, "Weiter", func() -> void: closed.emit())
	_button(foot, "Beenden", func() -> void: get_tree().quit())
	for b in foot.get_children():
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	net.changed.connect(_refresh)
	net.notice.connect(func(t: String) -> void: _status.text = t)
	lan.found.connect(_show_list)
	online.found.connect(_show_list)
	online.connected.connect(_on_online)
	online.failed.connect(func(why: String) -> void: _status.text = why)
	multiplayer.peer_disconnected.connect(online.forget)
	_show_update()
	_refresh()


func open(on: bool) -> void:
	visible = on
	if on:
		_resume.grab_focus()
		_fill_devices()
		_show_details()
	else:
		_test.button_pressed = false
		_store_profile()
	_search()


## true, solange in einem Textfeld geschrieben wird
func writing() -> bool:
	return visible and (get_viewport().gui_get_focus_owner() is LineEdit or get_viewport().gui_get_focus_owner() is TextEdit)


func _process(delta: float) -> void:
	if not visible:
		return
	_meter.value = mic.level * 100.0
	_wait -= delta
	if _wait <= 0.0:
		_wait = 1.0
		if net.active():
			_show_people()
		if updater.state == Updater.LOADING:
			_show_update()


# --- Mitspieler -------------------------------------------------------------------

func _build_players(page: VBoxContainer) -> void:
	var me := _row(page)
	_me = me
	_text(me, "Name", SIZE)
	_field(me, _name, "Dein Name", Net.NAME_LENGTH)
	_name.text = Net.clean(_config.get_value("spieler", "name", "Flitzer %d" % randi_range(10, 99)), Net.NAME_LENGTH)
	net.my_color = clampi(_config.get_value("spieler", "akzent", 0), 0, Net.COLORS.size() - 1)
	for i in Net.COLORS.size():
		var b := Button.new()
		b.custom_minimum_size = Vector2(38, 38)
		b.tooltip_text = "Farbe"
		b.pressed.connect(func() -> void:
			net.my_color = i
			_paint()
			color_picked.emit(Net.COLORS[i]))
		_swatches.append(b)
		me.add_child(b)
	_paint()
	_store_profile()
	color_picked.emit.call_deferred(Net.COLORS[net.my_color])

	page.add_child(_lobby)
	_lobby.add_theme_constant_override("separation", 10)
	page.add_child(_room)
	_room.add_theme_constant_override("separation", 10)
	_text(_lobby, "Eigene Welt öffnen", 26)
	var row := _row(_lobby)
	_field(row, _world, "Name der Welt (freiwillig)", 30)
	_world.text = _config.get_value("spieler", "welt", "")
	_field(row, _password, "Passwort (freiwillig)", 30)
	_password.secret = true
	_button(row, "Welt öffnen", _host, 200)
	_public = _check(_lobby, "online", "Übers Internet sichtbar, sonst nur im lokalen Netz", true, func(_on: bool) -> void: pass)
	_text(_lobby, "Offene Welten", 26)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size.y = 170
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_list)
	_lobby.add_child(scroll)
	var direct := _row(_lobby)
	_field(direct, _address, "Adresse im lokalen Netz, zum Beispiel 192.168.0.20", 60)
	_button(direct, "Verbinden", func() -> void: _join_address(_address.text), 200)

	_room_title.add_theme_font_size_override("font_size", 26)
	_room.add_child(_room_title)
	_people.add_theme_constant_override("separation", 8)
	_room.add_child(_people)
	_button(_room, "Welt verlassen", net.leave)
	_status.add_theme_font_size_override("font_size", 19)
	_status.add_theme_color_override("font_color", Hud.CYAN)
	page.add_child(_status)


func _paint() -> void:
	for i in _swatches.size():
		for state: String in ["normal", "hover", "pressed", "focus"]:
			var s := StyleBoxFlat.new()
			s.bg_color = Net.COLORS[i]
			s.set_corner_radius_all(6)
			s.set_border_width_all(4)
			s.border_color = Color.WHITE if i == net.my_color else Color(0, 0, 0, 0.5)
			_swatches[i].add_theme_stylebox_override(state, s)


func _store_profile() -> void:
	var who := Net.clean(_name.text, Net.NAME_LENGTH)
	net.my_name = who if who else "Flitzer"
	_save("name", net.my_name, "spieler")
	_save("akzent", net.my_color, "spieler")
	_save("welt", _world.text, "spieler")


func _search() -> void:
	var on := visible and net.state == Net.SOLO
	lan.search(on)
	if online.mode == Online.OFF or online.mode == Online.SEARCH:
		online.search(on)


func _info() -> Dictionary:
	return {name = net.world_name if net.state == Net.HOST else _title(), players = net.players.size() + 1, most = Net.MAX_PLAYERS,
		locked = _password.text != "", protocol = Net.PROTOCOL}


func _title() -> String:
	var t := Net.clean(_world.text, 30)
	return t if t else "Welt von " + net.my_name


func _host() -> void:
	_store_profile()
	if _public.button_pressed and Online.available():
		_status.text = "Welt wird angemeldet ..."
		online.host(_info)
		return
	var note := ""
	if _public.button_pressed:
		note = "Die Vermittlung fürs Internet ist noch nicht eingerichtet, deine Welt ist im lokalen Netz sichtbar"
	host_local()
	if net.state == Net.HOST and note:
		_status.text = note


func host_local() -> void:
	for i in 10:
		var peer := ENetMultiplayerPeer.new()
		if peer.create_server(Net.PORT + i, Net.MAX_PLAYERS + 4) == OK:
			net.host(peer, _title(), _password.text)
			var port := Net.PORT + i
			lan.announce(func() -> Dictionary:
				var d := _info()
				d.port = port
				return d)
			_status.text = "Deine Welt ist offen, Port %d" % port
			return
	_status.text = "Es ist kein Netzwerkanschluss frei"


func _on_online(peer: MultiplayerPeer) -> void:
	if online.mode == Online.HOSTING:
		net.host(peer, _title(), _password.text)
		_status.text = "Deine Welt ist offen und in der Liste zu sehen"
	else:
		net.join(peer, _password.text)


func _join_address(text: String) -> void:
	var parts := text.strip_edges().split(":")
	var port := int(parts[1]) if parts.size() == 2 else Net.PORT
	var peer := ENetMultiplayerPeer.new()
	if parts[0].is_empty() or port < 1 or port > 65535 or peer.create_client(parts[0], port) != OK:
		_status.text = "Diese Adresse passt nicht"
		return
	_store_profile()
	online.stop()
	net.join(peer, _password.text)


func _join(s: Dictionary) -> void:
	if s.protocol != Net.PROTOCOL:
		_status.text = "Diese Welt läuft mit einer anderen Spielversion"
	elif s.locked and _password.text.is_empty():
		_status.text = "Diese Welt braucht ein Passwort. Trag es oben ein und tritt dann bei"
		_password.grab_focus()
	elif s.has("address"):
		_join_address("%s:%d" % [s.address, s.port])
	else:
		_store_profile()
		_status.text = "Verbindung wird aufgebaut ..."
		online.join(s.id)


func _refresh() -> void:
	_lobby.visible = net.state == Net.SOLO
	_me.visible = _lobby.visible
	_room.visible = net.state != Net.SOLO
	match net.state:
		Net.SOLO:
			lan.stop_announcing()
			if online.mode != Online.SEARCH:
				online.stop()
			_show_list()
		Net.JOINING:
			_status.text = "Verbindung wird aufgebaut ..."
			_room_title.text = "Einen Moment"
		Net.GUEST:
			online.arrived()
	_search()
	_show_people()


func _show_list() -> void:
	for c in _list.get_children():
		c.queue_free()
	var all: Array[Dictionary] = []
	all.append_array(online.sessions)
	all.append_array(lan.sessions.values())
	for s in all:
		var row := _row(_list)
		var where := "lokales Netz" if s.has("address") else "Internet"
		var l := _text(row, "%s%s" % [s.name, "  (Passwort)" if s.locked else ""], SIZE)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.clip_text = true
		_text(row, "%d / %d    %s" % [s.players, s.most, where], 19, 0.75)
		var b := _button(row, "Beitreten", _join.bind(s), 150)
		b.disabled = s.players >= s.most
	if all.is_empty():
		var hint := "Gerade ist keine Welt offen."
		if not Online.available():
			hint += " Gesucht wird im lokalen Netz."
		elif not online.reachable:
			hint += " Die Vermittlung fürs Internet antwortet noch nicht."
		_text(_list, hint, 19, 0.7)


func _show_people() -> void:
	if net.active():
		_room_title.text = "%s    %d / %d" % [net.world_name, net.players.size() + 1, Net.MAX_PLAYERS]
	for c in _people.get_children():
		c.queue_free()
	if not net.active():
		return
	if net.players.is_empty():
		_text(_people, "Noch ist niemand da.", 19, 0.7)
	for id: int in net.players:
		var row := _row(_people)
		var r: RemotePlayer = net.remotes[id]
		var l := _text(row, net.players[id].name + ("  (Host)" if id == 1 else ""), SIZE)
		l.add_theme_color_override("font_color", r.color)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_text(row, "%s    %d ms" % [RemotePlayer.distance_text(r.distance_to(net.runner.position)) if r.known else "...", roundi(r.ping * 1000.0)], 19, 0.75)
		_button(row, "Hinspringen", func() -> void: visit.emit(id), 140)
		_button(row, "Laut" if net.muted.has(id) else "Stumm", func() -> void:
			if not net.muted.erase(id):
				net.muted[id] = true
			_show_people(), 90)
		if net.state == Net.HOST:
			_button(row, "Entfernen", net.kick.bind(id), 120)


# --- Ton und Mikrofon ---------------------------------------------------------------

func _build_sound(page: VBoxContainer) -> void:
	_slider(page, "lautstaerke", "Gesamt", 50.0, func(v: float) -> void: Sounds.set_volume(v / 100.0))
	for group: Array in [["stimmen", "Stimmen der anderen", &"Stimmen"], ["antrieb", "Motor und Fahrzeug", &"Antrieb"],
			["wind", "Fahrtwind", &"Wind"], ["geraeusche", "Geräusche und Knall", &"Effekte"]]:
		_slider(page, group[0], group[1], 50.0, func(v: float) -> void: Sounds.set_group(group[2], v / 100.0))
	_text(page, "Mikrofon", 26)
	# Wird nicht gespeichert: Nach dem Start ist das Mikrofon immer aus.
	_mic_on = CheckButton.new()
	_mic_on.text = "Mikrofon an (Taste V)"
	_mic_on.add_theme_font_size_override("font_size", SIZE)
	_mic_on.toggled.connect(mic.set_enabled)
	page.add_child(_mic_on)
	var row := _row(page)
	_text(row, "Gerät", SIZE)
	_devices.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_devices.add_theme_font_size_override("font_size", 20)
	_devices.clip_text = true
	_devices.item_selected.connect(func(i: int) -> void:
		AudioServer.input_device = _devices.get_item_text(i)
		_save("geraet", _devices.get_item_text(i)))
	row.add_child(_devices)
	var device: String = _config.get_value("spiel", "geraet", "Default")
	if device in AudioServer.get_input_device_list():
		AudioServer.input_device = device
	_slider(page, "empfindlichkeit", "Empfindlichkeit", 85.0, func(v: float) -> void: mic.threshold = lerpf(0.12, 0.003, sqrt(v / 100.0)))
	_slider(page, "mikropegel", "Mikrofon-Verstärkung", 50.0, func(v: float) -> void: mic.gain = pow(v / 50.0, 1.5))
	var level := _row(page)
	_text(level, "Pegel", SIZE)
	_meter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_meter.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_meter.show_percentage = false
	_meter.custom_minimum_size.y = 18
	level.add_child(_meter)
	_test = CheckButton.new()
	_test.text = "Mich selbst hören (Test)"
	_test.add_theme_font_size_override("font_size", SIZE)
	_test.toggled.connect(mic.set_testing)
	page.add_child(_test)
	mic.packet.connect(func(data: PackedByteArray) -> void:
		if mic.testing:
			_echo.push(data))
	_text(page, "Andere hören dich bis %d m Entfernung, nah am lautesten. Kopfhörer verhindern ein Echo." % int(Net.VOICE_END), 19, 0.7)


func toggle_mic() -> void:
	_mic_on.button_pressed = not _mic_on.button_pressed


func _fill_devices() -> void:
	_devices.clear()
	for d in AudioServer.get_input_device_list():
		_devices.add_item(d)
		if d == AudioServer.input_device:
			_devices.select(_devices.item_count - 1)


# --- Fehler melden -------------------------------------------------------------------

func _build_report(page: VBoxContainer) -> void:
	_text(page, "Was ist passiert, und was hättest du erwartet?", SIZE)
	_report.custom_minimum_size.y = 150
	_report.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	_report.placeholder_text = "Beschreib den Fehler so, dass man ihn nachstellen kann"
	_report.add_theme_font_size_override("font_size", 20)
	_report.text_changed.connect(func() -> void: _send.disabled = _report.text.strip_edges().length() < Reporter.LEAST or reporter.busy)
	page.add_child(_report)
	_details = _check(page, "technik", "Diese technischen Angaben mitschicken", true, func(on: bool) -> void: _preview.modulate.a = 0.75 if on else 0.25)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size.y = 120
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_child(scroll)
	_preview.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_preview.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_preview.add_theme_font_size_override("font_size", 16)
	scroll.add_child(_preview)
	_wrapped(_text(page, "Die Meldung wird ein öffentliches Ticket auf GitHub. Schreib keine Namen, Adressen oder Passwörter hinein. Dein Spielername wird nicht mitgeschickt.", 18, 0.8))
	var row := _row(page)
	_send = _button(row, "Meldung abschicken", _send_report, 240)
	_send.disabled = true
	_ticket = _button(row, "Ticket ansehen", func() -> void: OS.shell_open(reporter.ticket), 180)
	_ticket.visible = false
	_answer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_answer.add_theme_font_size_override("font_size", 19)
	_answer.add_theme_color_override("font_color", Hud.CYAN)
	_wrapped(_answer)
	row.add_child(_answer)
	reporter.done.connect(_on_reported)


func _wrapped(l: Label) -> void:
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


func _show_details() -> void:
	_preview.text = "\n".join(Reporter.system() + (describe.call() if describe.is_valid() else PackedStringArray()) + reporter.problems())


func _send_report() -> void:
	_send.disabled = true
	_ticket.visible = false
	_answer.text = "Wird geschickt ..."
	reporter.send(_report.text, _preview.text if _details.button_pressed else "")


func _on_reported(ok: bool, text: String) -> void:
	_answer.text = text
	_ticket.visible = ok and reporter.ticket != ""
	if ok:
		_report.text = ""
	_send.disabled = _report.text.strip_edges().length() < Reporter.LEAST


# --- Aktualisierung ------------------------------------------------------------------

func _show_update() -> void:
	_update.visible = updater.state != Updater.IDLE
	_update.disabled = updater.state == Updater.LOADING
	match updater.state:
		Updater.AVAILABLE:
			_update.text = "Version %s ist da: %s" % [updater.version, "jetzt laden" if Updater.can_install() else "Seite öffnen"]
		Updater.LOADING:
			_update.text = "Wird geladen: %d %%" % roundi(clampf(updater.progress(), 0.0, 1.0) * 100.0)
		Updater.READY:
			_update.text = "Fertig. Neu starten mit Version %s" % updater.version
		Updater.FAILED:
			_update.text = updater.problem + ". Seite zum Herunterladen öffnen"


func _on_update() -> void:
	match updater.state:
		Updater.AVAILABLE:
			updater.install()
		Updater.READY:
			updater.restart()
		Updater.FAILED:
			OS.shell_open(Updater.PAGE)


# --- Bausteine -----------------------------------------------------------------------

func _save(key: String, value: Variant, section := "spiel") -> void:
	_config.set_value(section, key, value)
	_config.save(SETTINGS)


func _page(tabs: TabContainer, title: String) -> VBoxContainer:
	var margin := MarginContainer.new()
	margin.name = title
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 20)
	tabs.add_child(margin)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	margin.add_child(box)
	return box


func _row(box: Container) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	box.add_child(row)
	return row


func _text(box: Container, text: String, size: int, alpha := 1.0) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.modulate.a = alpha
	box.add_child(l)
	return l


func _field(box: Container, edit: LineEdit, hint: String, length: int) -> void:
	edit.placeholder_text = hint
	edit.max_length = length
	edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	edit.add_theme_font_size_override("font_size", 20)
	box.add_child(edit)


func _button(box: Container, text: String, action: Callable, width := 0.0) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(width, 42)
	b.add_theme_font_size_override("font_size", 20)
	b.pressed.connect(action)
	box.add_child(b)
	return b


func _slider(box: Container, key: String, text: String, standard: float, action: Callable) -> void:
	var row := _row(box)
	_text(row, text, SIZE).custom_minimum_size.x = 300
	var slider := HSlider.new()
	slider.max_value = 100.0
	slider.step = 1.0
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(slider)
	var number := _text(row, "", SIZE)
	number.custom_minimum_size.x = 70
	number.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	slider.value_changed.connect(func(v: float) -> void:
		number.text = "%d %%" % v
		action.call(v))
	slider.drag_ended.connect(func(_c: bool) -> void: _save(key, slider.value))
	slider.focus_exited.connect(func() -> void: _save(key, slider.value))
	slider.value = _config.get_value("spiel", key, standard)


func _check(box: Container, key: String, text: String, standard: bool, action: Callable) -> CheckButton:
	var c := CheckButton.new()
	c.text = text
	c.add_theme_font_size_override("font_size", SIZE)
	c.button_pressed = _config.get_value("spiel", key, standard)
	c.toggled.connect(func(on: bool) -> void:
		action.call(on)
		_save(key, on))
	box.add_child(c)
	action.call_deferred(c.button_pressed)
	return c
