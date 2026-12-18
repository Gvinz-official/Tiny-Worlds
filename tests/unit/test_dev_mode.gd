extends TestCase
## The secret developer mode: only the right phrase unlocks it, and the game
## hashes exactly like tools/dev/set_dev_phrase.py.

var _saved_expected := ""


func before_each() -> void:
	_saved_expected = DevMode.expected
	DevMode.unlocked = false


func after_each() -> void:
	DevMode.expected = _saved_expected
	DevMode.unlocked = false


func test_digest_matches_the_python_tool() -> void:
	# python3 -c "import set_dev_phrase as s; print(s.digest('test phrase 123'))"
	assert_eq(DevMode.digest("test phrase 123"),
		"4d8576d6fdc0a120e56506bafeb9685f030f4417b769b641582095715ea6aa24")
	assert_eq(DevMode.digest("  test phrase 123 "), DevMode.digest("test phrase 123"), "spaces around don't matter")


func test_only_the_right_phrase_unlocks() -> void:
	DevMode.expected = DevMode.digest("test phrase 123")
	assert_false(DevMode.try_unlock("test phrase 12"))
	assert_false(DevMode.try_unlock(""))
	assert_false(DevMode.unlocked)
	assert_true(DevMode.try_unlock("test phrase 123"))
	assert_true(DevMode.unlocked)
	assert_true(DevMode.enabled())


func test_no_phrase_set_means_no_unlock() -> void:
	DevMode.expected = ""
	assert_false(DevMode.try_unlock("anything at all"))
	assert_false(DevMode.unlocked)


func test_no_plain_phrase_in_the_game() -> void:
	var text := FileAccess.get_file_as_string("res://scripts/dev/dev_phrase.gd")
	var start := text.find('const HASH := "') + len('const HASH := "')
	var value := text.substr(start, text.find('"', start) - start)
	assert_true(value.is_empty() or (value.length() == 64 and value.is_valid_hex_number()),
		"only a digest (or nothing) is stored")
