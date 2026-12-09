# Fase 2, P2, passo 4b: verifica (domanda di lezioni)

9 dicembre 2026, su `fase2/servizi` dopo `32dca31`. Piano: `FASE_2_P2_PASSO4B_PIANO.md`. Niente commit, niente merge.

## Cosa cambia

| File | Cosa |
|---|---|
| `scripts/enterprise/orders.gd` | `quote` e `cost` diventano involucri di `quote_at` e `cost_at`, che ricevono livelli, coda e ore. Stessa matematica, stesso ordine. |
| `scripts/enterprise/lessons.gd` | `affordable()` (la regola di pagabilità, ora comune). `ways`/`choose` contano, a parte, familiari, imprese valide e imprese troppo care. `decide` registra o toglie la voce in `wish`. Nuove `wish_note`, `wish_drop`, `wish_prune`, `serving`, `demand_for`. Il ciclo nasce con `by` e `from` arrotondati a 0,001. |
| `scripts/enterprise/founder.gd` | `learn_scores()`; `pick` e la quota attesa usano la domanda per abilità quando `lessons.wish` esiste, altrimenti `asks` come prima |
| `scripts/world/enterprise_desk.gd` | `skills_week` chiama `wish_prune` ogni settimana, anche a economia vuota |
| `tools/enterprise_eval/soak.gd` | Riga `R domanda lezioni`: richieste per abilità e motivo, imprese di lezioni, scelte dei fondatori |
| `tests/unit/test_lessons_wish.gd`, `tests/support/quote_ref.gd` (nuovi) | 15 test; copia congelata di `quote`/`cost` di `32dca31` |
| `tests/support/fake_town.gd` | `cpi_value`, per provare i prezzi a un altro livello di inflazione |

Non toccati: `career.gd`, `skills.gd`, `skills.json`, `products.gd` (P1), `world.gd`, D-179, D-181a, configurazione (`enterprise.services` resta falso).

## `servite(k)`, come corretto

`Lessons.serving` conta un'impresa solo se è un'offerta utilizzabile adesso: aperta, presente nel lavoro, che insegna `k`, con un docente adulto e con posto in coda (`Orders.quote` con `Crew.capacity` diverso da -1). Restano fuori i due filtri che dipendono dal singolo allievo (docente più bravo e prezzo nel budget), che valgono già per ogni persona in `wish`. Un'impresa nata nella stessa settimana entra da sola, senza un conteggio a parte.

## Esito

| Verifica | Risultato |
|---|---|
| Suite | 639 test, 639 superati (624 di prima + 15 nuovi) |
| `quote_at` | Uguale alla copia congelata su oltre 2000 casi (prezzo, ore, attesa e causa del rifiuto): tutti i servizi delle idee e della prova B, `cpi` 1,0 e 1,37, livelli 0-100 (soglia 20 compresa), code 0-200 ore, ore settimanali 0-40, oggetti con e senza materiali, casi -1 compresi. Il test controlla anche che il `cpi` 1,37 cambi davvero i prezzi. Mutazione di controllo (pressione minima da 0,85 a 0,86): il test fallisce. |
| A/B/C | Uscita della suite identica byte per byte a `32dca31`, salvo il totale dei test |
| 4 paesi spenti | Impronte 9a0d8e12c541, 3c2223d6444e, 60cdc969b4a5, 83181ce6a52c e livelli di abilità fdd9519801ca, 32ef4ff61094, 4c4976d5fb4a, 82f9e3a30cb5: identici a `06e3c3d` |
| 4 paesi accesi, 104 giorni (`step4d`) | 0 errori, 0 problemi, denaro controllato a ogni giorno. `max_h` = 3 in tutti. Impronte 6e73894a0e5d, b13fd5bba3e1, 25f1840fed9d, 3f6a2ad3719b (cambiano, come previsto) |

**Un difetto trovato e corretto.** Il primo giro a servizi accesi (`step4c`, conservato) aveva 3, 3, 0 e 2 problemi: il livello del docente (`by`) e quello di partenza (`from`) di un ciclo cambiavano di 0,001 dopo il caricamento. È lo stesso difetto corretto al passo 4 per il registro, in un punto che finora nessun ciclo vero aveva toccato. Ora si arrotondano alla nascita del ciclo. Suite e A/B/C restano identiche; il secondo giro (`step4d`) è pulito.

## Dati dei paesi accesi

| Paese | Imprese di lezioni aperte | Scelte dei fondatori con «Lezioni» (ultime 300) | Cicli | Rinnovi | Sessioni fatte / mancate | Ore di lezione | Richieste a fine prova |
|---|---|---|---|---|---|---|---|
| 1 | 9 | 27 part-time, 1 a tempo pieno, 8 restano | 79 | 41 | 423 / 11 | 846 | 8, tutte no_offer |
| 2 | 3 | 20 part-time | 36 | 15 | 184 / 4 | 368 | 7 (1 no_money) |
| 3 | 6 | 26 part-time, 7 restano | 43 | 25 | 241 / 3 | 482 | 17, tutte no_offer |
| 4 | 5 | 26 part-time, 4 restano | 49 | 23 | 250 / 4 | 500 | 12, tutte no_offer |

Cicli chiusi per motivo, paese 1: 42 completi, 23 per mancanza di soldi, 8 per mancanza di tempo dell'allievo, 1 del docente. Negli altri paesi le proporzioni sono simili.

**La catena completa ora gira nel gioco vero:** richiesta non soddisfatta, aspirante più bravo con un prezzo pagabile, decisione di `Career.decide`, impresa, cicli, sessioni, ore nello studio settimanale con il tetto di 3. Le richieste a fine prova sono poche e sparse (abilità diverse, 1-4 persone ciascuna): restano quelle per cui nessuno è abbastanza bravo o nessun aspirante ha deciso di aprire.

## Limiti dichiarati

- Quasi tutte le imprese di lezioni nascono a tempo parziale (12 ore). La stima del prezzo usa proprio quelle ore; per chi apre a tempo pieno il prezzo vero sarà un po' più basso della stima, quindi la stima resta prudente.
- Le chiamate di studio non sono più ore da solo / 3, perché ora ci sono le lezioni. Il controllo «una chiamata per fonte e settimana» resta coperto dai test del passo 4.
- 23 cicli su 79 nel paese 1 si fermano per mancanza di soldi: la verifica dei soldi è per un tratto di settimane, non per tutto il ciclo. È il comportamento del passo 3, non cambiato qui; va valutato a parte.
