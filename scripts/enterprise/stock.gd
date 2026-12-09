extends RefCounted
## Things, materials and tools of the service firms (FASE_2_SERVIZI.md §5).
## A household's things are wear values in the world; one becomes a single
## piece only while it is in an order or after it is thrown away. A piece:
##   {kind, owner, keeper, wear, quality, at, since}
## owner: who it belongs to (an account); keeper: who holds it (the firm
## while it is in custody); at: "client" | "firm" | "scrap". Materials and
## tools belong to a firm: stock {firm: {material: units}}, tools {firm:
## {tool: wear}}. Nothing here makes or destroys money: callers pay through
## the port. Pure, apart from the state it is given.

const VERSION := 3  # 3: the register of hours (P2 step 2), made by Hours.ensure
const KEEP_DONE := 80
const SCRAP_WEEKS := 8


static func empty() -> Dictionary:
	return {"v": VERSION, "next": 1, "pieces": {}, "stock": {}, "tools": {}, "orders": [], "done": [], "firms": {}, "moves": []}


static func _id(s: Dictionary, kind: String) -> String:
	var id := "%s_%d" % [kind, int(s["next"])]
	s["next"] = int(s["next"]) + 1
	return id


## A thing of a household becomes a piece for an order.
static func piece_of(s: Dictionary, owner: String, kind: String, wear: float, day: int) -> String:
	var id := _id(s, "pc")
	s["pieces"][id] = {"kind": kind, "owner": owner, "keeper": owner, "wear": snappedf(wear, 0.0001), "quality": 0.5, "at": "client", "since": day}
	return id


## A thing thrown away: anybody may take it for free.
static func scrap(s: Dictionary, owner: String, kind: String, wear: float, day: int) -> String:
	var id := piece_of(s, owner, kind, wear, day)
	s["pieces"][id]["at"] = "scrap"
	s["pieces"][id]["quality"] = 0.3
	return id


static func scraps(s: Dictionary, kind: String) -> Array:
	var out: Array = []
	for id: String in s["pieces"]:
		var p: Dictionary = s["pieces"][id]
		if p["at"] == "scrap" and p["kind"] == kind and not p.has("for"):
			out.append(id)
	out.sort()
	return out


## Scraps nobody took go to the dump.
static func clear_scraps(s: Dictionary, day: int) -> int:
	var gone := 0
	for id: String in s["pieces"].keys():
		var p: Dictionary = s["pieces"][id]
		if p["at"] == "scrap" and not p.has("for") and day - int(p["since"]) > SCRAP_WEEKS * 7:
			s["pieces"].erase(id)
			gone += 1
	return gone


static func units(s: Dictionary, firm: String, m: String) -> int:
	return int(s["stock"].get(firm, {}).get(m, 0))


static func add(s: Dictionary, firm: String, m: String, n: int) -> void:
	var st: Dictionary = s["stock"].get_or_add(firm, {})
	st[m] = int(st.get(m, 0)) + n
	if int(st[m]) == 0:
		st.erase(m)


## Uses up materials; false and nothing taken if there are not enough.
static func use(s: Dictionary, firm: String, need: Dictionary) -> bool:
	for m: String in need:
		if units(s, firm, m) < int(need[m]):
			return false
	for m: String in need:
		add(s, firm, m, -int(need[m]))
	return true


static func has_tool(s: Dictionary, firm: String, t: String) -> bool:
	return t == "" or s["tools"].get(firm, {}).has(t)


static func give_tool(s: Dictionary, firm: String, t: String) -> void:
	s["tools"].get_or_add(firm, {})[t] = 0.0


## A week of use; a worn-out tool is gone and must be bought again.
static func wear_tools(s: Dictionary, firm: String, used: Dictionary, rates: Dictionary) -> void:
	var mine: Dictionary = s["tools"].get(firm, {})
	for t: String in used:
		if mine.has(t):
			mine[t] = snappedf(float(mine[t]) + float(rates[t]["wear"]), 0.0001)
			if float(mine[t]) >= 1.0:
				mine.erase(t)


## Faults that must never be: negative stock, a piece without owner or with a
## keeper that is neither owner nor a firm, an order on a piece that is gone.
static func audit(s: Dictionary) -> PackedStringArray:
	var out := PackedStringArray()
	for f: String in s["stock"]:
		for m: String in s["stock"][f]:
			if int(s["stock"][f][m]) < 0:
				out.append("stock %s %s" % [f, m])
	for id: String in s["pieces"]:
		var p: Dictionary = s["pieces"][id]
		if str(p.get("owner", "")) == "" or not p["at"] in ["client", "firm", "scrap"]:
			out.append("piece " + id)
		if p["at"] == "firm" and not s["firms"].has(p["keeper"]):
			out.append("keeper " + id)
	for o: Dictionary in s["orders"]:
		if str(o["piece"]) != "" and not s["pieces"].has(o["piece"]):
			out.append("order %s without its piece" % o["id"])
	return out
