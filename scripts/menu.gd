class_name Menu
extends ColorRect
## Menü mit acht Seiten: Mitspieler, Figur, Welt, Ton, Grafik und Mikrofon, Spiel, Steuerung, Fehler melden.

var ghosts: Ghosts:
	set(g):
		ghosts = g
		ghosts.on = _ghosts_on
var _ghosts_on := true

signal calm_toggled(on: bool)
signal test_picked                       ## Leistungstest starten
signal guide_toggled(on: bool)
signal guide_reset
signal intro_picked
signal lesson_picked(play: bool)      ## Einführung spielen oder überspringen
signal closed
signal visit(id: int)
signal color_picked(c: Color)
signal trial_picked(c: Course)
signal spot_picked(d: Vector3)
signal played                            ## ein Spiel hat begonnen, das Menü kann zu
signal way_picked(c: Course)              ## Weg zum Start einer Strecke zeigen
signal new_world(pace: int)

const SETTINGS := "user://settings.cfg"
const HELP := [
	["W A S D", "Ride, steer, brake. Highway tunnel: A and D change lanes"],
	["Mouse", "Look around and steer, in flight also up and down"],
	["Left mouse button or Shift", "Drift through corners. Hold it to charge a boost, let go to fire it"],
	["S and drift key", "Emergency stop. S alone brakes gently and never harms a package"],
	["E or mouse wheel", "Shift up"],
	["Q", "Shift down"],
	["Space", "Jump, push off a wall, climb in flight. Again in the air: Double Jump (1 Seal)"],
	["X", "In the air: Slam (2 Seals)"],
	["Ctrl or right mouse button", "Downhill: surf the slope. In the air: land sooner. In flight: descend"],
	["F", "Auto ride"],
	["M", "World map, right click there sets a waypoint. Highways are built there too"],
	["Drift key in the air", "Tricks: A or D spins, S backflip, Space front flip. Finish before you land"],
	["G", "Do what the line above your energy says: jobs, collect, workshop, read, start"],
	["H", "Share energy with a friend next to you, or pull them back when they fade"],
	["I", "Inventory with money and packages"],
	["R", "On a track: try again. Elsewhere: back to your last safe place, only from the light"],
	["Enter or T", "Write in chat"],
	["V", "Microphone on and off"],
	["Gamepad", "RT throttle, LT drift, RB / LB shift, A jump, B dive"],
]
const SIZE := 22

var net: Net
var mic: Mic
var updater: Updater
var trial: Trial
var drills: Drills
var tag: Tag
var world: World
var cities: Cities
var ride_block := Callable()             ## Strecke -> Grund, warum man nicht hinspringen darf, sonst leer
var lan := Lan.new()
var online := Online.new()
var reporter := Reporter.new()
var describe := Callable()               ## liefert die Lage im Spiel als Zeilen

