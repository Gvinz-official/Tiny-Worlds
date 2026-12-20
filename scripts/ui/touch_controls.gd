class_name TouchControls
extends CanvasLayer
## On-screen controls for phones and tablets (only when Touch.enabled).
##
## Walk mode: a floating joystick (bottom left) and round buttons for the
## game's actions (bottom right: action, bag, build; top right: album,
## orders, menu). Build mode: buttons for exit, rotate, hold-to-remove,
## cancel, undo and redo; one finger on empty ground or two fingers pan the
## camera, a pinch zooms. Everything else a finger touches is a mouse click
## (Touch turns that finger into the mouse), so windows, the catalog and
## placing objects work as with a mouse.
##
## Buttons feed the normal input actions (Touch.press), so every system that
## listens for keys works unchanged.

const ICON_DIR := "res://assets/ui/icons/%s.png"
const JOY_ZONE := Rect2(0, 140, 250, 220)     ## where a finger starts the joystick
const JOY_HOME := Vector2(70, 290)
const JOY_RADIUS := 34.0
const KNOB_RADIUS := 14.0
const RUN_AT := 0.92                          ## stick tilt that starts running
const PAN_START := 6.0                        ## finger travel before a pan starts
const PINCH_STEP := 1.35                      ## finger-distance ratio per zoom step

const FILL := Color(0.97, 0.92, 0.81, 0.78)
const FILL_DOWN := Color(0.85, 0.72, 0.46, 0.92)
const RING := Color(0.16, 0.23, 0.26, 0.85)
const GLOW := Color(1.0, 0.93, 0.55, 0.9)

var world: Node            ## IslandWorld
var camera: CameraRig
var placement: PlacementController

## name -> {"pos", "r", "action", "icon", "modes", "label"}
var _buttons := {}
## finger index -> button name (or &"joy")
var _held := {}
var _joy_finger := -1
var _joy_centre := JOY_HOME
var _joy_vec := Vector2.ZERO
var _running := false
var _time := 0.0
## Gesture state: extra fingers (not the mouse finger) by index -> position.
var _gesture := {}
var _pinch_start := 0.0
var _pan_finger := -1
var _pan_from := Vector2.ZERO
var _panning := false
var _icons := {}
var _canvas := Control.new()


func _ready() -> void:
	layer = 12
	process_mode = Node.PROCESS_MODE_ALWAYS
	_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.draw.connect(_draw_controls)
	add_child(_canvas)
	_add(&"act", Vector2(582, 298), 26, &"interact", "sparkle", [0])
	_add(&"bag", Vector2(532, 262), 16, &"inventory", "bag", [0])
	_add(&"build", Vector2(522, 318), 16, &"toggle_build_mode", "shovel", [0])
	_add(&"album", Vector2(560, 58), 12, &"album", "paw", [0])
	_add(&"quests", Vector2(590, 58), 12, &"quests", "scroll", [0])
	_add(&"menu", Vector2(620, 58), 12, &"ui_cancel", "gear", [0])
	_add(&"exit", Vector2(614, 96), 16, &"toggle_build_mode", "play", [1])
	_add(&"rotate", Vector2(614, 136), 15, &"build_rotate", "", [1])
	_add(&"remove", Vector2(614, 176), 15, &"build_delete", "", [1])
	_add(&"cancel", Vector2(574, 136), 13, &"ui_cancel", "", [1])
	_add(&"undo", Vector2(574, 236), 13, &"undo", "", [1])
	_add(&"redo", Vector2(614, 236), 13, &"redo", "", [1])
	Touch.claimer = self


func _exit_tree() -> void:
	if Touch.claimer == self:
		Touch.claimer = null
	_release_all()


func _add(id: StringName, pos: Vector2, r: float, action: StringName, icon: String, modes: Array) -> void:
	_buttons[id] = {"pos": pos, "r": r, "action": action, "icon": icon, "modes": modes}
	if not icon.is_empty() and not _icons.has(icon):
		_icons[icon] = load(ICON_DIR % icon)


func _process(delta: float) -> void:
	_time += delta
	var hidden := not _usable()
	_canvas.visible = not hidden
	if hidden and (not _held.is_empty() or _joy_finger >= 0):
		_release_all()
	_canvas.queue_redraw()


## Controls are hidden while a window is open or the game is paused.
func _usable() -> bool:
	if world == null or get_tree().paused:
		return false
	for w: Node in get_tree().get_nodes_in_group(&"ui_window"):
		if w is CanvasItem and (w as CanvasItem).visible:
			return false
		if w is CanvasLayer and (w as CanvasLayer).visible:
			return false
	return true


