class_name CharacterVisual
extends Node2D
## Draws a layered character (hair back, body, outfit, hair front) from the
## sheets made by tools/art/gen_character.py, recoloured by a shader.
## The node origin is the point between the feet.

enum Facing { DOWN, UP, LEFT, RIGHT }

const SPRITE_DIR := "res://assets/sprites/characters/"
const SHADER := preload("res://assets/shaders/palette_swap.gdshader")
const SHADOW_TEXTURE := preload("res://assets/sprites/characters/shadow.png")

## Must match the generator's sheet layout.
const FRAME_SIZE := Vector2i(48, 84)
const COLUMNS := 6
const DIR_ROWS := 3   # down, up, side
const ANIM_INDEX := {&"idle": 0, &"walk": 1, &"run": 2, &"action": 3}
const FRAME_COUNTS := {&"idle": 4, &"walk": 6, &"run": 6, &"action": 4}
## Feet point inside a frame (bottom edge of the shoes).
const FEET := Vector2(24, 82)

var _hair_back: Sprite2D
var _body: Sprite2D
var _outfit: Sprite2D
var _hair_front: Sprite2D
var _hat: Sprite2D
var _layers: Array[Sprite2D] = []


func _ready() -> void:
	var shadow := Sprite2D.new()
	ArtScale.apply(shadow, SHADOW_TEXTURE)
	shadow.position = Vector2(0, -1)
	shadow.modulate = Color(1, 1, 1, 0.3)
	add_child(shadow)
	_hair_back = _make_layer()
	_body = _make_layer()
	_outfit = _make_layer()
	_hair_front = _make_layer()
	_hat = _make_layer()
	SunShadow.attach(_body, self)
	SunShadow.attach(_outfit, self)   # the legs and torso are on the outfit layer
	_hat.material = null       # hats keep their own colours


## Loads the sheets and colours for [param appearance].
func apply(appearance: CharacterAppearance) -> void:
	_set_layer(_body, "body_%s.png" % appearance.gender, appearance.ramp("skin"))
	_set_layer(_outfit, "outfit_%s_%s.png" % [appearance.outfit_style, appearance.gender], appearance.ramp("outfit"))
	var hair := appearance.ramp("hair")
	_set_layer(_hair_back, "hair_%s_back.png" % appearance.hair_style, hair)
	_set_layer(_hair_front, "hair_%s_front.png" % appearance.hair_style, hair)
	if appearance.hat.is_empty():
		_hat.texture = null
	else:
		_set_layer(_hat, "hat_%s.png" % appearance.hat, [])


## Shows frame [param frame] of [param anim] facing [param facing].
func show_frame(anim: StringName, facing: Facing, frame: int) -> void:
	var dir_row := 0
	match facing:
		Facing.UP:
			dir_row = 1
		Facing.LEFT, Facing.RIGHT:
			dir_row = 2
	var row: int = ANIM_INDEX[anim] * DIR_ROWS + dir_row
	var index := row * COLUMNS + clampi(frame, 0, COLUMNS - 1)
	for layer in _layers:
		layer.frame = index
		layer.flip_h = facing == Facing.RIGHT


static func facing_vector(f: Facing) -> Vector2:
	match f:
		Facing.UP:
			return Vector2.UP
		Facing.LEFT:
			return Vector2.LEFT
		Facing.RIGHT:
			return Vector2.RIGHT
	return Vector2.DOWN


static func frame_count(anim: StringName) -> int:
	return FRAME_COUNTS[anim]


func _make_layer() -> Sprite2D:
	var s := Sprite2D.new()
	s.scale = ArtScale.SPRITE_SCALE
	s.centered = false
	s.offset = -FEET
	s.hframes = COLUMNS
	s.vframes = DIR_ROWS * ANIM_INDEX.size()
	var mat := ShaderMaterial.new()
	mat.shader = SHADER
	s.material = mat
	add_child(s)
	_layers.append(s)
	return s


func _set_layer(layer: Sprite2D, file: String, ramp: Array) -> void:
	var tex := load(SPRITE_DIR + file) as Texture2D
	if tex == null:
		push_error("CharacterVisual: missing sheet %s" % file)
		return
	var frame := layer.frame
	layer.texture = ArtScale.lit(tex)
	layer.frame = frame
	if layer.material:
		(layer.material as ShaderMaterial).set_shader_parameter(&"ramp", PackedColorArray(ramp))