var _config := ConfigFile.new()
var _resume: Button
var _skip: Button
var _go_on: Button
var _first := VBoxContainer.new()         ## statt der Weltenliste, solange die Einführung offen ist
var may_visit := func() -> bool: return true
var in_lesson := func() -> bool: return false
var _tabs := TabContainer.new()
var _me: HBoxContainer                  ## Zeile auf der Spielerseite: als wer man auftritt
var _who := Label.new()
var _figure: VBoxContainer
var _named := false                     ## hat sich schon einen Namen gegeben
var _then := Callable()                 ## wartet auf den Namen: Welt öffnen oder beitreten
var _note := Label.new()
var _go: Button
var _booth := Booth.new()
var journal: Journal
var _wears := {}                        ## Beschriftungen für Gesicht, Hut und Board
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
var _tracks := VBoxContainer.new()
var _pace := OptionButton.new()
var _reset: Button
var _sure := false
var graphics: Graphics
var _picks := {}                        ## Regler der Grafikseite, nach Schlüssel
var _preset := OptionButton.new()
var _restart: Button
var _verdict := Label.new()
var _take: Button
var _found := {}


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
	_text(head, "%s  %s" % [ProjectSettings.get_setting("application/config/stage", "Version"), Updater.current()], 19, 0.7).size_flags_vertical = Control.SIZE_SHRINK_END
	_update.add_theme_font_size_override("font_size", SIZE)
	_update.visible = false
	_update.pressed.connect(_on_update)
	box.add_child(_update)
	updater.changed.connect(_show_update)

	var tabs := _tabs
	tabs.custom_minimum_size.y = 560
	tabs.add_theme_font_size_override("font_size", SIZE)
	box.add_child(tabs)
	var players := _page(tabs, "Players")
	_figure = _page(tabs, "Character")
	_build_character(_figure)
	_build_players(players)
	_build_tracks(_page(tabs, "World"))
	_build_sound(_page(tabs, "Sound"))
	_build_graphics(_page(tabs, "Graphics"))
	var game := _page(tabs, "Game")
	_check(game, "ruhig", "Calm camera", false, func(on: bool) -> void: calm_toggled.emit(on))
	_check(game, "geister", "Show ghosts of the best runs on trial tracks", true, func(v: bool) -> void:
		_ghosts_on = v
		if ghosts:
			ghosts.on = v)
	_check(game, "updates", "Download and install new versions automatically", true, updater.set_automatic)
	_check(game, "infotexte", "Tips in new situations", true, func(on: bool) -> void: guide_toggled.emit(on))
	_button(game, "Show all tips again", func() -> void: guide_reset.emit(), 420).size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_button(game, "Watch the intro", func() -> void: intro_picked.emit(), 420).size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var learn := _row(game)
	_button(learn, "Play the tutorial", func() -> void: lesson_picked.emit(true), 420)
	_skip = _button(learn, "Skip the tutorial", func() -> void: lesson_picked.emit(false), 300)
	var help := GridContainer.new()
	help.columns = 2
	help.add_theme_constant_override("h_separation", 28)
	help.add_theme_constant_override("v_separation", 8)
	_page(tabs, "Controls").add_child(help)
	for row: Array in HELP:
		for i in 2:
			_text(help, row[i], 20, 1.0 if i == 0 else 0.8)

	_build_report(_page(tabs, "Report a Bug"))

	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 14)
	box.add_child(foot)
	_resume = _button(foot, "Continue", func() -> void: closed.emit())
	_button(foot, "Quit", func() -> void: get_tree().quit())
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
		_booth.model._relax()
		_resume.grab_focus()
		_fill_devices()
		_show_details()
		_show_tracks()
		_refresh()
	else:
		_test.button_pressed = false
		_store_profile()
	_search()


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
	_text(me, "You play as", SIZE, 0.75)
	_who.add_theme_font_size_override("font_size", 26)
	_who.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	me.add_child(_who)
	_button(me, "Change name and color", func() -> void: _ask_name(Callable()), 280)
	_store_profile()

	page.add_child(_first)
	_first.add_theme_constant_override("separation", 14)
	_text(_first, "First things first", 26)
	_wrapped(_text(_first, "Finish the tutorial once, then you can open your world to friends or join theirs. It takes a few minutes. You can also skip it.", SIZE, 0.85))
	var pick := _row(_first)
	_go_on = _button(pick, "Play the tutorial", func() -> void:
		if in_lesson.call():
			closed.emit()
		else:
			lesson_picked.emit(true), 300)
	_button(pick, "Skip the tutorial", func() -> void: lesson_picked.emit(false), 300)
	page.add_child(_lobby)
	_lobby.add_theme_constant_override("separation", 10)
	page.add_child(_room)
	_room.add_theme_constant_override("separation", 10)
	_text(_lobby, "Open your own world", 26)
	var row := _row(_lobby)
	_field(row, _world, "World name (optional)", 30)
	_world.text = _config.get_value("spieler", "welt", "")
	_field(row, _password, "Password (optional)", 30)
	_password.secret = true
	_button(row, "Open world", _host, 200)
	_public = _check(_lobby, "online", "Visible over the internet, otherwise only on the local network", true, func(_on: bool) -> void: pass)
	_text(_lobby, "Open worlds", 26)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size.y = 170
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_list)
	_lobby.add_child(scroll)
	var direct := _row(_lobby)
	_field(direct, _address, "Address on the local network, for example 192.168.0.20", 60)
	_button(direct, "Connect", _connect, 200)

	_room_title.add_theme_font_size_override("font_size", 26)
	_room.add_child(_room_title)
	_people.add_theme_constant_override("separation", 8)
	_room.add_child(_people)
	_button(_room, "Leave world", net.leave)
	_status.add_theme_font_size_override("font_size", 19)
	_status.add_theme_color_override("font_color", Hud.CYAN)
	page.add_child(_status)


