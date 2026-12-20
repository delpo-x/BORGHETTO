extends RefCounted
## Courtship of a villager by the player, v1 (D-032, D-035). The stage lives
## in the villager's relation to the player (relation["romance"]): "" none,
## dating, couple, living, married, ex. Each action moves between stages when
## the villager consents: warmth and familiarity towards the player and the
## villager's attraction to the player's looks (D-034) must all reach the
## step's thresholds. No dice. Never with a minor. Pure: returns the
## effects, the caller applies them.

const PATH := "res://data/definitions/social/courtship.json"

var errors: PackedStringArray = PackedStringArray()
var data: Dictionary = {}

## Steps with no surprise (D-036): a break-up and a separation are the
## player's own decision; a reconciliation asks for its warmth, no less.
const UNILATERAL := ["break_up", "separate", "reconcile"]


func load_default() -> bool:
	return load_text(FileAccess.get_file_as_string(PATH))


func load_text(text: String) -> bool:
	errors.clear()
	var d: Variant = JSON.parse_string(text)
	if typeof(d) != TYPE_DICTIONARY or int(d.get("schema_version", -1)) != 1:
		errors.append("corteggiamento: JSON non valido o schema_version non supportata")
		return false
	for k in ["min_age", "fail_warmth", "partner_extra", "faithful_honesty", "stages", "actions", "lines"]:
		if not d.has(k):
			errors.append("corteggiamento: manca '%s'" % k)
	if not errors.is_empty():
		return false
	for a: Dictionary in d["actions"]:
		if a.has("to") and not d["stages"].has(a["to"]):
			errors.append("corteggiamento: tappa sconosciuta '%s'" % a["to"])
		if (d["lines"].get(a["id"] + "_ok", []) as Array).is_empty():
			errors.append("corteggiamento: mancano le battute '%s_ok'" % a["id"])
	if not errors.is_empty():
		return false
	data = d
	return true


static func stage(rel: Dictionary) -> String:
	return str(rel.get("romance", ""))


## `me_f`: the player is a woman; `them_f`: the other one is (for the stages
## a death leaves, which say it from the player's side).
func stage_label(rel: Dictionary, me_f := false, them_f := false) -> String:
	var ended: Dictionary = (data.get("ended", {}) as Dictionary).get("labels", {})
	if ended.has(stage(rel)):
		return str(ended[stage(rel)][int(me_f if stage(rel) == "widowed" else them_f)])
	return str(data["stages"].get(stage(rel), ""))


## P3 A: after a break-up the ex is cold until `rel["cold_until"]`: no step
## back to dating before that `day` (-1: not checked).
static func cold(rel: Dictionary, day: int) -> bool:
	return day >= 0 and int(rel.get("cold_until", -1)) > day


## Actions offered now, {id, label}. None with a minor.
## `bound_to`: who the player already has an official bond with, "" if nobody.
func available(npc: Dictionary, rel: Dictionary, bound_to: String = "", day := -1) -> Array:
	var out: Array = []
	if int(npc["age"]) < int(data["min_age"]):
		return out
	for a: Dictionary in data["actions"]:
		if stage(rel) in (a["from"] as Array) and not _barred(a, npc, bound_to) and not (a.get("to", "") == "dating" and cold(rel, day)):
			out.append({"id": a["id"], "label": a["label"]})
	return out


## Would a step towards an official bond with `npc` be offered, were the
## player free? Then the dialogue says why it is not.
func held_back(npc: Dictionary, rel: Dictionary, bound_to: String) -> bool:
	if int(npc["age"]) < int(data["min_age"]):
		return false
	for a: Dictionary in data["actions"]:
		if stage(rel) in (a["from"] as Array) and _barred(a, npc, bound_to):
			return true
	return false


## Texts of real cohabitation (data cohabit), "" if missing.
func cohabit_text(key: String) -> String:
	return str((data.get("cohabit", {}) as Dictionary).get(key, ""))


func official_line() -> String:
	return str((data.get("official", {}) as Dictionary).get("line", ""))


## A step towards an official bond while the player has one with somebody else.
func _barred(a: Dictionary, npc: Dictionary, bound_to: String) -> bool:
	var stages: Array = (data.get("official", {}) as Dictionary).get("stages", [])
	return bound_to != "" and bound_to != str(npc.get("id", "")) and stages.has(str(a.get("to", "")))


