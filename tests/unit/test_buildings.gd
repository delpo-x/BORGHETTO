extends "res://tests/framework/test_case.gd"
## BuildingRegistry validation and the access rule (GDD §6.3).

const BuildingRegistry := preload("res://scripts/world/building_registry.gd")


func test_public_building_open_to_anyone() -> void:
	assert_true(BuildingRegistry.can_enter({"access": "public", "owner": ""}, "player")["allowed"])
	assert_true(BuildingRegistry.can_enter({"access": "public", "owner": ""}, "npc_x")["allowed"])


func test_private_building_only_owner() -> void:
	var casa := {"access": "private", "owner": "player"}
	assert_true(BuildingRegistry.can_enter(casa, "player")["allowed"])
	var denied := BuildingRegistry.can_enter(casa, "npc_x")
	assert_false(denied["allowed"])
	assert_false(str(denied["reason"]).is_empty(), "il rifiuto spiega il motivo")


func test_private_without_owner_denies_empty_actor() -> void:
	assert_false(BuildingRegistry.can_enter({"access": "private", "owner": ""}, "")["allowed"])


func test_locked_and_unknown_denied() -> void:
	assert_false(BuildingRegistry.can_enter({"access": "locked", "owner": "player"}, "player")["allowed"])
	assert_false(BuildingRegistry.can_enter({"access": "boh"}, "player")["allowed"])
	assert_false(BuildingRegistry.can_enter({}, "player")["allowed"])


func test_registry_validation() -> void:
	var r := BuildingRegistry.new()
	r.load_text('{"schema_version":1,"buildings":[' +
		'{"id":"a","name":"A","access":"public","owner":null,"interior_zone":"za"},' +
		'{"id":"a","name":"A2","access":"public","interior_zone":"zb"},' +
		'{"id":"b","name":"B","access":"aperto","interior_zone":"zc"},' +
		'{"id":"c","name":"C","access":"private","owner":5,"interior_zone":"zd"}]}')
	assert_true(r.has("a"))
	assert_eq(r.get_building("a")["owner"], "")
	assert_contains_text(r.errors, "duplicato 'a'")
	assert_contains_text(r.errors, "accesso non valido 'aperto'")
	assert_contains_text(r.errors, "owner non valido per 'c'")


## D-047: opening hours.
func test_opening_hours() -> void:
	var shop := {"access": "public", "owner": "", "hours": [[480, 780], [960, 1170]]}
	assert_true(BuildingRegistry.can_enter(shop, "player", 9 * 60)["allowed"])
	var shut := BuildingRegistry.can_enter(shop, "player", 14 * 60)
	assert_false(shut["allowed"], "chiuso a pranzo")
	assert_eq(shut["reason"], "È chiuso. Orari: 8:00–13:00, 16:00–19:30.")
	assert_false(BuildingRegistry.can_enter(shop, "player", 1170)["allowed"], "alle 19:30 si chiude")
	assert_true(BuildingRegistry.can_enter(shop, "player")["allowed"], "senza ora vale solo l'accesso")
	assert_true(BuildingRegistry.is_open({"access": "public"}, 3 * 60), "senza orari è sempre aperto")
	var mine := {"access": "public", "owner": "player", "hours": [[480, 780]]}
	assert_true(BuildingRegistry.can_enter(mine, "player", 23 * 60)["allowed"], "il proprietario entra sempre")


func test_bad_hours_rejected() -> void:
	var r := BuildingRegistry.new()
	assert_false(r.load_text('{"schema_version":1,"buildings":[{"id":"a","name":"A","access":"public","owner":null,"interior_zone":"z","hours":[[900,600]]}]}'))


func test_town_hours_match_needs() -> void:
	# Where villagers go in their free time must be open then (D-041).
	var WorldData := load("res://scripts/world/world_data.gd")
	var world: RefCounted = WorldData.new()
	world.load_all()
	var needs: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/definitions/simulation/needs.json"))
	for a: Dictionary in needs["activities"]:
		var b: Dictionary = world.buildings.get_building(a["place"])
		if b.is_empty():
			continue
		for holiday in [false, true]:
			for span: Array in (a.get("holiday_open", a["open"]) if holiday else a["open"]):
				for m in range(int(span[0]), int(span[1]), 15):
					assert_true(BuildingRegistry.is_open(b, m, holiday), "%s aperto per '%s' alle %d (festivo: %s)" % [a["place"], a["id"], m, holiday])
