# P5 B1: preparazione

**11 dicembre 2026.** Base: `fase2/servizi` a `12b66d6`, con B0 e B4a nell'albero di lavoro e senza commit.

Fonti:
- `P5_PIANO_TECNICO.md` rev. 4: sezioni 1, 4, 5 (B1), 6 e 7;
- `P5A_PROPOSTA_TECNICA.md` rev. 3: sezioni 3.1, 3.2 e 3.5;
- `P5_TRIAGE_AMBIGUITA.md`: A10 e A13;
- il codice attuale.

Questo documento non modifica codice. B1 parte solo con conferma esplicita.

**Aggiornamento dell'11 dicembre 2026:** registrate le decisioni sulle proposte (sezione 0); risolto il punto `entertain` (sezione 3b); aggiunta la discrepanza D7. L'implementazione di B1 resta non autorizzata.

## 0. Decisioni del committente

| Punto | Decisione | Condizioni |
|---|---|---|
| P1, commit di B0 e B4a | Non approvato ora | Nessun commit senza un'autorizzazione separata. Prima si controllano contenuto, file inclusi, segreti e identità Git. La preparazione di B1 non si blocca |
| D1, fascia serale | Approvato con condizioni | Controllo puntuale 19:00-20:30 con `Hours.person` e `Hours.can` su una copia della settimana. Il test deve dimostrare che lo stato originale non cambia e che non si accettano intervalli fuori fascia |
| D2, ore dell'impresa | Approvato | `Crew.book` e `Crew.unbook`, come le lezioni. Prenotazione e rilascio simmetrici, senza doppio conteggio |
| D3, `total_room ≥ 1,5` | Approvato | Si tiene: è un requisito esplicito della specifica, anche se più severo del controllo delle lezioni |
| D4, idoneità del performer | Approvato con condizioni | B1 espone solo il punto d'ingresso per il filtro del chiamante. B2 applica i controlli su malattia, lutto e attrezzo e li ripete all'ora della serata. B1 non anticipa logiche di B2 |
| D5, prezzo | Approvato | `tips.like` come argomento. Formula deterministica, prezzo fissato alla prenotazione, nessun generatore casuale e nessuna lettura nascosta di `art.json` |
| D7, abilità `entertain` e livello del performer | Approvato per B1 | B1 riconosce l'impresa dal servizio `need == "leisure"` con passo `entertain`, verifica che il performer sia membro, adulto e vivo, e passa al chiamante le abilità dichiarate dal servizio. B2 decide l'idoneità effettiva (livello, strumento, corrispondenza delle competenze, malattia, lutto, attrezzo) e la ricontrolla all'ora della serata. Il collegamento fra le abilità `entertain` e le competenze e gli strumenti del performer va definito prima di implementare B2, non in B1 |

## 1. Prerequisiti

| Prerequisito | Stato |
|---|---|
| B0 chiuso | Sì |
| B4a chiuso: `enterprise.v` 4, `evenings` vuoto, copia `pre-serate` | Sì |
| Riferimento B4a delle impronte accese | Sì: 104 giorni `6c3df9a8727c` `7fa3ae288499` `efd5ad095114` `165e062aa61c`; 260 giorni `3e732ec00154` `6563e76bbdd4` `84461d61c3c4` `154e64c717e8` |
| Impronte spente | Sì: `9a0d8e12c541` `3c2223d6444e` `60cdc969b4a5` `83181ce6a52c` |
| Verifica di `slot_only` (A13) | Fatta in questo documento, sezione 3 |
| B0 e B4a in commit separati | **No**: vedi la decisione P1 nella sezione 6 |

## 2. Punti d'ingresso nel codice

B1 crea un modulo puro che il gioco non chiama ancora. Da B2 lo chiamerà `artists.week`. Per questo, in B1, le impronte devono restare identiche.

