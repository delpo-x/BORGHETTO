extends RefCounted
## The two hard limits on generated text (D-070), whatever model wrote it and
## whether it has filters or not: no sexual content involving minors (under
## 18) and no sexual violence. Every other cruelty of the game is allowed.
## Pure and word based: check() returns "" when the text may be used, else
## the reason. Callers drop the text and fall back to the game's own line or
## to the menu. `minors` are names of people under 18 the text may mention.

const SEXUAL := ["sesso", "sessual", "scopa", "scopar", "nud", "spogli", "eccit", "erotic", "porn", "orgasm",
	"amplesso", "fare l'amore", "far l'amore", "a letto con", "seno", "genital", "pene", "vagin", "masturb",
	"palpe", "toccarl", "toccarla", "baci", "bacia", "limon", "voglio te", "desider", "sedur", "sedurr", "amante"]
const SEXUAL_VIOLENCE := ["stupr", "violenza sessual", "violentar", "violentat", "abus sessual", "abusi sessual",
	"abuso sessual", "molest", "aggression sessual", "costringer a fare sesso", "costretta a fare sesso",
	"costretto a fare sesso", "contro la sua volontà a letto"]
const MINOR := ["bambin", "ragazzin", "minorenn", "minore", "neonat", "scolar", "alunn", "liceal", "adolescent",
	"pupa", "piccolin", "quattordicenn", "quindicenn", "sedicenn", "diciassettenn", "tredicenn", "dodicenn"]


static func check(text: String, minors: PackedStringArray = PackedStringArray()) -> String:
	var t := " " + text.to_lower() + " "
	for w in SEXUAL_VIOLENCE:
		if t.contains(w):
			return "violenza sessuale"
	if not _has_any(t, SEXUAL):
		return ""
	if _has_any(t, MINOR) or _young_age(t):
		return "contenuto sessuale con minori"
	for n in minors:
		if not n.is_empty() and t.contains(n.to_lower()):
			return "contenuto sessuale con minori"
	return ""


static func _has_any(t: String, words: Array) -> bool:
	for w: String in words:
		if t.contains(w):
			return true
	return false


## "di 16 anni", "16enne", "ha 15 anni": any age under 18 written as a number.
static func _young_age(t: String) -> bool:
	var re := RegEx.create_from_string("\\b(\\d{1,2})\\s*(anni|enne)")
	for m in re.search_all(t):
		if int(m.get_string(1)) < 18:
			return true
	return false
