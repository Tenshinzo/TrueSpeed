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
