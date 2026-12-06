extends "res://tests/framework/test_case.gd"
## Export and tourists (D-089).

const Trade := preload("res://scripts/economy/trade.gd")
const VillagerMoney := preload("res://scripts/economy/villager_money.gd")

var tr: RefCounted


func before_each() -> void:
	tr = Trade.new()
	tr.load_default()


func _sum(d: Dictionary) -> int:
	var t := 0
	for k in d:
		t += int(d[k])
	return t


func test_export_needs_carriers_and_cheap_prices() -> void:
	assert_eq(_sum(tr.export_week(0, 1.0, 1, 7)), 0, "senza camionista e corriere niente export")
	var cheap := _sum(tr.export_week(2, 1.0, 1, 7))
	var dear := _sum(tr.export_week(2, 1.5, 1, 7))
	assert_true(cheap > 0 and dear < cheap, "paese caro, export più basso")
	var people := [{"job": "truck_driver", "status": "worker"}, {"job": "courier", "status": "worker"}, {"job": "taxi_driver", "status": "worker"}]
	assert_eq(tr.carriers(people), 2)


func test_tourists_follow_season() -> void:
	assert_eq(Trade.month_of(0), 0)
	assert_eq(Trade.month_of(31 + 28 + 31 + 30 + 31 + 30 + 5), 6, "luglio")
	assert_true(tr.tourists(7, 1.0, 1, 7) > tr.tourists(0, 1.0, 1, 7) * 3, "agosto pieno, gennaio vuoto")
	assert_true(_sum(tr.tourist_spend(10, 1.0)) > 0)


func test_services_paid_in_town() -> void:
	var vm: RefCounted = VillagerMoney.new()
	vm.load_default()
	assert_eq(vm.payer_for({"id": "plumber", "workplace": ""}), "servizi")
	assert_eq(vm.payer_for({"id": "actor", "workplace": ""}), "fuori")
	assert_eq(vm.payer_for({"id": "truck_driver", "workplace": ""}), "fuori")
