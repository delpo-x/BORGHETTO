extends "res://tests/framework/test_case.gd"
## D-057: villagers earn, spend and keep money; money is never created.

const VillagerMoney := preload("res://scripts/economy/villager_money.gd")
const Purse := preload("res://scripts/economy/purse.gd")
const PopulationGenerator := preload("res://scripts/simulation/population_generator.gd")

var v: RefCounted
var gen: RefCounted
var pop: Dictionary


func before_each() -> void:
	v = VillagerMoney.new()
	v.load_default()
	gen = PopulationGenerator.new()
	gen.load_default()
	pop = gen.generate(42)


func _economy() -> Dictionary:
	return v.setup({"accounts": {}, "ledger": []}, pop["households"], gen.jobs_cat, 1)


func test_data_loads() -> void:
	assert_true(v.errors.is_empty(), ", ".join(v.errors))


func test_setup_opens_accounts_once() -> void:
	var st := _economy()
	for h: Dictionary in pop["households"]:
		assert_true(Purse.balance(st, h["id"]) > 0, "risparmi di " + h["id"])
	assert_true(st["accounts"].has("comune") and st["accounts"].has("bld_alimentari"))
	assert_eq(v.setup(st, pop["households"], gen.jobs_cat, 2), st, "seconda volta: niente cambia")


func test_money_is_conserved_over_a_year() -> void:
	var st := _economy()
	var before := Purse.total(st)
	var rep: Dictionary = {}
	# the trades without a shop are paid by the hour in world.gd (D-159)
	var jobs := {"jobs": gen.jobs_cat["jobs"].filter(func(j: Dictionary) -> bool: return v.payer_for(j) != "servizi")}
	for w in 52:
		var m: Dictionary = v.week(st, pop["people"], pop["households"], jobs, w + 2, 200)
		st = m["state"]
		rep = m["report"]
		# money from outside comes through export and tourists (D-089)
		var tr: RefCounted = load("res://scripts/economy/trade.gd").new()
		tr.load_default()
		var purse: RefCounted = Purse.new()
		purse.load_default()
		for part: Dictionary in [tr.export_week(tr.carriers(pop["people"]), 1.0, 1, w), tr.tourist_spend(tr.tourists(w % 12, 1.0, 1, w), 1.0)]:
			for acc: String in part:
				var r: Dictionary = purse.pay(st, "fuori", acc, int(part[acc]), "da fuori", w + 2, 0)
				if r["ok"]:
					st = r["state"]
	assert_eq(Purse.total(st), before, "il denaro non si crea né si perde")
	print("  settimana 52: ", rep)
	assert_true(int(rep["wages"]) > 0 and int(rep["pensions"]) > 0)
	assert_true((rep["short"] as Array).size() <= pop["households"].size() / 10, "di norma le famiglie arrivano a fine mese")
	assert_true(int(rep["unpaid_wages"]) <= 3, "di norma gli stipendi si pagano")
	for a: String in st["accounts"]:
		assert_true(int(st["accounts"][a]) >= 0, "nessun conto in rosso: " + a)


func test_wages_and_payers() -> void:
	assert_eq(v.payer_of("bld_scuola"), "comune")
	assert_eq(v.payer_of(""), "fuori")
	assert_eq(v.payer_of("bld_bar_campanile"), "bld_bar_campanile")
	assert_eq(v.wage({"id": "doctor", "physical_class": "office"}), 100000)
	assert_eq(v.wage({"id": "clerk", "physical_class": "office"}), 38000)


func test_the_dead_earn_nothing() -> void:
	var st := _economy()
	var p: Dictionary = {}
	for q: Dictionary in pop["people"]:
		if q["job"] != "":
			p = q.duplicate()
			break
	p["deceased"] = true
	var alone: Dictionary = v.week(st, [p], pop["households"], gen.jobs_cat, 2, 200)
	assert_eq(int(alone["report"]["wages"]), 0)
	assert_true(VillagerMoney.describe(st, p).begins_with("Soldi della famiglia"))


## D-161
func test_vat_is_inside_the_price() -> void:
	assert_eq(v.vat("cantina", 12200), 2200)
	assert_eq(v.vat("bld_alimentari", 11000, true), 1000)
	assert_eq(v.vat("bld_palazzo_uffici", 12200), 0, "chi vende servizi non la versa")
	assert_eq(v.vat("hh_001", 12200), 0)


func test_longer_studies_pay_more() -> void:
	var study: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/definitions/economy/study.json"))
	for j: String in study["years"]:
		assert_true(v.data["wage_by_job"].has(j), j)
	for j: String in ["doctor", "dentist", "optician", "notary", "game_developer"]:
		assert_true(int(v.data["wage_by_job"][j]) > 1.5 * int(v.data["wage_by_class"]["office"]), j)
