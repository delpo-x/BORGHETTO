extends RefCounted
## Fights (D-133). Pure rules: the world moves people and shows things.
##   state = {owned: [weapon ids], held: weapon id or "", hp: the player's
##   health, out: {villager id: game minute they leave the clinic}}

const PATH := "res://data/definitions/social/combat.json"

var data: Dictionary = {}


func load_default() -> bool:
	var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	data = v if typeof(v) == TYPE_DICTIONARY and int(v.get("schema_version", -1)) == 1 else {}
	return not data.is_empty()


static func empty() -> Dictionary:
	return {"owned": [], "held": "", "hp": 100, "out": {}, "ammo": 0}


func from_saved(v: Variant) -> Dictionary:
	var out := empty()
	if typeof(v) != TYPE_DICTIONARY:
		return out
	for w in v.get("owned", []):
		if data["weapons"].has(str(w)) and not str(w) in out["owned"]:
			out["owned"].append(str(w))
	if str(v.get("held", "")) in out["owned"]:
		out["held"] = str(v["held"])
	out["ammo"] = maxi(0, int(v.get("ammo", data["ammo"]["box"] if out["owned"].any(func(w: String) -> bool: return weapon(w)["gun"]) else 0)))
	out["hp"] = clampi(int(v.get("hp", 100)), 1, int(data["health"]))
	for id: String in v.get("out", {}):
		out["out"][id] = int(v["out"][id])
	return out


func weapon(id: String) -> Dictionary:
	return data["weapons"].get(id, data["weapons"]["fists"])


## Chance of a shot, in percent: X, or 1.25 X for the police.
func shot_chance(police: bool) -> float:
	return float(data["shot_pct"]) * (float(data["police_factor"]) if police else 1.0)


## `roll` in 0.0 (included) .. 100.0 (excluded). Blows in reach always land.
func hits(weapon_id: String, police: bool, roll: float) -> bool:
	return not weapon(weapon_id)["gun"] or roll < shot_chance(police)


## What a villager fights with.
func arms(p: Dictionary, seed: int) -> String:
	if p.get("job", "") == "police_officer":
		return "pistol"
	return "pistol" if int(p["age"]) >= int(data["min_age"]) and absi(hash([seed, p["id"], "arma"])) % 100 < int(data["gun_pct"]) else "fists"


## Does `p`, who feels `warmth` for the player, start a fight (D-151)?
## Once per quarter hour near them; roll in 0..99.
func starts(p: Dictionary, warmth: int, roll: int) -> bool:
	var s: Dictionary = data["starts"]
	return int(p.get("age", 0)) >= int(data["min_age"]) and p.get("job", "") != "police_officer" and not p.get("tourist", false) \
		and warmth <= int(s["warmth"]) and int(p.get("traits", {}).get("impulsiveness", 50)) >= int(s["impulsiveness"]) and roll < int(s["pct"])


func fights_back(p: Dictionary) -> bool:
	return int(p.get("traits", {}).get("impulsiveness", 50)) >= int(data["fight_back"])


## The target: with a direction pushed, the one closest to it (within 60
## degrees); else the current one while it is still there; else the nearest.
## `targets`: {id: position}.
static func pick(from: Vector2, push: Vector2, current: String, targets: Dictionary) -> String:
	var best := ""
	if push.length() > 0.2:
		var top := cos(deg_to_rad(60.0))
		for id: String in targets:
			var d := push.normalized().dot((targets[id] - from).normalized())
			if d > top:
				top = d
				best = id
	if best == "" and targets.has(current):
		return current
	if best == "":
		var near := INF
		for id: String in targets:
			if from.distance_to(targets[id]) < near:
				near = from.distance_to(targets[id])
				best = id
	return best
