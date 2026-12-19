extends SceneTree
## Builds res://assets/ui/theme/main_theme.tres from the wood-and-parchment
## skin in res://assets/ui/skin/ (drawn by tools/art/gen_ui.py).
##
##     godot --headless --path . -s res://tools/ui/build_theme.gd
##
## Theme types:
##   PanelContainer  windows: wood frame with leaf corners, parchment inside
##   HudPanel        small HUD panels (wallet, clock, mode...)
##   Button          parchment tile on a wooden base; toggles show "pressed"
##   SlotButton      inset pocket for bag / catalog / album cells
##   TitleLabel      window titles on a green ribbon
##   PanelLabel      dark text on parchment
##   TooltipPanel / TooltipLabel, LineEdit, HSlider, CheckButton, scroll bars

const SKIN := "res://assets/ui/skin/"
const OUT := "res://assets/ui/theme/main_theme.tres"
const FONT := "res://assets/fonts/fusion-pixel-12.ttf"

const DARK := Color("#283B42")
const SECONDARY := Color("#40585B")
const CREAM := Color("#F7EBCF")
const GOLD := Color("#D9B875")


func _initialize() -> void:
	var t := Theme.new()
	t.default_font = load(FONT)
	t.default_font_size = 12

	# Windows and HUD.
	t.set_stylebox(&"panel", &"PanelContainer", _box("window", 10, Vector4(9, 7, 9, 8), true))
	t.set_type_variation(&"HudPanel", &"PanelContainer")
	t.set_stylebox(&"panel", &"HudPanel", _box("hud", 4, Vector4(5, 2, 5, 2), true))
	t.set_stylebox(&"panel", &"Panel", _box("window", 10, Vector4(9, 7, 9, 8), true))

	# Buttons.
	var pad := Vector4(5, 2, 5, 4)
	var pad_pressed := Vector4(5, 3, 5, 3)
	t.set_stylebox(&"normal", &"Button", _box("button_normal", 5, pad))
	t.set_stylebox(&"hover", &"Button", _box("button_hover", 5, pad))
	t.set_stylebox(&"pressed", &"Button", _box("button_pressed", 5, pad_pressed))
	t.set_stylebox(&"hover_pressed", &"Button", _box("button_pressed", 5, pad_pressed))
	t.set_stylebox(&"disabled", &"Button", _box("button_disabled", 5, pad))
	t.set_stylebox(&"focus", &"Button", StyleBoxEmpty.new())
	for c: StringName in [&"font_color", &"font_hover_color", &"font_pressed_color", &"font_hover_pressed_color", &"font_focus_color"]:
		t.set_color(c, &"Button", DARK)
	t.set_color(&"font_disabled_color", &"Button", Color(SECONDARY, 0.6))

	# Slots.
	t.set_type_variation(&"SlotButton", &"Button")
	var slot_pad := Vector4(2, 2, 2, 2)
	t.set_stylebox(&"normal", &"SlotButton", _box("slot_normal", 5, slot_pad))
	t.set_stylebox(&"hover", &"SlotButton", _box("slot_hover", 5, slot_pad))
	t.set_stylebox(&"pressed", &"SlotButton", _box("slot_selected", 5, slot_pad))
	t.set_stylebox(&"hover_pressed", &"SlotButton", _box("slot_selected", 5, slot_pad))
	t.set_stylebox(&"disabled", &"SlotButton", _box("slot_normal", 5, slot_pad))
	t.set_stylebox(&"focus", &"SlotButton", StyleBoxEmpty.new())

	# Labels.
	t.set_color(&"font_color", &"Label", CREAM)
	t.set_color(&"font_shadow_color", &"Label", DARK)
	t.set_constant(&"shadow_offset_x", &"Label", 1)
	t.set_constant(&"shadow_offset_y", &"Label", 1)
	t.set_type_variation(&"PanelLabel", &"Label")
	t.set_color(&"font_color", &"PanelLabel", DARK)
	t.set_color(&"font_shadow_color", &"PanelLabel", Color(0, 0, 0, 0))
	t.set_type_variation(&"TitleLabel", &"Label")
	t.set_stylebox(&"normal", &"TitleLabel", _box("ribbon", 8, Vector4(10, 1, 10, 3), false, Vector4(8, 3, 8, 3)))
	t.set_color(&"font_color", &"TitleLabel", CREAM)
	t.set_color(&"font_shadow_color", &"TitleLabel", Color("#25553F"))
	t.set_type_variation(&"TooltipLabel", &"Label")
	t.set_color(&"font_color", &"TooltipLabel", DARK)
	t.set_color(&"font_shadow_color", &"TooltipLabel", Color(0, 0, 0, 0))
	t.set_type_variation(&"TooltipPanel", &"PanelContainer")
	t.set_stylebox(&"panel", &"TooltipPanel", _box("tooltip", 3, Vector4(4, 2, 4, 2)))

	# Text fields.
	t.set_stylebox(&"normal", &"LineEdit", _box("slot_normal", 5, Vector4(4, 2, 4, 2)))
	t.set_stylebox(&"focus", &"LineEdit", _box("slot_hover", 5, Vector4(4, 2, 4, 2)))
	t.set_color(&"font_color", &"LineEdit", DARK)
	t.set_color(&"caret_color", &"LineEdit", DARK)
	t.set_color(&"font_placeholder_color", &"LineEdit", Color(SECONDARY, 0.6))

	# Drop-downs and their popups.
	t.set_stylebox(&"panel", &"PopupMenu", _box("tooltip", 3, Vector4(4, 3, 4, 3)))
	t.set_stylebox(&"hover", &"PopupMenu", _box("slot_hover", 5, Vector4(2, 1, 2, 1)))
	t.set_color(&"font_color", &"PopupMenu", DARK)
	t.set_color(&"font_hover_color", &"PopupMenu", DARK)

	# Sliders.
	t.set_stylebox(&"slider", &"HSlider", _box("slider_track", 3, Vector4(0, 2, 0, 2)))
	t.set_stylebox(&"grabber_area", &"HSlider", _box("slider_fill", 3, Vector4(0, 2, 0, 2)))
	t.set_stylebox(&"grabber_area_highlight", &"HSlider", _box("slider_fill", 3, Vector4(0, 2, 0, 2)))
	t.set_icon(&"grabber", &"HSlider", load(SKIN + "grabber.png"))
	t.set_icon(&"grabber_highlight", &"HSlider", load(SKIN + "grabber_hover.png"))

	# Switches.
	t.set_icon(&"checked", &"CheckButton", load(SKIN + "toggle_on.png"))
	t.set_icon(&"unchecked", &"CheckButton", load(SKIN + "toggle_off.png"))
	t.set_icon(&"checked_disabled", &"CheckButton", load(SKIN + "toggle_on.png"))
	t.set_icon(&"unchecked_disabled", &"CheckButton", load(SKIN + "toggle_off.png"))
	for st: StringName in [&"normal", &"hover", &"pressed", &"hover_pressed", &"focus"]:
		t.set_stylebox(st, &"CheckButton", StyleBoxEmpty.new())
	for c: StringName in [&"font_color", &"font_hover_color", &"font_pressed_color", &"font_hover_pressed_color", &"font_focus_color"]:
		t.set_color(c, &"CheckButton", DARK)

	# Scroll bars.
	for bar: StringName in [&"VScrollBar", &"HScrollBar"]:
		t.set_stylebox(&"scroll", bar, _box("slider_track", 3, Vector4(2, 2, 2, 2)))
		t.set_stylebox(&"grabber", bar, _box("button_normal", 5, Vector4(2, 2, 2, 2)))
		t.set_stylebox(&"grabber_highlight", bar, _box("button_hover", 5, Vector4(2, 2, 2, 2)))
		t.set_stylebox(&"grabber_pressed", bar, _box("button_pressed", 5, Vector4(2, 2, 2, 2)))

	var err := ResourceSaver.save(t, OUT)
	print("theme saved: ", error_string(err))
	quit(0 if err == OK else 1)


## Nine-patch from SKIN/[param name].png. [param margin] is the patch border
## (texels), [param content] the padding (left, top, right, bottom).
func _box(name: String, margin: int, content: Vector4, tile_centre := false, margins := Vector4(-1, -1, -1, -1)) -> StyleBoxTexture:
	var b := StyleBoxTexture.new()
	b.texture = load(SKIN + name + ".png")
	var m := margins if margins.x >= 0 else Vector4(margin, margin, margin, margin)
	b.texture_margin_left = m.x
	b.texture_margin_top = m.y
	b.texture_margin_right = m.z
	b.texture_margin_bottom = m.w
	b.content_margin_left = content.x
	b.content_margin_top = content.y
	b.content_margin_right = content.z
	b.content_margin_bottom = content.w
	if tile_centre:
		b.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
		b.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
	return b
