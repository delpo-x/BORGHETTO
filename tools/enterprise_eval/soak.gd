extends SceneTree
## Lives WEEKS played days with an idle player and checks the town after each.
## Runs on any version of the game, so two versions can be compared.
## Env: WEEKS; OPEN=1 the player opens one business of each kind first;
## KEEP: played day after which the save is copied next to itself as sample.json.
## Never on the real saves: the user folder must contain "fakeapp".
var w: Node
var seen := {}
var bad := 0
const Stock := preload("res://scripts/enterprise/stock.gd")

## Proof A in a real town: the mobile workshop proposed by a villager, run
## by them. Written here, not in the game.
const LAB := [
	{"title": "Laboratorio itinerante: riparazione a domicilio", "need": "broken_thing", "steps": [{"do": "travel", "to": "client"}, {"do": "inspect", "on": "piece", "skill": "repair"}, {"do": "repair", "on": "piece", "skill": "repair"}]},
	{"title": "Laboratorio itinerante: mobili recuperati", "need": "want_thing", "steps": [{"do": "acquire", "on": "piece"}, {"do": "travel", "to": "base"}, {"do": "inspect", "on": "piece", "skill": "repair"}, {"do": "repair", "on": "piece", "skill": "repair"}, {"do": "restore", "on": "piece", "skill": "creativity"}, {"do": "sell", "on": "piece"}, {"do": "travel", "to": "client"}, {"do": "deliver", "on": "piece", "to": "client"}]}]


func _initialize() -> void:
	if not "fakeapp" in OS.get_user_data_dir():
		print("R NO: serve un APPDATA finto")
		quit(1)
		return
	await boot()
	var start := total()
	report("inizio")
	if OS.get_environment("OPEN") != "":
		w.economy = w._purse.pay(w.economy, "fuori", "player", 20000000, "prova", w.clock.day(), 0)["state"]
		for x: Array in [["cafe", "loc_portici_nord"], ["workshop", "loc_via_roma_1"], ["home_sweets", "loc_casa_player"]]:
			w._open_business(x[0], x[1])
		report("aperte")
	var worst := 0
	for d in int(OS.get_environment("WEEKS")):
		var t := Time.get_ticks_msec()
		w.clock.total_minutes = floorf(w.clock.total_minutes / 1440) * 1440 + 1290
		w._sleep_until_morning(false)
		await settle()
		worst = maxi(worst, Time.get_ticks_msec() - t)
		if OS.get_environment("WAKELOG") != "":
			print("W ", d + 1, " ", Time.get_ticks_msec() - t, " ", w._firms.spent)
			w._firms.spent = {}
		if total() != start:
			fail("denaro %d invece di %d" % [total(), start])
			start = total()
		orphans()
		if str(d + 1) == OS.get_environment("KEEP"):
			w.save_world()
			DirAccess.copy_absolute(w._save_path(), w._save_path().get_base_dir() + "/sample.json")
		if d == 0 and OS.get_environment("LAB") != "":
			found_lab()
		if w.enterprise.has("work"):
			for x: String in w._firms._work()["firms"]:
				print("S ", d + 1, " ", x, " ", w._firms._work().get("seen", {}), " ", str(w._firms._work()["firms"][x]["book"].back() if not w._firms._work()["firms"][x]["book"].is_empty() else {}).left(300))
			for a: String in Stock.audit(w._firms._work()):
				fail("servizi: " + a)
		if d % 13 == 12:
			report("g%d" % (d + 1))
			w.save_world()
			var a := snap()
			w.free()
			await boot()
			var b := snap()
			for k: String in a:
				if a[k] != b[k]:
					fail("dopo il caricamento cambia %s: %s" % [k, differ(a[k], b[k])])
	if w.enterprise.has("work"):
		print("R servizi: esiti ", w._firms._work().get("seen", {}), " chiuse ", w._firms._work()["moves"], " scelte ", w.enterprise.get("moves", []).size())
	if w.enterprise.has("work") and w._firms._work().has("lessons"):  # P2 step 4
		var ls: Dictionary = w._firms._work()["lessons"]
		var cyc := {}
		var ses := {}
		var renew := 0
		for c: Dictionary in ls["cycles"].values():
			var k := str(c["state"]) + ("" if c["state"] == "open" else ":" + str(c["why"]))
			cyc[k] = int(cyc.get(k, 0)) + 1
			renew += 1 if c.has("renew_of") else 0
			for wk: Dictionary in c["weeks"].values():
				ses[str(wk.get("state", "?"))] = int(ses.get(str(wk.get("state", "?")), 0)) + 1
		print("R lezioni cicli ", ls["cycles"].size(), " ", cyc, " rinnovi ", renew, " sessioni ", ses, " conti ", ls.get("tally", {}), " pause ", ls.get("pause", {}).size())
		var wish := {}  # step 4b: people waiting for a tutor, by skill and why
		for k: String in ls.get("wish", {}):
			for who: String in ls["wish"][k]:
				var key := k + ":" + str(ls["wish"][k][who]["why"])
				wish[key] = int(wish.get(key, 0)) + 1
		var schools := {}
		for f: Dictionary in w.enterprise["firms"]:
			for d: Dictionary in preload("res://scripts/enterprise/registry.gd").services_of(w.enterprise, f):
				if d.get("need", "") == "learn":
					schools[str(f["state"])] = int(schools.get(str(f["state"]), 0)) + 1
					break
		var thought := {}
		for m: Dictionary in w._firms._work().get("choices", []):
			if "Lezioni" in m["plan"]:
				thought[str(m["go"])] = int(thought.get(str(m["go"]), 0)) + 1
		print("R domanda lezioni ", wish, " imprese di lezioni ", schools, " scelte con lezioni (ultime 300) ", thought)
	if w.enterprise.has("work") and w._firms._work().has("products"):  # P1
		var wk: Dictionary = w._firms._work()
		var st := {}
		var sold := 0
		var lost := 0
		var ex: Array = []
		for pid: String in wk["products"]:
			var p: Dictionary = wk["products"][pid]
			st[p["state"]] = int(st.get(p["state"], 0)) + 1
			sold += int(p["sold"])
			for h: Array in p["history"]:
				if str(h[1]).begins_with("smaltito") or h[1] == "scaduto":
					lost += int(h[2])
			if ex.size() < 6:
				ex.append("%s %d x %d" % [p["name"], int(p["sold"]), int(p["price"])])
		print("R prodotti ", wk["products"].size(), " stati ", st, " venduti ", sold, " perdite ", lost, " no ", wk.get("why_not", {}), " es ", ex)
	print("R fine problemi ", bad, " risveglio peggiore ms ", worst, " salvataggio KB ", FileAccess.get_file_as_bytes(w._save_path()).size() / 1024, " impronta ", str(snap()).sha256_text().left(12))
	quit()


