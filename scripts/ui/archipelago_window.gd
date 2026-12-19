class_name ArchipelagoWindow
extends CanvasLayer
## The archipelago: every island of this save with its level, a button to
## sail to each, and founding a new one (from best level 6, for leaves).
## Stars (islands at the top level) raise passive income on all islands.

signal travel_requested(index: int)
signal found_requested(island_name: String)

const WIDTH := 260.0

## () -> Dictionary: the archipelago (Archipelago.of shape).
var source: Callable
var _rows: VBoxContainer
var _list: VBoxContainer
var _stars: Label
var _found_info: Label
var _name_edit: LineEdit
var _found: Button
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
	_close.grab_focus()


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
	var arch: Dictionary = source.call() if source.is_valid() else Archipelago.of({})
	for child in _list.get_children():
		child.queue_free()
	var islands := Archipelago.summaries(arch, GameSession.island_meta())
	for i in islands.size():
		var info: Dictionary = islands[i]
		var row := HBoxContainer.new()
		row.add_theme_constant_override(&"separation", 6)
		var name := str(info["name"])
		if name.is_empty():
			name = tr(&"ARCH_UNNAMED") % (i + 1)
		var label := _label(&"")
		label.text = tr(&"ARCH_ISLAND") % [name, int(info["level"])]
		label.custom_minimum_size = Vector2.ZERO
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(label)
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		if bool(info["current"]):
			b.text = tr(&"ARCH_HERE")
			b.disabled = true
		else:
			b.text = tr(&"ARCH_SAIL")
			b.pressed.connect(func() -> void:
				close()
				travel_requested.emit(i))
		row.add_child(b)
		_list.add_child(row)
	_stars.text = tr(&"ARCH_STARS") % [GameSession.archipelago_stars, roundi(GameSession.archipelago_stars * 10.0)]
	var price := Archipelago.found_price(arch)
	var open_now := GameSession.best_level >= Archipelago.FOUND_LEVEL
	if price < 0:
		_found_info.text = tr(&"ARCH_FULL")
	elif not open_now:
		_found_info.text = tr(&"ARCH_FOUND_LOCKED") % Archipelago.FOUND_LEVEL
	else:
		_found_info.text = tr(&"ARCH_FOUND_PRICE") % price
	var can := price >= 0 and open_now and GameSession.wallet.amount(&"leaves") >= price
	_found.disabled = not can
	_name_edit.visible = price >= 0 and open_now
	_found.visible = price >= 0


func _on_found() -> void:
	var n := Creature.clean_name(_name_edit.text)
	_name_edit.text = ""
	close()
	found_requested.emit(n)


func _build() -> void:
	var dim := ColorRect.new()
	dim.color = Color(GoalsWindow.DIM, 0.45)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	center.add_child(panel)
	_rows = VBoxContainer.new()
	_rows.add_theme_constant_override(&"separation", 5)
	_rows.custom_minimum_size = Vector2(WIDTH, 0)
	panel.add_child(_rows)
	var title := _label(&"ARCH_TITLE")
	title.theme_type_variation = &"TitleLabel"
	title.autowrap_mode = TextServer.AUTOWRAP_OFF
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_rows.add_child(title)
	_rows.add_child(_label(&"ARCH_INTRO"))
	_list = VBoxContainer.new()
	_list.add_theme_constant_override(&"separation", 3)
	_rows.add_child(_list)
	_stars = _label(&"")
	_rows.add_child(_stars)
	_found_info = _label(&"")
	_rows.add_child(_found_info)
	_name_edit = LineEdit.new()
	_name_edit.max_length = Creature.NAME_MAX
	_name_edit.placeholder_text = tr(&"ARCH_NAME_HINT")
	_rows.add_child(_name_edit)
	_found = Button.new()
	_found.text = &"ARCH_FOUND"
	_found.pressed.connect(_on_found)
	_rows.add_child(_found)
	_close = Button.new()
	_close.text = &"ARCH_CLOSE"
	_close.pressed.connect(close)
	_rows.add_child(_close)


func _label(key: StringName) -> Label:
	var l := Label.new()
	l.text = key
	l.theme_type_variation = &"PanelLabel"
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(WIDTH, 0)
	return l
