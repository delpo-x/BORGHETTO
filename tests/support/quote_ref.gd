extends RefCounted
## Frozen copy of Orders.quote and Orders.cost as of 32dca31 (P2 step 4b):
## the split into quote_at/cost_at must give the same answers.

const Orders := preload("res://scripts/enterprise/orders.gd")

## {hours, cost} of doing `def` on `kind` with the crew of `fid`.
static func cost(s: Dictionary, fid: String, caps: RefCounted, port: RefCounted, def: Dictionary, kind: String) -> Dictionary:
	var t := Orders._thing(port, def, kind)
	var lv := Orders.levels(s, fid, port, def, t)
	var h := 0.0
	var c := 0
	for i in def["steps"].size():
		var step: Dictionary = def["steps"][i]
		var hh: float = caps.hours(step, t, float(lv[i]))
		h += hh
		c += int(hh * port.hour_value(str(step.get("skill", "")), float(lv[i])))
		var m: Dictionary = caps.materials(step, t)
		for k: String in m:
			c += caps.material_price(k, port.cpi()) * int(m[k])
	return {"hours": snappedf(h, 0.01), "cost": c}


static func quote(s: Dictionary, fid: String, caps: RefCounted, port: RefCounted, def: Dictionary, kind: String, week_hours: float) -> Dictionary:
	var t := Orders._thing(port, def, kind)
	var lv := Orders.levels(s, fid, port, def, t)
	for i in def["steps"].size():
		if def["steps"][i].has("skill") and float(lv[i]) < float(caps.data["min_level"]):
			return {"price": -1, "cause": "skill:" + str(def["steps"][i]["skill"])}
	var c := cost(s, fid, caps, port, def, kind)
	var weeks := (Orders.backlog(s, fid) + float(c["hours"])) / maxf(week_hours, 1.0)
	var pressure := clampf(1.0 + 0.15 * (weeks - 1.0), 0.85, 1.4)
	var price := int(float(c["cost"]) * (1.0 + float(caps.data["margin"])) * pressure)
	if def["need"] == "want_thing" and not t.is_empty():
		var used: Array = caps.data["used"]
		var share := float(used[1]) if def["steps"].any(func(x: Dictionary) -> bool: return x["do"] in ["restore", "make"]) else float(used[0])
		price = maxi(price, int(float(t["new"]) * port.cpi() * share))
		if price >= int(float(t["new"]) * port.cpi()):
			return {"price": -1, "cause": "dearer_than_new"}
	if weeks > float(caps.data["queue_weeks"]):
		return {"price": -1, "cause": "no_hours"}
	return {"price": price, "hours": c["hours"], "wait": int(ceil(weeks * 7.0)), "cause": ""}
