class_name Ambience
extends Node
## Geräusche der Gegend: Wiese mit Vögeln, Blätter, Meer, Wüstenwind, Höhenwind, dazu das Dröhnen im
## Schatten. Zu hören ist sie nur bei langsamer Fahrt. Vor der Nacht verstummt sie: die erste Warnung.
## Hier steht auch, wie der Boden klingt und wie sehr ein Ort hallt.

const FULL := 40.0 / 3.6         ## bis zu diesem Tempo ganz zu hören
const GONE := 110.0 / 3.6
const LAYERS: Array[StringName] = [&"wiese", &"blaetter", &"meer", &"sand", &"hoehe", &"schatten"]
const LOUD: Array[float] = [-9.0, -14.0, -7.0, -11.0, -10.0, -6.0]

enum { GRASS, STONE, SAND, ROAD, SNOW }

var planet: Planet
var country: Country
var ground := GRASS              ## worauf man gerade geht
var hall := 0.0                  ## 0 = freies Feld, 1 = Röhre oder enge Schlucht
var dull := 0.0                  ## 1 = alles klingt dumpf, beim Verblassen
var _players: Array[AudioStreamPlayer] = []
var _now: Array[float] = []
var _goal: Array[float] = []
var _wait := 0.0
var _reverbs: Array[AudioEffectReverb] = []
var _muffle := AudioEffectLowPassFilter.new()


func _ready() -> void:
	seed(11)
	for i in LAYERS.size():
		var p := AudioStreamPlayer.new()
		p.stream = Sounds._wav(Sounds._level(_loop(i), Sounds.LOOP_RMS * 0.6), true)
		p.bus = Sounds.bus(&"Umgebung")
		p.volume_db = -80.0
		add_child(p)
		p.play()
		_players.append(p)
		_now.append(0.0)
		_goal.append(0.0)
	randomize()
	for title: StringName in [&"Effekte", &"Antrieb"]:
		var b := AudioServer.get_bus_index(Sounds.bus(title))
		var r := AudioEffectReverb.new()
		r.room_size = 0.62
		r.damping = 0.55
		r.hipass = 0.2
		r.wet = 0.0
		AudioServer.add_bus_effect(b, r)
		AudioServer.set_bus_effect_enabled(b, AudioServer.get_bus_effect_count(b) - 1, false)
		_reverbs.append(r)
	_muffle.cutoff_hz = 20000.0
	AudioServer.add_bus_effect(AudioServer.get_bus_index(Sounds.world_bus()), _muffle)


func hush(on: bool) -> void:
	for p in _players:
		p.stream_paused = on


## light = Licht am Ort, dusk = Sekunden bis zur Nacht, fading = 0 bis 1 beim Verblassen
func update(r: Runner, light: float, dusk: float, fading: float, delta: float) -> void:
	_wait -= delta
	if _wait <= 0.0:
		_wait = 0.25
		_listen(r, light, dusk)
	var slow := 1.0 - smoothstep(FULL, GONE, r.speed)
	for i in _players.size():
		# Das Dröhnen im Schatten bleibt auch in schneller Fahrt.
		var want := _goal[i] * (slow if i < 5 else 0.55 + 0.45 * slow)
		_now[i] = move_toward(_now[i], want, delta * 0.5)
		Sounds.loud(_players[i], linear_to_db(maxf(_now[i], 0.0001)) + LOUD[i])
	for k in _reverbs.size():
		var fx := _reverbs[k]
		fx.wet = move_toward(fx.wet, hall * (0.30 if k == 0 else 0.16), delta * 0.4)
		var b := AudioServer.get_bus_index([&"Effekte", &"Antrieb"][k])
		for n in AudioServer.get_bus_effect_count(b):
			if AudioServer.get_bus_effect(b, n) == fx and AudioServer.is_bus_effect_enabled(b, n) != (fx.wet > 0.005):
				AudioServer.set_bus_effect_enabled(b, n, fx.wet > 0.005)
	dull = move_toward(dull, maxf(fading, 0.32 * (1.0 - light)), delta * (3.0 if fading > dull else 1.5))
	_muffle.cutoff_hz = 20000.0 * pow(0.018, dull)


