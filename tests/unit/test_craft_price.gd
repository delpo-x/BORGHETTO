extends "res://tests/framework/test_case.gd"
## The town craftsman's price: the firms' margin only with services on.

const World := preload("res://scripts/world/world.gd")


func test_services_off_unchanged() -> void:
	assert_eq(World.craft_price(1234.9, false, 0.15), 1234, "spenti: come prima")


func test_services_on_takes_the_margin() -> void:
	assert_eq(World.craft_price(1000.0, true, 0.15), 1150, "accesi: margine delle imprese")


func test_margin_is_the_configured_one() -> void:
	var caps: RefCounted = preload("res://scripts/enterprise/capabilities.gd").new()
	caps.load_default()
	assert_eq(float(caps.data["margin"]), 0.15, "margine letto da capabilities.json")
