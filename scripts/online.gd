class_name Online
extends Node
## Welten übers Internet: Eine kleine Vermittlung (Ordner server) führt die Liste und stellt die
## Spieler einander vor. Danach steht eine direkte WebRTC-Verbindung zwischen Gast und Host.

signal found                            ## Liste oder Erreichbarkeit geändert
signal connected(peer: MultiplayerPeer) ## bereit für Net.host() oder Net.join()
signal failed(why: String)

enum { OFF, SEARCH, HOSTING, JOINING }

## Kanal 1 Bewegung, Kanal 2 Stimme
const CHANNELS := [MultiplayerPeer.TRANSFER_MODE_UNRELIABLE, MultiplayerPeer.TRANSFER_MODE_UNRELIABLE]

var sessions: Array[Dictionary] = []
var mode := OFF
var reachable := false
var info := Callable()                  ## liefert name, players, most, locked, protocol

var _socket: WebSocketPeer
var _open := false
var _target := ""
var _rtc: WebRTCMultiplayerPeer
var _links := {}                        ## id -> WebRTCPeerConnection
var _early := {}                        ## Kandidaten, die vor der Beschreibung ankamen
var _described := {}
var _list_wait := 0.0
var _ping_wait := 0.0
var _retry := 0.0
var _players := 0


static func address() -> String:
	var own := OS.get_environment("TRUESPEED_LOBBY")
	return own if own else str(ProjectSettings.get_setting("truespeed/lobby", ""))


## Die Vermittlung ist eingetragen und die WebRTC-Erweiterung geladen.
static func available() -> bool:
	return address() != "" and ClassDB.class_exists("WebRTCLibPeerConnection")


func search(on: bool) -> void:
	if on and mode == OFF and available():
		mode = SEARCH
		_connect()
	elif not on and mode == SEARCH:
		stop()


func host(what: Callable) -> void:
	stop()
	info = what
	mode = HOSTING
	_connect()


func join(id: String) -> void:
	stop()
	mode = JOINING
	_target = id
	_connect()


func stop() -> void:
	mode = OFF
	_close()
	_rtc = null
	_links.clear()
	_early.clear()
	_described.clear()
	sessions.clear()


## Der Gast ist drin und braucht die Vermittlung nicht mehr.
func arrived() -> void:
	if mode == JOINING:
		_close()
		mode = OFF


func _connect() -> void:
	_close()
	_socket = WebSocketPeer.new()
	_socket.inbound_buffer_size = 1 << 17
	_list_wait = 0.0
	_ping_wait = 0.0
	if _socket.connect_to_url(address()) != OK:
		_lost()


func _close() -> void:
	_open = false
	if _socket:
		_socket.close()
		_socket = null


func _lost() -> void:
	_socket = null
	_open = false
	reachable = false
	_retry = 5.0
	found.emit()
	# Wer schon hostet, spielt weiter und meldet sich später neu an.
	if mode == JOINING or mode == HOSTING and _rtc == null:
		stop()
		failed.emit("Die Vermittlung ist gerade nicht erreichbar")


func _process(delta: float) -> void:
	if mode == OFF:
		return
	if _socket == null:
		_retry -= delta
		if _retry <= 0.0:
			_connect()
		return
	_socket.poll()
	match _socket.get_ready_state():
		WebSocketPeer.STATE_CLOSED:
			_lost()
			return
		WebSocketPeer.STATE_OPEN:
			pass
		_:
			return
	if not _open:
		_open = true
		reachable = true
		if mode == HOSTING:
			var d: Dictionary = info.call()
			d.t = "host"
			_players = d.players
			_send(d)
		elif mode == JOINING:
			_send({t = "join", id = _target})
	_ping_wait -= delta
	if _ping_wait <= 0.0:
		_ping_wait = 30.0
		_socket.send_text("ping")
	_list_wait -= delta
	if _list_wait <= 0.0:
		_list_wait = 4.0
		if mode == SEARCH:
			_send({t = "list"})
		elif mode == HOSTING and _rtc and int(info.call().players) != _players:
			_players = info.call().players
			_send({t = "update", players = _players})
	while _socket and _socket.get_available_packet_count() > 0:
		var text := _socket.get_packet().get_string_from_utf8()
		if text != "pong":
			var data: Variant = JSON.parse_string(text)
			if data is Dictionary:
				_receive(data)


func _send(data: Dictionary) -> void:
	if _socket and _open:
		_socket.send_text(JSON.stringify(data))


func _receive(m: Dictionary) -> void:
	match m.get("t"):
		"list":
			sessions.clear()
			for w: Variant in m.get("worlds", []):
				if w is Dictionary:
					sessions.append({id = str(w.get("id", "")), name = Net.clean(str(w.get("name", "")), 30), players = int(w.get("players", 1)),
						most = int(w.get("most", 8)), locked = bool(w.get("locked", false)), protocol = int(w.get("protocol", 0))})
			found.emit()
		"hosting":
			if _rtc == null:
				_rtc = WebRTCMultiplayerPeer.new()
				_rtc.create_server(CHANNELS)
				connected.emit(_rtc)
		"joined":
			_rtc = WebRTCMultiplayerPeer.new()
			_rtc.create_client(int(m.peer), CHANNELS)
			_link(1, m.get("ice", []))
			connected.emit(_rtc)
		"peer":
			var id := int(m.peer)
			if _rtc and id > 1 and not _rtc.has_peer(id):
				var link := _link(id, m.get("ice", []))
				if link:
					link.create_offer()
		"signal":
			if m.get("data") is Dictionary:
				_signal(int(m.get("peer", 0)), m.data)
		"gone":
			stop()
			failed.emit("Diese Welt gibt es nicht mehr")


func _link(id: int, ice: Variant) -> WebRTCPeerConnection:
	var c := WebRTCPeerConnection.new()
	if c.initialize({iceServers = ice if ice is Array else []}) != OK:
		return null
	c.session_description_created.connect(func(type: String, sdp: String) -> void:
		c.set_local_description(type, sdp)
		_send({t = "signal", peer = id, data = {type = type, sdp = sdp}}))
	c.ice_candidate_created.connect(func(media: String, index: int, candidate: String) -> void:
		_send({t = "signal", peer = id, data = {media = media, index = index, candidate = candidate}}))
	_rtc.add_peer(c, id)
	_links[id] = c
	_early[id] = []
	_described.erase(id)
	return c


func _signal(id: int, d: Dictionary) -> void:
	var c: WebRTCPeerConnection = _links.get(id)
	if c == null:
		return
	if d.get("sdp") is String and str(d.get("type")) in ["offer", "answer"]:
		c.set_remote_description(d.type, d.sdp)
		_described[id] = true
		for e: Dictionary in _early[id]:
			_candidate(c, e)
		_early[id].clear()
	elif d.get("candidate") is String:
		if _described.has(id):
			_candidate(c, d)
		elif _early[id].size() < 40:
			_early[id].append(d)


func _candidate(c: WebRTCPeerConnection, d: Dictionary) -> void:
	c.add_ice_candidate(str(d.get("media", "")), int(d.get("index", 0)), d.candidate)


## Aufräumen, wenn ein Gast die Welt verlassen hat
func forget(id: int) -> void:
	_links.erase(id)
	_early.erase(id)
	_described.erase(id)
