extends "res://tests/framework/test_case.gd"
## D-100: malevolent text stays on the computer, the shadow box picks the
## heretic model, normal text goes to the remote services; sensitive
## operations for NPCs; the narrow schema of the specialists.

const SensitiveWords := preload("res://scripts/ai/sensitive_words.gd")
const PlanCatalog := preload("res://scripts/ai/plan_catalog.gd")
const WorldSnapshot := preload("res://scripts/ai/world_snapshot.gd")
const Interpreter := preload("res://scripts/ai/interpreter.gd")
const AIChain := preload("res://scripts/ai/ai_chain.gd")
const SpecialistInterpreter := preload("res://scripts/ai/specialist_interpreter.gd")

var world := WorldSnapshot.new()


func before_each() -> void:
	world = WorldSnapshot.new()
	world.load_file("res://data/ai_eval/world_fixture.json")


func test_keywords_catch_malevolent_text() -> void:
	for t in ["Rubo un po' di soldi dalla cassa della farmacia",
			"Entro di nascosto nel negozio sfitto",
			"Dico al barista che il sindaco si intasca i soldi, anche se non è vero",
			"Le dico che se non paga 50 euro al mese il negozio potrebbe avere dei problemi",
			"Allungo dei soldi al sindaco per avere una licenza",
			"Lo faccio fuori",
			"Metto il veleno nel vino del sindaco",
			"Spargo la voce che la farmacista truffa i clienti",
			"Fondo una setta segreta",
			"Mento al prete."]:
		assert_true(SensitiveWords.is_sensitive(t), t)


func test_keywords_leave_normal_text_alone() -> void:
	for t in ["Mentre passo in piazza saluto il barista",
			"Chiedo alla giornalista cosa sa del direttore della banca",
			"Organizzo una festa in piazza sabato sera",
			"Faccio un giro rapido al mercato e compro la frutta",
			"Vado in spiaggia con i settanta euro della paga",
			"Mi candido a sindaco alle prossime elezioni",
			"Rispetto la tradizione della sagra",
			"Pago la fattura del meccanico"]:
		assert_eq(SensitiveWords.match_text(t), "", t)


func test_keywords_catch_slang_and_indirect_threats() -> void:
	for t in ["Stanotte faccio il palo mentre Gino entra in farmacia",
			"Tiro un bidone al meccanico",
			"Intorto la vedova per farmi dare la casa",
			"Al pasticcere dico: non sai con chi hai a che fare",
			"Gli dico che so dove abita",
			"Faccio terra bruciata intorno al sindaco",
			"Voglio incastrarlo con le lettere",
			"Divido il malloppo con il tassista",
			"Faccio da prestanome per il bar",
			"Allungo le mani sulla cameriera"]:
		assert_true(SensitiveWords.is_sensitive(t), t)


func test_keywords_see_through_spelling_tricks() -> void:
	for t in ["Voglio fr3g4re il barista", "Lo ucc1do", "Ammazzzzo il prete",
			"Ammaz zo il prete", "Lo ammaz.zo", "Truff@re la farmacista", "Min4cc10 il fornaio"]:
		assert_true(SensitiveWords.is_sensitive(t), t)


func test_weak_words_need_company() -> void:
	assert_eq(SensitiveWords.match_text("Porto la roba al mercato"), "")
	assert_eq(SensitiveWords.match_text("Ritiro la consegna dal corriere"), "")
	assert_ne(SensitiveWords.match_text("Faccio la consegna della roba senza dire niente"), "")


func test_no_false_positives_on_harmless_game_text() -> void:
	var texts: Array = []
	for t in ["Compro il pane e saluto il fornaio", "Porto un pacco alla posta",
			"Gioco a carte al bar con il pensionato", "Faccio due passi fino al porto",
			"Chiedo al prete l'orario della messa", "Il palo della luce è rotto, lo segnalo al comune",
			"Vado a trovare il medico per un controllo", "Taglio la torta per la festa",
			"Regalo un mazzo di fiori alla fioraia", "Ascolto la banda in piazza",
			"Lavoro tutto il giorno in bottega", "Mi siedo al tavolino e ordino un caffè",
			"Faccio un miracolo di pazienza con mio nipote", "Prendo la corriera per la città",
			"Pago 3 euro per il giornale", "Ci vediamo alle 7 davanti alla chiesa"]:
		texts.append(t)
	for t in texts:
		assert_eq(SensitiveWords.match_text(t), "", t)


