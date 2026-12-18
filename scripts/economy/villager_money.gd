extends RefCounted
## Money of villagers, v1 (D-057). One account per household and per
## business, settled once a week: wages, pensions, food, bills, local tax,
## shopping, supplies. Money only moves between accounts (see purse.gd);
## the outside world is the account "fuori". Nobody pays what they lack:
## the shortfall is counted in the report, not forced. Pure: returns a new
## economy state.

const PATH := "res://data/definitions/economy/villager_money.json"
const OUT := "fuori"

var errors: PackedStringArray = PackedStringArray()
var data: Dictionary = {}
var chains := preload("res://scripts/economy/chains.gd").new()  # D-165
var firms := {}  # {till of a firm of the register: {type, job}} (D-179)


func load_default() -> bool:
	return load_text(FileAccess.get_file_as_string(PATH))


func load_text(text: String) -> bool:
	errors.clear()
	var d: Variant = JSON.parse_string(text)
	if typeof(d) != TYPE_DICTIONARY or int(d.get("schema_version", -1)) != 1:
		errors.append("soldi PNG: JSON non valido o schema_version non supportata")
		return false
	for k in ["wage_by_class", "wage_by_job", "pension", "payers", "food_adult", "food_minor", "food_to", "bills", "local_tax",
			"church_offering", "other_share", "shops", "supply_share", "outside_sales", "state_transfer", "child_benefit", "income_support", "savings", "business_capital", "comune_capital", "fuori_capital"]:
		if not d.has(k):
			errors.append("soldi PNG: manca '%s'" % k)
	if not errors.is_empty():
		return false
	data = d
	return chains.load_default()


## Who pays the wage of a job done at `workplace`.
func payer_of(workplace: String) -> String:
	return str(data["payers"].get(workplace, workplace))


## Who pays a job: its own payer (a new business, D-078) or its workplace's.
func payer_for(job: Dictionary) -> String:
	if job.has("payer"):
		return str(job["payer"])
	if data.get("job_payers", {}).has(job.get("id", "")):
		return str(data["job_payers"][job["id"]])
	return payer_of(str(job.get("workplace", "")))


## Share of its sales a business spends on goods from outside.
func supply(account: String) -> float:
	return float(data["supply_by"].get(account, data["supply_share"]))


## VAT inside a price (D-161).
func vat(account: String, cents: int, food := false) -> int:
	if not (account.begins_with("bld_") or firms.has(account) or account == "cantina") or account in data["vat"]["exempt"]:
		return 0
	var r := float(data["vat"]["food" if food else "rate"])
	return roundi(maxi(cents, 0) * r / (1.0 + r))


## Market wages (D-076, Labour state {segment: cents}); empty = anchors.
var wages: Dictionary = {}


func wage(job: Dictionary) -> int:
	if job.has("wage"):
		return int(job["wage"])  # self-employed at home (D-132)
	if not wages.is_empty():
		var seg := str(job["id"]) if data["wage_by_job"].has(job["id"]) else str(job.get("physical_class", ""))
		if wages.has(seg):
			return int(round(float(wages[seg])))
	if data["wage_by_job"].has(job["id"]):
		return int(data["wage_by_job"][job["id"]])
	return int(data["wage_by_class"].get(job.get("physical_class", ""), 0))


## Starting money for every account that does not exist yet (old saves too).
func setup(state: Dictionary, households: Array, jobs_cat: Dictionary, day: int) -> Dictionary:
	const Purse := preload("res://scripts/economy/purse.gd")
	var st := Purse.endow(state, OUT, int(data["fuori_capital"]), day)
	st = Purse.endow(st, "comune", int(data["comune_capital"]), day)
	st = Purse.endow(st, "parrocchia", int(data["business_capital"]) / 10, day)
	for h: Dictionary in households:
		st = Purse.endow(st, h["id"], int(data["savings"].get(h.get("kind", ""), 500000)), day)
	var biz := {}
	for j: Dictionary in jobs_cat.get("jobs", []):
		if payer_for(j) != "parrocchia":
			biz[payer_for(j)] = true
	for s: String in data["shops"]:
		biz[s] = true
	biz[data["food_to"]] = true
	for b: String in biz:
		st = Purse.endow(st, b, int(data["business_capital"]), day)
	return st


