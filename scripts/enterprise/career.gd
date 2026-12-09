extends RefCounted
## Stay or open (FASE_2_SERVIZI.md §2.2): the same comparison for every kind
## of work. Six factors, all from data the game already has:
##   now        cents a week the person earns today (pay, fees, profits)
##   expected   cents a week the new firm should give its owner
##   doubt      0..1 how unsure that guess is (no similar firm: higher)
##   fit        0..1 how good they are at the work of the new firm
##   costs      cents to start: tools, premises, hours to learn, income lost
##   stability  0..1 how safe the present work is
##   wish       0..1 the wish to have one's own firm (dream, ambition, curiosity)
## plus prudence 0..1, savings and what the household needs a week. Nobody
## is forbidden anything: someone well paid may open a humble shop. The reason is kept.
## Pure.

const YEAR := 52.0


## {go: "stay" | "spare" | "leave", stay, open, why: {factor: value}}.
## `can_spare`: the work can start in spare time (no premises to pay).
static func decide(f: Dictionary) -> Dictionary:
	var now := float(f.get("now", 0))
	var fit := clampf(float(f.get("fit", 0.5)), 0.0, 1.0)
	var doubt := clampf(float(f.get("doubt", 0.5)), 0.0, 1.0)
	var prudence := clampf(float(f.get("prudence", 0.5)), 0.0, 1.0)
	var wish := clampf(float(f.get("wish", 0.0)), 0.0, 1.0)
	var stability := clampf(float(f.get("stability", 0.5)), 0.0, 1.0)
	var stay := now * (0.85 + 0.3 * stability)
	var earn := float(f.get("expected", 0)) * (0.5 + 0.5 * fit) * (1.0 - prudence * doubt)
	var open := earn - float(f.get("costs", 0)) / YEAR * (1.0 + prudence) + wish * maxf(now, earn) * 0.35
	var why := {"now": int(now), "expected": int(f.get("expected", 0)), "doubt": snappedf(doubt, 0.01), "fit": snappedf(fit, 0.01),
		"costs": int(f.get("costs", 0)), "stability": snappedf(stability, 0.01), "wish": snappedf(wish, 0.01), "prudence": snappedf(prudence, 0.01),
		"stay": int(stay), "open": int(open)}
	# the household must be able to live on what the firm gives, or on savings
	var need := float(f.get("need", 0))
	var lean := earn < need and float(f.get("savings", 0)) < need * 26.0
	if open <= stay or lean:
		why["main"] = "lean" if lean and open > stay else _main(why, true)
		# kept the job: a firm in spare time is worth it when it adds something real
		var spare: bool = f.get("can_spare", false) and open > maxf(need * 0.1, 1.0)
		return {"go": "spare" if spare else "stay", "stay": int(stay), "open": int(open), "why": why}
	why["main"] = _main(why, false)
	return {"go": "leave", "stay": int(stay), "open": int(open), "why": why}


## The factor that weighed most, for the register and the diary.
static func _main(why: Dictionary, stays: bool) -> String:
	if stays:
		if float(why["now"]) > float(why["expected"]) * 1.2:
			return "earns_more_now"
		if float(why["fit"]) < 0.3:
			return "not_able"
		if float(why["doubt"]) * float(why["prudence"]) > 0.3:
			return "too_unsure"
		if float(why["stability"]) > 0.7:
			return "safe_job"
		return "costs"
	if float(why["expected"]) > float(why["now"]) * 1.2:
		return "earns_more"
	if float(why["wish"]) > 0.5:
		return "dream"
	return "better_overall"


static func text(why: Dictionary) -> String:
	match str(why.get("main", "")):
		"earns_more_now":
			return "guadagna di più dove lavora ora"
		"not_able":
			return "non sa fare abbastanza bene quel lavoro"
		"too_unsure":
			return "è troppo incerto per una persona prudente"
		"safe_job":
			return "il posto attuale è sicuro"
		"costs":
			return "costa troppo cominciare"
		"lean":
			return "la famiglia non vivrebbe con quello che renderebbe"
		"earns_more":
			return "conta di guadagnare di più"
		"dream":
			return "è il suo sogno, anche guadagnando meno"
	return "nel complesso le conviene"
