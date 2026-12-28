class_name Boards
## Aussehen des Gefährts. Alle fahren gleich. Verkauft werden sie erst nach der Meisterprüfung.
## Stücke mit earn sind nicht zu kaufen, der Text sagt, wofür es sie gibt.

const CITY := 10                  ## ab hier je Stadt eines für Gold auf ihren Strecken
const MIRROR := 15
const POLAR := 16

## body = Gehäuse, glow = Leuchten, ohne Angabe gelten die eigenen Farben
const ALL: Array[Dictionary] = [
	{title = "Standard", price = 0},
	{title = "Copper", price = 400, body = Color(0.62, 0.30, 0.16), glow = Color(0.35, 0.95, 0.85)},
	{title = "Midnight", price = 400, body = Color(0.05, 0.05, 0.12), glow = Color(0.62, 0.35, 1.0)},
	{title = "Bubblegum", price = 400, body = Color(1.0, 0.52, 0.74), glow = Color(1.0, 0.95, 0.75)},
	{title = "Moss", price = 500, body = Color(0.22, 0.36, 0.16), glow = Color(0.85, 1.0, 0.35)},
	{title = "Glacier", price = 500, body = Color(0.70, 0.88, 0.98), glow = Color(0.25, 0.70, 1.0)},
	{title = "Lava", price = 600, body = Color(0.12, 0.08, 0.08), glow = Color(1.0, 0.28, 0.05)},
	{title = "Royal", price = 800, body = Color(0.24, 0.10, 0.42), glow = Color(1.0, 0.78, 0.25)},
	{title = "Solid Gold", price = 1500, body = Color(0.95, 0.68, 0.18), glow = Color(1.0, 0.92, 0.62)},
	{title = "Shadow Rider", price = 2000, body = Color(0.03, 0.01, 0.06), glow = Color(0.85, 0.25, 1.0)},
	{title = "Sea Cliff", earn = "Gold on every track of Stonebridge", body = Color(0.10, 0.34, 0.42), glow = Color(1.0, 0.84, 0.30)},
	{title = "Linden Blossom", earn = "Gold on every track of Lindenwell", body = Color(0.86, 0.90, 0.62), glow = Color(1.0, 0.55, 0.10)},
	{title = "Crane Feather", earn = "Gold on every track of Cranestead", body = Color(0.95, 0.95, 0.98), glow = Color(1.0, 0.12, 0.20)},
	{title = "Desert Glass", earn = "Gold on every track of Wellsdale", body = Color(0.80, 0.52, 0.24), glow = Color(0.20, 1.0, 0.72)},
	{title = "Falling Star", earn = "Gold on every track of Starmeadow", body = Color(0.10, 0.12, 0.34), glow = Color(1.0, 0.95, 0.70)},
	{title = "Mirror", earn = "Ride Twin Lights to the end together", body = Color(0.80, 0.84, 0.90), glow = Color(1.0, 0.88, 0.55)},
	{title = "Polar Light", earn = "Gold on Home Run at the North Pole", body = Color(0.08, 0.20, 0.24), glow = Color(0.30, 1.0, 0.55)},
]
