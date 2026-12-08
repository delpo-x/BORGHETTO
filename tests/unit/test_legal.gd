extends "res://tests/framework/test_case.gd"
## The lawyer's fees and the bank's, paid in town (D-112).

const Legal := preload("res://scripts/economy/legal.gd")
const Purse := preload("res://scripts/economy/purse.gd")
const VillagerMoney := preload("res://scripts/economy/villager_money.gd")

var l: RefCounted


func before_each() -> void:
	l = Legal.new()
	l.load_default()


func test_data_loads() -> void:
	assert_true(l.errors.is_empty(), ", ".join(l.errors))


func test_fee_on_a_fine_stops_at_the_money_left() -> void:
	assert_eq(l.fine_fee(10000, 50000), 2000)
	assert_eq(l.fine_fee(10000, 500), 500)
	assert_eq(l.fine_fee(10000, -300), 0, "chi è in debito non paga l'avvocato")


func test_only_a_living_lawyer_works() -> void:
	assert_true(l.at_work([{"job": "lawyer", "status": "worker"}]))
	assert_false(l.at_work([{"job": "lawyer", "status": "worker", "deceased": true}, {"job": "notary", "status": "worker"}]))


func test_cell_lawyer_and_bail() -> void:
	assert_eq(l.cell_fee(60000), 12000)
	assert_true(l.cell_won(59))
	assert_false(l.cell_won(60))
	assert_eq(l.bail(23.2, 1.0), 48000)
	assert_eq(l.bail(0.1, 1.5), 3000, "almeno un'ora")


func test_settlement_leaves_the_worker_most_of_it() -> void:
	var s: Dictionary = l.settlement(40000)
	assert_eq(s, {"settlement": 80000, "fee": 16000})
	assert_true(l.disputes(0))
	assert_false(l.disputes(99))


func test_collect_moves_money_and_skips_who_cannot_pay() -> void:
	var st := {"accounts": {"a": 1000, "b": 10, "banca": 0}, "ledger": []}
	var r: Dictionary = Purse.collect(st, "banca", {"a": 400, "b": 400, "banca": 400, "nessuno": 400}, "canone", 3)
	assert_eq(r["total"], 400)
	assert_eq(r["state"]["accounts"], {"a": 600, "b": 10, "banca": 400})
	assert_eq((r["state"]["ledger"] as Array).size(), 1, "una riga sola di registro")
	assert_eq(st["accounts"]["a"], 1000, "stato di partenza intatto")


func test_bank_and_office_pay_from_inside_the_town() -> void:
	var vm: RefCounted = VillagerMoney.new()
	vm.load_default()
	assert_eq(vm.payer_for({"id": "bank_manager", "workplace": "bld_palazzo_uffici"}), "banca")
	assert_eq(vm.payer_for({"id": "lawyer", "workplace": "bld_palazzo_uffici"}), "bld_palazzo_uffici")


func test_lawsuits_against_the_comune_are_rare_and_adult() -> void:
	var people := [{"id": "kid", "age": 15}, {"id": "a", "age": 40}, {"id": "t", "age": 40, "tourist": true}, {"id": "l", "age": 40, "job": "lawyer"}]
	var n := 0
	var won := 0
	for week in 1000:
		var s: Dictionary = l.comune_suit(people, 1, week)
		if s.is_empty():
			continue
		n += 1
		won += 1 if s["won"] else 0
		assert_eq(s["who"]["id"], "a", "solo adulti del paese, mai l'avvocato")
	assert_true(n > 80 and n < 250, "cause: %d su 1000 settimane" % n)
	assert_true(won > 0 and won < n, "si vince e si perde")
	assert_eq(l.comune_suit([{"id": "kid", "age": 15}], 1, 3), {})
	assert_true(l.appeal_won(0) and not l.appeal_won(99))
	assert_eq(l.won_fee(10000), 2000)