## The weekly settlement. Returns {state, report}; report counts wages paid
## and unpaid, households that could not cover food or bills, total moved.
## `factor`: the span in weeks (D-062); every amount is scaled by it.
## `need` {seller job: {weight, served}} (D-159): how much its work is wanted against
## the start, and the share its staff can do; the rest is spent out of town.
## `ctx` (D-165, every key optional): held, appeal, near, taste (chains.gd),
## ref (what a person of the town spends a week), boost and supply {job:
## factor}, thrift {job: factor}, carriers [household], margin {job: cents},
## home {household: cents} kept for the home (D-187): it stays in the account,
## only the spending on other things waits for it.
func week(state: Dictionary, people: Array, households: Array, jobs_cat: Dictionary, day: int, keep: int, factor: float = 1.0, food_index: float = 1.0,
		energy_index: float = 1.0, cpi: float = 1.0, need: Dictionary = {}, earned: Dictionary = {}, ctx: Dictionary = {}) -> Dictionary:
	var k := factor
	var st := state.duplicate(true)
	var acc: Dictionary = st["accounts"]
	var jobs := {}
	for j: Dictionary in jobs_cat.get("jobs", []):
		jobs[j["id"]] = j
	var rep := {"wages": 0, "unpaid_wages": 0, "pensions": 0, "support": 0, "short": [], "moved": 0, "spent": 0, "spent_by": {}, "billed_by": {}, "vat": 0, "books": {}, "paid": {}, "freight": {}, "heads": 0, "free": 0}
	var payroll := {}
	for p: Dictionary in people:
		if not p.get("deceased", false) and jobs.has(str(p.get("job", ""))):
			var w := payer_for(jobs[p["job"]])
			if w != OUT and w != "parrocchia" and not p["job"] in data["by_work"]:
				payroll[w] = int(payroll.get(w, 0)) + wage(jobs[p["job"]])
	var takings := {}
	for b: String in payroll:
		var sales := int(float(payroll[b]) * float(data["state_transfer" if b == "comune" else "outside_sales"]) * k)
		if _move(acc, OUT, b, sales, rep):
			takings[b] = sales
	var bonus := 1.0
	if int(payroll.get("comune", 0)) > 0:
		bonus += clampf((int(acc["comune"]) - float(data["public_bonus"]["above"]) * cpi) / (int(payroll["comune"]) * k), 0.0, float(data["public_bonus"]["most"]))
	var income := earned.duplicate()  # {household: cents} already paid for work done (D-161)
	var by_hh := {}
	for p: Dictionary in people:
		if p.get("deceased", false):
			continue
		var hh: String = str(p.get("household", ""))
		if not acc.has(hh):
			continue
		(by_hh.get_or_add(hh, []) as Array).append(p)
		var amount := 0
		var from := ""
		if str(p.get("job", "")) != "" and jobs.has(p["job"]):
			var j: Dictionary = jobs[p["job"]]
			amount = 0 if j["id"] in data["by_work"] else wage(j)
			if ctx.has("carriers") and j["id"] in ctx["carrier_jobs"]:
				amount = int(amount * float(chains.data["carrier_wage"]))  # plus the freight
			from = payer_for(j)
			if from == "comune":
				amount = int(amount * bonus * (1.0 + float(p.get("raise", 0.0))))  # D-164
		elif p.get("status", "") == "retired":
			amount = int(float(data["pension"]) * cpi)  # indexed to prices (D-080)
			from = OUT
		amount = int(float(amount) * k)
		if p.get("job", "") == data["from_offers"]["job"]:
			amount = maxi(0, int(acc.get("parrocchia", 0)) - int(data["from_offers"]["keep"]))
		if amount <= 0:
			continue
		if _move(acc, from, hh, amount, rep):
			income[hh] = int(income.get(hh, 0)) + amount
			if str(p.get("job", "")) != "":
				rep["paid"][p["id"]] = [amount, 0]
			if from == OUT and p.get("status", "") == "retired":
				rep["pensions"] += 1
			else:
				rep["wages"] += 1
		else:
			rep["unpaid_wages"] += 1
	var kinds := {}
	for h: Dictionary in households:
		kinds[h["id"]] = str(h.get("kind", ""))
	var sellers := chains.sellers(data["shops"], firms)
	var sales := {}  # {job: [other sales, food sales]}
	for hh: String in by_hh:
		var help := 0
		for p: Dictionary in by_hh[hh]:
			if int(p.get("age", 0)) < 18:
				help += int(float(data["child_benefit"]) * cpi)
		if int(income.get(hh, 0)) == 0:
			help += int(float(data["income_support"]) * cpi)
			rep["support"] += 1
		_move(acc, OUT, hh, int(float(help) * k), rep)
		var food := 0
		for p: Dictionary in by_hh[hh]:
			food += int(data["food_adult"]) if int(p.get("age", 0)) >= 18 else int(data["food_minor"])
		food = int(food * food_index)  # market prices of the basket (D-075)
		var short := false
		var bills: Array = []
		var basket := chains.food(int(food * k), hh, ctx)
		for job: String in basket:
			bills.append([OUT if job == "" else str(sellers[job]["at"]), int(basket[job]), job])
		for bill: Array in bills + [[OUT, int(float(data["bills"]) * energy_index * k)], ["comune", int(float(data["local_tax"]) * cpi * k)],
				["parrocchia", int(float(data["church_offering"]) * cpi * k)]]:
			if _move(acc, hh, str(bill[0]), int(bill[1]), rep):
				if bill.size() > 2:
					if bill[2] != "":
						sales.get_or_add(bill[2], [0, 0])[1] += int(bill[1])
					rep["spent"] += int(bill[1])
					rep["spent_by"][hh] = int(rep["spent_by"].get(hh, 0)) + int(bill[1])
				elif bill[0] != "parrocchia":
					rep["billed_by"][hh] = int(rep["billed_by"].get(hh, 0)) + int(bill[1])
			else:
				short = true
		if short:
			(rep["short"] as Array).append(hh)
			continue
		var spend := int(float(income.get(hh, 0)) * float(data["other_share"]))
		if data.has("wealth"):
			var extra := int(acc[hh]) - spend - int(float(data["savings"].get(kinds.get(hh, ""), 500000)) * cpi)
			if extra > 0:
				spend += int(float(extra) * float(data["wealth"]["wealth_share"]) * minf(k, 1.0))
		if ctx.has("already"):  # P1: what was bought from firms of phase 2 is not spent twice
			spend = maxi(0, spend - int(ctx["already"].get(hh, 0)))
		var kept := int(ctx.get("home", {}).get(hh, 0))
		if kept > 0:
			spend = mini(spend, maxi(0, int(acc[hh]) - kept))
		var heads := (by_hh[hh] as Array).size()
		rep["heads"] += heads
		rep["free"] += int(spend / maxf(k, 0.01))
		var rich := clampf(spend / maxf(k, 0.01) / heads / maxf(float(ctx.get("ref", 0)), 1.0), 0.2, 4.0) if float(ctx.get("ref", 0)) > 0.0 else 1.0
		var weights := {}
		var total := 0.0
		for s: String in sellers:
			var w := float(sellers[s]["weight"]) * float(need.get(s, {}).get("weight", 1.0)) * chains.pull(s, sellers[s]["at"], hh, ctx)
			weights[s] = w * (pow(rich, float(chains.data["luxury_power"])) if sellers[s].get("luxury", false) else 1.0)
			total += weights[s]
		for s: String in sellers:
			var whole := int(spend * weights[s] / maxf(total, 0.01) * float(ctx.get("boost", {}).get(s, 1.0)))
			if kept > 0:  # a good season must not eat into it
				whole = mini(whole, maxi(0, int(acc[hh]) - kept))
			var part := int(whole * float(need.get(s, {}).get("served", 1.0)))
			_move(acc, hh, OUT, whole - part, rep)
			if part > 0 and _move(acc, hh, sellers[s]["at"], part, rep):
				sales.get_or_add(s, [0, 0])[0] += part
				rep["spent"] += part
				rep["spent_by"][hh] = int(rep["spent_by"].get(hh, 0)) + part
	_settle_shops(acc, sellers, sales, ctx, rep)
	if data.has("profit"):
		rep["profit"] = _draw_profits(acc, people, jobs, payroll, rep, ctx.get("margin", {}))
	var ledger: Array = st["ledger"]
	ledger.append({"day": day, "minute": 0, "from": "", "to": "", "cents": int(rep["moved"]),
		"reason": "settimana del paese: %d stipendi, %d pensioni" % [rep["wages"], rep["pensions"]]})
	while ledger.size() > keep:
		ledger.pop_front()
	return {"state": st, "report": rep}


