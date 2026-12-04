extends RefCounted
## Subscription usage manager v0 (GDD §8.7). Anthropic publishes no exact
## numbers for the 5-hour and weekly limits, so this counts calls, remembers
## "limit reached" refusals and keeps the remaining quota for the player's own
## actions (priority 1). Time is passed in (unix seconds) to keep it testable.

const SCHEMA_VERSION := 1
const WINDOW_S := 5 * 3600
const WEEK_S := 7 * 24 * 3600

## Calls per 5-hour window allowed to background work (priority >= 2).
var low_priority_cap := 10
## Pause after a "limit reached" refusal before trying Claude again.
var limit_backoff_s := 1800.0

var events: Array = []
## provider -> unix time until which it is paused after a "limit" refusal.
var limited_until: Dictionary = {}


func record(now: float, provider: String, ok: bool, error_kind: String) -> void:
	events.append({"t": now, "provider": provider, "ok": ok, "kind": error_kind})
	if error_kind == "limit":
		limited_until[provider] = now + limit_backoff_s
	var cutoff := now - WEEK_S
	while not events.is_empty() and float(events[0]["t"]) < cutoff:
		events.pop_front()


func calls_since(now: float, seconds: float, provider: String) -> int:
	var n := 0
	for e in events:
		if e["provider"] == provider and float(e["t"]) >= now - seconds:
			n += 1
	return n


func can_call(now: float, priority: int, provider: String = "claude_code") -> Dictionary:
	var until := float(limited_until.get(provider, 0.0))
	if now < until:
		return {"ok": false, "reason": "limite di %s raggiunto: nuovo tentativo tra %d minuti" % [provider, ceili((until - now) / 60.0)]}
	if priority > 1 and calls_since(now, WINDOW_S, provider) >= low_priority_cap:
		return {"ok": false, "reason": "quota della finestra riservata alle azioni del giocatore"}
	return {"ok": true, "reason": ""}


func summary(now: float, provider: String = "claude_code") -> Dictionary:
	return {
		"calls_5h": calls_since(now, WINDOW_S, provider),
		"calls_week": calls_since(now, WEEK_S, provider),
		"limited": now < float(limited_until.get(provider, 0.0)),
		"limits_hit_week": events.filter(func(e): return e["kind"] == "limit" and e["provider"] == provider).size(),
	}


func to_dict() -> Dictionary:
	return {"schema_version": SCHEMA_VERSION, "events": events, "limited_until": limited_until}


func from_dict(d: Dictionary) -> void:
	if int(d.get("schema_version", -1)) != SCHEMA_VERSION:
		return
	events = d.get("events", [])
	var lu: Variant = d.get("limited_until", {})
	limited_until = lu if typeof(lu) == TYPE_DICTIONARY else {}


func save(path: String) -> bool:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path.get_base_dir()))
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(to_dict()))
	f.close()
	return true


func load_file(path: String) -> void:
	if FileAccess.file_exists(path):
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		if typeof(d) == TYPE_DICTIONARY:
			from_dict(d)