## Figur: Name und Farbe, später auch Hüte, Gesichter und Skins
func _build_character(page: VBoxContainer) -> void:
	var both := _row(page)
	both.add_theme_constant_override("separation", 30)
	both.add_child(_booth)
	color_picked.connect(func(_c: Color) -> void: _show_look())
	var side := VBoxContainer.new()
	side.add_theme_constant_override("separation", 14)
	side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	both.add_child(side)
	_text(side, "Your name", 26)
	_field(side, _name, "What should others call you?", Net.NAME_LENGTH)
	var saved: String = Net.clean(str(_config.get_value("spieler", "name", "")), Net.NAME_LENGTH)
	_named = _config.get_value("spieler", "benannt", false)
	_name.text = saved if saved else "Runner %d" % randi_range(10, 99)
	_name.text_changed.connect(func(_t: String) -> void: _name_changed())
	_name.text_submitted.connect(func(_t: String) -> void: _name_done())
	_text(side, "Your color", 26)
	var colors := _row(side)
	net.my_key = _config.get_value("spieler", "kennung", "")
	if net.my_key.length() < 16:
		net.my_key = Crypto.new().generate_random_bytes(12).hex_encode()
		_save("kennung", net.my_key, "spieler")
	net.my_color = clampi(int(_config.get_value("spieler", "akzent", 0)), 0, Net.COLORS.size() - 1)
	for i in Net.COLORS.size():
		var b := Button.new()
		b.custom_minimum_size = Vector2(46, 46)
		b.tooltip_text = "Color"
		b.pressed.connect(func() -> void:
			net.my_color = i
			_paint()
			color_picked.emit(Net.COLORS[i]))
		_swatches.append(b)
		colors.add_child(b)
	for row: Array in [["face", "Face"], ["hat", "Hat"], ["skin", "Board"]]:
		_chooser(side, row[0], row[1])
	_text(side, "Hats and faces are sold in the towns, each has its own.", 17, 0.7)
	journal.changed.connect(_show_look)
	_paint()
	color_picked.emit.call_deferred(Net.COLORS[net.my_color])
	_note.add_theme_font_size_override("font_size", 19)
	_note.add_theme_color_override("font_color", Hud.CYAN)
	_wrapped(_note)
	side.add_child(_note)
	_go = _button(side, "", _name_done, 260)
	_go.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_name_changed()


## Zeile mit Pfeilen zum Durchblättern der eigenen Stücke
func _chooser(side: Container, what: String, title: String) -> void:
	var row := _row(side)
	_text(row, title, 22).custom_minimum_size.x = 80
	_button(row, "<", func() -> void: journal.turn(what, -1), 46)
	var l := _text(row, "", 21)
	l.custom_minimum_size.x = 210
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_button(row, ">", func() -> void: journal.turn(what, 1), 46)
	_wears[what] = l


func _show_look() -> void:
	_wears.face.text = Journal.FACES[journal.face]
	_wears.hat.text = Journal.hat_title(journal.hat)
	_wears.skin.text = Boards.ALL[journal.skin].title
	_booth.dress(Net.COLORS[net.my_color], journal.look())


## Öffnet die Figurenseite. then = danach weiter, zum Beispiel Welt öffnen
func _ask_name(then: Callable) -> void:
	_then = then
	_name_changed()
	_tabs.current_tab = _tabs.get_tab_idx_from_control(_figure.get_parent())
	_name.grab_focus()
	_name.select_all()


