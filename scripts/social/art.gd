extends RefCounted
## Music and painting (D-175). Pure, and the same for villagers and player:
## every function takes a person dictionary (skills.gd). Fame in an art lives
## in person.art_fame = {music, painting} 0..100.
## A painting is a thing of its own, kept for good:
##   {id, title, author, name, subject, of (portrait), style, paint, light,
##   mood, seed, quality, made (town date), owner, hung}

const PATH := "res://data/definitions/social/art.json"
const MIN_AGE := 18  # only adults sit for a portrait

var data: Dictionary = {}


func load_default() -> bool:
	var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	data = v if typeof(v) == TYPE_DICTIONARY and int(v.get("schema_version", -1)) == 1 else {}
	return not data.is_empty()


static func fame(p: Dictionary, art: String) -> float:
	return float((p.get("art_fame", {}) as Dictionary).get(art, 0.0))


static func add_fame(p: Dictionary, art: String, by: float) -> void:
	p.get_or_add("art_fame", {})[art] = clampf(fame(p, art) + by, 0.0, 100.0)


func fade(p: Dictionary, weeks: float) -> void:
	for art: String in p.get("art_fame", {}):
		p["art_fame"][art] = fame(p, art) * pow(1.0 - float(data["fame_fade"]), weeks)


# --- music ---------------------------------------------------------------------------

## An hour with an instrument: the instrument most, music in general less.
func practise(sk: RefCounted, p: Dictionary, instrument: String, hours: float, focus: float = 1.0) -> void:
	# Who knows music picks up a new instrument sooner, but still has to learn it.
	sk.learn(p, instrument, "practice", hours, focus * (0.8 + 0.6 * sk.level(p, "music") / 100.0))
	sk.learn(p, "music", "practice", hours * 0.4, focus)
	sk.learn(p, "creativity", "practice", hours * 0.1, focus)
	p["idle"].get_or_add(instrument, 0.0)


func playing(sk: RefCounted, p: Dictionary, instrument: String) -> float:
	var w: Array = data["play"]
	return sk.level(p, instrument) * float(w[0]) + sk.level(p, "music") * float(w[1]) + sk.level(p, "creativity") * float(w[2])


func luck(h: int) -> float:
	var a := absi(h)
	return float(data["luck"]) * ((a % 101 + (a / 101) % 101) / 100.0 - 1.0)


## How much `p` likes something, -1..1: their own, for good. `kind` is a
## genre, a subject or a style.
func taste(p: Dictionary, kind: String, seed: int) -> float:
	var t := float(absi(hash([seed, p["id"], kind, "gusto"])) % 201 - 100)
	var old := float((data["genres"].get(kind, {}) as Dictionary).get("old", 0))
	return clampf((t + old * clampf((int(p.get("age", 40)) - 45) / 15.0, -1.0, 1.0) * 2.0) / 100.0, -1.0, 1.0)


## "love", "like", "bear" or "hate".
func reaction(p: Dictionary, quality: float, genre: String, minute: int, seed: int) -> String:
	var s := quality + float(data["taste"]) * taste(p, genre, seed)
	if p.has("mourning_until"):
		s += float(data["mourning"])
	if minute >= int(data["late_from"]) or minute < int(data["early_to"]):
		s += float(data["late"])
	for k: String in ["love", "like", "bear"]:
		if s >= float(data["reactions"][k]):
			return k
	return "hate"


## What a listener leaves, in cents. Who has already heard it often gives less.
func tip(p: Dictionary, felt: String, heard: float, cpi: float, h: int) -> int:
	if int(p.get("age", 0)) < 18 or not data["tips"].has(felt) or absi(h) % 100 >= int(p.get("traits", {}).get("generosity", 50)):
		return 0
	return int(round(float(data["tips"][felt]) * cpi * (0.5 + (absi(h) / 100 % 100) / 100.0) / (1.0 + heard) / 10.0)) * 10


## Fame after playing or showing to people who felt `felt` (a list).
func fame_from(felt: Array) -> float:
	if felt.is_empty():
		return 0.0
	var sum := 0.0
	for f: String in felt:
		sum += {"love": 1.0, "like": 0.5, "bear": 0.0, "hate": -0.5}[f]
	return float(data["fame_gain"]) * sum / felt.size() * minf(1.0, felt.size() / float(data["fame_crowd"]))


# --- painting ------------------------------------------------------------------------

func work_on(sk: RefCounted, p: Dictionary, hours: float, focus: float = 1.0) -> void:
	sk.learn(p, "painting", "practice", hours, focus)
	sk.learn(p, "creativity", "practice", hours * 0.2, focus)
	sk.learn(p, "observation", "practice", hours * 0.1, focus)
	p["idle"].get_or_add("painting", 0.0)


