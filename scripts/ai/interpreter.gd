extends RefCounted
## Intention interpreter (GDD §18.3, step 2): builds prompts, calls a provider
## (anything with call_json(system, user, schema)), validates the plan.
## Also the recipe path (§8.7): the local model picks and fills a recipe.

const PlanCatalog := preload("res://scripts/ai/plan_catalog.gd")
const PlanValidator := preload("res://scripts/ai/plan_validator.gd")
const WorldSnapshot := preload("res://scripts/ai/world_snapshot.gd")
const RecipeBook := preload("res://scripts/ai/recipe_book.gd")

const PROMPT_PATH := "res://data/definitions/ai/interpreter_prompt.txt"
const RECIPE_PROMPT_PATH := "res://data/definitions/ai/recipe_prompt.txt"

var catalog: PlanCatalog = PlanCatalog.new()
var system_prompt := ""
var recipe_prompt := ""
var schema: Dictionary = {}
var errors: PackedStringArray = PackedStringArray()


func setup() -> bool:
	errors.clear()
	if not catalog.load_file():
		errors.append_array(catalog.errors)
		return false
	var template := FileAccess.get_file_as_string(PROMPT_PATH)
	if not "{CATALOG}" in template:
		errors.append("prompt dell'interprete mancante o senza {CATALOG}")
		return false
	system_prompt = template.replace("{CATALOG}", catalog.to_prompt_text())
	recipe_prompt = FileAccess.get_file_as_string(RECIPE_PROMPT_PATH)
	if recipe_prompt.is_empty():
		errors.append("prompt delle ricette mancante")
		return false
	schema = catalog.plan_schema()
	return true


static func user_prompt(world: WorldSnapshot, channel: String, text: String) -> String:
	return "CONTESTO DEL MONDO (JSON):\n%s\n\nCANALE: %s\nINTENZIONE: %s" % [world.to_prompt_text(), channel, text]


## Free interpretation by a provider. Adds "plan", "validation", "route".
func interpret(provider: RefCounted, world: WorldSnapshot, text: String, channel: String = "intenzione") -> Dictionary:
	var res: Dictionary = provider.call_json(system_prompt, user_prompt(world, channel, text), schema)
	res["route"] = res.get("provider", "")
	res["plan"] = res.get("value")
	if res["ok"]:
		res["validation"] = PlanValidator.validate(res["value"], catalog, world)
	else:
		res["validation"] = {"ok": false, "kind": "", "errors": PackedStringArray([res["error"]])}
	return res


## Recipe path: the provider chooses a recipe and fills its parameters.
## Adds "recipe_id", "confidence", "plan", "validation", "route" = "recipes".
func match_recipe(provider: RefCounted, book: RecipeBook, world: WorldSnapshot, text: String, min_confidence: float) -> Dictionary:
	var user := "RICETTE (JSON):\n%s\n\nCONTESTO DEL MONDO (JSON):\n%s\n\nINTENZIONE: %s" % [book.to_prompt_text(), world.to_prompt_text(), text]
	var res: Dictionary = provider.call_json(recipe_prompt, user, RecipeBook.match_schema())
	res["route"] = "recipes"
	res["recipe_id"] = ""
	res["confidence"] = 0.0
	res["plan"] = null
	if not res["ok"]:
		res["validation"] = {"ok": false, "kind": "", "errors": PackedStringArray([res["error"]])}
		return res
	var v: Variant = res["value"]
	if typeof(v) != TYPE_DICTIONARY:
		return _recipe_fail(res, "risposta del classificatore non valida")
	var rid := str(v.get("recipe_id", ""))
	res["recipe_id"] = rid
	res["confidence"] = float(v.get("confidence", 0.0))
	if rid.is_empty():
		return _recipe_fail(res, "nessuna ricetta adatta")
	if res["confidence"] < min_confidence:
		return _recipe_fail(res, "confidenza %.2f sotto la soglia %.2f" % [res["confidence"], min_confidence])
	var recipe := book.find(rid)
	if recipe.is_empty():
		return _recipe_fail(res, "ricetta inesistente: %s" % rid)
	var params := {}
	for p in v.get("params", []):
		if typeof(p) == TYPE_DICTIONARY:
			params[str(p.get("name", ""))] = str(p.get("value", ""))
	var inst := RecipeBook.instantiate(recipe, params, text)
	if not inst["ok"]:
		return _recipe_fail(res, "; ".join(inst["errors"]))
	res["plan"] = inst["plan"]
	res["validation"] = PlanValidator.validate(inst["plan"], catalog, world)
	return res


static func _recipe_fail(res: Dictionary, why: String) -> Dictionary:
	res["ok"] = false
	res["error"] = why
	res["error_kind"] = "no_match"
	res["validation"] = {"ok": false, "kind": "", "errors": PackedStringArray([why])}
	return res
