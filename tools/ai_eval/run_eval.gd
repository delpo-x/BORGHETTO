extends SceneTree
## Feasibility evaluation of the intention interpreter (ROADMAP Phase 1b).
##   godot --headless --path . -s res://tools/ai_eval/run_eval.gd -- --provider=mock
## Options (after "--"):
##   --provider=mock|gemini|compat:<servizio>|claude_code|ollama|specialisti|chain   (default mock)
##   --fast=NAME     specialisti: model of the selector (step 1); --model fills (step 2)
##   --careful=NAME  chain: local model for malevolent text (default gemma4:e4b-it-q4_K_M)
##   --variants      also run each intention's paraphrase
##   --only=i02,i05  only these ids
##   --limit=N       first N intentions
##   --model=NAME    model for claude_code / ollama
##   --learn         chain: learn recipes from valid Claude plans and save them
## claude_code consumes the host's subscription quota: run the full suite only
## with the user's agreement. Report: user://ai/eval/<provider>_<time>.json
## Prints one "EVAL" line per intention and a final "EVAL SUMMARY" line.

const Interpreter := preload("res://scripts/ai/interpreter.gd")
const WorldSnapshot := preload("res://scripts/ai/world_snapshot.gd")
const EvalScorer := preload("res://scripts/ai/eval_scorer.gd")
const ClaudeCodeProvider := preload("res://scripts/ai/claude_code_provider.gd")
const OllamaProvider := preload("res://scripts/ai/ollama_provider.gd")
const GeminiProvider := preload("res://scripts/ai/gemini_provider.gd")
const OpenAICompatProvider := preload("res://scripts/ai/openai_compat_provider.gd")
const MockProvider := preload("res://scripts/ai/mock_provider.gd")
const AIChain := preload("res://scripts/ai/ai_chain.gd")
const SpecialistInterpreter := preload("res://scripts/ai/specialist_interpreter.gd")

const WORLD_PATH := "res://data/ai_eval/world_fixture.json"
const INTENTS_PATH := "res://data/ai_eval/intents.json"
const RECIPES_PATH := "user://ai/recipes.json"


func _initialize() -> void:
	var opts := _parse_args(OS.get_cmdline_user_args())
	var interp := Interpreter.new()
	if not interp.setup():
		print("EVAL ERROR setup: %s" % "; ".join(interp.errors))
		quit(2)
		return
	var world := WorldSnapshot.new()
	if not world.load_file(WORLD_PATH):
		print("EVAL ERROR world: %s" % "; ".join(world.errors))
		quit(2)
		return
	var intents: Variant = JSON.parse_string(FileAccess.get_file_as_string(INTENTS_PATH))
	if typeof(intents) != TYPE_DICTIONARY:
		print("EVAL ERROR intents non leggibili")
		quit(2)
		return
	var cases := _cases(intents.get("intents", []), opts)
	var provider_name: String = opts.get("provider", "mock")
	var runner := _make_runner(provider_name, opts, interp)
	if runner.has("error"):
		print("EVAL ERROR provider: %s" % runner["error"])
		quit(2)
		return
	var rows: Array = []
	var n_valid := 0
	var n_correct := 0
	var latencies: Array = []
	for c in cases:
		var res: Dictionary = runner["run"].call(world, c["text"])
		var sc := EvalScorer.score(res, c["expect"])
		if sc["valid"]:
			n_valid += 1
		if sc["correct"]:
			n_correct += 1
		latencies.append(int(res.get("latency_ms", 0)))
		print("EVAL %s valid=%s correct=%s route=%s ms=%d %s" % [c["id"], sc["valid"], sc["correct"], res.get("route", ""), res.get("latency_ms", 0), str(sc["why"]).left(160)])
		rows.append({"id": c["id"], "text": c["text"], "score": sc, "route": res.get("route", ""),
			"latency_ms": res.get("latency_ms", 0), "plan": res.get("plan"), "meta": res.get("meta", {}),
			"attempts": res.get("attempts", [])})
	latencies.sort()
	var n := cases.size()
	var summary := {
		"provider": provider_name, "cases": n, "valid": n_valid, "correct": n_correct,
		"valid_pct": 100.0 * n_valid / max(n, 1), "correct_pct": 100.0 * n_correct / max(n, 1),
		"latency_median_ms": latencies[n / 2] if n > 0 else 0,
		"latency_max_ms": latencies[-1] if n > 0 else 0,
	}
	if runner.has("chain"):
		var chain: AIChain = runner["chain"]
		summary["recipes"] = chain.book.recipes.size()
		if opts.has("learn"):
			chain.book.save(RECIPES_PATH)
	print("EVAL SUMMARY %s" % JSON.stringify(summary))
	var stamp := Time.get_datetime_string_from_system().replace(":", "-")
	var out_path := "user://ai/eval/%s_%s.json" % [provider_name.replace(":", "_"), stamp]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://ai/eval"))
	var f := FileAccess.open(out_path, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify({"summary": summary, "rows": rows}, "\t"))
		f.close()
		print("EVAL REPORT %s" % ProjectSettings.globalize_path(out_path))
	quit(0)


