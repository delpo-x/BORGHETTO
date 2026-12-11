# B2: rapporto

Data: 11 dicembre 2026. Stato: **implementato, in attesa di revisione**. Nessun commit, merge o pubblicazione.

## 1. Perimetro

| File | Modifica | Autorizzazione |
|---|---|---|
| `scripts/enterprise/evenings.gd` | `why_not`, `done`, `settle`, `cancel` con la data; campo `on` nella prenotazione | B2 |
| `scripts/world/artists.gd` | prenotazione, ricontrollo, esecuzione, D13 nei due ordini, pubblico | B2 |
| `scripts/world/enterprise_desk.gd` | `Evenings.settle` prima del controllo sull'economia (A3) | B2, seconda autorizzazione |
| `scripts/world/art_desk.gd` | parametro facoltativo `also` in `drop_in` | B2, seconda autorizzazione |
| `tests/unit/test_evenings.gd` | 17 test nuovi; E2 adeguato al campo `on` | B2 |

Non toccati: `hours.gd`, `crew.gd`, `art.gd`, `art.json`, `services_port.gd`, `fake_town.gd`, D-179, D-181a, la cartografia. Gli altri 6 file di B0/B4a hanno un diff identico alla patch di B4a (verificato con `cmp`).

## 2. Cosa fa B2

**Prenotazione** (`artists._book_firms`, solo con i servizi accesi):
- per ogni impresa che offre spettacolo, `Evenings.performers` con un filtro `ok` che chiama `why_not` ed esclude il giocatore;
- per ogni performer idoneo senza una serata già in attesa, `propose` e poi `book`, con `like = tips.like` (D5) e `cap = hours_cap`.

**Esecuzione** (`artists._play_firms`, nel giorno della serata):
- le serate di oggi in ordine di id;
- ricontrollo D14: `why_not` più la presenza (`npc_where` a casa alle 19:00); se fallisce, `cancel` con il motivo nel log;
- la prima serata del giorno è quella vista (`estate["gig"]` con la chiave `booking`); a fine serata `_settle` la segna `done`, oppure `cancelled` se il performer non c'è;
- le altre si eseguono subito, come le personali non viste, e diventano `done`.

**Pubblico** (sezione 3.4): `drop_in` di oggi più il criterio `also`. Ci sono:
- chi è al corrente: legame diretto con il performer o con un membro, la sua famiglia, oppure chi passa dal bar fra le 8 e le 19;
- chi può pagare il biglietto (`Lessons.affordable` sul budget della famiglia);
- chi non ha una lezione quella sera.

Una serata d'impresa al giorno per spettatore (`audience[data]`). Il pubblico d'impresa è passato come `there` alle serate personali della stessa data.

**D13:**
- **Regola 1:** chi ha una serata d'impresa `booked` o `done` oggi non entra nelle serate personali di oggi (`busy_on`).
- **Regola 2:** `may_book` non conferma una serata d'impresa per oggi a chi ha già suonato oggi; nell'ordine attuale le prenotazioni precedono le serate personali.
- Una serata `cancelled` non blocca.