func _name_changed() -> void:
	var ok := Net.clean(_name.text, Net.NAME_LENGTH) != ""
	_name.editable = net.state == Net.SOLO
	for b in _swatches:
		b.disabled = net.state != Net.SOLO
	_go.disabled = not ok
	_go.visible = net.state == Net.SOLO
	_go.text = "Continue" if _then.is_valid() else "Save"
	if net.state != Net.SOLO:
		_note.text = "Leave the world to change your name or color."
	elif _then.is_valid():
		_note.text = "Choose a name first, the others will see it above your character and in chat."
	else:
		_note.text = ""


func _name_done() -> void:
	if Net.clean(_name.text, Net.NAME_LENGTH).is_empty() or net.state != Net.SOLO:
		return
	_named = true
	_save("benannt", true, "spieler")
	_store_profile()
	_tabs.current_tab = 0
	var then := _then
	_then = Callable()
	if then.is_valid():
		then.call()


func _paint() -> void:
	for i in _swatches.size():
		for state: String in ["normal", "hover", "pressed", "focus", "disabled"]:
			var s := StyleBoxFlat.new()
			s.bg_color = Net.COLORS[i]
			s.set_corner_radius_all(6)
			s.set_border_width_all(4)
			s.border_color = Color.WHITE if i == net.my_color else Color(0, 0, 0, 0.5)
			_swatches[i].add_theme_stylebox_override(state, s)


func _store_profile() -> void:
	var who := Net.clean(_name.text, Net.NAME_LENGTH)
	net.my_name = who if who else "Runner"
	_save("name", net.my_name, "spieler")
	_save("akzent", net.my_color, "spieler")
	_save("welt", _world.text, "spieler")
	_who.text = net.my_name
	_who.add_theme_color_override("font_color", Net.COLORS[net.my_color])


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
	return t if t else net.my_name + "'s world"


func _host() -> void:
	if not _named:
		_ask_name(_host)
		return
	_store_profile()
	if _public.button_pressed and Online.available():
		_status.text = "Registering world ..."
		online.host(_info)
		return
	var note := ""
	if _public.button_pressed:
		note = "The internet lobby is not set up yet, your world is visible on the local network"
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
			_status.text = "Your world is open, port %d" % port
			return
	_status.text = "No network port is available"


func _on_online(peer: MultiplayerPeer) -> void:
	if online.mode == Online.HOSTING:
		net.host(peer, _title(), _password.text)
		_status.text = "Your world is open and shown in the list"
	else:
		net.join(peer, _password.text)


func _connect() -> void:
	if _named:
		_join_address(_address.text)
	else:
		_ask_name(_connect)


func _join_address(text: String) -> void:
	var parts := text.strip_edges().split(":")
	var port := int(parts[1]) if parts.size() == 2 else Net.PORT
	var peer := ENetMultiplayerPeer.new()
	if parts[0].is_empty() or port < 1 or port > 65535 or peer.create_client(parts[0], port) != OK:
		_status.text = "That address is not valid"
		return
	_store_profile()
	online.stop()
	net.join(peer, _password.text)


func _join(s: Dictionary) -> void:
	if not _named and s.protocol == Net.PROTOCOL:
		_ask_name(_join.bind(s))
		return
	if s.protocol != Net.PROTOCOL:
		_status.text = "This world runs a different game version"
	elif s.locked and _password.text.is_empty():
		_status.text = "This world needs a password. Enter it above, then join"
		_password.grab_focus()
	elif s.has("address"):
		_join_address("%s:%d" % [s.address, s.port])
	else:
		_store_profile()
		_status.text = "Connecting ..."
		online.join(s.id)


func _refresh() -> void:
	var ready_for_it: bool = may_visit.call()
	_first.visible = net.state == Net.SOLO and not ready_for_it
	_go_on.text = "Back to the tutorial" if in_lesson.call() else "Play the tutorial"
	_skip.visible = not ready_for_it
	_lobby.visible = net.state == Net.SOLO and ready_for_it
	_name_changed()
	_room.visible = net.state != Net.SOLO
	match net.state:
		Net.SOLO:
			lan.stop_announcing()
			if online.mode != Online.SEARCH:
				online.stop()
			_show_list()
		Net.JOINING:
			_status.text = "Connecting ..."
			_room_title.text = "One moment"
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
		var where := "local network" if s.has("address") else "Internet"
		var l := _text(row, "%s%s" % [s.name, "  (password)" if s.locked else ""], SIZE)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.clip_text = true
		_text(row, "%d / %d    %s" % [s.players, s.most, where], 19, 0.75)
		var b := _button(row, "Join", _join.bind(s), 150)
		b.disabled = s.players >= s.most
	if all.is_empty():
		var hint := "No world is open right now."
		if not Online.available():
			hint += " Searching the local network."
		elif not online.reachable:
			hint += " The internet lobby is not responding yet."
		_text(_list, hint, 19, 0.7)