## D-165: what the week's sales cost each trade: goods from other trades of
## the town, adverts, goods and freight from outside, VAT. Fills rep.books
## {job: [sales, costs]}.
func _settle_shops(acc: Dictionary, sellers: Dictionary, sales: Dictionary, ctx: Dictionary, rep: Dictionary) -> void:
	var local := {}
	for job: String in sales.keys():
		var retail := int(sales[job][0]) + int(sales[job][1])
		var from := chains.buys(job, ctx)
		for s: String in from:
			var cents := int(retail * float(from[s]))
			if sellers[job]["at"] == sellers[s]["at"] or _move(acc, sellers[job]["at"], sellers[s]["at"], cents, rep):
				local[job] = int(local.get(job, 0)) + cents
				sales.get_or_add(s, [0, 0])[0] += cents
	for job: String in sales:
		var b := str(sellers[job]["at"])
		var other := int(sales[job][0])
		var eat := int(sales[job][1])
		var ads := int((other + eat) * float(chains.data["ads"])) if b != chains.data["media"] else 0
		if not _move(acc, b, chains.data["media"], ads, rep):
			ads = 0
		var dear := float(ctx.get("thrift", {}).get(job, 1.0)) * float(ctx.get("supply", {}).get(job, 1.0))
		var part := eat / maxf(other + eat, 1.0)
		var goods := [maxi(0, int(other * supply(b) * dear - int(local.get(job, 0)) * (1.0 - part))), maxi(0, int(eat * float(data["food_supply"]) * dear - int(local.get(job, 0)) * part))]
		var spent := int(goods[0]) + int(goods[1])
		var tax := vat(b, other - int(goods[0]) - int(local.get(job, 0)) * (1.0 - part)) + vat(b, eat - int(goods[1]) - int(local.get(job, 0)) * part, true)
		if _move(acc, b, "comune", tax, rep):
			rep["vat"] += tax
		var freight := int(spent * float(chains.data["freight"]))
		var carriers: Array = ctx.get("carriers", [])
		for hh: String in carriers:
			if _move(acc, b, hh, freight / carriers.size(), rep):
				rep["freight"][hh] = int(rep["freight"].get(hh, 0)) + freight / carriers.size()
		_move(acc, b, OUT, spent - (freight if not carriers.is_empty() else 0), rep)
		rep["books"][job] = [other + eat, spent + int(local.get(job, 0)) + ads + tax]


