extends RefCounted
## The town's enterprises in the world (D-179): opening, staff, spare-time
## hours, notice, rent, profits, closing. The register and its rules are in
## enterprise/registry.gd, costs and choices in economy/business.gd; `w` is
## the world, which keeps the register in `enterprise`.

const Registry := preload("res://scripts/enterprise/registry.gd")
const Business := preload("res://scripts/economy/business.gd")
const PlayerWork := preload("res://scripts/economy/player_work.gd")
const Purse := preload("res://scripts/economy/purse.gd")
const Routine := preload("res://scripts/npc/routine.gd")
const Lifecycle := preload("res://scripts/simulation/lifecycle.gd")
const Services := preload("res://scripts/enterprise/services.gd")
const Stock := preload("res://scripts/enterprise/stock.gd")
const Manager := preload("res://scripts/enterprise/manager.gd")
const Caps := preload("res://scripts/enterprise/capabilities.gd")
const Career := preload("res://scripts/enterprise/career.gd")
const Founder := preload("res://scripts/enterprise/founder.gd")
const ServicesPort := preload("res://scripts/world/services_port.gd")
const Lessons := preload("res://scripts/enterprise/lessons.gd")
const Evenings := preload("res://scripts/enterprise/evenings.gd")
const PLAYER := "player"

var w: Node
var caps: RefCounted  # phase 2, loaded when switched on
var spent := {}  # microseconds spent by phase 2 this wake, for the measurements


func _init(world: Node) -> void:
	w = world


## The register of a save; saves made before D-179 are converted.
func loaded(saved: Dictionary) -> void:
	if typeof(saved.get("enterprise")) == TYPE_DICTIONARY:
		w.enterprise = Registry.from_saved(saved["enterprise"])
		Registry.revive(w.enterprise, w._biz.type_of, w.clock.day())
	else:
		w.enterprise = Registry.migrate(saved.get("businesses", []), w._biz.type_of)
		Log.info("World", "imprese: convertite %d attività" % w.businesses.size())
	if services_on():
		Log.info("World", "imprese: servizi a ordini attivi")
	if not (w.enterprise["lost"] as Array).is_empty():
		Log.warn("World", "imprese: %d voci illeggibili, conservate" % w.enterprise["lost"].size())


## Nobody keeps a job at a firm that is not there (saves with that fault).
func no_ghost_jobs() -> void:
	var jobs := {}
	for j: Dictionary in w._gen.jobs_cat["jobs"]:
		jobs[j["id"]] = true
	for p: Dictionary in w.population["people"]:
		if str(p.get("job", "")).ends_with("_staff") and not jobs.has(p["job"]):
			Log.warn("World", "imprese: il posto %s di %s non esiste più" % [p["job"], p["id"]])
			p["job"] = ""
			p["status"] = "unemployed"


func kind(f: Dictionary) -> Dictionary:
	return Registry.kind(w.enterprise, f)


## Firms are part of the town (D-078): their staff jobs join the catalog,
## households shop there by weight.
func apply() -> void:
	if w._biz.data.is_empty() or w._vmoney.data.is_empty():
		return
	var jobs: Array = w._gen.jobs_cat["jobs"]
	for i in range(jobs.size() - 1, -1, -1):
		if jobs[i].has("payer"):
			jobs.remove_at(i)
	var shops: Dictionary = w._vmoney.data["shops"]
	for a: String in w._vmoney.firms:
		shops.erase(a)
	w._vmoney.firms = {}
	for f: Dictionary in w.businesses:
		w._vmoney.firms[f["account"]] = {"type": f["type"], "job": Registry.job(f)}
		var home: bool = Business.is_home(Registry.place(f))
		var mine: bool = home and f["owner"] == PLAYER
		if not mine:
			var j := Business.job_of(f, w.enterprise["professions"][f["roles"][0]["prof"]]["def"], int(w._biz.data["home_wage"]))
			j["home"] = home
			jobs.append(j)
		if f["state"] == "open" and (not mine or f.get("worked", false)):  # alone at home: customers come if the player is there
			shops[f["account"]] = float(kind(f)["weight"]) * _open_share(f)
	w._workplaces = Routine.workplaces_from(w._gen.jobs_cat)
	for j: Dictionary in jobs:
		w._quirks.classes[j["id"]] = j["physical_class"]


