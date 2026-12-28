class_name Updater
extends Node
## Fragt beim Start auf GitHub nach einer neueren Version. Die fertige exe lädt sie von selbst, prüft die
## Prüfsumme, tauscht die Dateien aus und startet neu, wenn das gerade niemanden stört.

signal changed

enum { IDLE, AVAILABLE, LOADING, READY, FAILED }

const LATEST := "https://api.github.com/repos/Tenshinzo/TrueSpeed/releases/latest"
const PAGE := "https://github.com/Tenshinzo/TrueSpeed/releases/latest"
const ASSET := "TrueSpeed-Windows.zip"
const OLD := ".alt"             ## Endung der ausgetauschten Dateien bis zum nächsten Start
const MOST := 400 * 1024 * 1024
const NOTE := "user://update.cfg"
const AGAIN := 90.0             ## Sekunden bis zur nächsten Frage, solange die Datei auf GitHub noch fehlt
const TRIES := 8

var state := IDLE
var version := ""               ## neueste Version auf GitHub
var problem := ""
var automatic := true           ## von selbst laden und einbauen
var _tries := 0

var _http := HTTPRequest.new()
var _url := ""
var _sum := ""


static func current() -> String:
	return ProjectSettings.get_setting("application/config/version", "0.0.0")


## true in der exportierten Windows-Fassung, die sich selbst ersetzen kann
static func can_install() -> bool:
	return OS.has_feature("template") and OS.has_feature("windows")


func _ready() -> void:
	add_child(_http)
	_http.timeout = 15.0
	# Eigener Thread und große Stücke: Sonst hinge die Geschwindigkeit an der Bildrate.
	_http.use_threads = true
	_http.download_chunk_size = 1024 * 1024
	_clean_up()
	if DisplayServer.get_name() != "headless":
		check()


func check() -> void:
	_http.request_completed.connect(_on_answer, CONNECT_ONE_SHOT)
	if _http.request(LATEST, ["Accept: application/vnd.github+json", "User-Agent: TrueSpeed"]) != OK:
		_http.request_completed.disconnect(_on_answer)


func _on_answer(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	# Ohne Netz oder ohne Veröffentlichung bleibt es einfach still.
	if result == HTTPRequest.RESULT_SUCCESS and code == 200:
		read(body.get_string_from_utf8())


func read(text: String) -> void:
	var data: Variant = JSON.parse_string(text)
	if not data is Dictionary:
		return
	version = str(data.get("tag_name", "")).trim_prefix("v").left(20)
	if not newer(version, current()):
		return
	for a: Variant in data.get("assets", []):
		if a is Dictionary and a.get("name") == ASSET:
			_url = str(a.get("browser_download_url", ""))
			_sum = str(a.get("digest", "")).trim_prefix("sha256:")
	if _url.is_empty():
		# Gerade erst veröffentlicht, die Zip wird noch gebaut.
		_tries += 1
		if is_inside_tree() and _tries < TRIES:
			get_tree().create_timer(AGAIN).timeout.connect(check)
		return
	state = AVAILABLE
	changed.emit()
	if automatic and can_install() and not _tried(version):
		install()


static func newer(a: String, b: String) -> bool:
	var x := a.split(".")
	var y := b.split(".")
	for i in 3:
		var p := int(x[i]) if i < x.size() else 0
		var q := int(y[i]) if i < y.size() else 0
		if p != q:
			return p > q
	return false


## Jede Version wird nur einmal von selbst eingebaut. Klappt es nicht, bleibt der Knopf im Menü.
func _tried(v: String) -> bool:
	var f := ConfigFile.new()
	f.load(NOTE)
	if f.get_value("update", "version", "") == v:
		return true
	f.set_value("update", "version", v)
	f.save(NOTE)
	return false


func set_automatic(on: bool) -> void:
	automatic = on
	if on and state == AVAILABLE and can_install() and not _tried(version):
		install()


func progress() -> float:
	return float(_http.get_downloaded_bytes()) / maxf(_http.get_body_size(), 1.0)


## Lädt und tauscht aus. Ohne Prüfsumme oder außerhalb der exe öffnet sich nur die Seite.
func install() -> void:
	if not can_install() or _sum.length() != 64 or not _url.begins_with("https://github.com/Tenshinzo/TrueSpeed/"):
		OS.shell_open(PAGE)
		return
	state = LOADING
	changed.emit()
	var file := OS.get_user_data_dir().path_join("update.zip")
	_http.timeout = 0.0
	_http.body_size_limit = MOST
	_http.download_file = file
	_http.request_completed.connect(func(result: int, code: int, _h: PackedStringArray, _b: PackedByteArray) -> void:
		_http.download_file = ""
		if result != HTTPRequest.RESULT_SUCCESS or code != 200:
			_fail("The download failed")
		elif FileAccess.get_sha256(file) != _sum:
			_fail("The downloaded file is damaged")
		else:
			var why := swap(file, OS.get_executable_path().get_base_dir())
			if why:
				_fail(why)
			else:
				state = READY
				print("Update auf %s eingebaut" % version)
				changed.emit()
		DirAccess.remove_absolute(file), CONNECT_ONE_SHOT)
	if _http.request(_url, ["User-Agent: TrueSpeed"]) != OK:
		_fail("The download failed")


func _fail(why: String) -> void:
	problem = why
	push_warning("Update auf %s: %s" % [version, why])
	state = FAILED
	changed.emit()


## Windows lässt laufende Programme umbenennen, aber nicht überschreiben. Also erst zur Seite, dann neu.
## Gibt eine Fehlermeldung zurück oder nichts. Bei Fehlern liegt danach wieder der alte Stand da.
static func swap(zip: String, folder: String) -> String:
	var reader := ZIPReader.new()
	if reader.open(zip) != OK:
		return "The downloaded file can't be opened"
	var done: Array[String] = []
	var why := ""
	for file in reader.get_files():
		if file.ends_with("/"):
			continue
		if file.contains("..") or file.contains(":") or file.begins_with("/") or file.contains("\\"):
			why = "The downloaded file has unexpected content"
			break
		var target := folder.path_join(file)
		DirAccess.make_dir_recursive_absolute(target.get_base_dir())
		if FileAccess.file_exists(target):
			DirAccess.remove_absolute(target + OLD)
			if DirAccess.rename_absolute(target, target + OLD) != OK:
				why = "The game folder is write-protected"
				break
		done.append(target)
		var out := FileAccess.open(target, FileAccess.WRITE)
		if out == null or not out.store_buffer(reader.read_file(file)):
			why = "The game folder is write-protected or full"
			break
		out.close()
	reader.close()
	if why:
		for target in done:
			DirAccess.remove_absolute(target)
			if FileAccess.file_exists(target + OLD):
				DirAccess.rename_absolute(target + OLD, target)
	return why


func restart() -> void:
	OS.create_process(OS.get_executable_path(), [])
	get_tree().quit()


func _clean_up() -> void:
	if not can_install():
		return
	var folder := OS.get_executable_path().get_base_dir()
	for file in DirAccess.get_files_at(folder):
		if file.ends_with(OLD):
			DirAccess.remove_absolute(folder.path_join(file))
