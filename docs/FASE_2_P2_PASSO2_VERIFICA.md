# P2, passo 2: verifica del registro delle ore (9 dicembre 2026)

Verifica del passo 2 del piano in `FASE_2_P2_PROPOSTA.md`, secondo il piano approvato (R1-R9). Riferimenti: baseline del passo 0 (`06e3c3d`) per i paesi a servizi spenti, passo 1 (`12d84dd`) per la suite e per i paesi a servizi accesi. Dati in `tools/enterprise_eval/baseline/p2_step2`.

## File

| File | Che cosa |
|---|---|
| `scripts/enterprise/hours.gd` (nuovo) | Il registro: settimane di calendario, monte ore per voce, fasce orarie, prenotazioni atomiche, collocazione fissa di fase 1 e arte |
| `scripts/enterprise/port.gd` | `date()`, `p1_hours()`, `art_hours()`; `free_for` riceve una data di calendario |
| `scripts/world/services_port.gd` | Le stesse cose sul paese vero |
| `tests/support/fake_town.gd` | Le stesse cose sul paese di prova; un test può segnare una persona fuori casa (`out`) |
| `scripts/enterprise/stock.gd` | `VERSION` da 2 a 3 |
| `scripts/enterprise/services.gd` | A ogni avanzamento porta la versione a 3 e apre le settimane del tratto |
| `scripts/enterprise/crew.gd` | La capacità D-180 si legge dal registro quando c'è (`_room`), altrimenti come prima |
| `tests/unit/test_hours.gd` (nuovo) | 13 test |
| `tests/unit/test_proof_b.gd` | Test di equivalenza R6 |
| `tools/enterprise_eval/baseline/p2_step2/save_check.js` (nuovo) | Confronto dei salvataggi secondo R9 |

Non toccati: `founder.gd`, `products.gd`, `soak.gd`, D-179, D-181a, `_skills_week`, `npc_where`. Nessuna lezione vera, nessun ciclo, nessun gruppo nel gioco: il registro è chiamato solo da D-180 per leggere la capacità e dai test.

## Il registro

- **Settimane.** `port.day()` conta i giorni giocati, e un giorno giocato vale `weeks()` settimane. Il registro usa quindi le date di calendario (`Calendar.date_of`): una settimana sono 7 date a partire dalla prima del tratto. Con un passo di 14 giorni si aprono due settimane, ciascuna una volta sola (prova 21). Le settimane finite vengono tolte.
- **Monte ore.** Per persona: `busy` (lavoro, scuola e fase 1, come li dà `port.busy`), `p1` (la parte di fase 1), `art`, `lessons`, `firm:<id>`.
- **Tre letture.** `firm_room` è la capacità di D-180 con la formula di sempre: esclude l'impresa che chiede, l'arte e le lezioni. `total_room` conta tutto. `can` guarda la routine e le fasce già prese.
- **Fasce.** 8-13, 13-15, 15-19, 19-23. Una prenotazione sta dentro una fascia; un impegno per persona e fascia. `book` controlla tutti, poi scrive tutti; se uno non può, il registro resta identico (prova 17). Un insegnante di gruppo conta una volta. `close` porta una prenotazione a `done`, `cancelled` o `missed`; annullare restituisce ore e fascia.
- **Fase 1 e arte.** Collocate alla prima lettura della persona: prima la fase 1, poi l'arte, sere dal lunedì alla domenica (fino a 4 ore), poi le fasce di giorno di sabato e domenica. Ciò che non trova posto va in `unplaced` e resta nel monte ore.
- **Migrazione.** Un salvataggio con `work.v` 2 riceve un registro vuoto al primo avanzamento e passa a 3. A servizi spenti `work` non esiste e non nasce niente.

## Risultati

**Suite:** 591 test, 591 superati, 0 falliti (577 del passo 1 più 14 nuovi).

**Prove A, B e C:** identiche riga per riga a `p2_step1/tests.txt`. Le sole righe in più sono le stampe del nuovo test di equivalenza, che rifà B e C con e senza registro: sono uguali alle originali.

**Equivalenza D-180 (R6).** Prove B e C, 26 settimane, con e senza registro. Prima di ogni settimana, per ogni impresa e ogni membro, le ore rimaste coincidono (242 confronti, tolleranza 0). Dopo ogni settimana lo stato delle imprese è identico: assunzioni, ordini accettati e rifiutati con il motivo, ore usate, esiti, pagamenti. Il test fallisce se la capacità del registro viene alterata di 4 ore (verificato, poi ripristinato). Un test unitario copre i casi costruiti: due imprese, fase 1, ore già usate, due settimane per tratto, arte e una lezione che D-180 non conta.

**Quattro paesi, 104 risvegli.** 0 errori, 0 problemi, denaro conservato.

| Paese | Spenti, baseline `06e3c3d` | Spenti, passo 2 |
|---|---|---|
| 1 | 9a0d8e12c541 | 9a0d8e12c541 |
| 2 | 3c2223d6444e | 3c2223d6444e |
| 3 | 60cdc969b4a5 | 60cdc969b4a5 |
| 4 | 83181ce6a52c | 83181ce6a52c |

A servizi accesi l'impronta di `soak.gd` cambia per forza, perché include `enterprise.work` dove ora c'è il registro (R9): 51d9eb26158f, 198e53a9fb91, 88c94ec773ff, cb59cc1c9378. Il confronto vale sui salvataggi finali, con `save_check.js` contro il passo 1:

| Paese | Spenti | Accesi |
|---|---|---|
| 1-4 | Uguali; solo decimali di `clock_minutes` | Uguali; solo `work.hours` nuovo, `work.v` 2→3, decimali di `clock_minutes` |

Nessun'altra differenza in nessun paese. Il controllo è stato provato in negativo: un minuto intero di differenza e due paesi diversi vengono rifiutati.

## Limiti dichiarati

- **R2.** D-180 non ha orari: le ore delle imprese stanno solo nel monte ore, non nelle fasce. Il registro non può garantire che una lezione non cada in un'ora di lavoro d'impresa.
- **R3.** D-180 resta aggregata per tratto: con un passo di 14 giorni la capacità vale per le due settimane insieme (`× weeks()`), e il registro la legge dalla prima settimana del tratto.
- **R4.** `founder.gd` e `products.gd` usano ancora `48 − busy` e ignorano le altre imprese: difetto preesistente, non toccato.
- **Data e giorno.** `free_for` ora riceve una data di calendario e considera festiva la domenica (`date % 7 == 6`), mentre il gioco decide i festivi per giorno giocato. Con un passo di 14 giorni le due cose non coincidono. Nessun chiamante esiste ancora nel gioco; la scelta va confermata prima del passo 3.

## Stato

Niente commit, niente merge. Il passo 3 non è iniziato.
