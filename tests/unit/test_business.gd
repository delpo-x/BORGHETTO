extends "res://tests/framework/test_case.gd"
## New businesses (D-078).

const Business := preload("res://scripts/economy/business.gd")
const Registry := preload("res://scripts/enterprise/registry.gd")
const VillagerMoney := preload("res://scripts/economy/villager_money.gd")
const Hiring := preload("res://scripts/economy/hiring.gd")

var b: RefCounted


func before_each() -> void:
	b = Business.new()
	b.load_default()


## Firms opened one after the other: [[place, type, day, owner]].
func firms(list: Array) -> Array:
	var st := Registry.empty()
	for x: Array in list:
		Registry.open(st, b.type_of(x[1]), x[0], "house_01" if Business.is_home(x[0]) else b.premises_of(x[0])["building"], x[3], x[2])
	return st["firms"]


func test_data_loads() -> void:
	assert_true(b.errors.is_empty(), ", ".join(b.errors))


func test_costs_follow_the_market() -> void:
	var t: Dictionary = b.type_of("cafe")
	var none: Array = []
	var one: Array = firms([["loc_portici_nord", "cafe", 1, "player"]])
	assert_true(b.rent(one) > b.rent(none), "meno locali liberi, affitto più caro")
	assert_true(b.equipment(t, one, 2) > b.equipment(t, none, 2), "tante aperture, attrezzatura più cara")
	assert_eq(b.equipment(t, one, 40), b.equipment(t, none, 40), "col tempo torna normale")
	assert_eq(b.free_premises(one).size(), (b.data["premises"] as Array).size() - 1)
	assert_true(b.capital(t, 33000) >= 33000 * 2 * 4)


func test_staff_job_is_paid_by_the_business_and_hired() -> void:
	var r: Array = firms([["loc_via_roma_1", "agency", 3, "player"]])
	var job: Dictionary = Business.job_of(r[0], {"name": "x", "class": "office"})
	var vm: RefCounted = VillagerMoney.new()
	vm.load_default()
	assert_eq(vm.payer_for(job), "ent_1")
	assert_eq(job["workplace"], "bld_negozi_via_roma")
	var h: RefCounted = Hiring.new()
	h.load_default()
	var people := [{"id": "u", "job": "", "status": "unemployed", "age": 30}]
	var eco := {"accounts": {"ent_1": 10000000}, "ledger": []}
	var res: Dictionary = h.week(people, {job["id"]: job}, eco, vm, 18, 1, 4)
	assert_eq(res["hired"], [["u", job["id"]]])


func test_founders_pick_the_least_served_type() -> void:
	var base: Dictionary = b.data["existing"]
	var first: String = b.pick_type([], base)
	var r: Array = firms([["loc_portici_nord", first, 1, "p1"], ["loc_portici_sud", first, 1, "p2"], ["loc_via_roma_1", first, 1, "p3"]])
	assert_ne(b.pick_type(r, base), first, "con tante aperture uguali si sceglie altro")
	assert_eq(r[0]["owner"], "p1")


func test_founders_need_ambition_and_savings() -> void:
	var rich := func(_p: Dictionary) -> int: return 100000000
	var poor := func(_p: Dictionary) -> int: return 1000
	var bold := {"id": "a", "age": 40, "status": "worker", "traits": {"ambition": 95, "prudence": 30}}
	var shy := {"id": "b", "age": 40, "status": "worker", "traits": {"ambition": 20, "prudence": 30}}
	var old := {"id": "c", "age": 70, "status": "retired", "traits": {"ambition": 99, "prudence": 10}}
	b.data["founders"]["town_chance"] = 100
	var picked := 0
	for day in range(1, 60):
		var f: Dictionary = b.pick_founder([bold, shy, old], rich, 500000, 1, day)
		if not f.is_empty():
			assert_eq(f["id"], "a")
			picked += 1
		assert_true(b.pick_founder([bold], poor, 500000, 1, day).is_empty(), "senza risparmi no")
	assert_true(picked > 0 and picked < 59, "non ogni settimana")
	var owned: Array = firms([["loc_portici_nord", "cafe", 1, "a"]])
	for day in range(1, 60):
		assert_true(b.pick_founder([bold], rich, 500000, 1, day, owned).is_empty(), "un'attività a testa")

func test_home_business_pays_no_rent_and_takes_no_unit() -> void:
	var t: String = b.pick_type([], {}, true)
	assert_true(b.type_of(t)["home"])
	assert_false(b.type_of(b.pick_type([])).get("home", false))
	var r: Array = firms([[Business.HOME + "a", t, 1, "a"]])
	assert_eq([Registry.building(r[0]), b.rent(r), b.free_premises(r).size()], ["house_01", b.rent([]), 4])
	assert_eq(Business.in_units(r), [])
	assert_ne(b.pick_type(r, {}, true), t)
