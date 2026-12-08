extends RefCounted
## The player's music and painting in the world (D-175): menus, audience,
## money, walls. The rules are in social/art.gd; `w` is the world.

const Art := preload("res://scripts/social/art.gd")
const Picture := preload("res://scripts/social/art_picture.gd")
const Purse := preload("res://scripts/economy/purse.gd")
const Shop := preload("res://scripts/economy/shop.gd")
const Calendar := preload("res://scripts/simulation/calendar.gd")
const Lifecycle := preload("res://scripts/simulation/lifecycle.gd")
const Weather := preload("res://scripts/simulation/weather.gd")
const NpcCard := preload("res://scripts/ui/npc_card.gd")
const BuildingRegistry := preload("res://scripts/world/building_registry.gd")
const BAR := "bld_bar_campanile"
const FELT := {"love": "entusiasti", "like": "contenti", "bear": "indifferenti", "hate": "infastiditi"}

var w: Node
var art := Art.new()
var _tool := ""       # the instrument in the player's hands
var _draft := {}      # subject and style being chosen
var _offers: Array = []  # [painting id, buyer, cents, minutes when made]


func _init(world: Node) -> void:
	w = world
	art.load_default()


func works() -> Array:
	var e: Dictionary = w._estate()
	if not e.has("paintings"):
		e["paintings"] = []
	return e["paintings"]


func loaded() -> void:
	if w.estate.has("paintings"):
		w.estate["paintings"] = art.from_saved(w.estate["paintings"])
	_offers = []


func work(id: String) -> Dictionary:
	for a: Dictionary in works():
		if a["id"] == id:
			return a
	return {}


func mine() -> Array:
	return works().filter(func(a: Dictionary) -> bool: return a["owner"] == w.PLAYER_ID)


func _seed() -> int:
	return int(w.population.get("seed", 0))


func _say(title: String, text: String) -> void:
	w._message_cell = w.player_cell()
	w._hud.show_message(title, text)


## One sitting: [hours it stands for, focus]. Like every other way of
## learning, the second of the day is worth half.
func _sitting(hours: float) -> Array:
	var me: Dictionary = w._me()
	if int(me.get("day", -1)) != w.clock.day():
		me["day"] = w.clock.day()
		me["sessions"] = 0
	var f := pow(float(w._skills.data["player"]["tired"]), int(me["sessions"]))
	me["sessions"] = int(me["sessions"]) + 1
	return [hours * 7.0 * Calendar.weeks(), f]


func _done(hours: float) -> void:
	w._skills.sync(w._me())
	w.fast_forward(w.clock.total_minutes + hours * 60.0)
	w.save_world()


## Every week: fame fades, the town gets hungry for music and pictures again.
func week(weeks: float) -> void:
	var me: Dictionary = w._me()
	for p: Dictionary in w.living() + [me]:
		if p.has("art_fame"):
			art.fade(p, weeks)
	me["sold_art"] = float(me.get("sold_art", 0.0)) * pow(0.85, weeks)
	for id: String in (me.get("heard", {}) as Dictionary).keys():
		me["heard"][id] = float(me["heard"][id]) * pow(0.7, weeks)
		if float(me["heard"][id]) < 0.1:
			me["heard"].erase(id)


# --- music ---------------------------------------------------------------------------

func use(item: String, skill: String) -> void:
	if not art.data["instruments"].has(skill):
		easel()
		return
	_tool = skill
	var me: Dictionary = w._me()
	var options: Array = [{"id": "practise", "label": "Esercitati (%d ore)" % int(w._skills.data["player"]["hours"]), "icon": item.trim_prefix("obj_")}]
	var why := _no_stage()
	if why == "":
		for g: String in art.data["instruments"][skill]:
			options.append({"id": "play:" + g, "label": "Suona per chi c'è: %s\n1 ora" % str(art.data["genres"][g]["label"]).to_lower()})
	w._ask("music", w._skills.def(skill)["name"], "%s %d, musica %d. Talento %d.%s" % [w._skills.def(skill)["name"], roundi(w._skills.level(me, skill)),
		roundi(w._skills.level(me, "music")), roundi(w._skills.predisposition(me, skill)), " " + why if why != "" else ""], options)


