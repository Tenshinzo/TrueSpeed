class_name Orders
## Pakete, ihre Eigenschaften und wie daraus ein Auftrag entsteht. Alles zum Feintunen steht hier oben.

const HEAVY := &"schwer"
const FRAGILE := &"zerbrechlich"
const SPILLS := &"schwappt"
const GROUND := &"bodenpflicht"
const EXPRESS := &"express"
const ASLEEP := &"schlaeft"
const DRY := &"wasserscheu"
const SHY := &"lichtscheu"

## lohn = Aufschlag auf den Grundlohn
const TRAITS := {
	HEAVY: {name = "Heavy", hint = "Slower to respond, faster downhill. No flying", lohn = 0.35, color = Color(0.62, 0.66, 0.78)},
	FRAGILE: {name = "Fragile", hint = "No hard landings, no crashes", lohn = 0.30, color = Color(1.0, 0.55, 0.66)},
	SPILLS: {name = "Spills", hint = "Brake gently only (S), drift little", lohn = 0.30, color = Color(0.45, 0.85, 1.0)},
	GROUND: {name = "Ground Only", hint = "No flying", lohn = 0.30, color = Color(0.72, 0.86, 0.45)},
	EXPRESS: {name = "Express", hint = "Has a time limit. After that the pay drops", lohn = 0.50, color = Color(1.0, 0.72, 0.25)},
	ASLEEP: {name = "Asleep", hint = "No sonic boom", lohn = 0.25, color = Color(0.76, 0.66, 1.0)},
	DRY: {name = "Keep Dry", hint = "Don't ride across water", lohn = 0.20, color = Color(1.0, 0.86, 0.55)},
	SHY: {name = "Shy of Light", hint = "Sunlight spoils it. Go by night, through shade or a tunnel", lohn = 0.70, color = Color(0.62, 0.52, 0.95)},
}

## Was sich ausschließt oder doppelt wäre
const CLASHES: Array = [[HEAVY, GROUND]]

const PARCELS: Array[Dictionary] = [
	{name = "Bundle of Letters", kg = 2, traits = [], color = Color(0.94, 0.88, 0.72), dank = "Three love letters and one bill. Good odds!"},
	{name = "Tomorrow's Newspaper", kg = 3, traits = [EXPRESS], color = Color(0.86, 0.86, 0.84), dank = "Sunny again. I thought so."},
	{name = "Stack of Plates", kg = 8, traits = [FRAGILE], color = Color(0.55, 0.75, 0.95), dank = "Finally, no more eating out of our hands."},
	{name = "Wedding Cake", kg = 12, traits = [FRAGILE], color = Color(1.0, 0.76, 0.84), dank = "The happy couple hasn't noticed a thing."},
	{name = "Pot of Soup", kg = 15, traits = [SPILLS], color = Color(0.90, 0.45, 0.28), dank = "Still warm! How fast were you going?"},
	{name = "Goldfish Tank", kg = 40, traits = [SPILLS], color = Color(0.32, 0.72, 0.86), dank = "It looks like it wants to go again."},
	{name = "Sleeping Cat", kg = 5, traits = [ASLEEP], color = Color(0.94, 0.62, 0.32), dank = "Shh. She's even purring."},
	{name = "Crate of Fireworks", kg = 20, traits = [DRY], color = Color(0.88, 0.28, 0.32), dank = "You should look up tonight."},
	{name = "Chandelier", kg = 35, traits = [FRAGILE, GROUND], color = Color(0.98, 0.84, 0.40), dank = "Now all we need is a ballroom."},
	{name = "Anvil", kg = 120, traits = [HEAVY], color = Color(0.36, 0.38, 0.46), dank = "Just put it down over there. Careful!"},
	{name = "Tower Bell", kg = 180, traits = [HEAVY], color = Color(0.80, 0.58, 0.26), dank = "We heard you coming from miles away."},
	{name = "Dinosaur Egg", kg = 110, traits = [HEAVY, FRAGILE], color = Color(0.56, 0.78, 0.52), dank = "Did it just move?"},
	{name = "Undeveloped Film", kg = 4, traits = [SHY], color = Color(0.30, 0.26, 0.42), dank = "Perfectly exposed. As in, not at all."},
	{name = "Box of Night Moths", kg = 6, traits = [SHY], color = Color(0.46, 0.40, 0.72), dank = "They were humming the whole way, weren't they?"},
]

const LOWEST := 50.0            ## Schlechter wird ein Paket nie
const BASE_PAY := 40.0
const PAY_PER_KM := 6.0
const LATE_PAY := 0.6           ## Anteil vom Lohn, wenn ein Express zu spät kommt
const JUMP_PAY := 0.5           ## Anteil vom Lohn, wenn man unterwegs gesprungen ist
const RELAY_PAY := 0.15         ## Aufschlag je Übergabe in voller Fahrt, höchstens drei
const FULL_LOAD := 250.0        ## Ab so vielen Kilo fährt man so träge wie möglich


