extends Control
## Boot / title screen. Any key or click opens the slot menu; picking a slot
## loads that island (or starts a new one). It becomes the real main menu in
## milestone 12.

const WORLD_SCENE := "res://scenes/world/island_world.tscn"

const BOB_AMPLITUDE := 2.0
const BOB_SPEED := 1.4

@onready var _island: TextureRect = %Island
@onready var _build_info: Label = %BuildInfo
@onready var _slots: SlotMenu = %SlotMenu

var _island_base_y: float
var _time := 0.0


func _ready() -> void:
	_island_base_y = _island.position.y
	Events.locale_changed.connect(_on_locale_changed)
	_slots.slot_chosen.connect(_on_slot_chosen)
	_refresh_texts()


func _process(delta: float) -> void:
	_time += delta
	# Whole pixels only: the island floats without sub-pixel blur.
	_island.position.y = _island_base_y + roundf(sin(_time * BOB_SPEED) * BOB_AMPLITUDE)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"toggle_language"):
		var next := "en" if TranslationServer.get_locale().begins_with("ru") else "ru"
		Settings.set_value(&"locale", next)
		Settings.save_to()
		get_viewport().set_input_as_handled()
	elif not _slots.visible and _is_start_input(event):
		get_viewport().set_input_as_handled()
		_slots.open()


func _on_slot_chosen(slot: int) -> void:
	if SaveManager.start_game(slot):
		get_tree().change_scene_to_file(WORLD_SCENE)
	else:
		_slots.show_message(tr(&"SLOT_DAMAGED_HINT"))


func _is_start_input(event: InputEvent) -> bool:
	if event is InputEventKey:
		var key := event as InputEventKey
		return key.pressed and not key.echo
	if event is InputEventMouseButton:
		return (event as InputEventMouseButton).pressed
	return false


func _on_locale_changed(_locale: String) -> void:
	_refresh_texts()


func _refresh_texts() -> void:
	var version := str(ProjectSettings.get_setting("application/config/version", "0.0.0"))
	_build_info.text = tr(&"BOOT_BUILD_INFO") % version