**Chiusura** (`Evenings.settle`, in `enterprise_desk._services_week` prima del controllo sull'economia): le serate ancora `booked` di una settimana finita diventano `missed`; si cancella il pubblico di quelle settimane; nessun pagamento.

## 3. Scelte da approvare

1. **Le ore dell'impresa dopo il giorno della prenotazione.** `Manager.week` azzera ogni settimana `used`, le ore usate dall'impresa. Restituire 1,5 ore in un giorno successivo le toglierebbe alla settimana nuova: sarebbe un doppio rilascio. Per questo `cancel` e `missed` restituiscono le ore dell'impresa solo nel giorno in cui la serata è stata prenotata (campo `on`). Negli altri giorni restituiscono la fascia del registro; le ore dell'impresa sono già tornate con l'azzeramento. Test: `test_b2_cancel_later_day`, `test_b2_settle_missed`.
2. **Quando si suona.** `artists.week` gira una volta a settimana e il registro apre la settimana successiva. Una serata prenotata per il giorno 0 si suona alla chiamata seguente; le serate degli altri giorni diventano `missed` a fine settimana. Nel gioco quindi si suonano solo le serate del primo giorno della settimana aperta.
3. **Una serata in attesa per performer.** Un performer con una serata `booked` non ne riceve un'altra. Il documento non fissava una frequenza: questa è la più prudente.
4. **La presenza al ricontrollo:** `npc_where(p, 19:00) == casa`, cioè non trattenuto, non in ospedale, non a un funerale. Alla serata vista vale il controllo di oggi in `_settle`, cioè la presenza al bar.
5. **La lezione dello spettatore:** si controlla la chiave della fascia serale nel suo registro, non tutto `Hours.can`. Il resto di `can` è la routine, che `drop_in` controlla già.
6. **`Lessons.budget`** con il catalogo dei prodotti acceso pulisce le spese più vecchie di un anno nella famiglia: è la stessa scrittura che fanno già lezioni e prodotti.

## 4. Limiti dichiarati

- **Il giocatore** può essere membro di un'impresa, ma non suona serate d'impresa: è escluso nel chiamante (`who != PLAYER_ID`), senza un motivo in `why_not`. La sua musica resta quella di oggi (`art_desk`). Test: `test_b2_book_from_artists`.
- **Le abilità diverse da `music`** sono rifiutate con `no_rule` (D8).
- **`--check-only` sui file di `scripts/world/`** non funziona da solo: non trova l'autoload `Log` nemmeno su un file non toccato come `services_port.gd`. I tre file si caricano senza errori nella suite completa (0 errori di script).

## 5. Test

- **`test_evenings`:** 33 su 33, di cui 16 di B1 e 17 nuovi di B2.
- **`test_art`:** 7 su 7. Il comportamento predefinito di `drop_in` non cambia.
- **Suite completa:** 692 su 692, 0 errori di script. Uscita in `b2/suite.txt`.
- **Prove A, B e C:** superate dentro la suite.
- **`--check-only`:** `evenings.gd` e `test_evenings.gd` danno exit 0. Per i file di `scripts/world/` vedi il limite in §4.

Test nuovi e cosa coprono:

| Test | Copre |
|---|---|
| `test_b2_why_not_each_reason`, `_order`, `_pure` | i 9 motivi presi uno per uno, la precedenza, nessuna scrittura (D12, test isolati) |
| `test_b2_settle_missed` | E28: una serata `booked` diventa `missed` a settimana finita; fascia libera, nessun pagamento, idempotente; la serata `cancelled` resta tale; il pubblico delle settimane finite viene cancellato; un giorno passato in una settimana ancora aperta resta `booked` |
| `test_b2_settle_keeps_today_and_later` | le serate di oggi e dei giorni dopo non diventano `missed`; un registro senza serate non cambia |
| `test_b2_settle_from_the_desk_without_economy` | A3: `enterprise_desk` chiude la serata anche senza economia, una volta sola |
| `test_b2_done_once` | stato terminale: dopo `done` niente `cancel`, niente secondo `done`, niente `missed` |
| `test_b2_cancel_later_day` | E6b e niente doppio rilascio: ore restituite una sola volta, fascia restituita, secondo `cancel` rifiutato |
| `test_b2_recheck_cancels` | D14: performer malato la sera stessa; la serata è annullata, ore e fascia restituite una sola volta, nessun pagamento; il giorno torna libero |
| `test_b2_recheck_dead_or_away` | D14: performer morto o fuori casa |
| `test_b2_book_from_artists` | prenotazione dal mondo; il giocatore resta escluso; un membro senza i requisiti non viene prenotato; una sola serata in attesa per performer |
| `test_b2_d13_personal_first` | D13 regola 2 (E7m): nessuna scrittura su registro, serate e ore; il giorno dopo si può prenotare |
| `test_b2_d13_firm_first` | D13 regola 1 (E7h, E7i, E7n): serata d'impresa `booked` o `done` blocca oggi; il giorno dopo è libero; una serata `cancelled` non blocca |
| `test_b2_play_seen` | serata vista dalle 19:00 alle 20:30; pubblico annotato; segnata `done` una sola volta |
| `test_b2_one_evening_a_day_each` | E20: ogni spettatore va a una sola serata per data |
| `test_b2_aware` | E23: criteri 1, 2 e 3 in positivo e in negativo |
| `test_b2_audience` | E9 (chi può pagare), lezione serale, `drop_in` predefinito identico, il criterio toglie solo chi esclude |

Test modificato di B1: `test_e2_book_all_or_nothing` confronta la serata registrata campo per campo. Ora si aspetta anche `"on": 0`, la data della prenotazione. È l'unico test esistente cambiato.

Test senza scenario integrato: E8, E11 e E25 non hanno ancora un mondo intero con un'impresa di musica. Il loro comportamento è coperto dai test sopra (`why_not` e ricontrollo, D13, `settle`), ma non c'è un test che li riproduca come scenario completo. Lo dichiaro come limite.

## 6. Impronte

In corso al momento del push (12 esecuzioni, OFF 104, ON 104 e ON 260, semi 1–4). Il confronto con i riferimenti di B4a sarà aggiunto con un commit successivo. Finché non c'è, questa verifica è da considerare **non eseguita**.



## 7. Stato Git

Ramo `wip/p5-b2`, creato da `fase2/servizi` a `12b66d6`, con un unico commit WIP che contiene B0, B4a, B1 e B2, nessuno dei quali committato prima. B2 è ancora da revisionare. Esclusi i 3 file `art_ref/*.png.import`. `main` e `358ddb4` non sono stati toccati. Nessun merge e nessuna PR.