func _mode() -> int:
	return int(world.get(&"mode")) if world else 0


## Whether button [param id] is shown right now.
func _shown(id: StringName) -> bool:
	var b: Dictionary = _buttons[id]
	if not (b["modes"] as Array).has(_mode()):
		return false
	if placement == null:
		return true
	match id:
		&"cancel":
			return placement.selected() != null or placement.is_dragging()
		&"rotate":
			return placement.can_rotate()
		&"remove":
			return placement.focus_uid() != 0
	return true


# --- touches (called by Touch) -----------------------------------------------

## A finger went down. Returns true if a control took it (it will not
## become a mouse click).
func claim_press(index: int, pos: Vector2) -> bool:
	if not _usable():
		return false
	for id: StringName in _buttons:
		if not _shown(id):
			continue
		var b: Dictionary = _buttons[id]
		if pos.distance_to(b["pos"]) <= float(b["r"]) + 4.0:
			_held[index] = id
			Touch.press(b["action"], true)
			Audio.sfx(&"ui_click")
			return true
	if _mode() == 0 and _joy_finger < 0 and JOY_ZONE.has_point(pos) and not _over_gui(pos):
		_joy_finger = index
		_joy_centre = pos
		_held[index] = &"joy"
		_update_joy(pos)
		return true
	return false


## A claimed finger moved.
func claim_drag(index: int, pos: Vector2) -> void:
	if index == _joy_finger:
		_update_joy(pos)


## A claimed finger lifted.
func claim_release(index: int) -> void:
	var id: Variant = _held.get(index)
	_held.erase(index)
	if id == null:
		return
	if id == &"joy":
		_joy_finger = -1
		_joy_centre = JOY_HOME
		_set_joy(Vector2.ZERO)
		return
	Touch.press((_buttons[id] as Dictionary)["action"], false)


## The mouse finger went down on the world (not on a control).
func mouse_finger_down(pos: Vector2) -> void:
	_pan_finger = 0
	_pan_from = pos
	_panning = false
	if _mode() == 1 and placement and camera:
		var world_pos := camera.get_canvas_transform().affine_inverse() * pos
		_pan_finger = 1 if placement.can_pan_from(world_pos) else -1


## The mouse finger moved; returns true if it is panning the camera (the
## move is then not sent as a mouse drag).
func mouse_finger_drag(pos: Vector2) -> bool:
	if _pan_finger != 1 or camera == null or not _gesture.is_empty():
		return false
	if not _panning and pos.distance_to(_pan_from) < PAN_START:
		return false
	_panning = true
	camera.pan_by(pos - _pan_from)
	_pan_from = pos
	return true


func mouse_finger_up() -> void:
	_pan_finger = -1
	_panning = false


## A second finger joined: pinch to zoom, two fingers to pan.
func gesture_press(index: int, pos: Vector2, mouse_pos: Vector2) -> void:
	_gesture[index] = pos
	_pinch_start = pos.distance_to(mouse_pos)
	_pan_from = (pos + mouse_pos) * 0.5


func gesture_drag(index: int, pos: Vector2, mouse_pos: Vector2) -> void:
	if not _gesture.has(index) or camera == null:
		return
	_gesture[index] = pos
	var d := pos.distance_to(mouse_pos)
	if _pinch_start > 1.0:
		if d / _pinch_start >= PINCH_STEP:
			camera.zoom_step(1)
			_pinch_start = d
		elif _pinch_start / maxf(d, 1.0) >= PINCH_STEP:
			camera.zoom_step(-1)
			_pinch_start = d
	var mid := (pos + mouse_pos) * 0.5
	camera.pan_by(mid - _pan_from)
	_pan_from = mid


func gesture_release(index: int) -> void:
	_gesture.erase(index)


func _over_gui(pos: Vector2) -> bool:
	# Any visible control under the finger that takes clicks (HUD panels,
	# the spirit's bubble) keeps the finger as a mouse click.
	var vp := get_viewport()
	for n: Node in vp.get_tree().get_nodes_in_group(&"touch_blocker"):
		if n is Control and (n as Control).is_visible_in_tree() and (n as Control).get_global_rect().has_point(pos):
			return true
	return false


# --- joystick ------------------------------------------------------------------

func _update_joy(pos: Vector2) -> void:
	var v := (pos - _joy_centre) / JOY_RADIUS
	if v.length() > 1.0:
		# The base follows a finger that slides past the rim.
		_joy_centre = pos - v.normalized() * JOY_RADIUS
		v = v.normalized()
	_set_joy(v)


