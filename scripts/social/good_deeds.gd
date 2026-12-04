extends RefCounted
## Good deeds of the player, v1 (D-060): offering a coffee at the bar and
## offering a hand. Decides whether the villager accepts; the caller pays,
## raises warmth and spreads the story (reputation.gd). Never with minors.
## The day of the last deed of each kind lives in the relation:
##   rel["treat_day"], rel["help_day"].

const PATH := "res://data/definitions/social/good_deeds.json"

var errors: PackedStringArray = PackedStringArray()
var data: Dictionary = {}


func load_default() -> bool:
	return load_text(FileAccess.get_file_as_string(PATH))


func load_text(text: String) -> bool:
	errors.clear()
	var d: Variant = JSON.parse_string(text)
	if typeof(d) != TYPE_DICTIONARY or int(d.get("schema_version", -1)) != 1:
		errors.append("buone azioni: JSON non valido o schema_version non supportata")
		return false
	for k in ["help_age", "help_doing", "refuse_below", "kinds", "texts"]:
		if not d.has(k):
			errors.append("buone azioni: manca '%s'" % k)
	if not errors.is_empty():
		return false
	data = d
	return true


## ctx: {doing, at_bar, barista, can_pay}. Returns "yes" or a reason key
## of texts: minor, again, not_bar, no_barista, no_money, not_you, no_need.
func verdict(kind: String, p: Dictionary, rel: Dictionary, day: int, ctx: Dictionary) -> String:
	if int(p.get("age", 0)) < 18:
		return "minor"
	if int(rel.get(kind + "_day", -1)) == day:
		return "again"
	if kind == "treat":
		if not ctx.get("at_bar", false):
			return "not_bar"
		if not ctx.get("barista", false):
			return "no_barista"
	if int(rel.get("warmth", 0)) < int(data["refuse_below"]):
		return "not_you"
	if kind == "help" and int(p.get("age", 0)) < int(data["help_age"]) and not (data["help_doing"] as Array).has(str(ctx.get("doing", ""))):
		return "no_need"
	if kind == "treat" and not ctx.get("can_pay", true):
		return "no_money"
	return "yes"


## The relation after an accepted deed.
func accepted(rel: Dictionary, kind: String, day: int) -> Dictionary:
	var out := rel.duplicate()
	out[kind + "_day"] = day
	out["warmth"] = clampi(int(out.get("warmth", 0)) + int(data["kinds"][kind]["warmth"]), -100, 100)
	return out


func text(key: String, tone: String) -> String:
	var t: Dictionary = data["texts"].get(key, {})
	return str(t.get(tone, t.get("plain", "")))
