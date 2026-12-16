extends RefCounted
## Where villagers stand in a zone (Phase 2, first step). Pure function:
## zone + people in, {npc_id: cell} out. v1 has no routines yet, so everyone
## stands near the door of their own home. Cells are taken in breadth-first
## order from the door, skipping doors, interactables, spawns and cells
## already used, so nobody blocks an entrance or the player's start.

const ZoneData := preload("res://scripts/world/zone_data.gd")
const Routine := preload("res://scripts/npc/routine.gd")
const MAX_RADIUS := 6
const CLASSROOM := "scuola_classe_"


## Cell of the door of each place in this zone: the interactable `id` or
## `id_door` (houses, buildings with flats, closed shops), and the doors
## that lead inside a building (`bld_x` and `x`). An interactable with a
## `place` field also anchors that open-air place (the fountain anchors the
## piazza, D-042).
static func home_anchors(zone: ZoneData) -> Dictionary:
	var out: Dictionary = {}
	for d: Dictionary in zone.doors:
		var b: String = d["building"]
		if not b.is_empty():
			out[b] = d["cell"]
			out[b.trim_prefix("bld_")] = d["cell"]
	# The street in front of a building is its "_out" spawn (D-047: strolling
	# under the porticoes happens outside, not in the shops).
	for s: String in zone.spawns:
		if s.ends_with("_out"):
			out[s] = zone.spawns[s]
	for it: Dictionary in zone.interactables:
		var id: String = it["id"]
		out[id] = it["cell"]
		if id.ends_with("_door"):
			out[id.trim_suffix("_door")] = it["cell"]
		if str(it.get("place", "")) != "":
			out[it["place"]] = it["cell"]
	return out


## Workstations of a building interior (D-046): job id -> the id of the
## interactable where that worker stands (an anchor too, see above).
static func job_spots(zone: ZoneData) -> Dictionary:
	var out: Dictionary = {}
	for it: Dictionary in zone.interactables:
		for job: String in it["jobs"]:
			out[job] = it["id"]
	return out


## Inside a building, a worker at work goes to the own workstation instead
## of the building's main spot, and a pupil to the classroom of that age
## (D-162). Others are left as they are.
static func at_workstations(zone: ZoneData, people: Array, where: Dictionary) -> Dictionary:
	var spots := job_spots(zone)
	var out := where.duplicate()
	for p: Dictionary in people:
		var job := str(p.get("job", ""))
		if spots.has(job) and where.get(p["id"], "") == zone.building_id:
			out[p["id"]] = spots[job]
		elif zone.building_id == Routine.SCHOOL and job == "" and where.get(p["id"], "") == Routine.SCHOOL and Routine.grade(int(p["age"])) != "":
			out[p["id"]] = CLASSROOM + Routine.grade(int(p["age"]))
	return out


## Is `place_id` behind a door the player can knock at or open? Then the
## street does not show who is there (D-128). The cantina has no inside.
static func is_indoors(place_id: String) -> bool:
	return place_id.begins_with("house_") or place_id.begins_with("bld_")


## `where` maps npc id -> place id; missing ids stand by their home, ""
## means out of sight. Without it everyone stands by their home. Inside a
## building, who is there without a workstation takes a free seat (D-123).
## `kept` {npc id: cell}: who is already standing there and stays; `taken`:
## cells in use by somebody else, the players. Nobody new is sent to either.
static func place(zone: ZoneData, people: Array, where: Dictionary = {}, kept: Dictionary = {}, taken: Array = []) -> Dictionary:
	var anchors := home_anchors(zone)
	var blocked: Dictionary = {}
	for it: Dictionary in zone.interactables:
		blocked[it["cell"]] = true
	for d: Dictionary in zone.doors:
		blocked[d["cell"]] = true
	for s: String in zone.spawns:
		blocked[zone.spawns[s]] = true
	for c: Vector2i in taken + kept.values():
		blocked[c] = true
	var out: Dictionary = kept.duplicate()
	for p: Dictionary in people:
		if kept.has(p["id"]):
			continue
		var place_id: String = where.get(p["id"], p["home"])
		if not anchors.has(place_id):
			continue
		var cell: Variant = _free_seat(zone, anchors[place_id], blocked) if place_id == zone.building_id or (place_id.begins_with(CLASSROOM) and not str(p.get("job", "")) in job_spots(zone)) else null
		if cell == null:
			cell = _free_cell_near(zone, anchors[place_id], blocked)
		if cell == null:
			continue
		blocked[cell] = true
		out[p["id"]] = cell
	return out


## Who somebody standing at `from` (cell `here`) and looking at the cell
## `front` means to talk to: first who is in front, then who is on the same
## cell; the nearest of each. `at` is {npc id: position}, "" is nobody.
static func addressed(from: Vector2, here: Vector2i, front: Vector2i, at: Dictionary, tile: int) -> String:
	for cell: Vector2i in [front, here]:
		var best := ""
		for id: String in at:
			if Vector2i((at[id] / tile).floor()) == cell and (best == "" or from.distance_squared_to(at[id]) < from.distance_squared_to(at[best])):
				best = id
		if best != "":
			return best
	return ""


static func _free_seat(zone: ZoneData, start: Vector2i, blocked: Dictionary) -> Variant:
	var best: Variant = null
	for c: Vector2i in zone.seats:
		if not blocked.has(c) and zone.is_walkable(c + Vector2i.DOWN) and (best == null or (c - start).length_squared() < (best - start).length_squared()):
			best = c
	return best


static func _free_cell_near(zone: ZoneData, start: Vector2i, blocked: Dictionary) -> Variant:
	var seen: Dictionary = {start: true}
	var queue: Array[Vector2i] = [start]
	var head := 0
	while head < queue.size():
		var c: Vector2i = queue[head]
		head += 1
		if c != start and zone.is_walkable(c) and not blocked.has(c):
			return c
		for dir: Vector2i in [Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP]:
			var n := c + dir
			if seen.has(n) or not zone.in_bounds(n) or (n - start).length() > MAX_RADIUS:
				continue
			seen[n] = true
			# Walk through walkable ground only; the door cell itself is a wall.
			if zone.is_walkable(n) or c == start:
				queue.append(n)
	return null