func fail(t: String) -> void:
	bad += 1
	if not seen.has(t.left(40)):
		seen[t.left(40)] = true
		print("R PROBLEMA ", w.clock.label(), " ", t.left(400))


func boot() -> void:
	w = load("res://scenes/world/world.tscn").instantiate()
	root.add_child(w)
	for i in 4:
		await process_frame
	if w._hud.player_creation.visible:
		w._hud.player_creation.visible = false
		w._on_player_created(w.PlayerProfile.default_choice())
	await settle()


func settle() -> void:
	for i in 3000:
		await process_frame
		if w._hud.choice_panel.visible:
			w._hud.choice_panel.visible = false
			w._on_choice("")
		elif not w._transitioning:
			return
	fail("transizione bloccata")


func total() -> int:
	var s := 0
	for a: String in w.economy["accounts"]:
		s += int(w.economy["accounts"][a])
	return s


## Everything a load must give back, floats rounded: JSON keeps fewer digits.
func snap() -> Dictionary:
	var out := {"reputation": w.reputation, "relations": w.relations, "businesses": w.businesses, "accounts": w.economy["accounts"], "vacancies": w.vacancies, "wages": w.wages, "day": w.clock.day()}
	for k: String in ["enterprise", "work_state"]:
		if w.get(k) != null:
			out[k] = w.get(k)
	var jobs := {}
	for p: Dictionary in w.living():
		jobs[p["id"]] = [p.get("job", ""), p.get("status", ""), p.get("household", "")]
	out["jobs"] = jobs
	for k: String in out:
		out[k] = plain(out[k])
	return out


func plain(v: Variant) -> Variant:
	match typeof(v):
		TYPE_FLOAT, TYPE_INT:
			return snappedf(float(v), 0.001)
		TYPE_DICTIONARY:
			var d := {}
			var ks: Array = v.keys()
			ks.sort_custom(func(a: Variant, b: Variant) -> bool: return str(a) < str(b))
			for k: Variant in ks:
				d[str(k)] = plain(v[k])
			return d
		TYPE_ARRAY:
			return v.map(plain)
	return v