func _show_people() -> void:
	if net.active():
		_room_title.text = "%s    %d / %d" % [net.world_name, net.players.size() + 1, Net.MAX_PLAYERS]
	for c in _people.get_children():
		c.queue_free()
	if not net.active():
		return
	if net.players.is_empty():
		_text(_people, "Nobody is here yet.", 19, 0.7)
	elif net.state == Net.HOST:
		var play := _row(_people)
		_text(play, "Shadow Tag: one of you is the Shadow and hunts the others for three minutes", 19, 0.75).size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_button(play, "Stop the game" if tag.on() else "Play", func() -> void:
			if tag.on():
				tag.stop()
				_show_people()
			else:
				tag.begin()
				played.emit(), 160)
	for id: int in net.players:
		var row := _row(_people)
		var r: RemotePlayer = net.remotes[id]
		var l := _text(row, net.players[id].name + ("  (Host)" if id == 1 else ""), SIZE)
		l.add_theme_color_override("font_color", r.color)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_text(row, "%s    %d ms" % [RemotePlayer.distance_text(r.distance_to(net.runner.position)) if r.known else "...", roundi(r.ping * 1000.0)], 19, 0.75)
		_button(row, "Jump there", func() -> void: visit.emit(id), 140)
		_button(row, "Unmute" if net.muted.has(id) else "Mute", func() -> void:
			if not net.muted.erase(id):
				net.muted[id] = true
			_show_people(), 90)
		if net.state == Net.HOST:
			_button(row, "Friend" if net.trusts(id) else "Guest", func() -> void: net.set_trust(id, not net.trusts(id)), 120).tooltip_text = "Friends may take from the storage, build and use the workshop"
			_button(row, "Remove", net.kick.bind(id), 120)


# --- Strecken ---------------------------------------------------------------------

func _build_tracks(page: VBoxContainer) -> void:
	_wrapped(_text(page, "Finish every track of a city to light its Light Anchors. When all of them burn, the Lighthouse goes on and the city is safe forever. Your own Seal is only for tracks you finished yourself.", 20, 0.8))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	page.add_child(scroll)
	_tracks.add_theme_constant_override("separation", 10)
	_tracks.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_tracks)
	_text(page, "Start a new world", 26)
	var row := _row(page)
	_text(row, "Sun", SIZE)
	for i in World.PACES.size():
		_pace.add_item("%s: a day takes %d minutes" % [World.PACES[i][0], roundi(World.PACES[i][1] / 60.0)])
	_pace.select(1)
	_pace.add_theme_font_size_override("font_size", 20)
	_pace.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_pace)
	_reset = _button(row, "New world", _on_reset, 330)


## Erst nachfragen, dann löschen
func _on_reset() -> void:
	if _sure:
		_ask_reset(false)
		new_world.emit(_pace.selected)
	else:
		_ask_reset(true)


func _ask_reset(on: bool) -> void:
	_sure = on
	_reset.text = "Really? All lights go out" if on else "New world"


