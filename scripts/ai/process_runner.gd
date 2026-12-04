extends RefCounted
## Runs an external program with a timeout and captures stdout/stderr.
## Blocking: call it from a worker thread when used inside the game.
##
## Windows: Godot wraps an argument in quotes when it contains spaces but does
## not escape quotes inside it, so JSON arguments would be split. Arguments are
## pre-escaped with the MSVC command-line rules (backslashes before a quote are
## doubled, the quote becomes \"). Verified by tests/unit/test_process_runner.gd.

const POLL_MSEC := 20


static func run(path: String, args: PackedStringArray, timeout_s: float) -> Dictionary:
	var t0 := Time.get_ticks_msec()
	var final_args := args
	if OS.get_name() == "Windows":
		final_args = PackedStringArray()
		for a in args:
			final_args.append(windows_escape(a))
	var info: Dictionary = OS.execute_with_pipe(path, final_args, false)
	if info.is_empty():
		return _result(false, -1, "", "", false, t0, "impossibile avviare %s" % path)
	var pid: int = info["pid"]
	var stdio: FileAccess = info["stdio"]
	var stderr: FileAccess = info["stderr"]
	var out := PackedByteArray()
	var err := PackedByteArray()
	var timed_out := false
	while OS.is_process_running(pid):
		out.append_array(_drain(stdio))
		err.append_array(_drain(stderr))
		if Time.get_ticks_msec() - t0 > int(timeout_s * 1000.0):
			OS.kill(pid)
			timed_out = true
			break
		OS.delay_msec(POLL_MSEC)
	out.append_array(_drain(stdio))
	err.append_array(_drain(stderr))
	var code := OS.get_process_exit_code(pid)
	if stdio != null:
		stdio.close()
	if stderr != null:
		stderr.close()
	var error := ""
	if timed_out:
		error = "tempo scaduto dopo %.0f s" % timeout_s
	elif code != 0:
		error = "uscita con codice %d" % code
	return _result(error.is_empty(), code, out.get_string_from_utf8(), err.get_string_from_utf8(), timed_out, t0, error)


static func windows_escape(arg: String) -> String:
	if arg.is_empty():
		return "\"\""
	var out := ""
	var backslashes := 0
	for ch in arg:
		if ch == "\\":
			backslashes += 1
			continue
		if ch == "\"":
			out += "\\".repeat(backslashes * 2 + 1) + "\""
		else:
			out += "\\".repeat(backslashes) + ch
		backslashes = 0
	if backslashes > 0:
		# When Godot wraps the argument in quotes, trailing backslashes would
		# escape the closing quote: double them only in that case.
		out += "\\".repeat(backslashes * (2 if _godot_wraps(arg) else 1))
	return out


## Characters that make Godot's Windows backend wrap an argument in quotes
## (OS_Windows::_quote_command_line_argument).
static func _godot_wraps(arg: String) -> bool:
	for ch in " &()[]{}^=;!'+,`~":
		if ch in arg:
			return true
	return false


static func _drain(f: FileAccess) -> PackedByteArray:
	var buf := PackedByteArray()
	if f == null:
		return buf
	while true:
		var chunk := f.get_buffer(65536)
		if chunk.is_empty():
			break
		buf.append_array(chunk)
		if chunk.size() < 65536:
			break
	return buf


static func _result(ok: bool, code: int, out: String, err: String, timed_out: bool, t0: int, error: String) -> Dictionary:
	return {
		"ok": ok,
		"exit_code": code,
		"stdout": out,
		"stderr": err,
		"timed_out": timed_out,
		"elapsed_ms": Time.get_ticks_msec() - t0,
		"error": error,
	}
