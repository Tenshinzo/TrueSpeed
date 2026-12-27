class_name Pack
extends Node
## Was der Spieler selbst dabeihat: die Tasche mit Rohstoffen und Werkzeug und die angelegte Ausrüstung.
## Die Tasche gehört zur Welt, in der man gerade ist, und geht beim Verblassen verloren. Ausrüstung bleibt immer.

signal changed
signal got(good: StringName, count: int)

const SAVE := "user://pack.cfg"

var save_path := SAVE
var bag := {}                    ## Ware -> Anzahl
var gear := {}                   ## Ausrüstung -> true
var _home := {}                  ## eigene Tasche, solange man zu Besuch ist
var _away := false


func room() -> int:
	return (40 if gear.has(&"bags") else 20) - count()


func count() -> int:
	var n := 0
	for g: StringName in bag:
		n += bag[g]
	return n


func has(good: StringName) -> int:
	return bag.get(good, 0)


## Legt hinein, was passt, und meldet, wie viel es war. force = auch über den Rand
func add(good: StringName, n: int, force := false) -> int:
	if good in Goods.GEAR:
		gear[good] = true
		_store()
		changed.emit()
		return n
	if not force:
		n = mini(n, room())
	if n <= 0:
		return 0
	bag[good] = has(good) + n
	_store()
	changed.emit()
	got.emit(good, n)
	return n


func use(good: StringName, n := 1) -> bool:
	if has(good) < n:
		return false
	bag[good] -= n
	if bag[good] <= 0:
		bag.erase(good)
	_store()
	changed.emit()
	return true


## Gibt alles heraus. only_goods = Werkzeug bleibt in der Tasche
func take_all(only_goods := false) -> Dictionary:
	var out := {}
	for g: StringName in bag.keys():
		if not only_goods or not g in Goods.TOOLS:
			out[g] = bag[g]
			bag.erase(g)
	_store()
	changed.emit()
	return out


func give_back(list: Dictionary) -> void:
	for g: Variant in list:
		if (g is StringName or g is String) and Goods.known(g):
			add(StringName(g), int(list[g]), true)


## Material bleibt in seiner Welt.
func visit() -> void:
	if not _away:
		_home = bag
		bag = {}
		_away = true
		changed.emit()


func home() -> void:
	if _away:
		bag = _home
		_away = false
		_store()
		changed.emit()


func clear() -> void:
	bag = {}
	_home = {}
	_store()
	changed.emit()


func _store() -> void:
	if not save_path:
		return
	var f := ConfigFile.new()
	f.set_value("pack", "bag", _home if _away else bag)
	f.set_value("pack", "gear", gear)
	f.save(save_path)


func load_file() -> void:
	var f := ConfigFile.new()
	if not save_path or f.load(save_path) != OK:
		return
	bag = {}
	gear = {}
	var b: Dictionary = f.get_value("pack", "bag", {})
	for g: Variant in b:
		if (g is StringName or g is String) and Goods.known(g):
			bag[StringName(g)] = int(b[g])
	for g: Variant in f.get_value("pack", "gear", {}):
		if StringName(g) in Goods.GEAR:
			gear[StringName(g)] = true
	changed.emit()
