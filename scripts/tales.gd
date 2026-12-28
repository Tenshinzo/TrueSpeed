class_name Tales
extends RefCounted
## Die Geschichte der Welt in kurzen Einträgen: zwei je Ort und zehn Fundstücke in Ruinen.
## Was wirklich geschah, kommt Stück für Stück heraus. Zuerst glauben alle, der Schatten sei schuld.
## {ruin} wird durch den Weg zum nächsten Fundstück ersetzt.

const LATER := 6                 ## so viele Einträge braucht es, bis jemand die zweite Geschichte erzählt

## Je Ort in der Reihenfolge des Country: [erste, zweite Geschichte]
const TOWNS: Array[Array] = [
	["The dark came up from the south and snuffed the Lighthouses, one after the other. That is what my father said, and he never lied about weather.",
		"I asked around. Nobody ever saw the Shadow touch a Lighthouse. They all just heard it from somebody."],
	["Under the moss there are tracks as wide as a barn. Runners made them, back when there were so many you could hear them at night.",
		"The tracks do not stop because something chased them. They get fewer, year by year, and then there is only moss."],
	["You are the first Runner to come over that pass in my lifetime. We kept a candle in the window anyway.",
		"My grandmother waved the last one off. It walked north, she said, not fast at all. As if it had been told to go to bed."],
	["Our Lighthouse did not break. I climbed it as a child. Every lens is whole. It is just empty.",
		"Empty, not broken. Think about it. Who used to fill it?"],
	["We put flowers on the old starting line every spring. Nobody can say who we do it for. It would feel wrong to stop.",
		"I found the reason in the parish book. The flowers were a thank you. The day the Runners were sent home."],
	["Careful with the anchors, they are older than the town. A Runner lights one by finishing, not by touching it. The light wants to be carried.",
		"There is a rail yard behind the hill with your face stamped on every door. Runners slept there between two deliveries. {ruin}"],
	["Everyone here will tell you the Shadow hates us. I sell sunflowers. In my experience, dark places are mostly just places without light.",
		"The big flowers turn south at dusk, did you notice? As if somebody down there was waiting for them."],
	["The highway came through here first. Goods without a rider! My uncle danced on it the whole night.",
		"The glow in the glass was light, you know. The road carried it by itself. So nobody asked who should."],
	["The sand keeps things. My daughter dug out a lamp that still knew what a Runner was. It blinked when you came in.",
		"There is more out there if you want to look. {ruin}"],
	["From my roof you see the night line arrive like a tide. You get used to it. You do not get used to how quiet it is.",
		"I measured the light in the old road for thirty years. It got weaker every winter. I wrote letters. Nobody wrote back."],
	["We drink from a well the Runners dug on a day off. A day off! That is how good the times were.",
		"Do you want to know what I think? We were tired of saying thank you every day. A road does not need a thank you."],
	["The mill turned on Lighthouse light once. Now it turns on donkeys. The donkeys have opinions about that.",
		"I read the last bill the Lighthouse sent. It was for one delivery of light, never paid, because it was never made."],
	["Falcons nest in the signal tower. They leave when the Shadow comes and they are back before the sun. Clever birds, no grudges.",
		"Funny thing about falcons. They hunt along the edge of the Shadow. They would not do that with something evil."],
	["My bees dance the way to the light. I am quite sure they learned it from your kind.",
		"The oldest hive song has a line about seventeen riders going north and lying down in the snow. We always thought it was about bees."],
	["The Shadow took our Lighthouse in one night. Everyone knows the date. We have a sad cake for it.",
		"I checked the date. It is the same day the last lamp in the highway went dark. The Shadow only came the week after."],
	["In the fog you can hear the old road humming. It sounds hungry, if you ask me.",
		"It is the emptiness humming. Pipes do that when nothing goes through. {ruin}"],
	["Every ship here has a second lantern for the south. Nobody lights it. It is only for luck.",
		"The captains had a rule: never sail south without light to give away. When did we stop bringing any?"],
	["We are the last Lighthouse before the long night. It is not angry, stranger. It gathers here because it has nowhere else to be.",
		"Five Lighthouses, and not one of them ever pointed south. In all those years nobody brought it a single spark. Maybe you will."],
]