func _here() -> String:
	if not w.visit.is_empty() or w.current_zone.id == "int_casa_giocatore":
		return "home"
	if w.current_zone.kind == "exterior":
		return "street"
	return "bar" if w.current_zone.building_id == BAR else ""


## Why the player cannot play for others here, "" if they can.
func _no_stage() -> String:
	var me: Dictionary = w._me()
	if w.jail_until > 0 or _here() == "":
		return "Per farti ascoltare vai in piazza, al bar o in una casa."
	if int(me.get("played_day", -1)) == w.clock.day() and int(me.get("played", 0)) >= int(art.data["per_day"]):
		return "Per oggi hai suonato abbastanza in pubblico."
	if _here() == "bar" and (not w._someone_here("barista") or not BuildingRegistry.is_open(w.data.buildings.get_building(BAR), w.clock.minute_of_day(), w.holiday())):
		return "Al bar non c'è nessuno che ti dia il permesso."
	if _here() == "bar" and art.playing(w._skills, me, _tool) < float(art.data["bar_min"]):
		return "Al bar ti dicono: torna quando suoni meglio."
	return ""


## Who can hear the player from here.
func _audience() -> Array:
	var out: Array = []
	for id: String in w._views:
		if is_instance_valid(w._views[id]) and w._views[id].visible and w.people_by_id.has(id) and (w.current_zone.kind == "interior" or (w._cell_of(w._views[id]) - w.player_cell()).length() <= float(w._rep.data["sight_cells"])):
			out.append(w.people_by_id[id])
	out.append_array(_drop_in(out))
	return out


## In an hour of music at the bar or near the fountain someone who is at home
## comes by: more for a known musician, a friend, in good weather.
func _drop_in(there: Array) -> Array:
	var me: Dictionary = w._me()
	var m: int = w.clock.minute_of_day()
	var c: Dictionary = art.data["drop_in"]
	if m >= int(art.data["late_from"]) or m < int(art.data["early_to"]) or _here() == "home":
		return []
	if _here() == "street" and (w.sky(m) != Weather.CLEAR or not w.current_zone.interactables.any(func(i: Dictionary) -> bool:
			return i["id"] == w._town.data["anchor"] and (i["cell"] - w.player_cell()).length() <= float(c["cells"]))):
		return []
	return w.living().filter(func(p: Dictionary) -> bool:
		var pull := float(c["base"]) + Art.fame(me, "music") / float(c["fame"]) + maxi(0, int(w.relations.get(p["id"], {}).get("warmth", 0))) / float(c["warmth"])
		return int(p["age"]) >= 18 and not p.get("tourist", false) and not p.has("mourning_until") and not p in there and absi(hash([_seed(), w.clock.day(), m / 60, p["id"], "ascolta"])) % 1000 < pull * 10.0 			and w.quirk_today(p) != "sick" and w.routine_where(p, m, w.clock.day()) == p["home"])


