class_name CameraRig
extends Camera2D
## Island camera. Two behaviours:
## - following a target (walk mode): smooth follow, snapped to whole world
##   pixels so the pixel-snapped player never jitters against the world;
## - free (build mode): WASD/arrows pan, middle mouse drags.
## The wheel zooms toward the cursor in both.
##
## The window shows the UI at an integer multiple of 640x360; world art has
## 2 texels per world unit. [method base_zoom] picks the camera zoom that puts
## each texel on a whole number of screen pixels (2 px on a 1920x1080 screen,
## 30x17 tiles in view), so the art stays crisp at every window size.

## Zoom steps. 1.0 shows 30x17 tiles on a 1920x1080 screen (2 screen px per
## texel), 1.5 shows 20x11 (3 px per texel). Each step is rounded to whole
## screen pixels per texel for the actual window, so pixels stay crisp.
const ZOOM_LEVELS: Array[float] = [1.0, 1.5, 2.0, 3.0]

## Pan speed in screen pixels per second (same feel at every zoom).
@export var pan_speed := 240.0
## How quickly the camera catches up with its follow target.
@export var follow_sharpness := 7.0
## Look slightly above the feet so the character sits mid-screen.
const FOLLOW_OFFSET := Vector2(0, -12)

var follow_target: Node2D

var _zoom_index := 0
var _bounds := Rect2(-1.0e6, -1.0e6, 2.0e6, 2.0e6)
var _target := Vector2.ZERO
var _dragging := false


func _ready() -> void:
	_target = position
	_apply_zoom()
	get_tree().root.size_changed.connect(_apply_zoom)


## Screen pixels per UI pixel (the integer stretch of the 640x360 base).
static func ui_scale(window_size: Vector2i) -> int:
	return maxi(1, mini(window_size.x / Settings.BASE_SIZE.x, window_size.y / Settings.BASE_SIZE.y))


## Camera zoom (world units -> UI pixels) for a zoom step and window size.
static func zoom_for(level: float, window_size: Vector2i) -> float:
	var s := ui_scale(window_size)
	var texel_px := maxi(1, roundi(s * 2.0 / 3.0 * level))
	return float(ArtScale.DENSITY * texel_px) / s


func _process(delta: float) -> void:
	if follow_target:
		var goal := follow_target.global_position + FOLLOW_OFFSET
		_target = _target.lerp(goal, 1.0 - exp(-follow_sharpness * delta))
		_target = _clamp(_target)
		position = _target.round()
		return
	var dir := Input.get_vector(&"cam_left", &"cam_right", &"cam_up", &"cam_down")
	if dir != Vector2.ZERO:
		_target += dir * pan_speed * delta / zoom.x
	_target = _clamp(_target)
	var z := zoom.x * CameraRig.ui_scale(get_window().size)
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
	elif _dragging and follow_target == null and event is InputEventMouseMotion:
		var motion := event as InputEventMouseMotion
		_target -= motion.relative / zoom.x
	else:
		return
	get_viewport().set_input_as_handled()


func zoom_level() -> float:
	return ZOOM_LEVELS[_zoom_index]


func set_zoom_level(level: float) -> void:
	var i := ZOOM_LEVELS.find(level)
	if i >= 0:
		_zoom_index = i
		_apply_zoom()


## World-space rectangle the camera centre may move in.
func set_bounds(bounds: Rect2) -> void:
	_bounds = bounds
	_target = _clamp(_target)


## Jump instantly to [param world_pos].
func center_on(world_pos: Vector2) -> void:
	_target = _clamp(world_pos)
	position = _target


## Moves the free camera by a drag of [param ui_delta] UI pixels (touch pan).
func pan_by(ui_delta: Vector2) -> void:
	if follow_target:
		return
	_target = _clamp(_target - ui_delta / zoom.x)


## One zoom step in or out (pinch), keeping the point under the fingers still.
func zoom_step(step: int) -> void:
	_zoom_toward_mouse(step)


func _zoom_toward_mouse(step: int) -> void:
	var new_index := clampi(_zoom_index + step, 0, ZOOM_LEVELS.size() - 1)
	if new_index == _zoom_index:
		return
	var mouse_world := get_global_mouse_position()
	var old_zoom := zoom.x
	_zoom_index = new_index
	_apply_zoom()
	# Keep the point under the cursor fixed on screen.
	_target = mouse_world - (mouse_world - _target) * old_zoom / zoom.x
	_target = _clamp(_target)


func _apply_zoom() -> void:
	var z := CameraRig.zoom_for(zoom_level(), get_window().size if is_inside_tree() else Settings.BASE_SIZE * 3)
	zoom = Vector2(z, z)


func _clamp(p: Vector2) -> Vector2:
	return Vector2(
		clampf(p.x, _bounds.position.x, _bounds.end.x),
		clampf(p.y, _bounds.position.y, _bounds.end.y))
