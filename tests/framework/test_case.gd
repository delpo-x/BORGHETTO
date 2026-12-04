extends RefCounted
## Base class for tests. The runner creates a fresh instance for every
## method whose name starts with "test_", calls before_each(), then the
## method, then reads `failures`. No external dependencies (GDD §14.1.9).

var failures: PackedStringArray = PackedStringArray()


func before_each() -> void:
	pass


func fail(msg: String) -> void:
	failures.append(msg)


func assert_true(cond: bool, msg: String = "") -> void:
	if not cond:
		fail("atteso vero" + _suffix(msg))


func assert_false(cond: bool, msg: String = "") -> void:
	if cond:
		fail("atteso falso" + _suffix(msg))


func assert_eq(actual: Variant, expected: Variant, msg: String = "") -> void:
	if not _equal(actual, expected):
		fail("atteso %s, ottenuto %s%s" % [var_to_str(expected), var_to_str(actual), _suffix(msg)])


func assert_ne(actual: Variant, unexpected: Variant, msg: String = "") -> void:
	if _equal(actual, unexpected):
		fail("valore non atteso %s%s" % [var_to_str(actual), _suffix(msg)])


func assert_near(actual: float, expected: float, epsilon: float = 0.0001, msg: String = "") -> void:
	if absf(actual - expected) > epsilon:
		fail("atteso %f ± %f, ottenuto %f%s" % [expected, epsilon, actual, _suffix(msg)])


func assert_contains_text(haystack: PackedStringArray, needle: String, msg: String = "") -> void:
	for s in haystack:
		if needle in s:
			return
	fail("nessuna voce contiene '%s' in %s%s" % [needle, str(haystack), _suffix(msg)])


static func _equal(a: Variant, b: Variant) -> bool:
	var na := typeof(a) == TYPE_INT or typeof(a) == TYPE_FLOAT
	var nb := typeof(b) == TYPE_INT or typeof(b) == TYPE_FLOAT
	if na and nb:
		return is_equal_approx(float(a), float(b))
	if typeof(a) != typeof(b):
		return false
	return a == b


static func _suffix(msg: String) -> String:
	return "" if msg.is_empty() else " — " + msg
