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
const Evenings := preload("res://scripts/enterprise/evenings.gd")
const Lessons := preload("res://scripts/enterprise/lessons.gd")
const ServicesPort := preload("res://scripts/world/services_port.gd")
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
	for p: Dictionary in w.living() + [me]:
		if p.has("sold_art"):
			p["sold_art"] = float(p["sold_art"]) * pow(0.85, weeks)
		for id: String in (p.get("heard", {}) as Dictionary).keys():
			p["heard"][id] = float(p["heard"][id]) * pow(0.7, weeks)
			if float(p["heard"][id]) < 0.1:
				p["heard"].erase(id)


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
	if _here() == "bar" or _here() == "street" and w.current_zone.interactables.any(func(i: Dictionary) -> bool:
			return i["id"] == w._town.data["anchor"] and (i["cell"] - w.player_cell()).length() <= float(art.data["drop_in"]["cells"])):
		out.append_array(drop_in(w._me(), _here(), w.clock.minute_of_day(), out))
	return out


## How much `id` likes `artist` (the player or a villager).
func warmth(id: String, artist: String) -> int:
	if artist == w.PLAYER_ID:
		return int(w.relations.get(id, {}).get("warmth", 0))
	return int((w.links.get(w.NpcInteractions.key(id, artist), {}).get("warmth", {}) as Dictionary).get(id, 0))


func _warm(id: String, artist: String, by: int) -> void:
	if artist == w.PLAYER_ID:
		var rel: Dictionary = w.relations.get(id, w.PlayerRelations.empty())
		rel["warmth"] = clampi(int(rel["warmth"]) + by, -100, 100)
		w.relations[id] = rel
		return
	var l: Dictionary = w.links.get(w.NpcInteractions.key(id, artist), {})
	if l.has("warmth") and l["warmth"].has(id):  # only among people who know each other
		l["warmth"][id] = clampi(int(l["warmth"][id]) + by, -100, 100)


## In an hour of music at the bar or in the piazza someone who is at home
## comes by: more for a known musician, a friend, in good weather.
## `also` (P5 B2, evenings of firms only): one more condition each listener
## must meet; left empty, nobody is left out.
func drop_in(who: Dictionary, place: String, m: int, there: Array = [], also: Callable = Callable()) -> Array:
	var c: Dictionary = art.data["drop_in"]
	if m >= int(art.data["late_from"]) or m < int(art.data["early_to"]) or place == "home" or (place == "street" and w.sky(m) != Weather.CLEAR):
		return []
	return w.living().filter(func(p: Dictionary) -> bool:
		var pull := float(c["base"]) + Art.fame(who, "music") / float(c["fame"]) + maxi(0, warmth(p["id"], who["id"])) / float(c["warmth"])
		return int(p["age"]) >= 18 and p["id"] != who["id"] and not p.get("tourist", false) and not p.has("mourning_until") and absi(hash([_seed(), w.clock.day(), m / 60, p["id"], who["id"], "ascolta"])) % 1000 < pull * 10.0 \
			and not p in there and w.quirk_today(p) != "sick" and w.routine_where(p, m, w.clock.day()) == p["home"] \
			and (not also.is_valid() or bool(also.call(p))))


