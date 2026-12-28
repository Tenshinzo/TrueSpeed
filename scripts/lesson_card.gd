class_name LessonCard
extends Control
## Erklärfenster der Einführung: links ein kurzer Film aus dem Spiel, rechts Text und Tasten.
## Solange es offen ist, steht die Welt still.

signal closed
signal skipped

const FOLDER := "res://assets/clips/"
const FRAME := Vector2(480, 270)
const COLUMNS := 6
const COUNT := 30                ## Bilder je Film
const RATE := 12.0
const EARLY := 0.35              ## so lange zählt kein Tastendruck, sonst klickt man den Text im Fahren weg

var menu: Control                ## liegt darüber und geht vor

var _pages: Array = []
var _page := 0
var _age := 0.0
var _film := AtlasTexture.new()
var _view := TextureRect.new()
var _panel := PanelContainer.new()
var _title := Label.new()
var _text := Label.new()
var _keys := HFlowContainer.new()
var _dots := Label.new()
var _next := Button.new()
var _skip := Button.new()


func _ready() -> void:
	visible = false
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	var back := ColorRect.new()
	back.color = Color(0.03, 0.02, 0.09, 0.62)
	back.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	back.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(back)
	var middle := CenterContainer.new()
	middle.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(middle)
	var box := StyleBoxFlat.new()
	box.bg_color = Color(Hud.INK, 0.97)
	box.set_corner_radius_all(18)
	box.border_color = Hud.ACCENT
	box.border_width_top = 7
	box.set_content_margin_all(30)
	_panel.add_theme_stylebox_override("panel", box)
	middle.add_child(_panel)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 22)
	_panel.add_child(rows)
	var parts := HBoxContainer.new()
	parts.add_theme_constant_override("separation", 32)
	rows.add_child(parts)
	_view.texture = _film
	_view.custom_minimum_size = FRAME * 1.5
	_view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_view.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_view.clip_contents = true
	parts.add_child(_view)
	var words := VBoxContainer.new()
	words.custom_minimum_size = Vector2(560, 0)
	words.add_theme_constant_override("separation", 16)
	parts.add_child(words)
	_title.add_theme_font_size_override("font_size", 42)
	_title.add_theme_color_override("font_color", Hud.ACCENT)
	words.add_child(_title)
	_text.add_theme_font_size_override("font_size", 27)
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.size_flags_vertical = SIZE_EXPAND_FILL
	words.add_child(_text)
	_keys.add_theme_constant_override("h_separation", 22)
	_keys.add_theme_constant_override("v_separation", 10)
	words.add_child(_keys)
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 18)
	rows.add_child(foot)
	_skip.text = "Skip tutorial"
	_skip.flat = true
	_skip.focus_mode = FOCUS_NONE
	_skip.add_theme_font_size_override("font_size", 21)
	_skip.pressed.connect(func() -> void:
		visible = false
		skipped.emit())
	foot.add_child(_skip)
	_dots.size_flags_horizontal = SIZE_EXPAND_FILL
	_dots.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_dots.add_theme_font_size_override("font_size", 24)
	foot.add_child(_dots)
	_next.custom_minimum_size = Vector2(300, 54)
	_next.focus_mode = FOCUS_NONE
	_next.add_theme_font_size_override("font_size", 25)
	for state: String in ["normal", "hover", "pressed"]:
		var face := StyleBoxFlat.new()
		face.bg_color = Hud.ACCENT.darkened({normal = 0.1, hover = 0.0, pressed = 0.25}[state])
		face.set_corner_radius_all(10)
		_next.add_theme_stylebox_override(state, face)
	_next.pressed.connect(_go_on)
	foot.add_child(_next)


## pages: je Seite {title, text, clip, keys = [[Taste, Wirkung], ...]}
func show_pages(pages: Array, may_skip := true) -> void:
	_pages = pages
	_skip.visible = may_skip
	visible = true
	_open(0)


func close() -> void:
	visible = false


func _open(i: int) -> void:
	_page = i
	_age = 0.0
	var p: Dictionary = _pages[i]
	_title.text = p.title
	_text.text = p.text
	var path := FOLDER + str(p.get("clip", "")) + ".webp"
	_film.atlas = load(path) if ResourceLoader.exists(path) else null
	_view.visible = _film.atlas != null
	_turn()
	for c in _keys.get_children():
		_keys.remove_child(c)
		c.queue_free()
	for k: Array in p.get("keys", []):
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		var cap := Label.new()
		cap.text = k[0]
		cap.add_theme_font_size_override("font_size", 24)
		cap.add_theme_color_override("font_color", Hud.INK)
		var face := StyleBoxFlat.new()
		face.bg_color = Hud.PAPER
		face.set_corner_radius_all(8)
		face.border_color = Color(0.62, 0.60, 0.68)
		face.border_width_bottom = 5
		face.content_margin_left = 14
		face.content_margin_right = 14
		face.content_margin_top = 4
		face.content_margin_bottom = 6
		cap.add_theme_stylebox_override("normal", face)
		row.add_child(cap)
		var what := Label.new()
		what.text = k[1]
		what.add_theme_font_size_override("font_size", 23)
		row.add_child(what)
		_keys.add_child(row)
	_dots.text = "" if _pages.size() < 2 else " ".join(range(_pages.size()).map(func(k: int) -> String: return "●" if k == i else "○"))
	_next.text = "Space   " + (str(p.get("button", "Got it")) if i == _pages.size() - 1 else "Next")


func _go_on() -> void:
	if _page + 1 < _pages.size():
		_open(_page + 1)
	else:
		visible = false
		closed.emit()


func _turn() -> void:
	var k := int(_age * RATE) % COUNT
	_film.region = Rect2(Vector2(k % COLUMNS, k / COLUMNS) * FRAME, FRAME)


func _process(delta: float) -> void:
	if visible:
		modulate.a = 0.0 if menu.visible else 1.0
		_age += delta
		_turn()


func _input(event: InputEvent) -> void:
	# Das Menü bleibt auch hier erreichbar.
	if not visible or menu.visible or event is InputEventMouse or event.is_action("ui_cancel") or event.is_action("pause"):
		return
	if (event.is_action_pressed("jump") or event.is_action_pressed("ui_accept")) and _age > EARLY and not event.is_echo():
		_go_on()
	get_viewport().set_input_as_handled()