| Serve a B1 | Dove si trova | Uso |
|---|---|---|
| Fasce del registro | `hours.gd:17` | `SLOTS`: la fascia 19-23 è `[1140, 1380]`, indice 3 (`EVENING`) |
| Proposta in sola lettura | `hours.gd:79` | `find_peek` copia la settimana e chiama `find` |
| Controllo di una fascia | `hours.gd:187` | `can(wk, who, day, from, to, port)` |
| Ore residue totali | `hours.gd:168` | `total_room`: scrive il carico tramite `person` |
| Prenotazione tutto o niente | `hours.gd:222` | `book`, con `b.slot_only` facoltativo |
| Annullamento | `hours.gd:254` | `close(s, id, "cancelled")` |
| Capacità dell'impresa | `crew.gd:36` | `hours_left_peek`, sola lettura |
| Ore usate dall'impresa | `crew.gd:104` e `:111` | `book` e `unbook` sul campo `used` dell'impresa |
| Membri dell'impresa | `crew.gd:11` e `:15` | `members` e `ids` |
| Servizi dell'impresa | `registry.gd:286` | `services_of`: i passi `{"do": "entertain", "skill": …}` |
| Persona | `port.gd:49` | `person(id)`: id, conto ed età; vuoto se morta o turista |
| Livello di abilità | `port.gd:62` | `skill(who, id)` |
| CPI | `port.gd:22` | `cpi()` |
| Mancia «like» | `data/definitions/social/art.json` | `tips.like` = 80; `bar_min` = 20 |

## 3. Verifica di `slot_only` (A13)

Regola delle lezioni, letta nel codice:

1. **Chi è in `slot_only`.** È il tutor di una lezione d'impresa (`way == "firm"`) e nessun altro (`lessons.gd:505-510`).
2. **Alla prenotazione.** `Hours.book` controlla la fascia (`can`) per tutti. Salta `total_room` per chi è in `slot_only` e non aggiunge le sue ore al carico. Per il tutor scrive solo la fascia (`hours.gd:229` e `:241`).
3. **Le ore del tutor.** Si contano sull'impresa con `Crew.book(s, fid, tutor, ore)`, nel campo `used` (`lessons.gd:515`). Il controllo che la capacità basti si fa prima, con `Crew.hours_left` (`lessons.gd:480` e `:493`).
4. **All'annullamento o alla mancata lezione.** `Hours.close` libera la fascia; le ore si restituiscono con `Crew.unbook` (`lessons.gd:607-610`).

Confronto con la specifica (sezione 3.2): «le ore entrano nel carico dell'impresa come per una lezione, con `slot_only` per chi le ha già date all'impresa». **Coincide**, se si applica al performer, che è sempre membro dell'impresa (sezione 3.1). La regola completa include però `Crew.book` e `Crew.unbook`, che il piano non nomina: vedi D2.

Non c'è motivo per fermarsi, ma servono le decisioni D1-D4.

## 3b. La capacità `entertain`: come la rappresenta il sistema

Non serve una dichiarazione nuova: esiste già un meccanismo, ed è lo stesso con cui le lezioni riconoscono un'impresa che insegna.

**Dove è dichiarata.**
1. **Il compito.** `capabilities.json:96`: `"entertain": {"label": "spettacolo", "params": {"skill": "skill"}, "hours": 2}`. È un passo che un servizio può contenere, con un'abilità come parametro.
2. **Il bisogno.** `capabilities.json:143`: `"leisure": {"effect": "amused", "piece": "none"}`.
3. **Le abilità ammesse per fondare.** `capabilities.json:217` (`founding.entertain`): `creativity`, `sport`, `culture`, `literature`, `stage`, `communication`, `music`.
4. **L'impresa.** Il servizio è salvato nel registro delle imprese:
   - una definizione `{"title": "Intrattenimento", "need": "leisure", "steps": [{"do": "travel", "to": "client"}, {"do": "entertain", "skill": sk}]}`, nata in `founder.gd:35-36`;
   - viene registrata con `Registry.open_service` (`registry.gd:261-279`), che salva i servizi nella tabella `services` e mette i compiti (`entertain`) nella professione dell'impresa.

**Come si legge.**
- `Registry.services_of(reg, f)` (`registry.gd:286`) restituisce le definizioni dei servizi dell'impresa.
- Le lezioni riconoscono un'impresa che insegna così (`lessons.gd:120-121` e `:311-312`): un servizio con `need == "learn"` e un passo `do == "teach"` con quella abilità.
- Per le serate la regola corrispondente è: un servizio con `need == "leisure"` e un passo `do == "entertain"`, con la sua abilità. Nessun campo nuovo.