## Share of the usual opening hours: whole with staff, less in spare time.
func _open_share(f: Dictionary) -> float:
	var job := Registry.job(f)
	if f["hours"].is_empty() or w.living().any(func(p: Dictionary) -> bool: return p.get("job", "") == job):
		return 1.0
	var h := 0.0
	for who: String in f["hours"]:
		h += float(f["hours"][who])
	return clampf(h / float(w._biz.data["spare"]["full"]), 0.0, 1.0)


## Who is behind the counter besides the staff, for world._chain_ctx().
func customers_see(ctx: Dictionary) -> void:
	for f: Dictionary in w.businesses:
		var job := Registry.job(f)
		if f["owner"] == PLAYER:
			ctx["thrift"][job] = w._chains().thrift(w._me())
			if Business.is_home(Registry.place(f)):
				ctx["held"][job] = true  # the player is the staff
		if ctx["held"].has(job):
			continue
		for who: String in f["hours"]:
			var p: Dictionary = w.people_by_id.get(who, {})
			if not p.is_empty() and Lifecycle.is_alive(p):
				ctx["held"][job] = true
				ctx["appeal"][job] = w._chains().rate(w._skills.able(w._skilled(p), job), float(p.get("fame", 50.0)))
				ctx["thrift"][job] = w._chains().thrift(p)


## Money from `from_acc`: equipment and first rent to outside, capital to the
## firm's till; then it joins the town. {} if it cannot open there.
func start(type_id: String, where: String, from_acc: String, owner: String) -> Dictionary:
	var t: Dictionary = w._biz.type_of(type_id)
	if t.is_empty():
		return {}
	var home: bool = t.get("home", false)
	var day: int = w.clock.day()
	var equip: int = w._biz.equipment(t, w.businesses, day)
	var rent: int = 0 if home else w._biz.rent(w.businesses)
	var cap: int = w._biz.capital(t, w._type_wage(t))
	var f := Registry.open(w.enterprise, t, where, w._home_building(where, owner) if home else str(w._biz.premises_of(where).get("building", "")), owner, day)
	if f.is_empty():
		return {}
	if not w.economy.is_empty():
		pay(from_acc, Business.OUTSIDE, equip + rent, "apertura " + type_id)
		if not home:
			w._estate().get_or_add("works", []).append({"who": f["account"], "parts": w._chains().data["opening"], "skill": 0.0, "label": "locale nuovo"})
		pay(from_acc, f["account"], cap, "capitale " + type_id)
		if w._legal.at_work(w.living()):
			w._pay_lawyer(from_acc, w._legal.opening_fee(equip + rent + cap), "avvocato: apertura " + type_id)
	apply()
	return f


func pay(from: String, to: String, cents: int, why: String) -> bool:
	var r: Dictionary = w._purse.pay(w.economy, from, to, cents, why, w.clock.day(), w.clock.minute_of_day())
	w.economy = r["state"]
	return r["ok"]


## Where a partner's money goes.
func purse_of(who: String) -> String:
	return Purse.PLAYER if who == PLAYER else str(w.people_by_id.get(who, {}).get("household", Business.OUTSIDE))


func close(id: String) -> void:
	var f := Registry.firm(w.enterprise, id)
	if f.is_empty():
		return
	for p: Dictionary in w.living():
		if p.get("job", "") == Registry.job(f):
			p["job"] = ""
			p["status"] = "unemployed"
		if p.get("notice", {}).get("firm", "") == id:
			p.erase("notice")  # they stay where they were
	var left := Purse.balance(w.economy, f["account"])
	if left > 0:
		for x: Array in Registry.split(f, left):
			pay(f["account"], purse_of(x[0]), x[1], "chiusura")
	Registry.close(w.enterprise, id, w.clock.day())
	apply()
	if w.work_state["job"] == "vac:" + Registry.job(f):
		var then := begin_next()
		w._message_cell = w.player_cell()
		w._hud.show_message("Lavoro", "L'attività dove lavoravi ha chiuso." + then)
	Log.info("World", "attività chiusa: %s" % id)