## The finished painting of `p` from their easel {subject, of, of_name, style,
## paint, sessions}. Two works of the same hand never come out the same.
func finish(sk: RefCounted, p: Dictionary, name: String, easel: Dictionary, id: String, date: int, seed: int) -> Dictionary:
	var h := absi(hash([seed, p["id"], id, date, "quadro"]))
	var w: Array = data["paint"]
	var time: Array = data["time"]
	var skill: float = sk.level(p, "painting") * float(w[0]) + sk.level(p, "creativity") * float(w[1]) + sk.level(p, "observation") * float(w[2])
	var titles: Array = data["subjects"][easel["subject"]]["titles"]
	var light: String = data["lights"][h % (data["lights"] as Array).size()]
	var title := str(titles[(h / 8) % titles.size()]).format({"name": easel.get("of_name", "")})
	if not easel["subject"] in ["abstract", "still_life"]:
		title += " " + light
	return {"id": id, "title": title, "author": p["id"], "name": name, "subject": easel["subject"], "of": str(easel.get("of", "")), "style": easel["style"],
		"paint": easel["paint"], "light": light, "mood": data["moods"][(h / 64) % (data["moods"] as Array).size()], "seed": h % 1000000007,
		"quality": snappedf(clampf(skill * float(time[clampi(int(easel["sessions"]), 1, time.size()) - 1]) * float(data["paints"][easel["paint"]]["factor"]) + luck(hash([h, "mano"])), 1.0, 100.0), 0.1),
		"made": date, "owner": p["id"], "hung": false}


static func judged(quality: float) -> String:
	return "straordinario" if quality >= 80.0 else "molto bello" if quality >= 62.0 else "riuscito" if quality >= 45.0 else "acerbo" if quality >= 25.0 else "goffo"


func describe(a: Dictionary) -> String:
	return "%s\n%s, %s, %s" % [a["title"], data["styles"].get(a["style"], ""), str(data["paints"].get(a["paint"], {}).get("label", "")).to_lower(), judged(float(a["quality"]))]


## The most `p` would pay: quality, the fame of the author, their own taste,
## how many paintings they have and the money at home. `recent`: works the
## author sold lately.
func would_pay(p: Dictionary, a: Dictionary, author_fame: float, owned: int, money: int, recent: float, cpi: float, seed: int) -> int:
	var like := 0.5 * (taste(p, a["subject"], seed) + taste(p, a["style"], seed))
	var want := 2.2 if a["of"] == p["id"] else 1.0
	var cents := float(data["worth"]) * cpi * pow(float(a["quality"]) / 50.0, 2.2) * (0.6 + author_fame / 60.0) * maxf(0.0, 1.0 + like) * want / (1.0 + owned) / (1.0 + 0.1 * recent)
	return maxi(0, int(minf(cents, maxf(0.0, money) * float(data["spend_max"])) / 100.0) * 100)


## One painting, several people who want it: the one who values it most has
## it, half way between their top price and the second's (half of it if alone). [[id, cents]] -> {id, cents}.
static func sale(bids: Array) -> Dictionary:
	var b := bids.filter(func(x: Array) -> bool: return int(x[1]) > 0)
	if b.is_empty():
		return {}
	b.sort_custom(func(x: Array, y: Array) -> bool: return x[1] > y[1] or (x[1] == y[1] and str(x[0]) < str(y[0])))
	return {"id": b[0][0], "cents": (int(b[0][1]) + (int(b[1][1]) if b.size() > 1 else 0)) / 200 * 100}


func gift_warmth(p: Dictionary, a: Dictionary, seed: int) -> int:
	var like := 0.5 * (taste(p, a["subject"], seed) + taste(p, a["style"], seed))
	return clampi(roundi(4.0 + float(a["quality"]) / 12.0 + 4.0 * like + (5.0 if a["of"] == p["id"] else 0.0)), 1, 18)


## Paintings read from a save.
func from_saved(v: Variant) -> Array:
	var out: Array = []
	for a: Variant in (v if typeof(v) == TYPE_ARRAY else []):
		if typeof(a) == TYPE_DICTIONARY and ["id", "title", "author", "name", "subject", "of", "style", "paint", "seed", "quality", "owner", "hung", "light", "mood"].all(func(k: String) -> bool: return a.has(k)) \
				and data["subjects"].has(a["subject"]):
			a["seed"] = int(a["seed"])
			out.append(a)
	return out