func _show_tracks() -> void:
	for c in _tracks.get_children():
		c.queue_free()
	_ask_reset(false)
	_reset.disabled = net.state != Net.SOLO
	for i in cities.towers.size():
		var head := _row(_tracks)
		var l := _text(head, cities.title(i), 26)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.add_theme_color_override("font_color", Beacon.FIRE if cities.lit(i) else Color.WHITE)
		_text(head, "Lighthouse lit by %s" % world.data["city/" + Cities.ALL[i].id] if cities.lit(i) else "In the dark", 19, 0.75)
		_text(head, "Your Seal: %s" % ("earned" if trial.has_seal(Cities.ALL[i].id) else "missing"), 19, 0.75)
		for c in cities.anchors(i):
			_track_row(c, "Anchor lit" if cities.anchor_lit(c) else "Anchor dark")
	_text(_tracks, "Practice", 26)
	for c in trial.courses.list:
		if Cities.city_of(c) < 0:
			_track_row(c, "")
	_text(_tracks, "Practice spots", 26)
	for s in drills.spots:
		var row := _row(_tracks)
		_text(row, "    %s, %s" % [Drills.KINDS[s.kind].title, drills.country.towns[s.town].name], SIZE).size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var best := drills.best(s)
		_text(row, Drills.text(s.kind, best) + "  " + Trial.MEDALS[Drills.medal_for(s.kind, best)].capitalize() if best > 0.0 else "Bronze at " + Drills.text(s.kind, Drills.KINDS[s.kind].limits[0]), 20) \
			.add_theme_color_override("font_color", SkillUi.MEDAL_TINTS[Drills.medal_for(s.kind, best)])
		_button(row, "Show the way", func() -> void: spot_picked.emit(s.dir), 160)


func _track_row(c: Course, note: String) -> void:
	var row := _row(_tracks)
	_text(row, "    " + c.title, SIZE).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if note:
		_text(row, note, 19, 0.75)
	var best := trial.best(c)
	var medal := Trial.medal_for(c, best) if best > 0.0 else Trial.NO_MEDAL
	_text(row, "%s  %s" % [Trial.clock(best), Trial.MEDALS[medal].capitalize()] if best > 0.0 else "Gold %s" % Trial.clock(c.par), 20) \
		.add_theme_color_override("font_color", SkillUi.MEDAL_TINTS[medal])
	var why: String = ride_block.call(c) if ride_block.is_valid() else ""
	if why:
		_text(row, why, 17, 0.6)
		_button(row, "Show the way", func() -> void: way_picked.emit(c), 160)
	else:
		_button(row, "Ride", func() -> void: trial_picked.emit(c), 160)


# --- Grafik -------------------------------------------------------------------------

func _build_graphics(page: VBoxContainer) -> void:
	var top := _row(page)
	_text(top, "Quality", SIZE).custom_minimum_size.x = 190
	for t in Graphics.PRESETS + (["Custom"] as Array[String]):
		_preset.add_item(t)
	_preset.set_item_disabled(Graphics.CUSTOM, true)
	_preset.add_theme_font_size_override("font_size", 20)
	_preset.custom_minimum_size.x = 170
	_preset.item_selected.connect(func(i: int) -> void: graphics.use_preset(i))
	top.add_child(_preset)
	_button(top, "Test my PC (30 seconds)", func() -> void: test_picked.emit(), 280)
	_take = _button(top, "Use result", func() -> void:
		for k: String in _found:
			graphics.values[k] = _found[k]
		_take.visible = false
		graphics.put("tested", true), 160)
	_take.visible = false
	_verdict.add_theme_font_size_override("font_size", 18)
	_verdict.add_theme_color_override("font_color", Hud.CYAN)
	_wrapped(_verdict)
	page.add_child(_verdict)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	page.add_child(scroll)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 18)
	grid.add_theme_constant_override("v_separation", 10)
	scroll.add_child(grid)
	_pick(grid, "distance", "View distance", Graphics.NAMES.distance)
	_pick(grid, "detail", "Terrain detail", Graphics.NAMES.detail)
	_pick(grid, "grass", "Grass", Graphics.NAMES.grass)
	_pick(grid, "shadows", "Shadows", Graphics.NAMES.shadows)
	_pick(grid, "corners", "Corner shadows", Graphics.NAMES.corners)
	_pick(grid, "particles", "Particles", Graphics.NAMES.particles)
	_pick(grid, "smoothing", "Anti-aliasing", Graphics.NAMES.smoothing if Graphics.modern() else ["Off", "MSAA 2x", "MSAA 4x", "MSAA 4x"])
	_pick(grid, "blur", "Motion blur", Graphics.NAMES.blur)
	_pick(grid, "water", "Water", Graphics.NAMES.water)
	_pick(grid, "mist", "Light shafts", Graphics.NAMES.mist)
	_pick(grid, "mirror", "Reflections", Graphics.NAMES.mirror)
	_amount(grid, "glow", "Glow", 0, 100, "%d%%")
	_amount(grid, "strength", "Blur strength", 0, 100, "%d%%")
	_amount(grid, "scale", "Render resolution", 50, 100, "%d%%")
	_pick(grid, "limit", "Frame limit", Graphics.LIMITS.map(func(n: int) -> String: return "%d fps" % n if n else "None"))
	_amount(grid, "fov", "Field of view", 55, 90, "%d°")
	_switch(grid, "fullscreen", "Fullscreen")
	_switch(grid, "vsync", "V-Sync")
	_switch(grid, "auto_scale", "Auto resolution")
	_switch(grid, "show_fps", "Show frame rate")
	var method := _row(page)
	_text(method, "Graphics mode", SIZE).custom_minimum_size.x = 190
	var kind := OptionButton.new()
	kind.add_item("Modern")
	kind.add_item("Compatible (older PCs)")
	kind.select(0 if Graphics.modern() else 1)
	kind.add_theme_font_size_override("font_size", 20)
	method.add_child(kind)
	_restart = _button(method, "Restart to apply", func() -> void:
		OS.set_restart_on_exit(true, OS.get_cmdline_args())
		get_tree().quit(), 200)
	_restart.visible = false
	kind.item_selected.connect(func(i: int) -> void:
		Graphics.set_method(i == 0)
		_restart.visible = (i == 0) != Graphics.modern())
	graphics.changed.connect(_show_graphics)
	_show_graphics()


