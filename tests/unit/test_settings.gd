extends TestCase

const SettingsScript := preload("res://scripts/autoload/settings.gd")
const TMP_PATH := "user://test_settings.cfg"

var settings: Node


func before_each() -> void:
	settings = SettingsScript.new()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TMP_PATH))


func after_each() -> void:
	settings.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TMP_PATH))


func test_defaults_when_file_missing() -> void:
	assert_true(settings.load_from(TMP_PATH))
	assert_eq(settings.get_value(&"window_scale"), 2)
	assert_eq(settings.get_value(&"vsync"), true)


func test_sanitize_clamps_and_rejects() -> void:
	assert_eq(SettingsScript.sanitize(&"window_scale", 99), SettingsScript.MAX_SCALE)
	assert_eq(SettingsScript.sanitize(&"window_scale", 0), SettingsScript.MIN_SCALE)
	assert_eq(SettingsScript.sanitize(&"window_scale", 3.4), 3)
	assert_eq(SettingsScript.sanitize(&"volume_music", 1.7), 1.0)
	assert_eq(SettingsScript.sanitize(&"volume_music", -2), 0.0)
	assert_eq(SettingsScript.sanitize(&"volume_music", "loud"), 0.7)
	assert_eq(SettingsScript.sanitize(&"fps_limit", 75), 60, "not in allowed list")
	assert_eq(SettingsScript.sanitize(&"fps_limit", 144), 144)
	assert_eq(SettingsScript.sanitize(&"vsync", 1), true, "non-bool falls back to default")
	assert_eq(SettingsScript.sanitize(&"locale", "fr"), "")
	assert_eq(SettingsScript.sanitize(&"locale", "de"), "de")
	assert_eq(SettingsScript.match_locale("pt_PT"), "pt_BR")
	assert_eq(SettingsScript.match_locale("zh_TW"), "zh_CN")
	assert_eq(SettingsScript.match_locale("fr_FR"), "en")
	assert_eq(SettingsScript.sanitize(&"locale", "ru"), "ru")
	assert_eq(SettingsScript.sanitize(&"window_mode", 42), SettingsScript.WindowMode.WINDOWED)


func test_save_load_roundtrip() -> void:
	settings.set_value(&"window_scale", 4, false)
	settings.set_value(&"volume_sfx", 0.25, false)
	settings.set_value(&"locale", "en", false)
	settings.set_value(&"show_hints", false, false)
	assert_true(settings.save_to(TMP_PATH))

	var other: Node = SettingsScript.new()
	assert_true(other.load_from(TMP_PATH))
	assert_eq(other.get_value(&"window_scale"), 4)
	assert_almost_eq(other.get_value(&"volume_sfx"), 0.25)
	assert_eq(other.get_value(&"locale"), "en")
	assert_eq(other.get_value(&"show_hints"), false)
	other.free()


func test_corrupted_values_in_file_are_sanitized() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value(SettingsScript.SECTION, &"window_scale", "huge")
	cfg.set_value(SettingsScript.SECTION, &"volume_master", 5.0)
	cfg.set_value(SettingsScript.SECTION, &"unknown_key", 1)
	cfg.save(TMP_PATH)
	assert_true(settings.load_from(TMP_PATH))
	assert_eq(settings.get_value(&"window_scale"), 2)
	assert_eq(settings.get_value(&"volume_master"), 1.0)


func test_garbage_file_falls_back_to_defaults() -> void:
	var f := FileAccess.open(TMP_PATH, FileAccess.WRITE)
	f.store_string("this is [not a config = file")
	f.close()
	assert_false(settings.load_from(TMP_PATH))
	assert_eq(settings.get_value(&"window_scale"), 2)


func test_unknown_key_rejected() -> void:
	assert_false(settings.set_value(&"no_such_setting", 1, false))


func test_cjk_fallback_fonts_follow_the_language() -> void:
	SettingsScript.apply_font_fallbacks("ja")
	var main := load(SettingsScript.MAIN_FONT) as FontFile
	assert_eq(main.fallbacks.size(), 2)
	assert_eq(main.fallbacks[0].resource_path, SettingsScript.CJK_FONTS[1], "Japanese first")
	assert_true(main.fallbacks[0].has_char("葉".unicode_at(0)))
	SettingsScript.apply_font_fallbacks("zh_CN")
	assert_eq(main.fallbacks[0].resource_path, SettingsScript.CJK_FONTS[0], "Chinese first")
	assert_true(main.fallbacks[0].has_char("叶".unicode_at(0)))


func test_every_language_has_every_string() -> void:
	var rows := FileAccess.get_file_as_string("res://localization/translations.csv").split("\n")
	var head := rows[0].split(",")
	for loc in SettingsScript.SUPPORTED_LOCALES:
		assert_true(loc in head, "%s column" % loc)
