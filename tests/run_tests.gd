extends SceneTree
## Headless test runner.
##   godot --headless --path . -s res://tests/run_tests.gd
## Runs every res://tests/unit/test_*.gd. Exit code 0 = all passed.

const TEST_DIR := "res://tests/unit"


func _initialize() -> void:
	# Wait one frame so autoloads are in the tree before tests run.
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func _run() -> void:
	var total := 0
	var failed := 0
	var files := DirAccess.get_files_at(TEST_DIR)
	files.sort()
	for file in files:
		if not (file.begins_with("test_") and file.ends_with(".gd")):
			continue
		var script := load(TEST_DIR.path_join(file)) as GDScript
		if script == null:
			printerr("FAIL  %s: could not load script" % file)
			failed += 1
			continue
		for method: Dictionary in script.get_script_method_list():
			var method_name: String = method["name"]
			if not method_name.begins_with("test_"):
				continue
			total += 1
			var case: TestCase = script.new()
			case.begin(method_name)
			if case.has_method(&"before_each"):
				case.call(&"before_each")
			case.call(method_name)
			if case.has_method(&"after_each"):
				case.call(&"after_each")
			if case.failures.is_empty():
				print("  ok  %s::%s" % [file, method_name])
			else:
				failed += 1
				for f in case.failures:
					printerr("FAIL  %s::%s" % [file, f])
	print("\n%d tests, %d failed" % [total, failed])
	quit(1 if failed > 0 or total == 0 else 0)
