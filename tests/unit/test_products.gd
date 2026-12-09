extends "res://tests/framework/test_case.gd"
## Phase 2, P1: products and the wish to buy them (docs/FASE_2_P1_PRODOTTI.md).

const Caps := preload("res://scripts/enterprise/capabilities.gd")
const Products := preload("res://scripts/enterprise/products.gd")
const Stock := preload("res://scripts/enterprise/stock.gd")
const Registry := preload("res://scripts/enterprise/registry.gd")
const Manager := preload("res://scripts/enterprise/manager.gd")
const Services := preload("res://scripts/enterprise/services.gd")
const FakeTown := preload("res://tests/support/fake_town.gd")

var caps: RefCounted
var pr: RefCounted
var town: RefCounted
var reg: Dictionary
var s: Dictionary
var firm: Dictionary
const MAKER := "p_03_0"


func before_each() -> void:
	caps = Caps.new()
	caps.load_default()
	pr = Products.new()
	pr.load_default()
	pr.bind(caps)
	town = FakeTown.new()
	town.people[MAKER]["skills"]["wood"] = 70.0
	town.people[MAKER]["busy"] = 0.0
	reg = Registry.empty()
	s = Stock.empty()
	firm = Registry.open_service(reg, [{"title": "Fatti a mano", "need": "want_thing", "steps": [{"do": "make", "skill": "wood"}, {"do": "sell", "on": "piece"}]}], "", "", "", MAKER, town.day(), [{"who": MAKER, "share": 10000}])
	Manager.found(s, firm, town, {MAKER: 30.0})
	town.pay(town.person(MAKER)["account"], firm["account"], 60000, "capitale")


func line(fn: String, kind: String = "", style: String = "", size: String = "medio") -> String:
	var idea := {"fn": fn, "skill": "wood", "kind": kind, "material": "wood", "account": firm["account"], "maker": MAKER}
	if style != "":
		idea["style"] = style
	idea["size"] = size
	return pr.start_line(s, firm["id"], idea, 70.0, town)


## A household with one adult that wants `k` and loves the product's style.
func fan(pid: String, k: String) -> Array:
	var p: Dictionary = s["products"][pid]
	for hh: String in town.households():
		var who: String = town.members(hh)[0]
		if pr.taste(who, p["style"], town) > 0.3 and pr.taste(who, p["material"], town) > 0.0 and town.balance(hh) > town.reserve(hh) + 200000:
			s.get_or_add("interest", {})[who] = {k: 1.0}
			return [hh, who]
	return []


func test_same_name_different_products() -> void:
	var a := line("replace", "table", "rustico", "piccolo")
	var b := line("replace", "table", "moderno", "grande")
	var pa: Dictionary = s["products"][a]
	var pb: Dictionary = s["products"][b]
	assert_ne(pa["id"], pb["id"])
	assert_true(pb["cost"] > pa["cost"] and pb["hours"] > pa["hours"] and pb["value"] > pa["value"], str([pa, pb]))
	assert_ne(pa["name"], pb["name"])
	var who := "p_10_0"
	assert_ne(pr.taste(who, "rustico", town), pr.taste(who, "moderno", town))


func test_interested_household_can_buy() -> void:
	var pid := line("replace", "chair")
	var f := fan(pid, "replace:chair")
	assert_false(f.is_empty())
	s["products"][pid]["price"] = 100
	var before: int = town.total()
	var hh_before: int = town.balance(f[0])
	pr.produce(s, firm, caps, town, {MAKER: 30.0}, func(m: String, n: int) -> bool: return Manager.buy(s, firm, caps, town, m, n, {}))
	assert_eq(pr.pieces_of(s, pid).size(), 1)
	var got: Dictionary = pr.households_week(s, {firm["id"]: true}, town, [f[0]])
	# not known yet: discovery comes first, then the purchase
	for i in 6:
		if got.has(f[0]):
			break
		town.now += 7
		got = pr.households_week(s, {firm["id"]: true}, town, [f[0]])
	assert_true(got.has(f[0]), str(s.get("why_not")))
	assert_eq(town.balance(f[0]), hh_before - 100)
	assert_eq(town.total(), before, "money moved, not made")
	assert_eq(pr.pieces_of(s, pid).size(), 0)
	assert_eq(town.wear(f[0], "chair"), 0.0)


func test_not_interested_does_not_buy() -> void:
	var pid := line("replace", "wardrobe")
	pr.produce(s, firm, caps, town, {MAKER: 30.0}, func(m: String, n: int) -> bool: return Manager.buy(s, firm, caps, town, m, n, {}))
	for hh: String in town.households():
		for who: String in town.members(hh):
			s.get_or_add("known", {}).get_or_add(hh, {})[pid] = 1
			assert_eq(pr.worth(s, s["products"][pid], 0.7, who, hh, town), 0)
	s["products"][pid]["price"] = 1


