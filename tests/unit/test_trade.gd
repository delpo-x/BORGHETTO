extends "res://tests/framework/test_case.gd"
## Export and tourists (D-089).

const Trade := preload("res://scripts/economy/trade.gd")
const VillagerMoney := preload("res://scripts/economy/villager_money.gd")
const PopulationGenerator := preload("res://scripts/simulation/population_generator.gd")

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


func test_outside_clients_pay_only_for_filled_jobs() -> void:
	var notary := {"job": "notary", "status": "worker"}
	var fees: Dictionary = tr.client_fees([notary, {"job": "baker", "status": "worker"}], 1, 7)
	assert_eq(fees.keys(), ["notary"], "solo i mestieri con clienti fuori")
	assert_true(int(fees["notary"]) > 0)
	assert_true(int(tr.client_fees([notary], 1, 7, 0.5)["notary"]) < int(fees["notary"]), "mezza settimana, meno parcelle")
	assert_eq(tr.client_fees([{"job": "notary", "status": "worker", "deceased": true}], 1, 7), {})


func test_visible_tourists() -> void:
	assert_eq(tr.visible_count(0), 0)
	assert_eq(tr.visible_count(30), 3)
	assert_eq(tr.visible_count(500), int(tr.data["visible"]["max"]))
	var p := {"id": "tur_001"}
	assert_eq(tr.tourist_where(p, 3 * 60, 5), "", "di notte all'alloggio")
	assert_true(str(tr.tourist_where(p, 11 * 60, 5)) in tr.data["visible"]["spots"])
	var summer := 0
	var winter := 0
	for w in 2000:
		if tr.comes_back("tur_001", 7, 1, w): summer += 1
		if tr.comes_back("tur_001", 0, 1, w): winter += 1
	assert_true(summer > winter * 2, "si torna d'estate")


func test_ids_stay_unique_after_removals() -> void:
	var people := [{"id": "npc_001"}, {"id": "npc_007"}, {"id": "tur_002"}]
	assert_eq(PopulationGenerator.next_id(people), "npc_008")
	assert_eq(PopulationGenerator.next_id(people, "tur_"), "tur_003")


func test_short_lets_book_free_homes_and_price_follows_scarcity() -> void:
	var free := ["a#0", "a#1", "b#0", "c#0"]
	var few: Dictionary = tr.lodging(2, free, 10000.0)
	assert_eq((few["booked"] as Array).size(), 1, "2 turisti, una casa")
	var many: Dictionary = tr.lodging(20, free, 10000.0)
	assert_eq((many["booked"] as Array).size(), 4, "non più delle case libere")
	assert_true(int(many["price"]) > int(few["price"]), "case scarse, prezzo più alto")
	assert_eq((tr.lodging(5, [], 10000.0)["booked"] as Array).size(), 0)


func test_owner_of_free_home_is_stable() -> void:
	var owners := ["fam_1", "fam_2", "fam_3"]
	assert_eq(Trade.owner_of("a#0", owners, 7), Trade.owner_of("a#0", owners, 7))
	assert_true(Trade.owner_of("a#0", owners, 7) in owners)
	assert_eq(Trade.owner_of("a#0", [], 7), "fuori")


## D-140
func test_who_takes_the_taxi() -> void:
	var count := func(p: Dictionary, tiles: float, wet: bool, cpi: float) -> int:
		return range(100).filter(func(r: int) -> bool: return tr.takes_taxi(p, tiles, wet, cpi, r)).size()
	var adult := {"age": 40, "job": ""}
	var old := {"age": 80, "job": ""}
	assert_true(count.call(old, 20.0, false, 1.0) > count.call(adult, 20.0, false, 1.0), "gli anziani di più")
	assert_true(count.call(adult, 20.0, true, 1.0) > count.call(adult, 20.0, false, 1.0), "con la pioggia di più")
	assert_true(count.call(old, 20.0, false, 1.5) < count.call(old, 20.0, false, 1.0), "se è caro di meno")
	assert_eq(count.call(old, 5.0, true, 1.0), 0, "vicino si va a piedi")
	assert_eq(count.call({"age": 15, "job": ""}, 20.0, true, 1.0), 0, "minorenni no")
	assert_eq(count.call({"age": 75, "job": "taxi_driver"}, 20.0, true, 1.0), 0, "il tassista guida")


func test_taxi_drives_between_all_doors() -> void:
	var world := preload("res://scripts/world/world_data.gd").new()
	world.load_all()
	var zone: RefCounted = world.zones["ext_borghetto"]
	var Taxi := preload("res://scripts/world/taxi_view.gd")
	var park: Vector2i = Taxi.stop_near(zone, Vector2i(23, 16))
	var grid: AStarGrid2D = Taxi.roads(zone)
	var doors: Dictionary = preload("res://scripts/npc/npc_placement.gd").home_anchors(zone)
	for d: String in doors:
		assert_true(not grid.get_id_path(park, Taxi.stop_near(zone, doors[d])).is_empty(), d)
	var car: Node2D = Taxi.new()
	assert_true(car.setup(zone, 16, park, Taxi.stop_near(zone, doors["bld_bar_campanile"]), Taxi.stop_near(zone, doors["bld_officina"])))
	var seen: Array = []
	car.at_pickup.connect(func() -> void: seen.append("pickup"))
	car.at_drop.connect(func() -> void: seen.append("drop"))
	car.back.connect(func() -> void: seen.append("back"))
	for i in 600:
		car.step(0.1)
	assert_eq(seen, ["pickup"], "aspetta il passeggero")
	car.ready_to_go = true
	for i in 900:
		car.step(0.1)
	assert_eq(seen, ["pickup", "drop", "back"])
	car.free()
