class_name CameraRig
extends Camera2D
## Free camera for the island: WASD/arrows pan, middle mouse drags,
## wheel zooms toward the cursor. Integer zoom levels keep pixels crisp.
## Position is snapped to whole screen pixels to avoid shimmering.

const ZOOM_LEVELS: Array[int] = [1, 2, 3]

## Pan speed in screen pixels per second (same feel at every zoom).
@export var pan_speed := 240.0

var _zoom_index := 0
var _bounds := Rect2(-1.0e6, -1.0e6, 2.0e6, 2.0e6)
var _target := Vector2.ZERO
var _dragging := false


func _ready() -> void:
	_target = position
	_apply_zoom()


func _process(delta: float) -> void:
	var dir := Input.get_vector(&"cam_left", &"cam_right", &"cam_up", &"cam_down")
	if dir != Vector2.ZERO:
		_target += dir * pan_speed * delta / zoom_level()
	_target = _clamp(_target)
	var z := float(zoom_level())
	position = (_target * z).round() / z


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"cam_zoom_in"):
		_zoom_toward_mouse(1)
	elif event.is_action_pressed(&"cam_zoom_out"):
		_zoom_toward_mouse(-1)
	elif event.is_action_pressed(&"cam_drag"):
		_dragging = true
	elif event.is_action_released(&"cam_drag"):
		_dragging = false
	elif _dragging and event is InputEventMouseMotion:
		var motion := event as InputEventMouseMotion
		_target -= motion.relative / zoom_level()
	else:
		return
	get_viewport().set_input_as_handled()


func zoom_level() -> int:
	return ZOOM_LEVELS[_zoom_index]


## World-space rectangle the camera centre may move in.
func set_bounds(bounds: Rect2) -> void:
	_bounds = bounds
	_target = _clamp(_target)


## Jump instantly to [param world_pos].
func center_on(world_pos: Vector2) -> void:
	_target = _clamp(world_pos)
	position = _target


func _zoom_toward_mouse(step: int) -> void:
	var new_index := clampi(_zoom_index + step, 0, ZOOM_LEVELS.size() - 1)
	if new_index == _zoom_index:
		return
	var mouse_world := get_global_mouse_position()
	var old_zoom := float(zoom_level())
	_zoom_index = new_index
	_apply_zoom()
	# Keep the point under the cursor fixed on screen.
	_target = mouse_world - (mouse_world - _target) * old_zoom / float(zoom_level())
	_target = _clamp(_target)


func _apply_zoom() -> void:
	var z := float(zoom_level())
	zoom = Vector2(z, z)


func _clamp(p: Vector2) -> Vector2:
	return Vector2(
		clampf(p.x, _bounds.position.x, _bounds.end.x),
		clampf(p.y, _bounds.position.y, _bounds.end.y))
