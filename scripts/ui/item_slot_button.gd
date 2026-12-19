class_name ItemSlotButton
extends Button
## One bag slot: icon, stack count and a frame in the item's rarity colour.

const SIZE := Vector2(26, 26)

var item: ItemData
var count := 0
var selected := false: set = set_selected


func _init() -> void:
	custom_minimum_size = SIZE
	theme_type_variation = &"SlotButton"
	focus_mode = Control.FOCUS_NONE
	icon_alignment = HORIZONTAL_ALIGNMENT_CENTER


func show_item(new_item: ItemData, new_count: int) -> void:
	item = new_item
	count = new_count
	icon = item.icon if item else null
	tooltip_text = tr(item.name_key) if item else ""
	queue_redraw()


func set_selected(value: bool) -> void:
	selected = value
	queue_redraw()


func _draw() -> void:
	if item:
		var frame := Rect2(Vector2(1, 1), size - Vector2(2, 2))
		if item.rarity > ItemData.Rarity.COMMON:
			draw_rect(frame, ItemData.rarity_color(item.rarity), false, 1.0)
		if count > 1:
			var font := get_theme_default_font()
			var text := str(count)
			var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
			var pos := Vector2(size.x - w - 1, size.y - 1)
			draw_string_outline(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, 2, Palette.UI_DARK)
			draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Palette.UI_LIGHT_CREAM)
	if selected:
		draw_rect(Rect2(Vector2(1, 1), size - Vector2(2, 2)), Palette.UI_SECONDARY, false, 2.0)
