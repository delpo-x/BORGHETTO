extends SceneTree
## Five years of the fake town of the tests with villagers free to found firms
## of their own ideas (FASE_2_SERVIZI.md, check of the approval). Prints one
## line a year and a summary. SEED=<n> WEEKS=<n>.

const Caps := preload("res://scripts/enterprise/capabilities.gd")
const FakeTown := preload("res://tests/support/fake_town.gd")
const Drive := preload("res://tests/support/services_drive.gd")
const Registry := preload("res://scripts/enterprise/registry.gd")


func _initialize() -> void:
	var sd := int(OS.get_environment("SEED")) if OS.get_environment("SEED") != "" else 1
	var weeks := int(OS.get_environment("WEEKS")) if OS.get_environment("WEEKS") != "" else 260
	var caps := Caps.new()
	caps.load_default()
	var pr: RefCounted = null
	if OS.get_environment("PRODUCTS") != "":  # P1
		pr = preload("res://scripts/enterprise/products.gd").new()
		pr.load_default()
		pr.bind(caps)
	var town := FakeTown.new(60, sd, OS.get_environment("EMPTY") != "")
	var d := Drive.new(town, caps)
	d.found_freely = true
	var start: int = town.total()
	var craft_start := {}
	for f: String in town.crafts:
		craft_start[f] = town.balance(town.crafts[f]["who"])
	var year_paid := {}
	var prev_paid := {}
	for wk in weeks:
		d.week()
		if wk % 52 == 51:
			var open: Array = d.reg["firms"].filter(func(f: Dictionary) -> bool: return f["state"] == "open" and f.get("mode", "") == "orders")
			var per_need := {}
			var paid := {}
			var total_paid := 0
			for f: Dictionary in d.reg["firms"]:
				var n := int(d.s["firms"].get(f["id"], {}).get("paid_n", 0)) - int(prev_paid.get(f["id"], 0))
				prev_paid[f["id"]] = int(d.s["firms"].get(f["id"], {}).get("paid_n", 0))
				if n > 0:
					paid[f["id"]] = n
					total_paid += n
			for f: Dictionary in open:
				for sv: Dictionary in Registry.services_of(d.reg, f):
					per_need[sv["need"]] = int(per_need.get(sv["need"], 0)) + 1
			var hhi := 0.0
			for k: String in paid:
				hhi += pow(float(paid[k]) / maxf(total_paid, 1.0), 2.0)
			var cash: Array = open.map(func(f: Dictionary) -> int: return town.balance(f["account"]))
			cash.sort()
			var debt := town.money.keys().filter(func(a: String) -> bool: return a.begins_with("hh_") and int(town.money[a]) < 0).size()
			print("Y%d aperte %d chiuse %d attive %d per bisogno %s ordini pagati %d HHI %.2f cassa mediana %d famiglie in rosso %d" % [wk / 52 + 1, d.opened.size(), d.closed.size(), open.size(), per_need, total_paid, hhi, cash[cash.size() / 2] if not cash.is_empty() else 0, debt])
	# summary
	var why := {}
	for c: Array in d.closed:
		why[c[1]] = int(why.get(c[1], 0)) + 1
	var lives: Array = []
	for f: Dictionary in d.reg["firms"]:
		if f.get("mode", "") == "orders":
			var end := int(f.get("closed", town.day())) if f["state"] != "open" else town.day()
			lives.append((end - int(f["opened"])) / 7)
	lives.sort()
	var moves := {}
	var reasons := {}
	for m: Dictionary in d.s.get("choices", []):
		moves[m["go"]] = int(moves.get(m["go"], 0)) + 1
		reasons[m["go"] + ":" + str(m["why"]["main"])] = int(reasons.get(m["go"] + ":" + str(m["why"]["main"]), 0)) + 1
	var crafts := {}
	for f: String in town.crafts:
		crafts[f] = town.balance(town.crafts[f]["who"]) - int(craft_start[f])
	var ideas := {}
	for o: Array in d.opened:
		ideas[" + ".join(o[2])] = int(ideas.get(" + ".join(o[2]), 0)) + 1
	print("R soldi creati o persi %d, errori %d %s" % [town.total() - start, d.faults.size(), ", ".join(d.faults.slice(0, 3))])
	print("R chiusure per causa %s, durata in settimane mediana %d massima %d" % [why, lives[lives.size() / 2] if not lives.is_empty() else 0, lives.back() if not lives.is_empty() else 0])
	print("R scelte %s (ultime 300) motivi %s" % [moves, reasons])
	print("R artigiani del paese, guadagno in 5 anni %s" % crafts)
	print("R esiti %s" % d.seen)
	print("R idee aperte %s" % ideas)
	if pr != null:
		var st := {}
		var sold := 0
		var revenue := 0
		var lost := 0
		var fns := {}
		var names: Array = []
		for pid: String in d.s.get("products", {}):
			var p: Dictionary = d.s["products"][pid]
			st[p["state"]] = int(st.get(p["state"], 0)) + 1
			sold += int(p["sold"])
			fns[p["fn"]] = int(fns.get(p["fn"], 0)) + int(p["sold"])
			for h: Array in p["history"]:
				if h[1] == "venduto":
					revenue += int(h[2])
				elif h[1] in ["scaduto", "smaltito", "smaltito alla chiusura"]:
					lost += int(h[2])
			if int(p["sold"]) > 0 and names.size() < 8:
				names.append("%s %d x %d" % [p["name"], int(p["sold"]), int(p["price"])])
		print("R prodotti nati %d stati %s venduti %d per funzione %s incasso %d perdite su scorte %d" % [d.s.get("products", {}).size(), st, sold, fns, revenue, lost])
		print("R non comprati per motivo %s" % d.s.get("why_not", {}))
		print("R esempi %s" % [names])
	quit()
