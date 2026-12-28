class_name Tag
extends Node
## Schattenfangen: Einer ist der Schatten und jagt die anderen. Wer berührt wird, ist der nächste.
## Es gewinnt, wer am kürzesten Schatten war. Der Host führt den Stand in den Weltdaten:
## tag/it = Spieler, tag/ends = Weltzeit, tag/t/<Spieler> = Sekunden als Schatten, tag/won = Name

signal told(text: String, good: bool)
signal caught                    ## der Schatten hat gewechselt
signal over(winner: String)

const LENGTH := 180.0
const REACH := 13.0
const GRACE := 4.0               ## so lange ist nach einem Wechsel niemand zu fangen

var net: Net
var world: World
var runner: Runner
var it := 0                      ## 0 = kein Spiel
var _since := 0.0                ## Weltzeit des letzten Wechsels, nur beim Host
var _wait := 0.0
var _asked := 0.0


func on() -> bool:
	return it != 0 and net.active()


func me() -> bool:
	return on() and it == multiplayer.get_unique_id()


func left() -> float:
	return maxf(0.0, float(world.data.get("tag/ends", 0.0)) - world.clock)


func title(id: int) -> String:
	return net.my_name if id == multiplayer.get_unique_id() else str(net.players[id].name) if net.players.has(id) else "Someone"


## Nur der Host kann ein Spiel beginnen.
func begin() -> void:
	if net.state != Net.HOST or net.players.is_empty():
		return
	_clear()
	_since = world.clock
	var all: Array = net.players.keys() + [1]
	world.put("tag/ends", world.clock + LENGTH)
	world.put("tag/it", int(all.pick_random()))


func stop() -> void:
	if net.state == Net.HOST:
		world.put("tag/it", 0)
		_clear()


func _clear() -> void:
	for key: String in world.data.keys():
		if key.begins_with("tag/"):
			world.put(key, "")


## Gefangen: who gibt den Schatten an whom weiter. Prüfung beim Host.
func pass_on(who: int, whom: int) -> void:
	if net.state != Net.HOST or it == 0 or who != it or whom == who or whom != 1 and not net.players.has(whom) or world.clock - _since < GRACE:
		return
	var a := _where(who)
	var b := _where(whom)
	if not a.is_finite() or not b.is_finite() or a.distance_to(b) > REACH * 4.0:
		return
	_count()
	world.put("tag/it", whom)


func _where(id: int) -> Vector3:
	if id == multiplayer.get_unique_id():
		return runner.position
	return net.remotes[id].place() if net.remotes.has(id) and net.remotes[id].known else Vector3.INF


func _count() -> void:
	var key := "tag/t/%d" % it
	world.put(key, float(world.data.get(key, 0.0)) + world.clock - _since)
	_since = world.clock


## Änderung im Weltstand, bei allen
func change(key: String, value: Variant) -> void:
	if key == "tag/it":
		it = value if value is int else 0
		_wait = GRACE
		if it:
			told.emit("YOU ARE THE SHADOW. Catch someone" if me() else "%s is the Shadow. Run" % title(it), not me())
			caught.emit()
	elif key == "tag/won" and str(value) != "":
		over.emit(Net.clean(str(value), Net.NAME_LENGTH))


func update(delta: float) -> void:
	if it and not net.active():
		it = 0
	for id: int in net.remotes:
		net.remotes[id].shadow = id == it
	if not on():
		return
	if net.state == Net.HOST:
		if it != 1 and not net.players.has(it):
			# Der Schatten hat die Welt verlassen.
			world.put("tag/it", 1)
		elif world.clock > float(world.data.get("tag/ends", 0.0)):
			_finish()
			return
	_wait -= delta
	_asked -= delta
	if me():
		# Der Jäger ist eine Spur schneller, sonst holt er niemanden ein.
		runner.skill.draft = 1.0
		if _wait <= 0.0 and _asked <= 0.0 and not runner.on_trial and not runner.down():
			for id: int in net.remotes:
				if net.remotes[id].distance_to(runner.position) < REACH:
					_asked = 0.5
					world.act(&"tag", [id], net.my_name)
					return


func _finish() -> void:
	_count()
	var least := INF
	var winner := 1
	for id: int in net.players.keys() + [1]:
		var t := float(world.data.get("tag/t/%d" % id, 0.0))
		if t < least:
			least = t
			winner = id
	var name_of := title(winner)
	world.put("tag/it", 0)
	_clear()
	world.put("tag/won", name_of)
	world.put("tag/won", "")
