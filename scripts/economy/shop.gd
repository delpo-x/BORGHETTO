extends RefCounted
## Shops and the player's goods, v1 (D-074, Phase 4). Stock:
## {shop_id: {item: qty}}; goods: {item: qty}. Money moves only through
## Purse.pay, so a sale is all or nothing: stock, goods and money change
## together or not at all. Pure: the caller stores what the functions return.

const Purse := preload("res://scripts/economy/purse.gd")
const PATH := "res://data/definitions/economy/shop.json"
const OUTSIDE := "fuori"
const CATALOGUE := "res://data/definitions/economy/catalogue.json"
const Market := preload("res://scripts/economy/market.gd")

var errors: PackedStringArray = PackedStringArray()
var data: Dictionary = {}
var catalogue: Dictionary = {}  # objects ordered by phone (D-171)


func load_default() -> bool:
	var c: Variant = JSON.parse_string(FileAccess.get_file_as_string(CATALOGUE))
	catalogue = c if typeof(c) == TYPE_DICTIONARY else {}
	return load_text(FileAccess.get_file_as_string(PATH))


func load_text(text: String) -> bool:
	errors.clear()
	var v: Variant = JSON.parse_string(text)
	if typeof(v) != TYPE_DICTIONARY or int(v.get("schema_version", -1)) != 1:
		errors.append("negozi: JSON non valido")
		return false
	for k in ["shops", "texts"]:
		if not v.has(k):
			errors.append("negozi: manca '%s'" % k)
	if errors.is_empty():
		for s: String in v["shops"]:
			for i: String in v["shops"][s]["items"]:
				var it: Dictionary = v["shops"][s]["items"][i]
				if int(it.get("stock", 0)) <= 0 or str(it.get("label", "")) == "":
					errors.append("negozi: articolo %s non valido" % i)
	if errors.is_empty():
		data = v
	return errors.is_empty()


## Item definition by id, from any shop or homemade ({} if unknown).
func item(id: String) -> Dictionary:
	for s: String in data.get("shops", {}):
		if data["shops"][s]["items"].has(id):
			return data["shops"][s]["items"][id]
	for g: Dictionary in catalogue.get("groups", []):
		if g["items"].has(id):
			return g["items"][id]
	return data.get("homemade", {}).get(id, {})


## Price in cents of a catalogue object this week: where demand and a supply
## that shifts every week cross, 0 for anything else (D-171).
func order_price(id: String, seed: int, week: int, cpi: float) -> int:
	var it := item(id)
	if not it.has("anchor"):
		return 0
	return maxi(1, roundi(cpi * Market.equilibrium(float(it["anchor"]), 1.0, 1.0 + Market.shock(seed, id, week, float(catalogue["shock"])), float(catalogue["ed"]), float(catalogue["es"]))))


## Full stock for every shop not yet in `stock`.
func setup(stock: Dictionary) -> Dictionary:
	var out := stock.duplicate(true)
	for s: String in data["shops"]:
		if not out.has(s):
			out[s] = {}
			for i: String in data["shops"][s]["items"]:
				out[s][i] = int(data["shops"][s]["items"][i]["stock"])
	return out


## Menu of `shop`: {id, label} with price and what is left.
func menu(stock: Dictionary, shop: String, adult: bool, market: RefCounted, prices: Dictionary) -> Array:
	var out: Array = []
	var items: Dictionary = data["shops"][shop]["items"]
	for i: String in items:
		if items[i].get("adults_only", false) and not adult:
			continue
		var left := int(stock.get(shop, {}).get(i, 0))
		out.append({"id": i, "label": "%s — %s%s" % [items[i]["label"], Purse.money(market.price(prices, i, left)), "" if left > 0 else " (finito)"], "icon": i})
	return out


## The player buys one `id` at `shop` at the market price. Returns {ok, why,
## stock, goods, economy, prices, cents}: why is "sold_out" or "money" when
## refused (nothing changes but the market, which counts a sold-out attempt).
func buy(purse: RefCounted, stock: Dictionary, goods: Dictionary, economy: Dictionary, shop: String, id: String, day: int, minute: int,
		market: RefCounted, prices: Dictionary) -> Dictionary:
	var res := {"ok": false, "why": "", "stock": stock, "goods": goods, "economy": economy, "prices": prices, "cents": 0}
	var it: Dictionary = data["shops"][shop]["items"].get(id, {})
	if it.is_empty() or int(stock.get(shop, {}).get(id, 0)) <= 0:
		res["why"] = "sold_out"
		res["prices"] = market.note(prices, id, true)
		return res
	var cents: int = market.price(prices, id, int(stock[shop][id]))
	res["cents"] = cents
	if not economy.is_empty():
		var p: Dictionary = purse.pay(economy, Purse.PLAYER, shop, cents, "spesa: " + id, day, minute)
		if not p["ok"]:
			res["why"] = "money"
			return res
		res["economy"] = p["state"]
	var s := stock.duplicate(true)
	s[shop][id] = int(s[shop][id]) - 1
	res["stock"] = s
	res["goods"] = add(goods, id, 1)
	res["prices"] = market.note(prices, id)
	res["ok"] = true
	return res