func music(id: String) -> void:
	if _tool == "" or int(w.goods.get("obj_" + _tool, 0)) <= 0:
		return
	var me: Dictionary = w._me()
	var name: String = w._skills.def(_tool)["name"]
	if id == "practise":
		var hours := float(w._skills.data["player"]["hours"])
		var before: float = w._skills.level(me, _tool)
		var s := _sitting(hours)
		art.practise(w._skills, me, _tool, s[0], s[1])
		_done(hours)
		_say(name, "%s: da %.1f a %.1f." % [name, before, w._skills.level(me, _tool)])
		return
	var genre := id.trim_prefix("play:")
	if not genre in art.data["instruments"][_tool] or _no_stage() != "":
		return
	if int(me.get("played_day", -1)) != w.clock.day():
		me["played_day"] = w.clock.day()
		me["played"] = 0
	me["played"] = int(me["played"]) + 1
	var seed := _seed()
	var at := int(w.clock.total_minutes)
	var place := _here()
	var crowd := _audience()
	var quality := clampf(art.playing(w._skills, me, _tool) + art.luck(hash([seed, at, "serata"])), 0.0, 100.0)
	var felt: Array = []
	var count := {"love": 0, "like": 0, "bear": 0, "hate": 0}
	var tips := 0
	var spent := 0
	var heard: Dictionary = me.get_or_add("heard", {})
	for p: Dictionary in crowd:
		var f := art.reaction(p, quality, genre, w.clock.minute_of_day(), seed)
		felt.append(f)
		count[f] += 1
		var again := float(heard.get(p["id"], 0.0))
		# A nice moment together, not a prize for being good: once in a while.
		if again < 1.0 and f != "bear" and not p.get("tourist", false):
			var rel: Dictionary = w.relations.get(p["id"], w.PlayerRelations.empty())
			rel["warmth"] = clampi(int(rel["warmth"]) + {"love": 2, "like": 1, "hate": -1}[f], -100, 100)
			w.relations[p["id"]] = rel
		heard[p["id"]] = again + 1.0
		if w.economy.is_empty():
			continue
		var from: String = w.Business.OUTSIDE if p.get("tourist", false) else str(p["household"])
		var h := hash([seed, at, p["id"], "mancia"])
		if place != "home":
			tips += _pay(from, Purse.PLAYER, art.tip(p, f, again, w._cpi(), h), "mancia")
		if place == "bar" and f in ["love", "like"] and int(p["age"]) >= 18 and str(p.get("job", "")) != "barista":
			spent += _pay(from, BAR, int(float(art.data["round"][0]) * w._cpi() / (1.0 + again)), "un giro al bar")
	var fee := _pay(BAR, Purse.PLAYER, int(spent * float(art.data["round"][1]) / 10.0) * 10, "serata di musica") if spent > 0 else 0
	if place != "home":
		Art.add_fame(me, "music", art.fame_from(felt))
	var s := _sitting(1.0)
	art.practise(w._skills, me, _tool, s[0], s[1])
	var told := PackedStringArray()
	for f: String in count:
		if count[f] > 0:
			told.append("%s %d" % [FELT[f], count[f]])
	var text := "Non c'era nessuno ad ascoltare." if crowd.is_empty() else "Ti ascoltano in %d: %s." % [crowd.size(), ", ".join(told)]
	if tips > 0:
		text += " Mance: %s." % Purse.money(tips)
	if fee > 0:
		text += " Il bar ha venduto di più e ti dà %s." % Purse.money(fee)
	Log.info("World", "musica: %s %s a %s, qualità %d, %s, mance %d, bar %d" % [_tool, genre, place, int(quality), count, tips, fee])
	_done(1.0)
	_say(art.data["genres"][genre]["label"], text)


func _pay(from: String, to: String, cents: int, why: String) -> int:
	if cents <= 0 or w.economy.is_empty() or (from != w.Business.OUTSIDE and Purse.balance(w.economy, from) < cents):
		return 0
	var r: Dictionary = w._purse.pay(w.economy, from, to, cents, why, w.clock.day(), w.clock.minute_of_day())
	if not r["ok"]:
		return 0
	w.economy = r["state"]
	return cents


# --- painting ------------------------------------------------------------------------

func _row(a: Dictionary, label: String = "") -> Dictionary:
	return {"id": "see:" + a["id"], "label": art.describe(a) if label == "" else label, "texture": Picture.texture(a, art.data["lights"])}


## Pocket entry: paintings the player owns.
func pocket() -> Array:
	return [] if mine().is_empty() else [{"id": "art", "label": "I tuoi quadri (%d)" % mine().size(), "icon": "painting"}]


