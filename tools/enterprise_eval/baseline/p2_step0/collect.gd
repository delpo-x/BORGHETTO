extends SceneTree
## P1 analysis: five years of the fake town with products; dumps JSON. Reads only.

const Caps := preload("res://scripts/enterprise/capabilities.gd")
const FakeTown := preload("res://tests/support/fake_town.gd")
const Drive := preload("res://tests/support/services_drive.gd")


func _initialize() -> void:
	var sd := int(OS.get_environment("SEED"))
	var caps := Caps.new()
	caps.load_default()
	var pr: RefCounted = preload("res://scripts/enterprise/products.gd").new()
	pr.load_default()
	pr.bind(caps)
	var town := FakeTown.new(60, sd)
	var d := Drive.new(town, caps)
	d.found_freely = true
	var hh0 := {}
	for hh: String in town.wear_of:
		hh0[hh] = town.balance(hh)
	var pieces := {}  # id: [prod, since]
	var ages: Array = []  # [prod, age days, sold?]
	var books := {}  # firm: totals
	var seen_by := {}  # product: max households that knew it while on sale
	var interest_hh := {}
	var all_firms := {}  # product: max people with a matching interest
	for wk in 260:
		var sold_before := {}
		for pid: String in d.s.get("products", {}):
			sold_before[pid] = int(d.s["products"][pid]["sold"])
		d.week()
		var now := {}
		for id: String in d.s["pieces"]:
			var p: Dictionary = d.s["pieces"][id]
			if p.get("prod", "") != "" and p["owner"] == d.s.get("products", {}).get(p["prod"], {}).get("firm", ""):
				now[id] = true
				if not pieces.has(id):
					pieces[id] = [p["prod"], int(p["since"])]
		var sold_now := {}
		for pid: String in d.s.get("products", {}):
			sold_now[pid] = int(d.s["products"][pid]["sold"]) - int(sold_before.get(pid, 0))
		for id: String in pieces.keys():
			if not now.has(id):
				var pid: String = pieces[id][0]
				var is_sale: bool = int(sold_now.get(pid, 0)) > 0
				if is_sale:
					sold_now[pid] = int(sold_now[pid]) - 1
				ages.append([pid, town.day() - int(pieces[id][1]), is_sale])
				pieces.erase(id)
		for fid: String in d.s["firms"]:
			var bk: Array = d.s["firms"][fid]["book"]
			if bk.is_empty() or int(bk.back()["day"]) != town.day():
				continue
			var l: Dictionary = bk.back()
			var t: Dictionary = books.get_or_add(fid, {"weeks": 0, "sales": 0, "materials": 0, "tools": 0, "wages": 0, "owners": 0, "written_off": 0, "hours": 0.0, "cash_min": 1 << 40})
			t["weeks"] += 1
			for k: String in ["sales", "materials", "tools", "wages", "written_off"]:
				t[k] += int(l.get(k, 0))
			t["owners"] += int(l.get("owners", 0)) if typeof(l.get("owners")) in [TYPE_INT, TYPE_FLOAT] else 0
			t["hours"] += float(l.get("hours", 0.0))
			t["cash_min"] = mini(int(t["cash_min"]), int(l["cash"]))
		for f: Dictionary in d.reg["firms"]:
			if f.get("mode", "") == "orders" and not all_firms.has(f["id"]):
				all_firms[f["id"]] = {"id": f["id"], "prod": d.s.get("lines", {}).has(f["id"]), "opened": int(f["opened"]), "closed": -1, "why": "", "plan": Registry_titles(d, f), "owner": f["owner"], "account": f["account"]}
		for c: Array in d.closed:
			if all_firms.has(c[0]) and int(all_firms[c[0]]["closed"]) < 0:
				all_firms[c[0]]["closed"] = town.day()
				all_firms[c[0]]["why"] = c[1]
		var interested: Dictionary = {}
		for who: String in d.s.get("interest", {}):
			for k: String in d.s["interest"][who]:
				interested[k] = int(interested.get(k, 0)) + 1
		for pid: String in d.s.get("products", {}):
			var p: Dictionary = d.s["products"][pid]
			if p["state"] != "active" and p["state"] != "liquidating":
				continue
			var n := 0
			for hh: String in d.s.get("known", {}):
				if d.s["known"][hh].has(pid):
					n += 1
			seen_by[pid] = maxi(int(seen_by.get(pid, 0)), n)
			var k: String = "replace:" + str(p["kind"]) if p["fn"] == "replace" else str(p["fn"])
			interest_hh[pid] = maxi(int(interest_hh.get(pid, 0)), int(interested.get(k, 0)))
	var firms := []
	for id: String in all_firms:
		var f: Dictionary = all_firms[id]
		var cap := 0
		for x: Array in town.paid:
			if x[2] == f["account"] and x[4] == "capitale":
				cap += int(x[3])
		f["book"] = books.get(id, {})
		f["capital"] = cap
		f["state"] = "open" if int(f["closed"]) < 0 else "closed"
		firms.append(f)
	var buys := []
	for x: Array in town.paid:
		if str(x[4]).begins_with("acquisto: "):
			buys.append([x[0], x[1], x[3]])
	var hh := {}
	for h: String in town.wear_of:
		hh[h] = [hh0[h], town.balance(h), town.reserve(h), town.free_spend(h), town.has_kids(h)]
	var out := {"seed": sd, "products": d.s.get("products", {}), "ages": ages, "firms": firms, "buys": buys, "hh": hh, "seen_by": seen_by, "interest": interest_hh,
		"why_not": d.s.get("why_not", {}), "closed": d.closed, "hour": town.hour_value("wood", 60.0), "crafts": town.crafts.keys().map(func(f: String) -> Array: return [f, town.balance(town.crafts[f]["who"])])}
	var fa := FileAccess.open(OS.get_environment("OUT"), FileAccess.WRITE)
	fa.store_string(JSON.stringify(out))
	quit()


func Registry_titles(d: RefCounted, f: Dictionary) -> Array:
	return f["services"].map(func(id: String) -> String: return d.reg["services"][id]["def"]["title"])
