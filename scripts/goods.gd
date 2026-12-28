class_name Goods
## Rohstoffe, Hergestelltes und Rezepte. Alle Zahlen zum Feintunen stehen hier.

const WOOD := &"wood"
const STONE := &"stone"
const ORE := &"ore"
const SAND := &"sand"
const SCRAP := &"scrap"
const SHARD := &"shard"
const GLASS := &"glass"
const COINS := &"coins"          ## nur für Spenden, liegt nie in der Tasche

## model = Fundstück in der Landschaft, take = so viel gibt eine Fundstelle
const RAW := {
	WOOD: {name = "Wood", color = Color(0.80, 0.56, 0.34), model = "f_logs", take = Vector2i(3, 6)},
	STONE: {name = "Stone", color = Color(0.74, 0.72, 0.80), model = "f_stones", take = Vector2i(3, 6)},
	ORE: {name = "Ore", color = Color(0.94, 0.55, 0.28), model = "f_ore", take = Vector2i(2, 4)},
	SAND: {name = "Sand", color = Color(0.97, 0.84, 0.56), model = "f_dune", take = Vector2i(4, 7)},
	SCRAP: {name = "Scrap", color = Color(0.55, 0.70, 0.78), model = "f_scrap", take = Vector2i(2, 5)},
	SHARD: {name = "Sun Shard", color = Color(1.0, 0.72, 0.22), model = "f_sunshard", take = Vector2i(1, 2)},
}
const MADE := {
	GLASS: {name = "Glass", color = Color(0.66, 0.94, 1.0)},
	&"flare": {name = "Flare", color = Color(1.0, 0.42, 0.34), hint = "Light for 45 seconds, also for friends"},
	&"camp": {name = "Outpost Lamp", color = Color(1.0, 0.80, 0.42), hint = "A safe spot that lasts a whole day and night"},
	&"kicker": {name = "Folding Ramp", color = Color(0.90, 0.86, 0.94), hint = "Ride over it and fly. Stays for a day"},
	&"padding": {name = "Padding", color = Color(1.0, 0.66, 0.80), hint = "Halves all damage to the packages you carry now"},
	&"battery": {name = "Big Battery", color = Color(0.55, 0.95, 0.60), hint = "Your energy lasts a third longer"},
	&"lamp": {name = "Strong Lamp", color = Color(1.0, 0.92, 0.62), hint = "Lights your way, night drains a quarter less"},
	&"bags": {name = "Bigger Bags", color = Color(0.86, 0.66, 0.46), hint = "Carry 40 instead of 20"},
	&"magnet": {name = "Magnet Grabber", color = Color(0.72, 0.62, 1.0), hint = "Collects materials while you ride past"},
}
## Werkzeug zum Verbrauchen, Reihenfolge der Tasten 1 bis 4
const TOOLS: Array[StringName] = [&"flare", &"camp", &"kicker", &"padding"]
## Ausrüstung: Einmal angelegt, gehört sie für immer dir
const GEAR: Array[StringName] = [&"battery", &"lamp", &"bags", &"magnet"]

## cost = aus dem Lager, time = Sekunden Spielzeit, cities = so viele helle Städte braucht es
const RECIPES := {
	&"glass": {gives = &"glass", count = 5, time = 90.0, cities = 0, cost = {SAND: 8, WOOD: 2}},
	&"flare": {gives = &"flare", count = 2, time = 40.0, cities = 0, cost = {SHARD: 1, WOOD: 2}},
	&"bags": {gives = &"bags", count = 1, time = 90.0, cities = 0, cost = {WOOD: 8, SCRAP: 4}},
	&"padding": {gives = &"padding", count = 2, time = 40.0, cities = 0, cost = {WOOD: 3, SAND: 3}},
	&"bench": {gives = &"", base = "bench", name = "Second Workbench", hint = "Two jobs at the same time", time = 120.0, cities = 0, count = 1, cost = {STONE: 15, WOOD: 10, ORE: 5}},
	&"lamp": {gives = &"lamp", count = 1, time = 120.0, cities = 1, cost = {GLASS: 3, SHARD: 3, SCRAP: 4}},
	&"kicker": {gives = &"kicker", count = 1, time = 60.0, cities = 1, cost = {WOOD: 6, ORE: 3}},
	&"battery": {gives = &"battery", count = 1, time = 180.0, cities = 1, cost = {SCRAP: 10, ORE: 6, SHARD: 2}},
	&"camp": {gives = &"camp", count = 1, time = 90.0, cities = 2, cost = {STONE: 5, GLASS: 2, SHARD: 2}},
	&"magnet": {gives = &"magnet", count = 1, time = 180.0, cities = 2, cost = {ORE: 8, SCRAP: 8, SHARD: 1}},
}
const FLARE_TIME := 45.0
const FLARE_REACH := 60.0
const CAMP_REACH := 90.0


static func info(id: StringName) -> Dictionary:
	return RAW[id] if RAW.has(id) else MADE.get(id, {})


static func known(id: StringName) -> bool:
	return RAW.has(id) or MADE.has(id)


static func title(id: StringName) -> String:
	return info(id).get("name", "?")


static func recipe_title(id: StringName) -> String:
	var r: Dictionary = RECIPES[id]
	return r.get("name", "") if r.gives == &"" else title(r.gives) + (" x%d" % r.count if r.count > 1 else "")


## Rohstoff, den ein Ort als Lohn zahlt: das, was es ringsum gibt
static func of_town(planet: Planet, d: Vector3, town: int) -> StringName:
	var q := d * Planet.RADIUS
	if planet.desert(q) > 0.4:
		return SAND
	if planet.height(q) > 110.0:
		return ORE if town % 2 else STONE
	return [WOOD, SCRAP, WOOD, STONE][town % 4]
