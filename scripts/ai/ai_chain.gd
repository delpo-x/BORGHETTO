extends RefCounted
## Provider chain and parallel pool (GDD §8.2, §8.7, D-018, D-019): Gemini
## first, then the free OpenAI-compatible services (in order of measured
## quality), then Claude through the subscription, then recipes with the local
## model (Ollama), then the menu. Remote providers pass through the usage
## manager. Several worker threads may call interpret() at once: a provider
## already busy with another request is skipped, so concurrent requests spread
## over the pool. Every plan is validated; a valid remote plan becomes a
## recipe for the local model. Blocking: run from worker threads in the game.

const Interpreter := preload("res://scripts/ai/interpreter.gd")
const RecipeBook := preload("res://scripts/ai/recipe_book.gd")
const UsageMeter := preload("res://scripts/ai/usage_meter.gd")
const WorldSnapshot := preload("res://scripts/ai/world_snapshot.gd")

var interpreter: Interpreter
var gemini: RefCounted = null
## Free OpenAI-compatible services, each an OpenAICompatProvider (D-019).
var extra: Array = []
var claude: RefCounted = null
var local: RefCounted = null
## Max requests one provider serves at the same time.
var per_provider_concurrency := 1
var _busy: Dictionary = {}
var _lock := Mutex.new()
var book: RecipeBook = RecipeBook.new()
var meter: UsageMeter = UsageMeter.new()
var min_confidence := 0.75
var learn := true
## Returns unix seconds; replaceable in tests.
var clock: Callable = func() -> float: return Time.get_unix_time_from_system()


func _init(p_interpreter: Interpreter) -> void:
	interpreter = p_interpreter


## Result: the winning provider result (with plan and validation) plus
## "route" (provider name | "recipes" | "menu"), "attempts" and "learned".
func interpret(world: WorldSnapshot, text: String, channel: String = "intenzione", priority: int = 1) -> Dictionary:
	var attempts: Array = []
	for slot in remotes():
		var pname: String = slot[0]
		var provider: RefCounted = slot[1]
		var now: float = clock.call()
		var gate := _acquire(pname, now, priority)
		if not gate["ok"]:
			attempts.append({"route": pname, "ok": false, "error": gate["reason"], "error_kind": gate["kind"], "latency_ms": 0})
			continue
		var c := interpreter.interpret(provider, world, text, channel)
		_release(pname, now, c)
		attempts.append(_attempt(c))
		if c["ok"] and c["validation"]["ok"]:
			var learned := false
			if learn and c["validation"]["kind"] == "plan":
				_lock.lock()
				learned = book.add(RecipeBook.from_plan(c["plan"], text, world))
				_lock.unlock()
			return _finish(c, attempts, learned)
	if local != null and not book.recipes.is_empty():
		var r := interpreter.match_recipe(local, book, world, text, min_confidence)
		attempts.append(_attempt(r))
		if r["ok"] and r["validation"]["ok"]:
			return _finish(r, attempts, false)
	return {
		"ok": false, "route": "menu", "plan": null,
		"validation": {"ok": false, "kind": "", "errors": PackedStringArray()},
		"error": "Interpretazione non disponibile: componi l'azione dal menu.",
		"error_kind": "menu", "attempts": attempts, "learned": false, "latency_ms": _total_latency(attempts),
	}


## Remote providers in chain order: [[name, provider], ...].
func remotes() -> Array:
	var out: Array = []
	if gemini != null:
		out.append(["gemini", gemini])
	for p in extra:
		if p != null:
			out.append([str(p.get("service")), p])
	if claude != null:
		out.append(["claude_code", claude])
	return out


## Stable "voice" provider for an NPC's dialogue (D-019): same NPC, same model
## while it is available; deterministic from the id, so it survives reloads.
## Returns the remotes() order starting from the NPC's own provider, so the
## caller can fall back to the next one with the same NPC sheet.
func voice_order_for(npc_id: String) -> Array:
	var list := remotes()
	if list.is_empty():
		return list
	var start := int(npc_id.hash() & 0x7fffffff) % list.size()
	return list.slice(start) + list.slice(0, start)


func _acquire(pname: String, now: float, priority: int) -> Dictionary:
	_lock.lock()
	var res := {"ok": true, "reason": "", "kind": ""}
	if int(_busy.get(pname, 0)) >= per_provider_concurrency:
		res = {"ok": false, "reason": "%s occupato con un'altra richiesta" % pname, "kind": "busy"}
	else:
		var gate := meter.can_call(now, priority, pname)
		if gate["ok"]:
			_busy[pname] = int(_busy.get(pname, 0)) + 1
		else:
			res = {"ok": false, "reason": gate["reason"], "kind": "quota"}
	_lock.unlock()
	return res


func _release(pname: String, now: float, c: Dictionary) -> void:
	_lock.lock()
	_busy[pname] = max(0, int(_busy.get(pname, 1)) - 1)
	meter.record(now, pname, c["ok"], str(c["error_kind"]))
	_lock.unlock()


static func _attempt(r: Dictionary) -> Dictionary:
	return {
		"route": r.get("route", ""), "ok": r["ok"] and r.get("validation", {}).get("ok", false),
		"error": r.get("error", "") if not r["ok"] else "; ".join(r.get("validation", {}).get("errors", [])),
		"error_kind": r.get("error_kind", ""), "latency_ms": r.get("latency_ms", 0),
	}


static func _finish(r: Dictionary, attempts: Array, learned: bool) -> Dictionary:
	r["attempts"] = attempts
	r["learned"] = learned
	r["latency_ms"] = _total_latency(attempts)
	return r


static func _total_latency(attempts: Array) -> int:
	var t := 0
	for a in attempts:
		t += int(a.get("latency_ms", 0))
	return t