func test_price_over_worth_no_buy() -> void:
	var pid := line("replace", "chair")
	var f := fan(pid, "replace:chair")
	pr.produce(s, firm, caps, town, {MAKER: 30.0}, func(m: String, n: int) -> bool: return Manager.buy(s, firm, caps, town, m, n, {}))
	s["known"] = {f[0]: {pid: 1}}
	s["products"][pid]["price"] = 10000000
	var got: Dictionary = pr.households_week(s, {firm["id"]: true}, town, [f[0]])
	assert_false(got.has(f[0]))
	assert_true(int(s["why_not"].get("too_dear", 0)) + int(s["why_not"].get("over_budget", 0)) > 0, str(s["why_not"]))


func test_below_reserve_no_discretionary() -> void:
	var pid := line("eat")
	var f := fan(pid, "eat")
	pr.produce(s, firm, caps, town, {MAKER: 30.0}, func(m: String, n: int) -> bool: return Manager.buy(s, firm, caps, town, m, n, {}))
	s["known"] = {f[0]: {pid: 1}}
	s["products"][pid]["price"] = 10
	town.pay(f[0], "fuori", town.balance(f[0]) - town.reserve(f[0]) + 100, "spese")
	assert_eq(pr.budget(s, f[0], town), 0)
	assert_false(pr.households_week(s, {firm["id"]: true}, town, [f[0]]).has(f[0]))
	assert_true(int(s["why_not"].get("below_reserve", 0)) > 0)


func test_budget_caps_week_and_year() -> void:
	var hh := "hh_05"
	town.money[hh] = 1500000
	var b: int = pr.budget(s, hh, town)
	assert_true(b <= int(town.free_spend(hh) * 0.3) + 1, str(b))
	s["spent"] = {hh: [[town.day(), int((1500000 - 150000) * 0.1)]]}
	assert_eq(pr.budget(s, hh, town), 0, "a year's share already spent")


func test_product_without_clients_gets_no_demand() -> void:
	var pid := line("replace", "chair", "", "medio")
	s["products"][pid]["price"] = 1000000
	var before: int = town.total()
	for i in 12:
		town.next_week()
		Services.week(reg, s, caps, town)
	assert_eq(int(s["products"][pid]["sold"]), 0)
	assert_eq(town.total(), before)
	assert_ne(s["products"][pid]["state"], "active")


func test_perishable_loss_is_booked() -> void:
	var pid := line("eat")
	for i in 4:  # one a week lately: one is made
		s["products"][pid]["history"].append([town.day(), "venduto", 500])
	pr.produce(s, firm, caps, town, {MAKER: 30.0}, func(m: String, n: int) -> bool: return Manager.buy(s, firm, caps, town, m, n, {}))
	assert_eq(pr.pieces_of(s, pid).size(), 1)
	town.now += 7
	var lost: int = pr.firm_week(s, firm["id"], town, caps, 70.0)
	assert_true(lost > 0)
	assert_eq(pr.pieces_of(s, pid).size(), 0)
	var h: Array = s["products"][pid]["history"]
	assert_eq(h[h.size() - 1][1], "scaduto")
	assert_eq(int(h[h.size() - 1][2]), lost)


func test_withdrawn_stock_goes_through_states() -> void:
	var pid := line("replace", "chair")
	pr.produce(s, firm, caps, town, {MAKER: 30.0}, func(m: String, n: int) -> bool: return Manager.buy(s, firm, caps, town, m, n, {}))
	var p: Dictionary = s["products"][pid]
	var seen := {}
	var lost := 0
	var price0 := int(p["price"])
	for w in 20:
		town.now += 7
		lost += pr.firm_week(s, firm["id"], town, caps, 70.0)
		seen[p["state"]] = true
	assert_true(seen.has("liquidating") and seen.has("withdrawn"), str(seen))
	assert_true(lost > 0, "stock thrown away has a loss line")
	assert_eq(pr.pieces_of(s, pid).size(), 0)
	var words: Array = p["history"].map(func(x: Array) -> String: return x[1])
	assert_true(words.has("in liquidazione") and words.has("smaltito") and words.has("ritirato"), str(words))
	assert_true(int(p["price"]) < price0)
	# a variant of the same idea took its place
	assert_true(pr.of_firm(s, firm["id"]).size() >= 2)


func test_price_moves_gradually() -> void:
	var pid := line("replace", "table")
	var p: Dictionary = s["products"][pid]
	pr.produce(s, firm, caps, town, {MAKER: 30.0}, func(m: String, n: int) -> bool: return Manager.buy(s, firm, caps, town, m, n, {}))
	var last := int(p["price"])
	var floor := int(float(p["cost"]) * 1.05)
	for w in 7:
		town.now += 7
		p["last_sale"] = town.day()  # keep it on sale: only the price is under test
		pr.firm_week(s, firm["id"], town, caps, 70.0)
		assert_true(absf(float(p["price"]) - last) <= last * 0.1 + 1.0, "step capped")
		assert_true(int(p["price"]) >= floor)
		last = int(p["price"])
	# selling out turns it up, with half the step
	for id: String in pr.pieces_of(s, pid):
		s["pieces"].erase(id)
	p["week_sold"] = 1
	var before := float(p["step"])
	pr.firm_week(s, firm["id"], town, caps, 70.0)
	assert_eq(float(p["step"]), before / 2.0)