# --- villagers who open one ---

## The founder works there: at once if free, in their spare time if they have
## a job. With a shop in a unit they also give notice.
func _settle_founder(f: Dictionary, p: Dictionary, leaves: bool) -> void:
	if str(p.get("job", "")) == "":
		_take_over(f, p)
	else:
		f["hours"][p["id"]] = int(w._biz.data["spare"]["hours"])
		if leaves:
			p["notice"] = {"firm": f["id"], "days": int(w._biz.data["notice_days"])}
	apply()


func _take_over(f: Dictionary, p: Dictionary) -> void:
	f["hours"].erase(p["id"])
	p.erase("notice")
	p["job"] = Registry.job(f)
	p["status"] = "worker"
	p["hired_day"] = w.clock.day()


## Notice runs in days of the town. Who lost the other job meanwhile moves
## to their own firm at once.
func notice_week(days: int) -> void:
	var moved := false
	for f: Dictionary in w.businesses:
		f["days"] = mini(int(f["days"]) + days, 99999)
		for who: String in f["hours"].keys():
			var p: Dictionary = w.people_by_id.get(who, {})
			if p.is_empty() or not Lifecycle.is_alive(p):
				f["hours"].erase(who)
				continue
			if p.get("notice", {}).get("firm", "") == f["id"]:
				p["notice"]["days"] = int(p["notice"]["days"]) - days
			if p.get("status", "") == "unemployed" or (p.has("notice") and p["notice"]["firm"] == f["id"] and int(p["notice"]["days"]) <= 0):
				Log.info("World", "%s lascia %s per la propria attività" % [who, p.get("job", "")])
				_take_over(f, p)
				moved = true
	if moved:
		apply()


func found_in_unit() -> void:
	if w._biz.data.is_empty() or not w._biz.data.has("founders") or w.economy.is_empty():
		return
	for k in int(w._biz.data["founders"]["per_week"]):
		var free: Array = w._biz.free_premises(w.businesses)
		if free.size() <= int(w._biz.data["founders"].get("keep_free", 0)):
			return
		var type_id: String = w._biz.pick_type(w.businesses, w._biz.data.get("existing", {}))
		var p: Dictionary = w._biz.pick_founder(w.living(), _savings, w._opening_cost(w._biz.type_of(type_id)), int(w.population.get("seed", 0)) + k, w.clock.day(), w.businesses, _dreamers())
		if p.is_empty():
			return
		var choice := career(p, type_id, w._opening_cost(w._biz.type_of(type_id)))
		if not choice.is_empty() and choice["go"] != "leave":
			return
		var where: String = free[absi(hash([p["id"], w.clock.day()])) % free.size()]["id"]
		var f := start(type_id, where, str(p["household"]), p["id"])
		if f.is_empty():
			return
		_settle_founder(f, p, true)
		Log.info("World", "%s apre %s in %s" % [p["id"], type_id, where])


## A villager who owns their home may start working there: without a job, or
## some weeks in their spare time too.
func found_at_home() -> void:
	if w._biz.data.is_empty() or w.economy.is_empty() or w.businesses.filter(func(f: Dictionary) -> bool: return Business.is_home(Registry.place(f))).size() >= int(w._biz.data["home_max"]):
		return
	var spare: Dictionary = w._biz.data["spare"]
	var seed := int(w.population.get("seed", 0)) + 1000
	var type_id: String = w._biz.pick_type(w.businesses, {}, true)
	for status: String in ["unemployed", "worker"]:
		if status == "worker" and absi(hash([seed, w.clock.day(), "tempo_libero"])) % 100 >= int(spare["town_chance"]):
			return
		var p: Dictionary = w._biz.pick_founder(w.living().filter(func(x: Dictionary) -> bool: return not x.get("tourist", false) and x.get("status", "") == status and w._owns_home(x)),
			_savings, w._opening_cost(w._biz.type_of(type_id)), seed, w.clock.day(), w.businesses, _dreamers(), int(w._biz.data["home_ambition"] if status == "unemployed" else spare["min_ambition"]))
		if p.is_empty():
			continue
		var f := start(type_id, Business.HOME + p["id"], str(p["household"]), p["id"])
		if not f.is_empty():
			_settle_founder(f, p, false)
			Log.info("World", "%s apre %s in casa%s" % [p["id"], type_id, " nel tempo libero" if status == "worker" else ""])
		return


