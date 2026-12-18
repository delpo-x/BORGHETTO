extends "res://tests/framework/test_case.gd"
## A guest follows its host, or finds another home (guests and residence).
## "figlio" is evicted and taken in by his mother "madre"; "zio" lives alone.

const World := preload("res://scripts/world/world.gd")
const Generator := preload("res://scripts/simulation/population_generator.gd")

var w: Node


func before_each() -> void:
	if is_instance_valid(w):
		w.free()
	w = World.new()
	for part: RefCounted in [w._purse, w._credit, w._housing, w._trade, w._vmoney, w._wear]:
		part.load_default()
	w._gen = Generator.new()
	w._gen.load_default()
	w._gen.pop_cat = {"homes": [{"id": "casa", "units": 6}]}
	w.enterprise = {"firms": []}
	w.home_rent = 9000.0
	w._span_passed = 7.0
	w.economy = {"accounts": {"fuori": 100000000, "banca": 10000000, "comune": 3000000, "parrocchia": 0}, "ledger": []}
	w.population = {"seed": 1, "people": [], "households": []}
	_family("figlio", 0, ["p_madre"])
	_family("madre", 1, [])
	_family("zio", 2, [])
	_evict("figlio")


func after_each() -> void:
	if is_instance_valid(w):
		w.free()


func _family(id: String, unit: int, parents: Array) -> void:
	var who := "p_" + id
	var p := {"id": who, "first_name": who, "surname": "X", "age": 30 if parents.size() > 0 else 60, "gender": "F", "partner": "", "parents": parents, "household": id, "home": "casa", "unit": unit, "job": "", "status": "unemployed"}
	w.people_by_id[who] = p
	w.population["people"].append(p)
	w.economy["accounts"][id] = 0
	w.population["households"].append({"id": id, "kind": "single", "members": [who], "home": "casa", "unit": unit, "renter": true})


func _evict(id: String) -> void:
	w.arrears[id] = 99
	w._evict(w._household(id))


func _follow() -> void:
	w._guests_follow(w._live_households())


## Where the household and each of its people are: "host home#unit".
func _at(id: String) -> String:
	var h: Dictionary = w._household(id)
	for m: String in h["members"]:
		assert_eq("%s#%d" % [w.people_by_id[m]["home"], int(w.people_by_id[m]["unit"])], "%s#%d" % [h["home"], int(h["unit"])], "persona %s" % m)
	return "%s %s#%d" % [h.get("guest_of", ""), h["home"], int(h["unit"])]


func test_the_guest_lives_with_the_host() -> void:
	assert_eq(_at("figlio"), "madre casa#1")
	var before := var_to_str(w.population)
	_follow()
	_follow()
	assert_eq(var_to_str(w.population), before, "nessun trasloco inutile")


func test_host_evicted_the_guest_goes_to_the_parish() -> void:
	_evict("madre")
	_follow()
	assert_eq(_at("figlio"), "parrocchia bld_chiesa#-1")
	assert_eq(_at("madre"), "parrocchia bld_chiesa#-1")


func test_host_evicted_another_relative_takes_the_guest() -> void:
	_family("sorella", 3, ["p_madre"])
	_evict("madre")
	_follow()
	assert_eq(_at("figlio"), "sorella casa#3")


func test_host_leaves_town() -> void:
	w._move_away(w._household("madre"), [w.people_by_id["p_madre"]])
	_follow()
	assert_eq(_at("figlio"), "parrocchia bld_chiesa#-1")


func test_host_dies() -> void:
	w.people_by_id["p_madre"]["deceased"] = true
	_follow()
	assert_eq(_at("figlio"), "parrocchia bld_chiesa#-1")


func test_host_goes_to_live_with_someone_and_the_guest_follows_her() -> void:
	w._join_home(w.people_by_id["p_madre"], w.people_by_id["p_zio"])
	_follow()
	assert_eq(_at("figlio"), "zio casa#2")


func test_host_buys_another_home() -> void:
	w.economy["accounts"]["madre"] = 99999999
	assert_eq(w._home_buyer("casa#4", 100000), "madre")
	_follow()
	assert_eq(_at("figlio"), "madre casa#4")


## A guest never hosts: no chains, no cycles.
func test_a_guest_does_not_take_in_others() -> void:
	_family("nipote", 3, ["p_figlio"])
	_evict("nipote")
	assert_eq(_at("nipote"), "parrocchia bld_chiesa#-1")
	_evict("madre")
	_follow()
	for h: Dictionary in w.population["households"]:
		var host := str(h.get("guest_of", ""))
		if host != "" and host != "parrocchia":
			assert_eq(str(w._household(host).get("guest_of", "")), "", "%s ospite di un ospite" % h["id"])


## Until the weekly check the old home stays taken by the guest.
func test_the_old_home_is_not_given_away_before_the_guest_moves() -> void:
	w._move_away(w._household("madre"), [w.people_by_id["p_madre"]])
	assert_false("casa#1" in w._free_homes(w._live_households()))
	_follow()
	assert_true("casa#1" in w._free_homes(w._live_households()))


func test_the_weekly_housing_does_it() -> void:
	w.people_by_id["p_madre"]["deceased"] = true
	w._housing_week()
	assert_eq(_at("figlio"), "parrocchia bld_chiesa#-1")


func test_evicted_with_no_relatives_as_before() -> void:
	_evict("zio")
	assert_eq(_at("zio"), "parrocchia bld_chiesa#-1")
	assert_false(w.arrears.has("zio"))
