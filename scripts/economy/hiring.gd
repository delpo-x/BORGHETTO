extends RefCounted
## Vacancies, hiring and layoffs (D-077). Pure: returns what changes,
## {hired: [[person_id, job_id]], let_go: [person_id], vacant: {job: n}};
## the caller sets job, status and hired_day on the people.

const Purse := preload("res://scripts/economy/purse.gd")
const PATH := "res://data/definitions/economy/hiring.json"

var errors: PackedStringArray = PackedStringArray()
var data: Dictionary = {}


func load_default() -> bool:
	return load_text(FileAccess.get_file_as_string(PATH))


func load_text(text: String) -> bool:
	errors.clear()
	var v: Variant = JSON.parse_string(text)
	if typeof(v) != TYPE_DICTIONARY or int(v.get("schema_version", -1)) != 1:
		errors.append("assunzioni: JSON non valido")
		return false
	for k in ["reserve_weeks", "start_weeks", "cut_weeks", "max_hires", "never_cut"]:
		if not v.has(k):
			errors.append("assunzioni: manca '%s'" % k)
	if errors.is_empty():
		data = v
	return errors.is_empty()


## Living holders per job.
static func holders(people: Array) -> Dictionary:
	var out := {}
	for p: Dictionary in people:
		if not p.get("deceased", false) and str(p.get("job", "")) != "":
			out[p["job"]] = int(out.get(p["job"], 0)) + 1
	return out


## vm: VillagerMoney (payer_of, wage, data.wage_by_job); jobs: {id: job}.
## D-179: `owners` {person: [till]} are never let go by their own firm; `young`
## {till: true} are firms just opened: they hire with start_weeks in reserve.
func week(people: Array, jobs: Dictionary, economy: Dictionary, vm: RefCounted, adult: int, seed: int, day: int, favour: Dictionary = {}, able := Callable(), owners: Dictionary = {}, young: Dictionary = {}) -> Dictionary:
	var res := {"hired": [], "let_go": [], "vacant": {}}
	var held := holders(people)
	var payroll := {}
	var staff := {}
	for p: Dictionary in people:
		if p.get("deceased", false) or not jobs.has(str(p.get("job", ""))):
			continue
		var payer: String = vm.payer_for(jobs[p["job"]])
		payroll[payer] = int(payroll.get(payer, 0)) + vm.wage(jobs[p["job"]])
		(staff.get_or_add(payer, []) as Array).append(p)
	# Layoffs first: who cannot pay does not hire.
	var cutting := {}
	for payer: String in staff:
		if payer in data["never_cut"] or economy.is_empty():
			continue
		if Purse.balance(economy, payer) >= int(payroll[payer]) * int(data["cut_weeks"]):
			continue
		var list: Array = (staff[payer] as Array).filter(func(p: Dictionary) -> bool: return not payer in owners.get(p["id"], []))
		if list.is_empty():
			continue
		list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return int(a.get("hired_day", 0)) > int(b.get("hired_day", 0)) or (int(a.get("hired_day", 0)) == int(b.get("hired_day", 0)) and str(a["id"]) > str(b["id"])))
		res["let_go"].append(list[0]["id"])
		held[list[0]["job"]] = int(held[list[0]["job"]]) - 1
		payroll[payer] = int(payroll[payer]) - vm.wage(jobs[list[0]["job"]])
		cutting[payer] = true
	var ids: Array = jobs.keys()
	ids.sort()
	var taken := {}
	for j: String in ids:
		var job: Dictionary = jobs[j]
		var open := int(job.get("slots", 1)) - int(held.get(j, 0))
		if open <= 0:
			continue
		res["vacant"][j] = open
		if vm.data["wage_by_job"].has(j):
			if not people.any(func(p: Dictionary) -> bool: return p.get("degree", "") == job.get("degree", j) and str(p.get("status", "")) == "unemployed" and not p.get("deceased", false)):
				continue  # closed profession: it takes a degree (D-161)
		var payer: String = vm.payer_for(job)
		while open > 0 and (res["hired"] as Array).size() < int(data["max_hires"]) and not cutting.has(payer):
			var w: int = vm.wage(job)
			if not economy.is_empty() and payer not in data["never_cut"] \
					and Purse.balance(economy, payer) < (int(payroll.get(payer, 0)) + w) * int(data["start_weeks" if young.has(payer) else "reserve_weeks"]):
				break
			var best: Dictionary = {}
			var best_score := -INF
			for p: Dictionary in people:
				if p.get("deceased", false) or str(p.get("status", "")) != "unemployed" or taken.has(p["id"]):
					continue
				var age := int(p.get("age", 0))
				if vm.data["wage_by_job"].has(j) and p.get("degree", "") != job.get("degree", j):
					continue
				if age < maxi(adult, int(job.get("age_min", adult))) or age > int(job.get("age_max", 99)):
					continue
				if job.has("gender") and p.get("gender", "") != job["gender"]:
					continue
				var s := -float(age) * 0.5 + float(absi(hash([seed, p["id"], day, "assunzione"])) % 100) * 0.3 + float(favour.get(p["id"], 0))  # D-121: a good word
				if able.is_valid():
					s += 60.0 * float(able.call(p, j))  # D-169: who knows the job
				if s > best_score:
					best_score = s
					best = p
			if best.is_empty():
				break
			taken[best["id"]] = true
			res["hired"].append([best["id"], j])
			payroll[payer] = int(payroll.get(payer, 0)) + w
			open -= 1
			res["vacant"][j] = open
	return res