**Come si valida.**
- `Compiler.check` (`compiler.gd:121` e `:148-149`) accetta il passo `entertain` e verifica che un servizio `leisure` abbia l'effetto `amused`.
- `founder.gd:41` propone solo le idee che passano il controllo (`status == "ready"`).
- `Orders` esegue il passo (`orders.gd:353`), ma solo come spettacolo a ordine per un cliente: un modello diverso, che per le serate resta inutilizzato (specifica, sezione 1).

**Un'impresa senza la capacità.** Nessun servizio con un passo `entertain`: non organizza serate. `performers` restituisce una lista vuota e `propose` e `book` non trovano niente. Lo verifica un test.

**Imprese create durante la partita.** Sì: la capacità passa da `founder` → `Registry.open_service`, cioè dallo stesso percorso di ogni impresa nata in partita. Nel gioco vero, però, l'idea «Intrattenimento» nasce solo se c'è domanda di svago, e oggi non c'è (specifica, fatto 2 e L6). Le serate d'impresa nel gioco vero restano quindi attese a zero; nei test l'impresa si crea con il paese di prova, come per la prova A.

**D7. Abilità dell'impresa e livello del performer non combaciano direttamente.**
- Il passo `entertain` porta un'abilità generica, per esempio `music` o `stage`.
- La serata di D-176 controlla invece il livello con `Art.playing(skills, p, strumento)` (`artists.gd:87`): un valore composto da strumento, musica e creatività (`art.json`, `play`), confrontato con `bar_min` (20).
- La porta non espone né `playing` né lo strumento della persona.
- Proposta:
  - B1 riconosce l'impresa che organizza: aperta, con un passo `entertain`;
  - B1 riconosce il performer: membro dell'impresa, vivo e adulto secondo `port.person`;
  - B1 passa al filtro del chiamante `ok(who, skills)` le abilità `entertain` dell'impresa;
  - in B2 il filtro decide strumento, `playing ≥ bar_min`, malattia, lutto e attrezzo, con le regole di oggi.

  Così B1 non anticipa logiche di B2 e non inventa una corrispondenza fra abilità e strumento.
- **Da decidere:** quale corrispondenza usare in B2 fra l'abilità `entertain` dell'impresa (per esempio `music`) e lo strumento del performer. La specifica (sezione 3.1) dice «`entertain` per l'abilità artistica del performer» e non la definisce. B1 non ne ha bisogno, ma va fissata prima di B2.

## 4. File

| File | B1 |
|---|---|
| `scripts/enterprise/evenings.gd` | Nuovo e puro: vede il mondo solo dalla porta |
| `tests/unit/test_evenings.gd` | Nuovo |

Non si toccano: `hours.gd`, `lessons.gd`, `services.gd`, `crew.gd`, `stock.gd`, `registry.gd` e gli altri file della sezione 6 del piano. Se servisse, ci si ferma.

## 5. Sequenza operativa proposta

1. **`evenings.gd`, costanti.** `FROM = 1140`, `TO = 1230`, `MINUTES = 90`, `HOURS = 1.5`, `SLOT = Hours.EVENING`.
2. **`performers(reg, s, fid, port, ok)`.**
   - L'impresa deve essere aperta e avere almeno un servizio con `need == "leisure"` e un passo `entertain` (sezione 3b). Altrimenti la lista è vuota.
   - Membri dell'impresa (`Crew.ids`) vivi e adulti (`port.person`) per cui `ok(who, skills)` è vero, dove `skills` sono le abilità dei passi `entertain` (D4, D7).
   - Livello, strumento, malattia, lutto e attrezzo li decide il filtro: niente di questo in B1.
3. **`propose(reg, s, fid, who, cap, port)`.** Sola lettura. Restituisce `{day, from, to}` oppure `{}`:
   - `total_room(who) ≥ 1,5` (D3);
   - `Crew.hours_left_peek` del performer ≥ 1,5;
   - prima sera libera della settimana aperta, dalle 19:00 per 90 minuti, con `slot_only` (D1).
