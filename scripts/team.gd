class_name Team
extends Node
## Buffs zwischen Mitspielern: Windschatten, Energie teilen, Synchron, Lichtkette und Rettung.
## Jeder rechnet nur seinen eigenen Vorteil aus. Auf Prüfungsstrecken zählt nichts davon.

signal gained(kind: StringName)          ## DRAFT, CHAIN, SYNC, SHARE, RESCUE: für Klang und Anzeige
signal told(text: String, good: bool)
signal rescued                           ## jemand hat mich zurückgeholt

const DRAFT := &"draft"
const CHAIN := &"chain"
const SYNC := &"sync"
const SHARE := &"share"
const RESCUE := &"rescue"

const HAUL := &"haul"
const PASS := 20.0               ## Staffel: so nah und mindestens so schnell
const PASS_SPEED := 22.0
const APART := 55.0              ## weiter dürfen zwei mit einem Träger nicht auseinander
const FAST := 40.0               ## Windschatten gibt es erst ab diesem Tempo, in m/s
const TIRED := 20.0              ## so viele Sekunden hält er, dann muss jemand anders nach vorn
const REACH := 40.0              ## Energie teilen und Rettung
const CLOSE := 25.0              ## Lichtkette
const TOGETHER := 0.55           ## Sekunden zwischen zwei Techniken, die noch als gleichzeitig zählen
const GIFT := 0.3
const ARRIVES := 0.7             ## von 100 kommen 70 an
const COOLDOWN := 120.0
const TOP := 0.07                ## Zuschlag auf das Spitzentempo im Windschatten

var net: Net
var runner: Runner
var fade: Fade
var draft := 0.0                 ## weich, 0 bis 1
var chain := 0.0
var fresh := 1.0                 ## 1 = Windschatten unverbraucht
var partner := -1                ## wem H gerade hilft
var saving := false              ## H rettet, statt nur zu teilen

var courier: Courier
var relay := -1                  ## wem man gerade ein Paket geben kann
var bearer := -1                 ## mit wem man einen großen Träger trägt
var _lead := false               ## Ich habe den Träger aufgeladen und liefere ihn ab
var _loose := 0.0
var _girder: MeshInstance3D

var _rescue_wait := 0.0
var _share_wait := 0.0
var _mine := -10.0               ## Zeitpunkt der eigenen letzten Technik
var _theirs := {}                ## Spieler -> Zeitpunkt seiner letzten Technik
var _sync_wait := 0.0
var _was := {}


func setup(n: Net, r: Runner, f: Fade) -> void:
	net = n
	runner = r
	fade = f
	r.skill.scored.connect(_on_scored)
	n.given.connect(_on_given)
	n.handed.connect(_on_handed)
	n.took_over.connect(_on_took)
	n.can_take = func() -> bool: return courier.parcels.size() < Courier.SLOTS and not runner.on_trial and not runner.down()


func update(delta: float) -> void:
	_rescue_wait -= delta
	_share_wait -= delta
	_sync_wait -= delta
	runner.fading = fade.state == Fade.FADING
	runner.rescuable = _rescue_wait <= 0.0
	partner = -1
	saving = false
	var behind := false
	var near := false
	if net.active() and not runner.on_trial and not runner.down() and fade.state != Fade.GONE:
		var best := REACH
		for id: int in net.remotes:
			var o: RemotePlayer = net.remotes[id]
			if not o.known or not o.visible:
				continue
			var to := o.place() - runner.position
			var way := to.length()
			near = near or way < CLOSE
			behind = behind or _leads(o, to)
			var dying := o.fading() and o.rescuable()
			if way < REACH and (dying and not saving or way < best and (dying or not saving)):
				best = way
				partner = id
				saving = dying
	_find_relay()
	_carry(delta)
	if behind:
		fresh = maxf(0.0, fresh - delta / TIRED)
	else:
		fresh = minf(1.0, fresh + delta / 8.0)
	draft = move_toward(draft, smoothstep(0.0, 0.2, fresh) if behind else 0.0, delta * 2.0)
	chain = move_toward(chain, 1.0 if near and runner.skill.light < 0.5 else 0.0, delta * 2.0)
	runner.skill.draft = draft
	runner.skill.chain_light = chain
	_mark(DRAFT, draft > 0.5)
	_mark(CHAIN, chain > 0.5)


## Fährt dieser Mitspieler so vor mir, dass ich in seinem Windschatten bin?
func _leads(o: RemotePlayer, to: Vector3) -> bool:
	if runner.speed < FAST or o.speed() < FAST or runner.gear == Runner.RUN or o.fwd.dot(runner.fwd) < 0.94:
		return false
	var ahead := to.dot(runner.fwd)
	return ahead > 2.5 and ahead < 18.0 + runner.speed * 0.12 and (to - runner.fwd * ahead).length() < 5.0 + ahead * 0.06


func _mark(kind: StringName, on: bool) -> void:
	if on and not _was.get(kind, false):
		gained.emit(kind)
	_was[kind] = on


# --- Staffel und Konvoi ------------------------------------------------------------------

func _find_relay() -> void:
	relay = -1
	if not net.active() or runner.on_trial or runner.speed < PASS_SPEED or courier.parcels.is_empty() or courier.parcels[courier.target].has("haul"):
		return
	var best := PASS
	for id: int in net.remotes:
		var o: RemotePlayer = net.remotes[id]
		if o.known and o.visible and o.speed() > PASS_SPEED and o.distance_to(runner.position) < best:
			best = o.distance_to(runner.position)
			relay = id


## Das gewählte Paket in voller Fahrt weitergeben. Weg ist es erst, wenn der andere es hat.
func pass_parcel() -> void:
	if relay < 0:
		return
	var o: Dictionary = courier.parcels[courier.target].duplicate()
	o.relay = int(o.get("relay", 0)) + 1
	_passing = courier.parcels[courier.target]
	net.hand_over(relay, o)


