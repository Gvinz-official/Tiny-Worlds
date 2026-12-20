extends Node
## User settings: stored in user://settings.cfg, shared by all save slots.
##
## Values are validated on every write, so the rest of the game can trust them.
## [method load_from] / [method save_to] are pure data operations (safe in
## tests); [method apply_all] pushes values to the engine.

const SETTINGS_PATH := "user://settings.cfg"
const SECTION := "settings"

enum WindowMode { WINDOWED, FULLSCREEN, BORDERLESS }

const BASE_SIZE := Vector2i(640, 360)
const MIN_SCALE := 1
const MAX_SCALE := 6
const FPS_LIMITS: Array[int] = [0, 30, 60, 120, 144]
const SUPPORTED_LOCALES: Array[String] = ["ru", "en", "de", "es", "pt_BR", "zh_CN", "ja"]
## Each language named in itself, in the order of SUPPORTED_LOCALES.
const LANGUAGE_NAMES: Array[String] = ["Русский", "English", "Deutsch", "Español", "Português (BR)", "简体中文", "日本語"]

const DEFAULTS := {
	&"window_mode": WindowMode.WINDOWED,
	&"window_scale": 2,
	&"vsync": true,
	&"fps_limit": 60,
	&"volume_master": 0.8,
	&"volume_music": 0.7,
	&"volume_sfx": 0.8,
	&"volume_ambience": 0.6,
	&"locale": "",          # "" = pick from the OS language on first launch
	&"text_speed": 1.0,     # spirit dialogue speed multiplier
	&"show_hints": true,
	&"confirm_delete": true,
}

const _VOLUME_BUSES := {
	&"volume_master": &"Master",
	&"volume_music": &"Music",
	&"volume_sfx": &"SFX",
	&"volume_ambience": &"Ambience",
}

## Actions the player may put on another key (the first key of each; extra
## keys such as the arrows stay). Moving keys also move the build camera.
const REBINDABLE: Array[StringName] = [&"move_up", &"move_down", &"move_left", &"move_right",
	&"run", &"interact", &"toggle_build_mode", &"inventory", &"album", &"quests",
	&"build_rotate", &"build_delete"]
const LINKED := {&"move_up": &"cam_up", &"move_down": &"cam_down",
	&"move_left": &"cam_left", &"move_right": &"cam_right"}
const KEYS_SECTION := "keys"
const MAIN_FONT := "res://assets/fonts/fusion-pixel-12.ttf"
const CJK_FONTS: Array[String] = ["res://assets/fonts/fusion-pixel-12-zh.ttf", "res://assets/fonts/fusion-pixel-12-ja.ttf"]

var _values: Dictionary = DEFAULTS.duplicate()
## action -> physical keycode chosen by the player (only changed ones).
var _keys: Dictionary = {}
## action -> physical keycode from the project (captured on start).
var _default_keys: Dictionary = {}
## action -> the player's key currently in the InputMap.
var _in_map: Dictionary = {}


func _ready() -> void:
	for action in REBINDABLE:
		_default_keys[action] = _first_key(action)
	load_from(SETTINGS_PATH)
	if String(_values[&"locale"]).is_empty():
		_values[&"locale"] = detect_os_locale()
	apply_all()


## Returns the current value for [param key], or null for unknown keys.
func get_value(key: StringName) -> Variant:
	if not _values.has(key):
		push_error("Settings: unknown key '%s'" % key)
		return null
	return _values[key]


## Validates and stores [param value]. Returns false if the key is unknown.
## Applies the change to the engine and emits [signal Events.setting_changed].
func set_value(key: StringName, value: Variant, apply: bool = true) -> bool:
	if not DEFAULTS.has(key):
		push_error("Settings: unknown key '%s'" % key)
		return false
	var clean: Variant = sanitize(key, value)
	if _values[key] == clean:
		return true
	_values[key] = clean
	if apply:
		_apply_key(key)
		Events.setting_changed.emit(key, clean)
	return true


func reset_to_defaults() -> void:
	_values = DEFAULTS.duplicate()
	_values[&"locale"] = detect_os_locale()


