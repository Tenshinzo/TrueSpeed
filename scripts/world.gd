class_name World
extends Node
## Der Stand der Welt: was angezündet und gebaut ist. Alles liegt flach in data, als Schlüssel und Wert.
##
## Die Welt gehört dem Host. Nur er entscheidet und speichert, Gäste schicken Wünsche und bekommen
## einzelne Änderungen. Beim Betreten kommt einmal der ganze Stand.
##
## store/<Ware> = Anzahl im Lager,  job/<Platz> = "Rezept|Ende|Name",  base/<Ausbau> = true,
## put/<Nummer> = Aufgestelltes, siehe Camps. Ein leerer Text löscht den Schlüssel.
##
## Schlüssel aus Etappe 3:  "anchor/<Strecke>" = wer ihn angezündet hat,  "city/<Stadt>" = wer den Leuchtturm geholt hat

signal changed(key: String, value: Variant)     ## eine einzelne Änderung
signal replaced                                 ## andere Welt: alles neu anzeigen

const SAVE := "user://world.cfg"
const EVERY := 30.0
const GUEST_WISHES: Array[StringName] = [&"anchor", &"store", &"put"]
## Das dürfen nur Freunde des Hosts
const FRIEND_WISHES: Array[StringName] = [&"take", &"craft"]
const MOST_PUT := 40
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
var clock := 0.0                 ## Spielzeit dieser Welt in Sekunden
var rights := {}                 ## Kennung eines Spielers -> Name, nur beim Host
var trusted := true              ## Darf ich hier bauen und aus dem Lager nehmen?
var grant := Callable()          ## (Spieler, Ware, Anzahl): Ware aushändigen
var fresh := true                ## diese Welt wurde gerade erst angelegt
var wish := Callable()           ## (kind, args) an den Host
var spread := Callable()         ## (key, value) an alle Gäste

var _wait := EVERY
var _second := 0.0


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
func decide(kind: StringName, args: Array, who: String, from := 0) -> void:
	match kind:
		&"store":
			_decide_store(args)
		&"take":
			_decide_take(args, from)
		&"craft":
			_decide_craft(args, who)
		&"put":
			_decide_put(args)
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
	if value is String and value == "":
		data.erase(key)
	else:
		data[key] = value
	if not guest:
		if spread.is_valid():
			spread.call(key, value)
		# Gespeichert wird im nächsten Augenblick, gesammelt für alle Änderungen dieses Bildes
		_wait = minf(_wait, 0.2)
	changed.emit(key, value)


## Verwahrte Anzahl einer Ware
func stock(good: StringName) -> int:
	return int(data.get("store/" + good, 0))


func _change_stock(good: StringName, by: int) -> void:
	put("store/" + good, maxi(0, stock(good) + by))


## Alles bezahlbar?
func can_pay(cost: Dictionary) -> bool:
	for g: StringName in cost:
		if stock(g) < cost[g]:
			return false
	return true


func slots() -> int:
	return 2 if has("base/bench") else 1


func jobs() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i in 2:
		var p := str(data.get("job/%d" % i, "")).split("|")
		if p.size() == 3 and Goods.RECIPES.has(StringName(p[0])):
			out.append({slot = i, recipe = StringName(p[0]), ends = float(p[1]), who = p[2]})
	return out


## "" = lässt sich herstellen, sonst der Grund dagegen
func craft_block(id: StringName) -> String:
	var r: Dictionary = Goods.RECIPES[id]
	if cities.count_lit() < r.cities:
		return "Light up %d %s first" % [r.cities, "city" if r.cities == 1 else "cities"]
	if r.has("base") and (has("base/" + r.base) or jobs().any(func(j: Dictionary) -> bool: return j.recipe == id)):
		return "Already built"
	if not trusted:
		return "Only for friends of the host"
	if not can_pay(r.cost):
		return "Not enough materials"
	if jobs().size() >= slots():
		return "The workbench is busy"
	return ""


func _decide_store(args: Array) -> void:
	if args.size() != 1 or not args[0] is Dictionary or args[0].size() > 20:
		return
	for g: Variant in args[0]:
		var n: Variant = args[0][g]
		if (g is StringName or g is String) and n is int and n > 0 and n <= 200 and Goods.known(g) and not StringName(g) in Goods.GEAR:
			_change_stock(StringName(g), n)


