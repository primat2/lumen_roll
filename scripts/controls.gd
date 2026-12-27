extends RefCounted
## Registers Lumen Roll's input actions at runtime.
## Keeping the bindings here makes the project work even when run for the first
## time from a clean checkout without opening the editor's Input Map tab.


static func setup_input_map() -> void:
	_bind_keys("move_left", [KEY_A, KEY_LEFT])
	_bind_keys("move_right", [KEY_D, KEY_RIGHT])
	_bind_keys("move_forward", [KEY_W, KEY_UP])
	_bind_keys("move_back", [KEY_S, KEY_DOWN])
	_bind_keys("jump", [KEY_SPACE])
	_bind_keys("dash", [KEY_SHIFT])
	_bind_keys("interact", [KEY_E])
	_bind_keys("pulse", [KEY_F])
	_bind_keys("pause", [KEY_ESCAPE])
	_bind_keys("journal", [KEY_TAB])
	_bind_keys("camera_left", [KEY_Q])
	_bind_keys("camera_right", [KEY_R])
	_bind_keys("confirm", [KEY_ENTER, KEY_KP_ENTER])

	# Gamepad is optional, but rolling with a controller feels great.
	_bind_axis("move_left", JOY_AXIS_LEFT_X, -1.0)
	_bind_axis("move_right", JOY_AXIS_LEFT_X, 1.0)
	_bind_axis("move_forward", JOY_AXIS_LEFT_Y, -1.0)
	_bind_axis("move_back", JOY_AXIS_LEFT_Y, 1.0)
	_bind_axis("camera_left", JOY_AXIS_RIGHT_X, -1.0)
	_bind_axis("camera_right", JOY_AXIS_RIGHT_X, 1.0)
	_bind_button("jump", JOY_BUTTON_A)
	_bind_button("dash", JOY_BUTTON_X)
	_bind_button("interact", JOY_BUTTON_Y)
	_bind_button("pulse", JOY_BUTTON_B)
	_bind_button("pause", JOY_BUTTON_START)
	_bind_button("journal", JOY_BUTTON_BACK)


static func _ensure_action(action: String) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action, 0.3)


static func _bind_keys(action: String, keycodes: Array) -> void:
	_ensure_action(action)
	for keycode in keycodes:
		var event := InputEventKey.new()
		event.physical_keycode = keycode
		if not InputMap.action_has_event(action, event):
			InputMap.action_add_event(action, event)


static func _bind_axis(action: String, axis: int, value: float) -> void:
	_ensure_action(action)
	var event := InputEventJoypadMotion.new()
	event.axis = axis
	event.axis_value = value
	if not InputMap.action_has_event(action, event):
		InputMap.action_add_event(action, event)


static func _bind_button(action: String, button_index: int) -> void:
	_ensure_action(action)
	var event := InputEventJoypadButton.new()
	event.button_index = button_index
	if not InputMap.action_has_event(action, event):
		InputMap.action_add_event(action, event)