## Coerces [param value] into the valid range/type for [param key].
## Falls back to the default when the type is unusable.
static func sanitize(key: StringName, value: Variant) -> Variant:
	var fallback: Variant = DEFAULTS[key]
	match key:
		&"window_mode":
			var mode := _to_int(value, fallback)
			return mode if mode in WindowMode.values() else fallback
		&"window_scale":
			return clampi(_to_int(value, fallback), MIN_SCALE, MAX_SCALE)
		&"fps_limit":
			var fps := _to_int(value, fallback)
			return fps if fps in FPS_LIMITS else fallback
		&"vsync", &"show_hints", &"confirm_delete":
			return value if value is bool else fallback
		&"volume_master", &"volume_music", &"volume_sfx", &"volume_ambience":
			return clampf(_to_float(value, fallback), 0.0, 1.0)
		&"text_speed":
			return clampf(_to_float(value, fallback), 0.5, 3.0)
		&"locale":
			var loc := str(value) if value is String else ""
			return loc if loc in SUPPORTED_LOCALES else ""
	return fallback


## Loads values from [param path]. Missing or invalid entries keep defaults.
## Returns false if the file exists but could not be parsed.
func load_from(path: String) -> bool:
	_values = DEFAULTS.duplicate()
	_keys = {}
	if not FileAccess.file_exists(path):
		return true
	var cfg := ConfigFile.new()
	var err := cfg.load(path)
	if err != OK:
		push_warning("Settings: could not read %s (error %d), using defaults" % [path, err])
		return false
	for key: StringName in DEFAULTS:
		if cfg.has_section_key(SECTION, key):
			_values[key] = sanitize(key, cfg.get_value(SECTION, key))
	for action in REBINDABLE:
		var code: Variant = cfg.get_value(KEYS_SECTION, action, 0)
		if code is int and code > 0:
			_keys[action] = code
	_drop_duplicate_keys()
	return true


func save_to(path: String = SETTINGS_PATH) -> bool:
	var cfg := ConfigFile.new()
	for key: StringName in _values:
		cfg.set_value(SECTION, key, _values[key])
	for action: StringName in _keys:
		cfg.set_value(KEYS_SECTION, action, _keys[action])
	var err := cfg.save(path)
	if err != OK:
		push_error("Settings: could not write %s (error %d)" % [path, err])
		return false
	return true


func apply_all() -> void:
	for key: StringName in _values:
		_apply_key(key)
	apply_keys()


## The physical keycode [param action] is on now.
func key_for(action: StringName) -> int:
	return int(_keys.get(action, _default_keys.get(action, 0)))


## Puts [param action] on [param keycode]. If another action had that key,
## the two swap. Returns the action that moved, or &"" .
func rebind(action: StringName, keycode: int) -> StringName:
	if not REBINDABLE.has(action) or keycode <= 0:
		return &""
	var old := key_for(action)
	var swapped: StringName = &""
	for other in REBINDABLE:
		if other != action and key_for(other) == keycode:
			_set_key(other, old)
			swapped = other
	_set_key(action, keycode)
	apply_keys()
	return swapped


func reset_keys() -> void:
	_keys = {}
	apply_keys()


## Writes the chosen keys into the InputMap.
func apply_keys() -> void:
	for action in REBINDABLE:
		_put_first_key(action, key_for(action))
		if LINKED.has(action):
			_put_first_key(LINKED[action], key_for(action))


func _set_key(action: StringName, keycode: int) -> void:
	if keycode == int(_default_keys.get(action, 0)):
		_keys.erase(action)
	else:
		_keys[action] = keycode


## Two actions on one key (a hand-edited file): the later one goes back to default.
func _drop_duplicate_keys() -> void:
	var used := {}
	for action in REBINDABLE:
		var code := key_for(action)
		if used.has(code):
			_keys.erase(action)
		used[key_for(action)] = true


static func _first_key(action: StringName) -> int:
	if not InputMap.has_action(action):
		return 0
	for e in InputMap.action_get_events(action):
		if e is InputEventKey:
			return int((e as InputEventKey).physical_keycode)
	return 0


## Swaps the player's key of [param action] (the one put there last time,
## at first the project's) for [param keycode]; other events stay.
func _put_first_key(action: StringName, keycode: int) -> void:
	if keycode <= 0 or not InputMap.has_action(action):
		return
	var current := int(_in_map.get(action, _first_key(action)))
	if current == keycode:
		return
	for e in InputMap.action_get_events(action):
		if e is InputEventKey and int((e as InputEventKey).physical_keycode) == current:
			InputMap.action_erase_event(action, e)
			break
	_in_map[action] = keycode
	var fresh := InputEventKey.new()
	fresh.physical_keycode = keycode as Key
	InputMap.action_add_event(action, fresh)


