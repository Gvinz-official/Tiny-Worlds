extends Control
## Boot / title screen. For now it proves the foundation works: pixel-perfect
## scaling, the Cyrillic pixel font, localization and the art pipeline.
## It becomes the real main menu in milestone 12.

const BOB_AMPLITUDE := 2.0
const BOB_SPEED := 1.4

@onready var _island: TextureRect = %Island
@onready var _build_info: Label = %BuildInfo

var _island_base_y: float
var _time := 0.0


func _ready() -> void:
	_island_base_y = _island.position.y
	Events.locale_changed.connect(_on_locale_changed)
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


func _on_locale_changed(_locale: String) -> void:
	_refresh_texts()


func _refresh_texts() -> void:
	var version := str(ProjectSettings.get_setting("application/config/version", "0.0.0"))
	_build_info.text = tr(&"BOOT_BUILD_INFO") % version
