extends RefCounted
## Local model through Ollama's HTTP API (GDD §8.2, reserve provider).
## Uses "format" with a JSON schema for structured output. Blocking HTTPClient
## loop: run from a worker thread inside the game.

const AIResult := preload("res://scripts/ai/ai_result.gd")

const NAME := "ollama"

var base_url := "http://127.0.0.1:11434"
var model := "qwen2.5:7b"
var timeout_s := 120.0
## Ollama defaults to a 4096-token context, too small for catalog + world.
var num_ctx := 16384
## 0 for plans; the dialogue voice asks for some variety.
var temperature := 0.0
## Models that reason aloud (Gemma 4, Qwen3) answer directly with think off.
var think := false
## How long Ollama keeps the model in memory after a call: loading it cold
## takes more than a minute on a small graphics card.
var keep_alive := "30m"


## Body of an empty /api/generate request: it only loads the model in memory.
## Same context size as the calls, or Ollama loads the model again.
func warm_body() -> Dictionary:
	return {"model": model, "prompt": "", "keep_alive": keep_alive, "stream": false, "options": {"num_ctx": num_ctx}}


## Plain text answer, for short lines (D-070): a JSON schema makes some local
## models pad the answer with hundreds of blank tokens. Returns an AIResult
## whose value is {"line": text}.
func call_text(system_prompt: String, user_prompt: String, max_tokens := 120) -> Dictionary:
	var body := {
		"model": model,
		"messages": [
			{"role": "system", "content": system_prompt},
			{"role": "user", "content": user_prompt},
		],
		"stream": false,
		"think": think,
		"keep_alive": keep_alive,
		"options": {"temperature": temperature, "num_ctx": num_ctx, "num_predict": max_tokens},
	}
	var r := http_request(base_url + "/api/chat", HTTPClient.METHOD_POST, JSON.stringify(body), timeout_s)
	if not r["ok"]:
		return AIResult.fail(NAME, r["error"], "timeout" if r.get("timed_out", false) else "unavailable", r["elapsed_ms"])
	var data: Variant = JSON.parse_string(r["body"])
	if typeof(data) != TYPE_DICTIONARY or data.has("error"):
		return AIResult.fail(NAME, "risposta non valida", "parse", r["elapsed_ms"])
	var text := str(data.get("message", {}).get("content", "")).strip_edges()
	return AIResult.ok(NAME, {"line": text}, r["elapsed_ms"], {"output_tokens": data.get("eval_count", 0), "model": model})


## Same, blocking (tools and worker threads).
func warm_up() -> bool:
	return http_request(base_url + "/api/generate", HTTPClient.METHOD_POST, JSON.stringify(warm_body()), 300.0)["ok"]


func _init(url: String = "", model_name: String = "", timeout: float = 120.0) -> void:
	if not url.is_empty():
		base_url = url
	if not model_name.is_empty():
		model = model_name
	timeout_s = timeout


func availability() -> String:
	var r := http_request(base_url + "/api/tags", HTTPClient.METHOD_GET, "", 15.0)
	if not r["ok"]:
		return "Ollama non raggiungibile su %s: %s" % [base_url, r["error"]]
	var data: Variant = JSON.parse_string(r["body"])
	if typeof(data) == TYPE_DICTIONARY:
		for m in data.get("models", []):
			if str(m.get("name", "")) == model:
				return ""
	return "modello %s non installato in Ollama" % model


func call_json(system_prompt: String, user_prompt: String, schema: Dictionary) -> Dictionary:
	var body := {
		"model": model,
		"messages": [
			{"role": "system", "content": system_prompt},
			{"role": "user", "content": user_prompt},
		],
		"format": schema,
		"stream": false,
		"think": think,
		"keep_alive": keep_alive,
		"options": {"temperature": temperature, "num_ctx": num_ctx},
	}
	var r := http_request(base_url + "/api/chat", HTTPClient.METHOD_POST, JSON.stringify(body), timeout_s)
	if not r["ok"]:
		return AIResult.fail(NAME, r["error"], "timeout" if r.get("timed_out", false) else "unavailable", r["elapsed_ms"])
	var data: Variant = JSON.parse_string(r["body"])
	if typeof(data) != TYPE_DICTIONARY:
		return AIResult.fail(NAME, "risposta non JSON", "parse", r["elapsed_ms"])
	if data.has("error"):
		return AIResult.fail(NAME, str(data["error"]).left(300), "provider_error", r["elapsed_ms"])
	var meta := {
		"prompt_tokens": data.get("prompt_eval_count", 0),
		"output_tokens": data.get("eval_count", 0),
		"model": model,
	}
	var content := str(data.get("message", {}).get("content", ""))
	var value: Variant = JSON.parse_string(content)
	if typeof(value) != TYPE_DICTIONARY:
		return AIResult.fail(NAME, "contenuto non JSON: %s" % content.left(200), "parse", r["elapsed_ms"], meta)
	return AIResult.ok(NAME, value, r["elapsed_ms"], meta)


