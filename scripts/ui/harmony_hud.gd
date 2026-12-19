class_name HarmonyHud
extends PanelContainer
## Top-left HUD: island level, Harmony and a bar to the next level. Hovering
## shows where the points come from. Built in code.

const BAR_SIZE := Vector2(54, 4)

var _level: Label
var _value: Label
var _bar: Control


func _ready() -> void:
	theme_type_variation = &"HudPanel"
	mouse_filter = Control.MOUSE_FILTER_STOP
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 4)
	add_child(row)
	_level = _label()
	row.add_child(_level)
	_bar = Control.new()
	_bar.custom_minimum_size = BAR_SIZE + Vector2(0, 6)
	_bar.draw.connect(_draw_bar)
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(_bar)
	_value = _label()
	row.add_child(_value)
	GameSession.progress_changed.connect(_refresh)
	Events.locale_changed.connect(func(_l: String) -> void: _refresh())
	_refresh()


func _label() -> Label:
	var l := Label.new()
	l.theme_type_variation = &"PanelLabel"
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## Share of the way from this level to the next (1 at the top level).
static func progress() -> float:
	var next := GameSession.next_level_harmony()
	if next < 0:
		return 1.0
	var here := Database.level(GameSession.island_level).harmony
	return clampf(float(GameSession.harmony - here) / float(maxi(1, next - here)), 0.0, 1.0)


func _refresh() -> void:
	_level.text = tr(&"HUD_LEVEL") % GameSession.island_level
	var next := GameSession.next_level_harmony()
	_value.text = "%d / %d" % [GameSession.harmony, next] if next >= 0 else str(GameSession.harmony)
	tooltip_text = breakdown_text(GameSession.harmony_parts)
	_bar.queue_redraw()


## "Harmony 85: species 40, rare 0, biomes 30 (woods, garden)..." for the tooltip.
static func breakdown_text(parts: Dictionary) -> String:
	var t := TranslationServer
	if parts.is_empty():
		return t.translate(&"HARMONY_TITLE")
	var biomes: PackedStringArray = []
	for b: StringName in parts.get("biome_list", []):
		biomes.append(t.translate(StringName("BIOME_" + String(b).to_upper())))
	var lines: PackedStringArray = [t.translate(&"HARMONY_TITLE") + ": %d" % int(parts["total"])]
	lines.append(t.translate(&"HARMONY_SPECIES") % int(parts["species"]))
	lines.append(t.translate(&"HARMONY_RARE") % int(parts["rare"]))
	lines.append(t.translate(&"HARMONY_BIOMES") % [int(parts["biomes"]), ", ".join(biomes) if biomes.size() > 0 else "—"])
	lines.append(t.translate(&"HARMONY_VARIETY") % int(parts["variety"]))
	lines.append(t.translate(&"HARMONY_PATHS") % int(parts["paths"]))
	lines.append(t.translate(&"HARMONY_COMBOS") % int(parts.get("combos", 0)))
	lines.append(t.translate(&"HARMONY_HINT"))
	return "\n".join(lines)


func _draw_bar() -> void:
	var top := roundf((_bar.size.y - BAR_SIZE.y) * 0.5)
	var rect := Rect2(Vector2(0, top), BAR_SIZE)
	_bar.draw_rect(rect.grow(1.0), Palette.UI_DARK)
	_bar.draw_rect(rect, Palette.UI_SECONDARY)
	var fill := rect
	fill.size.x = roundf(BAR_SIZE.x * progress())
	_bar.draw_rect(fill, Palette.GOLD)