func differ(a: Variant, b: Variant) -> String:
	if a is Dictionary and b is Dictionary:
		for k: Variant in a.keys() + b.keys():
			if a.get(k) != b.get(k):
				return "%s/%s" % [k, differ(a.get(k), b.get(k))]
	if a is Array and b is Array and a.size() == b.size():
		for i in a.size():
			if a[i] != b[i]:
				return "%d/%s" % [i, differ(a[i], b[i])]
	return str(a).left(150) + " -> " + str(b).left(150)


func orphans() -> void:
	var jobs := {}
	for j: Dictionary in w._gen.jobs_cat["jobs"]:
		jobs[j["id"]] = true
	for p: Dictionary in w.living():
		if str(p.get("job", "")) != "" and not jobs.has(p["job"]):
			fail("lavoro inesistente %s di %s" % [p["job"], p["id"]])
	var ids := {}
	for r: Dictionary in w.businesses:
		if ids.has(r["id"]):
			fail("attività doppia " + r["id"])
		ids[r["id"]] = true


func report(when: String) -> void:
	var idle := 0
	var work := 0
	for p: Dictionary in w.living():
		idle += int(p.get("status", "") == "unemployed")
		work += int(p.get("status", "") == "worker")
	var biz := []
	for r: Dictionary in w.businesses:
		var acc := str(r.get("account", r["id"]))
		var staff: int = w.living().filter(func(p: Dictionary) -> bool: return p.get("job", "") == (r["roles"][0]["job"] if r.has("roles") else r["id"] + "_staff")).size()
		biz.append("%s(%s,%d,%d€)" % [r["type"], ("g" if r.get("owner", "") == "player" else "a") + ("*" if r.get("hours", {}) else ""), staff, int(w.economy["accounts"].get(acc, 0)) / 100])
	var homes := 0
	for h: Dictionary in w.population["households"]:
		homes += int(w.economy["accounts"].get(h["id"], 0)) / 100
	print("R ", when, " vivi ", w.living().size(), " lavorano ", work, " disoccupati ", idle, " vacanti ", w.vacancies.values().reduce(func(a: int, b: int) -> int: return a + b, 0), " famiglie € ", homes, " attività ", ", ".join(biz))


## The villager best at wood work who owns their home, with someone of the
## house good at creative work, puts in part of the savings.
func found_lab() -> void:
	if OS.get_environment("NOCRAFT") != "":  # the town lost its carpenter: they retired
		for p: Dictionary in w.living():
			if str(p.get("job", "")) == "carpenter":
				p["job"] = ""
				p["status"] = "retired"
				print("R il falegname ", p["id"], " va in pensione")
	var best: Dictionary = {}
	for p: Dictionary in w.living():
		if p.get("tourist", false) or int(p.get("age", 0)) < 25 or int(p.get("age", 0)) > 64 or not w._owns_home(p) or str(p.get("job", "")) == "carpenter":  # a villager, not the town's carpenter
			continue
		if best.is_empty() or w._skills.level(p, "repair") > w._skills.level(best, "repair"):
			best = p
	var partner: Dictionary = {}
	for p: Dictionary in w.living():
		if p["household"] == best["household"] and p["id"] != best["id"] and int(p.get("age", 0)) >= 18 and (partner.is_empty() or w._skills.level(p, "creativity") > w._skills.level(partner, "creativity")):
			partner = p
	var owners: Array = [{"who": best["id"], "share": 10000}]
	var hours := {best["id"]: 48.0 - w._firms.ServicesPort.new(w).busy(best["id"])}
	if not partner.is_empty():
		owners = [{"who": best["id"], "share": 6000}, {"who": partner["id"], "share": 4000}]
		hours[partner["id"]] = minf(12.0, 48.0 - w._firms.ServicesPort.new(w).busy(partner["id"]))
	var cap: int = mini(400000, w._purse.balance(w.economy, best["household"]) / 3)
	var f: Dictionary = w._firms.open_service(LAB, "", owners, hours, cap, best["household"])
	print("R laboratorio ", f.get("id", "NON APERTO"), " di ", best["id"], " (", best.get("job", ""), ", riparare %.0f legno %.0f osservazione %.0f)" % [w._skills.level(best, "repair"), w._skills.level(best, "wood"), w._skills.level(best, "observation")], " socio ", partner.get("id", "-"), " ore ", hours, " capitale ", cap)