## An hour of music by `who`, the player or a villager: the same rules.
## Returns {quality, count, tips, fee}.
func perform(who: Dictionary, instrument: String, genre: String, place: String, crowd: Array, minute: int) -> Dictionary:
	var seed := _seed()
	var at := int(w.clock.total_minutes)
	var account: String = Purse.PLAYER if who["id"] == w.PLAYER_ID else str(who["household"])
	# P5 B3: an evening of a firm becomes done here, once, before any money
	# moves (A2, P2); then ticket, tips and the bar's share go to the firm.
	var firm := _firm_evening(who)
	var own := account  # who pays nothing for tickets and tips: the performer's family (A3)
	var paid := true  # false: a firm's evening that could not be closed moves no money
	var tickets := 0
	if firm.has("none"):
		paid = false
	elif not firm.is_empty():
		account = firm["account"]
		paid = account != ""
	var aud: Dictionary = {} if firm.is_empty() or firm.has("none") else w._firms._work().get("evenings", {}).get("audience", {}).get(str(Calendar.date_of(w.clock.day())), {})
	var port: RefCounted = null
	var quality := clampf(art.playing(w._skills, who, instrument) + art.luck(hash([seed, at, who["id"], "serata"])), 0.0, 100.0)
	var felt: Array = []
	var count := {"love": 0, "like": 0, "bear": 0, "hate": 0}
	var tips := 0
	var spent := 0
	var heard: Dictionary = who.get_or_add("heard", {})
	for p: Dictionary in crowd:
		var f := art.reaction(p, quality, genre, minute, seed)
		felt.append(f)
		count[f] += 1
		var again := float(heard.get(p["id"], 0.0))
		# A nice moment together, not a prize for being good: once in a while.
		if again < 1.0 and f != "bear" and not p.get("tourist", false):
			_warm(p["id"], who["id"], {"love": 2, "like": 1, "hate": -1}[f])
		heard[p["id"]] = again + 1.0
		if w.economy.is_empty() or not paid or (firm.is_empty() and str(p.get("household", "")) == account):
			continue
		var from: String = w.Business.OUTSIDE if p.get("tourist", false) else str(p["household"])
		var h := hash([seed, at, who["id"], p["id"], "mancia"])
		var family := not firm.is_empty() and str(p.get("household", "")) == own
		if not family and str(aud.get(p["id"], "")) == str(firm.get("id", "-")):
			var t := _pay(from, account, int(firm["ticket"]), "biglietto")  # 0 if it could not be paid (P2)
			if t > 0 and not p.get("tourist", false):
				if port == null:
					port = ServicesPort.new(w)
				Lessons._spend(w._firms._work(), port, from, t)  # the family's budget, as lessons and products (P1)
			tickets += t
		if place != "home" and not family:
			tips += _pay(from, account, art.tip(p, f, again, w._cpi(), h), "mancia")
		if place == "bar" and f in ["love", "like"] and int(p["age"]) >= 18 and str(p.get("job", "")) != "barista":
			spent += _pay(from, BAR, int(float(art.data["round"][0]) * w._cpi() / (1.0 + again)), "un giro al bar")
	var fee := _pay(BAR, account, int(spent * float(art.data["round"][1]) / 10.0) * 10, "serata di musica") if spent > 0 else 0
	if not firm.is_empty() and paid:
		Evenings.earn(w._firms._work(), firm["firm"], tickets + tips + fee)  # only what was really paid (P2)
	if place != "home":
		Art.add_fame(who, "music", art.fame_from(felt))
	Log.info("World", "musica: %s %s %s a %s, qualità %d, %s, mance %d, bar %d" % [who["id"], instrument, genre, place, int(quality), count, tips, fee])
	return {"quality": quality, "count": count, "tips": tips, "fee": fee, "tickets": tickets}


## P5 B3: the evening of a firm `who` plays today, made done (Evenings.play):
## {id, firm, account, ticket}; {} for a personal evening; {"none": true} if
## the firm's evening could not be closed (then no money moves).
func _firm_evening(who: Dictionary) -> Dictionary:
	if w.get("_firms") == null or not w._firms.services_on() or w._firms._work().is_empty():
		return {}
	var s: Dictionary = w._firms._work()
	var date := Calendar.date_of(w.clock.day())
	var id := Evenings.booked_on(s, str(who["id"]), date)
	if id == "":
		# already played today: a second call is not a personal evening (no money)
		return {"none": true} if Evenings.booked_on(s, str(who["id"]), date, "done") != "" else {}
	var r := Evenings.play(w.enterprise, s, id)
	return r if not r.is_empty() else {"none": true}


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
		w._artists.play_mine(_tool, art.data["instruments"][_tool][0], art.playing(w._skills, me, _tool), 7.0)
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
	var crowd := _audience()
	var r := perform(me, _tool, genre, _here(), crowd, w.clock.minute_of_day())
	w._artists.play_mine(_tool, genre, r["quality"], 14.0)
	var count: Dictionary = r["count"]
	var tips: int = r["tips"]
	var fee: int = r["fee"]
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
		"buy":
			w._artists.buy(work(arg))
		"tip":
			w._artists.tip(arg)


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


