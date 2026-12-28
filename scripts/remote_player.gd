class_name RemotePlayer
extends Node3D
## Ein Mitspieler. Es kommen nur etwa 20 Zustände pro Sekunde an. Dazwischen wird aus Tempo und
## Beschleunigung vorausgerechnet, sonst hinge er bei Mach 1 schon 40 Meter hinterher.

const BYTES := 70
const FORGET := 4.0             ## Sekunden ohne Nachricht, bis die Figur verschwindet
const FAR_MODEL := 5000.0
const FAR_LABEL := 15000.0

var title := ""
var color := Color.WHITE
var planet: Planet
var voice_bus := &"Master"
var voice := VoiceOut.new()
var dir := Vector3.UP           ## Richtung vom Planetenmittelpunkt, für die Karten
var fwd := Vector3.FORWARD
var ping := 0.0
var known := false              ## schon mindestens ein Zustand da

var _puppet := Runner.new()
var _label := Label3D.new()
var _trails: Array[Ribbon] = []
var _x := 0.0
var _y := 0.0
var _z := 0.0
var _v := Vector3.ZERO
var _a := Vector3.ZERO
var _t := 0.0                   ## Uhr des Senders
var _clock := INF               ## Unterschied der Uhren, schnellstes Paket zählt
var _heard := 0.0
var _error := Vector3.ZERO      ## Sprung beim letzten Paket, klingt weich ab
var shadow := false             ## ist beim Schattenfangen der Jäger
var leads := false              ## zeigt mir auf der Strecke die Linie, siehe Main
var seals := 0
var _want_fwd := Vector3.FORWARD
var _want_up := Vector3.UP


func _ready() -> void:
	_puppet.planet = planet
	add_child(_puppet)
	_puppet.model.free()
	_puppet.model = RunnerModel.new()
	_puppet.model.accent = color
	_puppet.add_child(_puppet.model)
	for i in 2:
		var r := Ribbon.new(color.lerp(Color.WHITE, 0.25), 0.08, true)
		_trails.append(r)
		add_child(r)
	planet.shifted.connect(_on_shifted)

	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.fixed_size = true
	_label.no_depth_test = true
	_label.shaded = false
	_label.pixel_size = 0.0011
	_label.font_size = 40
	_label.outline_size = 14
	_label.modulate = color.lerp(Color.WHITE, 0.35)
	_label.outline_modulate = Color(0.10, 0.08, 0.16)
	_label.render_priority = 5
	_label.outline_render_priority = 4
	add_child(_label)
	voice.bus = voice_bus
	add_child(voice)
	visible = false


func _on_shifted(offset: Vector3) -> void:
	for t in _trails:
		t.shift(offset)


# --- Übertragung ---------------------------------------------------------------------

static func pack(r: Runner, here: Array[float], moved: Vector3) -> PackedByteArray:
	var b := PackedByteArray()
	b.resize(BYTES)
	b.encode_u32(0, int(Net.clock * 10000.0))
	for i in 3:
		b.encode_double(4 + i * 8, here[i])
		b.encode_float(28 + i * 4, moved[i])
		b.encode_half(40 + i * 2, r.fwd[i])
		b.encode_half(46 + i * 2, r.surface_up[i])
	b.encode_float(52, r.speed)
	b.encode_half(56, r.climb)
	b.encode_half(58, r.turn)
	b.encode_half(60, r.slip)
	b.encode_half(62, r.move_input.y)
	b.encode_half(64, minf(r.air_time, 100.0))
	b[66] = r.gear
	b[69] = roundi(r.skill.energy * 255.0)
	b.encode_u16(67, r.trick << 10 | int(r.fading) << 8 | int(r.rescuable) << 9 | int(r.airborne) | int(r.swimming) << 1 | int(r.on_rail) << 2 | int(r.braking) << 3
		| int(r.dive_held) << 4 | int(r.drift_held) << 5 | r.crash_state << 6)
	return b


