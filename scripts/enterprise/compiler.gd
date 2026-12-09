extends RefCounted
## Checks a service before it is offered and again before every order
## (FASE_2_SERVIZI.md §4). In order: capabilities and parameters exist; every
## step gets what it needs from the ones before; the client ends with a
## measurable effect; nothing of others stays with the firm and no material
## comes from nothing; people, skills, tools and space are there or can be
## bought; title and content limits. Outcome {status, cause, step}:
##   ready | missing_means | missing_engine | invalid, cause always given.
## A service: {title, need, steps: [{do, ...params}]}. Pure.

const ContentGuard := preload("res://scripts/ai/content_guard.gd")

const READY := "ready"
const MEANS := "missing_means"
const ENGINE := "missing_engine"
const INVALID := "invalid"


static func _out(status: String, cause: String, step: int = -1) -> Dictionary:
	return {"status": status, "cause": cause, "step": step}


## `ctx`: {crew: [ids], tools: {name: wear}, cash, space: bool, kind: thing
## of the order or ""}. Without ctx only the definition is checked.
static func check(def: Variant, caps: RefCounted, port: RefCounted, ctx: Dictionary = {}) -> Dictionary:
	if typeof(def) != TYPE_DICTIONARY:
		return _out(INVALID, "not_a_service")
	var title := str(def.get("title", "")).strip_edges()
	if title.length() < 3:
		return _out(INVALID, "no_title")
	var guard := ContentGuard.check(title + " " + str(def.get("about", "")))
	if guard != "":
		return _out(INVALID, "content:" + guard)
	var needs: Dictionary = caps.data["needs"]
	if not needs.has(str(def.get("need", ""))):
		return _out(INVALID, "need:" + str(def.get("need", "")))
	if typeof(def.get("steps")) != TYPE_ARRAY or (def["steps"] as Array).is_empty() or (def["steps"] as Array).size() > 20:
		return _out(INVALID, "no_steps")
	var r := _shape(def, caps, port)
	if r["status"] != READY:
		return r
	r = _flow(def, needs[def["need"]])
	if r["status"] != READY or ctx.is_empty():
		return r
	return _means(def, caps, port, ctx)


## 1. Capabilities and parameters.
static func _shape(def: Dictionary, caps: RefCounted, port: RefCounted) -> Dictionary:
	for i in def["steps"].size():
		var s: Variant = def["steps"][i]
		if typeof(s) != TYPE_DICTIONARY or typeof(s.get("do")) != TYPE_STRING:
			return _out(INVALID, "step_shape", i)
		if not caps.has(s["do"]):
			return _out(ENGINE, "capability:" + str(s["do"]), i)
		var params: Dictionary = caps.spec(s["do"])["params"]
		for k: String in s:
			if k != "do" and not params.has(k):
				return _out(INVALID, "param:%s:%s" % [s["do"], k], i)
		for k: String in params:
			if not s.has(k):
				return _out(INVALID, "missing:%s:%s" % [s["do"], k], i)
			var allowed: Variant = params[k]
			var v := str(s[k])
			if typeof(allowed) == TYPE_ARRAY and not v in allowed:
				return _out(INVALID, "value:%s:%s=%s" % [s["do"], k, v], i)
			if allowed is String and allowed == "skill" and not port.is_skill(v):
				return _out(MEANS if v.is_valid_identifier() else INVALID, "skill_unknown:" + v, i)
			if allowed is String and allowed == "thing" and port.thing(v).is_empty():
				return _out(INVALID, "thing_unknown:" + v, i)
	return _out(READY, "")


