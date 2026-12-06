extends "res://tests/framework/test_case.gd"
## Home rents and bank loans (D-082).

const Housing := preload("res://scripts/economy/housing.gd")
const Credit := preload("res://scripts/economy/credit.gd")
const Lifecycle := preload("res://scripts/simulation/lifecycle.gd")

var ho: RefCounted
var cr: RefCounted


func before_each() -> void:
	ho = Housing.new()
	ho.load_default()
	cr = Credit.new()
	cr.load_default()


func test_rent_follows_homes_and_households() -> void:
	var r_empty := 0.0
	var r_full := 0.0
	for w in range(1, 20):
		r_empty = ho.week(r_empty, 30, 64, 1, w)
		r_full = ho.week(r_full, 64, 64, 1, w)
	assert_true(r_empty < r_full, "case vuote, affitti bassi")
	assert_near(r_full, 12000.0, 12000.0 * 0.05)


func test_tenure_is_fixed_and_shares_hold() -> void:
	var n := 0
	for i in 1000:
		if ho.renter({"id": "hh_%d" % i, "kind": "family"}, 3):
			n += 1
	assert_true(n > 230 and n < 370, "circa il 30%% affitta: %d" % n)
	assert_eq(ho.renter({"id": "x"}, 3), ho.renter({"id": "x"}, 3))


func test_rate_moves_with_lending_and_deposits() -> void:
	var base: float = cr.rate(0, 40000000)
	assert_near(base, 0.06, 0.0001)
	assert_true(cr.rate(5000000, 40000000) > base, "più prestiti, tasso più alto")
	assert_true(cr.rate(0, 80000000) < base, "più depositi, tasso più basso")


func test_instalments_and_rules() -> void:
	var inst := Credit.instalment(300000, 0.06, 52)
	assert_true(inst * 52 > 300000 and inst * 52 < 300000 * 1.05)
	assert_eq(cr.allowed(800000, 0.06, 0, false, {}), "senza lavoro prestiamo solo la cifra più piccola")
	assert_eq(cr.allowed(100000, 0.06, 0, false, {}), "")
	assert_eq(cr.allowed(300000, 0.06, 33000, false, {}), "")
	assert_ne(cr.allowed(100000, 0.06, 33000, true, {}), "")
	var l: Dictionary = cr.open(100000, 0.06, 1)
	l = Credit.after(l, false)
	assert_eq(int(l["left"]), 52, "una rata saltata resta da pagare")
	assert_eq(int(l["missed"]), 1)
	for i in 52:
		l = Credit.after(l, true)
	assert_eq(l, {}, "finito")


func test_npc_borrow_by_need_and_wages() -> void:
	assert_true(cr.npc_needs(10000, 18000), "pochi soldi: chiede un prestito")
	assert_false(cr.npc_needs(100000, 18000))
	assert_eq(cr.npc_amount(0, 0.06), 0, "senza stipendi niente prestito")
	var small: int = cr.npc_amount(6000, 0.06)
	var big: int = cr.npc_amount(60000, 0.06)
	assert_eq(small, 100000)
	assert_eq(big, 800000)


func test_eviction_goes_to_relatives() -> void:
	assert_false(ho.evicts(3))
	assert_true(ho.evicts(4))
	var by_id := {"a": {"id": "a", "household": "h1", "parents": ["m"]}, "m": {"id": "m", "household": "h2", "parents": []},
		"x": {"id": "x", "household": "h3", "parents": []}}
	var hs := [{"id": "h1", "members": ["a"]}, {"id": "h2", "members": ["m"]}, {"id": "h3", "members": ["x"]}]
	assert_eq(Housing.shelter(hs[0], hs, by_id, Lifecycle.close_family), "h2", "va dalla madre")
	assert_eq(Housing.shelter(hs[2], hs, by_id, Lifecycle.close_family), "", "nessun parente: parrocchia")
	hs[1]["guest_of"] = "h9"
	assert_eq(Housing.shelter(hs[0], hs, by_id, Lifecycle.close_family), "", "la madre è ospite a sua volta")


func test_house_price_and_return() -> void:
	var cheap: int = ho.price(10000.0, 0.15)
	var dear: int = ho.price(10000.0, 0.02)
	assert_true(dear > cheap, "tassi bassi, case care")
	assert_eq(ho.price(10000.0, 0.0), 17333333, "1 / 3% = 33,3 anni di affitto")
	assert_true(ho.can_return(30000, 40000, 10000.0))
	assert_false(ho.can_return(20000, 40000, 10000.0), "stipendio troppo basso")
	assert_false(ho.can_return(30000, 30000, 10000.0), "manca la caparra")
	var homes := [{"id": "a", "units": 2}, {"id": "b", "units": 1}]
	assert_eq(Housing.free_units(homes, [{"home": "a", "unit": 1}]), ["a#0", "b#0"])
	assert_true(cr.bank_can(5000000, 4000000))
	assert_false(cr.bank_can(1500000, 800000), "riserva della banca")