func _named_cell(grid: Container, text: String) -> void:
	_text(grid, text, 20).custom_minimum_size.x = 172


func _pick(grid: Container, key: String, text: String, options: Array) -> void:
	_named_cell(grid, text)
	var o := OptionButton.new()
	for t: String in options:
		o.add_item(t)
	o.add_theme_font_size_override("font_size", 19)
	o.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	o.item_selected.connect(func(i: int) -> void: graphics.put(key, i))
	grid.add_child(o)
	_picks[key] = o


func _amount(grid: Container, key: String, text: String, least: float, most: float, form: String) -> void:
	_named_cell(grid, text)
	var row := _row(grid)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var s := HSlider.new()
	s.min_value = least
	s.max_value = most
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var l := Label.new()
	l.custom_minimum_size.x = 56
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	l.add_theme_font_size_override("font_size", 19)
	s.value_changed.connect(func(v: float) -> void:
		l.text = form % int(v)
		if graphics.values[key] != v:
			graphics.put(key, v))
	row.add_child(s)
	row.add_child(l)
	_picks[key] = s


func _switch(grid: Container, key: String, text: String) -> void:
	_named_cell(grid, text)
	var c := CheckButton.new()
	c.toggled.connect(func(on: bool) -> void:
		if graphics.values[key] != on:
			graphics.put(key, on))
	grid.add_child(c)
	_picks[key] = c


func _show_graphics() -> void:
	_preset.select(graphics.preset())
	for key: String in _picks:
		var p: Control = _picks[key]
		if p is OptionButton:
			p.select(graphics.values[key])
		elif p is CheckButton:
			p.set_pressed_no_signal(graphics.values[key])
		else:
			p.value = graphics.values[key]
			p.value_changed.emit(p.value)
		if Graphics.needs_modern(key) and not Graphics.modern():
			p.tooltip_text = "Needs the graphics mode Modern"
			if p is BaseButton:
				p.disabled = true


## Vorschlag des Leistungstests zeigen
func propose(found: Dictionary, report: String) -> void:
	_found = found
	_take.visible = not found.is_empty()
	_tabs.current_tab = _tabs.get_tab_idx_from_control(_preset.get_parent().get_parent().get_parent())
	if found.is_empty():
		_verdict.text = "Test skipped. You can start it here at any time."
		return
	_verdict.text = "Suggested for 60 fps: view %s, grass %s, shadows %s, resolution %d%%, %s.\n%s" % [Graphics.NAMES.distance[found.distance],
		Graphics.NAMES.grass[found.grass].to_lower(), Graphics.NAMES.shadows[found.shadows].to_lower(), found.scale, Graphics.NAMES.smoothing[found.smoothing], report]
	_take.grab_focus()


