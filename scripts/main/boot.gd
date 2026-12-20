extends Control
## Main menu: play (slot choice, then the character editor for a new
## island), settings, credits, a link to support the project, quit. The
## living backdrop (MenuBackdrop) floats the island on the left; the title
## waves letter by letter and the wooden menu board slides in on the right.

const WORLD_SCENE := "res://scenes/world/island_world.tscn"
## The author's DonationAlerts page. Empty = not set up yet (the button says so).
const DONATE_URL := "https://www.donationalerts.com/r/gvinz"
const AUTHOR := "Gvinz"

## Quick clicks on the version label that open the hidden developer field.
const SECRET_CLICKS := 7
const SECRET_WINDOW := 3.0

const PANEL_POS := Vector2(372, 116)
const PANEL_WIDTH := 196
const FADE_IN := 0.6
const FADE_OUT := 0.45

@onready var _build_info: Label = %BuildInfo
@onready var _slots: SlotMenu = %SlotMenu

var _panel: PanelContainer
var _menu: VBoxContainer
var _message: Label
var _logo := MenuLogo.new()
var _fade := ColorRect.new()
var _leaving := false
var _editor := CharacterEditor.new()
var _settings := SettingsWindow.new()
var _credits := CreditsWindow.new()
var _pending_slot := 0
var _continue_slot := 0
var _continue_info: Label
var _pointer := TextureRect.new()
var _hovered: Button
var _clicks: Array[float] = []
var _secret: LineEdit


func _ready() -> void:
	# The L key hint means nothing on a touch screen (language is in Settings).
	$LanguageHint.visible = not Touch.enabled
	Audio.play_music(&"day")
	Audio.play_ambience(&"")
	Events.locale_changed.connect(_on_locale_changed)
	_slots.slot_chosen.connect(_on_slot_chosen)
	_slots.closed.connect(_show_menu)
	_logo.position = Vector2(PANEL_POS.x - 72, 22)
	_logo.size = Vector2(PANEL_WIDTH + 144, 80)
	add_child(_logo)
	move_child(_logo, _slots.get_index())
	_build_menu()
	add_child(_editor)
	_editor.finished.connect(_on_editor_finished)
	_editor.cancelled.connect(func() -> void: _slots.open())
	add_child(_settings)
	_settings.closed.connect(_show_menu)
	add_child(_credits)
	_make_secret_field()
	_refresh_texts()
	_make_fade()
	_intro()


## Opening: fade from dark, the title drops in, the menu board slides in.
func _intro() -> void:
	var tw := create_tween().set_parallel()
	tw.tween_property(_fade, "color:a", 0.0, FADE_IN)
	var logo_to := _logo.position
	_logo.position.y = -90
	tw.tween_property(_logo, "position", logo_to, 0.7).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).set_delay(0.15)
	_panel.position.x = 660
	tw.tween_property(_panel, "position:x", PANEL_POS.x, 0.55).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT).set_delay(0.3)


func _make_fade() -> void:
	_fade.color = Color(Palette.UI_DARK, 1.0)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_fade)


func _show_menu() -> void:
	_panel.visible = true
	_panel.position.x = 660
	create_tween().tween_property(_panel, "position:x", PANEL_POS.x, 0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _hide_menu() -> void:
	_panel.visible = false


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"toggle_language") and _panel.visible:
		var locales := Settings.SUPPORTED_LOCALES
		var next := locales[(Settings.locale_index() + 1) % locales.size()]
		Settings.set_value(&"locale", next)
		Settings.save_to()
		get_viewport().set_input_as_handled()


