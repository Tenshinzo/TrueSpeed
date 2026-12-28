extends SceneTree
## Misst alle berechneten Klänge und die Musik: Kein Antrieb darf aus der Reihe tanzen,
## kein kurzer Klang darf übersteuern oder alles andere übertönen.
## godot --headless --path . -s tests/sound.gd

const LOOP_SPREAD := 2.0         ## Dezibel zwischen dem leisesten und dem lautesten Antrieb
const SHOT_MOST := -4.0          ## lauteste 50 ms eines kurzen Klangs, nach Lautstärkeregler
const SHOT_LEAST := -46.0

var _bad := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var s := Sounds.new()
	root.add_child(s)
	var loops: Array[float] = []
	for i in s._engines.size():
		loops.append(_loud(s._engines[i], true) + (Sounds.LOOP_DB[i] if i < Sounds.LOOP_DB.size() else 0.0))
	print("Antriebe: ", loops.map(func(v: float) -> String: return "%.1f" % v))
	_check(loops.max() - loops.min() <= LOOP_SPREAD, "Antriebe verschieden laut")
	for p in s.get_property_list():
		_look(p.name, s.get(p.name))
	print("SOUND %s" % ("FEHLER" if _bad else "OK"))
	quit(1 if _bad else 0)


func _look(title: String, what: Variant) -> void:
	if what is Sounds.Shot and what.stream is AudioStreamWAV:
		var v: float = _loud(what.stream, false) + what.volume_db
		print("%-22s %6.1f dB" % [title, v])
		_check(v < SHOT_MOST, title + " zu laut")
		_check(v > SHOT_LEAST, title + " unhörbar")
	elif what is Array and title.begins_with("_"):
		for i in what.size():
			_look("%s %d" % [title, i], what[i])
	elif what is Dictionary and title.begins_with("_"):
		for k: Variant in what:
			_look("%s %s" % [title, k], what[k])


## Mittlere Lautheit einer Schleife oder die lautesten 50 ms, in Dezibel
func _loud(w: AudioStreamWAV, whole: bool) -> float:
	var n := w.data.size() / 2
	var step := n if whole else mini(int(w.mix_rate * 0.05), n)
	var most := 0.0
	var at := 0
	while at + step <= n:
		var sum := 0.0
		for i in range(at, at + step, 2):
			var x := w.data.decode_s16(i * 2) / 32768.0
			sum += x * x
		most = maxf(most, sqrt(sum / (step * 0.5)))
		at += step
	return linear_to_db(maxf(most, 0.00001))


func _check(ok: bool, text: String) -> void:
	if not ok:
		_bad += 1
		print("FEHL: ", text)