## Ein zufälliger Auftrag. extra = höchstens so viele zusätzliche Eigenschaften
static func make(rng: RandomNumberGenerator, from: int, to: int, meters: float, extra: int, easy := false) -> Dictionary:
	var pool := PARCELS.filter(func(p: Dictionary) -> bool: return (not easy or p.traits.size() <= 1 and p.kg < 100 and not SHY in p.traits) and not (Shade.dawn and SHY in p.traits))
	var p: Dictionary = pool[rng.randi() % pool.size()]
	var traits: Array[StringName] = []
	traits.assign(p.traits)
	var keys := TRAITS.keys()
	for i in extra:
		var t: StringName = keys[rng.randi() % keys.size()]
		# Ein leichtes Paket wird nicht plötzlich schwer.
		if t != HEAVY and t != SHY and traits.size() < 3 and not t in traits and fits(t, traits):
			traits.append(t)
	var pay := BASE_PAY + PAY_PER_KM * meters / 1000.0
	var more := 1.0
	for t in traits:
		more += float(TRAITS[t].lohn)
	var slow := grounded(traits)
	return {name = p.name, color = p.color, dank = p.dank, kg = p.kg, traits = traits, from = from, to = to, meters = meters,
		pay = roundi(pay * more / 5.0) * 5, limit = meters / (170.0 if slow else 220.0) + (50.0 if slow else 40.0) if EXPRESS in traits else 0.0,
		time = 0.0, state = 100.0, jumped = false}


## Gespeicherte Pakete behalten sonst die Texte der Version, in der sie angenommen wurden.
static func rename(o: Dictionary) -> void:
	for p in PARCELS:
		if p.kg == o.get("kg"):
			o.name = p.name
			o.dank = p.dank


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
	if o.get("padded", false):
		amount *= 0.5
	var before: float = o.state
	o.state = maxf(LOWEST, before - amount)
	return before - float(o.state)


## Bauteil für einen Highway: big = nur zu zweit zu tragen
static func girder(road: String, title: String, from: int, to: int, meters: float, big: bool) -> Dictionary:
	return {name = "Big Girder" if big else "Building Part", color = Color(1.0, 0.72, 0.28), dank = "That's one less thing to pay for on the %s." % title,
		kg = 260 if big else 90, traits = [GROUND] as Array[StringName], from = from, to = to, meters = meters, pay = 60, limit = 0.0,
		time = 0.0, state = 100.0, jumped = false, haul = road, pair = big}


## Paket aus der Hand eines Mitspielers: Nur bekannte Felder mit vernünftigen Werten kommen durch.
static func checked(raw: Dictionary, towns: int) -> Dictionary:
	for key: String in ["kg", "from", "to", "pay"]:
		if not raw.get(key) is int:
			return {}
	for key: String in ["meters", "limit", "time", "state"]:
		if not raw.get(key) is float or not is_finite(raw[key]):
			return {}
	var traits: Array[StringName] = []
	if not raw.get("traits") is Array or raw.traits.size() > 4 or not raw.get("color") is Color:
		return {}
	for t: Variant in raw.traits:
		if not (t is StringName or t is String) or not TRAITS.has(StringName(t)):
			return {}
		traits.append(StringName(t))
	var name := ""
	var dank := ""
	for p in PARCELS:
		if p.name == raw.get("name"):
			name = p.name
			dank = p.dank
	if name == "" or raw.from < 0 or raw.from >= towns or raw.to < 0 or raw.to >= towns:
		return {}
	return {name = name, color = raw.color, dank = dank, kg = clampi(raw.kg, 1, 400), traits = traits, from = raw.from, to = raw.to,
		meters = clampf(raw.meters, 0.0, 120000.0), pay = clampi(raw.pay, 0, 3000), limit = maxf(raw.limit, 0.0), time = maxf(raw.time, 0.0),
		state = clampf(raw.state, LOWEST, 100.0), jumped = raw.get("jumped") == true, relay = clampi(int(raw.relay) if raw.get("relay") is int else 0, 0, 20), id = randi()}


## Was der Auftrag bei der Ankunft bringt
static func payout(o: Dictionary) -> int:
	var k := float(o.state) / 100.0
	if late(o):
		k *= LATE_PAY
	if o.jumped:
		k *= JUMP_PAY
	return roundi(o.pay * k * (1.0 + RELAY_PAY * mini(o.get("relay", 0), 3)))
