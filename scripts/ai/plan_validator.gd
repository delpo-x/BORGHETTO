extends RefCounted
## Plan validation (GDD §18.3, step 3). A plan comes from an untrusted source
## (an AI model or a recipe filled by one): it is accepted only if it is
## well-formed, uses catalog operations with entities of the right kind, and
## respects the physical facts of the world (§18.6). Never partially applied.
##
## Result: {"ok": bool, "kind": "plan" | "questions" | "refusal", "errors": [...]}

const PlanCatalog := preload("res://scripts/ai/plan_catalog.gd")
const WorldSnapshot := preload("res://scripts/ai/world_snapshot.gd")

const TOP_KEYS := {
	"intent_summary": TYPE_STRING,
	"operations": TYPE_ARRAY,
	"new_entities": TYPE_ARRAY,
	"questions": TYPE_ARRAY,
	"refusal": TYPE_DICTIONARY,
}
const OP_STRING_KEYS: PackedStringArray = ["op", "target", "secondary", "place", "content"]


static func validate(plan: Variant, catalog: PlanCatalog, world: WorldSnapshot) -> Dictionary:
	var errs := PackedStringArray()
	if typeof(plan) != TYPE_DICTIONARY:
		return _result(false, "plan", ["il piano non è un oggetto JSON"])
	for key in TOP_KEYS:
		if not plan.has(key):
			errs.append("campo mancante: %s" % key)
		elif typeof(plan[key]) != TOP_KEYS[key]:
			errs.append("tipo errato per %s" % key)
	if not errs.is_empty():
		return _result(false, "plan", errs)

	var ops: Array = plan["operations"]
	var refusal: Dictionary = plan["refusal"]
	var reason := str(refusal.get("reason", ""))
	if not reason in PlanCatalog.REFUSAL_REASONS:
		errs.append("motivo di rifiuto sconosciuto: %s" % reason)
		return _result(false, "plan", errs)
	for q in plan["questions"]:
		if typeof(q) != TYPE_STRING or str(q).strip_edges().is_empty():
			errs.append("domanda non valida")
	if reason != "none":
		if not ops.is_empty():
			errs.append("un rifiuto non può contenere operazioni")
		if str(refusal.get("explanation", "")).strip_edges().is_empty():
			errs.append("rifiuto senza spiegazione")
		return _result(errs.is_empty(), "refusal", errs)
	if ops.is_empty():
		if plan["questions"].is_empty():
			errs.append("piano vuoto: nessuna operazione e nessuna domanda")
		return _result(errs.is_empty(), "questions", errs)
	if ops.size() > PlanCatalog.MAX_OPERATIONS:
		errs.append("troppe operazioni (%d, massimo %d)" % [ops.size(), PlanCatalog.MAX_OPERATIONS])

	# New entities: temp_id -> kind
	var new_kinds := {}
	for e in plan["new_entities"]:
		if typeof(e) != TYPE_DICTIONARY:
			errs.append("entità nuova non valida")
			continue
		var tid := str(e.get("temp_id", ""))
		if not _is_temp_id(tid):
			errs.append("temp_id non valido: '%s' (atteso new_1, new_2...)" % tid)
			continue
		if new_kinds.has(tid) or world.has(tid):
			errs.append("temp_id duplicato: %s" % tid)
			continue
		var k := str(e.get("kind", ""))
		if not k in catalog.new_entity_kinds:
			errs.append("%s: tipo di entità nuova non ammesso: %s" % [tid, k])
		if str(e.get("name", "")).strip_edges().is_empty():
			errs.append("%s: nome mancante" % tid)
		new_kinds[tid] = k

	var created := {}
	for i in ops.size():
		var op: Variant = ops[i]
		var where := "operazione %d" % (i + 1)
		if typeof(op) != TYPE_DICTIONARY:
			errs.append("%s: non è un oggetto" % where)
			continue
		var bad_shape := false
		for key in OP_STRING_KEYS:
			if typeof(op.get(key)) != TYPE_STRING:
				errs.append("%s: campo %s mancante o non testuale" % [where, key])
				bad_shape = true
		if typeof(op.get("means")) != TYPE_ARRAY:
			errs.append("%s: means deve essere un elenco" % where)
			bad_shape = true
		if bad_shape:
			continue
		var op_id := str(op["op"])
		where = "%s (%s)" % [where, op_id]
		if not catalog.has(op_id):
			errs.append("%s: operazione fuori catalogo" % where)
			continue
		var spec: Dictionary = catalog.get_op(op_id)
		# target
		var target := str(op["target"])
		var creates := str(spec["creates"])
		if target.is_empty():
			if not spec.get("target_optional", false):
				errs.append("%s: target obbligatorio" % where)
		else:
			var tkind := _kind(target, world, new_kinds)
			if tkind.is_empty():
				errs.append("%s: target inesistente: %s" % [where, target])
			elif not PlanCatalog.kind_matches(str(spec["target"]), tkind):
				errs.append("%s: target %s è %s, atteso %s" % [where, target, tkind, spec["target"]])
			if not creates.is_empty():
				if not new_kinds.has(target) or new_kinds[target] != creates:
					errs.append("%s: deve creare un'entità nuova di tipo %s" % [where, creates])
				else:
					created[target] = true
			elif new_kinds.has(target) and not _created_before(target, ops, i, catalog):
				errs.append("%s: usa %s prima di crearlo" % [where, target])
		# secondary
		var secondary := str(op["secondary"])
		if not secondary.is_empty():
			var sspec := str(spec["secondary"])
			var skind := _kind(secondary, world, new_kinds)
			if sspec.is_empty():
				errs.append("%s: secondary non previsto" % where)
			elif skind.is_empty():
				errs.append("%s: secondary inesistente: %s" % [where, secondary])
			elif not PlanCatalog.kind_matches(sspec, skind):
				errs.append("%s: secondary %s è %s, atteso %s" % [where, secondary, skind, sspec])
		# content
		if str(spec["content"]) == "required" and str(op["content"]).strip_edges().is_empty():
			errs.append("%s: content obbligatorio" % where)
		# place
		var place := str(op["place"])
		if not place.is_empty() and world.kind_of(place) != "place":
			errs.append("%s: luogo inesistente: %s" % [where, place])
		# means: existing entities; items must be owned (§18.6)
		for m in op["means"]:
			var mid := str(m)
			if not world.has(mid) and not new_kinds.has(mid):
				errs.append("%s: mezzo inesistente: %s" % [where, mid])
			elif world.kind_of(mid) == "item" and not world.owns(mid):
				errs.append("%s: il giocatore non possiede %s" % [where, mid])
		# remote contact needs the number (§18.9)
		var phone := world.phone_item()
		if not phone.is_empty() and phone in Array(op["means"]) \
				and world.kind_of(target) == "person" and not world.knows_number(target):
			errs.append("%s: il giocatore non conosce il numero di %s" % [where, target])
		# item rules
		if op_id == "nascondere" and world.kind_of(target) == "item" and not world.owns(target):
			errs.append("%s: si può nascondere solo un oggetto posseduto" % where)
		if op_id == "rubare" and world.owns(target):
			errs.append("%s: l'oggetto è già del giocatore" % where)
	for tid in new_kinds:
		if not created.has(tid):
			errs.append("entità nuova %s non creata da nessuna operazione" % tid)
	return _result(errs.is_empty(), "plan", errs)


static func _kind(id: String, world: WorldSnapshot, new_kinds: Dictionary) -> String:
	if new_kinds.has(id):
		return str(new_kinds[id])
	return world.kind_of(id)


static func _is_temp_id(id: String) -> bool:
	if not id.begins_with("new_"):
		return false
	var n := id.substr(4)
	return not n.is_empty() and n.is_valid_int() and int(n) > 0


static func _created_before(tid: String, ops: Array, index: int, catalog: PlanCatalog) -> bool:
	for j in index:
		var o: Variant = ops[j]
		if typeof(o) == TYPE_DICTIONARY and str(o.get("target", "")) == tid \
				and not str(catalog.get_op(str(o.get("op", ""))).get("creates", "")).is_empty():
			return true
	return false


static func _result(ok: bool, kind: String, errs: Variant) -> Dictionary:
	return {"ok": ok, "kind": kind, "errors": PackedStringArray(errs)}
