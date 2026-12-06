extends RefCounted
## Dialogue voice (GDD §8.3, D-019): an AI service rewrites the form of a
## villager's line; the simulation already decided its content. The template
## line is always ready, so the game works the same without AI: any failure,
## timeout or invalid rewrite falls back to it.
## A rewrite is kept only if it keeps every name and number of the template
## and stays short (validate()). Pure except rephrase(), which blocks on HTTP:
## call it from a worker thread.
## Config: ai.dialogue_voice (service name in ai.compat_services, or "none"),
## ai.dialogue_model, ai.dialogue_timeout_seconds. The key stays in the host's
## environment variable, read by the provider at call time.

const OpenAICompatProvider := preload("res://scripts/ai/openai_compat_provider.gd")
const OllamaProvider := preload("res://scripts/ai/ollama_provider.gd")
const ContentGuard := preload("res://scripts/ai/content_guard.gd")
const SensitiveWords := preload("res://scripts/ai/sensitive_words.gd")
const PROMPT_PATH := "res://data/definitions/ai/dialogue_voice_prompt.txt"
const MAX_CHARS := 280
## Local models answer in plain text (see OllamaProvider.call_text).
const PLAIN_TEXT := "\nRispondi solo con la battuta riscritta, su una riga, senza virgolette."
const TEMPERATURE := 0.8
## Numbers the model may write as words: "3" is kept by "tre".
const NUMBER_WORDS := ["zero", "uno", "due", "tre", "quattro", "cinque", "sei", "sette", "otto", "nove", "dieci",
	"undici", "dodici", "tredici", "quattordici", "quindici", "sedici", "diciassette", "diciotto", "diciannove", "venti"]

var provider: RefCounted = null
## Local model for malevolent lines (D-100) when `provider` is a remote
## service: such lines never leave the computer.
var local_provider: RefCounted = null
var system_prompt := ""


## Builds the voice from config values; returns "" when ready, else why not.
## "ollama" is the local model (D-070): `model` from ai.dialogue_model or,
## when empty, ai.careful_model (D-100: no heretic model for villagers);
## `ollama_url` from ai.ollama_url.
func setup(service: String, model: String, timeout_s: float, services: Array, ollama_url := "", shadow_model := "") -> String:
	provider = null
	if service.is_empty() or service == "none":
		return "voce dei dialoghi spenta"
	if service == "ollama":
		# a local model on a small graphics card needs ~5 s once warm
		var o := OllamaProvider.new(ollama_url, model if not model.is_empty() else shadow_model, maxf(timeout_s, 20.0))
		o.temperature = TEMPERATURE
		o.num_ctx = 4096
		var why_local := o.availability()
		if not why_local.is_empty():
			return why_local
		system_prompt = FileAccess.get_file_as_string(PROMPT_PATH)
		if system_prompt.is_empty():
			return "prompt della voce mancante"
		provider = o
		return ""
	for cfg: Dictionary in services:
		if str(cfg.get("name", "")) == service:
			var c := cfg.duplicate()
			if not model.is_empty():
				c["model"] = model
			c["timeout_seconds"] = timeout_s
			c["temperature"] = TEMPERATURE
			var p := OpenAICompatProvider.new(c)
			var why := p.availability()
			if not why.is_empty():
				return why
			system_prompt = FileAccess.get_file_as_string(PROMPT_PATH)
			if system_prompt.is_empty():
				return "prompt della voce mancante"
			provider = p
			return ""
	return "servizio non presente in ai.compat_services: %s" % service


## D-100: the local model that rewrites malevolent lines while a remote
## service rewrites the rest. Returns "" when ready, else why not.
func setup_local(ollama_url: String, model: String, timeout_s: float) -> String:
	local_provider = null
	if model.is_empty():
		return "nessun modello locale"
	var o := OllamaProvider.new(ollama_url, model, maxf(timeout_s, 20.0))
	o.temperature = TEMPERATURE
	o.num_ctx = 4096
	var why := o.availability()
	if not why.is_empty():
		return why
	local_provider = o
	return ""


func ready() -> bool:
	return provider != null


## True when the line must stay on the computer: malevolent words in it, or
## the simulation marked the action as sensitive (sheet "sensitive").
static func is_sensitive(sheet: Dictionary, line: String) -> bool:
	return bool(sheet.get("sensitive", false)) or SensitiveWords.is_sensitive(line)