## Move-action strengths for a stick tilt [param v] (length 0..1).
static func joy_strengths(v: Vector2) -> Dictionary:
	var pairs := {
		&"move_left": maxf(0.0, -v.x), &"move_right": maxf(0.0, v.x),
		&"move_up": maxf(0.0, -v.y), &"move_down": maxf(0.0, v.y),
	}
	for action: StringName in pairs:
		if float(pairs[action]) <= 0.15:
			pairs[action] = 0.0
	return pairs


func _set_joy(v: Vector2) -> void:
	_joy_vec = v
	var pairs := TouchControls.joy_strengths(v)
	for action: StringName in pairs:
		var s: float = pairs[action]
		if s > 0.0:
			Touch.press(action, true, s)
		elif Input.is_action_pressed(action):
			Touch.press(action, false)
	var run := v.length() >= RUN_AT
	if run != _running:
		_running = run
		Touch.press(&"run", run)


func _release_all() -> void:
	for index: int in _held.keys():
		claim_release(index)
	_held.clear()
	_gesture.clear()


# --- drawing ---------------------------------------------------------------------

func _draw_controls() -> void:
	var c := _canvas
	var mode := _mode()
	if mode == 0:
		var centre := _joy_centre if _joy_finger >= 0 else JOY_HOME
		c.draw_circle(centre, JOY_RADIUS, Color(FILL, 0.35))
		c.draw_arc(centre, JOY_RADIUS, 0, TAU, 40, Color(RING, 0.5), 2.0)
		c.draw_circle(centre + _joy_vec * JOY_RADIUS, KNOB_RADIUS, FILL)
		c.draw_arc(centre + _joy_vec * JOY_RADIUS, KNOB_RADIUS, 0, TAU, 24, RING, 2.0)
	var held := _held.values()
	var prompt := world != null and not String(world.get(&"_prompt")).is_empty() and mode == 0
	for id: StringName in _buttons:
		if not _shown(id):
			continue
		var b: Dictionary = _buttons[id]
		var p: Vector2 = b["pos"]
		var r: float = b["r"]
		var down := held.has(id)
		if id == &"act" and prompt:
			var pulse := 0.5 + 0.5 * sin(_time * 5.0)
			c.draw_circle(p, r + 3.0 + pulse * 2.0, Color(GLOW, 0.35 + pulse * 0.4))
		c.draw_circle(p, r, FILL_DOWN if down else FILL)
		c.draw_arc(p, r, 0, TAU, 36, RING, 2.0)
		var icon: String = b["icon"]
		if not icon.is_empty():
			var tex: Texture2D = _icons[icon]
			var k := 2.0 if r >= 15.0 else 1.0
			if id == &"act":
				k = 3.0
			var size := tex.get_size() * k
			c.draw_texture_rect(tex, Rect2((p - size * 0.5).round(), size), false)
		else:
			_draw_glyph(id, p)
		if id == &"remove" and placement:
			var t := placement.remove_progress()
			if t > 0.0:
				c.draw_arc(p, r + 3.0, -PI / 2.0, -PI / 2.0 + TAU * t, 32, Palette.FLOWER_RED, 3.0)


## Simple drawn symbols for the build buttons.
func _draw_glyph(id: StringName, p: Vector2) -> void:
	var c := _canvas
	match id:
		&"rotate":
			c.draw_arc(p, 7.0, -PI * 0.9, PI * 0.6, 16, RING, 2.0)
			var tip := p + Vector2.from_angle(PI * 0.6) * 7.0
			c.draw_colored_polygon(PackedVector2Array([tip + Vector2(-4, -1), tip + Vector2(3, -3), tip + Vector2(1, 4)]), RING)
		&"remove":
			c.draw_line(p + Vector2(-5, -5), p + Vector2(5, 5), Palette.FLOWER_RED, 3.0)
			c.draw_line(p + Vector2(5, -5), p + Vector2(-5, 5), Palette.FLOWER_RED, 3.0)
		&"cancel":
			c.draw_line(p + Vector2(-4, -4), p + Vector2(4, 4), RING, 2.0)
			c.draw_line(p + Vector2(4, -4), p + Vector2(-4, 4), RING, 2.0)
		&"undo", &"redo":
			var s := -1.0 if id == &"undo" else 1.0
			c.draw_arc(p + Vector2(0, 2), 5.0, PI, TAU, 12, RING, 2.0)
			var tip := p + Vector2(5.0 * s, 2)
			c.draw_colored_polygon(PackedVector2Array([tip + Vector2(-3, 0), tip + Vector2(3, 0), tip + Vector2(0, 4)]), RING)