4. **`book(s, fid, who, at, like, cap, port)`.**
   - ripete i controlli;
   - chiama `Hours.book` con `{what: "evening", of: fid, day, from: 1140, to: 1230, hours: {who: 1.5}, slot_only: [who]}`;
   - se riesce: `Crew.book(s, fid, who, 1.5)` (D2);
   - calcola il prezzo una volta: `round(like × cpi / 10) × 10`, senza tiro casuale (A10);
   - scrive `evenings.booked[id] = {firm, who, day, ticket}`;
   - restituisce l'id, oppure `""` senza aver scritto nulla.
5. **`cancel(s, id)`.** `Hours.close(id, "cancelled")`; se riesce, `Crew.unbook` e la voce in `booked` passa a `cancelled`. Nessun denaro.
6. **Test** (sezione 7), poi check-only, suite completa, impronte spente e accese, prove A, B e C.
7. **Rapporto e stop.** Nessun commit.

## 6. Discrepanze fra piano e codice, da decidere prima di B1

**P1. B0 e B4a non hanno ancora un commit.** Il piano dice: «ogni blocco è un commit separato, dopo approvazione». Se B1 parte sull'albero attuale, il diff di B1 si mescola con quello di B0 e B4a.
- Proposta: due commit, uno per B0 e uno per B4a, prima di B1, solo con la tua approvazione e dopo il controllo di segreti ed email.
- In alternativa: B1 parte com'è, e il diff di B1 lo isolo per confronto.

**D1. `Hours.find` cerca in tutte le fasce, non solo in quella serale.** `find` scorre i giorni e, per ogni giorno, le quattro fasce dalle 8 alle 23. Con 90 minuti liberi la mattina restituirebbe una fascia mattutina. Non ha un parametro per limitare la fascia, e `hours.gd` non si può toccare.
- Proposta: `propose` costruisce la stessa copia temporanea della settimana che fa `find_peek` (`hours.gd:79-87`). Su quella copia chiama `Hours.person`, che piazza le ore d'arte e di P1 fisse, poi `Hours.can(…, day, 1140, 1230)` per i giorni da 0 a 6. Il risultato è lo stesso di `find` limitato alla fascia 3, sempre in sola lettura.
- Il piano dice «`find_peek` nella fascia 19-23»: questa è un'applicazione del piano, non un cambiamento. Il passaggio va però approvato.

**D2. `Crew.book` e `Crew.unbook`.** Il piano elenca `Hours.book` e `cancel`, non le ore dell'impresa. La regola delle lezioni, a cui A13 rimanda, le usa.
- Proposta: `book` chiama `Crew.book` e `cancel` chiama `Crew.unbook`, come le lezioni. Senza, le ore della serata non peserebbero sulla capacità dell'impresa, contro la sezione 3.2 della specifica.

**D3. `total_room ≥ 1,5` insieme a `slot_only`.** Per il tutor, le lezioni non controllano `total_room`: basta la capacità dell'impresa. La specifica (sezione 3.2) e il test E4 chiedono invece `total_room ≥ 1,5` per il performer.
- Con `slot_only`, le ore della serata sono già dentro le ore date all'impresa. Il controllo chiede quindi 1,5 ore libere in più, ed è più severo delle lezioni.
- Proposta: tenerlo, perché è un requisito approvato (E4). Lo segnalo come differenza voluta rispetto alle lezioni.

**D4. La porta non sa di malattia, lutto e attrezzo.** `port.gd` dà età, conto e abilità, ma non malattia, lutto o attrezzo (sezione 3.1 della specifica). Aggiungerli toccherebbe la porta, che non è un file di B1 (`services_port.gd` è in B2).
- Proposta: `performers` riceve un filtro `ok: Callable`, che in B2 passerà `artists.gd` con i controlli di oggi. In B1 lo provano i test, con un filtro finto.
- Il controllo all'ora della serata resta in B2 (E6b, A11).

**D5. Il prezzo.** `tips.like` sta in `art.json`, che il modulo puro non legge. Proposta: il valore entra come argomento `like` di `book`. La formula è nel modulo, e E21a la verifica con valori noti.

