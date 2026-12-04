extends SceneTree
## Headless test runner.
##   godot --headless --path . -s res://tests/run_tests.gd
## Optional filter after "--": a substring of the test file name.
##   godot --headless --path . -s res://tests/run_tests.gd -- config
## Exit code 0 = all passed, 1 = at least one failure.
## Engine errors are caught by a Logger: a SCRIPT ERROR (parse or runtime,
## in a test or in the code it loads) while a test runs makes that test fail,
## and one before the first test fails the run. Plain engine errors that a
## test provokes on purpose (bad JSON, a missing file) are not counted.

const TEST_DIRS: PackedStringArray = ["res://tests/unit"]


class ErrorCatcher extends Logger:
	var script_errors := PackedStringArray()
	var _mutex := Mutex.new()

	func _log_error(_function: String, file: String, line: int, code: String, rationale: String,
			_editor_notify: bool, error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		if error_type != ERROR_TYPE_SCRIPT:
			return
		_mutex.lock()
		script_errors.append("%s:%d %s" % [file, line, rationale if not rationale.is_empty() else code])
		_mutex.unlock()

	func _log_message(_message: String, _error: bool) -> void:
		pass

	func take() -> PackedStringArray:
		_mutex.lock()
		var out := script_errors.duplicate()
		script_errors.clear()
		_mutex.unlock()
		return out


func _initialize() -> void:
	var filter := ""
	var user_args := OS.get_cmdline_user_args()
	if user_args.size() > 0:
		filter = user_args[0]
	var total := 0
	var failed := 0
	var catcher := ErrorCatcher.new()
	OS.add_logger(catcher)
	for path in _collect(filter):
		catcher.take()
		var script: GDScript = load(path)
		if script == null or not script.can_instantiate():
			print("  FAIL %s — impossibile caricare lo script" % path)
			total += 1
			failed += 1
			continue
		print(path)
		for method_name in _test_methods(script):
			total += 1
			var case: RefCounted = script.new()
			case.call("before_each")
			case.call(method_name)
			var failures: PackedStringArray = case.get("failures")
			for e in catcher.take():
				failures.append("SCRIPT ERROR " + e)
			if failures.is_empty():
				print("  ok   %s" % method_name)
			else:
				failed += 1
				print("  FAIL %s" % method_name)
				for f in failures:
					print("         %s" % f)
	print("")
	print("%d test, %d superati, %d falliti" % [total, total - failed, failed])
	quit(1 if failed > 0 or total == 0 else 0)


func _collect(filter: String) -> PackedStringArray:
	var out := PackedStringArray()
	for dir_path in TEST_DIRS:
		for file_name in DirAccess.get_files_at(dir_path):
			if file_name.begins_with("test_") and file_name.ends_with(".gd") \
					and (filter.is_empty() or file_name.contains(filter)):
				out.append(dir_path.path_join(file_name))
	out.sort()
	return out


func _test_methods(script: GDScript) -> PackedStringArray:
	var names := PackedStringArray()
	for m in script.get_script_method_list():
		var n: String = m["name"]
		if n.begins_with("test_") and not names.has(n):
			names.append(n)
	names.sort()
	return names