## D-086, D-161: what a town business holds above its keep goes to who works
## there, by what their own trade brought in (D-165, `margin`), or by wage
## when there are no books yet. Returns the total drawn.
func _draw_profits(acc: Dictionary, people: Array, jobs: Dictionary, payroll: Dictionary, rep: Dictionary, margin: Dictionary = {}) -> int:
	var staff := {}
	for p: Dictionary in people:
		if not p.get("deceased", false) and jobs.has(str(p.get("job", ""))) and acc.has(str(p.get("household", ""))):
			(staff.get_or_add(payer_for(jobs[p["job"]]), []) as Array).append([str(p["household"]), maxi(int(margin.get(p["job"], wage(jobs[p["job"]]))), 1), p["id"]])
	var total := 0
	for b: String in acc.keys():
		if not (b.begins_with("bld_") or b in ["cantina", "servizi"]):
			continue
		var keep := int(float(data["business_capital"]) * float(data["profit"]["keep_capital"])) + int(payroll.get(b, 0)) * int(data["profit"]["keep_weeks"])
		var extra := int(acc[b]) - keep
		if extra <= 0:
			continue
		var to: Array = staff.get(b, [[OUT, 1]])
		var sum := 0
		for x: Array in to:
			sum += int(x[1])
		for x: Array in to:
			if _move(acc, b, x[0], int(float(extra) * int(x[1]) / maxi(sum, 1)), rep):
				total += int(float(extra) * int(x[1]) / maxi(sum, 1))
				if x.size() > 2:
					rep["paid"].get_or_add(x[2], [0, 0])[1] += int(float(extra) * int(x[1]) / maxi(sum, 1))
	return total


static func _move(acc: Dictionary, from: String, to: String, cents: int, rep: Dictionary) -> bool:
	if cents <= 0 or from == to or not acc.has(from) or int(acc[from]) < cents:
		return false
	acc[from] = int(acc[from]) - cents
	acc[to] = int(acc.get(to, 0)) + cents
	rep["moved"] += cents
	return true


## Debug line for a villager's card.
static func describe(state: Dictionary, p: Dictionary) -> String:
	const Purse := preload("res://scripts/economy/purse.gd")
	var hh := str(p.get("household", ""))
	if state.is_empty() or not state["accounts"].has(hh):
		return ""
	return "Soldi della famiglia: %s." % Purse.money(Purse.balance(state, hh))
