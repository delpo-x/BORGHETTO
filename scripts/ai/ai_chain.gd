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
const ContentGuard := preload("res://scripts/ai/content_guard.gd")
const SensitiveWords := preload("res://scripts/ai/sensitive_words.gd")
const SpecialistInterpreter := preload("res://scripts/ai/specialist_interpreter.gd")

var interpreter: Interpreter
var gemini: RefCounted = null
## Free OpenAI-compatible services, each an OpenAICompatProvider (D-019).
var extra: Array = []
var claude: RefCounted = null
var local: RefCounted = null
## Local model without refusals (D-070): the only route for shadow intents,
## and the next try after the remote services when none gave a valid plan.
var shadow: RefCounted = null
## Local model with its usual filters (D-098): interprets the texts that the
## keyword screen marks as malevolent, so they never leave the computer, and
## is the next try after the remote services.
var careful: RefCounted = null
## Two-step interpreter with the narrow schema (D-098), used for the local
## models when set; otherwise they get the single-call interpreter.
var specialist: SpecialistInterpreter = null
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
## shadow_only: the player's "act in the shadows" (D-070), the local model
## only, nothing leaves the computer. Text or plans over the two hard limits
## (ContentGuard) are refused, whatever route wrote them.
func interpret(world: WorldSnapshot, text: String, channel: String = "intenzione", priority: int = 1, shadow_only := false) -> Dictionary:
	var attempts: Array = []
	var limit := ContentGuard.check(text)
	if not limit.is_empty():
		return _blocked(limit, attempts)
	if shadow_only:
		if shadow == null:
			return _blocked("nessun modello locale", attempts)
		var s := _local_try(shadow, "shadow", world, text, channel, attempts)
		return s if not s.is_empty() else _menu(attempts)
	# malevolent text (D-098): only the local models, nothing leaves the computer
	if SensitiveWords.is_sensitive(text):
		for slot in [[careful, "locale"], [shadow, "shadow"]]:
			if slot[0] != null:
				var s := _local_try(slot[0], slot[1], world, text, channel, attempts)
				if not s.is_empty():
					return s
		return _menu(attempts)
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
			var over := ContentGuard.check(JSON.stringify(c["plan"]))
			if not over.is_empty():
				return _blocked(over, attempts)
			var learned := false
			if learn and c["validation"]["kind"] == "plan":
				_lock.lock()
				learned = book.add(RecipeBook.from_plan(c["plan"], text, world))
				_lock.unlock()
			return _finish(c, attempts, learned)
	# remote services refused or failed: the local models
	for slot in [[careful, "locale"], [shadow, "shadow"]]:
		if slot[0] != null:
			var s := _local_try(slot[0], slot[1], world, text, channel, attempts)
			if not s.is_empty():
				return s
	if local != null and not book.recipes.is_empty():
		var r := interpreter.match_recipe(local, book, world, text, min_confidence)
		attempts.append(_attempt(r))
		if r["ok"] and r["validation"]["ok"]:
			return _finish(r, attempts, false)
	return _menu(attempts)


## One local attempt; the finished result, or {} when it gave no valid plan.
func _local_try(provider: RefCounted, route: String, world: WorldSnapshot, text: String, channel: String, attempts: Array) -> Dictionary:
	var s: Dictionary
	if specialist != null:
		s = specialist.interpret(provider, provider, world, text)
	else:
		s = interpreter.interpret(provider, world, text, channel)
	s["route"] = route
	attempts.append(_attempt(s))
	if not (s["ok"] and s["validation"]["ok"]):
		return {}
	var bad := ContentGuard.check(JSON.stringify(s["plan"]))
	return _finish(s, attempts, false) if bad.is_empty() else _blocked(bad, attempts)


static func _blocked(why: String, attempts: Array) -> Dictionary:
	return {
		"ok": false, "route": "blocked", "plan": null,
		"validation": {"ok": false, "kind": "", "errors": PackedStringArray([why])},
		"error": "Azione non ammessa nel gioco (%s)." % why,
		"error_kind": "limit", "attempts": attempts, "learned": false, "latency_ms": _total_latency(attempts),
	}


static func _menu(attempts: Array) -> Dictionary:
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