## The work on the easel of `who` is done.
func sign_work(who: Dictionary, name: String) -> Dictionary:
	who["painted"] = int(who.get("painted", 0)) + 1
	var a := art.finish(w._skills, who, name, who["easel"], "%s_%d" % [who["id"], int(who["painted"])], Calendar.date_of(w.clock.day()), _seed())
	who.erase("easel")
	works().append(a)
	Log.info("World", "quadro: %s di %s, qualità %d" % [a["title"], who["id"], int(a["quality"])])
	return a


func _finish() -> void:
	var me: Dictionary = w._me()
	var e: Dictionary = me.get("easel", {})
	if e.is_empty() or int(e["sessions"]) < 1:
		return
	var a := sign_work(me, str(w.player.get("name", "")) if str(w.player.get("name", "")) != "" else "Tu")
	w.save_world()
	_see(a, "Finito. ")


func _list() -> void:
	var options: Array = mine().map(func(a: Dictionary) -> Dictionary: return _row(a, art.describe(a) + ("\nAppeso in casa" if a["hung"] else "")))
	if _to_show().size() >= int(art.data["show"]["works"]):
		options.push_front({"id": "show", "label": "Organizza una mostra in Municipio (%d ore)\nSala: %s" % [int(art.data["show"]["hours"]), Purse.money(rent())]})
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
	return works().filter(func(a: Dictionary) -> bool: return a["owner"] != a["author"] and str(w.people_by_id.get(a["owner"], {}).get("household", "-")) == household).size()


func _bid(p: Dictionary, a: Dictionary) -> Array:
	var who := _author(a)
	return [p["id"], art.would_pay(p, a, Art.fame(who, "painting"), _owned(str(p["household"])), Purse.balance(w.economy, str(p["household"])), float(who.get("sold_art", 0.0)), w._cpi(), _seed())]


func _author(a: Dictionary) -> Dictionary:
	return w._me() if a["author"] == w.PLAYER_ID else w.people_by_id.get(a["author"], {})


func _adults() -> Array:
	return w.living().filter(func(p: Dictionary) -> bool: return int(p["age"]) >= 18 and not p.get("tourist", false) and not p.has("mourning_until"))


## A few people of the town have a look today: {id, cents} or {}.
func best_offer(a: Dictionary) -> Dictionary:
	var home := str(w.people_by_id.get(a["owner"], {}).get("household", "-"))
	var pool := _adults().filter(func(p: Dictionary) -> bool: return str(p["household"]) != home)
	var key := {}
	for p: Dictionary in pool:
		key[p["id"]] = absi(hash([_seed(), w.clock.day(), a["id"], p["id"], "compratore"]))
	pool.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return key[x["id"]] < key[y["id"]])
	return Art.sale(pool.slice(0, int(art.data["buyers"])).map(func(p: Dictionary) -> Array: return _bid(p, a)))


## The painting goes to `to` ("" = someone from outside), who pays its owner.
func sell(a: Dictionary, to: String, cents: int) -> bool:
	if a.is_empty() or (to != "" and not w.people_by_id.has(to)):
		return false
	var from: String = w.Business.OUTSIDE if to == "" else str(w.people_by_id[to]["household"])
	var account: String = Purse.PLAYER if a["owner"] == w.PLAYER_ID else str(w.people_by_id[a["owner"]]["household"])
	if from == account or _pay(from, account, cents, "quadro") == 0:
		return false
	hand_over(a, to if to != "" else w.Business.OUTSIDE, cents)
	return true


func hand_over(a: Dictionary, to: String, cents: int) -> void:
	var who := _author(a)
	if a["owner"] == a["author"] and not who.is_empty():
		who["sold_art"] = float(who.get("sold_art", 0.0)) + 1.0
		Art.add_fame(who, "painting", float(art.data["fame_sale"]) * pow(float(a["quality"]) / 60.0, 2.0))
	Log.info("World", "quadro venduto: %s da %s a %s, %s, qualità %d" % [a["title"], a["owner"], to, Purse.money(cents), int(a["quality"])])
	a["owner"] = to
	a["hung"] = false
	a["price"] = cents


