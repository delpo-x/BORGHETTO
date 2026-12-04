extends RefCounted
## Loads and cross-validates all static world data: tile catalog, buildings
## and every zone in data/zones. Invalid data is reported, never half-used.

const TileCatalog := preload("res://scripts/world/tile_catalog.gd")
const ZoneData := preload("res://scripts/world/zone_data.gd")
const BuildingRegistry := preload("res://scripts/world/building_registry.gd")

const TILES_PATH := "res://data/definitions/tiles.json"
const BUILDINGS_PATH := "res://data/definitions/buildings/buildings.json"
const ZONES_DIR := "res://data/zones"
const START_ZONE := "ext_borghetto"
const START_SPAWN := "start"

var errors: PackedStringArray = PackedStringArray()
var catalog: TileCatalog = TileCatalog.new()
var buildings: BuildingRegistry = BuildingRegistry.new()
var zones: Dictionary = {}   # id -> ZoneData


func load_all(tiles_path: String = TILES_PATH, buildings_path: String = BUILDINGS_PATH,
		zones_dir: String = ZONES_DIR) -> bool:
	if not catalog.load_text(FileAccess.get_file_as_string(tiles_path)):
		errors.append_array(catalog.errors)
		return false
	if not buildings.load_text(FileAccess.get_file_as_string(buildings_path)):
		errors.append_array(buildings.errors)
	var files := DirAccess.get_files_at(zones_dir)
	files.sort()
	for file_name in files:
		if not file_name.ends_with(".json"):
			continue
		var zone := ZoneData.new()
		if not zone.load_text(FileAccess.get_file_as_string(zones_dir.path_join(file_name)), catalog):
			errors.append_array(zone.errors)
			continue
		if file_name.get_basename() != zone.id:
			errors.append("%s: il nome del file deve essere %s.json" % [file_name, zone.id])
		if zones.has(zone.id):
			errors.append("zona duplicata '%s'" % zone.id)
			continue
		zones[zone.id] = zone
	_cross_validate()
	return errors.is_empty()


func _cross_validate() -> void:
	for zone: ZoneData in zones.values():
		for door in zone.doors:
			var target: ZoneData = zones.get(door["to_zone"])
			if target == null:
				errors.append("%s/%s: zona di destinazione '%s' inesistente" % [zone.id, door["id"], door["to_zone"]])
			elif not target.spawns.has(door["to_spawn"]):
				errors.append("%s/%s: spawn '%s' inesistente in %s" % [zone.id, door["id"], door["to_spawn"], target.id])
			var b_id: String = door["building"]
			if not b_id.is_empty():
				if not buildings.has(b_id):
					errors.append("%s/%s: edificio '%s' inesistente" % [zone.id, door["id"], b_id])
				elif buildings.get_building(b_id)["interior_zone"] != door["to_zone"]:
					errors.append("%s/%s: la porta non porta all'interno dell'edificio %s" % [zone.id, door["id"], b_id])
		if zone.kind == "interior" and not zone.building_id.is_empty() and not buildings.has(zone.building_id):
			errors.append("%s: edificio '%s' inesistente" % [zone.id, zone.building_id])
	for b_id in buildings.ids():
		if not zones.has(buildings.get_building(b_id)["interior_zone"]):
			errors.append("edificio %s: interno inesistente" % b_id)
	var start: ZoneData = zones.get(START_ZONE)
	if start == null or not start.spawns.has(START_SPAWN):
		errors.append("punto di partenza %s/%s mancante" % [START_ZONE, START_SPAWN])