## Set when the game closes: requests still running stop at once, so their
## worker threads end before the engine does.
static var abort_all := false


## Minimal blocking HTTP(S). Also used by the Gemini provider (https).
## extra_headers never reach logs: callers must not print them.
static func http_request(url: String, method: int, body: String, timeout_s: float, extra_headers: PackedStringArray = PackedStringArray()) -> Dictionary:
	var t0 := Time.get_ticks_msec()
	var deadline := t0 + int(timeout_s * 1000.0)
	var tls := url.begins_with("https://")
	if not tls and not url.begins_with("http://"):
		return _http(false, 0, "", "solo URL http:// o https:// supportati", false, t0)
	var rest := url.substr(8 if tls else 7)
	var slash := rest.find("/")
	var hostport := rest if slash < 0 else rest.substr(0, slash)
	var path := "/" if slash < 0 else rest.substr(slash)
	var host := hostport
	var port := 443 if tls else 80
	if ":" in hostport:
		host = hostport.get_slice(":", 0)
		port = int(hostport.get_slice(":", 1))
	var c := HTTPClient.new()
	if c.connect_to_host(host, port, TLSOptions.client() if tls else null) != OK:
		return _http(false, 0, "", "connessione non avviata", false, t0)
	while c.get_status() in [HTTPClient.STATUS_RESOLVING, HTTPClient.STATUS_CONNECTING]:
		c.poll()
		if abort_all or Time.get_ticks_msec() > deadline:
			return _http(false, 0, "", "tempo scaduto in connessione", true, t0)
		OS.delay_msec(5)
	if c.get_status() != HTTPClient.STATUS_CONNECTED:
		return _http(false, 0, "", "connessione fallita", false, t0)
	var headers := PackedStringArray(["Content-Type: application/json"])
	headers.append_array(extra_headers)
	if c.request(method, path, headers, body) != OK:
		return _http(false, 0, "", "richiesta non inviata", false, t0)
	while c.get_status() == HTTPClient.STATUS_REQUESTING:
		c.poll()
		if abort_all or Time.get_ticks_msec() > deadline:
			return _http(false, 0, "", "tempo scaduto in attesa della risposta", true, t0)
		OS.delay_msec(5)
	if not c.has_response():
		return _http(false, 0, "", "nessuna risposta", false, t0)
	var bytes := PackedByteArray()
	while c.get_status() == HTTPClient.STATUS_BODY:
		c.poll()
		var chunk := c.read_response_body_chunk()
		if chunk.is_empty():
			if abort_all or Time.get_ticks_msec() > deadline:
				return _http(false, c.get_response_code(), "", "tempo scaduto leggendo la risposta", true, t0)
			OS.delay_msec(5)
		else:
			bytes.append_array(chunk)
	var code := c.get_response_code()
	var text := bytes.get_string_from_utf8()
	if code >= 400:
		var msg := text
		var parsed: Variant = JSON.parse_string(text)
		if typeof(parsed) == TYPE_DICTIONARY and parsed.has("error"):
			msg = str(parsed["error"])
		return _http(false, code, text, "HTTP %d: %s" % [code, msg.left(200)], false, t0)
	return _http(true, code, text, "", false, t0)


static func _http(ok: bool, code: int, body: String, error: String, timed_out: bool, t0: int) -> Dictionary:
	return {"ok": ok, "status": code, "body": body, "error": error, "timed_out": timed_out, "elapsed_ms": Time.get_ticks_msec() - t0}
