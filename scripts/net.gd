class_name Net
extends Node
## Gemeinsame Sitzung: Einer hostet, die anderen hängen sich an ihn.
## Die Welt selbst ist bei allen gleich berechnet, übertragen werden nur Spieler, Uhrzeit, Chat und Stimme.
## Wie die Verbindung zustande kommt (lokales Netz oder Internet), ist dieser Klasse egal.

signal changed                          ## Status oder Spielerliste geändert
signal notice(text: String)
signal said(who: String, text: String, color: Color)
signal went_home                        ## Besuch zu Ende, zurück in die eigene Welt
signal granted(good: StringName, count: int)   ## Ware aus dem Lager des Hosts
signal trust_changed
signal given(from: int, kind: StringName, value: float)     ## Buff eines Mitspielers, siehe Team
signal told_tale(from: int, id: String)                     ## Geschichte, die jemand neben mir gehört hat
signal welcomed(place: Dictionary)      ## Startplatz neben dem Host

enum { SOLO, JOINING, GUEST, HOST }

const PROTOCOL := 11                     ## Hochzählen, sobald alte Versionen nicht mehr mitspielen können
const MAX_PLAYERS := 8
const PORT := 47800
const NAME_LENGTH := 18
const TEXT_LENGTH := 200
const NEAR := 3000.0                    ## Darunter volle Senderate, darüber reicht es für die Karte
const VOICE_FULL := 40.0                ## Bis hier in voller Lautstärke
const VOICE_END := 600.0                ## Ab hier unhörbar
const COLORS: Array[Color] = [Color(1.0, 0.42, 0.22), Color(1.0, 0.80, 0.20), Color(0.45, 0.90, 0.35), Color(0.25, 0.90, 0.85),
	Color(0.35, 0.60, 1.0), Color(0.70, 0.48, 1.0), Color(1.0, 0.45, 0.75), Color(0.95, 0.95, 0.95)]

## Gleichmäßige Uhr in Sekunden: läuft mit den Bildern mit, damit bei Mach 1 nichts zittert.
static var clock := 0.0

var state := SOLO
var world_name := ""
var my_name := "Runner"
var my_color := 0
var my_look := {hat = -1, face = 0, skin = 0, seals = 0}
var players := {}                       ## id -> {name, color}, ohne mich selbst
var remotes := {}                       ## id -> RemotePlayer
var muted := {}
var my_key := ""                        ## Kennung dieses Spielers, damit der Host Freunde wiedererkennt
var planet: Planet
var daylight: Daylight
var world: World
var runner: Runner
var voice_bus := &"Master"

var _password := ""
var _strikes := {}                      ## Host: Zeitpunkt der letzten Chatzeile je Spieler
var _waiting := {}                      ## Host: verbundene, aber noch nicht angemeldete Gegenstellen
var _keys := {}                         ## Host: Kennung je Spieler, wird nie weitergegeben
var _send_wait := 0.0
var _far_wait := 0.0
var _ping_wait := 0.0
var _sun_wait := 0.0
var _join_wait := 0.0
var _last_abs: Array[float] = [0.0, 0.0, 0.0]
var _moved := Vector3.ZERO


func _ready() -> void:
	multiplayer.peer_connected.connect(_on_peer)
	multiplayer.peer_disconnected.connect(_on_gone)
	multiplayer.connected_to_server.connect(func() -> void:
		_knock.rpc_id(1, PROTOCOL, _password, my_name, my_color, my_look, my_key))
	multiplayer.connection_failed.connect(func() -> void: _end("No connection to the host"))
	multiplayer.server_disconnected.connect(func() -> void: _end("Lost the connection to the host"))


# --- Sitzung beginnen und beenden ------------------------------------------------

func host(peer: MultiplayerPeer, title: String, password: String) -> void:
	leave()
	multiplayer.multiplayer_peer = peer
	state = HOST
	world_name = clean(title, 30)
	_password = password
	changed.emit()


func join(peer: MultiplayerPeer, password: String) -> void:
	leave()
	multiplayer.multiplayer_peer = peer
	state = JOINING
	_password = password
	_join_wait = 25.0
	changed.emit()


func leave() -> void:
	if state != SOLO:
		_end("")


func _end(why: String) -> void:
	if state == SOLO:
		return
	var visiting := state == GUEST
	state = SOLO
	for id: int in remotes.keys():
		_drop(id)
	players.clear()
	_waiting.clear()
	_strikes.clear()
	_keys.clear()
	muted.clear()
	var old := multiplayer.multiplayer_peer
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	if old:
		old.close()
	if visiting:
		world.go_home()
		went_home.emit()
	if why:
		notice.emit(why)
	changed.emit()


