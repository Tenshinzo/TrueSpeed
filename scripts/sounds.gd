class_name Sounds
extends Node
## Alle Geräusche werden beim Start berechnet, es gibt keine Audiodateien.
## Jede Schleife wird auf dieselbe Lautheit gebracht, damit kein Gang heraussticht.

const RATE := 22050
const LOOP_RMS := 0.13          ## gemeinsame Lautheit aller Antriebe

## Eigener Anteil der hellen Note, die mit der Energie kommt
const SPARK := 0.16

## Kleine Abstufung in Dezibel: Board, Bike, Düse, Gleiten
const LOOP_DB: Array[float] = [-1.0, 0.0, 0.0, -0.5]

const POOL := 16


## Ein kurzer Klang mit seinen Werten. Gespielt wird er von einem freien Spieler aus dem Vorrat.
class Shot:
	var stream: AudioStream
	var volume_db := 0.0
	var pitch_scale := 1.0
	var max_polyphony := 1
	var owner: Sounds

	func play() -> void:
		if is_instance_valid(owner):
			owner.shoot(self)


var _pool: Array[AudioStreamPlayer] = []
var _turn := 0
var _loops: Array[AudioStreamPlayer] = []
var _mix: Array[float] = [0.0, 0.0, 0.0, 0.0]
var _wind := AudioStreamPlayer.new()
var _rail := AudioStreamPlayer.new()
var _steps: Array[Shot] = []      ## je Boden einer, Reihenfolge wie in Ambience
var _changes: Array[Shot] = []    ## Umbau zu Board, Bike und Düse
var _fold := Shot.new()
var _glow := Shot.new()
var _spark := AudioStreamPlayer.new()
var _spark_db := -80.0
var _wind_db := -80.0
var _load := 0.0
var ground := 0
var _land := Shot.new()
var _whoosh := Shot.new()
var _click := Shot.new()
var _boom := Shot.new()
var _splash := Shot.new()
var _thud := Shot.new()
var _crash := Shot.new()
var _rail_mix := 0.0
var _duck := 0.0
var _skid := AudioStreamPlayer.new()
var _skid_mix := 0.0
var _skid_goal := 0.0
var _charge := 0.0
var _bells := {}                ## je Technik eine eigene Klangfarbe, die Tonhöhe folgt der Kette
var _chime := Shot.new()
var _goods := {}                ## je Rohstoff ein kurzer Klang
var _stow_at := 0.0
var _stow_step := 0
var _radio := Shot.new()
var _triumph := Shot.new()
var _buffs := {}                ## Vorteile durch Mitspieler
var _voice := AudioStreamPlayer.new()
var _others: Array[AudioStreamPlayer3D] = []   ## Antrieb der vier nächsten Mitspieler
var _engines: Array[AudioStreamWAV] = []
var _quiet := false             ## Spiel angehalten

## d-Moll-Pentatonik, passt zu jedem Akkord der Tagesmusik
const LADDER: Array[int] = [74, 77, 79, 81, 84, 86, 89, 91]
## Technik: [Obertöne als Vielfaches und Stärke], Ausklang
const TIMBRES := {
	&"surf": [[[1.0, 1.0], [2.0, 0.55], [0.5, 0.3]], 2.4],
	&"landing": [[[1.0, 1.0], [2.0, 0.4], [3.01, 0.18]], 2.8],
	&"drift": [[[1.0, 0.9], [1.5, 0.45], [3.0, 0.3], [4.0, 0.12]], 3.6],
	&"near": [[[2.0, 0.8], [4.02, 0.5], [6.1, 0.2]], 7.0],
	&"wall": [[[0.5, 0.7], [1.0, 0.9], [1.5, 0.5], [2.52, 0.3]], 2.0],
	&"trick": [[[1.0, 0.8], [1.26, 0.5], [2.0, 0.4]], 4.4],
	&"shift": [[[1.0, 0.7], [2.0, 0.7], [4.0, 0.3]], 5.0],
	&"slam": [[[0.25, 1.0], [0.5, 0.8], [1.0, 0.5]], 3.0],
}


