class_name LureMarker
extends Node2D
## A lure lying on the ground: its icon with a small shadow, bobbing gently,
## and a few sparkles so it reads as "something is about to happen".

var _sprite: Sprite2D
var _time := 0.0


func setup(item: ItemData, at: Vector2) -> void:
	position = at.round()
	_sprite = Sprite2D.new()
	_sprite.texture = item.icon if item else null
	_sprite.centered = true
	_sprite.position = Vector2(0, -6)
	add_child(_sprite)


func _process(delta: float) -> void:
	_time += delta
	if _sprite:
		_sprite.position.y = -6.0 - roundf((sin(_time * 2.0) + 1.0) * 0.75)
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2(-4, -1), Vector2(8, 2)), Color(Palette.UI_DARK, 0.3))
	# Two sparkles drifting up in turn.
	for i in 2:
		var t := fmod(_time * 0.7 + i * 0.5, 1.0)
		var p := Vector2(-5.0 + i * 10.0, -10.0 - t * 8.0).round()
		draw_rect(Rect2(p, Vector2.ONE), Color(Palette.WHITE, 1.0 - t))
