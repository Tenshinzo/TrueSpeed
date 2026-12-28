class_name CoursePlans
## Baupläne der Strecken. Bausteine:
## ["straight", Länge]                     gerade
## ["hills", Länge, Täler, Tiefe]          Wellen zum Surfen
## ["turn", Grad, Radius, Schräglage]      Kurve, positiv = rechts
## ["pipe", Länge, Grad, Wandhöhe]         Halfpipe, darf sich krümmen
## ["jump", Höhe, Lücke, Landung]          Rampe, Lücke, Landung bergab
## ["slalom", Länge, Stangen]
## ["gate"]                                Zwischenzeit
## ["wide", halbe Breite]                  gilt ab hier
## ["dark", Länge]                         das letzte Stück liegt im Schatten

## Der alte Bunker der Runner, die Einführung (siehe Bunker). Er zählt nicht zu den Strecken: keine Zeit, kein Anker.
## Jedes Tor ist eine Tür, dahinter beginnt der nächste Abschnitt.
const BUNKER := {id = "bunker", title = "Runner Bunker", town = -1, pole = true, par = 200.0, lit = true, plan = [
	["straight", 12], ["gate"],
	["straight", 260], ["gate"],
	["straight", 40], ["turn", 50, 340, 12], ["straight", 60], ["turn", -50, 340, 12], ["straight", 60], ["gate"],
	["straight", 200], ["gate"],
	["straight", 70], ["turn", 150, 105, 22], ["straight", 110], ["gate"],
	["straight", 80], ["jump", 8.0, 40, 150], ["straight", 60], ["gate"],
	["hills", 640, 2, 20.0], ["straight", 60], ["gate"],
	["straight", 60], ["wall", 130, 1, 1], ["straight", 60], ["gate"],
	["straight", 260], ["dark", 210], ["straight", 60], ["gate"],
	["straight", 980],
]}

