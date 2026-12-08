extends RefCounted
## Paid doctors (D-155): what a patient needs and what it costs. Pure: the
## caller moves the money.

const Market := preload("res://scripts/economy/market.gd")
const PATH := "res://data/definitions/economy/care.json"

var data: Dictionary = {}


func load_default() -> bool:
	var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	data = v if typeof(v) == TYPE_DICTIONARY and int(v.get("schema_version", -1)) == 1 else {}
	return not data.is_empty()


## "operation", "specialist" or "visit", from a 0..99 roll.
func kind(roll: int, hurt: bool) -> String:
	var op := int(data["hurt_operation_pct" if hurt else "operation_pct"])
	if roll < op:
		return "operation"
	return "specialist" if roll < op + int(data["specialist_pct"]) else "visit"


## The price index after a week with `patients` (per week) and `medics`.
func index(now: float, patients: float, medics: int) -> float:
	var target := Market.equilibrium(1.0, maxf(patients, 1.0) / float(data["patients_ref"]), maxf(medics, 0.5) / float(data["medics_ref"]), float(data["ed"]), float(data["es"]))
	return clampf(lerpf(now, target, float(data["adjust"])), float(data["floor"]), float(data["ceiling"]))


func price(what: String, idx: float, cpi: float, home := false) -> int:
	return int(round((float(data["anchors"][what]) + (float(data["anchors"]["home"]) if home else 0.0)) * idx * cpi))