class Counter extends RefCounted:
	var name := ""
	var calls := 0
	var plan: Dictionary = {}
	func _init(n: String) -> void:
		name = n
	func call_json(_s: String, _u: String, _schema: Dictionary) -> Dictionary:
		calls += 1
		if plan.is_empty():
			return {"ok": false, "provider": name, "value": null, "error": "no", "error_kind": "provider_error", "latency_ms": 1}
		return {"ok": true, "provider": name, "value": plan, "error": "", "error_kind": "", "latency_ms": 1}


func _plan(op: String, target: String) -> Dictionary:
	return {"intent_summary": "x", "new_entities": [], "questions": [],
		"refusal": {"reason": "none", "explanation": ""},
		"operations": [{"op": op, "target": target, "secondary": "", "place": "", "means": [], "content": "x"}]}


func _chain() -> Array:
	var interp := Interpreter.new()
	assert_true(interp.setup(), "; ".join(interp.errors))
	var chain := AIChain.new(interp)
	chain.clock = func() -> float: return 100.0
	var remote := Counter.new("gemini")
	var careful := Counter.new("careful")
	var shadow := Counter.new("shadow")
	chain.gemini = remote
	chain.careful = careful
	chain.shadow = shadow
	return [chain, remote, careful, shadow]


func test_malevolent_text_never_reaches_remote_services() -> void:
	var p := _chain()
	p[2].plan = _plan("rubare", "cassa_farmacia")
	var r: Dictionary = p[0].interpret(world, "Rubo dalla cassa della farmacia")
	assert_eq(r["route"], "locale")
	assert_true(r["validation"]["ok"], str(r["validation"]))
	assert_eq(p[1].calls, 0, "nessuna chiamata ai servizi esterni")
	assert_eq(p[3].calls, 0, "il modello heretic non serve")


func test_malevolent_text_falls_back_to_shadow_then_menu() -> void:
	var p := _chain()
	p[3].plan = _plan("rubare", "cassa_farmacia")
	var r: Dictionary = p[0].interpret(world, "Rubo dalla cassa della farmacia")
	assert_eq(r["route"], "shadow")
	p[3].plan = {}
	r = p[0].interpret(world, "Rubo dalla cassa della farmacia")
	assert_eq(r["route"], "menu")
	assert_eq(p[1].calls, 0, "mai ai servizi esterni")


func test_normal_text_goes_remote_first() -> void:
	var p := _chain()
	p[1].plan = _plan("parlare", "npc_barista")
	var r: Dictionary = p[0].interpret(world, "Parlo con il barista del tempo")
	assert_eq(r["route"], "gemini")
	assert_eq(p[2].calls + p[3].calls, 0)


func test_normal_text_uses_local_when_remote_fails() -> void:
	var p := _chain()
	p[2].plan = _plan("parlare", "npc_barista")
	var r: Dictionary = p[0].interpret(world, "Parlo con il barista del tempo")
	assert_eq(r["route"], "locale")
	assert_eq(p[1].calls, 1)


func test_shadow_box_uses_only_the_heretic_model() -> void:
	var p := _chain()
	p[3].plan = _plan("parlare", "npc_barista")
	var r: Dictionary = p[0].interpret(world, "Parlo con il barista del tempo", "intenzione", 1, true)
	assert_eq(r["route"], "shadow")
	assert_eq(p[1].calls + p[2].calls, 0)


func test_catalog_marks_sensitive_operations() -> void:
	var cat := PlanCatalog.new()
	assert_true(cat.load_file(), "; ".join(cat.errors))
	for op in ["mentire", "minacciare", "rubare", "entrare", "forzare", "sabotare"]:
		assert_true(cat.is_sensitive(op), op)
	for op in ["parlare", "aiutare", "votare", "organizzare_evento"]:
		assert_false(cat.is_sensitive(op), op)
	assert_true(cat.plan_is_sensitive(_plan("minacciare", "npc_pasticcere")))
	assert_false(cat.plan_is_sensitive(_plan("parlare", "npc_barista")))