# --- Ton und Mikrofon ---------------------------------------------------------------

func _build_sound(page: VBoxContainer) -> void:
	_slider(page, "lautstaerke", "Master", 50.0, func(v: float) -> void: Sounds.set_volume(v / 100.0))
	for group: Array in [["stimmen", "Other players' voices", &"Stimmen"], ["antrieb", "Engine and vehicle", &"Antrieb"],
			["musik", "Music", &"Musik"], ["wind", "Wind", &"Wind"], ["umgebung", "Surroundings", &"Umgebung"], ["geraeusche", "Effects and boom", &"Effekte"]]:
		_slider(page, group[0], group[1], 50.0, func(v: float) -> void: Sounds.set_group(group[2], v / 100.0))
	_text(page, "Microphone", 26)
	# Wird nicht gespeichert: Nach dem Start ist das Mikrofon immer aus.
	_mic_on = CheckButton.new()
	_mic_on.text = "Microphone on (V key)"
	_mic_on.add_theme_font_size_override("font_size", SIZE)
	_mic_on.toggled.connect(mic.set_enabled)
	page.add_child(_mic_on)
	var row := _row(page)
	_text(row, "Device", SIZE)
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
	_slider(page, "empfindlichkeit", "Sensitivity", 85.0, func(v: float) -> void: mic.threshold = lerpf(0.12, 0.003, sqrt(v / 100.0)))
	_slider(page, "mikropegel", "Microphone gain", 50.0, func(v: float) -> void: mic.gain = pow(v / 50.0, 1.5))
	var level := _row(page)
	_text(level, "Level", SIZE)
	_meter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_meter.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_meter.show_percentage = false
	_meter.custom_minimum_size.y = 18
	level.add_child(_meter)
	_test = CheckButton.new()
	_test.text = "Hear myself (test)"
	_test.add_theme_font_size_override("font_size", SIZE)
	_test.toggled.connect(mic.set_testing)
	page.add_child(_test)
	mic.packet.connect(func(data: PackedByteArray) -> void:
		if mic.testing:
			_echo.push(data))
	_text(page, "Others can hear you up to %d m away, loudest up close. Headphones prevent an echo." % int(Net.VOICE_END), 19, 0.7)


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
	_text(page, "What happened, and what did you expect?", SIZE)
	_report.custom_minimum_size.y = 150
	_report.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	_report.placeholder_text = "Describe the bug so that it can be reproduced"
	_report.add_theme_font_size_override("font_size", 20)
	_report.text_changed.connect(func() -> void: _send.disabled = _report.text.strip_edges().length() < Reporter.LEAST or reporter.busy)
	page.add_child(_report)
	_details = _check(page, "technik", "Include these technical details", true, func(on: bool) -> void: _preview.modulate.a = 0.75 if on else 0.25)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size.y = 120
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_child(scroll)
	_preview.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_preview.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_preview.add_theme_font_size_override("font_size", 16)
	scroll.add_child(_preview)
	_wrapped(_text(page, "Your report becomes a public ticket on GitHub. Don't include names, addresses or passwords. Your player name is not sent.", 18, 0.8))
	var row := _row(page)
	_send = _button(row, "Send report", _send_report, 240)
	_send.disabled = true
	_ticket = _button(row, "View ticket", func() -> void: OS.shell_open(reporter.ticket), 180)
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
	_answer.text = "Sending ..."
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
			_update.text = "Version %s is out: %s" % [updater.version, "download now" if Updater.can_install() else "open page"]
		Updater.LOADING:
			_update.text = "Downloading: %d%%" % roundi(clampf(updater.progress(), 0.0, 1.0) * 100.0)
		Updater.READY:
			_update.text = "Done. Restart with version %s" % updater.version
		Updater.FAILED:
			_update.text = updater.problem + ". Open the download page"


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
		number.text = "%d%%" % v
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
