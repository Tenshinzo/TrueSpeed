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
	{id = "windford_1", title = "First Light", town = 0, par = 50.0, plan = [
		["straight", 160], ["hills", 780, 3, 22.0], ["gate"],
		["turn", 70, 250, 26], ["straight", 60], ["turn", -110, 230, 30], ["gate"],
		["pipe", 620, 55, 13.0], ["gate"],
		["straight", 100], ["turn", 62, 430, 15], ["dark", 440], ["gate"], ["straight", 120], ["jump", 9.0, 130, 190], ["straight", 60], ["jump", 10.0, 145, 210], ["straight", 60], ["jump", 12.0, 160, 230], ["gate"],
		["turn", 120, 150, 34], ["slalom", 360, 5], ["hills", 260, 1, 20.0],
	]},
]
