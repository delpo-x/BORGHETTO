# Fase 2, P2, passo 3: lezioni (verifica)

9 dicembre 2026, ramo `fase2/servizi`, dopo `0aecc4b`. Segue la specifica congelata in `FASE_2_P2_PROPOSTA.md` e la sezione «Calendario e verifica delle lezioni» aggiunta prima di questo passo.

## Cosa cambia

| File | Cosa |
|---|---|
| `scripts/enterprise/lessons.gd` (nuovo) | Vie per imparare (da solo, parente più bravo, insegnante di un'impresa), fiducia, cicli di 8 settimane da 2 ore, gruppi, verifica a fine settimana, registro della formazione, `study()` come unico punto in cui le ore diventano abilità |
| `scripts/enterprise/hours.gd` | `book` accetta `slot_only`; `release`, `booking`, `ended`; ogni prenotazione salva il proprio id; le ore fisse serali si accorciano fino a stare prima delle 22 |
| `scripts/enterprise/services.gd` | `Lessons.settle` sulle settimane finite prima di `Hours.advance`; `Lessons.book` dopo il giro delle imprese |
| `scripts/enterprise/orders.gd` | `teach` segna le ore in `lessons.taught` invece di chiamare `port.learn`; regola 22: niente lezione occasionale di un'abilità con un ciclo aperto |
| `scripts/enterprise/manager.gd` | Gli incassi delle lezioni saldate entrano nelle vendite della settimana (`lessons_in`), altrimenti l'impresa chiuderebbe per `no_clients` pur incassando |
| `scripts/enterprise/crew.gd` | `unbook`: restituisce all'impresa ore prenotate e non lavorate |
| `data/definitions/enterprise/capabilities.json` | Blocco `lessons`: `mentor_gap` 15, `self_cap` 60, `speed`; `w_gain` resta 1, il valore della specifica |
| `tests/support/fake_town.gd` | Festivo solo la domenica, notte dalle 22; chi studia da solo (`read`, `practice`) impara a metà ritmo, in gruppo (`course`) all'80% |
| `tests/support/services_drive.gd` | Dopo `Services.week` chiama `Lessons.study` come farà `_skills_week` al passo 4 |
| `tests/unit/test_lessons.gd` (nuovo) | Prove 1-8, 13, 16, 22, 23, 24, due casi di lezione mancata e cinque sulle ore del docente |
| `tests/unit/test_free_for_routine.gd` (nuovo) | `free_for` contro `routine_where` a span 1, giorni 1-14 |
| `tests/unit/test_proof_b.gd` | La lezione di un'impresa insegna ore fatte, mai più di 3 a settimana (prima: esattamente `lesson_gain`) |
| `tests/unit/test_services.gd` | Il controllo dei nomi di mestiere copre anche `hours.gd` e `lessons.gd`; per questo nel motore l'insegnante si chiama `tutor` |

## Una lezione prenotata non è una lezione fatta

A fine settimana ogni sessione viene chiusa così:

- l'insegnante non c'era per tutto l'intervallo: mancata per tutti, ciclo fermo (`tutor_away`), fiducia giù;
- l'allievo non c'era, o la sua fascia è occupata da un'altra prenotazione: mancata per lui, ore liberate;
- l'allievo non può pagare la sua quota: mancata, ciclo fermo (`no_money`);
- altrimenti fatta: paga, l'impresa incassa, le ore vanno in `lessons.taught`.

Una lezione mancata non costa nulla e non insegna nulla.

## Ore del docente

Le ore di chi insegna per un'impresa si prenotano con la sessione (`Crew.book`), così due sessioni non si contendono le stesse ore. Alla verifica di fine settimana:

- lezione fatta, anche per un solo allievo del gruppo: le ore restano usate;
- lezione saltata, perché manca il docente o perché non viene nessun allievo: le ore tornano all'impresa (`Crew.unbook`), una volta sola anche per un gruppo.

La verifica gira prima che il manager apra la settimana successiva, quindi legge e corregge il monte ore della settimana della lezione. Cinque prove lo controllano (`test_tutor_hours_*`, `test_group_*`); togliendo `unbook` ne falliscono tre, quelle dei casi saltati. Le prove `test_booked_is_not_done` e `test_slot_taken_is_missed` lo controllano; con `_here()` forzato a vero falliscono entrambe.

## Risultati

Suite: 610 test, 610 superati (`tools/enterprise_eval/baseline/p2_step3/tests.txt`). Le lezioni: 18 su 18.

Prove A, B e C: identiche al passo 2 in ogni riga. L'unica differenza è la stampa delle ore di lezione accanto al conteggio («85, ore 118.78»), aggiunta dal test. R6 (D-180 uguale con e senza registro) regge.

Paesi, 104 giorni:

| Paese | Spenti | Accesi |
|---|---|---|
| 1 | 9a0d8e12c541, uguale a `06e3c3d` | 51d9eb26158f, salvataggio uguale al passo 2 |
| 2 | 3c2223d6444e, uguale | 2fdc9993aff4: diverso solo in `enterprise.work.hours` |
| 3 | 60cdc969b4a5, uguale | 04c80dcf5760: diverso solo in `enterprise.work.hours.next` (113 → 167) |
| 4 | 83181ce6a52c, uguale | cb59cc1c9378, uguale |

Le differenze dei paesi 2 e 3 vengono dalla correzione approvata del posizionamento delle ore fisse: la sera ora si accorcia fino alle 22 e cerca anche il fine settimana, quindi i pezzi cambiano posto e se ne scrivono di più (il contatore degli id sale). Ogni prenotazione ora porta anche il proprio `id`. Nessun'altra parte del salvataggio cambia, nessun errore di script. In nessun paese è partita una lezione d'impresa, quindi `lessons` non compare nei salvataggi.

## Il peso del guadagno (`w_gain`)

Nella prima versione di questo passo `w_gain` era salito da 1 a 4 perché una prova con un solo allievo, sotto il budget del P1, sceglieva lo studio da solo. È una scelta di bilanciamento, quindi l'ho misurata (`tools/enterprise_eval/baseline/p2_step3/w_gain.txt`): 24 adulti del paese finto, un'impresa che insegna legno con un docente a 80.

| Budget | w_gain 1 | 2 | 3 | 4 | 6 |
|---|---|---|---|---|---|
| Saldo meno riserva | impresa 21, parente 2, da solo 1 | uguale | uguale | uguale | uguale |
| Budget P1 | impresa 16, parente 3, da solo 5 | 18, 3, 3 | 18, 3, 3 | 20, 2, 2 | 20, 2, 2 |

L'insegnante è una via possibile per 23 persone su 24 con qualunque peso. Termini medi della via impresa con il budget P1: guadagno 0,91 × `w_gain`, prezzo 0,42, fiducia 0 e risultati 0 (all'inizio nessuno conosce il docente).

