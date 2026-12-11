# P5, blocco B1: rapporto di chiusura

11 dicembre 2026. Branch `fase2/servizi`, HEAD `12b66d6`. Nessun commit, nessun merge, niente pubblicato.

## 1. Impronte: 12 su 12 identiche ai riferimenti

| Stato | Giorni | Seed | B1 | Riferimento | Esito | Errori di script | Problemi |
|---|---|---|---|---|---|---|---|
| spento | 104 | 1 | 9a0d8e12c541 | 9a0d8e12c541 (B0) | = | 0 | 0 |
| spento | 104 | 2 | 3c2223d6444e | 3c2223d6444e (B0) | = | 0 | 0 |
| spento | 104 | 3 | 60cdc969b4a5 | 60cdc969b4a5 (B0) | = | 0 | 0 |
| spento | 104 | 4 | 83181ce6a52c | 83181ce6a52c (B0) | = | 0 | 0 |
| acceso | 104 | 1 | 6c3df9a8727c | 6c3df9a8727c (B4a) | = | 0 | 0 |
| acceso | 104 | 2 | 7fa3ae288499 | 7fa3ae288499 (B4a) | = | 0 | 0 |
| acceso | 104 | 3 | efd5ad095114 | efd5ad095114 (B4a) | = | 0 | 0 |
| acceso | 104 | 4 | 165e062aa61c | 165e062aa61c (B4a) | = | 0 | 0 |
| acceso | 260 | 1 | 3e732ec00154 | 3e732ec00154 (B4a) | = | 0 | 0 |
| acceso | 260 | 2 | 6563e76bbdd4 | 6563e76bbdd4 (B4a) | = | 0 | 0 |
| acceso | 260 | 3 | 84461d61c3c4 | 84461d61c3c4 (B4a) | = | 0 | 0 |
| acceso | 260 | 4 | 154e64c717e8 | 154e64c717e8 (B4a) | = | 0 | 0 |

Le corse sono state lanciate con `b1_all.sh`, una dopo l'altra, con lo stesso `b0_run.sh` di B0 e B4a. I log e `times.csv` sono in `b1/`. Il risultato era quello atteso: in B1 nessuna parte del gioco chiama `Evenings`.

## 2. Diff

`B1_diff.patch` contiene il testo integrale dei due file nuovi:

| File | Righe | MD5 |
|---|---|---|
| `scripts/enterprise/evenings.gd` | 139 | 496c5f34c607eddf68964e91d57f3da6 |
| `tests/unit/test_evenings.gd` | 345 | e6c9a0dc284691e3af5d9c89b6f5d65a |

Non è stato modificato nessun altro file. Non sono stati creati file `.uid`.

### Rispetto delle decisioni D1-D7 in `evenings.gd`
- **D1, fascia serale.** `propose` e `book` lavorano solo fra `FROM` 1140 e `TO` 1230. Il controllo si fa su una copia temporanea della settimana (`_fits`), con `Hours.person` e `Hours.can`, come in `find_peek`. `book` rifiuta qualsiasi `at` con un orario diverso. Non chiama `Hours.find`.
- **D2, ore dell'impresa.** `book` chiama `Crew.book(fid, who, 1.5)` dopo `Hours.book`. `cancel` chiama `Crew.unbook` con le stesse ore, una sola volta.
- **D3.** `total_room` deve essere almeno 1,5 ore, controllato sulla copia della settimana.
- **D4.** `performers` riceve il filtro `ok` dal chiamante. In B1 non ci sono controlli su livello, strumento, malattia, lutto o attrezzatura.
- **D5.** Il prezzo è `ticket(like, port)`, cioè `roundi(like × cpi / 10) × 10`. `like` è un argomento. Il prezzo si calcola una volta, nella prenotazione. Nel file non ci sono letture di dati né numeri casuali: lo verifica E26 con un controllo sul testo.
- **D7.** `skills()` riconosce l'impresa da un servizio `need == "leisure"` con un passo `entertain`. Il performer deve essere membro, vivo e adulto. Il filtro riceve le abilità dichiarate.

### Nessuna scrittura durante i controlli preliminari
- `propose` lavora solo su copie. E1 lo verifica: il JSON di `reg` e `s` è identico prima e dopo, e il carico del performer non viene creato.
- `book` fa tutti i controlli su copie. Solo dopo, se passano, scrive davvero: `Hours.person` per piazzare l'arte fissa, come fa `find` per le lezioni, poi `Hours.book`, `Crew.book` e `evenings`.
- Se un controllo fallisce, lo stato resta identico. Lo verificano E1, E2, E4, i test sulle sere passate, l'impresa senza `entertain` e il registro spento.

### Simmetria fra prenotazione e annullamento
- Dopo `book` e `cancel`, `used` torna esattamente al valore iniziale, la fascia è libera, le ore tornano all'impresa (+1,5) e non si muove denaro (E6).
- Con due prenotazioni e due annullamenti si passa da 3,0 a 1,5 a 0,0 ore. Un terzo annullamento non cambia nulla (`test_crew_hours_symmetric`).

## 3. Stato Git

Il diff tracciato è identico a `b4a/B4A_diff_completo.patch`, verificato con `cmp`.

| Origine | File |
|---|---|
| **B1, nuovi e non tracciati** | `scripts/enterprise/evenings.gd`, `tests/unit/test_evenings.gd` |
| B0 e B4a, già presenti | `scripts/enterprise/services.gd`, `scripts/persistence/world_save.gd`, `scripts/world/enterprise_desk.gd`, `scripts/world/world.gd`, `tests/unit/test_proof_b.gd`, `tests/unit/test_registry.gd`, `tests/unit/test_services.gd` |
| `.import` da escludere | i 3 file `art_ref/body_master/calvo/altezze/body_f001_*.png.import` |

