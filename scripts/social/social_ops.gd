extends RefCounted
## Social operations v1, composed from the menu (GDD §18.4, §18.5; D-023
## in §3.6). The player has no social abilities: they pick levers, and the
## game keeps only the levers that are true (the player really knows that
## fact about the villager). Strength = base + per_lever x levers. A lie is
## a false lever: the villager's social insight may catch it.
## Chance = 50 + (strength - defense) / 2 + relation modifiers, clamped.
## The roll comes from a hash of world seed, villager, operation, target and
## game day, so trying again the same day could not change it: it is refused.
## Pure: returns the effects, the caller applies them.
##
## Operations now: ask_about (what the villager knows of a third person),
## good_word (the villager speaks well of the player to a third person).

const Dialogue := preload("res://scripts/social/dialogue.gd")
const PATH := "res://data/definitions/social/operations.json"

var errors: PackedStringArray = PackedStringArray()
var data: Dictionary = {}


func load_default() -> bool:
	return load_text(FileAccess.get_file_as_string(PATH))


func load_text(text: String) -> bool:
	errors.clear()
	var json := JSON.new()
	if json.parse(text) != OK or typeof(json.data) != TYPE_DICTIONARY:
		errors.append("operazioni sociali: JSON non valido")
		return false
	data = json.data
	if int(data.get("schema_version", -1)) != 1:
		errors.append("operazioni sociali: schema_version non supportata")
		return false
	for k in ["strength", "chance", "relation", "operations", "levers", "lie", "lines"]:
		if not data.has(k):
			errors.append("operazioni sociali: manca '%s'" % k)
	if not errors.is_empty():
		return false
	for key in ["ask_about_ok", "ask_about_no", "ask_about_stranger", "good_word_ok", "good_word_no",
			"good_word_stranger", "caught", "already", "self"]:
		if (data["lines"].get(key, []) as Array).is_empty():
			errors.append("operazioni sociali: mancano le battute '%s'" % key)
	return errors.is_empty()


func operations() -> Array:
	return data["operations"]


## Levers the player can honestly use with this villager, {id, label}.
## `known` is what the player learned about the villager; `rel` the
## villager's relation to the player.
func levers_for(known: Array, rel: Dictionary) -> Array:
	var out: Array = []
	for l: Dictionary in data["levers"]:
		if l.has("needs") and not (l["needs"] in known):
			continue
		if l.has("needs_familiarity") and int(rel.get("familiarity", 0)) < int(l["needs_familiarity"]):
			continue
		out.append({"id": l["id"], "label": l["label"]})
	return out


## Resolves `op` by the player on `npc` about `target`.
## ctx: people_by_id, workplaces, seed, day, known (Array: what the player
## knows of npc), rel (npc -> player relation), tried (bool: already tried
## today), caught_before (bool: npc once caught the player lying),
## describe_facts (Callable(target) -> String, what npc can tell).
## Returns {valid, ok, chance, text, learn: {id: [facts]}, warmth: {id: delta}, caught}.
func resolve(op: String, npc: Dictionary, target: Dictionary, levers: Array, ctx: Dictionary) -> Dictionary:
	var res := {"valid": false, "ok": false, "chance": 0, "text": "", "learn": {}, "warmth": {}, "caught": false}
	var tname := "%s %s" % [target.get("first_name", "?"), target.get("surname", "")]
	if target.is_empty() or target["id"] == npc["id"]:
		res["text"] = _line("self", npc, tname, "", ctx)
		return res
	var op_def: Dictionary = {}
	for o: Dictionary in data["operations"]:
		if o["id"] == op:
			op_def = o
	if op_def.is_empty():
		return res
	if ctx.get("tried", false):
		res["text"] = _line("already", npc, tname, "", ctx)
		return res
	if Dialogue.relation(npc, target, ctx["people_by_id"], ctx.get("workplaces", {})).is_empty():
		res["text"] = _line(op + "_stranger", npc, tname, "", ctx)
		return res
	res["valid"] = true
	# Only true levers count; anything else the menu could send is dropped.
	var allowed := PackedStringArray()
	for l: Dictionary in levers_for(ctx.get("known", []), ctx.get("rel", {})):
		allowed.append(l["id"])
	var true_levers := 0
	for id in levers:
		if id in allowed:
			true_levers += 1
	var s: Dictionary = data["strength"]
	var strength := mini(int(s["max"]), int(s["base"]) + int(s["per_lever"]) * true_levers)
	var insight := int(npc.get("social", {}).get("social_insight", 50))
	if data["lie"]["id"] in levers:
		# Caught once, the villager is on guard against the player's lies.
		if ctx.get("caught_before", false):
			insight += int(data.get("caught_before_insight", 0))
		var detect := _clamp(50 + (insight - strength) / 2)
		res["chance"] = 100 - detect
		if _roll(ctx, npc, op + "_lie", target) <= detect:
			res["caught"] = true
			res["warmth"] = {npc["id"]: int(data["caught_lying_warmth"])}
			res["text"] = _line("caught", npc, tname, "", ctx)
			return res
		strength = mini(int(s["max"]), strength + int(s["per_lever"]))
	var defense := 50
	if op_def["defense"] == "social_insight":
		defense = insight + (int(npc["traits"].get(op_def.get("defense_trait", ""), 50)) - 50) / 5
	var rel: Dictionary = ctx.get("rel", {})
	var r: Dictionary = data["relation"]
	var mods := clampi(int(rel.get("warmth", 0)) / int(r["warmth_divisor"]), -int(r["warmth_cap"]), int(r["warmth_cap"]))
	mods += int(rel.get("familiarity", 0)) / int(r["familiarity_divisor"])
	var chance := _clamp(50 + (strength - defense) / 2 + mods)
	res["chance"] = chance
	res["ok"] = _roll(ctx, npc, op, target) <= chance
	var facts := ""
	if res["ok"]:
		match op:
			"ask_about":
				facts = str((ctx["describe_facts"] as Callable).call(target))
				res["learn"] = {target["id"]: ["name", "job", "home"]}
			"good_word":
				res["warmth"] = {target["id"]: int(data["good_word_warmth"])}
	res["text"] = _line(op + ("_ok" if res["ok"] else "_no"), npc, tname, facts, ctx)
	return res


func _clamp(v: int) -> int:
	return clampi(v, int(data["chance"]["min"]), int(data["chance"]["max"]))


## 1..100, fixed for this world, villager, operation, target and day.
static func _roll(ctx: Dictionary, npc: Dictionary, op: String, target: Dictionary) -> int:
	return absi(hash([int(ctx.get("seed", 0)), npc["id"], op, target.get("id", ""), int(ctx.get("day", 0))])) % 100 + 1


func _line(key: String, npc: Dictionary, tname: String, facts: String, ctx: Dictionary) -> String:
	var options: Array = data["lines"].get(key, ["..."])
	var pick := absi(hash([int(ctx.get("seed", 0)), npc["id"], key, int(ctx.get("day", 0))])) % options.size()
	return str(options[pick]).format({"target": tname, "facts": facts}).strip_edges()