func active() -> bool:
	return state == GUEST or state == HOST


func kick(id: int) -> void:
	if state == HOST and players.has(id):
		_refuse(id, "The host removed you from the world")


static func clean(text: String, length: int) -> String:
	var out := ""
	for c in text.strip_edges():
		# Steuerzeichen und unsichtbare Richtungszeichen fallen weg.
		var u := c.unicode_at(0)
		if u >= 32 and u != 127 and not (u >= 0x200B and u <= 0x200F) and not (u >= 0x2028 and u <= 0x202E) and not (u >= 0x2066 and u <= 0x2069):
			out += c
	return out.left(length)


# --- Anmeldung ------------------------------------------------------------------

func _on_peer(id: int) -> void:
	# Ein Ortswechsel kann einen langsamen Rechner sekundenlang beschäftigen. Das ist noch kein Abbruch.
	if multiplayer.multiplayer_peer is ENetMultiplayerPeer:
		var peer := (multiplayer.multiplayer_peer as ENetMultiplayerPeer).get_peer(id)
		if peer:
			peer.set_timeout(64, 20000, 40000)
	if state == HOST:
		_waiting[id] = 8.0


func _on_gone(id: int) -> void:
	_waiting.erase(id)
	if state == HOST and players.has(id):
		_left.rpc(id)
		_left(id)


@rpc("any_peer", "reliable")
func _knock(protocol: int, password: String, who: String, color: int, look: Dictionary, key: String) -> void:
	var id := multiplayer.get_remote_sender_id()
	if state != HOST or players.has(id) or not _waiting.has(id):
		return
	if protocol != PROTOCOL:
		_refuse(id, "Different game versions. Please update both")
	elif _password and password != _password:
		_refuse(id, "Wrong password")
	elif players.size() >= MAX_PLAYERS - 1:
		_refuse(id, "The world is full")
	else:
		_waiting.erase(id)
		var all := players.duplicate()
		all[1] = {name = my_name, color = my_color, look = my_look}
		var place := {up = runner.up, fwd = runner.fwd, sun = daylight.sun_lon, clock = world.clock}
		_welcome.rpc_id(id, world_name, all, place, world.data, world.pace)
		var profile := _profile(who, color, look)
		for other: int in players:
			_joined.rpc_id(other, id, profile.name, profile.color, profile.look)
		_joined(id, profile.name, profile.color, profile.look)
		_keys[id] = clean(key, 40)
		_trust.rpc_id(id, trusts(id))


func _refuse(id: int, why: String) -> void:
	_refused.rpc_id(id, why)
	_waiting[id] = 0.6


## Aussehen aus dem Netz: nur bekannte Nummern
static func clean_look(raw: Variant) -> Dictionary:
	var out := {hat = -1, face = 0, skin = 0, seals = 0}
	if raw is Dictionary:
		for key: String in out:
			if raw.get(key) is int:
				out[key] = raw[key]
	out.hat = clampi(out.hat, -1, Journal.HATS.size() - 1)
	out.face = clampi(out.face, 0, Journal.FACES.size() - 1)
	out.skin = clampi(out.skin, 0, Boards.ALL.size() - 1)
	out.seals = clampi(out.seals, 0, Cities.ALL.size())
	return out


static func _profile(who: String, color: int, look: Variant) -> Dictionary:
	var text := clean(who, NAME_LENGTH)
	return {name = text if text else "Runner", color = clampi(color, 0, COLORS.size() - 1), look = clean_look(look)}


@rpc("authority", "reliable")
func _refused(why: String) -> void:
	_end(clean(why, 120))


@rpc("authority", "reliable")
func _welcome(title: String, all: Dictionary, place: Dictionary, stand: Dictionary, pace: int) -> void:
	if state != JOINING:
		return
	state = GUEST
	world.enter(stand, pace, place.clock if place.get("clock") is float and is_finite(place.clock) else 0.0)
	world_name = clean(title, 30)
	for id: Variant in all:
		if id is int and all[id] is Dictionary:
			_add(id, _profile(str(all[id].get("name", "")), int(all[id].get("color", 0)), all[id].get("look")))
	if place.get("sun") is float:
		daylight.sun_lon = place.sun
	if place.get("up") is Vector3 and place.get("fwd") is Vector3 and place.up.is_finite() and place.up.length() > 0.5 and place.fwd.is_finite():
		welcomed.emit(place)
	notice.emit("Welcome to “%s”" % world_name)
	changed.emit()


