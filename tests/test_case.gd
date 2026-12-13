class_name TestCase
extends RefCounted
## Base class for headless unit tests. Every method named test_* is a test.
## Optional hooks: before_each() / after_each().

var failures: Array[String] = []
var _current_test := ""


func begin(test_name: String) -> void:
	_current_test = test_name


func assert_true(condition: bool, message: String = "") -> void:
	if not condition:
		_fail("expected true. %s" % message)


func assert_false(condition: bool, message: String = "") -> void:
	if condition:
		_fail("expected false. %s" % message)


func assert_eq(actual: Variant, expected: Variant, message: String = "") -> void:
	if typeof(actual) != typeof(expected) or actual != expected:
		_fail("expected %s (%s), got %s (%s). %s" % [
			var_to_str(expected), type_string(typeof(expected)),
			var_to_str(actual), type_string(typeof(actual)), message])


func assert_almost_eq(actual: float, expected: float, eps: float = 0.0001, message: String = "") -> void:
	if absf(actual - expected) > eps:
		_fail("expected %f ± %f, got %f. %s" % [expected, eps, actual, message])


func _fail(text: String) -> void:
	failures.append("%s: %s" % [_current_test, text])