const ALL: Array[Dictionary] = [
	{id = "windford_1", title = "First Light", town = 0, par = 49.0, plan = [
		["straight", 160], ["hills", 780, 3, 22.0], ["gate"],
		["turn", 70, 250, 26], ["straight", 60], ["turn", -110, 230, 30], ["gate"],
		["pipe", 620, 55, 13.0], ["gate"],
		["straight", 100], ["turn", 62, 430, 15], ["dark", 440], ["gate"], ["straight", 120], ["jump", 9.0, 45, 170], ["straight", 60], ["jump", 10.0, 45, 190], ["straight", 60], ["jump", 12.0, 50, 200], ["gate"],
		["turn", 120, 150, 34], ["slalom", 440, 5], ["hills", 260, 1, 20.0],
	]},
	# Stadt 1 lehrt Hang surfen und perfekt landen, je Anker eine Strecke.
	{id = "stonebridge_1", title = "Long Swell", town = 5, par = 43.0, plan = [
		["straight", 150], ["hills", 860, 4, 21.0], ["gate"],
		["turn", 78, 250, 26], ["hills", 520, 2, 24.0], ["gate"],
		["turn", -96, 230, 28], ["pipe", 400, -40, 12.0], ["gate"],
		["straight", 80], ["hills", 840, 4, 22.0], ["gate"],
		["turn", 118, 210, 30], ["hills", 640, 2, 27.0], ["turn", -52, 260, 24],
	]},
	{id = "stonebridge_2", title = "High Step", town = 5, par = 45.0, plan = [
		["straight", 150], ["hills", 260, 1, 20.0], ["jump", 8.0, 55, 160], ["straight", 70], ["gate"],
		["turn", -74, 240, 28], ["straight", 40], ["jump", 10.0, 55, 180], ["straight", 70], ["gate"],
		["turn", 92, 210, 30], ["straight", 50], ["jump", 11.0, 60, 190], ["straight", 60], ["jump", 12.0, 60, 210], ["gate"],
		["turn", -118, 200, 32], ["hills", 260, 1, 22.0], ["jump", 11.0, 60, 190], ["straight", 70], ["gate"],
		["turn", 64, 260, 26], ["straight", 60], ["jump", 13.0, 60, 220], ["straight", 60],
	]},
	# Stadt 2 lehrt den Drift-Schub: enge, erhöhte Kurven, danach Platz für den Schub.
	{id = "lindenwell_1", title = "Slipway", town = 4, par = 32.0, plan = [
		["straight", 160], ["turn", 92, 130, 26], ["straight", 130], ["turn", -104, 125, 28], ["straight", 130], ["gate"],
		["turn", 118, 115, 30], ["straight", 150], ["hills", 260, 1, 18.0], ["gate"],
		["turn", -128, 110, 32], ["straight", 120], ["turn", 96, 115, 30], ["straight", 150], ["gate"],
		["pipe", 300, 40, 11.0], ["turn", -112, 115, 30], ["straight", 170], ["gate"],
		["turn", 124, 110, 32], ["straight", 120], ["turn", -86, 130, 26], ["straight", 120],
	]},
	{id = "lindenwell_2", title = "Hairpin Garden", town = 4, par = 38.0, plan = [
		["straight", 150], ["turn", -158, 95, 34], ["straight", 170], ["gate"],
		["turn", 162, 95, 34], ["straight", 180], ["gate"],
		["hills", 280, 1, 20.0], ["turn", -140, 100, 32], ["straight", 110], ["slalom", 260, 3], ["gate"],
		["turn", 150, 95, 34], ["straight", 160], ["jump", 9.0, 50, 170], ["straight", 60], ["gate"],
		["turn", -120, 105, 32], ["straight", 130], ["turn", 108, 105, 32], ["straight", 140],
	]},
	# Stadt 3 lehrt die Wandfahrt.
	{id = "cranestead_1", title = "Sidewall", town = 7, par = 37.0, plan = [
		["straight", 160], ["wall", 170, 1, 1], ["straight", 60], ["gate"],
		["turn", 84, 210, 28], ["straight", 70], ["wall", 190, 1, -1], ["straight", 60], ["gate"],
		["turn", -112, 170, 30], ["hills", 260, 1, 20.0], ["wall", 150, 2, 1], ["straight", 70], ["gate"],
		["turn", 96, 180, 30], ["straight", 60], ["wall", 210, 1, 1], ["straight", 70], ["turn", -64, 220, 26],
	]},
	{id = "cranestead_2", title = "Crane Walk", town = 7, par = 42.0, plan = [
		["straight", 150], ["wall", 140, 2, -1], ["straight", 70], ["gate"],
		["turn", -98, 180, 30], ["jump", 10.0, 50, 180], ["straight", 60], ["wall", 150, 2, 1], ["straight", 60], ["gate"],
		["turn", 140, 130, 32], ["straight", 130], ["wall", 140, 3, 1], ["straight", 80], ["gate"],
		["pipe", 320, 40, 11.0], ["turn", -86, 200, 28], ["straight", 60], ["wall", 200, 1, -1], ["straight", 80],
	]},
	# Stadt 4 lehrt Sprungketten und Lufttricks: höher, weiter und dichter beieinander.
	{id = "wellsdale_1", title = "Skipping Stone", town = 10, par = 45.0, plan = [
		["straight", 150], ["jump", 9.0, 50, 150], ["jump", 10.0, 55, 160], ["jump", 11.0, 55, 180], ["straight", 60], ["gate"],
		["turn", 88, 220, 28], ["straight", 50], ["jump", 12.0, 60, 170], ["jump", 13.0, 60, 200], ["straight", 60], ["gate"],
		["turn", -124, 190, 32], ["hills", 260, 1, 22.0], ["jump", 11.0, 55, 160], ["jump", 12.0, 60, 170], ["jump", 13.0, 60, 200], ["straight", 70], ["gate"],
		["turn", 72, 240, 26], ["straight", 60], ["jump", 14.0, 70, 230], ["straight", 60],
	]},
	{id = "wellsdale_2", title = "Big Air", town = 10, par = 42.0, plan = [
		["straight", 170], ["jump", 15.0, 70, 230], ["straight", 80], ["gate"],
		["turn", -96, 200, 30], ["hills", 300, 1, 24.0], ["jump", 16.0, 75, 250], ["straight", 80], ["gate"],
		["turn", 132, 170, 32], ["straight", 90], ["jump", 13.0, 60, 180], ["jump", 16.0, 75, 250], ["straight", 70], ["gate"],
		["turn", -78, 220, 28], ["straight", 70], ["wall", 150, 1, 1], ["straight", 60], ["jump", 17.0, 80, 270], ["straight", 60],
	]},
	# Stadt 5: alles, was man kann, und das meiste davon im Schatten.
	{id = "starmeadow_1", title = "Under the Hill", town = 17, par = 36.0, plan = [
		["straight", 160], ["hills", 520, 2, 22.0], ["dark", 380], ["gate"],
		["turn", 104, 170, 30], ["dark", 300], ["straight", 110], ["turn", -118, 130, 32], ["dark", 250], ["straight", 120], ["gate"],
		["hills", 640, 3, 21.0], ["dark", 640], ["straight", 60], ["gate"],
		["turn", -92, 190, 28], ["pipe", 380, -40, 12.0], ["dark", 380], ["straight", 110], ["gate"],
		["turn", 112, 160, 30], ["slalom", 300, 4], ["dark", 300], ["straight", 120],
	]},
	{id = "starmeadow_2", title = "Blackout", town = 17, par = 44.0, plan = [
		["straight", 150], ["turn", -130, 125, 32], ["dark", 240], ["straight", 130], ["jump", 10.0, 50, 180], ["gate"],
		["hills", 520, 2, 23.0], ["dark", 520], ["turn", 88, 200, 28], ["dark", 280], ["straight", 80], ["gate"],
		["wall", 160, 2, 1], ["straight", 60], ["turn", 124, 140, 32], ["dark", 330], ["straight", 120], ["gate"],
		["pipe", 420, 50, 12.0], ["dark", 420], ["straight", 60], ["jump", 12.0, 60, 200], ["straight", 60], ["gate"],
		["turn", -106, 170, 30], ["hills", 560, 2, 24.0], ["dark", 700], ["straight", 130],
	]},
	# Strecke der Basis, hier treten Freunde gegeneinander an.
	{id = "base", title = "Home Run", town = -1, pole = true, par = 36.0, plan = [
		["straight", 160], ["hills", 520, 2, 20.0], ["gate"],
		["turn", 104, 170, 30], ["straight", 60], ["jump", 10.0, 50, 180], ["straight", 70], ["gate"],
		["turn", -128, 150, 32], ["straight", 60], ["wall", 160, 1, -1], ["straight", 80], ["gate"],
		["turn", 110, 170, 30], ["slalom", 300, 3], ["pipe", 320, 40, 12.0], ["gate"],
		["turn", 96, 170, 30], ["hills", 520, 2, 22.0], ["straight", 60],
	]},
	# Nur zu zweit: durchgehend dunkel, siehe Duo.
	{id = "duo", title = "Twin Lights", town = 0, par = 50.0, plan = [
		["wide", 17.0], ["straight", 200], ["turn", 60, 280, 20], ["dark", 280], ["hills", 520, 2, 16.0], ["dark", 520], ["gate"],
		["turn", -80, 260, 22], ["dark", 360], ["straight", 160], ["dark", 160], ["slalom", 320, 3], ["dark", 320], ["gate"],
		["turn", 74, 280, 20], ["dark", 360], ["hills", 520, 2, 18.0], ["dark", 520], ["gate"],
		["turn", -66, 280, 20], ["dark", 320], ["straight", 160], ["dark", 160], ["gate"],
		["turn", 90, 240, 24], ["dark", 376], ["hills", 780, 3, 20.0], ["dark", 780], ["gate"],
		["turn", -96, 230, 24], ["dark", 384], ["slalom", 320, 3], ["dark", 320], ["hills", 520, 2, 18.0], ["dark", 520], ["straight", 200],
	]},
	# Meisterprüfung am Südpol: je Abschnitt die Technik einer Stadt, dann durch die Schattenwelle. Siehe Master.
	{id = "master", title = "The Master Trial", town = -1, par = 88.0, plan = [
		["straight", 160], ["hills", 1100, 4, 23.0], ["jump", 11.0, 55, 180], ["straight", 60], ["gate"],
		["turn", 180, 150, 32], ["straight", 80], ["turn", -100, 120, 32], ["straight", 70], ["turn", 100, 120, 32], ["straight", 70],
		["turn", -100, 120, 32], ["straight", 70], ["turn", 100, 120, 32], ["straight", 100], ["gate"],
		["turn", -180, 150, 32], ["straight", 100], ["wall", 150, 3, 1], ["straight", 90], ["wall", 160, 2, -1], ["straight", 80], ["gate"],
		["turn", 180, 150, 32], ["straight", 80], ["jump", 11.0, 55, 170], ["jump", 13.0, 60, 190], ["jump", 15.0, 70, 240], ["straight", 80], ["gate"],
		["turn", -180, 150, 32], ["straight", 80], ["slalom", 300, 4], ["dark", 300], ["hills", 520, 2, 22.0], ["dark", 520], ["straight", 80], ["gate"],
		["turn", 180, 130, 34], ["straight", 260], ["hills", 760, 2, 24.0], ["straight", 260],
	]},
]
