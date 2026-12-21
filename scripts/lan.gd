class_name Lan
extends Node
## Welten im lokalen Netz finden: Gäste rufen in die Runde, Hosts antworten.

signal found                    ## Liste geändert

const FIRST_PORT := 47770       ## Ein Host nimmt den ersten freien Port, so gehen mehrere pro PC.
const PORTS := 4
const CALL := "TrueSpeed?"
const FORGET := 5.0

var sessions := {}              ## Schlüssel -> {name, players, most, locked, protocol, address, port, seen}
var searching := false

var _answer := PacketPeerUDP.new()
var _ask := PacketPeerUDP.new()
var _wait := 0.0
var _info := Callable()
var _id := ""


## info liefert ein Dictionary mit name, players, most, locked, protocol, port
func announce(info: Callable) -> void:
	stop_announcing()
	_id = "%08x" % (randi())
	_info = info
	for i in PORTS:
		if _answer.bind(FIRST_PORT + i) == OK:
			return
	push_warning("Kein freier Port für die Suche im lokalen Netz")


func stop_announcing() -> void:
	_answer.close()
	_info = Callable()


func search(on: bool) -> void:
	if on == searching:
		return
	searching = on
	_wait = 0.0
	if on:
		_ask.set_broadcast_enabled(true)
		_ask.bind(0)
	else:
		_ask.close()
		sessions.clear()


func _process(delta: float) -> void:
	if _info.is_valid():
		while _answer.get_available_packet_count() > 0:
			var text := _answer.get_packet().get_string_from_utf8()
			if text != CALL:
				continue
			_answer.set_dest_address(_answer.get_packet_ip(), _answer.get_packet_port())
			var data: Dictionary = _info.call()
			data.id = _id
			_answer.put_packet(JSON.stringify(data).to_utf8_buffer())
	if not searching:
		return
	_wait -= delta
	if _wait <= 0.0:
		_wait = 1.5
		for i in PORTS:
			for target: String in ["255.255.255.255", "127.0.0.1"]:
				_ask.set_dest_address(target, FIRST_PORT + i)
				_ask.put_packet(CALL.to_utf8_buffer())
	var new := false
	while _ask.get_available_packet_count() > 0:
		var raw := _ask.get_packet()
		if raw.size() < 600:
			new = _note(raw.get_string_from_utf8(), _ask.get_packet_ip()) or new
	var now := Time.get_ticks_msec() * 0.001
	for key: String in sessions.keys():
		if now - sessions[key].seen > FORGET:
			sessions.erase(key)
			new = true
	if new:
		found.emit()


func _note(text: String, ip: String) -> bool:
	var parser := JSON.new()
	if parser.parse(text) != OK or not parser.data is Dictionary:
		return false
	var d: Dictionary = parser.data
	var port := int(d.get("port", 0))
	if port < 1024 or port > 65535:
		return false
	# Derselbe Host kann über mehrere Adressen antworten, er zählt nur einmal.
	var key := str(d.get("id", "")).left(8)
	if sessions.has(key) and sessions[key].address != ip and ip == "127.0.0.1":
		sessions[key].seen = Time.get_ticks_msec() * 0.001
		return false
	var s := {name = Net.clean(str(d.get("name", "")), 30), players = int(d.get("players", 1)), most = int(d.get("most", 8)),
		locked = bool(d.get("locked", false)), protocol = int(d.get("protocol", 0)), address = ip, port = port,
		seen = Time.get_ticks_msec() * 0.001}
	var same: bool = sessions.has(key) and sessions[key].players == s.players and sessions[key].name == s.name
	sessions[key] = s
	return not same