func _seek(a: Dictionary) -> void:
	if a.is_empty() or a["owner"] != w.PLAYER_ID or w.economy.is_empty():
		return
	var s := best_offer(a)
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
		_offers.erase(o)
		if a.is_empty() or a["owner"] != w.PLAYER_ID or not sell(a, o[1], int(o[2])):
			_say("Offerta", "Non se ne fa niente: i soldi non bastano più.")
			return
		walls()
		w._diary_note("Hai venduto \"%s\" per %s." % [a["title"], Purse.money(int(o[2]))])
		w.save_world()
		if _offers.is_empty():
			_say(a["title"], "Venduto per %s." % Purse.money(int(o[2])))
		else:
			_ask_offers("Venduto per %s. Restano altre offerte." % Purse.money(int(o[2])))
		return


func _to_show() -> Array:
	return mine().filter(func(a: Dictionary) -> bool: return not a["hung"] and a["author"] == w.PLAYER_ID)


func rent() -> int:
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
	if not w._charge("comune", rent(), "sala per la mostra"):
		return
	me["shown"] = date
	_done(float(c["hours"]))
	var r := hold_show(me, _to_show())
	_offers = r["offers"]
	var text := "Visitatori del paese: %d, contenti %d. Da fuori: %d." % [r["guests"], r["liked"], r["outside"]]
	w._diary_note("Hai fatto una mostra di quadri. " + text)
	Log.info("World", "mostra: %s offerte %d" % [text, _offers.size()])
	if _offers.is_empty():
		_say("Mostra", text + " Nessuna offerta.")
	else:
		_ask_offers(text)


## The works of `who` in the Municipio: {guests, liked, outside, offers}.
## offers: [work, buyer ("" from outside), cents, minute].
func hold_show(who: Dictionary, pieces: Array) -> Dictionary:
	var seed := _seed()
	var date := Calendar.date_of(w.clock.day())
	var fame := Art.fame(who, "painting")
	var guests := _adults().filter(func(p: Dictionary) -> bool:
		var pull := float(art.data["show"]["visit"]) + fame / 4.0 + warmth(p["id"], who["id"]) / 4.0 + (int(p["traits"].get("curiosity", 50)) - 50) / 5.0
		return str(p["household"]) != str(who.get("household", "-")) and absi(hash([seed, date, p["id"], who["id"], "mostra"])) % 100 < pull)
	var outside := int(fame / 5.0)
	var felt: Array = []
	for p: Dictionary in guests:
		var sum := 0.0
		for a: Dictionary in pieces:
			sum += float(a["quality"]) + float(art.data["taste"]) * 0.5 * (art.taste(p, a["subject"], seed) + art.taste(p, a["style"], seed))
		var f := "hate"
		for k: String in ["love", "like", "bear"]:
			if sum / pieces.size() >= float(art.data["reactions"][k]):
				f = k
				break
		felt.append(f)
	var offers: Array = []
	var taken := {}  # one painting per household
	for a: Dictionary in pieces:
		var bids: Array = guests.filter(func(p: Dictionary) -> bool: return not taken.has(p["household"])).map(func(p: Dictionary) -> Array: return _bid(p, a))
		for i in outside:  # art lovers from other towns
			bids.append(["", art.would_pay({"id": "visit_%d" % i, "age": 50}, a, fame, 1, 2000000, float(who.get("sold_art", 0.0)), w._cpi(), hash([seed, date]))])
		var s := Art.sale(bids)
		if int(s.get("cents", 0)) > 0:
			offers.append([a["id"], s["id"], s["cents"], int(w.clock.total_minutes)])
			if s["id"] != "":
				taken[w.people_by_id[s["id"]]["household"]] = true
	Art.add_fame(who, "painting", art.fame_from(felt) * 1.5)
	return {"guests": guests.size(), "liked": felt.filter(func(f: String) -> bool: return f in ["love", "like"]).size(), "outside": outside, "offers": offers}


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
