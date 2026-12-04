extends RefCounted
## Claude through the host's subscription (GDD §8.2, D-015): runs Claude Code
## in non-interactive mode with a JSON schema and no tools. No API key: if
## ANTHROPIC_API_KEY is set, Claude Code would bill the key instead of the
## subscription, so the call is refused and the host is warned.
## Blocking: run from a worker thread inside the game.

const ProcessRunner := preload("res://scripts/ai/process_runner.gd")
const AIResult := preload("res://scripts/ai/ai_result.gd")

const NAME := "claude_code"
const SYSTEM_PROMPT_PATH := "user://ai/tmp/claude_system_prompt.txt"

var executable := ""
var model := ""
var timeout_s := 120.0


func _init(configured_path: String = "", model_name: String = "", timeout: float = 120.0) -> void:
	executable = find_executable(configured_path)
	model = model_name
	timeout_s = timeout


static func find_executable(configured: String) -> String:
	if not configured.is_empty():
		return configured
	if OS.get_name() == "Windows":
		var candidates := [
			OS.get_environment("APPDATA").path_join("npm/node_modules/@anthropic-ai/claude-code/bin/claude.exe"),
			OS.get_environment("USERPROFILE").path_join(".local/bin/claude.exe"),
		]
		for c in candidates:
			if FileAccess.file_exists(c):
				return c
		return ""
	return "claude"


static func api_key_in_environment() -> bool:
	return not OS.get_environment("ANTHROPIC_API_KEY").is_empty()


func availability() -> String:
	if executable.is_empty():
		return "Claude Code non trovato: installalo o imposta ai.claude_path"
	if api_key_in_environment():
		return "ANTHROPIC_API_KEY è impostata: Claude Code addebiterebbe la chiave invece dell'abbonamento. Rimuovila per usare l'abbonamento."
	return ""


func call_json(system_prompt: String, user_prompt: String, schema: Dictionary) -> Dictionary:
	var problem := availability()
	if not problem.is_empty():
		return AIResult.fail(NAME, problem, "api_key_env" if api_key_in_environment() else "unavailable", 0)
	var abs_dir := ProjectSettings.globalize_path(SYSTEM_PROMPT_PATH.get_base_dir())
	DirAccess.make_dir_recursive_absolute(abs_dir)
	var f := FileAccess.open(SYSTEM_PROMPT_PATH, FileAccess.WRITE)
	if f == null:
		return AIResult.fail(NAME, "impossibile scrivere il prompt di sistema", "unavailable", 0)
	f.store_string(system_prompt)
	f.close()
	var args := PackedStringArray([
		"-p", user_prompt,
		"--output-format", "json",
		"--json-schema", JSON.stringify(schema),
		"--tools", "",
		"--system-prompt-file", ProjectSettings.globalize_path(SYSTEM_PROMPT_PATH),
		"--no-session-persistence",
		"--strict-mcp-config",
		"--disable-slash-commands",
		"--setting-sources", "",
	])
	if not model.is_empty():
		args.append_array(["--model", model])
	return parse_output(ProcessRunner.run(executable, args, timeout_s))


## Turns Claude Code's JSON result into an AIResult. Static and pure so it can
## be tested with recorded outputs.
static func parse_output(run: Dictionary) -> Dictionary:
	var latency: int = run.get("elapsed_ms", 0)
	if run.get("timed_out", false):
		return AIResult.fail(NAME, str(run.get("error", "tempo scaduto")), "timeout", latency)
	var data: Variant = _parse_json_object(str(run.get("stdout", "")))
	if typeof(data) != TYPE_DICTIONARY:
		var why := str(run.get("stderr", "")).strip_edges()
		if why.is_empty():
			why = str(run.get("stdout", "")).strip_edges()
		var kind := "limit" if looks_like_limit(why) else ("provider_error" if int(run.get("exit_code", 0)) != 0 else "parse")
		return AIResult.fail(NAME, "risposta non JSON: %s" % why.left(300), kind, latency)
	var meta := {
		"cost_usd_nominal": data.get("total_cost_usd", 0.0),
		"duration_ms": data.get("duration_ms", 0),
		"num_turns": data.get("num_turns", 0),
		"usage": data.get("usage", {}),
		"model_usage": data.get("modelUsage", {}),
	}
	if data.get("is_error", false) or str(data.get("subtype", "success")) != "success":
		var text := str(data.get("result", data.get("subtype", "errore")))
		return AIResult.fail(NAME, text.left(300), "limit" if looks_like_limit(text) else "provider_error", latency, meta)
	var value: Variant = data.get("structured_output")
	if typeof(value) != TYPE_DICTIONARY:
		value = _parse_json_object(str(data.get("result", "")))
	if typeof(value) != TYPE_DICTIONARY:
		return AIResult.fail(NAME, "structured_output mancante", "parse", latency, meta)
	return AIResult.ok(NAME, value, latency, meta)


static func looks_like_limit(text: String) -> bool:
	var t := text.to_lower()
	return "limit" in t and ("reach" in t or "exceed" in t or "usage" in t or "rate" in t or "resets" in t)


static func _parse_json_object(text: String) -> Variant:
	var s := text.strip_edges()
	var v: Variant = JSON.parse_string(s)
	if typeof(v) == TYPE_DICTIONARY:
		return v
	# Fallback: last line that looks like a JSON object.
	var lines := s.split("\n")
	for i in range(lines.size() - 1, -1, -1):
		var line := lines[i].strip_edges()
		if line.begins_with("{"):
			v = JSON.parse_string(line)
			if typeof(v) == TYPE_DICTIONARY:
				return v
	return null
