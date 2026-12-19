extends TestCase
## Controller support: pad events are in the InputMap and survive key rebinding.


func _has_pad(action: StringName, button: int) -> bool:
	for e in InputMap.action_get_events(action):
		if e is InputEventJoypadButton and (e as InputEventJoypadButton).button_index == button:
			return true
	return false


func _has_axis(action: StringName, axis: int) -> bool:
	for e in InputMap.action_get_events(action):
		if e is InputEventJoypadMotion and (e as InputEventJoypadMotion).axis == axis:
			return true
	return false


func test_buttons_and_stick_are_bound() -> void:
	Gamepad.add_bindings()
	assert_true(_has_pad(&"interact", JOY_BUTTON_A))
	assert_true(_has_pad(&"toggle_build_mode", JOY_BUTTON_X))
	assert_true(_has_pad(&"inventory", JOY_BUTTON_Y))
	assert_true(_has_pad(&"ui_cancel", JOY_BUTTON_B))
	assert_true(_has_axis(&"move_left", JOY_AXIS_LEFT_X))
	assert_true(_has_axis(&"cam_up", JOY_AXIS_LEFT_Y))


func test_binding_twice_adds_nothing() -> void:
	Gamepad.add_bindings()
	var n := InputMap.action_get_events(&"interact").size()
	Gamepad.add_bindings()
	assert_eq(InputMap.action_get_events(&"interact").size(), n)


func test_rebinding_a_key_keeps_the_pad() -> void:
	Gamepad.add_bindings()
	Settings.rebind(&"interact", KEY_F)
	assert_true(_has_pad(&"interact", JOY_BUTTON_A))
	Settings.reset_keys()
	assert_true(_has_pad(&"interact", JOY_BUTTON_A))
