class_name ArtScale
extends RefCounted
## World art is drawn at twice the density of world units: a 16-unit tile
## holds 32x32 texels. Game logic, saves and collision stay in world units;
## every world sprite is shown at [constant SPRITE_SCALE].
##
## Next to a sprite sheet `name.png` there may be a normal map `name_n.png`
## (made by tools/art/normals.py). [method lit] pairs them in a CanvasTexture
## so Light2D nodes shade the sprite.

const DENSITY := 2
const SPRITE_SCALE := Vector2(0.5, 0.5)

static var _lit: Dictionary = {}   # diffuse path -> Texture2D


## [param tex] with its normal map attached, or [param tex] itself.
static func lit(tex: Texture2D) -> Texture2D:
	if tex == null or tex is CanvasTexture:
		return tex
	var path := tex.resource_path
	if path == "":
		return tex
	if _lit.has(path):
		return _lit[path]
	var result: Texture2D = tex
	var normal_path := path.get_basename() + "_n." + path.get_extension()
	if ResourceLoader.exists(normal_path):
		var ct := CanvasTexture.new()
		ct.diffuse_texture = tex
		ct.normal_texture = load(normal_path) as Texture2D
		result = ct
	_lit[path] = result
	return result


## Sets [param sprite] up to show world art [param tex].
static func apply(sprite: Sprite2D, tex: Texture2D) -> void:
	sprite.texture = lit(tex)
	sprite.scale = SPRITE_SCALE


## Texel length -> world units.
static func world(texels: float) -> float:
	return texels / DENSITY