func easel() -> void:
	var me: Dictionary = w._me()
	var e: Dictionary = me.get("easel", {})
	var hours := int(w._skills.data["player"]["hours"])
	var options: Array = []
	var text := "Pittura %d. Talento %d. " % [roundi(w._skills.level(me, "painting")), roundi(w._skills.predisposition(me, "painting"))]
	if not e.is_empty():
		var n := int(e["sessions"])
		var full: int = (art.data["time"] as Array).size()
		text += "Sul cavalletto: %s, %s. Sedute fatte: %d%s." % [str(art.data["subjects"][e["subject"]]["label"]).to_lower() if e["subject"] != "portrait" else "ritratto di " + str(e["of_name"]),
			str(art.data["styles"][e["style"]]).to_lower(), n, ", è al meglio che puoi" if n >= full else " su %d" % full]
		options.append({"id": "finish", "label": "Finisci e firma"})
		if n < full:
			options.push_front({"id": "work", "label": "Lavora al quadro (%d ore)" % hours, "icon": "paintbrush"})
	else:
		var miss := _missing()
		text += "Ti serve: %s. Si ordina dal telefono." % ", ".join(miss) if not miss.is_empty() else "Scegli cosa dipingere."
		if miss.is_empty():
			for s: String in art.data["subjects"]:
				options.append({"id": "subject:" + s, "label": art.data["subjects"][s]["label"]})
	if int(w.goods.get("obj_paintbrush", 0)) > 0:
		options.append({"id": "sketch", "label": "Fai solo studi (%d ore)" % hours})
	if not mine().is_empty():
		options.append({"id": "list", "label": "I tuoi quadri"})
	w._ask("art", "Pittura", text, options)


func _missing() -> PackedStringArray:
	var out := PackedStringArray()
	if int(w.goods.get("obj_paintbrush", 0)) <= 0:
		out.append("un pennello")
	if int(w.goods.get("obj_canvas", 0)) <= 0:
		out.append("una tela")
	if _paints().is_empty():
		out.append("i colori")
	return out


func _paints() -> Array:
	return (art.data["paints"] as Dictionary).keys().filter(func(i: String) -> bool: return int(w.goods.get(i, 0)) > 0)


func choice(id: String) -> void:
	var what := id.get_slice(":", 0)
	var arg := id.substr(what.length() + 1)
	match what:
		"art", "list":
			_list()
		"easel":
			easel()
		"subject":
			_draft = {"subject": arg}
			if arg == "portrait":
				_sitters()
			else:
				_styles()
		"of":
			var p: Dictionary = w.people_by_id.get(arg, {})
			if not p.is_empty() and not _draft.is_empty():
				_draft["of"] = arg
				_draft["of_name"] = "%s %s" % [p["first_name"], p["surname"]]
				_styles()
		"style":
			_draft["style"] = arg
			if _paints().size() > 1:
				w._ask("art", "Colori", "", _paints().map(func(i: String) -> Dictionary: return {"id": "paint:" + i, "label": w._shop.item(i)["label"], "icon": i.trim_prefix("obj_")}))
			elif not _paints().is_empty():
				_begin(_paints()[0])
		"paint":
			_begin(arg)
		"work":
			_work()
		"sketch":
			var hours := float(w._skills.data["player"]["hours"])
			var before: float = w._skills.level(w._me(), "painting")
			var s := _sitting(hours)
			art.work_on(w._skills, w._me(), s[0], s[1])
			_done(hours)
			_say("Studi", "Pittura: da %.1f a %.1f." % [before, w._skills.level(w._me(), "painting")])
		"finish":
			_finish()
		"see":
			_see(work(arg))
		"hang":
			_hang(work(arg))
		"sell":
			_seek(work(arg))
		"take":
			_accept(arg)
		"show":
			_show()


func _sitters() -> void:
	var known: Array = w.living().filter(func(p: Dictionary) -> bool: return int(p["age"]) >= Art.MIN_AGE and not p.get("tourist", false) and w.knows(p["id"], "name"))
	known.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(w.relations.get(a["id"], {}).get("familiarity", 0)) > int(w.relations.get(b["id"], {}).get("familiarity", 0)))
	if known.is_empty():
		_say("Ritratto", "Non conosci ancora nessuno per nome.")
		return
	w._ask("art", "Ritratto", "Chi vuoi dipingere?", known.slice(0, 20).map(func(p: Dictionary) -> Dictionary: return {"id": "of:" + p["id"], "label": "%s %s" % [p["first_name"], p["surname"]]}))


func _styles() -> void:
	w._ask("art", "Stile", "", (art.data["styles"] as Dictionary).keys().map(func(s: String) -> Dictionary: return {"id": "style:" + s, "label": art.data["styles"][s]}))