func _ready() -> void:
	for i in POOL:
		var p := AudioStreamPlayer.new()
		p.bus = bus(&"Effekte")
		add_child(p)
		_pool.append(p)
	seed(7)
	for g in 4:
		var wav := _wav(engine_loop(g), true)
		_engines.append(wav)
		var p := _player(wav, -80.0)
		_loops.append(p)
	_setup(_wind, _wav(_level(_seamless(_noise(3.4, 0.10), 0.4), LOOP_RMS), true), -80.0)
	_setup(_rail, _wav(_level(_tones(2.0, [[220.0, 0.5], [330.0, 0.35], [441.0, 0.2], [55.0, 0.6]], 3.0), LOOP_RMS), true), -80.0)
	_setup(_skid, _wav(_level(_seamless(_noise(2.4, 0.45, 0.15), 0.4), LOOP_RMS), true), -80.0)
	for k in 5:
		var s := Shot.new()
		_setup(s, _wav(_level(_footstep(k), 0.10)), [-10.0, -10.0, -9.0, -10.5, -8.0][k])
		s.max_polyphony = 3
		_steps.append(s)
	for g in 3:
		var s := Shot.new()
		_setup(s, _wav(_level(_change(g + 1), 0.12)), -2.0)
		_changes.append(s)
	_setup(_fold, _wav(_level(_servo(0.32, 520.0, 210.0), 0.09)), -8.0)
	_setup(_glow, _wav(_level(_charging(), 0.08)), -5.0)
	_setup(_spark, _wav(_level(_tones(2.0, [[587.0, 1.0], [880.0, 0.45], [1174.5, 0.25]], 5.0), LOOP_RMS), true), -80.0)
	_setup(_land, _wav(_level(_shape(_noise(0.5, 0.07), 9.0), 0.13)), -4.0)
	_setup(_whoosh, _wav(_level(_swell(_noise(0.9, 0.3)), 0.13)), -5.0)
	_setup(_click, _wav(_level(_clunk(), 0.12)), -3.0)
	_setup(_boom, _wav(_level(_shape(_noise(1.8, 0.035), 3.2), 0.17)), 0.0)
	_setup(_splash, _wav(_level(_shape(_noise(0.9, 0.35), 5.0), 0.13)), -2.0)
	_setup(_thud, _wav(_level(_shape(_noise(0.35, 0.10), 14.0), 0.13)), -4.0)
	_setup(_crash, _wav(_level(_blend(_shape(_noise(1.0, 0.30), 5.0), _shape(_tones(1.0, [[310.0, 0.5], [523.0, 0.35], [871.0, 0.3], [1290.0, 0.2]], 3.0), 7.0), 0.35), 0.15)), 0.0)
	for kind: StringName in TIMBRES:
		var p := Shot.new()
		_setup(p, _wav(_level(_bell(TIMBRES[kind][0], TIMBRES[kind][1]), 0.07)), -3.0)
		p.max_polyphony = 4
		_bells[kind] = p
	for g: StringName in Goods.RAW:
		var p := Shot.new()
		_setup(p, _wav(_level(_pick(g), 0.10)), -4.0)
		_goods[g] = p
	_setup(_chime, _wav(_level(_fanfare(), 0.09)), -2.0)
	_setup(_radio, _wav(_level(_shape(_tones(0.16, [[1174.0, 1.0], [2349.0, 0.25]], 1.0), 14.0), 0.09)), -20.0)
	_setup(_triumph, _wav(_level(_ascent(), 0.10)), -1.0)
	for b: Array in [[Team.DRAFT, [62, 69, 74], 0.05, 5.0], [Team.CHAIN, [69, 74, 81], 0.09, 3.0], [Team.SYNC, [74, 81, 86], 0.0, 4.0],
			[Team.SHARE, [81, 77, 74, 69], 0.07, 6.0], [Team.RESCUE, [62, 65, 69, 74, 77, 81], 0.07, 3.0]]:
		var s := Shot.new()
		_setup(s, _wav(_level(_notes(b[1], b[2], b[3]), 0.08)), -4.0)
		_buffs[b[0]] = s
	_voice.bus = bus(&"Effekte")
	_voice.volume_db = -7.0
	add_child(_voice)
	for i in 4:
		var p := AudioStreamPlayer3D.new()
		p.bus = bus(&"Antrieb")
		p.unit_size = 14.0
		p.max_distance = 420.0
		p.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_DISABLED
		add_child(p)
		_others.append(p)
	randomize()
	for p: AudioStreamPlayer in _loops + [_rail, _spark]:
		p.bus = bus(&"Antrieb")
	_wind.bus = bus(&"Wind")
	_skid.bus = bus(&"Effekte")
	_thud.max_polyphony = 3
	for p: AudioStreamPlayer in _loops + [_wind, _rail, _skid, _spark]:
		p.play()
	# Sicherheitsnetz: Überlagerungen werden nie lauter als dieser Deckel.
	if AudioServer.get_bus_effect_count(0) == 0:
		var limit := AudioEffectHardLimiter.new()
		limit.ceiling_db = -3.0
		AudioServer.add_bus_effect(0, limit)


