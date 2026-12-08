extends RefCounted
## The player's diary (D-122). Pure. State:
##   log = [{date: town date, text}] oldest first, plans = [{title, steps:
##   [{text, done}], project (D-127, if any), choice (D-173, if any)}], last = {money, known} at the previous wake-up or {}.

const Projects := preload("res://scripts/social/projects.gd")
const MAX_LOG := 400
const MAX_PLANS := 12
const MAX_STEPS := 12
const MAX_TEXT := 80
## HUD messages worth keeping, by title; refusals are not news.
const KEEP := ["Poliambulatorio", "Il medico", "Attività", "Banca", "Lavoro", "Assunto", "Funerale",
	"Denuncia", "Polizia locale", "Una nascita", "Una notizia", "Promessa", "Un segreto svelato", "Ricorso", "Affitti brevi"]
const REFUSALS := ["Non hai abbastanza", "Non c'è", "Non puoi", "Servono ", "Il direttore scuote", "Il direttore allarga", "Lo sportello", "Il titolare ha", "Su quell'appartamento"]
const FACTS := ["name", "job", "family", "home"]


static func empty() -> Dictionary:
	return {"log": [], "plans": [], "last": {}}


## A saved diary, dropping what is not valid. Old saves have none.
static func from_saved(v: Variant) -> Dictionary:
	var out := empty()
	if typeof(v) != TYPE_DICTIONARY:
		return out
	for e: Variant in _list(v.get("log")):
		if typeof(e) == TYPE_DICTIONARY and e.has("date") and e.has("text"):
			out["log"].append({"date": int(e["date"]), "text": str(e["text"])})
	for pl: Variant in _list(v.get("plans")):
		if typeof(pl) != TYPE_DICTIONARY or not add_plan(out, str(pl.get("title", ""))):
			continue
		if typeof(pl.get("choice")) == TYPE_STRING and pl["choice"] != "":
			out["plans"][-1]["choice"] = pl["choice"]
		var pr := Projects.from_saved(pl.get("project"))
		if not pr.is_empty():
			out["plans"][-1]["project"] = pr
		for s: Variant in _list(pl.get("steps")):
			if typeof(s) == TYPE_DICTIONARY and add_step(out, out["plans"].size() - 1, str(s.get("text", ""))):
				out["plans"][-1]["steps"][-1]["done"] = bool(s.get("done", false))
	var last: Variant = v.get("last")
	if typeof(last) == TYPE_DICTIONARY and last.has("money") and last.has("known"):
		out["last"] = {"money": int(last["money"]), "known": int(last["known"])}
	return out


static func _list(v: Variant) -> Array:
	return v if typeof(v) == TYPE_ARRAY else []


static func note(d: Dictionary, date: int, text: String) -> void:
	text = text.strip_edges()
	if text == "":
		return
	d["log"].append({"date": date, "text": text})
	while d["log"].size() > MAX_LOG:
		d["log"].pop_front()


static func keeps(title: String, text: String) -> bool:
	return title in KEEP and not REFUSALS.any(func(r: String) -> bool: return text.begins_with(r))


## The log by date, newest date first: [{date, lines}].
static func days(d: Dictionary) -> Array:
	var out: Array = []
	for e: Dictionary in d["log"]:
		if out.is_empty() or out[-1]["date"] != e["date"]:
			out.append({"date": e["date"], "lines": []})
		out[-1]["lines"].append(e["text"])
	out.reverse()
	return out


## Changes since the previous wake-up, for the log: {money, known}.
static func since_last(d: Dictionary, money: int, known: int) -> Dictionary:
	var l: Dictionary = d["last"]
	d["last"] = {"money": money, "known": known}
	return {"money": 0, "known": 0} if l.is_empty() else {"money": money - int(l["money"]), "known": known - int(l["known"])}


static func add_plan(d: Dictionary, title: String) -> bool:
	title = title.strip_edges().left(MAX_TEXT)
	if title == "" or d["plans"].size() >= MAX_PLANS:
		return false
	d["plans"].append({"title": title, "steps": []})
	return true


## A new title; steps, helpers, payments and progress stay (D-173).
static func rename(plan: Dictionary, title: String) -> bool:
	title = title.strip_edges().left(MAX_TEXT)
	if title == "":
		return false
	plan["title"] = title
	return true


static func add_step(d: Dictionary, plan: int, text: String) -> bool:
	text = text.strip_edges().left(MAX_TEXT)
	if text == "" or plan < 0 or plan >= d["plans"].size() or d["plans"][plan]["steps"].size() >= MAX_STEPS:
		return false
	d["plans"][plan]["steps"].append({"text": text, "done": false})
	return true


static func plan_done(plan: Dictionary) -> int:
	return (plan["steps"] as Array).filter(func(s: Dictionary) -> bool: return s["done"]).size()


## Everyone who lives in town, plus those gone whom the player knew by name.
## Numbers follow the order of `all`: [{n, id, state: "known", "seen" or "",
## facts, gone}].
static func people(all: Array, knowledge: Dictionary, relations: Dictionary) -> Array:
	var out: Array = []
	var n := 0
	for p: Dictionary in all:
		if p.get("tourist", false):
			continue
		n += 1
		var k: Array = knowledge.get(p["id"], [])
		var gone: bool = p.get("deceased", false)
		var state := "known" if "name" in k else ("seen" if not k.is_empty() or int(relations.get(p["id"], {}).get("familiarity", 0)) > 0 else "")
		if gone and state != "known":
			continue
		out.append({"n": n, "id": p["id"], "state": state, "gone": gone,
			"facts": FACTS.filter(func(f: String) -> bool: return f in k).size()})
	return out
