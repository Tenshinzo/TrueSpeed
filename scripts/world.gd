class_name World
extends Node
## Der Stand der Welt: was angezündet und gebaut ist. Alles liegt flach in data, als Schlüssel und Wert.
##
## Die Welt gehört dem Host. Nur er entscheidet und speichert, Gäste schicken Wünsche und bekommen
## einzelne Änderungen. Beim Betreten kommt einmal der ganze Stand.
##
## Schlüssel bisher:  "anchor/<Strecke>" = wer ihn angezündet hat,  "city/<Stadt>" = wer den Leuchtturm geholt hat

signal changed(key: String, value: Variant)     ## eine einzelne Änderung
signal replaced                                 ## andere Welt: alles neu anzeigen

const SAVE := "user://world.cfg"
const EVERY := 30.0
const GUEST_WISHES: Array[StringName] = [&"anchor"]
const MOST_KEYS := 4000
## Sonnentempo: [Name, Sekunden pro Tag]
const PACES: Array[Array] = [["Cosy", 2700.0], ["Normal", 1800.0], ["Hard", 1200.0]]

var save_path := SAVE
var data := {}
var pace := 1
var where := "base"              ## letzter sicherer Ort des Besitzers
var guest := false               ## zu Besuch: nichts speichern, nichts entscheiden
var daylight: Daylight
var cities: Cities
var fresh := true                ## diese Welt wurde gerade erst angelegt
var wish := Callable()           ## (kind, args) an den Host
var spread := Callable()         ## (key, value) an alle Gäste

var _wait := EVERY


func setup(d: Daylight, c: Cities) -> void:
	daylight = d
	cities = c


# --- Handeln -----------------------------------------------------------------------------

## Etwas in der Welt tun. Gäste fragen den Host, alle anderen entscheiden sofort.
func act(kind: StringName, args: Array, who: String) -> void:
	if guest:
		wish.call(kind, args)
	else:
		decide(kind, args, who)


## Nur beim Besitzer der Welt. Wünsche von Gästen kommen ungeprüft an, deshalb wird hier alles geprüft.
func decide(kind: StringName, args: Array, who: String) -> void:
	match kind:
		&"anchor":
			var c := cities.course(args[0]) if args.size() == 1 and args[0] is String else null
			if c == null or data.has("anchor/" + c.id):
				return
			put("anchor/" + c.id, who)
			var city := cities.city_of(c)
			for other in cities.anchors(city):
				if not data.has("anchor/" + other.id):
					return
			put("city/" + Cities.ALL[city].id, who)


func put(key: String, value: Variant) -> void:
	data[key] = value
	if not guest:
		if spread.is_valid():
			spread.call(key, value)
		save()
	changed.emit(key, value)


func has(key: String) -> bool:
	return data.has(key)


# --- Zu Besuch ----------------------------------------------------------------------------

## Stand der fremden Welt übernehmen. Die eigene ist gespeichert.
func enter(theirs: Dictionary, their_pace: int) -> void:
	save()
	guest = true
	data = clean(theirs)
	_set_pace(their_pace)
	replaced.emit()


func receive(key: String, value: Variant) -> void:
	if guest and _fits(key, value) and (data.has(key) or data.size() < MOST_KEYS):
		put(key, value)


## Wieder in die eigene Welt
func go_home() -> void:
	if guest:
		guest = false
		load_own()
		replaced.emit()


## Daten aus dem Netz: nur einfache Werte unter kurzen Schlüsseln
static func clean(raw: Dictionary) -> Dictionary:
	var out := {}
	for key: Variant in raw:
		if out.size() >= MOST_KEYS:
			break
		if key is String and _fits(key, raw[key]):
			out[key] = raw[key]
	return out


static func _fits(key: String, value: Variant) -> bool:
	return key.length() < 80 and (value is bool or value is int or value is float and is_finite(value) or value is String and value.length() < 200)


# --- Speichern -----------------------------------------------------------------------------

func load_own() -> void:
	data = {}
	where = "base"
	fresh = true
	_set_pace(1)
	var f := ConfigFile.new()
	if save_path and f.load(save_path) == OK:
		fresh = false
		data = clean(f.get_value("world", "data", {}))
		where = str(f.get_value("world", "where", "base"))
		_set_pace(int(f.get_value("world", "pace", 1)))
		daylight.sun_lon = float(f.get_value("world", "sun", 0.0))


## Erst daneben schreiben, dann tauschen: Ein Absturz beim Speichern lässt den alten Stand heil.
func save() -> void:
	if guest or not save_path or fresh:
		return
	_wait = EVERY
	var f := ConfigFile.new()
	f.set_value("world", "data", data)
	f.set_value("world", "where", where)
	f.set_value("world", "pace", pace)
	f.set_value("world", "sun", daylight.sun_lon)
	if f.save(save_path + ".new") == OK:
		DirAccess.rename_absolute(ProjectSettings.globalize_path(save_path + ".new"), ProjectSettings.globalize_path(save_path))


## Ganz neue Welt. Siegel und Bestzeiten gehören dem Spieler und bleiben.
func begin(p: int) -> void:
	data = {}
	where = "base"
	fresh = false
	_set_pace(p)
	save()
	replaced.emit()


func _set_pace(p: int) -> void:
	pace = clampi(p, 0, PACES.size() - 1)
	Daylight.day = PACES[pace][1]


func update(delta: float) -> void:
	_wait -= delta
	if _wait <= 0.0:
		_wait = EVERY
		save()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_EXIT_TREE:
		if daylight:
			save()
