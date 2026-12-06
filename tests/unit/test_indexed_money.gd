extends "res://tests/framework/test_case.gd"
## Pensions, benefits and bills follow prices (D-080).

const VillagerMoney := preload("res://scripts/economy/villager_money.gd")
const Purse := preload("res://scripts/economy/purse.gd")


func _run(energy: float, cpi: float) -> Dictionary:
	var vm: RefCounted = VillagerMoney.new()
	vm.load_default()
	var people := [{"id": "old", "age": 75, "status": "retired", "household": "hh_1", "job": ""}]
	var hh := [{"id": "hh_1", "kind": "elderly"}]
	var st: Dictionary = vm.setup({"accounts": {}, "ledger": []}, hh, {"jobs": []}, 1)
	var before := Purse.balance(st, "hh_1")
	var after: Dictionary = vm.week(st, people, hh, {"jobs": []}, 2, 200, 1.0, 1.0, energy, cpi)["state"]
	return {"delta": Purse.balance(after, "hh_1") - before, "fuori": Purse.balance(after, "fuori"), "total": Purse.total(after) == Purse.total(st)}


func test_pension_follows_cpi_and_bills_follow_energy() -> void:
	var base := _run(1.0, 1.0)
	var dear_life := _run(1.0, 1.2)
	var dear_energy := _run(1.5, 1.0)
	assert_true(dear_life["delta"] > base["delta"], "la pensione rivalutata copre di più")
	assert_true(dear_energy["delta"] < base["delta"], "bollette più care")
	assert_true(base["total"] and dear_life["total"] and dear_energy["total"], "nessun soldo creato")


func test_profit_goes_to_the_manager_household() -> void:
	var vm: RefCounted = VillagerMoney.new()
	vm.load_default()
	var jobs := {"jobs": [{"id": "supermarket_manager", "workplace": "bld_alimentari", "physical_class": "light"}]}
	var people := [{"id": "m", "age": 40, "status": "worker", "household": "hh_1", "job": "supermarket_manager"}]
	var hh := [{"id": "hh_1", "kind": "family"}]
	var st: Dictionary = vm.setup({"accounts": {}, "ledger": []}, hh, jobs, 1)
	st["accounts"]["bld_alimentari"] = 5000000
	var after: Dictionary = vm.week(st, people, hh, jobs, 2, 200)["state"]
	var keep: int = int(vm.data["business_capital"]) + vm.wage(jobs["jobs"][0]) * int(vm.data["profit"]["keep_weeks"])
	assert_eq(Purse.balance(after, "bld_alimentari"), keep, "la cassa resta alla riserva")
	assert_true(Purse.balance(after, "hh_1") > Purse.balance(st, "hh_1") + 2000000, "l'utile va al titolare")
	assert_eq(Purse.total(after), Purse.total(st), "nessun soldo creato")


func test_rich_households_spend_from_savings() -> void:
	var vm: RefCounted = VillagerMoney.new()
	vm.load_default()
	var people := [{"id": "a", "age": 40, "status": "unemployed", "household": "hh_1", "job": ""},
		{"id": "b", "age": 40, "status": "unemployed", "household": "hh_2", "job": ""}]
	var hh := [{"id": "hh_1", "kind": "family"}, {"id": "hh_2", "kind": "family"}]
	var st: Dictionary = vm.setup({"accounts": {}, "ledger": []}, hh, {"jobs": []}, 1)
	st["accounts"]["hh_2"] = int(st["accounts"]["hh_2"]) + 2000000
	var after: Dictionary = vm.week(st, people, hh, {"jobs": []}, 2, 200)["state"]
	var spent1: int = Purse.balance(st, "hh_1") - Purse.balance(after, "hh_1")
	var spent2: int = Purse.balance(st, "hh_2") - Purse.balance(after, "hh_2")
	assert_true(spent2 > spent1 + 150000, "chi ha più risparmi spende di più")
	assert_eq(Purse.total(after), Purse.total(st), "nessun soldo creato")