static func add(goods: Dictionary, id: String, n: int) -> Dictionary:
	var out := goods.duplicate()
	out[id] = int(out.get(id, 0)) + n
	if int(out[id]) <= 0:
		out.erase(id)
	return out


## One less `id`; unchanged if the player has none.
static func take(goods: Dictionary, id: String) -> Dictionary:
	return goods if int(goods.get(id, 0)) <= 0 else add(goods, id, -1)


## Weekly delivery: each shop buys from `fuori` what it lacks at the
## market's wholesale price, as far as its money goes; the market learns how
## full each shelf is now (its supply). Returns {stock, economy, bought, prices}.
func restock(purse: RefCounted, stock: Dictionary, economy: Dictionary, day: int, market: RefCounted, prices: Dictionary) -> Dictionary:
	var pr := prices
	var s := setup(stock)
	var e := economy
	var units := 0
	for shop: String in data["shops"]:
		var items: Dictionary = data["shops"][shop]["items"]
		var ids: Array = items.keys()
		ids.sort()
		for i: String in ids:
			var n := int(items[i]["stock"]) - int(s[shop].get(i, 0))
			if n <= 0:
				pr = market.delivered(pr, i, int(s[shop].get(i, 0)))
				continue
			if not e.is_empty():
				# one ledger line per item: as many as the shop can pay
				var cost: int = market.wholesale(pr, i)
				n = mini(n, Purse.balance(e, shop) / cost)
				if n <= 0:
					pr = market.delivered(pr, i, int(s[shop].get(i, 0)))
					continue
				e = purse.pay(e, shop, OUTSIDE, cost * n, "consegna: %d %s" % [n, i], day, 0)["state"]
			s[shop][i] = int(s[shop].get(i, 0)) + n
			units += n
			pr = market.delivered(pr, i, int(s[shop][i]))
	return {"stock": s, "economy": e, "bought": units, "prices": pr}


## Warmth a gift of `id` gives `p`.
func gift_warmth(id: String, p: Dictionary) -> int:
	var it := item(id)
	var w := int(it.get("gift_warmth", 0))
	if it.has("likes") and int(p.get("traits", {}).get(it["likes"], 50)) >= int(data.get("likes_from", 101)):
		w *= 2
	return w


func text(key: String, seed: int = 0) -> String:
	var t: Variant = data["texts"][key]
	if typeof(t) == TYPE_ARRAY:
		return str(t[absi(seed) % (t as Array).size()])
	return str(t)


## A text of `shop`, its own if it has one (D-148).
func shop_text(shop: String, key: String) -> String:
	return str(data["shops"].get(shop, {}).get("texts", {}).get(key, data["texts"][key]))


## Puts on `id`, or takes it off if already worn. worn: {slot: item}.
func wear(worn: Dictionary, id: String) -> Dictionary:
	var out := worn.duplicate()
	var slot := str(item(id).get("wear", ""))
	if slot != "" and out.get(slot, "") == id:
		out.erase(slot)
	elif slot != "":
		out[slot] = id
	return out


## Only clothes the player still owns stay on.
func worn_from(v: Variant, goods: Dictionary) -> Dictionary:
	var out := {}
	if typeof(v) == TYPE_DICTIONARY:
		for slot: String in v:
			if int(goods.get(str(v[slot]), 0)) > 0 and str(item(str(v[slot])).get("wear", "")) == slot:
				out[slot] = str(v[slot])
	return out


static func from_saved(d: Variant) -> Dictionary:
	var out := {}
	if typeof(d) != TYPE_DICTIONARY:
		return out
	for k: String in d:
		if typeof(d[k]) == TYPE_DICTIONARY:
			out[k] = from_saved(d[k])
		elif typeof(d[k]) in [TYPE_INT, TYPE_FLOAT]:
			out[k] = int(d[k])
	return out


## D-085: villagers take their week's share from the shelves. alive: living
## people. Returns {stock, prices, sold, unmet}; no money moves (households
## already pay through their weekly food and shopping).
func town_buy(stock: Dictionary, alive: int, market: RefCounted, prices: Dictionary, seed: int, week: int) -> Dictionary:
	var s := setup(stock)
	var pr := prices
	var sold := 0
	var unmet := 0
	for shop: String in data["shops"]:
		var items: Dictionary = data["shops"][shop]["items"]
		for i: String in items:
			var rate := float(items[i].get("town_per_100", 0))
			if rate <= 0.0:
				continue
			var want := int(round(float(alive) * rate / 100.0 * (1.0 + market.shock(seed, "town_" + i, week, float(data.get("town_shock", 0.0))))))
			var take := mini(want, int(s[shop].get(i, 0)))
			s[shop][i] = int(s[shop].get(i, 0)) - take
			sold += take
			for n in want - take:
				pr = market.note(pr, i, true)
				unmet += 1
	return {"stock": s, "prices": pr, "sold": sold, "unmet": unmet}