func _begin(paint: String) -> void:
	if not _draft.has("style") or not _draft.has("subject") or not _missing().is_empty() or not paint in _paints():
		return
	w.goods = Shop.take(Shop.take(w.goods, "obj_canvas"), paint)
	_draft["paint"] = paint
	_draft["sessions"] = 0
	w._me()["easel"] = _draft
	_draft = {}
	_work()


func _work() -> void:
	var e: Dictionary = w._me().get("easel", {})
	if e.is_empty():
		return
	var hours := float(w._skills.data["player"]["hours"])
	var s := _sitting(hours)
	art.work_on(w._skills, w._me(), s[0], s[1])
	e["sessions"] = int(e["sessions"]) + 1
	var day: int = w.clock.day()
	_done(hours)
	if w.clock.day() == day:  # not over the news of a new morning
		easel()


func _finish() -> void:
	var me: Dictionary = w._me()
	var e: Dictionary = me.get("easel", {})
	if e.is_empty() or int(e["sessions"]) < 1:
		return
	me["painted"] = int(me.get("painted", 0)) + 1
	var a := art.finish(w._skills, me, str(w.player.get("name", "")) if str(w.player.get("name", "")) != "" else "Tu", e, "%s_%d" % [w.PLAYER_ID, int(me["painted"])], Calendar.date_of(w.clock.day()), _seed())
	me.erase("easel")
	works().append(a)
	Log.info("World", "quadro: %s, qualità %d" % [a["title"], int(a["quality"])])
	w.save_world()
	_see(a, "Finito. ")


func _list() -> void:
	var options: Array = mine().map(func(a: Dictionary) -> Dictionary: return _row(a, art.describe(a) + ("\nAppeso in casa" if a["hung"] else "")))
	if _to_show().size() >= int(art.data["show"]["works"]):
		options.push_front({"id": "show", "label": "Organizza una mostra in Municipio (%d ore)\nSala: %s" % [int(art.data["show"]["hours"]), Purse.money(_rent())]})
	options.append({"id": "easel", "label": "Cavalletto"})
	w._ask("art", "I tuoi quadri", "Notorietà come artista: %d su 100. Per una mostra servono %d quadri tuoi non appesi." % [roundi(Art.fame(w._me(), "painting")), int(art.data["show"]["works"])], options)


func _see(a: Dictionary, before: String = "") -> void:
	if a.is_empty() or a["owner"] != w.PLAYER_ID:
		return
	w._ask("art", a["title"], "%s%s. %s, %s. Tono %s, %s." % [before, "Opera tua" if a["author"] == w.PLAYER_ID else "Di " + str(a["name"]), art.data["styles"].get(a["style"], ""), str(art.data["paints"].get(a["paint"], {}).get("label", "")).to_lower(), a.get("mood", ""), Art.judged(float(a["quality"]))], [
		{"id": "hang:" + a["id"], "label": "Stacca dal muro" if a["hung"] else "Appendi in casa", "texture": Picture.texture(a, art.data["lights"])},
		{"id": "sell:" + a["id"], "label": "Cerca un compratore"},
		{"id": "list", "label": "I tuoi quadri"}])


func _hang(a: Dictionary) -> void:
	if a.is_empty() or a["owner"] != w.PLAYER_ID:
		return
	var room: int = (art.data["walls"]["int_casa_giocatore"] as Array).size()
	if not a["hung"] and mine().filter(func(x: Dictionary) -> bool: return x["hung"]).size() >= room:
		_say(a["title"], "In casa c'è posto per %d quadri: staccane uno." % room)
		return
	a["hung"] = not a["hung"]
	walls()
	w.save_world()
	_say(a["title"], "È appeso a casa tua." if a["hung"] else "L'hai staccato.")


