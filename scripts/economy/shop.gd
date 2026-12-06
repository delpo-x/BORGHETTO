extends RefCounted
## Shops and the player's goods, v1 (D-074, Phase 4). Stock:
## {shop_id: {item: qty}}; goods: {item: qty}. Money moves only through
## Purse.pay, so a sale is all or nothing: stock, goods and money change
## together or not at all. Pure: the caller stores what the functions return.

const Purse := preload("res://scripts/economy/purse.gd")
const PATH := "res://data/definitions/economy/shop.json"
const OUTSIDE := "fuori"

var errors: PackedStringArray = PackedStringArray()
var data: Dictionary = {}


func load_default() -> bool:
	return load_text(FileAccess.get_file_as_string(PATH))


func load_text(text: String) -> bool:
	errors.clear()
	var v: Variant = JSON.parse_string(text)
	if typeof(v) != TYPE_DICTIONARY or int(v.get("schema_version", -1)) != 1:
		errors.append("negozi: JSON non valido")
		return false
	for k in ["wholesale_share", "shops", "texts"]:
		if not v.has(k):
			errors.append("negozi: manca '%s'" % k)
	if errors.is_empty():
		for s: String in v["shops"]:
			for i: String in v["shops"][s]["items"]:
				var it: Dictionary = v["shops"][s]["items"][i]
				if int(it.get("price", 0)) <= 0 or int(it.get("stock", 0)) <= 0 or str(it.get("label", "")) == "":
					errors.append("negozi: articolo %s non valido" % i)
	if errors.is_empty():
		data = v
	return errors.is_empty()


## Item definition by id, from any shop ({} if unknown).
func item(id: String) -> Dictionary:
	for s: String in data.get("shops", {}):
		if data["shops"][s]["items"].has(id):
			return data["shops"][s]["items"][id]
	return {}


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
func menu(stock: Dictionary, shop: String, adult: bool) -> Array:
	var out: Array = []
	var items: Dictionary = data["shops"][shop]["items"]
	for i: String in items:
		if items[i].get("adults_only", false) and not adult:
			continue
		var left := int(stock.get(shop, {}).get(i, 0))
		out.append({"id": i, "label": "%s — %s%s" % [items[i]["label"], Purse.money(int(items[i]["price"])), "" if left > 0 else " (finito)"]})
	return out


## The player buys one `id` at `shop`. Returns {ok, why, stock, goods, economy}:
## why is "sold_out" or "money" when refused (everything unchanged).
func buy(purse: RefCounted, stock: Dictionary, goods: Dictionary, economy: Dictionary, shop: String, id: String, day: int, minute: int) -> Dictionary:
	var res := {"ok": false, "why": "", "stock": stock, "goods": goods, "economy": economy}
	var it: Dictionary = data["shops"][shop]["items"].get(id, {})
	if it.is_empty() or int(stock.get(shop, {}).get(id, 0)) <= 0:
		res["why"] = "sold_out"
		return res
	if not economy.is_empty():
		var p: Dictionary = purse.pay(economy, Purse.PLAYER, shop, int(it["price"]), "spesa: " + id, day, minute)
		if not p["ok"]:
			res["why"] = "money"
			return res
		res["economy"] = p["state"]
	var s := stock.duplicate(true)
	s[shop][id] = int(s[shop][id]) - 1
	res["stock"] = s
	res["goods"] = add(goods, id, 1)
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


## Weekly delivery: each shop buys from `fuori` what it lacks, as far as its
## money goes. Returns {stock, economy, bought: units}.
func restock(purse: RefCounted, stock: Dictionary, economy: Dictionary, day: int) -> Dictionary:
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
				continue
			if not e.is_empty():
				# one ledger line per item: as many as the shop can pay
				var cost := maxi(1, int(round(int(items[i]["price"]) * float(data["wholesale_share"]))))
				n = mini(n, Purse.balance(e, shop) / cost)
				if n <= 0:
					continue
				e = purse.pay(e, shop, OUTSIDE, cost * n, "consegna: %d %s" % [n, i], day, 0)["state"]
			s[shop][i] = int(s[shop].get(i, 0)) + n
			units += n
	return {"stock": s, "economy": e, "bought": units}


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
