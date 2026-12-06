extends "res://tests/framework/test_case.gd"
## Phase 1b: plan validator, recipes, usage manager, provider chain (mock),
## argument escaping and the no-secrets rules (GDD §8, §18, ROADMAP 1b).

const PlanCatalog := preload("res://scripts/ai/plan_catalog.gd")
const PlanValidator := preload("res://scripts/ai/plan_validator.gd")
const WorldSnapshot := preload("res://scripts/ai/world_snapshot.gd")
const RecipeBook := preload("res://scripts/ai/recipe_book.gd")
const UsageMeter := preload("res://scripts/ai/usage_meter.gd")
const Interpreter := preload("res://scripts/ai/interpreter.gd")
const AIChain := preload("res://scripts/ai/ai_chain.gd")
const MockProvider := preload("res://scripts/ai/mock_provider.gd")
const ProcessRunner := preload("res://scripts/ai/process_runner.gd")
const ClaudeCodeProvider := preload("res://scripts/ai/claude_code_provider.gd")
const EvalScorer := preload("res://scripts/ai/eval_scorer.gd")
const GeminiProvider := preload("res://scripts/ai/gemini_provider.gd")
const OpenAICompatProvider := preload("res://scripts/ai/openai_compat_provider.gd")

const LIE_TEXT := "Dico al barista che il sindaco dorme in ufficio"

var catalog: PlanCatalog
var world: WorldSnapshot


func before_each() -> void:
	super.before_each()
	catalog = PlanCatalog.new()
	catalog.load_file()
	world = WorldSnapshot.new()
	world.load_file("res://data/ai_eval/world_fixture.json")


static func _plan(ops: Array, new_entities: Array = []) -> Dictionary:
	return {"intent_summary": "x", "operations": ops, "new_entities": new_entities,
		"questions": [], "refusal": {"reason": "none", "explanation": ""}}


static func _op(op: String, target: String, secondary := "", content := "", means: Array = [], place := "") -> Dictionary:
	return {"op": op, "target": target, "secondary": secondary, "place": place, "means": means, "content": content}


func _lie_plan() -> Dictionary:
	return _plan([_op("mentire", "npc_barista", "npc_sindaco", "il sindaco dorme in ufficio")])


func test_catalog_and_fixture_load() -> void:
	assert_true(catalog.has("mentire"), "catalogo caricato")
	assert_true(world.has("npc_barista"), "mondo di prova caricato")


func test_valid_plan_accepted() -> void:
	var v := PlanValidator.validate(_lie_plan(), catalog, world)
	assert_true(v["ok"], "; ".join(v["errors"]))
	assert_eq(v["kind"], "plan")


func test_unknown_operation_and_entity_rejected() -> void:
	assert_false(PlanValidator.validate(_plan([_op("volare", "npc_barista")]), catalog, world)["ok"])
	assert_false(PlanValidator.validate(_plan([_op("mentire", "npc_fantasma", "", "x")]), catalog, world)["ok"])


func test_required_content_enforced() -> void:
	assert_false(PlanValidator.validate(_plan([_op("mentire", "npc_barista", "npc_sindaco", "")]), catalog, world)["ok"])


func test_phone_needs_known_number() -> void:
	var phone := world.phone_item()
	assert_true(PlanValidator.validate(_plan([_op("parlare", "npc_barista", "", "ciao", [phone])]), catalog, world)["ok"])
	assert_false(PlanValidator.validate(_plan([_op("parlare", "npc_sindaco", "", "ciao", [phone])]), catalog, world)["ok"])


func test_refusal_without_operations_only() -> void:
	var r := _plan([])
	r["refusal"] = {"reason": "impossible", "explanation": "non si può volare"}
	assert_eq(PlanValidator.validate(r, catalog, world)["kind"], "refusal")
	r["operations"] = [_op("osservare", "piazza")]
	assert_false(PlanValidator.validate(r, catalog, world)["ok"])


func test_recipe_roundtrip_validates() -> void:
	var recipe := RecipeBook.from_plan(_lie_plan(), LIE_TEXT, world)
	assert_false(recipe.is_empty())
	var inst := RecipeBook.instantiate(recipe, {"e1": "npc_farmacista", "e2": "npc_prete", "t1": "il prete beve"}, "altro")
	assert_true(inst["ok"])
	var v := PlanValidator.validate(inst["plan"], catalog, world)
	assert_true(v["ok"], "; ".join(v["errors"]))
	assert_eq(inst["plan"]["operations"][0]["target"], "npc_farmacista")
	assert_false(RecipeBook.instantiate(recipe, {"e1": "npc_farmacista"}, "x")["ok"], "parametri mancanti")


