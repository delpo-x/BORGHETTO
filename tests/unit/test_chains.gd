extends "res://tests/framework/test_case.gd"
## D-165: customers choose, trades supply each other, skill and name count.

const VillagerMoney := preload("res://scripts/economy/villager_money.gd")
const Purse := preload("res://scripts/economy/purse.gd")
var vm: RefCounted
var c: RefCounted


func before_each() -> void:
	vm = VillagerMoney.new()
	vm.load_default()
	c = vm.chains


func test_catalog() -> void:
	var jobs := {}
	for j: Dictionary in JSON.parse_string(FileAccess.get_file_as_string("res://data/definitions/procgen/jobs.json"))["jobs"]:
		jobs[j["id"]] = j
	for s: String in c.data["sellers"]:
		assert_eq(vm.payer_for(jobs[s]), c.data["sellers"][s]["at"], s)
	for b: String in c.data["buys"]:
		for s: String in c.data["buys"][b]:
			assert_true(c.data["sellers"].has(b) and c.data["sellers"].has(s), b + " " + s)
	for w: Dictionary in c.data["works"]:
		for x: Array in w["parts"]:
			assert_true(jobs.has(x[0]), str(x[0]))


func test_food_follows_taste_and_who_is_there() -> void:
	var usual: Dictionary = c.food(10000, "hh", {})
	var fine: Dictionary = c.food(10000, "hh", {"taste": {"hh": 0.6}})
	assert_true(fine["butcher"] > usual["butcher"] and fine["supermarket_manager"] < usual["supermarket_manager"])
	var alone: Dictionary = c.food(10000, "hh", {"held": {"supermarket_manager": true}})
	assert_eq(int(alone["supermarket_manager"]), 10000, "senza fornaio e macellaio si va al supermercato")
	assert_eq(int(c.food(10000, "hh", {"held": {}})[""]), 10000, "senza negozi si compra fuori")


func test_a_rival_takes_customers() -> void:
	var now: Dictionary = c.sellers({"loc_x": 3}, {"loc_x": {"type": "cafe", "job": "loc_x_staff"}})
	assert_true(float(now["barista"]["weight"]) < float(c.data["sellers"]["barista"]["weight"]))
	assert_eq(now["florist"]["weight"], c.data["sellers"]["florist"]["weight"])


func test_skill_and_name_change_the_rate() -> void:
	assert_true(c.rate(0.3, 35.0) < 0.85 and c.rate(0.9, 75.0) > 1.1)
	assert_near(c.rate(0.69, 60.0), 1.0, 0.001)
	assert_true(c.fame(60.0, 0.6, 0.5, 10.0) < 60.0, "il lavoro in ritardo rovina il nome")


func test_a_feast_can_gain_or_lose() -> void:
	var good: int = c.visitors(130, 6, false, 1.1, 1.1, 1.0, 0.5)
	var bad: int = c.visitors(130, 0, true, 0.9, 1.0, 0.2, 0.5)
	assert_true(good * 1500 > 200000 and bad * 1500 < 60000, "%d %d" % [good, bad])
	assert_true(c.visitors(130, 6, false, 1.0, 1.0, 0.15, 0.5) * 1500 < 200000, "una sagra ogni due mesi stanca")


func test_a_wedding_within_means() -> void:
	assert_eq(c.wedding_cost(200000, 1.0), 0)
	assert_eq(c.wedding_cost(500000, 1.0), 150000)
	assert_eq(c.wedding_cost(9000000, 1.0), 800000)
	for buys: Dictionary in [c.data["wedding"]["buys"], c.data["event_buys"]]:
		assert_true(buys.values().reduce(func(a: float, b: float) -> float: return a + b, 0.0) <= 1.0)


func test_money_is_not_created_and_the_best_shop_gains() -> void:
	var hh := [{"id": "hh_1", "kind": "family"}]
	var people := [{"id": "a", "age": 40, "status": "retired", "household": "hh_1", "job": ""}]
	var st: Dictionary = vm.setup({"accounts": {}, "ledger": []}, hh, {"jobs": []}, 1)
	var plain: Dictionary = vm.week(st, people, hh, {"jobs": []}, 2, 200)
	var good: Dictionary = vm.week(st, people, hh, {"jobs": []}, 2, 200, 1.0, 1.0, 1.0, 1.0, {}, {}, {"appeal": {"florist": 1.4}, "carriers": ["hh_1"], "carrier_jobs": []})
	assert_eq(Purse.total(good["state"]), Purse.total(st))
	assert_true(good["report"]["books"]["florist"][0] > plain["report"]["books"]["florist"][0])
	assert_true(int(good["report"]["freight"]["hh_1"]) > 0, "il trasporto si paga")