var _passing := {}


func _on_took(from: int) -> void:
	var i := courier.parcels.find(_passing) if _passing else -1
	if i >= 0:
		courier.drop(i)
		told.emit("%s HAS THE PACKAGE" % str(net.players[from].name).to_upper(), true)
		gained.emit(SHARE)
	_passing = {}


func _on_handed(from: int, o: Dictionary) -> void:
	courier.take_over(o)
	told.emit("PACKAGE FROM %s, PAY +%d%%" % [str(net.players[from].name).to_upper(), roundi(Orders.RELAY_PAY * 100.0 * mini(o.relay, 3))], true)
	gained.emit(SYNC)


## Wer könnte beim Tragen helfen? -1 = niemand in der Nähe
func helper() -> int:
	for id: int in net.remotes:
		if net.remotes[id].known and net.remotes[id].distance_to(runner.position) < APART:
			return id
	return -1


func lift(id: int) -> void:
	bearer = id
	_lead = true
	_loose = 0.0
	net.give(id, HAUL, 1.0)


func _carry(delta: float) -> void:
	if bearer < 0:
		if _girder:
			_girder.visible = false
		return
	var o: RemotePlayer = net.remotes.get(bearer)
	var mine := _lead and courier.parcels.any(func(p: Dictionary) -> bool: return p.get("pair", false))
	if _lead and not mine:
		# Abgeliefert, verloren oder zurückgegeben
		net.give(bearer, HAUL, 0.0)
		bearer = -1
		return
	var way := o.distance_to(runner.position) if o and o.visible else INF
	_loose = _loose + delta if way > APART else maxf(0.0, _loose - delta)
	if _loose > 5.0 or o == null:
		if _lead:
			courier.split_girder()
			told.emit("TOO FAR APART. You're left with a small part", false)
			if o:
				net.give(bearer, HAUL, 0.0)
		bearer = -1
		return
	if not _girder:
		_girder = MeshInstance3D.new()
		var m := BoxMesh.new()
		m.size = Vector3(0.7, 0.9, 1.0)
		m.material = MeshKit.toon(Color(1.0, 0.66, 0.22), 1.0)
		_girder.mesh = m
		add_child(_girder)
	var a := runner.position + runner.up * 2.6
	var b := o.place() + runner.up * 2.6
	_girder.visible = way < APART * 1.5 and way > 0.5
	if _girder.visible:
		_girder.position = (a + b) * 0.5
		_girder.basis = Basis.looking_at((b - a).normalized(), runner.up) * Basis.from_scale(Vector3(1, 1, maxf(way, 3.0) + 2.0))


## Taste H: rettet einen Verblassenden, sonst gibt sie Energie ab
func help() -> void:
	if partner < 0:
		return
	var who: String = net.players[partner].name
	if saving:
		if runner.skill.energy < 0.1:
			told.emit("You have no energy left to give", false)
			return
		var half := runner.skill.energy * 0.5
		runner.skill.energy -= half
		net.give(partner, RESCUE, half * ARRIVES)
		told.emit("YOU PULLED %s BACK" % who.to_upper(), true)
		gained.emit(RESCUE)
	elif _share_wait <= 0.0:
		if runner.skill.energy < GIFT + 0.05:
			told.emit("You need more energy to share", false)
			return
		_share_wait = 1.0
		runner.skill.energy -= GIFT
		net.give(partner, SHARE, GIFT * ARRIVES)
		told.emit("Energy sent to %s" % who, true)
		gained.emit(SHARE)


func _on_scored(_kind: StringName, _chain: int, _gain: float) -> void:
	if not net.active() or runner.on_trial:
		return
	_mine = Net.clock
	for id: int in net.remotes:
		if net.remotes[id].distance_to(runner.position) < 250.0:
			net.give(id, SYNC, 0.0)
	_try_sync()


func _on_given(from: int, kind: StringName, value: float) -> void:
	var o: RemotePlayer = net.remotes.get(from)
	if o == null or not o.known or runner.on_trial:
		return
	var way := o.distance_to(runner.position)
	match kind:
		HAUL:
			if value > 0.5 and bearer < 0 and way < APART * 2.0:
				bearer = from
				_lead = false
				_loose = 0.0
				told.emit("YOU CARRY A GIRDER WITH %s. Stay close" % str(net.players[from].name).to_upper(), true)
			elif value <= 0.5 and from == bearer:
				bearer = -1
		SYNC:
			# Die Nachricht war schon unterwegs, das zählt nicht als Verspätung.
			_theirs[from] = Net.clock - minf(o.ping * 0.5, 0.2)
			_try_sync()
		SHARE:
			if way < REACH * 2.0:
				runner.skill.energy = minf(1.0, runner.skill.energy + clampf(value, 0.0, GIFT * ARRIVES))
				told.emit("%s shares energy with you" % net.players[from].name, true)
				gained.emit(SHARE)
		RESCUE:
			if way < REACH * 3.0 and fade.state == Fade.FADING and _rescue_wait <= 0.0:
				_rescue_wait = COOLDOWN
				runner.skill.energy = clampf(value, 0.25, 0.5)
				told.emit("%s PULLED YOU BACK" % str(net.players[from].name).to_upper(), true)
				rescued.emit()


func _try_sync() -> void:
	if _sync_wait > 0.0:
		return
	for id: int in _theirs:
		if absf(_theirs[id] - _mine) < TOGETHER:
			_sync_wait = 1.5
			_theirs.erase(id)
			runner.skill.bonus(0.06)
			gained.emit(SYNC)
			return
