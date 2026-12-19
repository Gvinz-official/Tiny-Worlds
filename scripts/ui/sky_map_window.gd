class_name SkyMapWindow
extends CanvasLayer
## The star map: far sky regions the island can fly to, each with its own
## sky, weather and creatures. Flying costs stardust.

signal fly_requested(region: StringName)

const WIDTH := 380.0
## The list scrolls past this height so the window always fits the screen.
const LIST_HEIGHT := 220.0

## () -> StringName: where the island is now.
var current: Callable
var _list: VBoxContainer
var _close: Button


func _ready() -> void:
	add_to_group(&"ui_window")
	layer = 16
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_build()


func open() -> void:
	Audio.sfx(&"ui_open")
	visible = true
	get_tree().paused = true
	refresh()


func close() -> void:
	visible = false
	get_tree().paused = false


func is_open() -> bool:
	return visible


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed(&"ui_cancel"):
		close()
		get_viewport().set_input_as_handled()


func refresh() -> void:
	var here: StringName = current.call() if current.is_valid() else SkyRegions.HOME
	for child in _list.get_children():
		child.queue_free()
	for r: Dictionary in SkyRegions.LIST:
		var id: StringName = r.id
		var box := VBoxContainer.new()
		box.add_theme_constant_override(&"separation", 0)
		var row := HBoxContainer.new()
		row.add_theme_constant_override(&"separation", 6)
		var title := _label(SkyRegions.name_key(id))
		title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(title)
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		var why := SkyRegions.refusal(id, here)
		if id == here:
			b.text = tr(&"REGION_HERE")
			b.disabled = true
		elif not SkyRegions.is_open(id):
			b.text = tr(&"REGION_LOCKED") % int(r.level)
			b.disabled = true
		else:
			b.text = tr(&"REGION_FLY") % SkyRegions.FLY_COST
			b.disabled = why != &""
			b.pressed.connect(func() -> void:
				close()
				fly_requested.emit(id))
		row.add_child(b)
		box.add_child(row)
		var desc := _label(StringName(String(SkyRegions.name_key(id)) + "_DESC"))
		desc.modulate = Color(1, 1, 1, 0.8)
		var species := SkyRegions.species_of(id)
		if not species.is_empty():
			var met := 0
			for s in species:
				met += 1 if GameSession.is_discovered(s.id) else 0
			desc.text = tr(desc.text) + " " + tr(&"REGION_SPECIES") % [met, species.size()]
		box.add_child(desc)
		_list.add_child(box)


func _build() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.35)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	center.add_child(panel)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override(&"separation", 6)
	rows.custom_minimum_size = Vector2(WIDTH, 0)
	panel.add_child(rows)
	var title := _label(&"SKY_MAP_TITLE")
	title.theme_type_variation = &"TitleLabel"
	rows.add_child(title)
	var intro := _label(&"SKY_MAP_INTRO")
	rows.add_child(intro)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size = Vector2(WIDTH, LIST_HEIGHT)
	rows.add_child(scroll)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override(&"separation", 6)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_list)
	_close = Button.new()
	_close.text = &"BAG_CLOSE"
	_close.pressed.connect(close)
	rows.add_child(_close)


func _label(key: StringName) -> Label:
	var l := Label.new()
	l.theme_type_variation = &"PanelLabel"
	l.text = key
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(WIDTH - 110, 0)
	return l