func receive(b: PackedByteArray) -> void:
	if b.size() != BYTES:
		return
	var x := b.decode_double(4)
	var y := b.decode_double(12)
	var z := b.decode_double(20)
	var v := Vector3(b.decode_float(28), b.decode_float(32), b.decode_float(36))
	var f := Vector3(b.decode_half(40), b.decode_half(42), b.decode_half(44))
	var u := Vector3(b.decode_half(46), b.decode_half(48), b.decode_half(50))
	var speed := b.decode_float(52)
	var rest := [b.decode_half(56), b.decode_half(58), b.decode_half(60), b.decode_half(62), b.decode_half(64)]
	# Unsinnige Werte einer kaputten oder bösartigen Gegenstelle gar nicht erst anfassen
	var r := sqrt(x * x + y * y + z * z)
	if not (is_finite(r) and v.is_finite() and f.is_finite() and u.is_finite() and is_finite(speed)):
		return
	if absf(r - Planet.RADIUS) > 9000.0 or v.length() > 4000.0 or f.length() < 0.5 or u.length() < 0.5 or b[66] > 3:
		return
	for n: float in rest:
		if not is_finite(n):
			return
	var t := b.decode_u32(0) * 0.0001
	if known and t <= _t and _t - t < 60.0:
		return

	var now := Net.clock
	_clock = minf(_clock + 0.0004, now - t)
	if now - t - _clock > 5.0:
		_clock = now - t
	var before := _ahead(now)
	var gap := t - _t
	var from := Vector3(_x - x, _y - y, _z - z)
	_a = ((v - _v) / gap).limit_length(600.0) if known and gap > 0.02 and gap < 0.3 else Vector3.ZERO
	_x = x
	_y = y
	_z = z
	_v = v
	_t = t
	_heard = now
	if known:
		_error = from + before - _ahead(now) + _error
	if not known or _error.length() > 400.0:
		_error = Vector3.ZERO
		for ribbon in _trails:
			ribbon.reset()
	known = true

	_want_fwd = f.normalized()
	_want_up = u.normalized()
	var p := _puppet
	p.speed = clampf(speed, 0.0, Runner.SPEED_LIMIT)
	var before_climb := p.climb
	p.climb = rest[0]
	p.turn = rest[1]
	p.slip = clampf(rest[2], -1.5, 1.5)
	p.move_input = Vector2(0, rest[3])
	p.air_time = rest[4]
	if b[66] > p.gear:
		p.model.transform_to(b[66])
	p.gear = b[66]
	var bits := b.decode_u16(67)
	if p.airborne and not bits & 1:
		p.touch(before_climb)
	p.airborne = bits & 1
	p.swimming = bits & 2
	p.on_rail = bits & 4
	p.braking = bits & 8
	p.dive_held = bits & 16
	p.drift_held = bits & 32
	p.hard_brake = p.braking and p.drift_held
	var trick := mini(bits >> 10 & 7, Runner.TRICKS.size() - 1)
	if trick != p.trick:
		p.trick = trick
		p.trick_t = 0.0
	p.fading = bits & 256
	p.rescuable = bits & 512
	p.skill.energy = b[69] / 255.0
	p.model.energy = p.skill.energy
	var fall := bits >> 6 & 3
	if fall != p.crash_state:
		p.crash_state = fall
		p.crash_time = 0.0
		p.tumble = v
		if fall == Runner.TUMBLE:
			p.model.fall(p)


func set_ping(seconds: float) -> void:
	seconds = clampf(seconds, 0.0, 2.0)
	ping = seconds if ping <= 0.0 else lerpf(ping, seconds, 0.3)


## Weg seit dem letzten Zustand
func _ahead(now: float) -> Vector3:
	var t := clampf(now - _t - _clock + ping * 0.5, 0.0, 0.6) if known else 0.0
	var k := minf(t, 0.2)
	return _v * t + _a * (k * k * 0.5 + k * (t - k))


