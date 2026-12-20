extends TestCase
## Touch controls: hint wording on touch, the joystick feeding the move
## actions, and the build buttons only showing when they can act.

var touch: Node
var _was_enabled := false


func before_each() -> void:
	touch = Engine.get_main_loop().root.get_node("Touch")
	_was_enabled = touch.enabled


func after_each() -> void:
	touch.enabled = _was_enabled
	for a: StringName in [&"move_left", &"move_right", &"move_up", &"move_down", &"run"]:
		Input.action_release(a)


func test_key_tags_are_dropped_only_on_touch() -> void:
	touch.enabled = false
	assert_eq(touch.strip_key_tag("[E] Clear: Stump"), "[E] Clear: Stump")
	touch.enabled = true
	assert_eq(touch.strip_key_tag("[E] Clear: Stump"), "Clear: Stump")
	assert_eq(touch.strip_key_tag("A bite! Press [E]!"), "A bite! Press!")
	assert_eq(touch.strip_key_tag("Ready! [J]"), "Ready!")
	assert_eq(touch.strip_key_tag("[Shift] run"), "run")
	assert_eq(touch.strip_key_tag("Ivy [the traveller] writes"), "Ivy [the traveller] writes", "words in brackets stay")


func test_touch_labels_name_buttons_not_keys() -> void:
	touch.enabled = true
	TranslationServer.set_locale("en")
	assert_eq(touch.key_label(&"interact"), "the big sparkle button")
	assert_eq(touch.key_label(&"toggle_build_mode"), "the shovel button")
	touch.enabled = false
	assert_eq(touch.key_label(&"interact"), OS.get_keycode_string(Settings.key_for(&"interact")))


func test_joystick_tilt_maps_to_move_strengths() -> void:
	var right := TouchControls.joy_strengths(Vector2(1, 0))
	assert_eq(right[&"move_right"], 1.0)
	assert_eq(right[&"move_left"], 0.0)
	var up := TouchControls.joy_strengths(Vector2(0, -0.5))
	assert_almost_eq(up[&"move_up"], 0.5)
	assert_eq(up[&"move_right"], 0.0)
	var wobble := TouchControls.joy_strengths(Vector2(0.1, 0.05))
	for a: StringName in wobble:
		assert_eq(wobble[a], 0.0, "a small wobble does not walk")
	assert_true(Vector2(1, 0).length() >= TouchControls.RUN_AT, "full tilt runs")
	assert_false(Vector2(0, -0.5).length() >= TouchControls.RUN_AT, "half tilt walks")