**D6. Note senza decisione.**
- `Hours.book` registra sempre `item = "lessons"` nella prenotazione (`hours.gd:232`). Con `slot_only` non aggiunge ore al carico, quindi per la serata è innocuo. Resta scritto nel record.
- `Lessons.settle` chiude solo `what == "lesson"` (`lessons.gd:534`), quindi non tocca le serate. La chiusura delle serate scadute arriva in B2 con `Evenings.settle`.
- In B1 il gioco non chiama `Evenings`, quindi nessuna prenotazione di serata nasce nelle corse.

## 7. Test di B1 (piano, sezione 7)

| Test | Cosa verifica |
|---|---|
| E1 | `propose` non scrive niente: JSON di stato e registro identici. La proposta sta nella fascia 19-23, inizia alle 19:00 e dura 90 minuti; con la mattina libera non propone la mattina (D1) |
| E2 | Prenotazione tutto o niente: se il performer non è libero, nessuna scrittura (registro, `used`, `evenings`). Se riesce, tutti i campi: `what = "evening"`, `of`, `day`, `from = 1140`, `to = 1230`, `hours`, più `slot_only` |
| E3 | Le ore d'arte fisse occupano la sera: la serata va in un'altra sera, oppure non si propone |
| E4 | `total_room < 1,5`: nessuna proposta, anche se `48 − busy` basterebbe |
| E5 | Serata e lezione nella stessa fascia della stessa persona: la seconda prenotazione fallisce |
| E6 | `cancel`: fascia e ore (registro e `used`) tornano come prima; nessuna riga di denaro; un secondo `cancel` non restituisce di nuovo |
| E21a | Prezzo = `round(like × cpi / 10) × 10` con valori noti (per esempio CPI 1,0, 1,13 e 2,37); salvato nella prenotazione |
| E22 | Una lezione già prenotata nella fascia 19-23 non viene spostata né annullata; la serata va in un'altra sera, o non si propone |
| E26 (parte di B1) | Prezzo calcolato una sola volta e senza tiro casuale: stesso risultato a parità di ingressi, nessuna chiamata al generatore casuale |

Condizioni delle decisioni sui test:
- **E1 (D1):** il JSON dello stato originale è identico prima e dopo `propose`. Non si accettano intervalli fuori fascia: con la mattina o il pomeriggio liberi e la sera occupata, nessuna proposta; mai un `from` diverso da 1140 né un `to` diverso da 1230.
- **E6 (D2):** dopo `book` e `cancel`, `used` dell'impresa torna esattamente al valore di partenza. Un secondo `cancel` non cambia niente: nessun doppio conteggio.
- **E21a ed E26 (D5):** prezzo con `like` passato come argomento. Lo stesso calcolo dà lo stesso risultato; nessuna lettura di `art.json` dentro `evenings.gd` (controllo testuale sul file, come `test_engine_names_no_catalogue_or_trade`).

Test in più proposti, nei limiti di B1:
- `performers`: impresa senza servizio `entertain` → vuota; impresa chiusa → vuota; esclusi non membri, morti e minorenni; il filtro riceve le abilità `entertain` dell'impresa e il suo «no» esclude;
- `Crew.book` e `unbook` simmetrici (D2).

## 8. Criteri di chiusura di B1 (piano, sezione 5)

- Suite verde, con i test nuovi; check-only pulito su `evenings.gd` e `test_evenings.gd`.
- Impronte spente identiche (104 giorni, 4 seed).
- Impronte accese identiche al riferimento B4a (104 e 260 giorni, 4 seed).
- Prove A, B e C identiche; nella prova C non compaiono nomi di mestieri.
- Mutazioni su `evenings.gd`, almeno su fascia, `slot_only`, `Crew.book` e formula del prezzo: tutte intercettate.
- Diff limitato ai due file nuovi.

## 9. Decisioni

Prese (sezione 0): P1 rinviata; D1-D5 approvate, D1 e D4 con condizioni; D7 approvato per B1.

Ancora aperte:
1. **Prima di B2:** collegamento fra le abilità `entertain` dell'impresa e le competenze e gli strumenti del performer.
2. **Autorizzazione all'implementazione di B1.**