# --- Anzeige -----------------------------------------------------------------------

func distance_to(p: Vector3) -> float:
	return _puppet.position.distance_to(p) if known else INF


func gear() -> int:
	return _puppet.gear


func speed() -> float:
	return _puppet.speed


func energy() -> float:
	return _puppet.skill.energy


func fading() -> bool:
	return _puppet.fading


func rescuable() -> bool:
	return _puppet.rescuable


## Hut und Gesicht
func dress(look: Dictionary) -> void:
	_puppet.model.face = look.face
	_puppet.model.hat = look.hat
	_puppet.model.craft.skin = look.skin
	seals = look.get("seals", 0)


func place() -> Vector3:
	return _puppet.position


func update(delta: float, eye: Vector3, me: Runner) -> void:
	var now := Net.clock
	visible = known and now - _heard < FORGET
	if not visible:
		return
	_error *= exp(-7.0 * delta)
	var p := Vector3(_x - planet.ox, _y - planet.oy, _z - planet.oz) + _ahead(now) + _error
	var r := _puppet
	r.up = planet.up_at(p)
	dir = r.up
	var away := p.distance_to(me.position)
	var close := away < FAR_MODEL
	r.visible = close
	if close and not r.on_track() and not r.swimming:
		var ground := planet.floor_alt(p)
		if planet.altitude(p) < ground:
			p = planet.at_altitude(p, ground)
	r.position = p
	var k := 1.0 - exp(-14.0 * delta)
	r.fwd = r.fwd.lerp(_want_fwd, k)
	r.fwd = (r.fwd - r.up * r.fwd.dot(r.up)).normalized()
	if not r.fwd.is_normalized():
		r.fwd = r.up.cross(Vector3(0.3, 0.8, 0.5)).normalized()
	fwd = r.fwd
	r.surface_up = r.surface_up.lerp(_want_up, k).normalized()
	r.crash_time += delta
	r.trick_t = minf(1.0, r.trick_t + delta / Runner.TRICK_TIME)
	if close:
		if r.down():
			r.tumble = _v
			r.alt = planet.altitude(p)
			r.floor_height = planet.floor_alt(p)
		r.spring(delta)
		r.model.animate(r, delta)
	for i in 2:
		_trails[i].strength = clampf((r.speed - 45.0) / 40.0, 0.0, 1.0) * 0.55 if close else 0.0
		_trails[i].width = lerpf(0.07, 0.16, clampf(r.speed / 900.0, 0.0, 1.0)) * clampf(away / 60.0, 1.0, 12.0)
		_trails[i].life = 5.0 if leads else 0.35
		if leads:
			# Die Spur bleibt liegen und zeigt den Weg über die Strecke.
			_trails[i].strength = 0.9
			_trails[i].width = 0.28
		if close:
			_trails[i].trail(r.model.trail_point(i), delta, eye)

	# Name über dem Kopf, in der Ferne mit Entfernung. Hinter dem Horizont verschwindet er.
	_label.visible = away < FAR_LABEL
	_label.position = p + r.up * (2.6 + away * 0.012)
	_label.text = title + ("  •))" if voice.talking > 0.0 else "")
	if shadow:
		_label.text = "SHADOW\n" + _label.text
	if r.fading:
		_label.text = "FADING\n" + _label.text
	if away > 150.0:
		_label.text += "\n" + distance_text(away)
	voice.position = p
	voice.set_loudness(loudness(away))


static func loudness(away: float) -> float:
	if away <= Net.VOICE_FULL:
		return 1.0
	var x := clampf((away - Net.VOICE_FULL) / (Net.VOICE_END - Net.VOICE_FULL), 0.0, 1.0)
	return pow(1.0 - x, 2.0)


static func distance_text(m: float) -> String:
	return "%d m" % (roundi(m / 10.0) * 10) if m < 1000.0 else ("%.1f km" % (m / 1000.0))