## value 0 bis 1
static func set_volume(value: float) -> void:
	AudioServer.set_bus_mute(0, value < 0.005)
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(value * value, 0.0001)))


## Eigene Kanäle, damit sich jede Gruppe getrennt regeln lässt
static func bus(title: StringName) -> StringName:
	if AudioServer.get_bus_index(title) < 0:
		var over := &"Master" if title in [&"Stimmen", &"Welt"] else world_bus()
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, title)
		AudioServer.set_bus_send(AudioServer.bus_count - 1, over)
	return title


## Alles außer den Stimmen läuft hier durch, damit die Welt im Schatten dumpf klingen kann.
static func world_bus() -> StringName:
	return bus(&"Welt")


static func voice_bus() -> StringName:
	return bus(&"Stimmen")


## value 0 bis 1, bei 0.5 unverändert
static func set_group(title: StringName, value: float) -> void:
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index(bus(title)), linear_to_db(maxf(value * value * 4.0, 0.0001)))


func update(r: Runner, delta: float) -> void:
	_duck = maxf(0.0, _duck - delta * 1.2)
	# Zu Fuß bleibt es still, man hört nur Schritte. Im Flug mischt sich mit dem Tempo die Düse dazu.
	var jet := smoothstep(300.0, 620.0, r.speed)
	var goals: Array[float] = [0.0, 0.0, 0.0, 0.0]
	if not r.swimming:
		match r.gear:
			Runner.BOARD: goals[0] = 1.0
			Runner.BIKE: goals[1] = 1.0
			Runner.FLIGHT:
				goals[2] = 0.35 + 0.65 * jet
				goals[3] = 1.0 - 0.6 * jet
	var rev := clampf(r.speed / float(Runner.GEARS[r.gear].top), 0.0, 1.2)
	# Unter Last kräftiger, beim Rollen leiser
	_load = lerpf(_load, 1.0 if r.on_rail else clampf(r.move_input.y, 0.0, 1.0), 1.0 - exp(-5.0 * delta))
	var full := smoothstep(0.55, 1.0, r.skill.energy) * smoothstep(0.35, 0.9, rev) if r.gear != Runner.RUN and not r.swimming else 0.0
	_spark_db = lerpf(_spark_db, linear_to_db(maxf(full * SPARK, 0.0001)) - _duck * 11.0, 1.0 - exp(-4.0 * delta))
	loud(_spark, _spark_db)
	_spark.pitch_scale = lerpf(0.75, 1.12, minf(rev, 1.0))
	for g in 4:
		_mix[g] = move_toward(_mix[g], goals[g], delta * 2.6)
		loud(_loops[g], linear_to_db(maxf(sin(_mix[g] * PI * 0.5) * (0.55 + 0.45 * minf(rev, 1.0)), 0.0001)) + LOOP_DB[g] + lerpf(-3.5, 0.5, _load) - _duck * 11.0)
		if goals[g] > 0.0:
			_loops[g].pitch_scale = lerpf(_loops[g].pitch_scale, lerpf(0.7, 1.3, rev), 1.0 - exp(-6.0 * delta))
	_rail_mix = move_toward(_rail_mix, 1.0 if r.on_rail else 0.0, delta * 2.0)
	loud(_rail, linear_to_db(maxf(_rail_mix, 0.0001)) - 5.0)
	_skid_mix = move_toward(_skid_mix, _skid_goal, delta * 6.0)
	loud(_skid, linear_to_db(maxf(_skid_mix, 0.0001)) - 7.0 + _charge * 3.0)
	# Je voller der Drift geladen ist, desto heller klingt er.
	_charge = lerpf(_charge, r.skill.charge, 1.0 - exp(-10.0 * delta))
	_skid.pitch_scale = 0.9 + _charge * 0.7
	# Fahrtwind steigt nur wenig an, sonst addiert er sich zum Antrieb.
	var k := pow(clampf(r.speed / 700.0, 0.0, 1.0), 0.5)
	_wind_db = lerpf(_wind_db, linear_to_db(0.0005 + k * 0.42) - _duck * 6.0, 1.0 - exp(-5.0 * delta))
	loud(_wind, _wind_db)
	_wind.pitch_scale = lerpf(0.7, 1.9, k)


func step() -> void:
	var s := _steps[ground]
	s.pitch_scale = randf_range(0.9, 1.1)
	s.play()


