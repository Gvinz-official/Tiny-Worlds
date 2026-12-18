extends Control
## Main menu: play (slot choice, then the character editor for a new
## island), settings, credits, a link to support the project, quit. The
## island floats on the left with little rocks drifting around it.

const WORLD_SCENE := "res://scenes/world/island_world.tscn"
## The author's DonationAlerts page. Empty = not set up yet (the button says so).
const DONATE_URL := ""
const AUTHOR := "Gvinz"

## Quick clicks on the version label that open the hidden developer field.
const SECRET_CLICKS := 7
const SECRET_WINDOW := 3.0

const BOB_AMPLITUDE := 2.0
const BOB_SPEED := 1.4
const ROCKS: Array[Texture2D] = [
	preload("res://assets/sprites/world/float_rock_0.png"),
	preload("res://assets/sprites/world/float_rock_1.png"),
]
const ROCK_SPOTS: Array[Vector2] = [Vector2(86, 150), Vector2(262, 128), Vector2(250, 220), Vector2(100, 236)]

@onready var _island: TextureRect = %Island
@onready var _build_info: Label = %BuildInfo
@onready var _slots: SlotMenu = %SlotMenu

var _island_base_y: float
var _time := 0.0
var _menu: VBoxContainer
var _message: Label
var _rocks: Array[TextureRect] = []
var _editor := CharacterEditor.new()
var _settings := SettingsWindow.new()
var _credits := CreditsWindow.new()
var _pending_slot := 0
var _clicks: Array[float] = []
var _secret: LineEdit


func _ready() -> void:
	_island_base_y = _island.position.y
	Audio.play_music(&"day")
	Audio.play_ambience(&"")
	Events.locale_changed.connect(_on_locale_changed)
	_slots.slot_chosen.connect(_on_slot_chosen)
	_slots.closed.connect(func() -> void: _menu.visible = true)
	for i in ROCK_SPOTS.size():
		var r := TextureRect.new()
		r.texture = ROCKS[i % ROCKS.size()]
		r.position = ROCK_SPOTS[i]
		add_child(r)
		move_child(r, _island.get_index())
		_rocks.append(r)
	_build_menu()
	add_child(_editor)
	_editor.finished.connect(_on_editor_finished)
	_editor.cancelled.connect(func() -> void: _slots.open())
	add_child(_settings)
	_settings.closed.connect(func() -> void: _menu.visible = true)
	add_child(_credits)
	_make_secret_field()
	_refresh_texts()


func _process(delta: float) -> void:
	_time += delta
	# Whole pixels only: the island floats without sub-pixel blur.
	_island.position.y = _island_base_y + roundf(sin(_time * BOB_SPEED) * BOB_AMPLITUDE)
	for i in _rocks.size():
		_rocks[i].position = ROCK_SPOTS[i] + Vector2(roundf(sin(_time * 0.3 + i) * 3.0), roundf(sin(_time * 0.9 + i * 1.7) * 2.0))


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"toggle_language") and _menu.visible:
		var next := "en" if TranslationServer.get_locale().begins_with("ru") else "ru"
		Settings.set_value(&"locale", next)
		Settings.save_to()
		get_viewport().set_input_as_handled()


func _build_menu() -> void:
	_menu = VBoxContainer.new()
	_menu.position = Vector2(352, 122)
	_menu.custom_minimum_size = Vector2(180, 0)
	_menu.add_theme_constant_override(&"separation", 5)
	add_child(_menu)
	move_child(_menu, _slots.get_index())
	for entry: Array in [[&"MENU_PLAY", _on_play], [&"MENU_SETTINGS", _on_settings],
			[&"MENU_CREDITS", _on_credits], [&"MENU_SUPPORT", _on_support], [&"MENU_QUIT", _on_quit]]:
		var b := Button.new()
		b.text = entry[0]
		b.custom_minimum_size = Vector2(180, 22)
		b.focus_mode = Control.FOCUS_ALL
		b.pressed.connect(entry[1])
		_menu.add_child(b)
	_message = Label.new()
	_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_message.custom_minimum_size = Vector2(180, 0)
	_menu.add_child(_message)
	(_menu.get_child(0) as Button).grab_focus.call_deferred()


func _on_play() -> void:
	_message.text = ""
	_menu.visible = false
	_slots.open()


func _on_settings() -> void:
	_menu.visible = false
	_settings.open()


func _on_credits() -> void:
	_credits.open(AUTHOR)


func _on_support() -> void:
	if DONATE_URL.is_empty():
		_message.text = tr(&"MENU_SUPPORT_SOON")
	else:
		OS.shell_open(DONATE_URL)


func _on_quit() -> void:
	get_tree().quit()


func _on_slot_chosen(slot: int) -> void:
	if SaveManager.slot_info(slot).is_empty():
		# A new island: first who lives there.
		_pending_slot = slot
		_slots.visible = false
		_editor.open(CharacterEditor.Mode.NEW)
		return
	_start(slot)


func _on_editor_finished(look: CharacterAppearance, island_name: String) -> void:
	SaveManager.new_island = {"appearance": look, "name": island_name}
	_start(_pending_slot)


func _start(slot: int) -> void:
	if SaveManager.start_game(slot):
		get_tree().change_scene_to_file(WORLD_SCENE)
	else:
		_slots.open()
		_slots.show_message(tr(&"SLOT_DAMAGED_HINT"))


func _on_locale_changed(_locale: String) -> void:
	_refresh_texts()


func _refresh_texts() -> void:
	var version := str(ProjectSettings.get_setting("application/config/version", "0.0.0"))
	_build_info.text = tr(&"BOOT_BUILD_INFO") % version
	if DevMode.unlocked:
		_build_info.text += " · dev"


# --- secret developer mode (see DevMode) --------------------------------------

func _make_secret_field() -> void:
	_build_info.mouse_filter = Control.MOUSE_FILTER_STOP
	_build_info.gui_input.connect(_on_build_info_input)
	_secret = LineEdit.new()
	_secret.secret = true
	_secret.visible = false
	_secret.position = Vector2(512, 316)
	_secret.custom_minimum_size = Vector2(120, 0)
	_secret.size = Vector2(120, 16)
	_secret.text_submitted.connect(_on_secret_submitted)
	_secret.focus_exited.connect(_hide_secret)
	_secret.gui_input.connect(func(event: InputEvent) -> void:
		if event.is_action_pressed(&"ui_cancel"):
			_hide_secret()
			_secret.accept_event())
	add_child(_secret)


func _on_build_info_input(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	if mb == null or not mb.pressed or mb.button_index != MOUSE_BUTTON_LEFT:
		return
	_clicks.append(_time)
	_clicks = _clicks.filter(func(t: float) -> bool: return _time - t <= SECRET_WINDOW)
	if _clicks.size() >= SECRET_CLICKS:
		_clicks.clear()
		_secret.text = ""
		_secret.visible = true
		_secret.grab_focus()


## Right or wrong, the field just closes: a wrong guess learns nothing.
func _on_secret_submitted(phrase: String) -> void:
	DevMode.try_unlock(phrase)
	_hide_secret()
	_refresh_texts()


func _hide_secret() -> void:
	_secret.text = ""
	_secret.visible = false
