class_name Chat
extends Control
## Textchat links am Rand: neue Zeilen erscheinen und verblassen, beim Schreiben bleiben alle stehen.

signal sent(text: String)

const LINES := 9
const STAY := 9.0

var typing := false
var alone := Callable()         ## true, wenn niemand mitliest

var _box := VBoxContainer.new()
var _edit := LineEdit.new()
var _opened := 0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_box.offset_left = 32
	_box.offset_right = 760
	_box.offset_top = -720
	_box.offset_bottom = -390
	_box.alignment = BoxContainer.ALIGNMENT_END
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_box)
	_edit.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_edit.offset_left = 32
	_edit.offset_right = 660
	_edit.offset_top = -382
	_edit.offset_bottom = -340
	_edit.max_length = Net.TEXT_LENGTH
	_edit.placeholder_text = "Message to everyone, Enter sends it"
	_edit.add_theme_font_size_override("font_size", 21)
	_edit.visible = false
	_edit.text_submitted.connect(func(text: String) -> void:
		# Wer Enter lange hält, soll das leere Feld nicht gleich wieder schließen.
		if not text.strip_edges() and Time.get_ticks_msec() - _opened < 700:
			_edit.edit.call_deferred()
			return
		if text.strip_edges():
			sent.emit(text)
		close())
	add_child(_edit)


func _process(delta: float) -> void:
	for l: Label in _box.get_children():
		var age: float = l.get_meta("age") + delta
		l.set_meta("age", age)
		l.modulate.a = 1.0 if typing else clampf(STAY - age, 0.0, 1.0)


func open() -> void:
	typing = true
	_opened = Time.get_ticks_msec()
	_edit.text = ""
	_edit.visible = true
	if alone.is_valid() and alone.call():
		note("Nobody is reading along right now. You can open a world in the menu under Players.")
	_edit.edit.call_deferred()


func close() -> void:
	typing = false
	_edit.release_focus()
	_edit.visible = false


func add(who: String, text: String, color: Color) -> void:
	_line("%s: %s" % [who, text], color.lerp(Color.WHITE, 0.45))


func note(text: String) -> void:
	_line(text, Hud.CYAN)


func _line(text: String, color: Color) -> void:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.set_meta("age", 0.0)
	_style(l, color)
	_box.add_child(l)
	if _box.get_child_count() > LINES:
		_box.get_child(0).free()


func _style(l: Label, color: Color) -> void:
	l.add_theme_font_size_override("font_size", 21)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Hud.INK)
	l.add_theme_constant_override("outline_size", 8)