## kind wie Runner.landing: perfekt rastet hell ein, normal rumst nach Wucht, hart scheppert.
func land(impact: float, kind: int) -> void:
	if kind == Runner.PERFECT:
		_click.pitch_scale = 1.5
		_click.play()
		whoosh(1.7)
		return
	_land.volume_db = lerpf(-15.0, -2.0, clampf(impact / 34.0, 0.0, 1.0))
	_land.pitch_scale = randf_range(0.9, 1.1)
	_land.play()
	if kind == Runner.HARD:
		thud(34.0)
		_crash.volume_db = -11.0
		_crash.pitch_scale = 0.62
		_crash.play()


func whoosh(pitch: float) -> void:
	_whoosh.pitch_scale = pitch
	_whoosh.play()


func shift(to: int, perfect: bool) -> void:
	_changes[clampi(to, 1, 3) - 1].play()
	if perfect:
		whoosh(1.5)


## Zurückschalten: Das Fahrzeug klappt zusammen.
func fold() -> void:
	_fold.play()


## Zurück in der Sonne
func sunlit() -> void:
	_glow.play()


## Knapp vorbei: ein kurzes Zischen
func swish() -> void:
	whoosh(2.3)


func boom() -> void:
	# Nach dem Knall ist es einen Moment fast still.
	_duck = 1.7
	_boom.play()


func crash(impact: float) -> void:
	_duck = 0.7
	_crash.volume_db = lerpf(-8.0, 0.0, clampf(impact / 120.0, 0.0, 1.0))
	_crash.pitch_scale = randf_range(0.85, 1.05)
	_crash.play()


func thud(impact: float) -> void:
	_thud.volume_db = lerpf(-14.0, -3.0, clampf(impact / 40.0, 0.0, 1.0))
	_thud.pitch_scale = randf_range(0.8, 1.2)
	_thud.play()


func skid(on: bool) -> void:
	_skid_goal = 1.0 if on else 0.0


## Gelungene Technik: Jede weitere in der Kette klingt eine Stufe höher.
func technique(kind: StringName, chain: int) -> void:
	var p: Shot = _bells[kind]
	p.pitch_scale = pow(2.0, (LADDER[mini(chain, LADDER.size()) - 1] - LADDER[0]) / 12.0)
	p.play()


## Vorteil durch einen Mitspieler
func buff(kind: StringName) -> void:
	_buffs[kind].play()


## Tiefes Grollen der Schattenwelle, läuft im Kreis
static func wave_loop() -> AudioStreamWAV:
	var low := _tones(3.0, [[41.0, 1.0], [55.0, 0.7], [61.5, 0.5], [87.0, 0.25]], 5.0)
	var hiss := _seamless(_noise(3.4, 0.05), 0.4)
	var out := PackedFloat32Array()
	out.resize(low.size())
	for i in out.size():
		out[i] = low[i] * 0.7 + (hiss[i] if i < hiss.size() else 0.0) * 0.9
	return _wav(_level(out, 0.16), true)