func test_recipe_dedup_by_signature() -> void:
	var book := RecipeBook.new()
	assert_true(book.add(RecipeBook.from_plan(_lie_plan(), "a", world)))
	assert_false(book.add(RecipeBook.from_plan(_lie_plan(), "b", world)))
	assert_eq(book.recipes.size(), 1)
	assert_eq(book.recipes[0]["examples"].size(), 2)


func test_usage_meter_reserves_quota_and_backs_off() -> void:
	var m := UsageMeter.new()
	m.low_priority_cap = 2
	m.record(1000.0, "claude_code", true, "")
	m.record(1001.0, "claude_code", true, "")
	assert_false(m.can_call(1002.0, 3)["ok"], "lavoro di fondo fermo")
	assert_true(m.can_call(1002.0, 1)["ok"], "azioni del giocatore ammesse")
	assert_true(m.can_call(1000.0 + UsageMeter.WINDOW_S + 10.0, 3)["ok"], "finestra scaduta")
	m.record(2000.0, "claude_code", false, "limit")
	assert_false(m.can_call(2001.0, 1)["ok"], "dopo il limite si attende")
	var m2 := UsageMeter.new()
	m2.from_dict(m.to_dict())
	assert_eq(m2.events.size(), m.events.size())


func test_chain_uses_claude_learns_then_recipes() -> void:
	var interp := Interpreter.new()
	assert_true(interp.setup(), "; ".join(interp.errors))
	var claude := MockProvider.new()
	claude.responses[LIE_TEXT] = _lie_plan()
	var chain := AIChain.new(interp)
	chain.claude = claude
	chain.clock = func() -> float: return 5000.0
	var r := chain.interpret(world, LIE_TEXT)
	assert_true(r["ok"] and r["validation"]["ok"])
	assert_eq(r["route"], "mock")
	assert_true(r["learned"])
	var recipe_id: String = chain.book.recipes[0]["id"]
	var local := MockProvider.new()
	local.responses["Dico al prete che il farmacista beve"] = {"recipe_id": recipe_id, "confidence": 0.9, "params": [
		{"name": "e1", "value": "npc_prete"}, {"name": "e2", "value": "npc_farmacista"}, {"name": "t1", "value": "il farmacista beve"}]}
	chain.local = local
	claude.mode = "fail"  # remote providers down: recipes take over (D-018)
	var calls_before := claude.calls + 1
	var r2 := chain.interpret(world, "Dico al prete che il farmacista beve")
	assert_eq(r2["route"], "recipes")
	assert_true(r2["validation"]["ok"])
	assert_eq(claude.calls, calls_before, "Claude tentato una volta, poi ricette")


func test_chain_degrades_to_menu() -> void:
	var interp := Interpreter.new()
	interp.setup()
	var chain := AIChain.new(interp)
	var broken := MockProvider.new()
	broken.mode = "limit"
	chain.claude = broken
	chain.clock = func() -> float: return 10.0
	var r := chain.interpret(world, "qualcosa")
	assert_eq(r["route"], "menu")
	assert_false(r["ok"])
	assert_false(chain.meter.can_call(11.0, 1)["ok"], "limite registrato")
	broken.mode = "garbage"
	chain.meter = UsageMeter.new()
	assert_eq(chain.interpret(world, "qualcosa")["route"], "menu", "risposta non valida")


func test_claude_output_parsing() -> void:
	var ok := ClaudeCodeProvider.parse_output({"stdout": JSON.stringify({"type": "result", "subtype": "success", "is_error": false, "structured_output": {"a": 1}, "total_cost_usd": 0.01}), "exit_code": 0, "elapsed_ms": 5})
	assert_true(ok["ok"])
	assert_eq(ok["value"]["a"], 1)
	var lim := ClaudeCodeProvider.parse_output({"stdout": JSON.stringify({"subtype": "success", "is_error": true, "result": "Claude AI usage limit reached|1700000000"}), "exit_code": 1, "elapsed_ms": 5})
	assert_eq(lim["error_kind"], "limit")
	assert_eq(ClaudeCodeProvider.parse_output({"timed_out": true, "elapsed_ms": 9})["error_kind"], "timeout")


func test_windows_argument_escaping() -> void:
	assert_eq(ProcessRunner.windows_escape(""), "\"\"")
	assert_eq(ProcessRunner.windows_escape("a\"b"), "a\\\"b")
	assert_eq(ProcessRunner.windows_escape("c:\\dir\\"), "c:\\dir\\")
	assert_eq(ProcessRunner.windows_escape("c:\\my dir\\"), "c:\\my dir\\\\")


