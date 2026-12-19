class_name UiSkin
extends RefCounted
## Small helpers for the wood-and-parchment skin (tools/art/gen_ui.py):
## bookmark tabs with icons and the rarity frames laid over item slots.

const ICON_DIR := "res://assets/ui/icons/"
const SKIN_DIR := "res://assets/ui/skin/"

static var _rarity_boxes: Dictionary = {}


## Turns a toggle button into a bookmark tab with a 10x10 icon.
static func tab(b: Button, icon_name: String) -> Button:
	b.theme_type_variation = &"TabButton"
	var path := ICON_DIR + icon_name + ".png"
	if ResourceLoader.exists(path):
		b.icon = load(path)
	return b


## Nine-patch frame for an item of rarity [param r] (null for common).
static func rarity_box(r: int) -> StyleBoxTexture:
	if r <= 0:
		return null
	r = mini(r, 5)
	if not _rarity_boxes.has(r):
		var box := StyleBoxTexture.new()
		box.texture = load(SKIN_DIR + "rarity_%d.png" % r)
		for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
			box.set_texture_margin(side, 7)
		_rarity_boxes[r] = box
	return _rarity_boxes[r]