func _savings(p: Dictionary) -> int:
	return Purse.balance(w.economy, str(p.get("household", "")))


func _dreamers() -> Dictionary:
	return w._dreamers("attivita", int(w._goals.data.get("boost", 1)))


## For hiring.gd: {person: [tills they own]} and the firms just opened.
func owners() -> Dictionary:
	var out := {}
	for f: Dictionary in w.businesses:
		for o: Dictionary in f["owners"]:
			out.get_or_add(o["who"], []).append(f["account"])
	return out


func young() -> Dictionary:
	var out := {}
	for f: Dictionary in w.businesses:
		if int(f["days"]) < int(w._biz.data["young_weeks"]) * 7:
			out[f["account"]] = true
	return out


# --- the week ---

## Follows owners who move; closes where the home or the owner's work there is gone.
func check_homes() -> void:
	var gone: Array = []
	for f: Dictionary in w.businesses:
		var where := Registry.place(f)
		if not Business.is_home(where):
			continue
		var k := where.trim_prefix(Business.HOME)
		if f["owner"] == PLAYER:
			if k != PLAYER and not w.owned_units.has(k):
				gone.append(f["id"])
			elif k == PLAYER:
				f["sites"][0]["building"] = w._home_building(where, PLAYER)
			continue
		var p: Dictionary = w.people_by_id.get(f["owner"], {})
		if p.is_empty() or not Lifecycle.is_alive(p) or (p.get("job", "") != Registry.job(f) and not f["hours"].has(p["id"])) or not w._owns_home(p):
			gone.append(f["id"])
		else:
			f["sites"][0]["building"] = w._home_building(where, f["owner"])
	for id: String in gone:
		close(id)
	apply()


## Partners who died: an adult of their family takes the share, or the other
## partners do. False when nobody is left to run the firm.
func _heirs(f: Dictionary) -> bool:
	for o: Dictionary in f["owners"].duplicate():
		if f["owners"].size() < 2 or o["who"] == PLAYER:
			continue
		var p: Dictionary = w.people_by_id.get(o["who"], {})
		if not p.is_empty() and Lifecycle.is_alive(p):
			continue
		var to := ""
		for x: Dictionary in w.living():
			if to == "" and str(x.get("household", "")) == str(p.get("household", "-")) and int(x["age"]) >= 18:
				to = x["id"]
		if to == "":
			to = f["owners"].filter(func(y: Dictionary) -> bool: return y["who"] != o["who"])[0]["who"]
		Registry.pass_share(f, o["who"], to, int(o["share"]), w.clock.day())
	var boss: Dictionary = w.people_by_id.get(f["owner"], {})
	return f["owner"] == PLAYER or (not boss.is_empty() and Lifecycle.is_alive(boss))


