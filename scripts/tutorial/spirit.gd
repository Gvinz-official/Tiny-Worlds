class_name Spirit
extends Node2D
## The island spirit in the world: a little glowing wisp that floats by the
## player's shoulder, or flies over to whatever it is talking about.

const TEXTURE := preload("res://assets/sprites/characters/spirit.png")
const FRAMES := 4
const FPS := 4.0
## Where it hovers relative to the player's feet when it has no target.
const SHOULDER := Vector2(-14, -26)
## Hover height above a target point.
const ABOVE := Vector2(0, -22)
const FOLLOW := 3.5
## A far target: the spirit leads the way, staying this close to the player.
const LEAD := 80.0
const FADE := 2.5
## Glow strength by time of day (DayNightCycle.Phase): faint in daylight.
const GLOW := [0.25, 0.15, 0.45, 0.85]

var player: Node2D
## World point to fly to, or NAN to stay with the player.
var target := Vector2(NAN, NAN)
## Whether the spirit should be seen at all (it fades in and out).
var shown := false

var _sprite := Sprite2D.new()
var _light := PointLight2D.new()
var _time := 0.0


func _ready() -> void:
	z_index = 20
	ArtScale.apply(_sprite, TEXTURE)
	_sprite.hframes = FRAMES
	add_child(_sprite)
	_light.texture = Creature._glow_texture()
	_light.color = Palette.LIGHT_WATER
	_light.texture_scale = 0.6
	_light.energy = GLOW[DayNightCycle.Phase.DAY]
	add_child(_light)
	Events.time_phase_changed.connect(set_phase)
	modulate.a = 0.0
	visible = false


func set_phase(phase: int) -> void:
	_light.energy = GLOW[clampi(phase, 0, GLOW.size() - 1)]


## Jumps straight to its resting spot (on load, so it doesn't fly in from 0,0).
func snap() -> void:
	position = _goal()


func _process(delta: float) -> void:
	_time += delta
	var a := move_toward(modulate.a, 1.0 if shown else 0.0, FADE * delta)
	modulate.a = a
	visible = a > 0.0
	if not visible:
		position = _goal()
		return
	_sprite.frame = int(_time * FPS) % FRAMES
	position = position.lerp(_goal(), clampf(FOLLOW * delta, 0.0, 1.0))
	_sprite.position.y = roundf(sin(_time * 2.2) * 1.5)
	_sprite.flip_h = player != null and player.position.x < position.x


func _goal() -> Vector2:
	if not is_nan(target.x):
		if player and player.position.distance_to(target) > LEAD:
			return player.position + player.position.direction_to(target) * LEAD + ABOVE
		return target + ABOVE
	if player:
		return player.position + SHOULDER
	return position
