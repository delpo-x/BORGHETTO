extends "res://tests/framework/test_case.gd"
## Prices by Marshall's scissors (D-075).

const Market := preload("res://scripts/economy/market.gd")

var mk: RefCounted


func before_each() -> void:
	mk = Market.new()
	mk.load_default()


func test_data_loads() -> void:
	assert_true(mk.errors.is_empty(), ", ".join(mk.errors))


func test_equilibrium_follows_demand_and_supply() -> void:
	assert_near(Market.equilibrium(100.0, 1.0, 1.0, 0.5, 1.5), 100.0, 0.001)
	assert_true(Market.equilibrium(100.0, 2.0, 1.0, 0.5, 1.5) > 100.0, "più domanda, prezzo più alto")
	assert_true(Market.equilibrium(100.0, 1.0, 2.0, 0.5, 1.5) < 100.0, "più offerta, prezzo più basso")
	# rigid curves move the price more than elastic ones
	assert_true(Market.equilibrium(100.0, 2.0, 1.0, 0.2, 0.3) > Market.equilibrium(100.0, 2.0, 1.0, 1.0, 2.0))


func test_no_price_is_fixed() -> void:
	var a: Dictionary = mk.start()
	var b: Dictionary = a
	var seen := {}
	for w in range(1, 30):
		b = mk.week(b, 90, 42, w)
		seen[mk.price(b, "fruit")] = true
	assert_true(seen.size() > 3, "la frutta cambia prezzo con le stagioni")


func test_buying_and_shortage_raise_the_price() -> void:
	var s: Dictionary = mk.start()
	for i in 10:
		s = Market.note(s, "bread")
	s = Market.delivered(s, "bread", 3)
	var after: Dictionary = mk.week(s, 90, 1, 1)
	var calm: Dictionary = mk.week(mk.start(), 90, 1, 1)
	assert_true(mk.price(after, "bread") > mk.price(calm, "bread"))
	assert_eq(int(after["bread"]["bought"]), 0, "i conteggi ripartono")


func test_fewer_people_lower_the_price_and_bounds_hold() -> void:
	var s: Dictionary = mk.start()
	var empty: Dictionary = s
	for w in range(1, 20):
		empty = mk.week(empty, 5, 1, w)
	assert_true(mk.price(empty, "cheese") < mk.price(s, "cheese"))
	assert_true(mk.price(empty, "cheese") >= int(600 * float(mk.data["floor"])))


func test_scarcity_on_the_shelf() -> void:
	var s: Dictionary = mk.start()
	assert_true(mk.price(s, "bread", 1) > mk.price(s, "bread", 12))
	assert_eq(mk.price(s, "bread", 12), 250)
	assert_near(mk.food_index(s), 1.0, 0.0001)


func test_energy_and_cpi() -> void:
	var s: Dictionary = mk.start()
	assert_near(mk.cpi(s), 1.0, 0.0001)
	s["energy"]["price"] = 150.0
	assert_near(mk.index_of(s, "energy"), 1.5, 0.0001)
	assert_true(mk.cpi(s) > 1.1, "l'energia cara alza il carovita")
	var moved := {}
	var e: Dictionary = mk.start()
	for w in range(1, 20):
		e = mk.week(e, 90, 3, w)
		moved[mk.price(e, "energy")] = true
	assert_true(moved.size() > 3, "le bollette oscillano")


func test_spending_moves_demand() -> void:
	var st: Dictionary = mk.complete({})
	var base: Dictionary = mk.curves(st, "bread", 90, 1, 7)
	var same: Dictionary = mk.curves(st, "bread", 90, 1, 7, float(mk.data["spend_ref"]))
	var rich: Dictionary = mk.curves(st, "bread", 90, 1, 7, float(mk.data["spend_ref"]) * 2.0)
	assert_near(float(same["demand"]), float(base["demand"]), 0.0001)
	assert_true(float(rich["target"]) > float(base["target"]), "più spesa, prezzo più alto")
	var energy: Dictionary = mk.curves(st, "energy", 90, 1, 7, float(mk.data["spend_ref"]) * 2.0)
	assert_near(float(energy["demand"]), float(mk.curves(st, "energy", 90, 1, 7)["demand"]), 0.0001)
