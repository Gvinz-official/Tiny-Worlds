class_name Player
extends Node2D
## The player character: 8-way movement, walking/running, 4-way facing.
## Origin = feet. Movement is axis-separated so the player slides along the
## island edge instead of sticking to it. Walkability is asked from the world
## through [member walkable] (a Callable taking a Vector2 feet position).

const WALK_SPEED := 58.0
const RUN_SPEED := 100.0
const ACCELERATION := 900.0
## Animation speeds, frames per second.
const ANIM_FPS := {&"idle": 3.0, &"walk": 10.0, &"run": 14.0, &"action": 7.0}

## (Vector2) -> bool. Null means "everything is walkable".
var walkable: Callable
var controls_enabled := true
## While true the player stands still and plays the work animation
## (clearing obstacles, gathering).
var working := false
var facing: CharacterVisual.Facing = CharacterVisual.Facing.DOWN
var velocity := Vector2.ZERO
var appearance := CharacterAppearance.new()

var _exact := Vector2.ZERO
var _anim: StringName = &"idle"
var _anim_time := 0.0

@onready var visual: CharacterVisual = $Visual


func _ready() -> void:
	_exact = position
	visual.apply(appearance)
	visual.show_frame(_anim, facing, 0)


func _physics_process(delta: float) -> void:
	var input := Vector2.ZERO
	var running := false
	if controls_enabled and not working:
		input = Input.get_vector(&"move_left", &"move_right", &"move_up", &"move_down")
		running = Input.is_action_pressed(&"run")
	step(input, running, delta)
	visual.show_frame(_anim, facing, current_frame())


## Simulates one movement tick. Separate from input so tests can drive it.
func step(input: Vector2, running: bool, delta: float) -> void:
	var speed := RUN_SPEED if running else WALK_SPEED
	var desired := input.limit_length(1.0) * speed
	velocity = velocity.move_toward(desired, ACCELERATION * delta)
	_move_axis(Vector2(velocity.x * delta, 0.0))
	_move_axis(Vector2(0.0, velocity.y * delta))
	position = _exact.round()
	facing = facing_for(input, facing)

	var anim: StringName = &"idle"
	if working:
		anim = &"action"
	elif input != Vector2.ZERO and velocity.length() > 4.0:
		anim = &"run" if running else &"walk"
	if anim != _anim:
		_anim = anim
		_anim_time = 0.0
	_anim_time += delta


func set_appearance(new_appearance: CharacterAppearance) -> void:
	appearance = new_appearance
	if is_node_ready():
		visual.apply(appearance)


## Teleports to [param feet] (no walkability check).
func place_at(feet: Vector2) -> void:
	_exact = feet
	position = feet.round()
	velocity = Vector2.ZERO


## Point in front of the feet, [param distance] px along the facing.
func front_point(distance: float) -> Vector2:
	return position + CharacterVisual.facing_vector(facing) * distance


## Turns to look at [param target] (4-way).
func face_toward(target: Vector2) -> void:
	facing = facing_for(target - position, facing)


func current_anim() -> StringName:
	return _anim


func current_frame() -> int:
	return int(_anim_time * ANIM_FPS[_anim]) % CharacterVisual.frame_count(_anim)


## Facing for a movement input. Pure diagonals keep the current facing when
## it matches one of the axes, so the sprite doesn't flicker.
static func facing_for(input: Vector2, current: CharacterVisual.Facing) -> CharacterVisual.Facing:
	if input.length() < 0.1:
		return current
	var horizontal := CharacterVisual.Facing.LEFT if input.x < 0.0 else CharacterVisual.Facing.RIGHT
	var vertical := CharacterVisual.Facing.UP if input.y < 0.0 else CharacterVisual.Facing.DOWN
	var ax := absf(input.x)
	var ay := absf(input.y)
	if absf(ax - ay) < 0.05:
		if current == horizontal or current == vertical:
			return current
		return horizontal
	return horizontal if ax > ay else vertical


func _move_axis(delta_pos: Vector2) -> void:
	if delta_pos == Vector2.ZERO:
		return
	var next := _exact + delta_pos
	if walkable.is_null() or walkable.call(next):
		_exact = next
	elif delta_pos.x != 0.0:
		velocity.x = 0.0
	else:
		velocity.y = 0.0
