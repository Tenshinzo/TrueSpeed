extends SceneTree
## Aktualisierung: Versionen vergleichen, Antwort von GitHub lesen, Dateien tauschen und bei Fehlern zurück.
## godot --headless --path . -s tests/update.gd

var _fails := 0


func _ok(good: bool, what: String) -> void:
	_fails += int(not good)
	print("ok      " if good else "FEHLER  ", what)


func _initialize() -> void:
	_ok(Updater.newer("0.6.1", "0.6.0") and Updater.newer("0.10.0", "0.9.9") and not Updater.newer("0.6.0", "0.6.0") and not Updater.newer("0.5.9", "0.6.0"), "Versionen vergleichen")
	var u := Updater.new()
	u.read(JSON.stringify({tag_name = "v99.0.0", assets = []}))
	_ok(u.state == Updater.IDLE, "Release ohne Zip bleibt still")
	u.read(JSON.stringify({tag_name = "v99.0.0", assets = [{name = Updater.ASSET, browser_download_url = "https://x", digest = "sha256:00"}]}))
	_ok(u.state == Updater.AVAILABLE and u.version == "99.0.0", "Release mit Zip wird erkannt")
	u.free()

	var dir := OS.get_cache_dir().path_join("truespeed-update-test")
	DirAccess.make_dir_recursive_absolute(dir)
	_write(dir.path_join("TrueSpeed.exe"), "alt")
	var zip := dir.path_join("neu.zip")
	_pack(zip, {"TrueSpeed.exe": "neu", "Licenses/A.txt": "Text"})
	_ok(Updater.swap(zip, dir) == "", "Tauschen klappt")
	_ok(_read(dir.path_join("TrueSpeed.exe")) == "neu" and _read(dir.path_join("TrueSpeed.exe" + Updater.OLD)) == "alt" and _read(dir.path_join("Licenses/A.txt")) == "Text", "Neue Dateien liegen da, die alte ist zur Seite gelegt")
	_pack(zip, {"TrueSpeed.exe": "böse", "../weg.txt": "x"})
	_ok(Updater.swap(zip, dir) != "" and _read(dir.path_join("TrueSpeed.exe")) == "neu", "Unerwarteter Inhalt: alles wieder wie vorher")
	for f: String in ["TrueSpeed.exe", "TrueSpeed.exe" + Updater.OLD, "Licenses/A.txt", "neu.zip", "Licenses", ""]:
		DirAccess.remove_absolute(dir.path_join(f))
	print("Fehler gesamt: %d" % _fails)
	quit(mini(_fails, 1))


static func _pack(path: String, files: Dictionary) -> void:
	var z := ZIPPacker.new()
	z.open(path)
	for f: String in files:
		z.start_file(f)
		z.write_file(files[f].to_utf8_buffer())
		z.close_file()
	z.close()


static func _write(path: String, text: String) -> void:
	FileAccess.open(path, FileAccess.WRITE).store_string(text)


static func _read(path: String) -> String:
	return FileAccess.get_file_as_string(path)
