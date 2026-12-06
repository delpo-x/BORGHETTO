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
