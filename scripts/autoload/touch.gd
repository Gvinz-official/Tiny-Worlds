extends Node
## Phones and tablets. Decides whether the game runs with on-screen touch
## controls (always on Android/iOS; on a computer only with the `--touch`
## command-line argument, for testing), names the touch buttons in hints, and
## handles the Android back button and the app being sent to the background.
##
## The on-screen buttons themselves are TouchControls (one per island).

## True when the on-screen controls are used.
var enabled := false
## True on a phone or tablet build (hides computer-only settings).
var mobile := false
## The island's TouchControls, while one exists: it may take a finger for
## its buttons and joystick and handles pinch and pan.
var claimer: TouchControls

## The finger that acts as the mouse (-1: none). Touch does its own
## touch-to-mouse emulation so fingers on the on-screen buttons never move
## the mouse (an object stays highlighted while a button acts on it).
var _mouse_finger := -1
var _mouse_pos := Vector2.ZERO
var _claimed := {}        ## finger index -> true (owned by the controls)
var _extra := {}          ## finger index -> true (second finger: gesture)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mobile = OS.has_feature("mobile")
	enabled = mobile or OS.get_cmdline_user_args().has("--touch") or OS.get_cmdline_args().has("--touch")
	if enabled:
		Input.emulate_mouse_from_touch = false
	if mobile:
		# Back must not close the app: it acts like Esc (pause, close windows).
		ProjectSettings.set_setting("application/config/quit_on_go_back", false)
		get_tree().quit_on_go_back = false


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		tap_action(&"ui_cancel")


func _input(event: InputEvent) -> void:
	if not enabled:
		return
	if event is InputEventScreenTouch:
		_on_touch(event as InputEventScreenTouch)
		get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag:
		_on_drag(event as InputEventScreenDrag)
		get_viewport().set_input_as_handled()


func _on_touch(t: InputEventScreenTouch) -> void:
	var c := claimer if is_instance_valid(claimer) else null
	if t.pressed:
		if c and c.claim_press(t.index, t.position):
			_claimed[t.index] = true
		elif _mouse_finger < 0:
			_mouse_finger = t.index
			_mouse_pos = t.position
			_mouse_motion(t.position, Vector2.ZERO)
			_mouse_button(t.position, true)
			if c:
				c.mouse_finger_down(t.position)
		else:
			_extra[t.index] = true
			if c:
				c.gesture_press(t.index, t.position, _mouse_pos)
		return
	if _claimed.has(t.index):
		_claimed.erase(t.index)
		if c:
			c.claim_release(t.index)
	elif t.index == _mouse_finger:
		_mouse_finger = -1
		_mouse_button(t.position, false)
		if c:
			c.mouse_finger_up()
	elif _extra.has(t.index):
		_extra.erase(t.index)
		if c:
			c.gesture_release(t.index)


func _on_drag(d: InputEventScreenDrag) -> void:
	var c := claimer if is_instance_valid(claimer) else null
	if _claimed.has(d.index):
		if c:
			c.claim_drag(d.index, d.position)
	elif d.index == _mouse_finger:
		var rel := d.position - _mouse_pos
		_mouse_pos = d.position
		if c and (not _extra.is_empty() or c.mouse_finger_drag(d.position)):
			return            # the camera moves instead
		_mouse_motion(d.position, rel)
	elif _extra.has(d.index) and c:
		c.gesture_drag(d.index, d.position, _mouse_pos)


## Mouse events are parsed in window pixels; touch positions here are in
## the 640x360 canvas.
func _to_window(p: Vector2) -> Vector2:
	return get_viewport().get_final_transform() * p


func _mouse_motion(pos: Vector2, rel: Vector2) -> void:
	var m := InputEventMouseMotion.new()
	m.position = _to_window(pos)
	m.global_position = m.position
	m.relative = rel * get_viewport().get_final_transform().get_scale()
	m.button_mask = MOUSE_BUTTON_MASK_LEFT if _mouse_finger >= 0 else 0
	# Viewports read the pointer from the platform (on a computer: the real
	# cursor), so move it there too; events alone do not.
	Input.warp_mouse(m.position)
	Input.parse_input_event(m)


func _mouse_button(pos: Vector2, pressed: bool) -> void:
	var b := InputEventMouseButton.new()
	b.button_index = MOUSE_BUTTON_LEFT
	b.pressed = pressed
	b.position = _to_window(pos)
	b.global_position = b.position
	b.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
	Input.parse_input_event(b)


## Presses and releases [param action] as if a key had been hit.
func tap_action(action: StringName) -> void:
	press(action, true)
	press(action, false)


## Sends a press or a release of [param action] through the normal input
## path, so `_unhandled_input` handlers see it like a key.
func press(action: StringName, pressed: bool, strength := 1.0) -> void:
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = pressed
	ev.strength = strength if pressed else 0.0
	Input.parse_input_event(ev)


## What a hint should call the control for [param action]: the touch
## button's name on touch, otherwise the bound key.
func key_label(action: StringName) -> String:
	if enabled:
		return tr(StringName("TOUCH_" + String(action).to_upper()))
	var code := Settings.key_for(action)
	return OS.get_keycode_string(code as Key) if code > 0 else "-"


## Drops a leading "[X] " key tag from a prompt: on touch the action button
## lights up instead.
func strip_key_tag(text: String) -> String:
	if not enabled:
		return text
	var re := RegEx.create_from_string("\\s*\\[[^\\]\\s]{1,12}\\]\\s*")
	var out := re.sub(text, " ", true).strip_edges()
	return RegEx.create_from_string("\\s+([!?.,:;])").sub(out, "$1", true)
