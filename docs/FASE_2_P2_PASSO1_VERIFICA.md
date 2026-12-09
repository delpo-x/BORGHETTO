# P2, passo 1: verifica della porta tecnica (9 dicembre 2026)

Verifica del passo 1 del piano d'implementazione in `FASE_2_P2_PROPOSTA.md` (specifica congelata al commit `5e04ef9`). Il riferimento è la baseline del passo 0, commit `06e3c3d`, cartella `tools/enterprise_eval/baseline/p2_step0`. La specifica è stata modificata solo nel criterio di accettazione del passo 1, con l'autorizzazione del committente del 9 dicembre 2026 annotata nel testo (vedi «Correzione: fonte dell'ordine `teach`»).

## Controllo preliminare

- Branch `fase2/servizi`, ultimo commit `5e04ef9`.
- Le uniche modifiche già presenti erano tre file `.import` di `art_ref`, estranei al passo 1. Sono rimasti come erano: non sono stati inclusi, cancellati o sovrascritti.

## File modificati

| File | Che cosa | Perché |
|---|---|---|
| `scripts/enterprise/port.gd` | `learn` riceve la fonte, `source` (predefinita `work`); nuovi `free_for` e `liking`, con risposte da mondo vuoto | Definisce ciò che la porta offre alle lezioni |
| `scripts/world/services_port.gd` | Le stesse tre cose sul paese vero | Adattatore del gioco |
| `tests/support/fake_town.gd` | Le stesse tre cose sul paese di prova; `learned` registra ogni chiamata con la sua fonte | Adattatore dei test |
| `tests/unit/test_port_p2.gd` (nuovo) | 5 test dei metodi nuovi | Fuori dai tre file indicati, ma serve a provare i metodi nuovi; non tocca altro |

Nessun altro file è cambiato: niente codice di gioco, dati, salvataggi, configurazioni, D-179 o D-181a.

## Modifiche tecniche

1. **Fonte dell'apprendimento.** `port.learn(who, id, hours, by, source = "work")`. Il paese vero passa la fonte a `Skills.learn` invece della costante `"work"`. Valgono le fonti di `skills.json`, compresi `mentor` e `course`. Tutti i chiamanti di oggi (`orders.gd` e `products.gd`) non passano la fonte, quindi restano su `work`.
2. **Ore libere.** `free_for(who, day, from, to)` dice se una persona è a casa, secondo la routine (`world.routine_where`), per tutto l'intervallo. Il controllo si fa ogni mezz'ora dall'inizio e sull'ultimo minuto prima della fine, non solo all'inizio. Il giocatore non è mai libero per il paese. Nel paese di prova chi lavora a tempo pieno è fuori nei feriali dalle 8 alle 13 e dalle 15 alle 19, chi lavora a metà tempo solo dalle 8 alle 13, e di notte nessuno è libero.
3. **Simpatia.** `liking(who, other)`, da -100 a 100, legge il calore dei legami (`links`) come fa `art_desk.warmth`; verso il giocatore usa `relations`. Nel paese di prova è fissata dal seme ed è uguale nei due versi.

Il nome `free_for` sostituisce `free` del piano perché `free()` è già un metodo di `Object` in Godot.

Il passo 1 non chiama ancora questi metodi da nessuna parte nel gioco. Non c'è registro delle ore, nessuna prenotazione, nessun ciclo, nessun gruppo, e `_skills_week`, `artists.gd` e `drop_in` non sono toccati.

## Test

- Suite completa: **577 test, 577 superati, 0 falliti** (572 della baseline più i 5 nuovi).
- Tra i 5 nuovi c'è anche il caso della prova 26: un abitante a casa alle 7 ma al lavoro dalle 8 non è libero dalle 7 alle 9.

**Prove A, B e C**, confrontate riga per riga con `p2_step0/tests.txt`:

| Prova | Risultato |
|---|---|
| A | Identica: ordini pagati 119, nessuna chiusura, esiti invariati voce per voce |
| B | Identica: dieci imprese, pagati, clienti persi ed esiti invariati |
| C | Identica a B, come nella baseline |

Anche tutte le altre righe stampate dalla suite sono uguali, compreso «tentativi extra su 200 semi: 3».

La specifica prevedeva che al passo 1 la prova A potesse cambiare nelle voci delle lezioni, per il passaggio della fonte da `work` a `mentor`. Non è cambiata: l'ordine `teach` sta in `orders.gd`, fuori dal perimetro autorizzato, e chiama ancora `port.learn` senza fonte. Il passaggio a `mentor` e a `course` avverrà al passo 3, quando `teach` viene riscritto. Vedi i problemi residui.

## Impronte dei quattro paesi

104 risvegli per paese, eseguiti con `runA.sh` come nella baseline. Le due serie sono state fatte una dopo l'altra, senza altri lavori in corso.

| Paese | Spenti, baseline | Spenti, passo 1 | Accesi, baseline | Accesi, passo 1 |
|---|---|---|---|---|
| 1 | 9a0d8e12c541 | 9a0d8e12c541 | 83b36df400dd | 83b36df400dd |
| 2 | 3c2223d6444e | 3c2223d6444e | 8dcd74613a9d | 8dcd74613a9d |
| 3 | 60cdc969b4a5 | 60cdc969b4a5 | 91aee7561da5 | 91aee7561da5 |
| 4 | 83181ce6a52c | 83181ce6a52c | 49c2f6cccdef | 49c2f6cccdef |

Tutte e otto le impronte coincidono. In tutti i paesi: 0 errori, 0 problemi, denaro conservato a ogni risveglio. Anche le dimensioni dei salvataggi sono uguali.

**Confronto dei file di salvataggio, campo per campo.**
- Gli hash dei file `world.json` sono diversi da quelli scritti in `saves_off.json` e `saves_on.json` della baseline.
- In tutti gli otto casi l'unico campo diverso è `clock_minutes`, e solo nella parte frazionaria: per esempio 150180,1616 contro 150180,1545. Il minuto intero è lo stesso.
- La stessa differenza c'è anche tra la baseline e una sua ripetizione, fatta al passo 0 con lo stesso codice (150180,1616 contro 150180,1698). Quindi non nasce dal passo 1: è il tempo reale dei fotogrammi che `soak.gd` aspetta dopo l'ultimo risveglio.
- Tutto il resto del salvataggio è identico: saldi, persone, abilità, imprese, prodotti, artisti.

L'hash del file intero non serve quindi come impronta. L'impronta di `soak.gd` è quella da usare, ed è identica. Va corretto il README della baseline, che non lo dice.

## Servizi spenti

Con i servizi spenti non cambia niente: le impronte e tutti i campi del salvataggio, a parte la frazione dell'orologio, sono identici alla baseline. Nel salvataggio non c'è nessun campo nuovo. Non poteva essercene: il passo 1 non scrive stato e non è ancora chiamato da nessun punto del gioco.

## Tempi

Mediana dei risvegli:
- servizi spenti: 1,95-2,08 s;
- servizi accesi: 1,82-1,89 s.

Questa volta le due serie sono state fatte una dopo l'altra, sulla macchina libera. I picchi sono più alti di quelli della baseline (fino a 11 s). Una sola esecuzione non basta per dire se è un effetto della macchina o del codice, e il passo 1 non aggiunge nessun calcolo al gioco. Non va letto come una regressione.

## Passo 2

Non è stato iniziato: niente registro delle ore, prenotazioni, cicli, gruppi o lezioni.

## Problemi residui

1. Risolto: vedi «Correzione: fonte dell'ordine `teach`».
2. Risolto: il README della baseline ora lo spiega.
3. **`free_for` usa solo la routine.** Non conta le attività serali di fase 1 né le ore d'arte. Secondo la specifica, quelle entrano nel registro delle ore al passo 2.

## Correzione: fonte dell'ordine `teach` (autorizzata il 9 dicembre 2026)

Questa correzione risolve la discrepanza con il criterio di accettazione del passo 1. Il committente ha autorizzato quattro modifiche, e nessun'altra.

- **`scripts/enterprise/orders.gd`, riga 331.** L'ordine `teach` chiama `port.learn(..., lv, "mentor")`. Oggi ogni ordine `teach` ha una sola persona, quindi la lezione è sempre individuale e `mentor` è la fonte giusta. `course` arriverà con le sessioni di gruppo, al passo 3.
- **`tests/unit/test_proof_b.gd`.** Se le imprese hanno dato lezioni (esito `learn:firm`), il test controlla che `town.learned` contenga lezioni con fonte `mentor`, ciascuna di `lesson_gain` ore. Il controllo sta nella prova B e non nella A, perché la prova A non ha imprese che insegnano: nei suoi esiti le lezioni compaiono solo come `learn:none`.
- **Criterio del passo 1** nella specifica: cambia la fonte, non gli esiti.
- **README della baseline**: impronta di `soak.gd` e decimali di `clock_minutes`.

### Risultati

| Verifica | Risultato |
|---|---|
| Suite completa | 577 test, 577 superati |
| Fonte `mentor` | 85 lezioni con fonte `mentor` sia nella prova B sia nella C, tutte di 3 ore |
| Il controllo scatta davvero | Con la riga tolta temporaneamente, B e C falliscono («lezioni con fonte mentor: 0»). La riga è stata poi rimessa |
| Prove A, B e C | Tutto l'output identico alla baseline, a parte la riga nuova con il conteggio |
| 4 paesi, servizi spenti | Impronte identiche: 9a0d8e12c541, 3c2223d6444e, 60cdc969b4a5, 83181ce6a52c |
| 4 paesi, servizi accesi | Impronte identiche: 83b36df400dd, 8dcd74613a9d, 91aee7561da5, 49c2f6cccdef |
| Salvataggi, campo per campo | In tutti gli 8 casi l'unica differenza è nei decimali di `clock_minutes` |
| Denaro | Conservato a ogni risveglio, 0 errori, 0 problemi |

**I paesi veri non dimostrano l'effetto.** Nei 4 paesi con i servizi accesi, nei salvataggi finali non c'è nessuna impresa che offre `teach` e nessun ordine `teach`: le imprese aperte sono 2, 3, 1 e 5, tutte di altri servizi. Le impronte accese sono identiche proprio perché la riga non viene mai eseguita. L'effetto della correzione è dimostrato solo nel paese di prova, dalla prova B e dal controllo con la riga tolta.

Gli ordini chiusi non lasciano traccia nei salvataggi. Quindi un'impresa che insegnava e ha chiuso prima della fine non si vede. Però, se fosse esistita, l'impronta accesa sarebbe cambiata, perché le abilità crescono in modo diverso con `mentor`. Le impronte identiche dicono che non è successo.