## Weekly rent; who misses it too often closes (D-078). Then profits (D-081).
## Suspended firms stand still.
func rents() -> void:
	if w._biz.data.is_empty() or w.businesses.is_empty():
		return
	for f: Dictionary in w.businesses:
		f.erase("worked")  # the week is settled
	check_homes()
	var units: Array = Business.in_units(w.businesses)
	var rent: int = w._biz.rent(units.slice(0, maxi(units.size() - 1, 0)))
	var closing: Array = []
	for f: Dictionary in w.businesses:
		if f["state"] != "open":
			continue
		var rented: bool = f in units
		f["missed"] = 0 if not rented or pay(f["account"], Business.OUTSIDE, rent, "affitto") else int(f["missed"]) + 1
		if int(f["missed"]) >= int(w._biz.data["max_missed"]) or not _heirs(f):
			closing.append(f["id"])
			continue
		if f["owner"] == PLAYER and f["owners"].size() == 1:
			continue  # the player takes it out by hand
		var t := kind(f)
		var extra: int = Purse.balance(w.economy, f["account"]) - (int(w._biz.data["home_capital"]) if Business.is_home(Registry.place(f)) else w._type_wage(t) * int(t["slots"]) + (rent if rented else 0))
		var draw := int(float(extra) * float(w._biz.data["founders"]["draw_share"]))
		if draw > 0:
			for x: Array in Registry.split(f, draw):
				pay(f["account"], purse_of(x[0]), x[1], "utile")
				w._bank_fee(purse_of(x[0]), w._credit.cut("withdrawal", x[1]), "commissione sul prelievo")
	for id: String in closing:
		var mine: bool = Registry.firm(w.enterprise, id)["owner"] == PLAYER
		close(id)
		if mine:
			w._message_cell = w.player_cell()
			w._hud.show_message("Attività", "Senza affitto pagato per settimane, la tua attività ha chiuso.")


# --- the player leaves a job ---

## Same notice as everybody. `next`: the job to start afterwards, or "".
func leave_job(next: String) -> void:
	var days := int(w.work_state.get("notice", w._biz.data["notice_days"]))
	w.work_state["notice"] = days
	w.work_state["next"] = next
	w._hud.show_message("Lavoro", "Hai dato il preavviso: ancora %d giorni di paese%s. Fino ad allora il posto resta tuo." % [days, ", poi cominci il lavoro nuovo" if next != "" else ""])
	w.save_world()


## At payday; `before`: the state before it. Text for the wake-up.
func player_notice(days: int, before: Dictionary) -> String:
	if not before.has("notice"):
		return ""
	if w.work_state["job"] == "":  # fired meanwhile
		w.work_state["next"] = before["next"]
		return begin_next()
	w.work_state["notice"] = int(w.work_state["notice"]) - days
	return "" if int(w.work_state["notice"]) > 0 else " Il preavviso è finito: hai lasciato il lavoro." + begin_next()


## The old job is over: the next one starts, if there is one.
func begin_next() -> String:
	var next := str(w.work_state.get("next", ""))
	w.work_state = PlayerWork.empty()
	if next == "":
		return ""
	if next.begins_with("vac:") and w._vacancy_offer(next.substr(4)).is_empty():
		return " Il posto nuovo non c'è più."
	var r: Dictionary = w._work.hire(w.work_state, next, int(w.player.get("age", 18)), w.clock.day())
	if not r["ok"]:
		return " Il posto nuovo non c'è più."
	w.work_state = r["state"]
	var o: Dictionary = w._work.offers[next]
	w._player_deed("assunto", o["workplace"], w._staff_of(o["workplace"]))
	return " Ora lavori come %s, ore %s." % [str(o["label"]).to_lower(), PlayerWork.hours_label(o)]


## After loading: offers of the town's jobs the player has or is waiting for.
func player_posts() -> void:
	for k: String in ["next", "job"]:
		var id := str(w.work_state.get(k, ""))
		if id.begins_with("vac:") and w._vacancy_offer(id.substr(4)).is_empty():
			Log.warn("World", "il posto %s del giocatore non esiste più" % id)
			if k == "next":
				w.work_state["next"] = ""
			else:
				begin_next()


# --- phase 2: firms that work by orders (FASE_2_SERVIZI.md), switched off by default ---

## P2 step 4: whether the services run, without making their state.
func services_live() -> bool:
	return Config.get_bool("enterprise.services", false) and w.enterprise.has("work")


## P2 step 4: the yearly wishes of the town, `wants` {who: {id, way, by}}:
## each person may decide on a cycle (only with an economy), then every
## calendar week now over is studied (Lessons.close).
func skills_week(wants: Dictionary, from: int, days: int, year: int, improve_h: float) -> void:
	if not services_on():
		return
	var port := ServicesPort.new(w)
	if not w.economy.is_empty() and not w._vmoney.data.is_empty():
		var ids: Array = wants.keys()
		ids.sort()
		for who: String in ids:
			Lessons.decide(w.enterprise, _work(), caps, port, who, str(wants[who]["id"]), year)
	Lessons.wish_prune(_work(), port, wants, int(caps.data["founding"]["look_weeks"]) * 7)
	Lessons.close(_work(), port, from, days, wants, improve_h)