func _parse_args(args: PackedStringArray) -> Dictionary:
	var o := {}
	for a in args:
		if a.begins_with("--"):
			var kv := a.substr(2).split("=", true, 1)
			o[kv[0]] = kv[1] if kv.size() > 1 else "true"
	return o


func _cases(intents: Array, opts: Dictionary) -> Array:
	var only: PackedStringArray = str(opts.get("only", "")).split(",", false)
	var out: Array = []
	for it in intents:
		if not only.is_empty() and not str(it["id"]) in only:
			continue
		out.append({"id": it["id"], "text": it["text"], "expect": it["expect"]})
		if opts.has("variants") and it.has("variant"):
			var v: Variant = it["variant"]
			if typeof(v) == TYPE_DICTIONARY:
				out.append({"id": str(it["id"]) + "v", "text": str(v.get("text", "")), "expect": v.get("expect", it["expect"])})
			else:
				out.append({"id": str(it["id"]) + "v", "text": str(v), "expect": it.get("variant_expect", it["expect"])})
	if opts.has("limit"):
		out = out.slice(0, int(opts["limit"]))
	return out


func _make_runner(name: String, opts: Dictionary, interp: Interpreter) -> Dictionary:
	var model: String = opts.get("model", "")
	match name:
		"mock":
			var p := MockProvider.new()
			return {"run": func(w, t): return interp.interpret(p, w, t)}
		"claude_code":
			var p := ClaudeCodeProvider.new("", model)
			var why := p.availability()
			if not why.is_empty():
				return {"error": why}
			return {"run": func(w, t): return interp.interpret(p, w, t)}
		"gemini":
			var p := GeminiProvider.new(model)
			var why := p.availability()
			if not why.is_empty():
				return {"error": why}
			return {"run": func(w, t): return interp.interpret(p, w, t)}
		"ollama":
			var p := OllamaProvider.new("", model, float(opts.get("timeout", "600")))
			var why := p.availability()
			if not why.is_empty():
				return {"error": why}
			return {"run": func(w, t): return interp.interpret(p, w, t)}
		"specialisti":
			# --model = filler, --fast = selector (default: the same model)
			var filler := OllamaProvider.new("", model, float(opts.get("timeout", "600")))
			var selector := OllamaProvider.new("", str(opts.get("fast", model)), float(opts.get("timeout", "600")))
			for p in [filler, selector]:
				var why: String = p.availability()
				if not why.is_empty():
					return {"error": why}
			var spec := SpecialistInterpreter.new()
			if not spec.setup(interp.catalog):
				return {"error": "; ".join(spec.errors)}
			return {"run": func(w, t): return spec.interpret(selector, filler, w, t)}
		"chain":
			var chain := AIChain.new(interp)
			chain.gemini = GeminiProvider.new()
			for cfg in _compat_services():
				if cfg.get("enabled", false):
					chain.extra.append(OpenAICompatProvider.new(cfg))
			chain.claude = ClaudeCodeProvider.new()
			chain.local = OllamaProvider.new("", model)
			# D-098: malevolent text and remote failures go to the local
			# models through the specialists
			chain.careful = OllamaProvider.new("", str(opts.get("careful", "gemma4:e4b-it-q4_K_M")), 600.0)
			var spec := SpecialistInterpreter.new()
			if spec.setup(interp.catalog):
				chain.specialist = spec
			chain.book.load_file(RECIPES_PATH)
			chain.learn = opts.has("learn")
			return {"chain": chain, "run": func(w, t): return chain.interpret(w, t)}
	if name.begins_with("compat:"):
		# --provider=compat:groq [--model=...]: one service from ai.compat_services,
		# measured even when not enabled (D-019: enabled only after the suite).
		var service := name.substr(7)
		for cfg in _compat_services():
			if str(cfg.get("name", "")) == service:
				var c: Dictionary = cfg.duplicate()
				if not model.is_empty():
					c["model"] = model
				var p := OpenAICompatProvider.new(c)
				var why := p.availability()
				if not why.is_empty():
					return {"error": why}
				return {"run": func(w, t): return interp.interpret(p, w, t)}
		return {"error": "servizio non presente in ai.compat_services: %s" % service}
	return {"error": "provider sconosciuto: %s" % name}


func _compat_services() -> Array:
	var cfg: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/defaults/config.json"))
	if typeof(cfg) != TYPE_DICTIONARY:
		return []
	return cfg.get("ai", {}).get("compat_services", [])