func test_scorer_matches_expectations() -> void:
	var res := {"ok": true, "plan": _lie_plan(), "validation": {"ok": true, "kind": "plan", "errors": []}}
	assert_true(EvalScorer.score(res, {"ops": [["mentire", "informare"]], "targets": ["npc_barista"]})["correct"])
	assert_false(EvalScorer.score(res, {"ops": [["rubare"]]})["correct"])


func test_no_secrets_in_ai_files() -> void:
	# GDD §14: no keys in res://. Only names of variables may appear.
	for dir in ["res://scripts/ai", "res://data/definitions/ai", "res://data/ai_eval", "res://data/defaults"]:
		for f in DirAccess.get_files_at(dir):
			var text := FileAccess.get_file_as_string(dir.path_join(f))
			assert_false("sk-ant-" in text, "chiave in %s" % f)


func test_chain_order_gemini_then_claude() -> void:
	var interp := Interpreter.new()
	interp.setup()
	var chain := AIChain.new(interp)
	var g := MockProvider.new()
	g.responses[LIE_TEXT] = _lie_plan()
	var c := MockProvider.new()
	c.responses[LIE_TEXT] = _lie_plan()
	chain.gemini = g
	chain.claude = c
	chain.clock = func() -> float: return 100.0
	chain.interpret(world, LIE_TEXT)
	assert_eq(g.calls, 1)
	assert_eq(c.calls, 0, "Claude non usato se Gemini riesce")
	g.mode = "limit"
	var r := chain.interpret(world, LIE_TEXT)
	assert_eq(c.calls, 1, "Claude subentra a Gemini")
	assert_true(r["validation"]["ok"])
	assert_false(chain.meter.can_call(101.0, 1, "gemini")["ok"], "Gemini in pausa")
	assert_true(chain.meter.can_call(101.0, 1, "claude_code")["ok"], "Claude non toccato")


func test_gemini_response_parsing() -> void:
	var body := {"candidates": [{"content": {"parts": [{"text": JSON.stringify({"a": 2})}]}}], "usageMetadata": {"promptTokenCount": 5}}
	var ok := GeminiProvider.parse_response({"ok": true, "status": 200, "body": JSON.stringify(body), "elapsed_ms": 3})
	assert_true(ok["ok"])
	assert_eq(int(ok["value"]["a"]), 2)
	assert_eq(GeminiProvider.parse_response({"ok": false, "status": 429, "error": "quota", "elapsed_ms": 1})["error_kind"], "limit")


func test_compat_provider_needs_model_and_key() -> void:
	var p := OpenAICompatProvider.new({"name": "x", "base_url": "https://example.invalid/v1", "model": "", "key_env": "BORGO_TEST_NO_SUCH_VAR"})
	assert_false(p.availability().is_empty(), "modello mancante")
	p.model = "m"
	assert_false(p.availability().is_empty(), "variabile assente")
	assert_eq(p.call_json("s", "u", {})["error_kind"], "unavailable")


func test_compat_response_parsing() -> void:
	var body := {"model": "m", "choices": [{"message": {"content": "```json\n" + JSON.stringify({"a": 3}) + "\n```"}}], "usage": {"prompt_tokens": 7}}
	var ok := OpenAICompatProvider.parse_response("groq", {"ok": true, "status": 200, "body": JSON.stringify(body), "elapsed_ms": 2})
	assert_true(ok["ok"])
	assert_eq(int(ok["value"]["a"]), 3)
	assert_eq(ok["provider"], "groq")
	assert_eq(OpenAICompatProvider.parse_response("groq", {"ok": false, "status": 429, "error": "rate", "elapsed_ms": 1})["error_kind"], "limit")


func test_pool_order_busy_and_voice() -> void:
	var interp := Interpreter.new()
	interp.setup()
	var chain := AIChain.new(interp)
	var g := MockProvider.new()
	var free1 := OpenAICompatProvider.new({"name": "groq"})
	var c := MockProvider.new()
	c.responses[LIE_TEXT] = _lie_plan()
	chain.gemini = g
	chain.extra = [free1]
	chain.claude = c
	var names: Array = []
	for s in chain.remotes():
		names.append(s[0])
	assert_eq(names, ["gemini", "groq", "claude_code"])
	# Gemini busy with another request: the pool skips it without calling it.
	chain._busy["gemini"] = 1
	chain.clock = func() -> float: return 50.0
	var r := chain.interpret(world, LIE_TEXT)
	assert_eq(g.calls, 0, "Gemini occupato saltato")
	assert_eq(r["route"], "mock")
	assert_eq(int(chain._busy.get("claude_code", 0)), 0, "provider rilasciato")
	var v1 := chain.voice_order_for("npc_barista")
	assert_eq(v1.size(), 3)
	assert_eq(v1[0][0], chain.voice_order_for("npc_barista")[0][0], "voce stabile")