static func detect_os_locale() -> String:
	return match_locale(OS.get_locale())


## The supported locale for an OS one such as "pt_PT" or "zh_TW" ("en" if none).
static func match_locale(os_locale: String) -> String:
	if os_locale in SUPPORTED_LOCALES:
		return os_locale
	var lang := os_locale.get_slice("_", 0).get_slice("-", 0)
	for loc in SUPPORTED_LOCALES:
		if loc.get_slice("_", 0) == lang:
			return loc
	return "en"


## Index of the current locale in SUPPORTED_LOCALES.
static func locale_index() -> int:
	return maxi(0, SUPPORTED_LOCALES.find(match_locale(TranslationServer.get_locale())))


func _apply_key(key: StringName) -> void:
	match key:
		&"window_mode", &"window_scale":
			_apply_window()
		&"vsync":
			var mode := DisplayServer.VSYNC_ENABLED if _values[&"vsync"] else DisplayServer.VSYNC_DISABLED
			DisplayServer.window_set_vsync_mode(mode)
		&"fps_limit":
			Engine.max_fps = _values[&"fps_limit"]
		&"locale":
			var loc: String = _values[&"locale"]
			if loc.is_empty():
				loc = detect_os_locale()
			TranslationServer.set_locale(loc)
			apply_font_fallbacks(loc)
			Events.locale_changed.emit(loc)
		_:
			if _VOLUME_BUSES.has(key):
				_apply_volume(_VOLUME_BUSES[key], _values[key])


## The pixel font has Latin and Cyrillic only; Chinese and Japanese glyphs
## come from fallback fonts (same family and size). The current language's
## font goes first, since some characters look different in the two.
static func apply_font_fallbacks(loc: String) -> void:
	var main := load(MAIN_FONT) as FontFile
	if main == null:
		return
	var zh := load(CJK_FONTS[0]) as Font
	var ja := load(CJK_FONTS[1]) as Font
	var fallbacks: Array[Font] = []
	for f: Font in ([ja, zh] if loc.begins_with("ja") else [zh, ja]):
		if f:
			fallbacks.append(f)
	main.fallbacks = fallbacks


func _apply_window() -> void:
	if DisplayServer.get_name() == "headless":
		return
	if OS.has_feature("mobile"):
		# A phone has one screen: always full (immersive: no status or
		# navigation bars), and the picture scales to fill it. Whole-number
		# scaling would drop to x1 whenever a bar or a notch takes a few
		# pixels of height, leaving a small box in the middle.
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		get_tree().root.content_scale_stretch = Window.CONTENT_SCALE_STRETCH_FRACTIONAL
		return
	match _values[&"window_mode"]:
		WindowMode.FULLSCREEN:
			DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, false)
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		WindowMode.BORDERLESS:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)
			_fit_window_to_screen(true)
		_:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, false)
			_fit_window_to_screen(false)


## Sizes the window to an integer multiple of the base resolution that fits
## the current screen, then centres it.
func _fit_window_to_screen(fill_screen: bool) -> void:
	var screen := DisplayServer.window_get_current_screen()
	var usable := DisplayServer.screen_get_usable_rect(screen)
	var max_fit := maxi(1, mini(usable.size.x / BASE_SIZE.x, usable.size.y / BASE_SIZE.y))
	var scale: int = max_fit if fill_screen else mini(_values[&"window_scale"], max_fit)
	var size := BASE_SIZE * scale
	DisplayServer.window_set_size(size)
	DisplayServer.window_set_position(usable.position + (usable.size - size) / 2)


static func _apply_volume(bus_name: StringName, linear: float) -> void:
	var idx := AudioServer.get_bus_index(bus_name)
	if idx < 0:
		push_error("Settings: audio bus '%s' missing" % bus_name)
		return
	AudioServer.set_bus_mute(idx, linear <= 0.0)
	AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(linear, 0.0001)))


static func _to_int(value: Variant, fallback: Variant) -> int:
	if value is int:
		return value
	if value is float:
		return roundi(value)
	return fallback


static func _to_float(value: Variant, fallback: Variant) -> float:
	if value is float or value is int:
		return float(value)
	return fallback
