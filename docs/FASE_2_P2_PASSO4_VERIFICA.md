# Fase 2, P2, passo 4: verifica (lezioni nel gioco vero)

9 dicembre 2026, su `fase2/servizi` dopo `87a8215`. Piano: `FASE_2_P2_PASSO4_PIANO.md`. Niente commit, niente merge.

## Cosa cambia

| File | Cosa |
|---|---|
| `scripts/enterprise/lessons.gd` | `close()` sostituisce `study()`: conta i giorni per settimana di calendario, studia ogni settimana una sola volta quando si chiude, con tetto `3 × giorni / 7`, una chiamata per fonte e settimana, e le fonti uguali unite al livello più basso. In `settle` le sessioni di una settimana già studiata diventano `cancelled_late`. `decide()` gestisce inizio, rinnovo (`renew_of`) e pausa fino al cambio d'anno. Il giocatore è escluso da `start`, `tutor` e `decide`. Ogni voce di `taught` ha la sua `week`. |
| `scripts/enterprise/orders.gd` | `teach` scrive la `week` |
| `scripts/enterprise/port.gd`, `scripts/world/services_port.gd` | `player()` |
| `scripts/world/enterprise_desk.gd` | `services_live()`, una lettura senza effetti; `skills_week()` |
| `scripts/world/world.gd` | `_skills_week`: a servizi accesi le scelte annuali vanno a `skills_week`; a servizi spenti le righe sono quelle di prima |
| `tests/unit/test_lessons_weeks.gd` (nuovo) | Test 1-13 del piano e decisioni A2 (14 test) |
| `tests/unit/test_lessons.gd`, `tests/support/*` | Prova 16 sulla nuova interfaccia; `player()` nel paese finto; `_study` del driver usa `close` |
| `tools/enterprise_eval/soak.gd` | Una riga `R lezioni` con cicli, sessioni e conti |

Non toccati: `skills.gd`, `skills.json`, D-179, D-181a, configurazione (`enterprise.services` resta falso).

## Due griglie di settimane

- **Settimana di studio** (tetto delle 3 ore): settimana di calendario da lunedì a domenica, `week_start(data) = data - data % 7` (data % 7 == 0 è lunedì). Il tetto si applica qui, una volta, quando la settimana è finita.
- **Settimana del registro delle ore** (prenotazioni e saldo): parte dalla data del tick e dura 7 giorni, senza allinearsi per forza al lunedì.
- Una sessione appartiene alla settimana di studio del suo giorno (inizio della settimana del registro + giorno della prenotazione). Se le due griglie non coincidono, le ore aspettano in `taught` finché la loro settimana di studio si chiude.
- Nei quattro paesi veri le griglie coincidono: tutte le 104 settimane studiate hanno avuto il tetto pieno di 3 ore (ore da solo = 3 × chiamate). Nel paese finto dei test il tick parte da 0, quindi coincidono anche lì.

## Esito

| Verifica | Risultato |
|---|---|
| Suite | 624 test, 624 superati (`baseline/p2_step4/tests.txt`) |
| A/B/C | Uscite identiche al passo 3, tranne una riga della prova B: lezioni mentor 82 chiamate e 114,56 ore, contro 85 e 118,78. Ora le ore contano per settimana di calendario; quelle dell'ultima settimana ancora aperta a fine prova non sono studiate, e la prima settimana dopo la nascita dello stato ha il tetto ridotto. |
| Mutazioni | Senza la regola `cancelled_late` falliscono 3 test; con `max` al posto di `min` sul livello fallisce il test 13 |
| 4 paesi spenti | Impronte 9a0d8e12c541, 3c2223d6444e, 60cdc969b4a5, 83181ce6a52c, identiche a `06e3c3d`. Livelli di abilità identici (`skills_digest.js` sui salvataggi finali contro `base0/off`): fdd9519801ca, 32ef4ff61094, 4c4976d5fb4a, 82f9e3a30cb5 |
| 4 paesi accesi, 104 giorni | 0 errori, 0 problemi, denaro conservato. Impronte d90c53bce3ad, 77c5dd5db473, 3713d97ad83b, 406da18aee76 |
| Tetto | `max_h` = 3 in tutti e quattro |
| Chiamate | Chiamate = ore da solo / 3 esatte (5990, 5346, 5675, 5292): una per persona e settimana |

Il primo giro a servizi accesi (`step4/on`, conservato) aveva 6-8 problemi per paese: i livelli scritti nel registro della formazione cambiavano di 0,001 dopo il caricamento. Ora sono arrotondati a 0,001. Il secondo giro (`step4b/on`) è pulito.

## Validazione e copertura

- **Ciclo completo delle lezioni** (scelta, prenotazione, saldo, studio, rinnovo, interruzione, arretrati, salvataggi): verificato **solo nel paese finto** dei test.
- **Paesi veri**: verificato il collegamento allo studio (ogni settimana chiusa una volta, tetto di 3 ore, una chiamata per fonte, servizi spenti identici). **Non** sono stati esercitati cicli né sessioni d'impresa.
- L'assenza di imprese che offrano `learn` è un limite della simulazione attuale, non un test superato del ciclo reale.

## Dati dei paesi accesi

| Paese | Cicli | Rinnovi | Sessioni | Ore di lezione | Ore da solo | Settimane |
|---|---|---|---|---|---|---|
| 1 | 0 | 0 | 0 | 0 | 17970 | 104 |
| 2 | 0 | 0 | 0 | 0 | 16038 | 104 |
| 3 | 0 | 0 | 0 | 0 | 17025 | 104 |
| 4 | 0 | 0 | 0 | 0 | 15876 | 104 |

**Nessun ciclo nei paesi veri.** Il meccanismo funziona: `decide` gira per chiunque abbia una scelta annuale. Però nessuna impresa dei quattro paesi offre un servizio `learn` con `teach`: i fondatori di oggi non ne creano. Quindi i cicli, i rinnovi e le sessioni fatte, mancate o annullate sono verificati solo nel paese finto (test 1-13 e A2), non in due anni di gioco. Per vederli nel gioco vero serve un'impresa che insegna: un fondatore che la proponga, o una prova come quella del laboratorio (`LAB`). È una scelta da fare, fuori da questo passo.

## Limiti dichiarati

- A servizi accesi lo stato `lessons` nasce al primo avanzamento, non al primo ciclo, perché servono `days` e `studied_to`.
- Con lo studio a settimana chiusa, la crescita da studio arriva a fine settimana. Con tratti da 7 giorni allineati non cambia nulla.
- Le ore del docente di una sessione annullata in ritardo si restituiscono con `Crew.unbook` sul monte ore della prenotazione: il manager lo azzera solo dentro `Services.week`, dopo il saldo.