## Paintings on the walls of the house the player is in.
func walls() -> void:
	var zone: String = w.current_zone.id
	var shown: Array = []
	if zone == "int_casa_giocatore":
		shown = mine().filter(func(a: Dictionary) -> bool: return a["hung"])
	elif not w.visit.is_empty():
		shown = works().filter(func(a: Dictionary) -> bool: return str(w.people_by_id.get(a["owner"], {}).get("household", "-")) == str(w.visit.get("household", "")))
	w._zone_view.set_paintings(shown.map(func(a: Dictionary) -> Texture2D: return Picture.texture(a, art.data["lights"])), art.data["walls"].get(zone, []), w._tile_size)


func _owned(household: String) -> int:
	return works().filter(func(a: Dictionary) -> bool: return str(w.people_by_id.get(a["owner"], {}).get("household", "-")) == household).size()


func _bid(p: Dictionary, a: Dictionary) -> Array:
	var me: Dictionary = w._me()
	var author: Dictionary = me if a["author"] == w.PLAYER_ID else w.people_by_id.get(a["author"], {})
	return [p["id"], art.would_pay(p, a, Art.fame(author, "painting"), _owned(str(p["household"])), Purse.balance(w.economy, str(p["household"])), float(me.get("sold_art", 0.0)), w._cpi(), _seed())]


func _adults() -> Array:
	return w.living().filter(func(p: Dictionary) -> bool: return int(p["age"]) >= 18 and not p.get("tourist", false) and not p.has("mourning_until"))


## A few people of the town have a look today.
func _seek(a: Dictionary) -> void:
	if a.is_empty() or a["owner"] != w.PLAYER_ID or w.economy.is_empty():
		return
	var pool := _adults()
	var key := func(p: Dictionary) -> int: return absi(hash([_seed(), w.clock.day(), a["id"], p["id"], "compratore"]))
	pool.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return key.call(x) < key.call(y))
	var s := Art.sale(pool.slice(0, int(art.data["buyers"])).map(func(p: Dictionary) -> Array: return _bid(p, a)))
	if s.is_empty() or int(s["cents"]) <= 0:
		_say(a["title"], "Oggi nessuno lo vuole. Riprova un altro giorno, oppure fai una mostra.")
		return
	_offers = [[a["id"], s["id"], s["cents"], int(w.clock.total_minutes)]]
	_ask_offers("Hanno guardato in %d." % int(art.data["buyers"]))


func _ask_offers(text: String) -> void:
	w._ask("art", "Offerte", text, _offers.map(func(o: Array) -> Dictionary:
		var who := "Un visitatore" if o[1] == "" else NpcCard.title_of(w.people_by_id[o[1]], w.knows(o[1], "name"))
		return {"id": "take:" + o[0], "label": "Vendi \"%s\"\n%s offre %s" % [work(o[0])["title"], who, Purse.money(o[2])], "texture": Picture.texture(work(o[0]), art.data["lights"])}), "Tieni il resto")


func _accept(id: String) -> void:
	for o: Array in _offers:
		if o[0] != id or int(w.clock.total_minutes) - int(o[3]) > 240:
			continue
		var a := work(id)
		var from: String = w.Business.OUTSIDE if o[1] == "" else str(w.people_by_id[o[1]]["household"])
		_offers.erase(o)
		if a.is_empty() or a["owner"] != w.PLAYER_ID or _pay(from, Purse.PLAYER, int(o[2]), "quadro") == 0:
			_say("Offerta", "Non se ne fa niente: i soldi non bastano più.")
			return
		a["owner"] = o[1] if o[1] != "" else w.Business.OUTSIDE
		a["hung"] = false
		a["price"] = int(o[2])
		w._me()["sold_art"] = float(w._me().get("sold_art", 0.0)) + 1.0
		walls()
		Log.info("World", "quadro venduto: %s a %s, %s" % [a["title"], a["owner"], Purse.money(int(o[2]))])
		w._diary_note("Hai venduto \"%s\" per %s." % [a["title"], Purse.money(int(o[2]))])
		w.save_world()
		if _offers.is_empty():
			_say(a["title"], "Venduto per %s." % Purse.money(int(o[2])))
		else:
			_ask_offers("Venduto per %s. Restano altre offerte." % Purse.money(int(o[2])))
		return


func _to_show() -> Array:
	return mine().filter(func(a: Dictionary) -> bool: return not a["hung"] and a["author"] == w.PLAYER_ID)