## 2-4. What each step receives from the ones before, and the end.
static func _flow(def: Dictionary, need: Dictionary) -> Dictionary:
	var piece := str(need["piece"])  # client, firm, none
	var at := "base"
	var where := "client" if piece == "client" else "none"  # where the piece is
	var custody := false
	var owned := false
	var sold := false
	var done := {}
	for i in def["steps"].size():
		var s: Dictionary = def["steps"][i]
		var d: String = s["do"]
		var reach := where == "firm" or (where == "client" and at == "client")
		if s.has("on") and piece == "none":
			return _out(INVALID, "no_piece:" + d, i)
		match d:
			"travel":
				at = s["to"]
			"collect":
				if piece != "client" or where != "client" or at != "client":
					return _out(INVALID, "collect_without_thing", i)
				where = "firm"
				custody = true
			"acquire":
				if owned:
					return _out(INVALID, "acquire_twice", i)
				if piece == "client" and (where != "client" or at != "client"):
					return _out(INVALID, "acquire_far", i)
				owned = true
				custody = false
				where = "firm"
			"inspect", "clean", "repair":
				if where == "none" or not reach:
					return _out(INVALID, d + "_without_thing", i)
				done[d] = true
			"restore":
				if where != "firm" or at != "base":
					return _out(INVALID, "restore_away_from_bench", i)
				done[d] = true
			"make":
				if at != "base":
					return _out(INVALID, "make_away_from_bench", i)
				if piece != "firm" or owned:
					return _out(INVALID, "make_not_for_sale", i)
				owned = true
				where = "firm"
				done[d] = true
			"teach", "entertain":
				done[d] = true
			"sell":
				if not owned or sold:
					return _out(INVALID, "sell_not_owned", i)
				sold = true
			"deliver":
				if where != "firm" or at != "client":
					return _out(INVALID, "deliver_without_thing", i)
				if owned and not sold:
					return _out(INVALID, "deliver_unsold", i)
				where = "client"
				custody = false
	if custody and where != "client":
		return _out(INVALID, "keeps_client_thing")
	if owned and piece == "client" and not sold:
		return _out(INVALID, "keeps_client_thing")
	var ok := false
	match str(need["effect"]):
		"fixed":
			ok = done.has("repair") and where == "client" and not owned
		"better":
			ok = (done.has("clean") or done.has("restore") or done.has("repair")) and where == "client" and not owned
		"received":
			ok = sold and where == "client"
		"learned":
			ok = done.has("teach")
		"amused":
			ok = done.has("entertain")
	if not ok:
		return _out(INVALID, "no_effect:" + str(need["effect"]))
	return _out(READY, "")


## 5. People, skills, tools, space, money for materials.
static func _means(def: Dictionary, caps: RefCounted, port: RefCounted, ctx: Dictionary) -> Dictionary:
	var floor_level := float(caps.data["min_level"])
	var t: Dictionary = port.thing(str(ctx.get("kind", "")))
	var buy := 0
	var cash := int(ctx.get("cash", 0))
	var tools: Dictionary = ctx.get("tools", {})
	var people: Array = ctx.get("crew", [])
	if people.is_empty():
		return _out(MEANS, "people")
	for i in def["steps"].size():
		var s: Dictionary = def["steps"][i]
		if s.has("skill"):
			var best := 0.0
			for who: String in people:
				best = maxf(best, port.skill(who, s["skill"]))
			if best < floor_level:
				for who: String in port.candidates(s["skill"]).slice(0, 1):
					best = maxf(best, port.skill(who, s["skill"]))
			if best < floor_level:
				return _out(MEANS, "skill:" + str(s["skill"]), i)
		if s.has("thing"):
			t = port.thing(s["thing"])
		var tool: String = caps.tool(s, t)
		if tool != "" and not tools.has(tool):
			if caps.data["tools"][tool]["space"] and not ctx.get("space", false):
				return _out(MEANS, "space:" + tool, i)
			buy += caps.tool_price(tool, port.cpi())
			tools = tools.duplicate()
			tools[tool] = 0.0
		for m: String in caps.materials(s, t):
			buy += caps.material_price(m, port.cpi()) * int(caps.materials(s, t)[m])
	if buy > cash:
		return _out(MEANS, "money:%d" % buy)
	return _out(READY, "")


## A name made of what the service does: "ritiro, riparazione e consegna".
static func label(def: Dictionary, caps: RefCounted) -> String:
	var words: Array = []
	for s: Dictionary in def.get("steps", []):
		var w := str(caps.spec(str(s.get("do", ""))).get("label", ""))
		if w != "" and w != "uscite" and not w in words:
			words.append(w)
	if words.is_empty():
		return ""
	var s: String = words[0] if words.size() == 1 else ", ".join(words.slice(0, -1)) + " e " + str(words[-1])
	return s.substr(0, 1).to_upper() + s.substr(1)