func _decide_take(args: Array, from: int) -> void:
	if args.size() != 2 or not (args[0] is StringName or args[0] is String) or not args[1] is int:
		return
	var g := StringName(args[0])
	var n: int = mini(args[1], stock(g))
	if n > 0 and Goods.known(g):
		_change_stock(g, -n)
		grant.call(from, g, n)


func _decide_craft(args: Array, who: String) -> void:
	if args.size() != 1 or not (args[0] is StringName or args[0] is String) or not Goods.RECIPES.has(StringName(args[0])):
		return
	var id := StringName(args[0])
	var mine := trusted
	trusted = true
	var block := craft_block(id)
	trusted = mine
	if block:
		return
	var r: Dictionary = Goods.RECIPES[id]
	for g: StringName in r.cost:
		_change_stock(g, -r.cost[g])
	for i in slots():
		if not has("job/%d" % i):
			put("job/%d" % i, "%s|%.1f|%s" % [id, clock + r.time, who.replace("|", "")])
			return


func _decide_put(args: Array) -> void:
	if args.size() != 3 or not (args[0] is StringName or args[0] is String) or not args[1] is Vector3 or not args[2] is Vector3:
		return
	var ends := clock + (Goods.FLARE_TIME if args[0] == &"flare" else Daylight.day)
	var text := Camps.write(StringName(args[0]), args[1], ends, args[2])
	if Camps.read("", text) == null or data.keys().filter(func(k: String) -> bool: return k.begins_with("put/")).size() >= MOST_PUT:
		return
	var k := 0
	while has("put/%d" % k):
		k += 1
	put("put/%d" % k, text)


## Fertige Aufträge der Werkstatt und abgebrannte Lichter
func _tick() -> void:
	for j in jobs():
		if clock >= j.ends:
			var r: Dictionary = Goods.RECIPES[j.recipe]
			put("job/%d" % j.slot, "")
			if r.has("base"):
				put("base/" + r.base, true)
			else:
				_change_stock(r.gives, r.count)
	for key: String in data.keys():
		if key.begins_with("put/"):
			var p := str(data[key]).split("|")
			if p.size() < 5 or clock > float(p[4]):
				put(key, "")


func has(key: String) -> bool:
	return data.has(key)


# --- Zu Besuch ----------------------------------------------------------------------------

## Stand der fremden Welt übernehmen. Die eigene ist gespeichert.
func enter(theirs: Dictionary, their_pace: int, their_clock := 0.0) -> void:
	save()
	guest = true
	trusted = false
	clock = their_clock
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
		trusted = true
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
	clock = 0.0
	rights = {}
	fresh = true
	_set_pace(1)
	var f := ConfigFile.new()
	if save_path and f.load(save_path) == OK:
		fresh = false
		data = clean(f.get_value("world", "data", {}))
		where = str(f.get_value("world", "where", "base"))
		clock = float(f.get_value("world", "clock", 0.0))
		rights = f.get_value("world", "rights", {})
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
	f.set_value("world", "clock", clock)
	f.set_value("world", "rights", rights)
	f.set_value("world", "sun", daylight.sun_lon)
	if f.save(save_path + ".new") == OK:
		DirAccess.rename_absolute(ProjectSettings.globalize_path(save_path + ".new"), ProjectSettings.globalize_path(save_path))


## Ganz neue Welt. Siegel und Bestzeiten gehören dem Spieler und bleiben.
func begin(p: int) -> void:
	data = {}
	where = "base"
	clock = 0.0
	fresh = false
	_set_pace(p)
	save()
	replaced.emit()


func _set_pace(p: int) -> void:
	pace = clampi(p, 0, PACES.size() - 1)
	Daylight.day = PACES[pace][1]


func update(delta: float) -> void:
	clock += delta
	_second -= delta
	if _second <= 0.0 and not guest:
		_second = 0.5
		_tick()
	_wait -= delta
	if _wait <= 0.0:
		_wait = EVERY
		save()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_EXIT_TREE:
		if daylight:
			save()
