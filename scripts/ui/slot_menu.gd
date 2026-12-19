class_name SlotMenu
extends Control
## Choose one of the three islands: continue a saved one or start a new one
## in an empty slot. Deleting needs a second click within a few seconds.
## Becomes part of the real main menu in milestone 12.

signal slot_chosen(slot: int)
signal closed()

const CONFIRM_SECONDS := 3.0

@onready var _rows: VBoxContainer = %SlotRows
@onready var _back: Button = %Back
@onready var _message: Label = %Message

var _confirm_slot := 0
var _confirm_left := 0.0


func _ready() -> void:
	_back.pressed.connect(close)
	Events.locale_changed.connect(func(_l: String) -> void: refresh())
	visible = false


func open() -> void:
	visible = true
	_message.text = ""
	refresh()


func close() -> void:
	visible = false
	closed.emit()


func show_message(text: String) -> void:
	_message.text = text


func _process(delta: float) -> void:
	if _confirm_slot != 0:
		_confirm_left -= delta
		if _confirm_left <= 0.0:
			_confirm_slot = 0
			refresh()


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed(&"ui_cancel"):
		close()
		get_viewport().set_input_as_handled()


func refresh() -> void:
	for child in _rows.get_children():
		_rows.remove_child(child)
		child.queue_free()
	for slot in range(1, SaveManager.SLOT_COUNT + 1):
		var info := SaveManager.slot_info(slot)
		var row := HBoxContainer.new()
		row.add_theme_constant_override(&"separation", 4)
		var main := Button.new()
		main.custom_minimum_size = Vector2(300, 34)
		main.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		main.alignment = HORIZONTAL_ALIGNMENT_LEFT
		main.focus_mode = Control.FOCUS_NONE
		main.text = slot_text(slot, info)
		main.pressed.connect(_on_slot_pressed.bind(slot))
		row.add_child(main)
		if not info.is_empty():
			var del := Button.new()
			del.custom_minimum_size = Vector2(64, 34)
			del.focus_mode = Control.FOCUS_NONE
			del.text = tr(&"SLOT_DELETE_CONFIRM") if _confirm_slot == slot else tr(&"SLOT_DELETE")
			del.pressed.connect(_on_delete_pressed.bind(slot))
			row.add_child(del)
		_rows.add_child(row)


## Two-line description of a slot for its button.
static func slot_text(slot: int, info: Dictionary) -> String:
	var head := TranslationServer.translate(&"SLOT_NAME") % slot
	var island_name := str((info.get("summary", {}) as Dictionary).get("name", "")) if info.get("summary") is Dictionary else ""
	if not island_name.is_empty():
		head = TranslationServer.translate(&"SLOT_NAMED") % [island_name, slot]
	if info.is_empty():
		return "%s — %s\n%s" % [head, TranslationServer.translate(&"SLOT_EMPTY"),
			TranslationServer.translate(&"SLOT_NEW_GAME")]
	if info.get("damaged", false):
		return "%s — %s" % [head, TranslationServer.translate(&"SLOT_DAMAGED")]
	var s: Dictionary = info.get("summary", {})
	var line1 := TranslationServer.translate(&"SLOT_SUMMARY") % [
		int(s.get("day", 1)), int(s.get("plots", 0)), int(s.get("objects", 0))]
	var line2 := TranslationServer.translate(&"SLOT_PLAYED") % [
		format_playtime(float(s.get("playtime", 0.0))), format_date(int(info.get("saved_at_unix", 0)))]
	return "%s — %s\n%s" % [head, line1, line2]


static func format_playtime(seconds: float) -> String:
	var minutes := floori(seconds / 60.0)
	if minutes < 60:
		return TranslationServer.translate(&"TIME_MINUTES") % minutes
	return TranslationServer.translate(&"TIME_HOURS_MINUTES") % [floori(minutes / 60.0), minutes % 60]


## Local "DD.MM HH:MM".
static func format_date(unix: int) -> String:
	var bias := int(Time.get_time_zone_from_system().get("bias", 0)) * 60
	var d := Time.get_datetime_dict_from_unix_time(unix + bias)
	return "%02d.%02d %02d:%02d" % [d["day"], d["month"], d["hour"], d["minute"]]


func _on_slot_pressed(slot: int) -> void:
	var info := SaveManager.slot_info(slot)
	if info.get("damaged", false):
		show_message(tr(&"SLOT_DAMAGED_HINT"))
		return
	slot_chosen.emit(slot)


func _on_delete_pressed(slot: int) -> void:
	if _confirm_slot == slot:
		SaveManager.delete_slot(slot)
		_confirm_slot = 0
		show_message(tr(&"SLOT_DELETED") % slot)
	else:
		_confirm_slot = slot
		_confirm_left = CONFIRM_SECONDS
	refresh()
