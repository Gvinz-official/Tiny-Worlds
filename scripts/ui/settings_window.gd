class_name SettingsWindow
extends CanvasLayer
## Settings (from the main menu and the pause menu): screen, sound, game and
## controls. Every change applies at once and is written to settings.cfg
## when the window closes. Controls: click an action, press a key; a key
## already in use swaps over.

signal closed()

const WIDTH := 420.0
const TABS: Array[StringName] = [&"screen", &"sound", &"game", &"controls"]


## The tabs shown: phones have no keys to rebind.
static func tabs() -> Array[StringName]:
	var list := TABS.duplicate()
	if Touch.mobile:
		list.erase(&"controls")
	return list

var _pages: Dictionary = {}     # tab -> Control
var _tab_buttons: Dictionary = {}
var _status: Label
var _waiting: StringName = &""  # action waiting for a key
var _key_buttons: Dictionary = {}
var _pause_owner := false
var _rows: VBoxContainer


func _ready() -> void:
	add_to_group(&"ui_window")
	layer = 19
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_build()
	Events.locale_changed.connect(func(_l: String) -> void: _rebuild())


func open() -> void:
	Audio.sfx(&"ui_open")
	visible = true
	_waiting = &""
	_status.text = ""
	_pause_owner = not get_tree().paused
	get_tree().paused = true
	_rebuild()
	show_tab(&"screen")


func close() -> void:
	if not visible:
		return
	visible = false
	Settings.save_to()
	if _pause_owner:
		get_tree().paused = false
	closed.emit()


func is_open() -> bool:
	return visible


func show_tab(tab: StringName) -> void:
	for t in tabs():
		(_pages[t] as Control).visible = t == tab
		(_tab_buttons[t] as Button).button_pressed = t == tab


func _input(event: InputEvent) -> void:
	if not visible or _waiting == &"":
		return
	if event is InputEventKey and event.pressed and not event.echo:
		get_viewport().set_input_as_handled()
		var key := event as InputEventKey
		if key.physical_keycode == KEY_ESCAPE:
			_waiting = &""
			_status.text = ""
		else:
			var moved := Settings.rebind(_waiting, int(key.physical_keycode))
			_status.text = tr(&"SET_KEY_SWAPPED") % tr(action_key(moved)) if moved != &"" else ""
			_waiting = &""
		_refresh_keys()


func _unhandled_input(event: InputEvent) -> void:
	if visible and _waiting == &"" and event.is_action_pressed(&"ui_cancel"):
		close()
		get_viewport().set_input_as_handled()


static func action_key(action: StringName) -> StringName:
	return StringName("ACTION_" + String(action).to_upper())


static func key_name(code: int) -> String:
	return OS.get_keycode_string(code as Key) if code > 0 else "-"


func _build() -> void:
	var dim := ColorRect.new()
	dim.color = Color(GoalsWindow.DIM, 0.55)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(WIDTH, 250)
	center.add_child(panel)
	_rows = VBoxContainer.new()
	_rows.add_theme_constant_override(&"separation", 4)
	panel.add_child(_rows)
	_rebuild()


## Builds the content again (texts depend on the language).
func _rebuild() -> void:
	var rows := _rows
	if rows == null:
		return
	var shown: StringName = &"screen"
	for t in tabs():
		if _pages.has(t) and (_pages[t] as Control).visible:
			shown = t
	for child in rows.get_children():
		rows.remove_child(child)
		child.queue_free()
	_pages.clear()
	_tab_buttons.clear()
	_key_buttons.clear()
	var header := HBoxContainer.new()
	header.add_theme_constant_override(&"separation", 4)
	rows.add_child(header)
	var title := _label(tr(&"SET_TITLE"))
	title.theme_type_variation = &"TitleLabel"
	title.autowrap_mode = TextServer.AUTOWRAP_OFF
	header.add_child(title)
	for t in tabs():
		var b := Button.new()
		b.text = tr(StringName("SET_TAB_" + String(t).to_upper()))
		b.toggle_mode = true
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(show_tab.bind(t))
		UiSkin.tab(b, {&"screen": "screen", &"sound": "sound", &"game": "gear", &"controls": "key"}[t])
		header.add_child(b)
		_tab_buttons[t] = b
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(spacer)
	var close_button := Button.new()
	close_button.text = tr(&"BAG_CLOSE")
	close_button.focus_mode = Control.FOCUS_NONE
	close_button.pressed.connect(close)
	header.add_child(close_button)
	_pages[&"screen"] = _screen_page()
	_pages[&"sound"] = _sound_page()
	_pages[&"game"] = _game_page()
	_pages[&"controls"] = _controls_page()
	for t in tabs():
		rows.add_child(_pages[t])
	_status = _label("")
	rows.add_child(_status)
	show_tab(shown)


func _grid() -> GridContainer:
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override(&"h_separation", 10)
	g.add_theme_constant_override(&"v_separation", 4)
	return g