func _rent() -> int:
	return int(float(art.data["show"]["rent"]) * w._cpi() / 100.0) * 100


func _show() -> void:
	var me: Dictionary = w._me()
	var c: Dictionary = art.data["show"]
	var date := Calendar.date_of(w.clock.day())
	var m: int = w.clock.minute_of_day()
	if w.jail_until > 0 or _to_show().size() < int(c["works"]):
		return
	if date - int(me.get("shown", -1000)) < int(c["days"]):
		_say("Mostra", "Ne hai fatta una da poco: ne passano almeno %d giorni." % int(c["days"]))
		return
	if m < int(c["from"]) or m > int(c["to"]):
		_say("Mostra", "La sala si apre tra le 9 e le 17.")
		return
	if not w._charge("comune", _rent(), "sala per la mostra"):
		return
	me["shown"] = date
	var seed := _seed()
	var guests := _adults().filter(func(p: Dictionary) -> bool:
		var pull := float(c["visit"]) + Art.fame(me, "painting") / 4.0 + int(w.relations.get(p["id"], {}).get("warmth", 0)) / 4.0 + (int(p["traits"].get("curiosity", 50)) - 50) / 5.0
		return absi(hash([seed, date, p["id"], "mostra"])) % 100 < pull)
	var outside := int(Art.fame(me, "painting") / 5.0)
	var felt: Array = []
	var bids := {}
	for a: Dictionary in _to_show():
		bids[a["id"]] = []
	for p: Dictionary in guests:
		var sum := 0.0
		for a: Dictionary in _to_show():
			sum += float(a["quality"]) + float(art.data["taste"]) * 0.5 * (art.taste(p, a["subject"], seed) + art.taste(p, a["style"], seed))
			bids[a["id"]].append(_bid(p, a))
		sum /= _to_show().size()
		var f := "hate"
		for k: String in ["love", "like", "bear"]:
			if sum >= float(art.data["reactions"][k]):
				f = k
				break
		felt.append(f)
	for a: Dictionary in _to_show():
		for i in outside:  # art lovers from other towns
			var v := {"id": "", "age": 50, "household": "", "n": i}
			v["id"] = "visit_%d" % i
			bids[a["id"]].append(["", art.would_pay(v, a, Art.fame(me, "painting"), 1, 2000000, float(me.get("sold_art", 0.0)), w._cpi(), hash([seed, date]))])
	Art.add_fame(me, "painting", art.fame_from(felt) * 1.5)
	_offers = []
	var taken := {}  # one painting per household
	_done(float(c["hours"]))
	for id: String in bids:
		var s := Art.sale(bids[id].filter(func(b: Array) -> bool: return b[0] == "" or w.people_by_id.has(b[0]) and not taken.has(w.people_by_id[b[0]]["household"])))
		if not s.is_empty() and int(s["cents"]) > 0:
			_offers.append([id, s["id"], s["cents"], int(w.clock.total_minutes)])
			if s["id"] != "":
				taken[w.people_by_id[s["id"]]["household"]] = true
	var liked := felt.filter(func(f: String) -> bool: return f in ["love", "like"]).size()
	var text := "Visitatori del paese: %d, contenti %d. Da fuori: %d." % [guests.size(), liked, outside]
	w._diary_note("Hai fatto una mostra di quadri. " + text)
	Log.info("World", "mostra: %s offerte %d" % [text, _offers.size()])
	if _offers.is_empty():
		_say("Mostra", text + " Nessuna offerta.")
	else:
		_ask_offers(text)


# --- gifts ---------------------------------------------------------------------------

func gifts() -> Array:
	return mine().map(func(a: Dictionary) -> Dictionary: return {"id": "art:" + a["id"], "label": art.describe(a), "texture": Picture.texture(a, art.data["lights"])})


## The painting changes hands; returns the warmth it is worth.
func give(id: String, p: Dictionary) -> int:
	var a := work(id)
	if a.is_empty() or a["owner"] != w.PLAYER_ID:
		return 0
	a["owner"] = p["id"]
	a["hung"] = false
	return art.gift_warmth(p, a, _seed())
