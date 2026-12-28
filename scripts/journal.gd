class_name Journal
extends Node
## Was dem Spieler selbst gehört und in jeder Welt bei ihm bleibt: gehörte Geschichten, Hüte und Gesichter.

signal changed
signal learned(id: String)

const SAVE := "user://journal.cfg"
const NONE := &""

## Hüte je Ort in der Reihenfolge des Country, danach die besonderen
const HATS: Array[Dictionary] = [
	{id = &"straw", title = "Straw Hat"}, {id = &"bobble", title = "Bobble Hat"}, {id = &"top", title = "Top Hat"},
	{id = &"lantern", title = "Lantern Hat"}, {id = &"flowers", title = "Flower Crown"}, {id = &"cone", title = "Road Cone"},
	{id = &"sunflower", title = "Sunflower"}, {id = &"propeller", title = "Propeller Cap"}, {id = &"wrap", title = "Desert Wrap"},
	{id = &"captain", title = "Captain's Cap"}, {id = &"bucket", title = "Well Bucket"}, {id = &"mill", title = "Little Mill"},
	{id = &"feather", title = "Falcon Feather"}, {id = &"beehive", title = "Beehive"}, {id = &"acorn", title = "Acorn"},
	{id = &"wizard", title = "Fog Wizard"}, {id = &"tricorn", title = "Tricorn"}, {id = &"stars", title = "Star Boppers"},
	{id = &"crown", title = "Crown of Light"}, {id = &"halo", title = "Storykeeper's Halo"},
]
const CROWN := 18                ## für die Meisterprüfung
const HALO := 19                 ## für das vollständige Logbuch
## Gesicht 0 hat jeder, 1 bis 18 gehören zu den Orten, das letzte zum Logbuch
const FACES: Array[String] = ["Smile", "Determined", "Puppy", "Scribble", "Visor", "Little Sun", "Sunflower Eyes", "Aviator", "Sand Squint", "Moustache",
	"Teardrop", "Gears", "Falcon", "Busy Bee", "Bear", "Ghost", "Sea Dog", "Starry", "Champion", "Keeper"]

var save_path := SAVE
var tales := {}                  ## Kennung -> wann gehört, in Reihenfolge
var hats: Array[int] = []        ## Nummern in HATS
var faces: Array[int] = [0]
var skins: Array[int] = [0]
var hat := -1
var face := 0
var skin := 0
var seals := 0                   ## Zahl der eigenen Siegel, gehört dem Zeitlauf und reist mit dem Aussehen


func load_file() -> void:
	var f := ConfigFile.new()
	if save_path and f.load(save_path) == OK:
		for id: Variant in f.get_value("journal", "tales", []):
			if id is String and Tales.valid(id):
				tales[id] = tales.size()
		hats.assign(_whole(f.get_value("journal", "hats", []), HATS.size()))
		faces.assign(_whole(f.get_value("journal", "faces", [0]), FACES.size()))
		skins.assign(_whole(f.get_value("journal", "skins", [0]), Boards.ALL.size()))
		if 0 not in faces:
			faces.append(0)
		if 0 not in skins:
			skins.append(0)
		hat = int(f.get_value("journal", "hat", -1))
		face = int(f.get_value("journal", "face", 0))
		skin = int(f.get_value("journal", "skin", 0))
		if hat not in hats:
			hat = -1
		if face not in faces:
			face = 0
		if skin not in skins:
			skin = 0
	changed.emit()


static func _whole(raw: Variant, most: int) -> Array[int]:
	var out: Array[int] = []
	if raw is Array:
		for v: Variant in raw:
			if v is int and v >= 0 and v < most and v not in out:
				out.append(v)
	return out


func store() -> void:
	if save_path:
		var f := ConfigFile.new()
		f.set_value("journal", "tales", tales.keys())
		for key: String in ["hats", "faces", "skins", "hat", "face", "skin"]:
			f.set_value("journal", key, get(key))
		f.save(save_path)
	changed.emit()


func learn(id: String) -> bool:
	if tales.has(id) or not Tales.valid(id):
		return false
	tales[id] = tales.size()
	if tales.size() == Tales.total():
		_add(hats, HALO)
		_add(faces, FACES.size() - 1)
	store()
	learned.emit(id)
	return true


func complete() -> bool:
	return tales.size() >= Tales.total()


## Was jemand in diesem Ort als Nächstes erzählt, "" = nichts Neues
func next_tale(town: int) -> String:
	if town >= Tales.TOWNS.size():
		return ""
	if not tales.has(Tales.VILLAGE % [town, 0]):
		return Tales.VILLAGE % [town, 0]
	if not tales.has(Tales.VILLAGE % [town, 1]) and tales.size() >= Tales.LATER:
		return Tales.VILLAGE % [town, 1]
	return ""


static func _add(list: Array[int], what: int) -> void:
	if what not in list:
		list.append(what)


## So sehen mich die anderen
func look() -> Dictionary:
	return {hat = hat, face = face, skin = skin, seals = seals}


func give_hat(i: int) -> void:
	_add(hats, i)
	hat = i
	store()


func give_face(i: int) -> void:
	_add(faces, i)
	face = i
	store()


func give_skin(i: int) -> void:
	_add(skins, i)
	skin = i
	store()


## Verdientes Gefährt, ohne es gleich anzulegen. false = schon da
func earn_skin(i: int) -> bool:
	if i in skins:
		return false
	_add(skins, i)
	store()
	return true


## Nächstes oder voriges eigenes Stück. what = hat, face oder skin
func turn(what: String, by: int) -> void:
	var own: Array[int] = []
	if what == "hat":
		own.append(-1)
	own.append_array(get({hat = "hats", face = "faces", skin = "skins"}[what]))
	own.sort()
	set(what, own[posmod(own.find(get(what)) + by, own.size())])
	store()


static func hat_price(town: int) -> int:
	return 220 + town % 5 * 60


static func face_price(town: int) -> int:
	return 120 + town % 4 * 40


static func hat_title(i: int) -> String:
	return HATS[i].title if i >= 0 else "No hat"