func services_on() -> bool:
	if not Config.get_bool("enterprise.services", false):
		return false
	if caps == null:
		caps = Caps.new()
		caps.load_default()
		if Config.get_bool("enterprise.products", true):  # P1, docs/FASE_2_P1_PRODOTTI.md
			var pr: RefCounted = preload("res://scripts/enterprise/products.gd").new()
			if pr.load_default():
				pr.bind(caps)
	if not w.enterprise.has("work"):  # a new town, or a save from before: once, with the copy kept by world.gd
		w.enterprise["work"] = Stock.empty()
		w.enterprise["moves"] = []
		w.enterprise["v"] = 2
	if caps.products != null and int(w.enterprise.get("v", 1)) < 3:  # P1: products kept in the same register
		w.enterprise["v"] = 3
	if int(w.enterprise.get("v", 1)) < 4:  # P5: the evenings of firms; the copy is kept by world.gd
		w.enterprise["v"] = 4
	return true


func _work() -> Dictionary:
	return w.enterprise["work"] if w.enterprise.has("work") else {}


## A household thing broke: a firm may take it. True if the old repair by the
## town's craftsman must not run.
func services_broken(owner: String, kind: String, now: float) -> bool:
	var t0 := Time.get_ticks_usec()
	var out := _services_broken(owner, kind, now)
	spent["broken"] = int(spent.get("broken", 0)) + (Time.get_ticks_usec() - t0)
	return out


func _services_broken(owner: String, kind: String, now: float) -> bool:
	if not services_on() or _work().is_empty() or w.economy.is_empty():
		return false
	var port := ServicesPort.new(w)
	port.set_wear(owner, kind, now)
	var r := Services.broken(w.enterprise, _work(), caps, port, owner, "", kind)
	var seen: Dictionary = _work().get_or_add("seen", {})
	seen[r["by"]] = int(seen.get(r["by"], 0)) + 1
	var craft_p := 0
	for o: Dictionary in r.get("offers", []):
		if o["by"] == "craft":
			craft_p = int(o["price"])
	for o: Dictionary in r.get("offers", []):
		if o["by"] != "craft" and not o.has("cause") and r["by"] == "craft":
			seen["lost:" + ("dearer" if int(o["price"]) > craft_p else "slower_or_less_known")] = int(seen.get("lost:" + ("dearer" if int(o["price"]) > craft_p else "slower_or_less_known"), 0)) + 1
			seen["price_firm"] = int(seen.get("price_firm", 0)) + int(o["price"])
			seen["price_craft"] = int(seen.get("price_craft", 0)) + craft_p
		if o.has("cause"):
			seen["no:" + str(o["cause"])] = int(seen.get("no:" + str(o["cause"]), 0)) + 1
	return r["by"] in ["firm", "used", "replaced", "busy"]


## P1: what households paid for products this week, by household.
var bought := {}


func services_week() -> void:
	var t0 := Time.get_ticks_usec()
	_services_week()
	spent["week"] = int(spent.get("week", 0)) + (Time.get_ticks_usec() - t0)


func _services_week() -> void:
	if not services_on() or _work().is_empty():
		return
	if not (_work().get("evenings", {}).get("booked", {}) as Dictionary).is_empty():
		Evenings.settle(_work(), ServicesPort.new(w))  # P5 B2, A3: the evenings of weeks over, even with no economy
	var port := ServicesPort.new(w)
	var evenings := func() -> void: w._artists.book_firms_today(port)  # P5 B2 review (V3): fixed bookings before the firms' work
	if w.economy.is_empty():
		evenings.call()  # no firms' work tonight: the evenings are booked as before
		return
	var r := Services.week(w.enterprise, _work(), caps, port, evenings)
	bought = r.get("bought", {})  # taken out of this week's free spending
	for f: Dictionary in Founder.week(w.enterprise, _work(), caps, port, port.adults()):
		Log.info("World", "%s apre %s: %s" % [f["owner"], f["id"], ", ".join(Registry.services_of(w.enterprise, f).map(func(d: Dictionary) -> String: return d["title"]))])
	w.enterprise["work"] = Registry.tidy(_work())  # the same numbers a save gives back
	for c: Array in r["closed"]:
		Registry.close(w.enterprise, c[0], w.clock.day())
		Log.info("World", "impresa a ordini chiusa: %s (%s)" % [c[0], c[1]])


