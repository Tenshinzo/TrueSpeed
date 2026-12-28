class_name Controls
## Tastenbelegung. Tasten zählen nach Position, passen also auch auf QWERTZ.


static func setup() -> void:
	_add("forward", [KEY_W, KEY_UP], [], JOY_AXIS_LEFT_Y, -1.0)
	_add("back", [KEY_S, KEY_DOWN], [], JOY_AXIS_LEFT_Y, 1.0)
	_add("left", [KEY_A, KEY_LEFT], [], JOY_AXIS_LEFT_X, -1.0)
	_add("right", [KEY_D, KEY_RIGHT], [], JOY_AXIS_LEFT_X, 1.0)
	_add("shift_up", [KEY_E], [JOY_BUTTON_RIGHT_SHOULDER], -1, 0.0, [MOUSE_BUTTON_WHEEL_UP])
	_add("shift_down", [KEY_Q], [JOY_BUTTON_LEFT_SHOULDER], -1, 0.0, [MOUSE_BUTTON_WHEEL_DOWN])
	_add("jump", [KEY_SPACE], [JOY_BUTTON_A])
	_add("drift", [KEY_SHIFT], [], JOY_AXIS_TRIGGER_LEFT, 1.0, [MOUSE_BUTTON_LEFT])
	_add("dive", [KEY_CTRL, KEY_C], [JOY_BUTTON_B], -1, 0.0, [MOUSE_BUTTON_RIGHT])
	_add("slam", [KEY_X], [JOY_BUTTON_RIGHT_STICK])
	_add("auto_run", [KEY_F], [JOY_BUTTON_Y])
	_add("map", [KEY_M], [JOY_BUTTON_BACK])
	_add("chat", [KEY_ENTER, KEY_KP_ENTER, KEY_T], [])
	_add("talk", [KEY_V], [JOY_BUTTON_LEFT_STICK])
	_add("interact", [KEY_G], [JOY_BUTTON_X])
	_add("inventory", [KEY_I], [JOY_BUTTON_DPAD_UP])
	for k in 4:
		_add("tool_%d" % (k + 1), [KEY_1 + k], [])
	_add("help", [KEY_H], [JOY_BUTTON_DPAD_RIGHT])
	_add("restart", [KEY_R], [])
	_add("pause", [KEY_ESCAPE], [JOY_BUTTON_START])
	_add("look_left", [], [], JOY_AXIS_RIGHT_X, -1.0)
	_add("look_right", [], [], JOY_AXIS_RIGHT_X, 1.0)
	_add("look_up", [], [], JOY_AXIS_RIGHT_Y, -1.0)
	_add("look_down", [], [], JOY_AXIS_RIGHT_Y, 1.0)
	# Gamepad: rechter Trigger gibt ebenfalls Gas.
	var gas := InputEventJoypadMotion.new()
	gas.axis = JOY_AXIS_TRIGGER_RIGHT
	gas.axis_value = 1.0
	InputMap.action_add_event("forward", gas)


static func _add(action: String, keys: Array, buttons: Array, axis := -1, dir := 0.0, mouse := []) -> void:
	if InputMap.has_action(action):
		InputMap.erase_action(action)
	InputMap.add_action(action, 0.2)
	for k: Key in keys:
		var e := InputEventKey.new()
		e.physical_keycode = k
		InputMap.action_add_event(action, e)
	for b: JoyButton in buttons:
		var e := InputEventJoypadButton.new()
		e.button_index = b
		InputMap.action_add_event(action, e)
	for b: MouseButton in mouse:
		var e := InputEventMouseButton.new()
		e.button_index = b
		InputMap.action_add_event(action, e)
	if axis >= 0:
		var e := InputEventJoypadMotion.new()
		e.axis = axis as JoyAxis
		e.axis_value = dir
		InputMap.action_add_event(action, e)
