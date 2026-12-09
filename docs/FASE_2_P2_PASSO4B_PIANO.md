# Fase 2, P2, passo 4b: piano tecnico (domanda di lezioni)

9 dicembre 2026, dopo `32dca31`. Piano tecnico definitivo, approvato. Il codice non è ancora autorizzato.

## Decisioni prese

| Elemento | Decisione |
|---|---|
| `no_money` | Conta per un aspirante solo se il suo prezzo è sostenibile per quella famiglia |
| `no_offer` | Stesso controllo di sostenibilità |
| Soglia per fondare | Nessun minimo: basta una persona. La sostenibilità resta a `Career.decide`; un'impresa senza clienti può fallire |
| Scadenza | 8 settimane senza nuove ricerche (`look_weeks`), indipendente dalla scelta annuale |
| Cambio di abilità | Toglie la vecchia richiesta |
| Vincolo | `quote_at` non cambia nessun prezzo delle prove A/B/C; se lo cambia, `no_money` vale 0 e la parte economica si rinvia |

## Il problema

Nei paesi veri non nascono imprese che insegnano. Il percorso si ferma al primo anello:

- `Founder.ideas` propone già «Lezioni» (`teach`) per ogni abilità in cui l'aspirante è almeno a 55 (`teach_min`).
- `Founder.pick` sceglie le idee in base a `asks[need]` diviso per le imprese che già servono quel bisogno, e scarta quelle con punteggio 0.
- `asks["learn"]` cresce solo in `Orders.ask`, chiamata per «imparare» solo da `Services.want`, che il gioco non usa mai. Quindi resta 0 e «Lezioni» non viene mai scelta.
- `asks` è per bisogno, non per abilità: anche se crescesse, un fondatore bravo nel cucito sfrutterebbe la domanda di falegnameria.

## Principi

1. La domanda nasce da un bisogno **non soddisfatto**, non da ogni chiamata.
2. È **specifica**: per abilità.
3. È **una persona, una richiesta**: chi cerca per dieci settimane conta uno, non dieci.
4. Ha una **durata**: scade o si toglie quando il bisogno sparisce.
5. Distingue **interesse**, **soldi**, **abilità voluta** e **offerta presente**.
6. È solo un conteggio: non crea denaro e non garantisce che nasca un'impresa (decide sempre `Career.decide`).

## A. Rappresentazione

Uno stato nuovo, separato da `asks`, in `s["lessons"]["wish"]`:

```
wish {skill: {who: {"since": data, "last": data, "why": "no_offer" | "no_money"}}}
```

- Una voce per persona e abilità: la stessa persona non può contare due volte per la stessa abilità.
- `asks` resta com'è, con `asks["learn"]` usato solo da `Orders.ask` nelle prove A/B/C.
- Per il fondatore la domanda di un'abilità non è un numero fisso: si calcola per ogni aspirante (sezione D), contando sia `no_offer` sia `no_money` solo se il suo prezzo sarebbe pagabile.

## B. Quando nasce (in `Lessons.decide`)

`decide` gira una volta a settimana per chi ha una scelta annuale (`Skills.choice`), solo a servizi accesi e con l'economia. Dopo `choose`:

| Esito | Registrazione |
|---|---|
| Parte un ciclo con un'impresa | Nessuna domanda; la voce della persona per l'abilità si toglie |
| Vince un familiare (`family`) | Nessuna: c'è un'offerta gratuita, il bisogno è soddisfatto |
| Vince lo studio da solo, ma un'impresa che insegna l'abilità c'era ed era pagabile | Nessuna: l'offerta esiste ed è stata scartata |
| Nessuna impresa insegna l'abilità con un docente più bravo e con ore libere | `no_offer` |
| Un'impresa c'è, ma il prezzo supera il budget di lezioni della famiglia | `no_money` |
| Rinuncia a un rinnovo, interruzione, pausa dell'anno | Nessuna nuova; la voce si toglie |

Per distinguere `no_offer` da `no_money`, `ways` deve restituire anche il motivo per cui ha scartato le imprese (oggi le salta in silenzio). Serve un valore in più nel risultato, non una regola nuova.

Chi ha budget di lezioni pari a 0 (`Lessons.budget`) registra al massimo `no_money`, mai `no_offer`: senza soldi non è domanda per un'impresa.

