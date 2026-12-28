class_name Lessons
extends RefCounted
## Einführung in alles jenseits des Fahrens: sammeln, bauen, Geschichten, Highways, Freunde, Finale.
## Jeder Text kommt genau einmal, und erst in dem Moment, in dem man ihn brauchen kann.

const EVERY := 0.4

var main: Node
var _wait := 0.0
var _did := {}


func setup(m: Node) -> void:
	main = m
	main.pack.got.connect(func(_g: StringName, _n: int) -> void: _did.take = true)
	main.world.changed.connect(func(key: String, _v: Variant) -> void:
		if key.begins_with("way/") or key.begins_with("road/"):
			_did.fund = true)
	main.journal.learned.connect(func(_id: String) -> void: _did.tale = true)
	main.runner.skill.scored.connect(func(kind: StringName, _c: int, _g: float) -> void: _did[kind] = true)
	main.team.gained.connect(func(kind: StringName) -> void: _did[kind] = true)
	main.hud.funds.given.connect(func() -> void: _did.fund = true)


func has(key: String) -> Callable:
	return func() -> bool: return _did.has(key)


func update(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = EVERY
	var g: Guide = main.hud.guide
	var r: Runner = main.runner
	if not g.enabled or r.down() or r.swimming:
		return
	var ui: CourierUi = main.hud.deliveries
	if ui.panel_open:
		_did.panel = true
	if main.trial.active():
		_on_track(g, r)
		return
	if not g.knows("board"):
		return
	var calm := r.speed < 45.0 and not r.airborne
	if calm:
		for s: Finds.Spot in main.finds.spots():
			if s.dir.distance_to(r.up) * Planet.RADIUS < 90.0:
				g.show_tip("sammeln", "Something to collect! Roll up to it, stop and press G. Materials go into your bag. At the North Pole base you store them and build gear.",
					has("take"), func() -> bool: return r.speed < 60.0)
				break
		if main.cities.workshop.distance_to(r.up) * Planet.RADIUS < 60.0:
			g.show_tip("werkstatt", "This is the workshop. Press G at its door to store materials and build things: a bigger battery, a magnet, camp lights that keep the night away.",
				has("panel"), func() -> bool: return main.cities.workshop.distance_to(r.up) * Planet.RADIUS < 120.0)
		if main.courier.here >= 0 and g.knows("auftrag") and main.journal.next_tale(main.courier.here):
			g.show_tip("geschichte", "People here know stories about the Lighthouses, and some sell hats. Both are on the job board. Everything you hear goes into your logbook.",
				has("tale"), func() -> bool: return main.courier.here >= 0)
		if main.drills.near:
			g.show_tip("uebung", "A practice spot. Ride through the ring on your board and you have 30 seconds for one technique. Every new medal pays in materials.",
				func() -> bool: return main.drills.on, func() -> bool: return main.drills.near != null or main.drills.on)
		if main.relics.here >= 0:
			g.show_tip("ruine", "An old stone. Press G to read it. Every ruin holds a piece of the truth.", has("tale"),
				func() -> bool: return main.relics.here >= 0)
	if main.cities.next_city() != 0 and g.knows("karte"):
		g.show_tip("highway", "You can build Highways between the cities. Open the map with M and pick a line on the right to give coins and materials. Friends can pay too.",
			has("fund"))
	if main.tour.here:
		g.show_tip("weltrunde", "The world round starts here: land at all five Lighthouses, once around the planet. Under thirteen minutes is gold. Fly west and the sun stays with you.",
			func() -> bool: return main.tour.on, func() -> bool: return main.tour.here or main.tour.on)
	if main.cities.next_city() < 0 and not main.world.has("dawn"):
		g.show_tip("finale", "All five Lighthouses burn. The Master Trial waits at the South Pole, where the sun never rises. Earn every Seal, fill your energy and follow the marker.",
			func() -> bool: return main.master.active())
	if main.net.active() and main.net.remotes.size() > 0:
		_with_friends(g, r)


func _on_track(g: Guide, r: Runner) -> void:
	var c: Course = main.trial.course
	if not c or not g.knows("surfen"):
		return
	var on := func() -> bool: return main.trial.active()
	if c.wall.has(1) or c.wall.has(-1):
		g.show_tip("wand", "Glowing walls carry you. Steer into the wall while you jump towards it and you'll ride along it. Space pushes you off to the other side.",
			has("wall"), on)
	if r.airborne and r.speed > 30.0:
		g.show_tip("trick", "Tricks! High in the air, hold the drift key: A or D spins, S is a backflip, Space a front flip. Finish before you land. Tricks give energy and keep your chain alive.",
			has("trick"), on)


func _with_friends(g: Guide, r: Runner) -> void:
	for o: RemotePlayer in main.net.remotes.values():
		if o.place().distance_to(r.position) < 160.0:
			g.show_tip("windschatten", "You're not alone! Ride close behind a friend for a draft, stay together to save energy at night, and press H next to them to share yours.",
				func() -> bool: return _did.has("draft") or _did.has("chain") or _did.has("share") or _did.has("rescue"))
			if main.courier.parcels and g.knows("windschatten"):
				g.show_tip("staffel", "Teamwork pays: hand a package to a friend with G and both of you earn a relay bonus. Big girders on the job board need two Runners side by side.",
					func() -> bool: return main.team.relay < 0)
			return
