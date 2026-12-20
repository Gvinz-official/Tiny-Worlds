class_name PauseMenu
extends CanvasLayer
## Esc menu in the island: continue, save, save & exit to the title, save &
## quit the game. Pauses the world while open.

signal wardrobe_requested()
signal archipelago_requested()
signal sky_map_requested()

const TITLE_SCENE := "res://scenes/main/boot.tscn"

@onready var _continue: Button = %Continue
@onready var _save: Button = %Save
@onready var _to_title: Button = %ToTitle
@onready var _quit: Button = %Quit
@onready var _status: Label = %Status

var settings := SettingsWindow.new()


func _ready() -> void:
	add_to_group(&"ui_window")
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_continue.pressed.connect(close)
	_save.pressed.connect(_on_save)
	_to_title.pressed.connect(func() -> void: SaveManager.leave_to_title(TITLE_SCENE))
	_quit.pressed.connect(SaveManager.quit_game)
	_quit.visible = not Touch.mobile
	# Wardrobe and settings sit after "Save".
	var rows := _save.get_parent()
	var wardrobe := Button.new()
	wardrobe.text = &"PAUSE_WARDROBE"
	wardrobe.pressed.connect(func() -> void:
		close()
		wardrobe_requested.emit())
	rows.add_child(wardrobe)
	rows.move_child(wardrobe, _save.get_index() + 1)
	var settings_button := Button.new()
	settings_button.text = &"PAUSE_SETTINGS"
	settings_button.pressed.connect(func() -> void:
		visible = false
		settings.open())
	rows.add_child(settings_button)
	rows.move_child(settings_button, wardrobe.get_index() + 1)
	var sea := Button.new()
	sea.text = &"PAUSE_ARCHIPELAGO"
	sea.pressed.connect(func() -> void:
		close()
		archipelago_requested.emit())
	rows.add_child(sea)
	rows.move_child(sea, wardrobe.get_index())
	var sky := Button.new()
	sky.text = &"PAUSE_SKY_MAP"
	sky.pressed.connect(func() -> void:
		close()
		sky_map_requested.emit())
	rows.add_child(sky)
	rows.move_child(sky, sea.get_index() + 1)
	add_child(settings)
	settings.closed.connect(func() -> void:
		visible = true
		get_tree().paused = true
		_continue.grab_focus())


func open() -> void:
	Audio.sfx(&"ui_open")
	visible = true
	get_tree().paused = true
	_status.text = _slot_text()
	_continue.grab_focus()


func close() -> void:
	visible = false
	get_tree().paused = false


func is_open() -> bool:
	return visible


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed(&"ui_cancel"):
		close()
		get_viewport().set_input_as_handled()


func _on_save() -> void:
	var err := SaveManager.save_now()
	_status.text = tr(&"SAVE_DONE") if err == OK else tr(&"SAVE_FAILED")


func _slot_text() -> String:
	if SaveManager.current_slot == 0:
		return tr(&"PAUSE_NO_SLOT")
	return tr(&"PAUSE_SLOT") % SaveManager.current_slot
