extends "res://tests/framework/test_case.gd"
## New businesses (D-078).

const Business := preload("res://scripts/economy/business.gd")
const VillagerMoney := preload("res://scripts/economy/villager_money.gd")
const Hiring := preload("res://scripts/economy/hiring.gd")

var b: RefCounted


func before_each() -> void:
	b = Business.new()
	b.load_default()


func test_data_loads() -> void:
	assert_true(b.errors.is_empty(), ", ".join(b.errors))


func test_costs_follow_the_market() -> void:
	var t: Dictionary = b.type_of("cafe")
	var none: Array = []
	var one: Array = b.open(none, "loc_portici_nord", "cafe", 1)
	assert_true(b.rent(one) > b.rent(none), "meno locali liberi, affitto più caro")
	assert_true(b.equipment(t, one, 2) > b.equipment(t, none, 2), "tante aperture, attrezzatura più cara")
	assert_eq(b.equipment(t, one, 40), b.equipment(t, none, 40), "col tempo torna normale")
	assert_eq(b.free_premises(one).size(), (b.data["premises"] as Array).size() - 1)
	assert_true(b.capital(t, 33000) >= 33000 * 2 * 4)


func test_staff_job_is_paid_by_the_business_and_hired() -> void:
	var r: Array = b.open([], "loc_via_roma_1", "agency", 3)
	var job: Dictionary = Business.job_of(r[0], b.type_of("agency"))
	var vm: RefCounted = VillagerMoney.new()
	vm.load_default()
	assert_eq(vm.payer_for(job), "loc_via_roma_1")
	assert_eq(job["workplace"], "bld_negozi_via_roma")
	var h: RefCounted = Hiring.new()
	h.load_default()
	var people := [{"id": "u", "job": "", "status": "unemployed", "age": 30}]
	var eco := {"accounts": {"loc_via_roma_1": 10000000}, "ledger": []}
	var res: Dictionary = h.week(people, {job["id"]: job}, eco, vm, 18, 1, 4)
	assert_eq(res["hired"], [["u", job["id"]]])


func test_missed_rent_closes() -> void:
	var r: Array = b.open([], "loc_portici_sud", "boutique", 1)
	var out: Dictionary = b.rent_result(r, {})
	assert_eq(out["closing"], [])
	out = b.rent_result(out["records"], {})
	assert_eq(out["closing"], ["loc_portici_sud"])
	out = b.rent_result(r, {"loc_portici_sud": true})
	assert_eq(int(out["records"][0]["missed"]), 0)
	assert_eq(Business.from_saved(JSON.parse_string(JSON.stringify(r))), r)
