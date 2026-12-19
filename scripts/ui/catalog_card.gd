class_name CatalogCard
extends Button
## One build-catalog card: the item's icon, its price (or how many are in the
## bag) under it, the 1-9 hotkey in the corner, and a level badge when locked.
## Red price = not enough leaves right now.

const SIZE := Vector2(34, 40)
const LEAF: Texture2D = preload("res://assets/sprites/ui/currency_leaves.png")
const ICON_TOP := 4.0

var def: Resource
var price := 0          ## leaves; 0 = free / not shown
var in_bag := -1        ## special items: how many the bag holds (-1 = not special)
var hotkey := 0         ## 1-9, 0 = none
var lock_level := 0     ## > 0 = locked until this island level
var lock_text := ""     ## other lock (season), shown instead of the price
var affordable := true


func _init() -> void:
	theme_type_variation = &"SlotButton"
	toggle_mode = true
	focus_mode = Control.FOCUS_NONE
	custom_minimum_size = SIZE
	mouse_entered.connect(_on_hover.bind(true))
	mouse_exited.connect(_on_hover.bind(false))


func _on_hover(on: bool) -> void:
	if disabled:
		return
	pivot_offset = size * 0.5
	var tw := create_tween()
	tw.tween_property(self, "scale", Vector2.ONE * (1.08 if on else 1.0), 0.08)


func _draw() -> void:
	var font := get_theme_default_font()
	var locked := lock_level > 0 or not lock_text.is_empty()
	var dim := 0.45 if locked else 1.0
	var ic := icon_texture()
	if ic:
		var p := Vector2(roundf((size.x - ic.get_width()) * 0.5), ICON_TOP)
		draw_texture(ic, p, Color(1, 1, 1, dim))
	var bottom := size.y - 4.0
	if lock_level > 0:
		var t := "%s %d" % [tr(&"BUILD_LEVEL_SHORT"), lock_level]
		_text_center(font, t, bottom, Palette.UI_SECONDARY)
	elif not lock_text.is_empty():
		_text_center(font, lock_text, bottom, Palette.UI_SECONDARY)
	elif in_bag >= 0:
		_text_center(font, "×%d" % in_bag, bottom, Palette.UI_DARK)
	elif price > 0:
		var t := str(price)
		var w := font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
		var total := LEAF.get_width() + 1 + w
		var x := roundf((size.x - total) * 0.5)
		draw_texture(LEAF, Vector2(x, bottom - LEAF.get_height() + 1))
		var col := Palette.UI_DARK if affordable else Color("#B5483F")
		draw_string(font, Vector2(x + LEAF.get_width() + 1, bottom), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, col)
	if hotkey > 0 and not locked:
		draw_string(font, Vector2(4, 11), str(hotkey), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(Palette.UI_SECONDARY, 0.8))


## The icon is drawn by hand (so the price fits under it), not by Button.
func icon_texture() -> Texture2D:
	if def == null:
		return null
	return def.get(&"icon") as Texture2D


func _text_center(font: Font, t: String, baseline: float, col: Color) -> void:
	var w := font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
	draw_string(font, Vector2(roundf((size.x - w) * 0.5), baseline), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, col)