func test_products_survive_save_and_load() -> void:
	var pid := line("replace", "bed", "classico")
	pr.produce(s, firm, caps, town, {MAKER: 30.0}, func(m: String, n: int) -> bool: return Manager.buy(s, firm, caps, town, m, n, {}))
	var text := JSON.stringify(s)
	var back: Dictionary = Registry.tidy(JSON.parse_string(text))
	var again: Dictionary = Registry.tidy(JSON.parse_string(JSON.stringify(back)))
	assert_eq(JSON.stringify(again), JSON.stringify(back), "nothing regenerated")
	assert_eq(back["products"][pid]["name"], s["products"][pid]["name"])
	assert_eq(int(back["products"][pid]["price"]), int(s["products"][pid]["price"]))
	assert_eq(back["pieces"].size(), s["pieces"].size())


func test_engine_names_no_products() -> void:
	var src := FileAccess.get_file_as_string("res://scripts/enterprise/products.gd").to_lower()
	for word: String in ["sedia", "tavolo", "falegname", "panettiere", "torta", "mobile"]:
		assert_false(src.contains(word), word)


func make(pid: String) -> void:
	pr.produce(s, firm, caps, town, {MAKER: 30.0}, func(m: String, n: int) -> bool: return Manager.buy(s, firm, caps, town, m, n, {}))


# --- the fix after D-181 (FASE_2_P1_ANALISI.md) ---

func test_furniture_never_sold_under_labour() -> void:
	var pid := line("replace", "wardrobe")
	var p: Dictionary = s["products"][pid]
	assert_true(int(p["labour"]) > 0)
	var floor: float = pr.unit_cost(p, town)
	assert_true(float(p["price"]) >= floor, "first price covers materials and work")
	assert_true(float(p["price"]) >= float(p["value"]) * 0.5, "starts near what buyers see in it, not at cost: %d" % p["price"])
	make(pid)
	for w in 7:  # weeks on sale, none sold: the price comes down, never under cost
		town.now += 7
		p["last_sale"] = town.day()
		pr.firm_week(s, firm["id"], town, caps, 70.0)
		assert_true(float(p["price"]) >= floor * 1.04, "%d under %d" % [p["price"], floor])


func test_liquidation_loss_is_booked() -> void:
	var pid := line("replace", "chair")
	var f := fan(pid, "replace:chair")
	make(pid)
	var p: Dictionary = s["products"][pid]
	p["state"] = "liquidating"
	p["price"] = 100  # far under cost
	s["known"] = {f[0]: {pid: 1}}
	assert_true(pr.households_week(s, {firm["id"]: true}, town, [f[0]]).has(f[0]))
	var last: Array = p["history"].filter(func(h: Array) -> bool: return h[1] == "sotto costo")
	assert_eq(last.size(), 1)
	assert_eq(int(last[0][2]), int(pr.unit_cost(p, town)) - 100)


func test_food_without_orders_makes_nothing() -> void:
	var pid := line("eat")
	var cash_before: int = town.balance(firm["account"])
	for w in 6:
		town.now += 7
		make(pid)
		pr.firm_week(s, firm["id"], town, caps, 70.0)
	assert_eq(pr.pieces_of(s, pid).size(), 0)
	assert_eq(town.balance(firm["account"]), cash_before, "no flour bought for nobody")
	# it sold one a week lately: it makes some, then nothing as sales stop
	for i in 4:
		s["products"][pid]["history"].append([town.day(), "venduto", 500])
	make(pid)
	assert_true(pr.pieces_of(s, pid).size() >= 1)
	town.now += 5 * 7
	for id: String in pr.pieces_of(s, pid):
		s["pieces"].erase(id)
	make(pid)
	assert_eq(pr.pieces_of(s, pid).size(), 0, "sales stopped, making stopped")


func test_maker_with_cash_and_stock_stays_open() -> void:
	line("replace", "table")
	var d: Dictionary = s["firms"][firm["id"]]
	for w in 12:
		town.next_week()
		var r := Manager.week(s, firm, caps, town)
		assert_false(r["close"], "week %d: %s" % [w, r["why"]])
	assert_true(int(d["idle"]) >= 8)
	assert_true(d["status"] in ["magazzino", "fermo"], str(d["status"]))


func test_maker_without_money_closes() -> void:
	var pid := line("replace", "table")
	town.pay(firm["account"], "fuori", town.balance(firm["account"]), "spese")
	for id: String in pr.pieces_of(s, pid):
		s["pieces"].erase(id)
	var r := Manager.week(s, firm, caps, town)
	assert_true(r["close"])
	assert_eq(r["why"], "no_money")


func test_maker_that_never_pays_its_materials_closes() -> void:
	line("replace", "chair")
	var d: Dictionary = s["firms"][firm["id"]]
	for w in 26:
		d["book"].append({"day": w, "sales": 0, "materials": 1000, "tools": 0})
	assert_eq(pr.closing(s, firm, town, d), "not_sustainable")