## The provider for this line: the remote service for normal lines; for a
## malevolent line the local model, or null (template) when there is none.
func provider_for(sheet: Dictionary, line: String) -> RefCounted:
	if provider == null or provider.has_method("call_text"):
		return provider  # off, or already local
	return local_provider if is_sensitive(sheet, line) else provider


static func schema() -> Dictionary:
	return {"type": "object", "properties": {"line": {"type": "string"}},
		"required": ["line"], "additionalProperties": false}


## What the model sees: the villager's sheet and the line to reword.
## sheet: name, age, job, tone, traits (Dictionary), social (Dictionary),
## warmth, familiarity, last (Array of "speaker: text").
static func user_prompt(sheet: Dictionary, line: String) -> String:
	var t: Dictionary = sheet.get("traits", {})
	var s: Dictionary = sheet.get("social", {})
	var out := PackedStringArray()
	out.append("Scheda: %s, %d anni, %s." % [sheet.get("name", "?"), int(sheet.get("age", 30)), sheet.get("job", "senza lavoro")])
	out.append("Carattere (0-100): estroversione %d, empatia %d, impulsività %d, onestà %d." % [
		int(t.get("extraversion", 50)), int(t.get("empathy", 50)), int(t.get("impulsiveness", 50)), int(t.get("honesty", 50))])
	out.append("Eloquenza %d, ascolto %d (0-100)." % [int(s.get("eloquence", 50)), int(s.get("listening", 50))])
	out.append("Tono deciso dal gioco: %s. Verso chi parla: confidenza %d, simpatia %d." % [
		{"warm": "caldo", "cold": "freddo"}.get(sheet.get("tone", ""), "neutro"),
		int(sheet.get("familiarity", 0)), int(sheet.get("warmth", 0))])
	var last: Array = sheet.get("last", [])
	if not last.is_empty():
		out.append("Ultimi scambi:\n" + "\n".join(PackedStringArray(last)))
	out.append("Battuta da riscrivere: " + line)
	return "\n".join(out)


## Names (capitalized words not at sentence start) and numbers of `line`.
static func anchors(line: String) -> PackedStringArray:
	var out := PackedStringArray()
	var re := RegEx.create_from_string("[\\p{L}\\d']+")
	for m in re.search_all(line):
		var w := m.get_string()
		var before := line.substr(0, m.get_start()).strip_edges()
		var start := before.is_empty() or before.ends_with(".") or before.ends_with("!") or before.ends_with("?")
		var capital := w.length() > 1 and w[0] == w[0].to_upper() and w[0] != w[0].to_lower()
		if w.is_valid_int() or (capital and not start):
			if not w in out:
				out.append(w)
	return out


## "" if `rewrite` may replace `template`, else the reason it may not.
static func validate(template: String, rewrite: String) -> String:
	var r := rewrite.strip_edges()
	if r.is_empty():
		return "vuota"
	if r.contains("\n"):
		return "più righe"
	if r.length() > maxi(MAX_CHARS, template.length() * 2):
		return "troppo lunga"
	var limit := ContentGuard.check(r)
	if not limit.is_empty():
		return "limite: " + limit
	for a in anchors(template):
		var word: String = NUMBER_WORDS[int(a)] if a.is_valid_int() and int(a) < NUMBER_WORDS.size() else ""
		if not r.to_lower().contains(a.to_lower()) and (word.is_empty() or not r.to_lower().contains(word)):
			return "manca '%s'" % a
	return ""


## Blocking. Returns {text, ai: bool, why}: the rewrite when valid, else the
## template with the reason.
func rephrase(sheet: Dictionary, line: String) -> Dictionary:
	if provider == null:
		return {"text": line, "ai": false, "why": "voce non pronta"}
	var p := provider_for(sheet, line)
	if p == null:
		return {"text": line, "ai": false, "why": "battuta sensibile senza modello locale"}
	var res: Dictionary
	if p.has_method("call_text"):
		res = p.call_text(system_prompt + PLAIN_TEXT, user_prompt(sheet, line))
	else:
		res = p.call_json(system_prompt, user_prompt(sheet, line), schema())
	if not res.get("ok", false):
		return {"text": line, "ai": false, "why": "%s: %s" % [res.get("error_kind", ""), str(res.get("error", "")).left(120)]}
	var text := str((res["value"] as Dictionary).get("line", "")).strip_edges().trim_prefix("\"").trim_suffix("\"")
	var bad := validate(line, text)
	if not bad.is_empty():
		return {"text": line, "ai": false, "why": "riscrittura scartata: " + bad}
	return {"text": text, "ai": true, "why": ""}
