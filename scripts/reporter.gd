class_name Reporter
extends Node
## Schickt Fehlermeldungen an die Vermittlung (Ordner server), die daraus ein Ticket auf GitHub macht.
## Der Zugang zu GitHub liegt nur dort, nie im Spiel.

signal done(ok: bool, text: String)

const LEAST := 10               ## so viele Zeichen braucht eine Meldung
const MOST := 4000
const TICKETS := "https://github.com/Tenshinzo/TrueSpeed/issues/"

var busy := false
var ticket := ""                ## Adresse des letzten Tickets

var _http := HTTPRequest.new()
var _log := Log.new()


## Merkt sich die letzten Fehler, die Godot meldet.
class Log extends Logger:
	var lines := PackedStringArray()
	var _lock := Mutex.new()

	func _log_error(function: String, file: String, line: int, code: String, rationale: String, _editor: bool, type: int, _traces: Array[ScriptBacktrace]) -> void:
		if type == ERROR_TYPE_WARNING:
			return
		var text := "%s (%s:%d, %s)" % [rationale if rationale else code, file.get_file(), line, function]
		_lock.lock()
		if not lines.has(text):
			lines.append(text)
			if lines.size() > 5:
				lines.remove_at(0)
		_lock.unlock()

	func all() -> PackedStringArray:
		_lock.lock()
		var out := lines.duplicate()
		_lock.unlock()
		return out


func _ready() -> void:
	_http.timeout = 20.0
	_http.body_size_limit = 65536
	_http.request_completed.connect(_on_answer)
	add_child(_http)
	OS.add_logger(_log)


func _exit_tree() -> void:
	OS.remove_logger(_log)


static func system() -> PackedStringArray:
	var size := DisplayServer.window_get_size()
	return ["Version %s, Protokoll %d%s" % [Updater.current(), Net.PROTOCOL, "" if OS.has_feature("template") else ", aus dem Quellcode"],
		"System: %s %s" % [OS.get_name(), OS.get_version()],
		"Grafik: %s, %s, %d x %d, %d Bilder/s" % [RenderingServer.get_video_adapter_name(), RenderingServer.get_current_rendering_method(), size.x, size.y, Engine.get_frames_per_second()]]


func problems() -> PackedStringArray:
	var out := PackedStringArray()
	for line in _log.all():
		out.append("Fehler: " + clean(line))
	return out


## Nimmt den Namen des Benutzerordners aus Pfaden heraus.
static func clean(text: String) -> String:
	var paths := RegEx.create_from_string("(?i)([a-z]:[\\\\/]+users|/home|/users)[\\\\/]+[^\\\\/\\s\"']+")
	return paths.sub(text, "~", true).left(300)


## Die Vermittlung nimmt Meldungen unter derselben Adresse an wie die Weltenliste.
static func address() -> String:
	var lobby := Online.address()
	return "" if lobby.is_empty() else "http" + lobby.trim_prefix("ws").trim_suffix("/ws") + "/report"


func send(text: String, details: String) -> void:
	if busy:
		return
	ticket = ""
	busy = true
	var body := JSON.stringify({text = text.strip_edges().left(MOST), details = details.left(MOST), version = Updater.current()})
	if address().is_empty() or _http.request(address(), ["Content-Type: application/json"], HTTPClient.METHOD_POST, body) != OK:
		_finish(false, "Die Meldung ging nicht raus. Dein Text bleibt stehen")


func _finish(ok: bool, text: String) -> void:
	busy = false
	done.emit(ok, text)


func _on_answer(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS:
		_finish(false, "Keine Verbindung. Dein Text bleibt stehen, versuch es gleich nochmal")
	elif code == 201:
		var data: Variant = JSON.parse_string(body.get_string_from_utf8())
		var number := int(data.get("number", 0)) if data is Dictionary else 0
		if number > 0:
			ticket = TICKETS + str(number)
		_finish(true, "Danke! Das ist Ticket Nr. %d" % number)
	elif code == 429:
		_finish(false, "Gerade kamen zu viele Meldungen. Dein Text bleibt stehen, versuch es später nochmal")
	elif code == 503 or code == 200 or code == 404:
		_finish(false, "Fehlermeldungen sind noch nicht eingerichtet")
	else:
		_finish(false, "GitHub hat die Meldung nicht angenommen. Versuch es später nochmal")
