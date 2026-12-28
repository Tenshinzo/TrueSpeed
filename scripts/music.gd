class_name Music
extends Node
## Musik aus gleich langen Schichten, die immer gemeinsam laufen. Tempo, Flow und Dunkelheit
## bestimmen nur, wie laut jede Schicht ist. Die Schichten entstehen mit tools/music/render.js.

const LAYERS: Array[String] = ["flaeche", "zupfen", "bass", "takt", "schlagzeug", "melodie", "nachtflaeche", "herzschlag", "nachtmotiv",
	"stadt1", "stadt2", "stadt3", "stadt4", "stadt5"]
const CITY := 9                  ## ab hier folgt je Stadt ihr Instrument
const BASE_DB := -1.0            ## bei Regler auf 50 %
const PATIENCE := 240.0          ## nach so langer Ruhe schweigt die Musik

var on_course := false           ## auf Strecken sind Bass und Takt sofort da
var calm := false                ## an der Basis bleibt es bei Fläche und einzelnen Tönen
var panic := 0.0                 ## fast keine Energie im Dunkeln: Der Herzschlag kommt nach vorn
var cities: Array[bool] = [false, false, false, false, false]   ## Wer leuchtet, spielt mit
var finale := -1                 ## Meisterprüfung: so viele Abschnitte sind geschafft, -1 = läuft nicht
var _still := 0.0
var _rest := 1.0
var _streams := AudioStreamSynchronized.new()
var _player := AudioStreamPlayer.new()
var _level: Array[float] = []
var _duck := 0.0                 ## Spricht jemand, wird die Musik leiser


func _ready() -> void:
	_streams.stream_count = LAYERS.size()
	for i in LAYERS.size():
		var s: AudioStreamOggVorbis = load("res://assets/music/%s.ogg" % LAYERS[i])
		s.loop = true
		_streams.set_sync_stream(i, s)
		_streams.set_sync_stream_volume(i, -60.0)
		_level.append(0.0)
	_player.stream = _streams
	_player.bus = Sounds.bus(&"Musik")
	_player.volume_db = BASE_DB
	add_child(_player)
	_player.play()


## Die Vorgeschichte hat ihre eigene Musik. Danach beginnt das Hauptthema von vorn, nur mit der Fläche.
func hush(on: bool) -> void:
	_player.stream_paused = on
	if not on:
		_player.play()
		_still = 0.0
		_rest = 1.0
		for i in _level.size():
			_level[i] = 0.0


## Im Menü bleibt nur die ruhige Seite der Musik stehen.
func calm_down(delta: float) -> void:
	for i in [2, 3, 4, 5]:
		_level[i] = move_toward(_level[i], 0.0, delta * 0.45)
		_streams.set_sync_stream_volume(i, linear_to_db(maxf(_level[i], 0.001)))


## kmh = Tempo, flow und dark von 0 bis 1
static func mix(kmh: float, flow: float, dark: float, course := false) -> Array[float]:
	var day := cos(dark * PI * 0.5)
	var night := sin(dark * PI * 0.5)
	var beat := maxf(_ramp(kmh, 450.0, 750.0), 1.0 if course else 0.0)
	var bass := maxf(_ramp(kmh, 250.0, 450.0), 1.0 if course else 0.0)
	return [day * (1.0 - 0.35 * flow), day * _ramp(kmh, 60.0, 200.0), day * bass, day * beat,
		day * _ramp(flow, 0.35, 0.6), day * _ramp(flow, 0.7, 0.95),
		night, night * _ramp(dark, 0.4, 0.9), night * _ramp(kmh, 60.0, 200.0)]


static func _ramp(x: float, a: float, b: float) -> float:
	return clampf((x - a) / (b - a), 0.0, 1.0)


func update(speed: float, flow: float, dark: float, delta: float) -> void:
	var goal := mix(speed * 3.6, flow, dark, on_course)
	goal[7] = maxf(goal[7], panic)
	if calm:
		for i in [1, 2, 3, 4, 5]:
			goal[i] = minf(goal[i], 0.35 if i == 1 else 0.0)
	for i in cities.size():
		var on := 0.0
		if finale >= 0:
			on = 1.0 if i <= finale else 0.0
		elif cities[i] and not calm:
			# Mit jeder Stadt wird es dichter, nicht lauter.
			on = _ramp(speed * 3.6, 60.0, 260.0) * lerpf(1.0, 0.55, dark) / sqrt(maxf(cities.count(true) * 0.5, 1.0))
		goal.append(on)
	_still = _still + delta if speed * 3.6 < 60.0 and not on_course and finale < 0 else 0.0
	_rest = move_toward(_rest, 0.0 if _still > PATIENCE else 1.0, delta * (0.08 if _still > PATIENCE else 0.5))
	for i in goal.size():
		if i != 7:
			goal[i] *= _rest
	var voices := AudioServer.get_bus_index(&"Stimmen")
	var talk := voices >= 0 and AudioServer.get_bus_peak_volume_left_db(voices, 0) > -42.0
	_duck = move_toward(_duck, 1.0 if talk else 0.0, delta * (5.0 if talk else 0.8))
	Sounds.loud(_player, BASE_DB - 9.0 * _duck)
	for i in goal.size():
		# Schichten kommen zügig und gehen langsam, damit nichts flattert.
		_level[i] = move_toward(_level[i], goal[i], delta * (1.2 if goal[i] > _level[i] else 0.45))
		_streams.set_sync_stream_volume(i, linear_to_db(maxf(_level[i], 0.001)))