const RELICS: Array[String] = [
	"A schedule carved in stone: forty Runners, five cities, one round before noon. Under it, in another hand: “cancelled”.",
	"A child's drawing of a Runner with a sun in its chest. On the back: “She let me hold it. It was warm.”",
	"A work order: “Highway tested. Goods and light run on their own. Riders no longer required after this summer.”",
	"A tin medal with no name on it. “For the last mile. With thanks from everybody.”",
	"A keeper's diary: “Tank at one half. The road brings less than it should. I will mention it next month.”",
	"The same diary, many pages later: “Tank at nothing. The Shadow did not come in. The light simply was not there any more.”",
	"A letter that was never sent: “You were not replaced because you were slow. You were replaced because we forgot what you were for.”",
	"A map of the world with five lights and one circle at the south pole. Next to the circle: “No route planned.”",
	"A list of beds at the north pole, all but one crossed out. Beside the last: “Sleeps deeply. Do not wake without a reason.”",
	"A plan for a sixth beam: “If all five shine at once, it reaches the pole. Someone would have to ride ahead of it.”",
]

## Begrüßungen, die auf die Lage eingehen
const NIGHT: Array[String] = ["The night is almost here. Come in or ride fast, but do not stand there.", "Look at the sky. You have minutes, not hours.",
	"I am closing the shutters. You should be somewhere bright by then."]
const LIT: Array[String] = ["We slept with open windows. Because of you.", "The children play outside after sunset now. Imagine that.",
	"I still go up the hill in the evening, just to look at the Lighthouse."]
const HATS: Array[String] = ["That hat is from %s! You really do get around.", "%s, right? I would know that hat anywhere.", "Nice hat. We make better ones than %s, though."]

const VILLAGE := "town/%d/%d"
const RUIN := "ruin/%d"


static func total() -> int:
	return TOWNS.size() * 2 + RELICS.size()


## In welcher Ruine Fundstück k liegt
static func ruin_of(k: int, count: int) -> int:
	return (k * 9 + 4) % maxi(count, 1)


static func text(id: String, planet_country: Country) -> String:
	var p := id.split("/")
	if p[0] == "ruin":
		return RELICS[int(p[1])]
	var t: String = TOWNS[int(p[1])][int(p[2])]
	return t.replace("{ruin}", way_to_ruin(int(p[1]), planet_country))


static func valid(id: String) -> bool:
	var p := id.split("/")
	if p.size() == 3 and p[0] == "town":
		return p[1].is_valid_int() and p[2].is_valid_int() and int(p[1]) >= 0 and int(p[1]) < TOWNS.size() and int(p[2]) in [0, 1]
	return p.size() == 2 and p[0] == "ruin" and p[1].is_valid_int() and int(p[1]) >= 0 and int(p[1]) < RELICS.size()


## „Try the ruin 4 km to the north-east.“
static func way_to_ruin(town: int, c: Country) -> String:
	var from: Vector3 = c.towns[town].dir
	var best := INF
	var to := from
	for k in RELICS.size():
		var d: Vector3 = c.ruins[ruin_of(k, c.ruins.size())].dir
		if d.distance_to(from) < best:
			best = d.distance_to(from)
			to = d
	var east := Vector3.UP.cross(from).normalized()
	var a := atan2(to.dot(east), to.dot(from.cross(east)))
	var names := ["north", "north-east", "east", "south-east", "south", "south-west", "west", "north-west"]
	return "Try the ruin %d km to the %s." % [maxi(1, roundi(best * Planet.RADIUS / 1000.0)), names[posmod(roundi(a / (PI / 4.0)), 8)]]