## C. Ciclo di vita

Una voce si aggiorna (`last` = oggi) ogni settimana in cui la stessa persona cerca ancora quell'abilità senza trovarla. Si toglie quando:

- la persona inizia un ciclo (ha trovato un docente);
- rinuncia o è in pausa per quell'abilità (`lessons.pause`);
- la scelta annuale cambia abilità: in `skills_week` si tolgono le voci delle abilità che non sono più la scelta della persona;
- la persona muore o lascia il paese;
- `last` è più vecchio di `look_weeks` × 7 giorni (8 settimane, il valore già usato da `asks`): bisogno dimenticato.

Così la domanda conta le persone che cercano adesso, non la storia.

**Frequenza del rinnovo (verificata nel codice).** `EnterpriseDesk.skills_week` chiama `Lessons.decide` a ogni avanzamento del gioco (`time.days_per_played_day`, 7 giorni di default) per ogni persona con una scelta annuale. Quindi chi cerca ancora rinnova `last` ogni 7 giorni, molto prima delle 8 settimane. Il rinnovo aggiorna la voce esistente e non ne crea un'altra.

Tre casi in cui `last` non si rinnova, tutti voluti:

- la persona ha un ciclo aperto o è in pausa: la voce è già stata tolta;
- non c'è economia (`w.economy` o `_vmoney` vuoti): `decide` non gira e le voci scadono, perché senza economia non ci sono imprese;
- un avanzamento più lungo di 56 giorni farebbe scadere le voci prima del rinnovo. Con i 7 giorni di oggi non succede; un test lo segnala se la configurazione cambia.

**Ordine nel tick.** `Services.week`, e con lui `Founder.week`, gira prima di `_skills_week`. Il fondatore vede quindi le richieste della settimana precedente: un ritardo di una settimana, coerente con `asks`.

## D. Collegamento a `Founder.pick`

- Le idee «Lezioni» portano l'abilità (`steps[0].skill`). Il loro punteggio diventa:
  `persone no_offer per quell'abilità / (1 + imprese aperte che insegnano quell'abilità)`.
- `served` per le lezioni si conta per abilità, non per bisogno.
- Le altre idee restano su `asks[need]`, invariate.
- L'aspirante vede solo la domanda delle abilità in cui è già almeno a `teach_min`, perché `ideas` gli propone lezioni solo di quelle. Quindi la domanda di cucito non può far nascere lezioni di falegnameria.
- Anche la quota attesa (`share`, che entra nel reddito previsto di `Career.decide`) usa la domanda dell'abilità, divisa per `look_weeks` come oggi.
- Compatibilità: se `lessons.wish` non esiste (prove A/B/C, salvataggi vecchi, servizi spenti), le idee «Lezioni» usano `asks["learn"]` come oggi. A/B/C restano identiche.

## D2. Prezzo dell'aspirante (decisione del 9 dicembre)

Una richiesta `no_money` conta per un aspirante solo se il prezzo che lui chiederebbe rientra nel budget di lezioni di quella famiglia. Esempio: l'impresa esistente chiede 40, la famiglia può spendere 25. Se l'aspirante chiederebbe 20, conta 1; se chiederebbe 30, conta 0; se la famiglia non ha budget, conta 0.

**Il prezzo si può stimare con il codice di oggi?** Sì, con una divisione e nessuna formula nuova:

