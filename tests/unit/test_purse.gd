extends "res://tests/framework/test_case.gd"
## D-055: money moves between accounts, never created or lost.

const Purse := preload("res://scripts/economy/purse.gd")

var m: RefCounted


func before_each() -> void:
	m = Purse.new()
	m.load_default()


func test_data_loads() -> void:
	assert_true(m.errors.is_empty(), ", ".join(m.errors))


func test_start_and_pay() -> void:
	var st: Dictionary = m.start(1)
	assert_eq(Purse.balance(st, "player"), 30000)
	assert_eq(st["ledger"][0]["reason"], "dotazione")
	var r: Dictionary = m.pay(st, "player", "bld_bar_campanile", 500, "birra", 1, 600)
	assert_true(r["ok"])
	assert_eq(Purse.balance(r["state"], "player"), 29500)
	assert_eq(Purse.balance(r["state"], "bld_bar_campanile"), 500)
	assert_eq(Purse.total(r["state"]), 30000, "il denaro non si crea né si perde")
	assert_eq((r["state"]["ledger"] as Array).size(), 2)
	assert_eq(Purse.balance(st, "player"), 30000, "lo stato di partenza non cambia")


func test_no_overspending_but_fines_can_make_debt() -> void:
	var st: Dictionary = {"accounts": {"player": 200}, "ledger": []}
	var buy: Dictionary = m.pay(st, "player", "bar", 500, "birra", 1, 0)
	assert_false(buy["ok"])
	assert_eq(buy["reason"], "soldi insufficienti")
	var fine: Dictionary = m.pay(st, "player", "comune", m.fine("public_drunk"), "multa", 1, 0, true)
	assert_true(fine["ok"])
	assert_eq(Purse.balance(fine["state"], "player"), 200 - 10300)
	assert_false(m.pay(st, "player", "player", 10, "x", 1, 0)["ok"])
	assert_false(m.pay(st, "player", "bar", 0, "x", 1, 0)["ok"])


func test_money_text_and_save() -> void:
	assert_eq(Purse.money(1250), "€ 12,50")
	assert_eq(Purse.money(-300), "-€ 3,00")
	var st: Dictionary = m.pay(m.start(1), "player", "comune", 5500, "multa", 2, 30)["state"]
	var back := Purse.from_saved(JSON.parse_string(JSON.stringify(st)))
	assert_eq(back, st)
	assert_eq(Purse.from_saved("rotto"), {})


func test_every_bar_item_has_a_price() -> void:
	var Substances := load("res://scripts/social/substances.gd")
	var s: RefCounted = Substances.new()
	s.load_default()
	var mk: RefCounted = load("res://scripts/economy/market.gd").new()
	mk.load_default()
	for it: Dictionary in s.data["items"]:
		assert_true(mk.price(mk.start(), it["id"]) > 0, "manca il prezzo di mercato di " + it["id"])
