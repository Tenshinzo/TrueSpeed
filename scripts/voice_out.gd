class_name VoiceOut
extends AudioStreamPlayer3D
## Spielt die Stimme eines Mitspielers ab. Ein kurzer Vorrat gleicht ungleichmäßig
## ankommende Pakete aus.

const START := 0.10             ## Sekunden Vorrat, bevor es losgeht
const MOST := 0.36              ## mehr Verzögerung sammelt sich nicht an

var talking := 0.0              ## > 0, solange gerade gesprochen wird
var received := 0

var _queue: Array[PackedByteArray] = []
var _playback: AudioStreamGeneratorPlayback
var _running := false
var _quiet := 0.0


func _init() -> void:
	var s := AudioStreamGenerator.new()
	s.mix_rate = VoiceCodec.RATE
	s.buffer_length = 0.2
	stream = s
	attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
	panning_strength = 0.7


func push(data: PackedByteArray) -> void:
	if data.size() != VoiceCodec.BYTES:
		return
	received += 1
	_queue.append(data)
	while _queue.size() * VoiceCodec.FRAME > MOST * VoiceCodec.RATE:
		_queue.remove_at(0)


func set_loudness(value: float) -> void:
	volume_db = linear_to_db(maxf(value, 0.0001))


func _process(delta: float) -> void:
	talking = maxf(0.0, talking - delta)
	if not _running:
		if _queue.is_empty():
			return
		_quiet += delta
		# Sehr kurze Äußerungen nicht liegen lassen
		if _queue.size() * VoiceCodec.FRAME < START * VoiceCodec.RATE and _quiet < START * 1.5:
			return
		_running = true
		_quiet = 0.0
		play()
		_playback = get_stream_playback()
	while not _queue.is_empty() and _playback.can_push_buffer(VoiceCodec.FRAME):
		var mono := VoiceCodec.decode(_queue.pop_front())
		var out := PackedVector2Array()
		out.resize(mono.size())
		for i in mono.size():
			out[i] = Vector2(mono[i], mono[i])
		_playback.push_buffer(out)
		talking = 0.25
		_quiet = 0.0
	if _queue.is_empty():
		_quiet += delta
		if _quiet > 0.5:
			_running = false
			_quiet = 0.0
			stop()