@rpc("authority", "reliable")
func _joined(id: int, who: String, color: int, look: Dictionary) -> void:
	_add(id, _profile(who, color, look))
	notice.emit("%s joined" % players[id].name)
	changed.emit()


@rpc("authority", "reliable")
func _left(id: int) -> void:
	if players.has(id):
		notice.emit("%s left" % players[id].name)
	_drop(id)
	changed.emit()


func _add(id: int, profile: Dictionary) -> void:
	if id == multiplayer.get_unique_id() or players.has(id):
		return
	players[id] = profile
	var r := RemotePlayer.new()
	r.title = profile.name
	r.color = COLORS[profile.color]
	r.planet = planet
	r.voice_bus = voice_bus
	remotes[id] = r
	add_child(r)
	r.dress(profile.look)


func _drop(id: int) -> void:
	players.erase(id)
	_keys.erase(id)
	if remotes.has(id):
		remotes[id].queue_free()
		remotes.erase(id)


# --- Laufend ----------------------------------------------------------------------

## Nach der eigenen Bewegung aufrufen, eye ist die Kamera.
func update(delta: float, eye: Vector3) -> void:
	var real := Time.get_ticks_usec() * 0.000001
	clock += delta
	clock = real if absf(real - clock) > 0.25 else lerpf(clock, real, 0.04)
	var here: Array[float] = [planet.ox + runner.position.x, planet.oy + runner.position.y, planet.oz + runner.position.z]
	_moved = Vector3(here[0] - _last_abs[0], here[1] - _last_abs[1], here[2] - _last_abs[2]) / maxf(delta, 0.001)
	_last_abs = here
	if state == SOLO:
		return
	if state == JOINING:
		_join_wait -= delta
		if _join_wait <= 0.0:
			_end("The host is not responding")
		return
	for id: int in _waiting.keys():
		_waiting[id] -= delta
		if _waiting[id] <= 0.0:
			_waiting.erase(id)
			if id in multiplayer.get_peers():
				multiplayer.multiplayer_peer.disconnect_peer(id)
			if players.has(id):
				_on_gone(id)

	_send_wait -= delta
	_far_wait -= delta
	if _send_wait <= 0.0:
		_send_wait = 0.05
		var all := _far_wait <= 0.0
		if all:
			_far_wait = 0.5
		var data := RemotePlayer.pack(runner, here, _moved)
		for id: int in remotes:
			if all or remotes[id].distance_to(runner.position) < NEAR:
				_state.rpc_id(id, data)
	_ping_wait -= delta
	if _ping_wait <= 0.0:
		_ping_wait = 2.0
		for id: int in remotes:
			_ping.rpc_id(id, Time.get_ticks_msec())
	if state == HOST:
		_sun_wait -= delta
		if _sun_wait <= 0.0:
			_sun_wait = 10.0
			for id: int in players:
				_sun.rpc_id(id, daylight.sun_lon, world.clock)
	for r: RemotePlayer in remotes.values():
		r.update(delta, eye, runner)


@rpc("any_peer", "unreliable", "call_remote", 1)
func _state(data: PackedByteArray) -> void:
	var r: RemotePlayer = remotes.get(multiplayer.get_remote_sender_id())
	if r:
		r.receive(data)


@rpc("any_peer", "unreliable")
func _ping(t: int) -> void:
	var id := multiplayer.get_remote_sender_id()
	if remotes.has(id):
		_pong.rpc_id(id, t)


@rpc("any_peer", "unreliable")
func _pong(t: int) -> void:
	var r: RemotePlayer = remotes.get(multiplayer.get_remote_sender_id())
	if r:
		r.set_ping((Time.get_ticks_msec() - t) * 0.001)


@rpc("authority", "unreliable")
func _sun(lon: float, time: float) -> void:
	if state == GUEST and is_finite(lon) and is_finite(time):
		daylight.sun_lon = lon
		world.clock = time


# --- Stand der Welt -----------------------------------------------------------------

## Der Host verschickt eine einzelne Änderung. Den ganzen Stand gibt es nur beim Betreten.
func spread(key: String, value: Variant) -> void:
	if state == HOST:
		for id: int in players:
			_change.rpc_id(id, key, value)


@rpc("authority", "reliable")
func _change(key: String, value: Variant) -> void:
	if state == GUEST:
		world.receive(key, value)


## Ein Gast möchte etwas tun
func wish(kind: StringName, args: Array) -> void:
	if state == GUEST:
		_wish.rpc_id(1, kind, args)


