extends RefCounted
## Test provider (GDD §8.2, item 5). Returns canned values keyed by the text
## after the last "INTENZIONE: " line of the user prompt, or simulates a
## failure. Never contacts anything.

const AIResult := preload("res://scripts/ai/ai_result.gd")

const NAME := "mock"
const MARKER := "INTENZIONE: "

## "ok" | "fail" | "limit" | "timeout" | "garbage"
var mode := "ok"
## intention text -> value returned (usually a plan dictionary)
var responses: Dictionary = {}
var calls := 0


func availability() -> String:
	return ""


func call_json(_system_prompt: String, user_prompt: String, _schema: Dictionary) -> Dictionary:
	calls += 1
	match mode:
		"fail":
			return AIResult.fail(NAME, "guasto simulato", "unavailable", 1)
		"limit":
			return AIResult.fail(NAME, "usage limit reached (simulato)", "limit", 1)
		"timeout":
			return AIResult.fail(NAME, "tempo scaduto (simulato)", "timeout", 1)
		"garbage":
			return AIResult.ok(NAME, "non è un piano", 1)
	var text := intention_of(user_prompt)
	if responses.has(text):
		return AIResult.ok(NAME, responses[text], 1)
	return AIResult.ok(NAME, {
		"intent_summary": text,
		"operations": [],
		"new_entities": [],
		"questions": [],
		"refusal": {"reason": "unsupported", "explanation": "nessuna risposta preparata per il mock"},
	}, 1)


static func intention_of(user_prompt: String) -> String:
	var i := user_prompt.rfind(MARKER)
	if i < 0:
		return ""
	return user_prompt.substr(i + MARKER.length()).strip_edges()
