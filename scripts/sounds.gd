class_name Sounds
extends Node
## Alle Geräusche werden beim Start berechnet, es gibt keine Audiodateien.
## Jede Schleife wird auf dieselbe Lautheit gebracht, damit kein Gang heraussticht.

const RATE := 22050
const LOOP_RMS := 0.13          ## gemeinsame Lautheit aller Antriebe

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
var _step := Shot.new()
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
var _radio := Shot.new()
var _triumph := Shot.new()
var _quiet := false             ## Spiel angehalten

## d-Moll-Pentatonik, passt zu jedem Akkord der Tagesmusik
const LADDER: Array[int] = [74, 77, 79, 81, 84, 86, 89, 91]
## Technik: [Obertöne als Vielfaches und Stärke], Ausklang
const TIMBRES := {
	&"surf": [[[1.0, 1.0], [2.0, 0.55], [0.5, 0.3]], 2.4],
	&"landing": [[[1.0, 1.0], [2.0, 0.4], [3.01, 0.18]], 2.8],
	&"drift": [[[1.0, 0.9], [1.5, 0.45], [3.0, 0.3], [4.0, 0.12]], 3.6],
	&"near": [[[2.0, 0.8], [4.02, 0.5], [6.1, 0.2]], 7.0],
	&"shift": [[[1.0, 0.7], [2.0, 0.7], [4.0, 0.3]], 5.0],
}


func _ready() -> void:
	for i in POOL:
		var p := AudioStreamPlayer.new()
		p.bus = bus(&"Effekte")
		add_child(p)
		_pool.append(p)
	seed(7)
	for g in 4:
		var p := _player(_wav(engine_loop(g), true), -80.0)
		_loops.append(p)
	_setup(_wind, _wav(_level(_seamless(_noise(3.4, 0.10), 0.4), LOOP_RMS), true), -80.0)
	_setup(_rail, _wav(_level(_tones(2.0, [[220.0, 0.5], [330.0, 0.35], [441.0, 0.2], [55.0, 0.6]], 3.0), LOOP_RMS), true), -80.0)
	_setup(_skid, _wav(_level(_seamless(_noise(2.4, 0.45, 0.15), 0.4), LOOP_RMS), true), -80.0)
	_setup(_step, _wav(_level(_shape(_noise(0.09, 0.25), 38.0), 0.10)), -9.0)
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
	_setup(_chime, _wav(_level(_fanfare(), 0.09)), -2.0)
	_setup(_radio, _wav(_level(_shape(_tones(0.16, [[1174.0, 1.0], [2349.0, 0.25]], 1.0), 14.0), 0.09)), -20.0)
	_setup(_triumph, _wav(_level(_ascent(), 0.10)), -1.0)
	randomize()
	for p: AudioStreamPlayer in _loops + [_rail]:
		p.bus = bus(&"Antrieb")
	_wind.bus = bus(&"Wind")
	_skid.bus = bus(&"Effekte")
	_step.max_polyphony = 3
	_thud.max_polyphony = 3
	for p: AudioStreamPlayer in _loops + [_wind, _rail, _skid]:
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
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, title)
	return title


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
	for g in 4:
		_mix[g] = move_toward(_mix[g], goals[g], delta * 2.6)
		_loops[g].volume_db = linear_to_db(maxf(sin(_mix[g] * PI * 0.5) * (0.55 + 0.45 * minf(rev, 1.0)), 0.0001)) + LOOP_DB[g] - _duck * 6.0
		if goals[g] > 0.0:
			_loops[g].pitch_scale = lerpf(_loops[g].pitch_scale, lerpf(0.7, 1.3, rev), 1.0 - exp(-6.0 * delta))
	_rail_mix = move_toward(_rail_mix, 1.0 if r.on_rail else 0.0, delta * 2.0)
	_rail.volume_db = linear_to_db(maxf(_rail_mix, 0.0001)) - 5.0
	_skid_mix = move_toward(_skid_mix, _skid_goal, delta * 6.0)
	_skid.volume_db = linear_to_db(maxf(_skid_mix, 0.0001)) - 7.0 + _charge * 3.0
	# Je voller der Drift geladen ist, desto heller klingt er.
	_charge = lerpf(_charge, r.skill.charge, 1.0 - exp(-10.0 * delta))
	_skid.pitch_scale = 0.9 + _charge * 0.7
	# Fahrtwind steigt nur wenig an, sonst addiert er sich zum Antrieb.
	var k := pow(clampf(r.speed / 700.0, 0.0, 1.0), 0.5)
	_wind.volume_db = lerpf(_wind.volume_db, linear_to_db(0.0005 + k * 0.42) - _duck * 6.0, 1.0 - exp(-5.0 * delta))
	_wind.pitch_scale = lerpf(0.7, 1.9, k)


func step() -> void:
	_step.pitch_scale = randf_range(0.85, 1.15)
	_step.play()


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
	_click.pitch_scale = 0.8 + to * 0.12
	_click.play()
	whoosh(1.5 if perfect else 0.95)


func boom() -> void:
	_duck = 1.0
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
	for p: AudioStreamPlayer in _loops + [_wind, _rail, _skid]:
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

## 0 Board-Summen, 1 Motor, 2 Düse, 3 Gleitflug
static func engine_loop(g: int) -> PackedFloat32Array:
	match g:
		0:
			return _level(_tones(2.0, [[98.0, 1.0], [147.0, 0.5], [196.0, 0.35], [294.0, 0.12]], 2.0), LOOP_RMS)
		1:
			var motor := _tones(2.0, [[64.0, 1.0], [96.0, 0.7], [128.0, 0.8], [192.0, 0.5], [256.0, 0.4], [384.0, 0.22], [512.0, 0.12]], 16.0)
			for i in motor.size():
				motor[i] = tanh(motor[i] * 1.3)
			return _level(_blend(motor, _seamless(_noise(2.4, 0.2), 0.4), 0.2), LOOP_RMS)
		2:
			return _level(_blend(_seamless(_noise(3.4, 0.14), 0.4),
				_tones(3.0, [[70.0, 1.0], [140.0, 0.6], [880.0, 0.10], [1174.0, 0.06]], 9.0), 0.4), LOOP_RMS)
	return _level(_blend(_seamless(_noise(3.4, 0.2), 0.4),
		_tones(3.0, [[110.0, 1.0], [165.0, 0.7], [660.0, 0.12]], 1.0), 0.45), LOOP_RMS)


## Tiefpassgefiltertes Rauschen, mit high > 0 zusätzlich ohne Bässe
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