Quindi `w_gain` non rende la scelta possibile: lo è già con 1. Alzarlo sposta solo i casi al margine, dove il prezzo pesa quasi quanto il guadagno, e a 4 li favorisce. A decidere sono il rapporto di velocità tra le vie (`speed`) e il prezzo rispetto al budget. Ho riportato `w_gain` a 1, il valore della specifica, e riscritto la prova 24: ora controlla che, finita la quota dell'anno, la via dell'impresa sparisca, senza dipendere dai pesi.

Un fatto in più dalla misura: senza budget P1 il prezzo pesa quasi nulla (0,005), perché il denaro disponibile è tutto il saldo sopra la riserva. Nel gioco il P1 c'è, quindi vale la riga del budget P1.

## Limiti dichiarati

- **Registro simulato.** Il registro è una disponibilità settimanale simulata, non la ricostruzione esatta della giornata giocata. La verifica a fine settimana usa `free_for`, che segue la routine, ma non sa cosa ha fatto davvero il giocatore o un NPC deviato da un evento.
- **Nel gioco le lezioni d'impresa non insegnano ancora.** `teach` segna le ore in `lessons.taught`; le trasforma in abilità solo `Lessons.study`, che nel gioco verrà chiamato da `_skills_week` al passo 4. Fino ad allora, a servizi accesi, una lezione occasionale viene pagata ma non insegna. A servizi spenti, cioè nella versione stabile, non cambia nulla.
- **Nessuno apre cicli nel gioco.** `Lessons.choose` e `Lessons.start` esistono e sono provati nel paese finto; chi li chiama nel gioco arriva al passo 4.
- **Nessuna lezione nei quattro paesi.** In 104 giorni non è partita nessuna lezione d'impresa, quindi i paesi non dimostrano il ciclo completo; lo farà la verifica del passo 4.
- **R2, R3, R4** del passo 2 restano come dichiarati.

## Gate finale

Controlli rifatti dopo l'ultima modifica, che aggiunge ai due test sulle lezioni saltate il controllo delle ore prima del saldo (2,0) oltre a quello dopo (0,0):

- lezioni: 18 test su 18; suite completa: 610 su 610;
- prove A, B e C uguali alla corsa precedente;
- quattro paesi spenti: 9a0d8e12c541, 3c2223d6444e, 60cdc969b4a5, 83181ce6a52c, identici a `06e3c3d`;
- quattro paesi accesi: 51d9eb26158f, 2fdc9993aff4, 04c80dcf5760, cb59cc1c9378, salvataggi identici alla corsa precedente del passo 3, quindi con le sole differenze già spiegate sopra;
- nessun errore di script in nessuna delle otto corse;
- `w_gain` vale 1 in `capabilities.json`.
