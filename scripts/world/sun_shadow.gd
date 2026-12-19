class_name SunShadow
extends Sprite2D
## A flat, squashed copy of a sprite lying on the ground behind it, leaning
## away from the sun. Its base stays on the sprite's base, so the shadow
## always touches the object (thin legs and posts included). It copies its source's frame every tick, so animated sprites keep a
## matching shadow. [WorldLighting] turns every shadow as the sun moves.

const GROUP := &"sun_shadow"
const SHADER := preload("res://assets/shaders/sun_shadow.gdshader")
## Shadows draw under every sprite but above the ground (which sits at -20).
const Z := -5

## Horizontal lean of the shadow (skew, radians) and its length relative to
## the sprite height. Set by WorldLighting; shared by all shadows.
static var lean := 0.5
static var length := 0.45
static var _material: ShaderMaterial

var source: Sprite2D


static func shared_material() -> ShaderMaterial:
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = SHADER
	return _material


## Darkness of every shadow (0 = none).
static func set_strength(value: float) -> void:
	shared_material().set_shader_parameter(&"strength", value)


## Adds a shadow of [param src] under [param holder] (whose origin is the
## spot on the ground the sprite stands on). [param holder] defaults to the
## sprite itself.
static func attach(src: Sprite2D, holder: Node2D = null) -> SunShadow:
	var s := SunShadow.new()
	s.source = src
	(holder if holder else src).add_child(s)
	return s


func _ready() -> void:
	add_to_group(GROUP)
	material = shared_material()
	z_index = Z
	centered = false
	refresh()
	sync()


func _process(_delta: float) -> void:
	sync()


## Copies what the source shows (cheap when nothing changed).
func sync() -> void:
	if source == null or not is_instance_valid(source):
		queue_free()
		return
	visible = source.visible
	if texture != source.texture:
		texture = source.texture
	if hframes != source.hframes:
		hframes = source.hframes
	if vframes != source.vframes:
		vframes = source.vframes
	if frame != source.frame:
		frame = source.frame
	flip_h = source.flip_h
	offset = source.offset
	if source == get_parent():
		return
	scale.x = source.scale.x


## Re-reads the shared sun direction.
func refresh() -> void:
	var base := 1.0 if source == get_parent() else source.scale.y
	scale = Vector2(scale.x if source != get_parent() else 1.0, base * length)
	# Sun on the left (positive lean) throws shadows to the right.
	skew = lean