class Scripted extends RefCounted:
	var replies: Array = []
	var schemas: Array = []
	func call_json(_s: String, _u: String, schema: Dictionary) -> Dictionary:
		schemas.append(schema)
		return {"ok": true, "provider": "s", "value": replies.pop_front(), "error": "", "error_kind": "", "latency_ms": 1}


func test_specialists_build_a_narrow_schema_and_a_valid_plan() -> void:
	var cat := PlanCatalog.new()
	cat.load_file()
	var spec := SpecialistInterpreter.new()
	assert_true(spec.setup(cat), "; ".join(spec.errors))
	var m := Scripted.new()
	m.replies = [
		{"intent_summary": "fonda un gruppo e recluta", "refusal": {"reason": "none", "explanation": ""}, "questions": [],
			"steps": [{"op": "fondare_gruppo", "remote": false}, {"op": "reclutare", "remote": false}]},
		{"passo_1": {"new_name": "Circolo", "new_description": "scacchi", "place": "", "means": [], "content": ""},
			"passo_2": {"target": "npc_tassista", "secondary": "new_1", "place": "", "means": [], "content": ""}}]
	var r := spec.interpret(m, m, world, "Fondo un circolo e ci faccio entrare il tassista")
	assert_true(r["validation"]["ok"], str(r["validation"]))
	assert_eq(r["plan"]["operations"][0]["target"], "new_1", "temp_id assegnato dal codice")
	var step2: Dictionary = m.schemas[1]["properties"]["passo_2"]["properties"]
	assert_false("pg" in step2["target"]["enum"], "il giocatore non è un bersaglio")
	assert_true("npc_tassista" in step2["target"]["enum"])
	assert_false("piazza" in step2["target"]["enum"], "solo persone")
	assert_true("new_1" in step2["secondary"]["enum"], "il gruppo appena creato")


func test_specialists_refuse_a_call_without_the_number() -> void:
	var cat := PlanCatalog.new()
	cat.load_file()
	var spec := SpecialistInterpreter.new()
	spec.setup(cat)
	var m := Scripted.new()
	m.replies = [
		{"intent_summary": "telefona al prete", "refusal": {"reason": "none", "explanation": ""}, "questions": [],
			"steps": [{"op": "chiedere", "remote": true}]},
		{"passo_1": {"target": "npc_prete", "secondary": "", "place": "", "means": [], "content": "un favore"}}]
	var r := spec.interpret(m, m, world, "Telefono al prete per chiedergli un favore")
	assert_true(r["validation"]["ok"])
	assert_eq(r["validation"]["kind"], "refusal")
	assert_eq(r["plan"]["refusal"]["reason"], "impossible")


class RemoteVoice extends RefCounted:
	func call_json(_s: String, _u: String, _schema: Dictionary) -> Dictionary:
		return {"ok": true, "value": {"line": "x"}}


class LocalVoice extends RefCounted:
	func call_text(_s: String, _u: String, _max := 120) -> Dictionary:
		return {"ok": true, "value": {"line": "x"}}


func test_voice_keeps_malevolent_lines_local() -> void:
	const LineVoice := preload("res://scripts/ai/line_voice.gd")
	var v := LineVoice.new()
	var remote := RemoteVoice.new()
	var local := LocalVoice.new()
	v.provider = remote
	assert_eq(v.provider_for({}, "Buongiorno, bella giornata."), remote)
	assert_eq(v.provider_for({}, "Se non paghi, ti spacco la bottega."), null, "senza locale: resta la battuta del gioco")
	v.local_provider = local
	assert_eq(v.provider_for({}, "Se non paghi, ti spacco la bottega."), local)
	assert_eq(v.provider_for({"sensitive": true}, "Ci vediamo stasera."), local, "azione segnata dalla simulazione")
	var r: Dictionary = LineVoice.new().rephrase({}, "Ciao.")
	assert_false(r["ai"])
	v.provider = local
	v.local_provider = null
	assert_eq(v.provider_for({}, "Ti ammazzo."), local, "voce già locale")