## Kurze Tonfolge, aus denselben Tönen wie die Techniken
static func _notes(list: Array, apart: float, decay: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(int((list.size() * apart + 0.9) * RATE))
	for k in list.size():
		var f := 440.0 * pow(2.0, (list[k] - 69) / 12.0)
		var from := int(k * apart * RATE)
		for i in range(from, out.size()):
			var t := float(i - from) / RATE
			out[i] += (sin(TAU * f * t) + 0.35 * sin(TAU * f * 2.0 * t)) * exp(-t * decay) * minf(1.0, t * 80.0)
	return out


## Bewohner reden in Silbentönen. Jeder hat seine eigene Stimmlage, Fragen enden oben.
func speak(text: String, who: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(text)
	var out := PackedFloat32Array()
	var base: float = [150.0, 118.0, 205.0, 170.0, 240.0, 132.0][who % 6] * (1.0 + 0.03 * (who % 5))
	var words := text.split(" ", false)
	for w in mini(words.size(), 9):
		for k in clampi(roundi(words[w].length() / 3.0), 1, 3):
			var long := rng.randf_range(0.075, 0.12)
			var f := base * pow(2.0, [0, 2, 3, 5, 7][rng.randi() % 5] / 12.0)
			if w == words.size() - 1 and text.ends_with("?"):
				f *= 1.4
			var vowel: float = [700.0, 480.0, 1900.0, 900.0, 1250.0][rng.randi() % 5]
			var from := out.size()
			out.resize(from + int(long * RATE))
			for i in range(from, out.size()):
				var t := float(i - from) / RATE
				var x := t / long
				var v := 0.0
				for h in range(1, 9):
					v += sin(TAU * f * h * t * (1.0 + 0.04 * x)) * exp(-pow((f * h - vowel) / 420.0, 2.0)) + (0.5 * sin(TAU * f * t) if h == 1 else 0.0)
				out[i] = v * sin(PI * minf(1.0, x)) 
		var gap := out.size()
		out.resize(gap + int((0.13 if words[w].right(1) in [".", ",", "!", "?"] else 0.035) * RATE))
	_voice.stream = _wav(_level(out, 0.10))
	_voice.play()


## Antriebe der vier nächsten Mitspieler, alle weiteren bleiben still
func others(list: Array, eye: Vector3) -> void:
	var near := list.filter(func(o: RemotePlayer) -> bool: return o.known and o.visible and o.gear() != Runner.RUN and o.place().distance_to(eye) < 400.0)
	near.sort_custom(func(a: RemotePlayer, b: RemotePlayer) -> bool: return a.place().distance_to(eye) < b.place().distance_to(eye))
	for i in 4:
		var p := _others[i]
		if i >= near.size():
			p.stop()
			continue
		var o: RemotePlayer = near[i]
		var kind := 0 if o.gear() == Runner.BOARD else (1 if o.gear() == Runner.BIKE else 2)
		if p.stream != _engines[kind] or not p.playing:
			p.stream = _engines[kind]
			p.play(randf())
		p.position = o.place()
		p.volume_db = -3.0
		# Vorbeifahrt: der Ton sinkt, sobald sich jemand entfernt
		var toward := (eye - o.place()).normalized().dot(o.fwd) * o.speed()
		p.pitch_scale = clampf(lerpf(0.75, 1.25, clampf(o.speed() / float(Runner.GEARS[o.gear()].top), 0.0, 1.0)) * 340.0 / (340.0 - clampf(toward, -300.0, 170.0)), 0.4, 2.2)


func gather(g: StringName) -> void:
	_goods[g].pitch_scale = randf_range(0.95, 1.06)
	_goods[g].play()


## Etwas wandert ins Lager: Mehrere hintereinander klettern die Leiter hinauf.
func stow() -> void:
	var now := Time.get_ticks_msec() * 0.001
	if now - _stow_at < 0.05:
		return
	_stow_step = _stow_step + 1 if now - _stow_at < 2.0 else 1
	_stow_at = now
	technique(&"shift", _stow_step)


## Spende: ein kurzer Lauf nach oben
func donate() -> void:
	for i in 3:
		get_tree().create_timer(i * 0.09).timeout.connect(technique.bind(&"shift", _stow_step + i * 2))
	stow()


## Tor im Zeitlauf, step = wievieltes
func gate(step: int) -> void:
	technique(&"shift", step + 2)


func finish(medal: int) -> void:
	_chime.pitch_scale = [0.75, 0.84, 0.89, 1.0, 1.122][medal]
	_chime.play()


## Ein Lichtanker geht an: drei Töne aufwärts, der letzte bleibt stehen
func ignite() -> void:
	for k in 3:
		get_tree().create_timer(k * 0.17).timeout.connect(technique.bind(&"landing", 1 + k * 2))
	_chime.pitch_scale = 1.0
	get_tree().create_timer(0.5).timeout.connect(_chime.play)


## Der Leuchtturm brennt
func triumph() -> void:
	_triumph.play()


## Angehaltenes Spiel: Motoren und Wind schweigen, die Musik läuft weiter.
func hush(on: bool) -> void:
	if on == _quiet:
		return
	_quiet = on
	for p: AudioStreamPlayer in _loops + [_wind, _rail, _skid, _spark]:
		p.stream_paused = on


## Die Energie ist weg, das Verblassen beginnt.
func dim() -> void:
	_chime.pitch_scale = 0.42
	_chime.play()
	_duck = 1.0


## Funksignal der verlorenen Ladung, near von 0 bis 1
func beep(near: float) -> void:
	_radio.volume_db = lerpf(-20.0, -7.0, near)
	_radio.pitch_scale = lerpf(0.9, 1.25, near)
	_radio.play()


func splash() -> void:
	_splash.play()


# --- Klang berechnen ---------------------------------------------------------

## 0 Board, 1 Bike, 2 Düse, 3 Gleitflug. Alle elektrisch: Spulen, die gegeneinander schweben, und ein feines Singen
static func engine_loop(g: int) -> PackedFloat32Array:
	match g:
		0:
			var hum := _tones(2.0, [[98.0, 1.0], [99.0, 0.7], [147.0, 0.45], [196.0, 0.4], [294.0, 0.18], [589.0, 0.07], [784.0, 0.05]], 3.0)
			return _level(_blend(hum, _seamless(_noise(2.4, 0.3, 0.1), 0.4), 0.10), LOOP_RMS)
		1:
			var motor := _tones(2.0, [[64.0, 1.0], [65.0, 0.5], [96.0, 0.6], [128.0, 0.8], [192.0, 0.55], [256.0, 0.35], [384.0, 0.25], [768.0, 0.10], [1152.0, 0.07]], 12.0)
			for i in motor.size():
				# Magnete, die nacheinander greifen
				var x := float(i) / motor.size()
				motor[i] = tanh(motor[i] * (1.2 + 0.5 * sin(TAU * 64.0 * x) * sin(TAU * 7.0 * x)))
			return _level(_blend(motor, _seamless(_noise(2.4, 0.25, 0.03), 0.4), 0.16), LOOP_RMS)
		2:
			return _level(_blend(_seamless(_noise(3.4, 0.14), 0.4),
				_tones(3.0, [[70.0, 1.0], [71.0, 0.6], [140.0, 0.6], [880.0, 0.12], [885.0, 0.10], [1174.0, 0.07]], 9.0), 0.45), LOOP_RMS)
	return _level(_blend(_seamless(_noise(3.4, 0.2), 0.4),
		_tones(3.0, [[110.0, 1.0], [165.0, 0.7], [660.0, 0.12]], 1.0), 0.45), LOOP_RMS)


## Roboterschritt: feines Surren im Gelenk, dann der Boden. 0 Gras, 1 Stein, 2 Sand, 3 Straße, 4 Schnee
static func _footstep(kind: int) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(int(0.2 * RATE))
	var skin: Array = [[0.22, 0.02, 30.0], [0.6, 0.15, 60.0], [0.45, 0.12, 20.0], [0.75, 0.2, 80.0], [0.35, 0.08, 17.0]][kind]
	var rough := _level(_noise(0.2, skin[0], skin[1]), 0.3)
	var hard: float = [0.12, 0.5, 0.05, 0.6, 0.04][kind]
	var phase := 0.0
	for i in out.size():
		var t := float(i) / RATE
		phase += TAU * lerpf(950.0, 430.0, minf(t * 14.0, 1.0)) / RATE
		var late := maxf(t - 0.035, 0.0)
		var on := minf(late * 900.0, 1.0)
		var crunch := 1.0 if kind != 4 else 0.45 + 0.55 * signf(sin(late * 420.0))
		out[i] = sin(phase) * 0.07 * exp(-t * 26.0) + rough[i] * on * exp(-late * skin[2]) * crunch \
			+ (sin(TAU * 1240.0 * late) * 0.5 + sin(TAU * 240.0 * late)) * hard * on * exp(-late * 70.0)
	return out


## Stellmotor, dessen Ton von a nach b gleitet
static func _servo(length: float, a: float, b: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(int(length * RATE))
	var phase := 0.0
	for i in out.size():
		var x := float(i) / out.size()
		phase += TAU * lerpf(a, b, x * x * (3.0 - 2.0 * x)) / RATE
		out[i] = (sin(phase) + 0.4 * sin(phase * 3.0) + 0.2 * sin(phase * 7.0)) * sin(PI * minf(x * 1.05, 1.0)) * (1.0 + 0.3 * sin(phase * 0.125))
	return out


## Umbau in drei Schritten: ausklappen, einrasten, zünden
static func _change(to: int) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(int(1.15 * RATE))
	var parts: Array = [[0.0, _servo(0.26, 180.0 + 40.0 * to, 420.0 + 90.0 * to), 0.30]]
	for k in to + 1:
		parts.append([0.16 + 0.32 * k / (to + 1.0), _clunk(), 0.55 + 0.25 * k])
	var fire := _swell(_noise(0.62, 0.16 + 0.08 * to))
	parts.append([0.42, _level(fire, 0.22), 1.0])
	parts.append([0.46, _servo(0.6, 110.0 * to, 260.0 + 160.0 * to), 0.16])
	for p: Array in parts:
		var from := int(p[0] * RATE)
		for i in p[1].size():
			if from + i < out.size():
				out[from + i] += p[1][i] * p[2]
	return out


## Einpacken: Holz klopft, Stein klackt, Erz klingt metallisch, Sand rieselt, Schrott scheppert, Splitter singen
static func _pick(g: StringName) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(int(0.7 * RATE))
	# [Tonhöhen, Ausklang, Anteil Rauschen, Helligkeit des Rauschens, Schläge]
	var how: Array = {Goods.WOOD: [[210.0, 480.0], 26.0, 0.25, 0.2, 2], Goods.STONE: [[620.0, 1130.0], 45.0, 0.5, 0.4, 2],
		Goods.ORE: [[880.0, 2210.0, 3370.0], 11.0, 0.15, 0.5, 2], Goods.SAND: [[90.0], 9.0, 1.2, 0.35, 1],
		Goods.SCRAP: [[410.0, 990.0, 1730.0], 15.0, 0.35, 0.6, 3], Goods.SHARD: [[1174.7, 1760.0, 2349.0], 6.0, 0.0, 0.5, 3]}[g]
	var rough := _level(_noise(0.7, how[3], 0.05), 0.3)
	for k: int in how[4]:
		var from := int(k * (0.10 if g != Goods.SHARD else 0.07) * RATE)
		var bend := 1.0 + 0.12 * k
		for i in range(from, out.size()):
			var t := float(i - from) / RATE
			var a := exp(-t * how[1]) * minf(1.0, t * 500.0) * (0.7 + 0.3 * k)
			for n: int in how[0].size():
				out[i] += sin(TAU * how[0][n] * bend * t) * a / (n + 1.0)
			out[i] += rough[i - from] * how[2] * exp(-t * how[1] * 0.7)
	return out


## Kurzes, helles Aufladen
static func _charging() -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(int(0.9 * RATE))
	for k in 5:
		var f := 440.0 * pow(2.0, ([62, 69, 74, 77, 81][k] - 69) / 12.0) * 2.0
		var from := int(k * 0.06 * RATE)
		for i in range(from, out.size()):
			var t := float(i - from) / RATE
			out[i] += sin(TAU * f * t) * exp(-t * 6.0) * minf(1.0, t * 60.0) * (0.5 + 0.12 * k)
	return out


## Tiefpassgefiltertes Rauschen, mit high > 0 zusätzlich ohne Bässe
## Setzt eine Lautstärke nur, wenn man den Unterschied hören könnte. Jedes Setzen legt in der Engine ein neues
## Paket für den Tonfaden an; bei vielen hundert Bildern je Sekunde kann sie es wegräumen, während er noch liest.
static func loud(p: Node, db: float) -> void:
	if db < -58.0:
		db = -80.0
	if absf(p.volume_db - db) > 0.15:
		p.volume_db = db


static func _noise(length: float, cutoff: float, high := 0.004) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(int(length * RATE))
	var a := 0.0
	var b := 0.0
	var base := 0.0
	for i in out.size():
		a += (randf_range(-1.0, 1.0) - a) * cutoff
		b += (a - b) * cutoff
		base += (b - base) * high
		out[i] = b - base
	return out


## Töne mit ganzer Schwingungszahl pro Schleife, dadurch ohne Knacken
static func _tones(length: float, parts: Array, wobble: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(int(length * RATE))
	for p: Array in parts:
		var turns := roundf(p[0] * length)
		for i in out.size():
			var x := float(i) / out.size()
			out[i] += sin(TAU * turns * x) * p[1] * (1.0 + 0.18 * sin(TAU * roundf(wobble * length) * x))
	return out


static func _bell(parts: Array, decay: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(int(1.4 * RATE))
	var f := 440.0 * pow(2.0, (LADDER[0] - 69) / 12.0)
	for p: Array in parts:
		for i in out.size():
			var t := float(i) / RATE
			out[i] += sin(TAU * f * p[0] * t) * p[1] * exp(-t * decay * maxf(1.0, p[0] * 0.8)) * minf(1.0, t * 300.0)
	return out


## Kurzer aufsteigender Akkord fürs Ziel
static func _fanfare() -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(int(2.6 * RATE))
	var notes: Array[int] = [62, 69, 74, 77, 81, 86]
	for k in notes.size():
		var f := 440.0 * pow(2.0, (notes[k] - 69) / 12.0)
		var from := int(k * 0.09 * RATE)
		for i in range(from, out.size()):
			var t := float(i - from) / RATE
			out[i] += (sin(TAU * f * t) + 0.4 * sin(TAU * f * 2.0 * t) * exp(-t * 4.0)) * exp(-t * 1.9) * minf(1.0, t * 250.0)
	return out


## Aufsteigende Fanfare von fünf Sekunden: d-Moll öffnet sich über F nach D-Dur
static func _ascent() -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(int(5.6 * RATE))
	# [Beginn, Länge des Ausklangs, Töne]
	var steps: Array = [[0.0, 2.2, [50, 62, 65, 69]], [0.6, 2.2, [53, 65, 69, 72]], [1.2, 2.2, [55, 67, 71, 74]],
		[1.8, 0.9, [81]], [2.0, 0.9, [83]], [2.2, 0.9, [86]], [2.4, 0.42, [50, 62, 66, 69, 74, 78, 86]]]
	for s: Array in steps:
		var from := int(s[0] * RATE)
		for note: int in s[2]:
			var f := 440.0 * pow(2.0, (note - 69) / 12.0)
			var loud := 1.0 if note > 60 else 1.4
			for i in range(from, out.size()):
				var t := float(i - from) / RATE
				var a := exp(-t * s[1]) * minf(1.0, t * 40.0) * loud
				if a < 0.002 and t > 0.1:
					break
				out[i] += (sin(TAU * f * t) + 0.45 * sin(TAU * f * 2.0 * t) + 0.22 * sin(TAU * f * 3.0 * t) * exp(-t * 2.0)) * a
	var tail := int(0.3 * RATE)
	for i in tail:
		out[out.size() - 1 - i] *= float(i) / tail
	return out


## Blendet das Ende in den Anfang über, die Schleife wird um fade kürzer
static func _seamless(raw: PackedFloat32Array, fade_s: float) -> PackedFloat32Array:
	var fade := int(fade_s * RATE)
	var n := raw.size() - fade
	for i in fade:
		var k := float(i) / fade
		raw[i] = raw[i] * sqrt(k) + raw[n + i] * sqrt(1.0 - k)
	raw.resize(n)
	return raw


static func _blend(a: PackedFloat32Array, b: PackedFloat32Array, amount: float) -> PackedFloat32Array:
	var x := _level(a, 0.2)
	var y := _level(b, 0.2)
	for i in x.size():
		x[i] = x[i] * (1.0 - amount) + y[i % y.size()] * amount
	return x


static func _shape(raw: PackedFloat32Array, decay: float) -> PackedFloat32Array:
	for i in raw.size():
		raw[i] *= exp(-float(i) / RATE * decay)
	return raw


static func _swell(raw: PackedFloat32Array) -> PackedFloat32Array:
	for i in raw.size():
		raw[i] *= pow(sin(PI * i / raw.size()), 2.0)
	return raw


static func _clunk() -> PackedFloat32Array:
	var out := _noise(0.22, 0.5)
	for i in out.size():
		var t := float(i) / RATE
		out[i] = out[i] * exp(-t * 60.0) * 0.8 + sin(TAU * (170.0 - t * 300.0) * t) * exp(-t * 24.0) * 0.6
	return out


static func _level(raw: PackedFloat32Array, rms: float) -> PackedFloat32Array:
	var sum := 0.0
	for v in raw:
		sum += v * v
	var k := rms / maxf(sqrt(sum / raw.size()), 0.00001)
	for i in raw.size():
		raw[i] = clampf(raw[i] * k, -0.95, 0.95)
	return raw


static func _wav(raw: PackedFloat32Array, loop := false) -> AudioStreamWAV:
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	if loop:
		# Beim Mischen wird über die Nahtstelle hinaus gelesen. Dort muss die Schleife weitergehen,
		# sonst knackt es bei jedem Durchlauf.
		const EDGE := 32
		var n := raw.size()
		raw = raw.slice(n - EDGE) + raw + raw.slice(0, EDGE)
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = EDGE
		w.loop_end = EDGE + n
	var data := PackedByteArray()
	data.resize(raw.size() * 2)
	for i in raw.size():
		data.encode_s16(i * 2, int(raw[i] * 32000.0))
	w.data = data
	return w


func _player(stream: AudioStream, db: float) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	_setup(p, stream, db)
	return p


func _setup(p: Object, stream: AudioStream, db: float) -> void:
	p.stream = stream
	p.volume_db = db
	if p is Shot:
		p.owner = self
	else:
		add_child(p)


## Einmaliger Klang aus dem Vorrat. Ist keiner frei, weicht der am längsten laufende.
func shoot(shot: Shot) -> void:
	var same := 0
	var oldest: AudioStreamPlayer
	var pick: AudioStreamPlayer
	for p in _pool:
		if not p.playing:
			pick = p
		elif p.stream == shot.stream:
			same += 1
			if not oldest or p.get_playback_position() > oldest.get_playback_position():
				oldest = p
	if same >= shot.max_polyphony:
		pick = oldest
	if not pick:
		pick = _pool[_turn % _pool.size()]
		_turn += 1
	pick.stream = shot.stream
	pick.volume_db = shot.volume_db
	pick.pitch_scale = shot.pitch_scale
	pick.play()