- `Orders.quote` calcola il prezzo con `cost` (ore da `caps.hours` e valore dell'ora `hour_value` al livello del docente, più materiali), il margine `caps.data.margin` e la pressione della coda (backlog / ore settimanali, tra 0,85 e 1,4).
- L'unico legame con un'impresa esistente è il livello: `levels` lo prende dal personale dell'impresa (`Crew.ids(s, fid)`), e `backlog` dagli ordini aperti.
- Si separa quindi `quote` in due: `quote_at(caps, port, def, livelli, backlog, ore_settimana)` con la stessa matematica, e `quote` che la chiama con i dati dell'impresa. Per `quote` il risultato è identico byte per byte (verificabile con A/B/C).
- Per l'aspirante: livelli = il suo livello nell'abilità, backlog = 0, ore = `founding.spare` (12). Le ore basse alzano la pressione e quindi il prezzo: la stima è prudente, non di favore.

**Sostenibile per la famiglia** = la stessa regola che `Lessons.ways` usa già per le imprese esistenti: prezzo × `port.weeks()` ≤ `Lessons.budget` della famiglia (risparmi meno riserva, o il budget dei prodotti quando c'è). Il budget si legge nella settimana in cui l'aspirante decide, non quello salvato al momento della richiesta.

**Anche `no_offer` passa dallo stesso controllo.** Chi non trova offerta ma non potrebbe pagare nemmeno l'aspirante non è un suo cliente. Così le due voci si contano con la stessa regola, e la differenza tra loro resta solo nel report.

**Niente doppi.** La voce è una per persona e abilità, con un solo `why` (l'ultimo visto). Per un aspirante conta 0 o 1, anche se la persona ha scartato più imprese.

Se in implementazione la separazione di `quote` cambiasse anche un solo prezzo nelle prove A/B/C, ci si ferma: `no_money` vale 0 e la valutazione economica viene rinviata, come deciso.

## E. Cosa non cambia

- Nessuna probabilità nuova: la frequenza con cui qualcuno pensa di fondare resta `pct_week`, uguale per tutte le idee.
- Nessun denaro creato: la domanda è un conteggio.
- `Career.decide`, la formula dei prezzi (`quote` viene solo divisa), `Lessons.ways`/`choose` (a parte il motivo dello scarto), D-179, D-181a, `skills.gd`, `skills.json` invariati.
- A servizi spenti nulla di questo gira.

## F. Test proposti

1. **Specificità:** 8 persone cercano falegnameria, 5 cucito. Un aspirante bravo nel cucito e non nel legno vede solo la domanda di cucito; uno bravo nel legno vede la falegnameria. Nessun fondatore di cucito nasce dalla domanda di legno.
2. **Niente doppi:** la stessa persona che cerca per 10 settimane conta 1.
3. **Scadenza:** senza nuove ricerche, la voce sparisce dopo 8 settimane.
4. **Rimozione:** ciclo iniziato, rinuncia, pausa, cambio di scelta annuale, morte: la voce sparisce subito.
5. **Soldi:** i tre casi dell'esempio (impresa a 40, budget 25: aspirante a 20 conta 1, a 30 conta 0; budget 0 conta 0). Una persona `no_offer` che non potrebbe pagare l'aspirante conta 0.
5b. **Prezzo invariato:** `quote` e `quote_at` danno lo stesso prezzo su tutte le imprese delle prove A/B/C.
6. **Familiare e offerta scartata:** nessuna domanda.
7. **Saturazione:** un'impresa che insegna l'abilità dimezza il punteggio di una seconda.
8. **Nessun denaro creato:** totale del paese invariato con domanda e fondazioni.
9. **Compatibilità:** A/B/C identiche; salvataggio senza `wish` caricato senza errori; servizi spenti identici a `06e3c3d`.
10. **Paesi veri:** due anni a servizi accesi, 4 paesi. Il report dice quante richieste per abilità, quante imprese di lezioni nate (anche zero, se nessuno ha i requisiti) e quanti cicli, sessioni e ore di lezione ne seguono.

## Domande aperte

Nessuna. Le tre domande sono state decise il 9 dicembre (tabella in alto).


## Revisione tecnica prima dell'implementazione (sola lettura)

9 dicembre 2026. Lettura di `lessons.gd`, `orders.gd`, `founder.gd`, `enterprise_desk.gd` e `tests/support/services_drive.gd`. Nessun file di codice toccato.

### Due correzioni al piano, emerse dalla lettura

1. **Il candidato deve essere più bravo dell'allievo.** `Lessons.ways` scarta un docente se `port.skill(t, skill) <= own`. Quindi una richiesta conta per un aspirante solo se il suo livello supera quello attuale della persona. Senza questa regola si conterebbero clienti che non potrebbero mai sceglierlo.
2. **«C'era un'impresa pagabile» si riconosce già.** `ways` mette nella lista solo le imprese che hanno passato tutti i filtri, prezzo compreso. Se ce n'è almeno una e la persona ha scelto altro, non nasce domanda. Il motivo `no_offer` o `no_money` serve solo quando la lista non contiene imprese. Per distinguere i due casi, `ways` deve dire se ha scartato almeno un'impresa per il prezzo (riga 126): basta un contatore, senza cambiare l'esito.

### File da modificare

| File | Cosa |
|---|---|
| `scripts/enterprise/orders.gd` | `quote` diviso in `quote_at` più un involucro |
| `scripts/enterprise/lessons.gd` | `ways` conta gli scarti per prezzo; `decide` registra o toglie la voce in `wish`; nuove `wish_note`, `wish_drop`, `wish_prune`, `demand_for` |
| `scripts/enterprise/founder.gd` | `pick` e la quota attesa usano `demand_for` per le idee «Lezioni» quando `lessons.wish` esiste; `served` per abilità |
| `scripts/world/enterprise_desk.gd` | `skills_week` chiama `wish_prune` anche a economia vuota |
| `tools/enterprise_eval/soak.gd` | Riga di report sulla domanda e sulle imprese di lezioni nate |
| `tests/unit/test_lessons_wish.gd` (nuovo), `tests/support/quote_ref.gd` (nuovo) | Test del passo |

Non toccati: `world.gd`, `skills.gd`, `skills.json`, `products.gd` (P1), `career.gd`, D-179, D-181a, configurazione.

### Firma di `quote_at`

```
static func quote_at(caps, port, def: Dictionary, kind: String, lv: Array, backlog_h: float, week_hours: float) -> Dictionary
static func quote(s, fid, caps, port, def, kind, week_hours) -> Dictionary:
	return quote_at(caps, port, def, kind, levels(s, fid, port, def, _thing(port, def, kind)), backlog(s, fid), week_hours)
```

`cost` va diviso nello stesso modo (`cost_at` con `lv`), perché oggi ricalcola `levels` dall'impresa. Le espressioni restano identiche, nello stesso ordine e con le stesse conversioni (`int(float(c) * (1 + margin) * pressure)`, `snappedf(h, 0.01)`).

**Verifica dei prezzi**, in tre livelli:

1. **Copia congelata.** `tests/support/quote_ref.gd` contiene la `quote` e la `cost` di `32dca31`, copiate così come sono. Un test confronta vecchia e nuova su una griglia: livelli del docente 0, 19,99, 20, 55, 77,3, 100; coda 0, 3,5, 40, 200 ore; ore settimanali 0, 1, 12, 40; tutti i servizi delle prove A/B/C (riparazione, usato, fatti a mano, lezioni, intrattenimento) con e senza materiali, a `cpi` 1 e 1,37. Deve uguagliare prezzo, ore, attesa e causa, anche nei casi -1.
2. **Prove A/B/C.** Le uscite devono restare identiche byte per byte a `32dca31`.
3. **Paesi spenti.** Impronte e abilità identiche a `06e3c3d`.

Se un solo prezzo cambia, ci si ferma e `no_money` vale 0.

### `wish` e salvataggi

- Vive in `s["lessons"]["wish"]`, dentro lo stato dell'impresa che si salva già. Nessuna chiave nuova nel salvataggio del mondo.
- Le date si leggono sempre con `int(...)`, perché dopo il JSON tornano decimali (lo stesso problema già visto al passo 4).
- Un salvataggio senza `wish` si carica senza errori: tutte le letture usano `get(..., {})`. La prima volta che `decide` registra qualcosa, la chiave nasce.
- **Fallback:** `Founder` usa `demand_for` solo se `lessons.wish` esiste, altrimenti `asks["learn"]` come oggi. Il driver delle prove (`services_drive.gd`) chiama `Founder.week` ma non `Lessons.decide`, quindi nelle prove A/B/C `wish` non nasce mai e il percorso resta quello di oggi.

### Ciclo di vita, punto per punto

| Caso | Dove | Effetto |
|---|---|---|
| Ricerca fallita | `decide`, dopo `choose`, solo se nessuna impresa nella lista | Voce creata o `last` = oggi. Una sola voce per persona e abilità |
| Ciclo iniziato, scelta di un familiare, impresa pagabile scartata | `decide` | Voce tolta |
| Pausa o rinuncia al rinnovo | `decide`, accanto a `_pause` | Voce tolta |
| Cambio di abilità nell'anno | `wish_prune(wants)` in `skills_week` | Tolte le voci delle abilità diverse da `wants[who].id`, e quelle di chi non ha più una scelta |
| Persona morta o andata via | `wish_prune` | Tolte le voci se `port.person(who)` è vuoto |
| Scadenza | `wish_prune` e `demand_for` | Tolta se `oggi - last > look_weeks × 7` (56 giorni). `demand_for` la ignora anche prima della pulizia |
| Economia vuota | `wish_prune` gira comunque; `decide` no | Nessun rinnovo, le voci scadono |

Una voce scaduta viene cancellata e non torna da sola. Rinasce solo se `decide` rifà una ricerca e fallisce di nuovo, con `since` nuovo: questa è una ricerca vera, non un ritorno artificiale. L'interesse annuale (`Skills.choice`) da solo non crea mai una voce.

### Formula per `Founder.pick`

Per l'idea «Lezioni» di abilità `k` e l'aspirante `a` (livello `L`, prezzo `P` da `quote_at` con `[L]`, coda 0, ore `founding.spare`):

```
clienti(a, k) = numero di persone p in wish[k] con
    voce non scaduta
    p != a e p non nella famiglia di a
    port.skill(p, k) < L
    P × port.weeks() <= Lessons.budget(famiglia di p)
servite(k) = imprese con state == "open", by_orders, presenti in s["firms"],
    con un servizio need "learn" che ha uno step teach di skill k,
    con un docente adulto (Lessons.tutor non vuoto)
    e con ore per un allievo nuovo (Orders.quote con Crew.capacity non è -1)
punteggio = clienti(a, k) / (1 + servite(k))
```

- **Correzione del 9 dicembre.** `servite` (nel codice `Lessons.serving`) conta solo le imprese che sono un'offerta utilizzabile adesso: aperte, che insegnano `k`, con un docente adulto e con posto in coda. Sono i filtri di capacità di `Lessons.ways`. Restano fuori i due filtri che dipendono dal singolo allievo, cioè docente più bravo di lui e prezzo nel suo budget: quelli valgono già per ogni persona in `wish`, che è lì proprio perché alla sua ultima ricerca non ha trovato un'impresa adatta e pagabile. Le imprese registrate ma chiuse, senza docente o con la coda piena non contano.
- Un'impresa nata nella stessa settimana entra in `servite` da sola, appena ha un docente e posto in coda: nessun conteggio a parte, quindi nessun doppio.
- La quota attesa per `Career.decide` è `clienti / look_weeks / (1 + servite)`, come ora con `asks`.
- I tre numeri restano separati: le persone interessate sono la dimensione di `wish[k]`, i potenziali clienti sono `clienti(a, k)`, la redditività la decide `Career.decide`. Il report li stampa tutti e tre.
- I familiari sono esclusi perché una lezione dentro la famiglia è già gratuita.

### Test da aggiungere rispetto alla sezione F

11. **Allievo più bravo del candidato:** non conta.
12. **Familiare dell'aspirante:** non conta.
13. **Rinascita:** una voce scaduta non torna senza una nuova ricerca fallita; con una ricerca fallita torna con `since` nuovo.
14. **Chiusura di un'impresa:** un'impresa che passa a chiusa smette di contare in `servite`.
15. **JSON:** salva e ricarica `wish`; le date restano confrontabili e il conteggio non cambia.
16. **Avanzamento lungo:** con `days_per_played_day` a 63 il test segnala la scadenza prima del rinnovo.

### Rischi e dipendenze

- **Costo:** `demand_for` chiama `quote_at` una volta per aspirante e abilità, solo per chi ci pensa (`pct_week` = 8 per mille a settimana), e scorre le voci di `wish[k]`. Il costo è trascurabile.
- **Prezzo di lezione e budget.** Il controllo usa `price × port.weeks()` come `ways`. Se un giorno `ways` cambia regola, va cambiata anche qui: tutte e due chiameranno la stessa funzione `affordable(price, money, port)`.
- **Paesi accesi.** Le impronte cambieranno, perché nasceranno imprese di lezioni. Il confronto con `step4b` vale solo per la conservazione del denaro e per i problemi, non per le impronte.
- **Isolamento.** Le modifiche sono attive solo a servizi accesi e con `wish` presente. Nessun cambiamento a P1 (`products.gd`), a D-179, a D-181a o a `skills.gd`.
