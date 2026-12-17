extends RefCounted
## Who is whose parent (D-184). `parents` is blood: mother, then father.
## `recognized_by`: the mother's partner who gave a child of hers by another
## man their surname ("" = an old save cannot tell). `secret_father`: the blood
## father while nobody at home knows. The official parents decide the family:
## words, card, mourning, money, who lives with whom. Blood decides looks and,
## with the official parents, who can never be a couple.

const PLAYER_ID := "player"


## The parents the town knows of. The player's children are left as they are.
static func official_parents(p: Dictionary) -> Array:
	var blood: Array = p.get("parents", [])
	var by := str(p.get("recognized_by", ""))
	if by != "":
		return [blood[0], by]
	var secret := str(p.get("secret_father", ""))
	if secret in ["", PLAYER_ID]:
		return blood
	return blood.filter(func(x: String) -> bool: return x != secret)


## By blood or by name.
static func all_parents(p: Dictionary) -> Array:
	return (p.get("parents", []) as Array) + official_parents(p)


## The blood father who is not the official one, once he is known ("" = none).
static func natural_father(p: Dictionary) -> String:
	return str(p["parents"][1]) if str(p.get("recognized_by", "")) != "" and str(p.get("secret_father", "")) == "" else ""


## Children of old saves: who recognized them is the one man tied to the mother
## (partner, late partner, father of another child of hers) with their surname.
## None or more than one: "", which is never guessed again.
static func recall(people: Array, by_id: Dictionary) -> void:
	for p: Dictionary in people:
		if p.has("recognized_by") or str(p.get("secret_father", "")) in ["", PLAYER_ID]:
			continue
		var mother: Dictionary = by_id.get(p["parents"][0], {})
		var tied := {str(mother.get("partner", "")): true, str(mother.get("late_partner", "")): true}
		for o: Dictionary in people:
			if o["id"] != p["id"] and (o.get("parents", []) as Array).has(mother.get("id", "-")):
				for x: String in o["parents"]:
					tied[x] = true
		var found: Array = tied.keys().filter(func(x: String) -> bool:
			return by_id.has(x) and x != mother["id"] and x != p["secret_father"] and by_id[x]["surname"] == p["surname"] and int(by_id[x]["age"]) - int(p["age"]) >= 18)
		p["recognized_by"] = found[0] if found.size() == 1 else ""
