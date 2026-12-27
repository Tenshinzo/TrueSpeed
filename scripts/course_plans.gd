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
]
