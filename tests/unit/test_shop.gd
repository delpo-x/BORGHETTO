extends "res://tests/framework/test_case.gd"
## Shops and goods (D-074): all-or-nothing sales, no money or items from nothing.

const Shop := preload("res://scripts/economy/shop.gd")
const Purse := preload("res://scripts/economy/purse.gd")
const Market := preload("res://scripts/economy/market.gd")

var shop: RefCounted
var purse: RefCounted
var mk: RefCounted
var pr: Dictionary


func before_each() -> void:
	shop = Shop.new()
	shop.load_default()
	purse = Purse.new()
	purse.load_default()
	mk = Market.new()
	mk.load_default()
	pr = mk.start()


func test_data_loads() -> void:
	assert_true(shop.errors.is_empty(), ", ".join(shop.errors))


func test_buying_moves_money_stock_and_goods_together() -> void:
	var eco: Dictionary = purse.start(1)
	var stock: Dictionary = shop.setup({})
	var total := Purse.total(eco)
	var r: Dictionary = shop.buy(purse, stock, {}, eco, "bld_alimentari", "bread", 1, 600, mk, pr)
	assert_true(r["ok"])
	assert_eq(r["goods"], {"bread": 1})
	assert_eq(int(r["stock"]["bld_alimentari"]["bread"]), int(stock["bld_alimentari"]["bread"]) - 1)
	var cents := int(r["cents"])
	assert_eq(cents, mk.price(pr, "bread", int(stock["bld_alimentari"]["bread"])))
	assert_eq(Purse.balance(r["economy"], Purse.PLAYER), Purse.balance(eco, Purse.PLAYER) - cents)
	assert_eq(Purse.balance(r["economy"], "bld_alimentari"), cents)
	assert_eq(int(r["prices"]["bread"]["bought"]), 1, "il mercato conta l'acquisto")
	assert_eq(Purse.total(r["economy"]), total, "nessun soldo creato")


func test_refusals_change_nothing() -> void:
	var eco := {"accounts": {Purse.PLAYER: 100}, "ledger": []}
	var stock: Dictionary = shop.setup({})
	var r: Dictionary = shop.buy(purse, stock, {}, eco, "bld_alimentari", "bread", 1, 600, mk, pr)
	assert_eq(r["why"], "money")
	assert_eq(r["stock"], stock)
	assert_eq(r["goods"], {})
	stock["bld_alimentari"]["flowers"] = 0
	r = shop.buy(purse, stock, {}, purse.start(1), "bld_alimentari", "flowers", 1, 600, mk, pr)
	assert_eq(r["why"], "sold_out")


func test_restock_is_paid_and_limited_by_money() -> void:
	var stock: Dictionary = shop.setup({})
	for i in stock["bld_alimentari"]:
		stock["bld_alimentari"][i] = 0
	var eco := {"accounts": {"bld_alimentari": 1000}, "ledger": []}
	var r: Dictionary = shop.restock(purse, stock, eco, 2, mk, pr)
	assert_true(int(r["bought"]) > 0)
	assert_true(Purse.balance(r["economy"], "bld_alimentari") >= 0)
	assert_eq(Purse.total(r["economy"]), 1000)
	var rich := {"accounts": {"bld_alimentari": 1000000}, "ledger": []}
	r = shop.restock(purse, stock, rich, 2, mk, pr)
	assert_eq(r["stock"], shop.setup({}), "con i soldi torna tutto pieno")


func test_goods_and_gifts() -> void:
	var g := Shop.add({}, "fruit", 2)
	g = Shop.take(g, "fruit")
	assert_eq(g, {"fruit": 1})
	assert_eq(Shop.take({}, "fruit"), {})
	var warm := {"traits": {"empathy": 90}}
	var cold := {"traits": {"empathy": 20}}
	assert_eq(shop.gift_warmth("flowers", warm), 2 * shop.gift_warmth("flowers", cold))


func test_town_buys_from_shelves() -> void:
	var stock: Dictionary = shop.setup({})
	var r: Dictionary = shop.town_buy(stock, 100, mk, pr, 1, 7)
	var left: Dictionary = r["stock"]["bld_alimentari"]
	assert_true(int(left["bread"]) < 12 and int(left["bread"]) >= 0, "il paese prende il pane")
	assert_eq(int(stock["bld_alimentari"]["bread"]), 12, "lo stato di partenza non cambia")
	assert_eq(int(r["unmet"]), 0)
	var big: Dictionary = shop.town_buy(stock, 1000, mk, pr, 1, 7)
	assert_eq(int(big["stock"]["bld_alimentari"]["bread"]), 0, "mai sotto zero")
	assert_true(int(big["unmet"]) > 0, "chi non trova conta come domanda")


func test_every_catalogue_object_has_a_picture_and_a_moving_price() -> void:
	var skills: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/definitions/simulation/skills.json"))
	assert_true(shop.catalogue["groups"].size() > 10)
	for g: Dictionary in shop.catalogue["groups"]:
		for id: String in g["items"]:
			assert_true(ResourceLoader.exists("res://assets/sprites/furniture/item_%s.png" % id.trim_prefix("obj_")), id)
			assert_true(not g["items"][id].has("skill") or skills["skills"].has(g["items"][id]["skill"]) or skills["arts"].has(g["items"][id]["skill"]), id)
	assert_true(shop.order_price("obj_laptop", 1, 1, 1.0) != shop.order_price("obj_laptop", 1, 2, 1.0))
	assert_eq(shop.order_price("bread", 1, 1, 1.0), 0)
