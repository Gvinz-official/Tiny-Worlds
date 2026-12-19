class_name TraderNpc
extends Node2D
## A visiting trader standing on the island: idle animation, a "!" bubble
## while there is something new to look at, a soft shadow.

const FRAME := Vector2i(48, 84)
const FRAMES := 4
const FPS := 3.0

var data: TraderData
var fresh := true: set = set_fresh

var _sprite := Sprite2D.new()
var _time := 0.0


func _ready() -> void:
	ArtScale.apply(_sprite, data.texture)
	_sprite.hframes = FRAMES
	_sprite.centered = false
	_sprite.offset = Vector2(-FRAME.x / 2.0, -FRAME.y + 2)
	add_child(_sprite)
	SunShadow.attach(_sprite)
	queue_redraw()


func set_fresh(value: bool) -> void:
	fresh = value
	queue_redraw()


func _process(delta: float) -> void:
	_time += delta
	_sprite.frame = int(_time * FPS) % FRAMES
	if fresh:
		queue_redraw()


func _draw() -> void:
	draw_set_transform(Vector2(0, 1), 0.0, Vector2(1.0, 0.4))
	draw_circle(Vector2.ZERO, 6.0, Color(Palette.UI_DARK, 0.25))
	draw_set_transform(Vector2.ZERO)
	if fresh:
		var y := -ArtScale.world(FRAME.y) - 6.0 + roundf(sin(_time * 4.0) * 1.5)
		draw_rect(Rect2(-3, y - 4, 7, 9), Palette.UI_DARK)
		draw_rect(Rect2(-2, y - 3, 5, 7), Palette.UI_LIGHT_CREAM)
		draw_rect(Rect2(0, y - 2, 1, 3), Palette.FLOWER_RED)
		draw_rect(Rect2(0, y + 2, 1, 1), Palette.FLOWER_RED)


## True if [param world_point] is on the trader's body.
func hit(world_point: Vector2) -> bool:
	var local := world_point - global_position
	return Rect2(-8, -ArtScale.world(FRAME.y) + 4, 16, ArtScale.world(FRAME.y) - 2).has_point(local)
