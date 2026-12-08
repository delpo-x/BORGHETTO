extends "res://tests/framework/test_case.gd"
## D-155, D-157: prices of care, repairs, cars.

var care := preload("res://scripts/economy/care.gd").new()
var wear := preload("res://scripts/economy/wear.gd").new()


func before_each() -> void:
	care.load_default()
	wear.load_default()


func test_care_prices_rise_with_the_need() -> void:
	assert_true(care.price("visit", 1.0, 1.0) < care.price("specialist", 1.0, 1.0))
	assert_true(care.price("specialist", 1.0, 1.0) < care.price("operation", 1.0, 1.0))
	assert_true(care.price("visit", 1.0, 1.0, true) > care.price("visit", 1.0, 1.0), "a domicilio costa di più")
	assert_eq(care.kind(0, false), "operation")
	assert_eq(care.kind(99, true), "visit")


func test_care_index_follows_demand_and_supply() -> void:
	assert_true(care.index(1.0, 28.0, 4) > 1.0, "più malati")
	assert_true(care.index(1.0, 14.0, 2) > 1.0, "meno medici")
	assert_true(care.index(1.0, 7.0, 4) < 1.0, "pochi malati")


func test_wear_and_repairs() -> void:
	assert_true(is_equal_approx(wear.used("chair", 400.0, 1.0), 1.0))
	assert_true(wear.used("chair", 1.0, 4.0) > wear.used("chair", 1.0, 1.0), "giornate più lunghe, più usura")
	assert_true(wear.driven(100.0, 2.0) > wear.driven(100.0, 1.0), "conta anche il tempo")
	assert_true(wear.repair(wear.data["things"]["tap"], 35000, 1.0, true) > wear.repair(wear.data["things"]["tap"], 35000, 1.0, false))
	assert_true(wear.car_price("used", 0.0, 4, 1.0) < wear.car_price("used", 0.0, 1, 1.0), "più usato in vendita, prezzo più basso")
