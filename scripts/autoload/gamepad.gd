extends Node
## Controller and Steam Deck support. Adds pad buttons to the game's actions
## (key rebinding only touches keys, so these stay) and turns the right stick
## into a mouse cursor: RT clicks, LT right-clicks. That reaches every window
## and the build mode without a second, pad-only UI.
##
## Layout (Xbox names; Deck: same places):
##   left stick / d-pad  walk, or move the build camera
##   A interact · B back/pause · X build mode · Y bag
##   LB rotate · RB delete (hold) · L3 run · View quests · R3 album
##   right stick cursor · RT click · LT right click

const DEADZONE := 0.25
const CURSOR_SPEED := 420.0      ## UI pixels per second at full tilt
const TRIGGER_DOWN := 0.55
const TRIGGER_UP := 0.35

## action -> buttons. Axes are added separately below.
const BUTTONS := {
	&"interact": [JOY_BUTTON_A],
	&"ui_cancel": [JOY_BUTTON_B, JOY_BUTTON_START],
	&"toggle_build_mode": [JOY_BUTTON_X],
	&"inventory": [JOY_BUTTON_Y],
	&"build_rotate": [JOY_BUTTON_LEFT_SHOULDER],
	&"build_delete": [JOY_BUTTON_RIGHT_SHOULDER],
	&"run": [JOY_BUTTON_LEFT_STICK],
	&"quests": [JOY_BUTTON_BACK],
	&"album": [JOY_BUTTON_RIGHT_STICK],
	&"move_up": [JOY_BUTTON_DPAD_UP], &"move_down": [JOY_BUTTON_DPAD_DOWN],
	&"move_left": [JOY_BUTTON_DPAD_LEFT], &"move_right": [JOY_BUTTON_DPAD_RIGHT],
	&"cam_up": [JOY_BUTTON_DPAD_UP], &"cam_down": [JOY_BUTTON_DPAD_DOWN],
	&"cam_left": [JOY_BUTTON_DPAD_LEFT], &"cam_right": [JOY_BUTTON_DPAD_RIGHT],
}
## action -> [axis, direction]
const AXES := {
	&"move_up": [JOY_AXIS_LEFT_Y, -1.0], &"move_down": [JOY_AXIS_LEFT_Y, 1.0],
	&"move_left": [JOY_AXIS_LEFT_X, -1.0], &"move_right": [JOY_AXIS_LEFT_X, 1.0],
	&"cam_up": [JOY_AXIS_LEFT_Y, -1.0], &"cam_down": [JOY_AXIS_LEFT_Y, 1.0],
	&"cam_left": [JOY_AXIS_LEFT_X, -1.0], &"cam_right": [JOY_AXIS_LEFT_X, 1.0],
}

var _trigger_down := {MOUSE_BUTTON_LEFT: false, MOUSE_BUTTON_RIGHT: false}
## Fractional cursor movement carried between frames.
var _carry := Vector2.ZERO


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_bindings()


## Puts the pad events into the InputMap (once; safe to call again).
static func add_bindings() -> void:
	for action: StringName in BUTTONS:
		for b: int in BUTTONS[action]:
			var e := InputEventJoypadButton.new()
			e.button_index = b as JoyButton
			e.device = -1
			_add(action, e)
	for action: StringName in AXES:
		var pair: Array = AXES[action]
		var m := InputEventJoypadMotion.new()
		m.axis = pair[0] as JoyAxis
		m.axis_value = float(pair[1])
		m.device = -1
		_add(action, m)
		InputMap.action_set_deadzone(action, maxf(InputMap.action_get_deadzone(action), DEADZONE))


static func _add(action: StringName, event: InputEvent) -> void:
	if not InputMap.has_action(action):
		return
	for e in InputMap.action_get_events(action):
		if e.is_match(event, true):
			return
	InputMap.action_add_event(action, event)


func _process(delta: float) -> void:
	if Input.get_connected_joypads().is_empty():
		return
	var stick := Vector2(Input.get_joy_axis(0, JOY_AXIS_RIGHT_X), Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y))
	if stick.length() > DEADZONE:
		move_cursor(stick, delta)
	_trigger(Input.get_joy_axis(0, JOY_AXIS_TRIGGER_RIGHT), MOUSE_BUTTON_LEFT)
	_trigger(Input.get_joy_axis(0, JOY_AXIS_TRIGGER_LEFT), MOUSE_BUTTON_RIGHT)


## Moves the mouse by the stick (squared for fine control near the centre).
func move_cursor(stick: Vector2, delta: float) -> void:
	var vp := get_viewport()
	var tilt := (stick.length() - DEADZONE) / (1.0 - DEADZONE)
	_carry += stick.normalized() * tilt * tilt * CURSOR_SPEED * delta
	var step := _carry.floor()
	if step == Vector2.ZERO:
		return
	_carry -= step
	var size := vp.get_visible_rect().size
	var to := (vp.get_mouse_position() + step).clamp(Vector2.ZERO, size - Vector2.ONE)
	vp.warp_mouse(to)
	var motion := InputEventMouseMotion.new()
	motion.position = to
	motion.global_position = to
	motion.relative = step
	motion.button_mask = _mask()
	Input.parse_input_event(motion)


func _trigger(value: float, button: MouseButton) -> void:
	var down: bool = _trigger_down[button]
	if not down and value > TRIGGER_DOWN:
		click(button, true)
	elif down and value < TRIGGER_UP:
		click(button, false)


## Sends a mouse button press or release at the cursor.
func click(button: MouseButton, pressed: bool) -> void:
	_trigger_down[button] = pressed
	var e := InputEventMouseButton.new()
	e.button_index = button
	e.pressed = pressed
	var at := get_viewport().get_mouse_position()
	e.position = at
	e.global_position = at
	e.button_mask = _mask()
	Input.parse_input_event(e)


func _mask() -> int:
	var m := 0
	if _trigger_down[MOUSE_BUTTON_LEFT]:
		m |= MOUSE_BUTTON_MASK_LEFT
	if _trigger_down[MOUSE_BUTTON_RIGHT]:
		m |= MOUSE_BUTTON_MASK_RIGHT
	return m
