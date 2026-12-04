extends RefCounted
## Gemini through Google's Generative Language API (GDD §8.2, D-018: first
## provider of the chain). The key is read only from the host's environment
## variable GEMINI_API_KEY at call time: never stored in config, saves, logs
## or res://, never printed. Without the variable the provider is unavailable
## and the chain moves on. Blocking: run from a worker thread inside the game.

const AIResult := preload("res://scripts/ai/ai_result.gd")
const OllamaProvider := preload("res://scripts/ai/ollama_provider.gd")

const NAME := "gemini"
const KEY_ENV := "GEMINI_API_KEY"
const BASE_URL := "https://generativelanguage.googleapis.com/v1beta/models/"

var model := "gemini-4-hydrogen"
## Gemini thinkingLevel: "low" | "medium" | "high" (D-018: medium).
var thinking_level := "medium"
var timeout_s := 60.0


func _init(model_name: String = "", timeout: float = 60.0) -> void:
	if not model_name.is_empty():
		model = model_name
	timeout_s = timeout


func availability() -> String:
	if OS.get_environment(KEY_ENV).is_empty():
		return "variabile d'ambiente %s non impostata" % KEY_ENV
	return ""


func call_json(system_prompt: String, user_prompt: String, schema: Dictionary) -> Dictionary:
	var key := OS.get_environment(KEY_ENV)
	if key.is_empty():
		return AIResult.fail(NAME, availability(), "unavailable", 0)
	var body := {
		"systemInstruction": {"parts": [{"text": system_prompt}]},
		"contents": [{"role": "user", "parts": [{"text": user_prompt}]}],
		"generationConfig": {
			"temperature": 0,
			"responseMimeType": "application/json",
			"responseJsonSchema": schema,
			"thinkingConfig": {"thinkingLevel": thinking_level},
		},
	}
	var r := OllamaProvider.http_request(BASE_URL + model + ":generateContent", HTTPClient.METHOD_POST,
		JSON.stringify(body), timeout_s, PackedStringArray(["x-goog-api-key: " + key]))
	return parse_response(r)


## Pure, testable: HTTP result -> AIResult. Never includes request headers.
static func parse_response(r: Dictionary) -> Dictionary:
	var ms: int = r.get("elapsed_ms", 0)
	if not r.get("ok", false):
		var status := int(r.get("status", 0))
		var kind := "timeout" if r.get("timed_out", false) else ("limit" if status == 429 else ("provider_error" if status >= 400 else "unavailable"))
		return AIResult.fail(NAME, str(r.get("error", "")).left(300), kind, ms)
	var data: Variant = JSON.parse_string(str(r.get("body", "")))
	if typeof(data) != TYPE_DICTIONARY:
		return AIResult.fail(NAME, "risposta non JSON", "parse", ms)
	var usage: Dictionary = data.get("usageMetadata", {})
	var meta := {"prompt_tokens": usage.get("promptTokenCount", 0), "output_tokens": usage.get("candidatesTokenCount", 0)}
	var cands: Array = data.get("candidates", [])
	if cands.is_empty():
		var why := str(data.get("promptFeedback", {}).get("blockReason", "nessuna risposta"))
		return AIResult.fail(NAME, why, "provider_error", ms, meta)
	var text := ""
	for part in cands[0].get("content", {}).get("parts", []):
		text += str(part.get("text", ""))
	var value: Variant = JSON.parse_string(text)
	if typeof(value) != TYPE_DICTIONARY:
		return AIResult.fail(NAME, "contenuto non JSON: %s" % text.left(200), "parse", ms, meta)
	return AIResult.ok(NAME, value, ms, meta)