## Resolves `action` by the player on `npc`.
## ctx: rel (npc -> player relation), attraction (int, npc towards player),
## tried (bool, already tried today), seed, day, bound_to (see available),
## homeless (the player has no flat of their own to live in together).
## Returns {valid, ok, stage, warmth, familiarity, text, needs, have}:
## stage is the new stage, warmth/familiarity the deltas to apply.
func resolve(action: String, npc: Dictionary, ctx: Dictionary) -> Dictionary:
	var rel: Dictionary = ctx.get("rel", {})
	var res := {"valid": false, "ok": false, "stage": stage(rel), "warmth": 0, "familiarity": 0,
		"text": "", "needs": {}, "have": {}, "exception": ""}
	if int(npc["age"]) < int(data["min_age"]):
		res["text"] = _line("minor", npc, ctx)
		return res
	var def: Dictionary = {}
	for a: Dictionary in data["actions"]:
		if a["id"] == action:
			def = a
	if def.is_empty() or not stage(rel) in (def["from"] as Array):
		return res
	if _barred(def, npc, str(ctx.get("bound_to", ""))):
		res["text"] = official_line()
		return res
	if def.get("to", "") == "dating" and cold(rel, int(ctx.get("day", -1))):
		res["text"] = _line("invite_no", npc, ctx)
		return res
	if ctx.get("homeless", false) and (action == "come_live" or def.get("to", "") == "living"):
		res["text"] = _line("no_home", npc, ctx)  # Complete SP 4: never in the first home
		return res
	if ctx.get("tried", false):
		res["text"] = _line("already", npc, ctx)
		return res
	res["valid"] = true
	var have := {"warmth": int(rel.get("warmth", 0)), "familiarity": int(rel.get("familiarity", 0)),
		"attraction": int(ctx.get("attraction", 0))}
	res["have"] = have
	# Someone with a partner of their own is harder to win, and the honest
	# ones refuse outright (D-032: betrayal is possible, not easy).
	var taken := str(npc.get("partner", "")) != "" and not action in ["break_up", "separate"]
	if taken and int(npc["traits"].get("honesty", 50)) >= int(data["faithful_honesty"]):
		res["warmth"] = int(data["fail_warmth"])
		res["text"] = _line("faithful", npc, ctx)
		return res
	var needs := {}
	for k: String in def["needs"]:
		needs[k] = int(def["needs"][k]) + (int(data["partner_extra"]) if taken else 0)
	res["needs"] = needs
	var ok := true
	for k: String in needs:
		if int(have.get(k, 0)) < int(needs[k]):
			ok = false
	# Rare surprises (D-036): the norm holds, with the odd exception.
	var ex: Dictionary = data.get("exceptions", {})
	if def.has("to") and not action in UNILATERAL and not ex.is_empty():
		var roll := absi(hash([int(ctx.get("seed", 0)), npc["id"], action, int(ctx.get("day", 0)), "surprise"])) % 100
		if not ok and roll < int(ex["spark"]) and int(have["attraction"]) > 0:
			ok = true
			res["exception"] = "spark"
		elif ok and roll >= 100 - int(ex["cold_feet"]):
			ok = false
			res["exception"] = "cold_feet"
	res["ok"] = ok
	if ok:
		res["warmth"] = int(def.get("ok_warmth", 0))
		res["familiarity"] = int(def.get("ok_familiarity", 0))
		if def.has("to"):
			res["stage"] = str(def["to"])
	else:
		res["warmth"] = int(data["fail_warmth"])
	res["text"] = _line(str(res["exception"]) if res["exception"] != "" else action + ("_ok" if ok else "_no"), npc, ctx)
	return res


## Debug: what was needed and what there was.
static func explain(r: Dictionary) -> String:
	var parts := PackedStringArray()
	for k: String in r["needs"]:
		parts.append("%s %d/%d" % [k, int(r["have"].get(k, 0)), int(r["needs"][k])])
	var ex := {"spark": " · eccezione: colpo di fulmine", "cold_feet": " · eccezione: ripensamento"}
	return ", ".join(parts) + str(ex.get(r.get("exception", ""), ""))


func _line(key: String, npc: Dictionary, ctx: Dictionary) -> String:
	var options: Array = data["lines"].get(key, ["..."])
	var pick := absi(hash([int(ctx.get("seed", 0)), npc["id"], key, int(ctx.get("day", 0))])) % options.size()
	return str(options[pick])
