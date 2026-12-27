class_name Orders
## Pakete, ihre Eigenschaften und wie daraus ein Auftrag entsteht. Alles zum Feintunen steht hier oben.

const HEAVY := &"schwer"
const FRAGILE := &"zerbrechlich"
const SPILLS := &"schwappt"
const GROUND := &"bodenpflicht"
const EXPRESS := &"express"
const ASLEEP := &"schlaeft"
const DRY := &"wasserscheu"

## lohn = Aufschlag auf den Grundlohn
const TRAITS := {
	HEAVY: {name = "Schwer", hint = "Fährt träger, bergab schneller. Kein Flug", lohn = 0.35, color = Color(0.62, 0.66, 0.78)},
	FRAGILE: {name = "Zerbrechlich", hint = "Keine harten Landungen, kein Sturz", lohn = 0.30, color = Color(1.0, 0.55, 0.66)},
	SPILLS: {name = "Schwappt", hint = "Nur sanft bremsen (S), wenig driften", lohn = 0.30, color = Color(0.45, 0.85, 1.0)},
	GROUND: {name = "Bodenpflicht", hint = "Kein Flug", lohn = 0.30, color = Color(0.72, 0.86, 0.45)},
	EXPRESS: {name = "Express", hint = "Mit Zeitlimit. Danach gibt es weniger Lohn", lohn = 0.50, color = Color(1.0, 0.72, 0.25)},
	ASLEEP: {name = "Schläft", hint = "Kein Überschallknall", lohn = 0.25, color = Color(0.76, 0.66, 1.0)},
	DRY: {name = "Wasserscheu", hint = "Nicht übers Wasser fahren", lohn = 0.20, color = Color(1.0, 0.86, 0.55)},
}

## Was sich ausschließt oder doppelt wäre
const CLASHES: Array = [[HEAVY, GROUND]]

const PARCELS: Array[Dictionary] = [
	{name = "Briefbündel", kg = 2, traits = [], color = Color(0.94, 0.88, 0.72), dank = "Drei Liebesbriefe und eine Rechnung. Gute Quote!"},
	{name = "Zeitung von morgen", kg = 3, traits = [EXPRESS], color = Color(0.86, 0.86, 0.84), dank = "Schon wieder Sonne. Hab ich mir gedacht."},
	{name = "Stapel Teller", kg = 8, traits = [FRAGILE], color = Color(0.55, 0.75, 0.95), dank = "Endlich essen wir nicht mehr aus der Hand."},
	{name = "Hochzeitstorte", kg = 12, traits = [FRAGILE], color = Color(1.0, 0.76, 0.84), dank = "Das Brautpaar hat noch gar nichts gemerkt."},
	{name = "Suppentopf", kg = 15, traits = [SPILLS], color = Color(0.90, 0.45, 0.28), dank = "Noch warm! Wie schnell warst du bitte?"},
	{name = "Aquarium mit Goldfisch", kg = 40, traits = [SPILLS], color = Color(0.32, 0.72, 0.86), dank = "Er sieht aus, als wollte er gleich nochmal."},
	{name = "Schlafende Katze", kg = 5, traits = [ASLEEP], color = Color(0.94, 0.62, 0.32), dank = "Psst. Sie schnurrt sogar."},
	{name = "Feuerwerkskiste", kg = 20, traits = [DRY], color = Color(0.88, 0.28, 0.32), dank = "Heute Abend solltest du nach oben schauen."},
	{name = "Kronleuchter", kg = 35, traits = [FRAGILE, GROUND], color = Color(0.98, 0.84, 0.40), dank = "Jetzt brauchen wir nur noch einen Saal."},
	{name = "Amboss", kg = 120, traits = [HEAVY], color = Color(0.36, 0.38, 0.46), dank = "Stell ihn einfach da ab. Vorsichtig!"},
	{name = "Turmglocke", kg = 180, traits = [HEAVY], color = Color(0.80, 0.58, 0.26), dank = "Man hat dich schon von weitem gehört."},
	{name = "Dinosaurier-Ei", kg = 110, traits = [HEAVY, FRAGILE], color = Color(0.56, 0.78, 0.52), dank = "Hat es sich gerade bewegt?"},
]

const LOWEST := 50.0            ## Schlechter wird ein Paket nie
const BASE_PAY := 40.0
const PAY_PER_KM := 6.0
const LATE_PAY := 0.6           ## Anteil vom Lohn, wenn ein Express zu spät kommt
const JUMP_PAY := 0.5           ## Anteil vom Lohn, wenn man unterwegs gesprungen ist
const FULL_LOAD := 250.0        ## Ab so vielen Kilo fährt man so träge wie möglich


## Ein zufälliger Auftrag. extra = höchstens so viele zusätzliche Eigenschaften
static func make(rng: RandomNumberGenerator, from: int, to: int, meters: float, extra: int, easy := false) -> Dictionary:
	var pool := PARCELS.filter(func(p: Dictionary) -> bool: return p.traits.size() <= 1 and p.kg < 100) if easy else PARCELS
	var p: Dictionary = pool[rng.randi() % pool.size()]
	var traits: Array[StringName] = []
	traits.assign(p.traits)
	var keys := TRAITS.keys()
	for i in extra:
		var t: StringName = keys[rng.randi() % keys.size()]
		# Ein leichtes Paket wird nicht plötzlich schwer.
		if t != HEAVY and traits.size() < 3 and not t in traits and fits(t, traits):
			traits.append(t)
	var pay := BASE_PAY + PAY_PER_KM * meters / 1000.0
	var more := 1.0
	for t in traits:
		more += float(TRAITS[t].lohn)
	var slow := grounded(traits)
	return {name = p.name, color = p.color, dank = p.dank, kg = p.kg, traits = traits, from = from, to = to, meters = meters,
		pay = roundi(pay * more / 5.0) * 5, limit = meters / (170.0 if slow else 220.0) + (50.0 if slow else 40.0) if EXPRESS in traits else 0.0,
		time = 0.0, state = 100.0, jumped = false}


static func fits(t: StringName, others: Array[StringName]) -> bool:
	for c: Array in CLASHES:
		if t in c and others.any(func(o: StringName) -> bool: return o != t and o in c):
			return false
	return true


static func grounded(traits: Array[StringName]) -> bool:
	return HEAVY in traits or GROUND in traits


static func late(o: Dictionary) -> bool:
	return o.limit > 0.0 and o.time > o.limit


static func hurt(o: Dictionary, amount: float) -> float:
	var before: float = o.state
	o.state = maxf(LOWEST, before - amount)
	return before - float(o.state)


## Was der Auftrag bei der Ankunft bringt
static func payout(o: Dictionary) -> int:
	var k := float(o.state) / 100.0
	if late(o):
		k *= LATE_PAY
	if o.jumped:
		k *= JUMP_PAY
	return roundi(o.pay * k)