func _build_menu() -> void:
	_panel = PanelContainer.new()
	_panel.position = PANEL_POS
	_panel.custom_minimum_size = Vector2(PANEL_WIDTH, 0)
	add_child(_panel)
	move_child(_panel, _slots.get_index())
	_menu = VBoxContainer.new()
	_menu.add_theme_constant_override(&"separation", 4)
	_panel.add_child(_menu)
	# "Continue" jumps straight into the most recently saved island.
	_continue_slot = latest_slot()
	var entries: Array = [[&"MENU_PLAY", _on_play, "pointer"], [&"MENU_SETTINGS", _on_settings, "gear"],
			[&"MENU_CREDITS", _on_credits, "scroll"], [&"MENU_SUPPORT", _on_support, "heart"],
			[&"MENU_QUIT", _on_quit, "door"]]
	if Touch.mobile:
		entries.pop_back()          # phone apps are not quit from a menu
	if _continue_slot > 0:
		entries.push_front([&"MENU_CONTINUE", _on_continue, "play"])
	for entry: Array in entries:
		var b := Button.new()
		b.text = entry[0]
		b.custom_minimum_size = Vector2(0, 22)
		b.focus_mode = Control.FOCUS_ALL
		b.icon = load(UiSkin.ICON_DIR + String(entry[2]) + ".png")
		b.expand_icon = false
		b.pressed.connect(entry[1])
		b.mouse_entered.connect(_point_at.bind(b))
		b.focus_entered.connect(_point_at.bind(b))
		_menu.add_child(b)
	var first := _menu.get_child(0) as Button
	first.custom_minimum_size.y = 28
	first.add_theme_font_size_override(&"font_size", 24)
	if _continue_slot > 0:
		_panel.position.y = PANEL_POS.y - 10     # one more row: sit a bit higher
		_continue_info = Label.new()
		_continue_info.theme_type_variation = &"PanelLabel"
		_continue_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_continue_info.add_theme_color_override(&"font_color", Palette.UI_SECONDARY)
		_menu.add_child(_continue_info)
		_menu.move_child(_continue_info, 1)
	# A little leaf points at the button under the mouse / focus.
	_pointer.texture = load(UiSkin.ICON_DIR + "pointer.png")
	_pointer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pointer.visible = false
	add_child(_pointer)
	_message = Label.new()
	_message.theme_type_variation = &"PanelLabel"
	_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_message.visible = false
	_menu.add_child(_message)
	(_menu.get_child(0) as Button).grab_focus.call_deferred()


## Slot with the newest readable save, 0 when there is none.
static func latest_slot() -> int:
	var best := 0
	var best_time := -1
	for slot in range(1, SaveManager.SLOT_COUNT + 1):
		var info := SaveManager.slot_info(slot)
		if info.is_empty() or info.get("damaged", false):
			continue
		var t := int(info.get("saved_at_unix", 0))
		if t > best_time:
			best = slot
			best_time = t
	return best


func _point_at(b: Button) -> void:
	_hovered = b


func _process(_delta: float) -> void:
	if _hovered == null or not _panel.visible or not _hovered.is_visible_in_tree():
		_pointer.visible = false
		return
	_pointer.visible = true
	var r := _hovered.get_global_rect()
	var wobble := roundf(sin(Time.get_ticks_msec() / 160.0) * 1.5)
	_pointer.position = Vector2(r.position.x - 13 + wobble, roundf(r.get_center().y - 5))


func _on_continue() -> void:
	_start(_continue_slot)


func _on_play() -> void:
	_message.visible = false
	_hide_menu()
	_slots.open()


func _on_settings() -> void:
	_hide_menu()
	_settings.open()


func _on_credits() -> void:
	_credits.open(AUTHOR)


func _on_support() -> void:
	if DONATE_URL.is_empty():
		_message.text = tr(&"MENU_SUPPORT_SOON")
		_message.visible = true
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
		_leave_to_world()
	else:
		_slots.open()
		_slots.show_message(tr(&"SLOT_DAMAGED_HINT"))


## Fade to dark, then load the island (the world scene fades itself in).
func _leave_to_world() -> void:
	if _leaving:
		return
	_leaving = true
	_fade.mouse_filter = Control.MOUSE_FILTER_STOP
	move_child(_fade, get_child_count() - 1)
	var tw := create_tween()
	tw.tween_property(_fade, "color:a", 1.0, FADE_OUT)
	tw.tween_callback(func() -> void: get_tree().change_scene_to_file(WORLD_SCENE))


func _on_locale_changed(_locale: String) -> void:
	_refresh_texts()
	_logo.refresh()


func _refresh_texts() -> void:
	var version := str(ProjectSettings.get_setting("application/config/version", "0.0.0"))
	_build_info.text = tr(&"BOOT_BUILD_INFO") % version
	if _continue_info:
		var info := SaveManager.slot_info(_continue_slot)
		var s: Dictionary = info.get("summary", {}) if info.get("summary") is Dictionary else {}
		var nm := str(s.get("name", ""))
		if nm.is_empty():
			nm = tr(&"SLOT_NAME") % _continue_slot
		_continue_info.text = tr(&"MENU_CONTINUE_INFO") % [nm, int(s.get("day", 1))]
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
	var now := Time.get_ticks_msec() / 1000.0
	_clicks.append(now)
	_clicks = _clicks.filter(func(t: float) -> bool: return now - t <= SECRET_WINDOW)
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
