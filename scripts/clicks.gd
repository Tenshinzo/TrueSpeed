class_name Clicks
extends Node
## Leise Töne für alle Menüs, in der Tonart der Musik. Hängt sich von selbst an jeden Knopf,
## jeden Schieber und jede Auswahl, auch an später gebaute.

const TOUCH := 74                ## d, Grundton der Tagesmusik
const PRESS := 81

var _player := AudioStreamPlayer.new()
var _over: AudioStreamWAV
var _press: AudioStreamWAV
var _quiet_until := 0


func _ready() -> void:
	_over = _tone(TOUCH, 0.09, 0.05)
	_press = _tone(PRESS, 0.22, 0.12)
	_player.bus = Sounds.bus(&"Effekte")
	_player.max_polyphony = 3
	add_child(_player)
	get_tree().node_added.connect(_adopt)
	for n in get_tree().root.find_children("*", "Control", true, false):
		_adopt(n)


static func _tone(note: int, length: float, loud: float) -> AudioStreamWAV:
	var raw := PackedFloat32Array()
	var n := int(length * Sounds.RATE)
	var f := 440.0 * pow(2.0, (note - 69) / 12.0)
	raw.resize(n)
	for i in n:
		var t := float(i) / Sounds.RATE
		var fall := exp(-t * 6.0 / length) * minf(t / 0.003, 1.0)
		raw[i] = (sin(TAU * f * t) + 0.3 * sin(TAU * f * 2.0 * t) * exp(-t * 40.0)) * fall * loud
	return Sounds._wav(raw)


func _adopt(n: Node) -> void:
	if n is BaseButton:
		n.pressed.connect(_play.bind(_press, 1.0))
		n.mouse_entered.connect(_hover.bind(n))
		n.focus_entered.connect(_hover.bind(n))
	elif n is TabBar:
		n.tab_clicked.connect(func(_i: int) -> void: _play(_press, 0.84))
	elif n is Slider:
		n.drag_ended.connect(func(_c: bool) -> void: _play(_press, 1.122))


func _hover(b: BaseButton) -> void:
	if not b.disabled and b.is_visible_in_tree():
		_play(_over, 1.0)


func _play(stream: AudioStream, pitch: float) -> void:
	# Öffnet sich ein Menü, bekommt sein erster Knopf den Fokus. Das soll nicht doppelt klingen.
	var now := Time.get_ticks_msec()
	if now < _quiet_until:
		return
	_quiet_until = now + 45
	_player.stream = stream
	_player.pitch_scale = pitch
	_player.play()


## Menü oder Karte geht auf oder zu
func swing(open: bool) -> void:
	_quiet_until = 0
	_play(_press, 0.75 if open else 0.5)
	_quiet_until = Time.get_ticks_msec() + 120