func _listen(r: Runner, light: float, dusk: float) -> void:
	var q := r.up * Planet.RADIUS
	var h := planet.height(q)
	var dry := planet.desert(q)
	var polar := smoothstep(0.86, 0.92, absf(r.up.y))
	var sea := 1.0 - smoothstep(2.0, 16.0, h)
	var high := smoothstep(170.0, 330.0, h)
	var above := 1.0 - smoothstep(20.0, 160.0, r.height_above())
	var awake := smoothstep(20.0, 75.0, dusk) * light
	var green := (1.0 - dry) * (1.0 - polar) * (1.0 - high)
	_goal[0] = green * (1.0 - sea) * above * awake
	_goal[1] = green * above * (0.35 + 0.65 * awake)
	_goal[2] = sea * above
	_goal[3] = dry * (1.0 - sea) * above
	_goal[4] = maxf(high, maxf(polar * 0.8, 1.0 - above))
	_goal[5] = 1.0 - light
	if r.on_rail:
		for i in 5:
			_goal[i] = 0.0
	ground = _ground_kind(r.up, h, dry, polar)
	hall = _space(r, h)


func _ground_kind(up: Vector3, h: float, dry: float, polar: float) -> int:
	var q := up * Planet.RADIUS
	if planet.courses.covers(q, 0.5) or not country.lanes_near(up, 5.0).is_empty():
		return ROAD
	for s in country.sites_near(up, 0.0):
		if s.w >= Country.TOWN_SIZE and up.distance_to(Vector3(s.x, s.y, s.z)) * Planet.RADIUS < 42.0:
			return STONE
	if polar > 0.5:
		return SNOW
	if dry > 0.5 or h < 4.0:
		return SAND
	return STONE if h > 260.0 or planet.normal_at(up, 3.0).dot(up) < 0.80 else GRASS


## Wie eng ist es hier? Röhre und Gewölbe voll, sonst zählt, wie hoch das Gelände ringsum steht.
func _space(r: Runner, h: float) -> float:
	if r.on_rail:
		return 0.8
	if planet.courses.roofed(r.up * Planet.RADIUS):
		return 1.0
	if r.height_above() > 40.0:
		return 0.0
	var side := r.fwd.cross(r.up) * (70.0 / Planet.RADIUS)
	var walls := minf(planet.natural((r.up + side).normalized() * Planet.RADIUS), planet.natural((r.up - side).normalized() * Planet.RADIUS))
	return 0.8 * smoothstep(8.0, 34.0, walls - h)


static func _loop(i: int) -> PackedFloat32Array:
	match i:
		0:
			return _birds()
		1:
			return _gusts(Sounds._noise(8.4, 0.5, 0.25), 3.0, 0.35)
		2:
			return _gusts(Sounds._noise(8.4, 0.12, 0.01), 1.0, 0.75)
		3:
			return _gusts(Sounds._noise(8.4, 0.35, 0.12), 2.0, 0.6)
		4:
			return _gusts(Sounds._noise(8.4, 0.07, 0.02), 2.0, 0.55)
	# Schatten: tiefes Dröhnen und ein Flüstern darüber
	var low := Sounds._tones(8.0, [[43.0, 1.0], [46.0, 0.8], [65.0, 0.4]], 0.375)
	return Sounds._blend(low, _gusts(Sounds._noise(8.4, 0.6, 0.35), 5.0, 0.95), 0.22)


## Rauschen, das in ganzen Wellen an- und abschwillt
static func _gusts(raw: PackedFloat32Array, waves: float, deep: float) -> PackedFloat32Array:
	var out := Sounds._seamless(raw, 0.4)
	for k in out.size():
		var x := float(k) / out.size()
		out[k] *= 1.0 - deep * (0.5 + 0.3 * cos(TAU * waves * x) + 0.2 * cos(TAU * (waves * 2.0 + 1.0) * x + 1.3))
	return out


## Einzelne Rufe aus kurzen Pfeiftönen, weit verteilt
static func _birds() -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(12 * Sounds.RATE)
	for call: Array in [[0.4, 3100.0, 3, 1.0], [1.9, 2500.0, 2, 0.5], [3.6, 3500.0, 5, 0.7], [5.4, 2300.0, 2, 0.8], [7.1, 3050.0, 4, 0.45], [8.8, 2700.0, 3, 0.9], [10.3, 3700.0, 4, 0.5]]:
		for n: int in call[2]:
			var from := int((call[0] + n * randf_range(0.13, 0.17)) * Sounds.RATE)
			var f: float = call[1] * randf_range(0.94, 1.06)
			var phase := 0.0
			for k in 2200:
				var x := k / 2200.0
				phase += TAU * f * (1.0 + 0.16 * sin(PI * x * 1.4)) / Sounds.RATE
				out[from + k] += sin(phase) * pow(sin(PI * x), 2.0) * call[3]
	var air := Sounds._noise(12.0, 0.4, 0.2)
	for k in out.size():
		out[k] += air[k] * 0.12
	return out
