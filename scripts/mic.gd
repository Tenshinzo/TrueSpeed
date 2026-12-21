class_name Mic
extends Node
## Mikrofon: aufnehmen, Rauschen ausblenden und in Pakete schneiden.
## Aus ist die Grundeinstellung. Aufgenommen wird erst, wenn der Spieler es einschaltet.

signal packet(data: PackedByteArray)

const HOLD := 0.35              ## Sekunden, die nach dem letzten lauten Moment weiterlaufen

var enabled := false
var by_key := true              ## Sprechtaste, sonst Sprachaktivierung
var pressed := false            ## Sprechtaste gedrückt
var testing := false            ## Mikrofontest: immer offen
var threshold := 0.02
var gain := 1.0
var level := 0.0                ## Pegel für die Anzeige im Menü, 0 bis 1
var sending := false

var _codec := VoiceCodec.new()
var _raw := PackedFloat32Array()
var _at := 0.0
var _low := 0.0
var _smooth := 0.0
var _open := 0.0
var _ahead: Array[PackedFloat32Array] = []


func set_enabled(on: bool) -> void:
	enabled = on
	_refresh()


func set_testing(on: bool) -> void:
	testing = on
	_refresh()


func _refresh() -> void:
	AudioServer.set_input_device_active(enabled or testing)
	_raw.clear()
	_ahead.clear()
	_at = 0.0
	level = 0.0
	sending = false


func _process(delta: float) -> void:
	if not enabled and not testing:
		return
	level = maxf(0.0, level - delta * 1.5)
	var n := AudioServer.get_input_frames_available()
	if n > 0:
		feed(AudioServer.get_input_frames(n), AudioServer.get_input_mix_rate())


## Bringt Stereo mit beliebiger Rate auf Mono mit 16 kHz.
func feed(frames: PackedVector2Array, rate: float) -> void:
	var step := rate / VoiceCodec.RATE
	# Zwei einfache Tiefpässe gegen Spiegelfrequenzen
	var k := clampf(1.0 - exp(-TAU * 6500.0 / rate), 0.0, 1.0)
	for f in frames:
		_low += ((f.x + f.y) * 0.5 - _low) * k
		_smooth += (_low - _smooth) * k
		_at += 1.0
		if _at >= step:
			_at -= step
			_raw.append(clampf(_smooth * gain, -1.0, 1.0))
	while _raw.size() >= VoiceCodec.FRAME:
		_cut(_raw.slice(0, VoiceCodec.FRAME))
		_raw = _raw.slice(VoiceCodec.FRAME)


func _cut(part: PackedFloat32Array) -> void:
	var sum := 0.0
	for v in part:
		sum += v * v
	var loud := sqrt(sum / part.size())
	level = maxf(level, clampf(loud * 4.0, 0.0, 1.0))
	if by_key and not testing:
		_open = HOLD if pressed else _open - 0.04
	else:
		_open = HOLD if loud > threshold else _open - 0.04
	sending = _open > 0.0
	if not sending:
		# Ein Stück Vorlauf merken, damit der Wortanfang nicht fehlt.
		_ahead.append(part)
		if _ahead.size() > 2:
			_ahead.remove_at(0)
		return
	for p in _ahead:
		packet.emit(_codec.encode(p))
	_ahead.clear()
	packet.emit(_codec.encode(part))