@rpc("any_peer", "reliable")
func _wish(kind: StringName, args: Array) -> void:
	var id := multiplayer.get_remote_sender_id()
	if state != HOST or not players.has(id) or args.size() > 8:
		return
	if kind == &"anchor":
		# Wer einen Anker anzünden will, muss am Ziel stehen.
		var c := world.cities.course(args[0]) if args.size() == 1 and args[0] is String else null
		if c == null or not remotes[id].known or remotes[id].dir.distance_to(c.dir_at(c.finish)) * Planet.RADIUS > 1500.0:
			return
	elif kind in [&"store", &"take"] and (not remotes[id].known or world.cities.haven_name(remotes[id].dir) == ""):
		return
	elif kind == &"put" and (args.size() != 3 or not args[1] is Vector3 or remotes[id].dir.distance_to(args[1]) * Planet.RADIUS > 300.0):
		return
	elif kind == &"donate" and args.size() == 2 and args[1] is Dictionary and args[1].keys().any(func(g: Variant) -> bool: return g != Goods.COINS) \
			and (not remotes[id].known or not world.near_site(str(args[0]), remotes[id].dir)):
		# Geld geht von überall, Material nur vor Ort. Was nicht ankommt, geht zurück.
		world.refund(args[1], id)
		return
	elif kind == &"dawn" and (not remotes[id].known or remotes[id].dir.y > -0.9):
		return
	elif kind == &"haul" and (not remotes[id].known or args.size() != 2 or not world.near_site(str(args[0]), remotes[id].dir)):
		return
	if kind in World.GUEST_WISHES or kind in World.FRIEND_WISHES and trusts(id):
		world.decide(kind, args, players[id].name, id)


# --- Freunde und Gäste -----------------------------------------------------------------

## Host: Darf dieser Spieler bauen und aus dem Lager nehmen?
func trusts(id: int) -> bool:
	return _keys.get(id, "") != "" and world.rights.has(_keys[id])


func set_trust(id: int, on: bool) -> void:
	if state != HOST or _keys.get(id, "") == "":
		return
	if on:
		world.rights[_keys[id]] = players[id].name
	else:
		world.rights.erase(_keys[id])
	world.save()
	_trust.rpc_id(id, on)
	changed.emit()


@rpc("authority", "reliable")
func _trust(on: bool) -> void:
	if state == GUEST:
		world.trusted = on
		trust_changed.emit()


## Ware aushändigen. from = 0 bin ich selbst
func grant(from: int, good: StringName, count: int) -> void:
	if from == 0:
		granted.emit(good, count)
	elif players.has(from):
		_grant.rpc_id(from, good, count)


@rpc("authority", "reliable")
func _grant(good: StringName, count: int) -> void:
	if state == GUEST and (Goods.known(good) and count <= 200 or good == Goods.COINS and count <= 20000) and count > 0:
		granted.emit(good, count)


# --- Miteinander ------------------------------------------------------------------------

func give(id: int, kind: StringName, value: float) -> void:
	if active() and remotes.has(id):
		_give.rpc_id(id, kind, value)


@rpc("any_peer", "reliable")
func _give(kind: StringName, value: float) -> void:
	var id := multiplayer.get_remote_sender_id()
	if players.has(id) and is_finite(value):
		given.emit(id, kind, value)


## Wer daneben steht, hört die Geschichte mit.
func share_tale(tale: String) -> void:
	for id: int in remotes:
		if remotes[id].known and remotes[id].distance_to(runner.position) < 40.0:
			_tale.rpc_id(id, tale)


@rpc("any_peer", "reliable")
func _tale(tale: String) -> void:
	var id := multiplayer.get_remote_sender_id()
	if remotes.has(id) and tale.length() < 20 and Tales.valid(tale) and remotes[id].distance_to(runner.position) < 200.0:
		told_tale.emit(id, tale)


# --- Geister und Staffel ---------------------------------------------------------------

const SLICE := 12000

signal ghost(who: String, course: String, time: float, tape: PackedByteArray)
signal ghost_wanted(id: int, course: String)
signal handed(from: int, parcel: Dictionary)
signal took_over(from: int)

var can_take := Callable()       ## Habe ich Platz für ein weiteres Paket?
var _tapes := {}                 ## Spieler -> angefangener Lauf


## Alle nach ihrem besten Lauf auf dieser Strecke fragen
func want_ghosts(course: String) -> void:
	if active():
		for id: int in remotes:
			_want_ghost.rpc_id(id, course)


@rpc("any_peer", "reliable")
func _want_ghost(course: String) -> void:
	var id := multiplayer.get_remote_sender_id()
	if remotes.has(id) and course.length() < 40:
		ghost_wanted.emit(id, course)


