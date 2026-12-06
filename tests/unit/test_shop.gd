extends "res://tests/framework/test_case.gd"
## Shops and goods (D-074): all-or-nothing sales, no money or items from nothing.

const Shop := preload("res://scripts/economy/shop.gd")
const Purse := preload("res://scripts/economy/purse.gd")

var shop: RefCounted
var purse: RefCounted


func before_each() -> void:
	shop = Shop.new()
	shop.load_default()
	purse = Purse.new()
	purse.load_default()


func test_data_loads() -> void:
	assert_true(shop.errors.is_empty(), ", ".join(shop.errors))


func test_buying_moves_money_stock_and_goods_together() -> void:
	var eco: Dictionary = purse.start(1)
	var stock: Dictionary = shop.setup({})
	var total := Purse.total(eco)
	var r: Dictionary = shop.buy(purse, stock, {}, eco, "bld_alimentari", "bread", 1, 600)
	assert_true(r["ok"])
	assert_eq(r["goods"], {"bread": 1})
	assert_eq(int(r["stock"]["bld_alimentari"]["bread"]), int(stock["bld_alimentari"]["bread"]) - 1)
	assert_eq(Purse.balance(r["economy"], Purse.PLAYER), Purse.balance(eco, Purse.PLAYER) - 250)
	assert_eq(Purse.balance(r["economy"], "bld_alimentari"), 250)
	assert_eq(Purse.total(r["economy"]), total, "nessun soldo creato")


func test_refusals_change_nothing() -> void:
	var eco := {"accounts": {Purse.PLAYER: 100}, "ledger": []}
	var stock: Dictionary = shop.setup({})
	var r: Dictionary = shop.buy(purse, stock, {}, eco, "bld_alimentari", "bread", 1, 600)
	assert_eq(r["why"], "money")
	assert_eq(r["stock"], stock)
	assert_eq(r["goods"], {})
	stock["bld_alimentari"]["flowers"] = 0
	r = shop.buy(purse, stock, {}, purse.start(1), "bld_alimentari", "flowers", 1, 600)
	assert_eq(r["why"], "sold_out")


func test_restock_is_paid_and_limited_by_money() -> void:
	var stock: Dictionary = shop.setup({})
	for i in stock["bld_alimentari"]:
		stock["bld_alimentari"][i] = 0
	var eco := {"accounts": {"bld_alimentari": 1000}, "ledger": []}
	var r: Dictionary = shop.restock(purse, stock, eco, 2)
	assert_true(int(r["bought"]) > 0)
	assert_true(Purse.balance(r["economy"], "bld_alimentari") >= 0)
	assert_eq(Purse.total(r["economy"]), 1000)
	var rich := {"accounts": {"bld_alimentari": 1000000}, "ledger": []}
	r = shop.restock(purse, stock, rich, 2)
	assert_eq(r["stock"], shop.setup({}), "con i soldi torna tutto pieno")


func test_goods_and_gifts() -> void:
	var g := Shop.add({}, "fruit", 2)
	g = Shop.take(g, "fruit")
	assert_eq(g, {"fruit": 1})
	assert_eq(Shop.take({}, "fruit"), {})
	var warm := {"traits": {"empathy": 90}}
	var cold := {"traits": {"empathy": 20}}
	assert_eq(shop.gift_warmth("flowers", warm), 2 * shop.gift_warmth("flowers", cold))
