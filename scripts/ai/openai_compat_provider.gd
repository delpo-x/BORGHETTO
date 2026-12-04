extends RefCounted
## Generic provider for services with an OpenAI-compatible chat API (GDD §8.2,
## D-019): Groq, OpenRouter, Mistral, NVIDIA NIM and similar. One instance per
## service, configured in ai.compat_services. The key is read only from the
## host's environment variable named by key_env, at call time; it is never
## stored in config, saves, logs or res://, and never printed.
## Blocking: run from a worker thread inside the game.

const AIResult := preload("res://scripts/ai/ai_result.gd")
const OllamaProvider := preload("res://scripts/ai/ollama_provider.gd")

var service := ""
var base_url := ""
var model := ""
var key_env := ""
var timeout_s := 60.0
## true: response_format json_schema (strict); false: json_object plus the
## schema written in the system prompt, for models without schema support.
var strict_schema := true
## 0 for plans (repeatable); the dialogue voice asks for some variety.
var temperature := 0.0


func _init(cfg: Dictionary = {}) -> void:
	service = str(cfg.get("name", ""))
	base_url = str(cfg.get("base_url", "")).trim_suffix("/")
	model = str(cfg.get("model", ""))
	key_env = str(cfg.get("key_env", ""))
	timeout_s = float(cfg.get("timeout_seconds", 60.0))
	strict_schema = bool(cfg.get("strict_schema", true))
	temperature = float(cfg.get("temperature", 0.0))


func availability() -> String:
	if service.is_empty() or base_url.is_empty():
		return "servizio non configurato"
	if model.is_empty():
		return "%s: modello non impostato" % service
	if key_env.is_empty() or OS.get_environment(key_env).is_empty():
		return "%s: variabile d'ambiente %s non impostata" % [service, key_env]
	return ""


func call_json(system_prompt: String, user_prompt: String, schema: Dictionary) -> Dictionary:
	var problem := availability()
	if not problem.is_empty():
		return AIResult.fail(service, problem, "unavailable", 0)
	var system := system_prompt
	var fmt: Dictionary
	if strict_schema:
		fmt = {"type": "json_schema", "json_schema": {"name": "result", "strict": true, "schema": schema}}
	else:
		fmt = {"type": "json_object"}
		system += "\n\nRispondi solo con un oggetto JSON conforme a questo schema:\n" + JSON.stringify(schema)
	var body := {
		"model": model,
		"messages": [
			{"role": "system", "content": system},
			{"role": "user", "content": user_prompt},
		],
		"temperature": temperature,
		"response_format": fmt,
	}
	var r := OllamaProvider.http_request(base_url + "/chat/completions", HTTPClient.METHOD_POST,
		JSON.stringify(body), timeout_s, PackedStringArray(["Authorization: Bearer " + OS.get_environment(key_env)]))
	return parse_response(service, r)


## Pure, testable: HTTP result -> AIResult. Never includes request headers.
static func parse_response(service_name: String, r: Dictionary) -> Dictionary:
	var ms: int = r.get("elapsed_ms", 0)
	if not r.get("ok", false):
		var status := int(r.get("status", 0))
		var kind := "timeout" if r.get("timed_out", false) else ("limit" if status == 429 else ("provider_error" if status >= 400 else "unavailable"))
		return AIResult.fail(service_name, str(r.get("error", "")).left(300), kind, ms)
	var data: Variant = JSON.parse_string(str(r.get("body", "")))
	if typeof(data) != TYPE_DICTIONARY:
		return AIResult.fail(service_name, "risposta non JSON", "parse", ms)
	var usage: Dictionary = data.get("usage", {}) if typeof(data.get("usage")) == TYPE_DICTIONARY else {}
	var meta := {"prompt_tokens": usage.get("prompt_tokens", 0), "output_tokens": usage.get("completion_tokens", 0), "model": data.get("model", "")}
	var choices: Array = data.get("choices", [])
	if choices.is_empty():
		return AIResult.fail(service_name, str(data.get("error", "nessuna risposta")).left(300), "provider_error", ms, meta)
	var text := str(choices[0].get("message", {}).get("content", "")).strip_edges()
	if text.begins_with("```"):
		text = text.trim_prefix("```json").trim_prefix("```").trim_suffix("```").strip_edges()
	var value: Variant = JSON.parse_string(text)
	if typeof(value) != TYPE_DICTIONARY:
		return AIResult.fail(service_name, "contenuto non JSON: %s" % text.left(200), "parse", ms, meta)
	return AIResult.ok(service_name, value, ms, meta)