## In Stücken, damit kein einzelnes Paket zu groß wird. to = 0: an alle
func send_ghost(to: int, course: String, time: float, tape: PackedByteArray) -> void:
	if not active():
		return
	var small := tape.compress(FileAccess.COMPRESSION_DEFLATE)
	var parts := ceili(small.size() / float(SLICE))
	for id: int in remotes:
		if to == 0 or to == id:
			for k in parts:
				_ghost_part.rpc_id(id, course, time, tape.size(), k, parts, small.slice(k * SLICE, (k + 1) * SLICE))


@rpc("any_peer", "reliable")
func _ghost_part(course: String, time: float, full: int, k: int, parts: int, data: PackedByteArray) -> void:
	var id := multiplayer.get_remote_sender_id()
	if not players.has(id) or course.length() > 40 or full <= 0 or full > Ghosts.LARGEST or parts < 1 or parts > 40 or data.size() > SLICE:
		return
	if k == 0:
		_tapes[id] = {course = course, next = 0, data = PackedByteArray()}
	var t: Dictionary = _tapes.get(id, {})
	if t.is_empty() or t.course != course or t.next != k:
		_tapes.erase(id)
		return
	t.data.append_array(data)
	t.next += 1
	if t.next == parts:
		_tapes.erase(id)
		var tape: PackedByteArray = t.data.decompress(full, FileAccess.COMPRESSION_DEFLATE)
		if tape.size() == full:
			ghost.emit(players[id].name, course, time, tape)


## Staffel: ein Paket in voller Fahrt übergeben
func hand_over(id: int, parcel: Dictionary) -> void:
	if active() and remotes.has(id):
		_hand.rpc_id(id, parcel)


@rpc("any_peer", "reliable")
func _hand(parcel: Dictionary) -> void:
	var id := multiplayer.get_remote_sender_id()
	if players.has(id):
		var clean_one := Orders.checked(parcel, world.cities.country.towns.size())
		if clean_one and can_take.is_valid() and can_take.call():
			handed.emit(id, clean_one)
			_handed.rpc_id(id)


@rpc("any_peer", "reliable")
func _handed() -> void:
	var id := multiplayer.get_remote_sender_id()
	if players.has(id):
		took_over.emit(id)


## Neuer Hut oder neues Gesicht
func dress(look: Dictionary) -> void:
	my_look = look
	if active():
		for id: int in remotes:
			_dress.rpc_id(id, look)


@rpc("any_peer", "reliable")
func _dress(look: Dictionary) -> void:
	var id := multiplayer.get_remote_sender_id()
	if players.has(id):
		players[id].look = clean_look(look)
		remotes[id].dress(players[id].look)


# --- Chat und Stimme ----------------------------------------------------------------

func say(text: String) -> void:
	text = clean(text, TEXT_LENGTH)
	if text.is_empty() or not active():
		return
	if state == HOST:
		_spread(1, text)
	else:
		_say.rpc_id(1, text)


@rpc("any_peer", "reliable")
func _say(text: String) -> void:
	var id := multiplayer.get_remote_sender_id()
	if state != HOST or not players.has(id):
		return
	# Nicht mehr als etwa zwei Zeilen pro Sekunde und Spieler
	var now := Time.get_ticks_msec()
	if now - int(_strikes.get(id, -1000)) < 450:
		return
	_strikes[id] = now
	_spread(id, clean(text, TEXT_LENGTH))


func _spread(id: int, text: String) -> void:
	if text.is_empty():
		return
	for other: int in players:
		_said.rpc_id(other, id, text)
	_said(id, text)


@rpc("authority", "reliable")
func _said(id: int, text: String) -> void:
	if id == multiplayer.get_unique_id():
		said.emit(my_name, clean(text, TEXT_LENGTH), COLORS[my_color])
	elif players.has(id) and not muted.has(id):
		said.emit(players[id].name, clean(text, TEXT_LENGTH), COLORS[players[id].color])


## Sprachpaket nur an die schicken, die nah genug sind.
func send_voice(data: PackedByteArray) -> void:
	if not active():
		return
	for id: int in remotes:
		if remotes[id].distance_to(runner.position) < VOICE_END:
			_voice.rpc_id(id, data)


@rpc("any_peer", "unreliable", "call_remote", 2)
func _voice(data: PackedByteArray) -> void:
	var id := multiplayer.get_remote_sender_id()
	if remotes.has(id) and not muted.has(id):
		remotes[id].voice.push(data)
