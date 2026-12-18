class_name LevelUpWindow
extends CanvasLayer
## "Island level N!" with everything the level brings: newly opened catalog
## items and brushes (icons), a tool, land, the new object limit and the
## rewards. Several levels at once are shown one after another. Built in
## code; pauses the island while open.

var _queue: Array[LevelData] = []
var _title: Label
var _icons: HBoxContainer
var _lines: Label
var _ok: Button


func _ready() -> void:
	layer = 16
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	var dim := ColorRect.new()
	dim.color = Color(Palette.UI_DARK, 0.45)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	center.add_child(panel)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override(&"separation", 5)
	rows.custom_minimum_size = Vector2(240, 0)
	panel.add_child(rows)
	_title = Label.new()
	_title.theme_type_variation = &"PanelLabel"
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.add_theme_color_override(&"font_color", Palette.GOLD.darkened(0.35))
	rows.add_child(_title)
	_icons = HBoxContainer.new()
	_icons.alignment = BoxContainer.ALIGNMENT_CENTER
	_icons.add_theme_constant_override(&"separation", 3)
	rows.add_child(_icons)
	_lines = Label.new()
	_lines.theme_type_variation = &"PanelLabel"
	_lines.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lines.custom_minimum_size = Vector2(240, 0)
	rows.add_child(_lines)
	_ok = Button.new()
	_ok.pressed.connect(_next)
	rows.add_child(_ok)


func show_level(l: LevelData) -> void:
	_queue.append(l)
	if not visible:
		_next()


func is_open() -> bool:
	return visible


func _unhandled_input(event: InputEvent) -> void:
	if visible and (event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(&"ui_accept")):
		_next()
		get_viewport().set_input_as_handled()


func _next() -> void:
	if _queue.is_empty():
		visible = false
		get_tree().paused = false
		return
	var l: LevelData = _queue.pop_front()
	visible = true
	get_tree().paused = true
	_title.text = tr(&"LEVEL_UP_TITLE") % l.level
	for child in _icons.get_children():
		child.queue_free()
	var opened: PackedStringArray = []
	for def: Resource in opened_at(l.level):
		var icon := TextureRect.new()
		icon.texture = def.get(&"icon")
		icon.tooltip_text = tr(def.get(&"name_key"))
		_icons.add_child(icon)
		opened.append(tr(def.get(&"name_key")))
	var lines: PackedStringArray = []
	if opened.size() > 0:
		lines.append(tr(&"LEVEL_UP_OPENED") % ", ".join(opened))
	if l.tool != &"":
		lines.append(tr(&"LEVEL_UP_TOOL") % tr(ObstacleClearer.tool_key(l.tool)))
	if l.plot_tokens > 0:
		lines.append(tr(&"LEVEL_UP_PLOT") % l.plot_tokens)
	lines.append(tr(&"LEVEL_UP_LIMIT") % l.max_objects)
	var reward: PackedStringArray = []
	for r: Dictionary in l.rewards():
		reward.append(tr(StringName("CUR_" + String(r["reward"]).to_upper())).replace(" ", "\u00a0") + "\u00a0+%d" % int(r["amount"]))
	if reward.size() > 0:
		lines.append(tr(&"LEVEL_UP_REWARD") % ", ".join(reward))
	_lines.text = "\n".join(lines)
	_ok.text = tr(&"LEVEL_UP_OK") if _queue.is_empty() else tr(&"LEVEL_UP_NEXT")


## Catalog objects and brushes that open exactly at [param level].
static func opened_at(level: int) -> Array[Resource]:
	var result: Array[Resource] = []
	for def in Database.all_placeables():
		if def.is_catalog_item() and def.unlock_level == level:
			result.append(def)
	for b in Database.terrain_brushes():
		if b.unlock_level == level:
			result.append(b)
	return result