func _label(text: String) -> Label:
	var l := Label.new()
	l.theme_type_variation = &"PanelLabel"
	l.text = text
	return l


func _row(g: GridContainer, key: StringName, control: Control) -> void:
	var l := _label(tr(key))
	l.custom_minimum_size = Vector2(170, 0)
	g.add_child(l)
	control.custom_minimum_size = Vector2(200, 0)
	g.add_child(control)


func _options(items: Array, selected: int, on_pick: Callable) -> OptionButton:
	var o := OptionButton.new()
	o.focus_mode = Control.FOCUS_NONE
	for text: String in items:
		o.add_item(text)
	o.select(selected)
	o.item_selected.connect(on_pick)
	return o


func _check(key: StringName) -> CheckButton:
	var c := CheckButton.new()
	c.focus_mode = Control.FOCUS_NONE
	c.button_pressed = bool(Settings.get_value(key))
	c.toggled.connect(func(on: bool) -> void: Settings.set_value(key, on))
	return c


func _slider(key: StringName, low: float, high: float, step: float) -> HSlider:
	var s := HSlider.new()
	s.focus_mode = Control.FOCUS_NONE
	s.min_value = low
	s.max_value = high
	s.step = step
	s.value = float(Settings.get_value(key))
	s.value_changed.connect(func(v: float) -> void: Settings.set_value(key, v))
	return s


func _screen_page() -> Control:
	var g := _grid()
	if Touch.mobile:
		# A phone has one window: only the frame-rate cap (battery) applies.
		_fps_row(g)
		return g
	var modes := [tr(&"SET_WINDOWED"), tr(&"SET_FULLSCREEN"), tr(&"SET_BORDERLESS")]
	_row(g, &"SET_WINDOW_MODE", _options(modes, int(Settings.get_value(&"window_mode")),
		func(i: int) -> void: Settings.set_value(&"window_mode", i)))
	var scales: Array = []
	for n in range(Settings.MIN_SCALE, Settings.MAX_SCALE + 1):
		scales.append("x%d" % n)
	_row(g, &"SET_SCALE", _options(scales, int(Settings.get_value(&"window_scale")) - Settings.MIN_SCALE,
		func(i: int) -> void: Settings.set_value(&"window_scale", i + Settings.MIN_SCALE)))
	_row(g, &"SET_VSYNC", _check(&"vsync"))
	_fps_row(g)
	return g


func _fps_row(g: GridContainer) -> void:
	var fps: Array = []
	for f in Settings.FPS_LIMITS:
		fps.append(tr(&"SET_FPS_NONE") if f == 0 else str(f))
	_row(g, &"SET_FPS", _options(fps, Settings.FPS_LIMITS.find(int(Settings.get_value(&"fps_limit"))),
		func(i: int) -> void: Settings.set_value(&"fps_limit", Settings.FPS_LIMITS[i])))


func _sound_page() -> Control:
	var g := _grid()
	for key: StringName in [&"volume_master", &"volume_music", &"volume_sfx", &"volume_ambience"]:
		_row(g, StringName("SET_" + String(key).to_upper()), _slider(key, 0.0, 1.0, 0.05))
	return g


func _game_page() -> Control:
	var g := _grid()
	_row(g, &"SET_LANGUAGE", _options(Array(Settings.LANGUAGE_NAMES), Settings.locale_index(),
		func(i: int) -> void: Settings.set_value(&"locale", Settings.SUPPORTED_LOCALES[i])))
	_row(g, &"SET_TEXT_SPEED", _slider(&"text_speed", 0.5, 3.0, 0.25))
	_row(g, &"SET_SHOW_HINTS", _check(&"show_hints"))
	_row(g, &"SET_CONFIRM_DELETE", _check(&"confirm_delete"))
	return g


func _controls_page() -> Control:
	var box := VBoxContainer.new()
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(WIDTH - 10, 170)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	var g := _grid()
	scroll.add_child(g)
	for action in Settings.REBINDABLE:
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(func() -> void:
			_waiting = action
			_status.text = tr(&"SET_PRESS_KEY")
			_refresh_keys())
		_key_buttons[action] = b
		_row(g, action_key(action), b)
	var reset := Button.new()
	reset.text = tr(&"SET_RESET_KEYS")
	reset.focus_mode = Control.FOCUS_NONE
	reset.pressed.connect(func() -> void:
		Settings.reset_keys()
		_refresh_keys())
	box.add_child(reset)
	var pad := Label.new()
	pad.theme_type_variation = &"PanelLabel"
	pad.text = tr(&"SET_GAMEPAD_HELP")
	pad.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	pad.custom_minimum_size = Vector2(260, 0)
	pad.modulate = Color(1, 1, 1, 0.8)
	box.add_child(pad)
	_refresh_keys()
	return box


func _refresh_keys() -> void:
	for action: StringName in _key_buttons:
		var b: Button = _key_buttons[action]
		b.text = "..." if action == _waiting else key_name(Settings.key_for(action))