## A firm by orders proposed by a villager or the player: services are lists of
## steps. hours: {who: hours a week each owner gives}.
func open_service(services: Array, name: String, owners: Array, hours: Dictionary, capital: int, from_acc: String, where: String = "") -> Dictionary:
	if not services_on() or _work().is_empty():
		return {}
	var f := Registry.open_service(w.enterprise, services, name, where, "", owners[0]["who"], w.clock.day(), owners)
	if f.is_empty():
		return {}
	Manager.found(_work(), f, ServicesPort.new(w), hours)
	pay(from_acc, f["account"], capital, "capitale")
	return f


## Stay or open, with the reason kept (§2.2). {} when the switch is off.
func career(p: Dictionary, type_id: String, cost: int) -> Dictionary:
	if not services_on() or str(p.get("job", "")) == "":
		return {}
	var inc: Dictionary = w._estate()["income"].get(p["id"], {})
	var now := int(inc.get("paga", 0)) + int(inc.get("compensi", 0)) + int(inc.get("utili", 0))
	var same: Array = []
	for f: Dictionary in w.businesses:
		if f["type"] == type_id:
			same.append(int(w._estate()["income"].get(f["owner"], {}).get("utili", 0)) + int(w._estate()["income"].get(f["owner"], {}).get("paga", 0)))
	var owners: Array = []
	for f: Dictionary in w.businesses:
		var i: Dictionary = w._estate()["income"].get(f["owner"], {})
		owners.append(int(i.get("utili", 0)) + int(i.get("paga", 0)))
	owners.sort()
	var expected: int = (same.reduce(func(a: int, b: int) -> int: return a + b, 0) / same.size()) if not same.is_empty() else (int(owners[owners.size() / 2]) if not owners.is_empty() else now)
	var t: Dictionary = p.get("traits", {})
	var job_def: Dictionary = w._job_def(str(p["job"]))
	var payer: String = w._vmoney.payer_for(job_def) if not job_def.is_empty() else ""
	var weeks := float(Purse.balance(w.economy, payer)) / maxf(float(inc.get("paga", 1)) * 4.0, 1.0) if payer != "" else 26.0
	var dream := 1.0 if w._dreamers("attivita", 1).has(p["id"]) else 0.0
	var f := {"now": now, "expected": expected, "doubt": 0.3 if not same.is_empty() else 0.6, "fit": w._skills.able(p, type_id) if w._skills.data["jobs"].has(type_id) else 0.5,
		"costs": cost + now * 2, "stability": clampf(weeks / 52.0, 0.0, 1.0), "wish": clampf(0.5 * dream + float(t.get("ambition", 50)) / 200.0 + float(t.get("curiosity", 50)) / 400.0, 0.0, 1.0),
		"prudence": float(t.get("prudence", 50)) / 100.0, "savings": Purse.balance(w.economy, str(p["household"])), "need": int(30000.0 * w._cpi())}
	var r := Career.decide(f)
	w.enterprise["moves"].append({"day": w.clock.day(), "who": p["id"], "from": p["job"], "to": type_id, "go": r["go"], "why": r["why"]})
	if w.enterprise["moves"].size() > 200:
		w.enterprise["moves"].pop_front()
	Log.info("World", "%s: %s (%s)" % [p["id"], {"stay": "resta", "spare": "prova nel tempo libero", "leave": "lascia il lavoro"}[r["go"]], Career.text(r["why"])])
	return r