Nei due file nuovi non ci sono email, chiavi o segreti.

## 4. Suite, check-only e prove A, B e C

- **Suite:** 675 test, 675 superati (`suite.txt`). Prima di B1 erano 659: i 16 in più sono quelli di `test_evenings.gd`.
- **Prove A, B e C:** superate dentro la suite (`test_proof_a_mobile_lab_26_weeks`, `test_proof_b_ten_activities`, `test_proof_c_without_catalogues`). Il controllo sui nomi di mestiere della prova C non segnala niente.
- **Check-only:** exit 0 per `evenings.gd` e per `test_evenings.gd`.

## 5. Mutazioni su `evenings.gd`

| Mutazione | Esito |
|---|---|
| M1, fascia (FROM 480) | intercettata, 9 test |
| M2, `slot_only` tolto | intercettata |
| M3, `Crew.book` tolto | intercettata, 3 test |
| M4, formula del prezzo | intercettata |
| M5, controllo `total_room` tolto | intercettata |
| M6, `Crew.unbook` tolto | intercettata, 2 test |
| M7, controllo dello stato in `cancel` tolto | **equivalente** |
| M8, giorni passati in `propose` | intercettata (test aggiunto) |
| M8b, giorni passati in `book` | intercettata |
| M9, controllo dell'età tolto | intercettata |
| M10, condizione `need == "leisure"` tolta | intercettata (test aggiunto) |

Dopo ogni mutazione l'originale è stato ripristinato e verificato con MD5.

**Perché M7 è equivalente.** Il secondo `cancel` viene bloccato due volte:
- `cancel` controlla `state != "booked"` nelle serate;
- poi `Hours.close` rifiuta comunque una prenotazione già chiusa.

Togliendo il primo controllo, il comportamento non cambia. I test lo verificano: il secondo annullamento è rifiutato, lo stato non cambia, le ore tornano una sola volta e `used` non scende mai sotto zero (`test_e6_cancel_gives_back_once`, `test_crew_hours_symmetric`).

Per distinguere quale dei due controlli agisce servirebbe uno stato incoerente: una serata annullata nel registro delle serate ma ancora prenotata in quello delle ore. Questo stato non nasce in nessun percorso del gioco. Come deciso dal committente, non si aggiungono test artificiali.

## 6. Anomalie e note
- **Un test da correggere, non il codice.** Al primo giro E3 si aspettava che 4 ore d'arte occupassero una sola sera. Nel paese di prova però nessuno è fuori dopo le 22, quindi 4 ore occupano due sere: 3 la prima e 1 la seconda. Il test ora usa 3 ore. Il codice non è stato toccato.
- **Due mutazioni scoperte da test mancanti.** M8 (giorni passati) e M10 (`need`) non erano intercettate. Ho aggiunto due test: `test_no_evening_in_the_past` e `test_only_leisure_counts`.
- **`Hours.book` scrive sempre `item = "lessons"`** nel record della prenotazione. Con `slot_only` non aggiunge ore al carico, quindi per le serate è innocuo. È la nota D6 della preparazione.
- **Ancora aperto prima di B2:** il collegamento fra le abilità `entertain` e gli strumenti del performer.

## 7. Atomicità di `book`: dimostrazione accettata dal committente

`book` chiama `Hours.person` sulla settimana vera prima di `Hours.book`. Ci si è chiesti se `Hours.book` possa fallire dopo quella scrittura. Con `hours = {who: 1.5}` e `slot_only = [who]`, `Hours.book` ha solo due uscite con `""`:
- `people` vuoto: impossibile;
- `can(...)` falso.

`total_room` viene saltato. `can` dipende da tre cose:
- la fascia, sempre valida per 1140-1230;
- la chiave `day:3` in `wk.slots[who]`;
- `port.free_for`.

`_fits` ha già eseguito lo stesso `can` su una copia della settimana, preparata come la vera:
- se il carico esiste già, la copia contiene gli stessi `load` e `slots`;
- se non esiste, `_place_fixed` gira con gli stessi ingressi e produce le stesse chiavi. Cambiano solo gli id, che `can` non guarda.

Fra `_fits` e `Hours.book` non succede altro. Per questo, nel flusso sincrono normale, non c'è un percorso in cui `Hours.person` scrive e `Hours.book` fallisce. Il ramo `if id == ""` è una protezione difensiva.

Anche nel caso ipotetico, `person` scriverebbe solo ciò che la settimana crea comunque alla prima lettura. È lo stesso schema delle lezioni: `find` chiama `person` per il tutor in `slot_only` prima di `Hours.book`.

Limite dichiarato: è una dimostrazione di coerenza del flusso normale. Non è una garanzia contro stati malformati o modifiche concorrenti, che stanno fuori dal perimetro di B1.

## 8. Esito

B1 è stato chiuso formalmente dal committente l'11 dicembre 2026, senza correzioni al codice. M7 è accettata come mutazione equivalente. La serata che resta `booked` dopo lo scarto della settimana è affidata a B2 (`settle`).

Stato: B0, B4a e B1 chiusi. B2 non autorizzato. Nessun commit, merge o pubblicazione. Il commit `358ddb4` su `main` resta separato da `fase2/servizi`. La cartografia resta fuori dal repository.
