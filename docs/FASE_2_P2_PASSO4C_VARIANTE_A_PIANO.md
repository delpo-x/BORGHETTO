# P2, passo 4C: correzione della variante A (piano)

Stato: approvato e integrato. La correzione è nel commit `91b4431`, sopra M1–M4 (`e2ca250`). Il passo 5 resta fermo.

## Da dove partiamo

La variante A ha cambiato il significato di `clienti` in `Lessons.demand_for`. Adesso una persona in attesa viene contata solo se la nuova impresa vale strettamente più di ogni sua alternativa: studiare da sola, un parente, ogni impresa esistente. Il criterio è lo stesso di `Lessons.choose`.

Sulle quattro simulazioni (4 paesi, stessi seed, 260 giorni) A ha dato questi risultati:

| | M1–M4 | M1–M4+A |
|---|---|---|
| Imprese fondate | 149 | 81 |
| Imprese senza nessuna sessione pagata | 63 | 2 |
| Cicli avviati | 477 | 453 |
| Sessioni pagate | 3292 | 3109 |
| Cicli completati | 363 | 344 |
| Clienti previsti alla fondazione | 204 | 98 |
| Persone che poi scelgono l'impresa | 129 | 124 |

La diagnosi in sola lettura (copia `m3t`, file `test_trace_A.gd`) ha trovato due problemi distinti. Questo piano li tratta separatamente.

1. **Doppia riduzione nel punteggio.** `Founder.learn_scores` calcola `clienti / (1 + serving)`. Con A, `clienti` ha già superato il confronto con le imprese concorrenti, e la divisione lo riduce una seconda volta per le stesse imprese.
   - Caso C2: un concorrente peggiore, 4 persone che sceglierebbero tutte la nuova impresa. Punteggio 2,0 invece di 4.
   - Caso C4: due concorrenti peggiori. Punteggio 1,33 invece di 4.
2. **Il test `test_saturation_halves` misura un pareggio, non la saturazione.** Il tutor esistente ha lo stesso livello del fondatore (80) e i due prezzi sono quasi uguali (1662 e 1648). Arrotondati a 4 decimali, i due valori coincidono: 0,7434. A richiede "strettamente più", quindi le 4 persone sono escluse e il test ottiene 0 invece di 2.

   L'esclusione è coerente con `choose`. A parità vince la prima impresa trovata, e la nuova sarebbe l'ultima del registro, perché `registry.gd` la aggiunge in coda con `append`. Il test però non verifica più quello che dice il suo nome.

## 1. Tre grandezze distinte

Il piano separa tre cose che oggi si sovrappongono.

- **Domanda potenziale.** Persone in attesa per la competenza, ancora entro il periodo di osservazione (`look_weeks`). Devono essere:
  - non della famiglia del fondatore;
  - di livello inferiore al suo;
  - in grado di pagare il prezzo (`affordable`);
  - in grado di incontrarsi col fondatore (`can_meet`).

  È il `clienti` di M1–M4.
- **Domanda contendibile.** Le persone della domanda potenziale per cui la nuova impresa vale strettamente più di ogni alternativa di `ways`. È il `clienti` di A.
- **Punteggio di fondazione.** Il numero che `learn_scores` passa a `pick` e, attraverso `share`, al reddito atteso di `Career.decide`. Con A deve usare la domanda contendibile senza ridurla di nuovo per le stesse imprese concorrenti.

### Modifica proposta

1. **`demand_for` restituisce entrambe le domande.** La forma diventa `{people, clients, won, price}`:
   - `clients` torna a essere la domanda potenziale, con lo stesso significato di M1–M4;
   - `won` è la domanda contendibile;
   - senza `reg`, `won` vale `clients`.

   Così `test_json_round_trip` e gli altri test che leggono `clients` mantengono il loro significato.
2. **`learn_scores` sceglie in base al registro.**
   - Con `reg` usa `won`, senza divisore. La concorrenza è già nel confronto persona per persona.
   - Senza `reg` (il percorso di M1–M4) resta `clients / (1 + serving)`. Nessuna variazione.
3. **Nessun altro cambiamento.** Niente coefficienti nuovi, niente soglie, niente modifiche a `pick`, `Career.decide`, `share` o al limite `fo["full"]`.
4. **Registro di diagnostica.** Il registro F4C della copia strumentata registra `clients`, `won` e `serving` al momento della fondazione, prima che l'impresa esista. Il registro corretto è quello già usato per `p2j` e `p3j`.

### Cosa verificare prima di dire che il divisore basta

Togliere il divisore è la correzione minima, ma tre situazioni potrebbero richiedere altro. Il piano le misura prima di decidere.

- **Più imprese.** Con A ogni persona viene confrontata con tutte le imprese esistenti. Va verificato che il risultato non cambi con l'ordine del registro, salvo i pareggi, che seguono `choose`.
- **Capacità limitata del fondatore.** `demand_for` controlla l'orario di ogni persona da sola (`can_meet` con `founder_room`), non quante persone il fondatore può seguire insieme. Senza divisore il punteggio può superare quello che il fondatore riesce a servire.
  - Il codice ha già un tetto sulle ore: `expected` usa `minf(share * 3.0, fo["full"])`.
  - La simulazione deve contare le fondazioni in cui `won` supera le persone servibili, cioè `founder_room / hours_week`.
  - Se il tetto esistente non basta, si propone un passo successivo con un limite derivato dalle ore, non un coefficiente.
- **Clienti che cambiano scelta nel tempo.** `demand_for` fotografa la situazione al momento della fondazione. Dopo, un'impresa migliore può riempirsi, oppure possono arrivare persone nuove.

  Questo non va corretto nel punteggio. Va misurato separatamente, come già fatto per A: delle 124 persone che hanno scelto l'impresa, 18 sono arrivate dopo la fondazione (misurato). Le altre 106 erano già in attesa alla fondazione, contro 98 contate: la differenza di 8 è misurata, ma il motivo non è stato verificato caso per caso. L'ipotesi è che si tratti di persone escluse alla fondazione (pareggio, impresa migliore, orari) e passate alla nuova impresa dopo un cambiamento, per esempio quando l'impresa migliore si è riempita. Le 18 arrivate dopo restano domanda tardiva. Non sono un errore della previsione.

## 2. Nuovi test di saturazione

`test_saturation_halves` non va corretto cambiando il valore atteso da 2 a 0. Va sostituito da test indipendenti, ognuno su un solo fenomeno. Lo scenario comune è quello del tracciamento: fondatore a 80, quattro persone a 20 in attesa, bilanci sufficienti, registro degli orari attivo.

| Test | Concorrenza | Cosa verifica |
|---|---|---|
| `test_a_weaker_rival_is_won` | Un'impresa con tutor a 40 | `won` = 4 e punteggio 4, non diviso per 2 |
| `test_a_tie_follows_choose` | Un'impresa equivalente, stesso livello e stesso prezzo arrotondato | `won` = 0, e `choose` sceglie davvero l'impresa esistente: lo verifica il test, non si assume |
| `test_a_better_rival_keeps_them` | Un'impresa con tutor a 95 | `won` = 0, `clients` = 4 |
| `test_a_two_rivals_no_double_cut` | Due imprese con tutor a 40 e 50 | `won` = 4 e punteggio 4, non 1,33 |
| `test_a_full_rival_frees_them` | Un'impresa migliore senza ore libere per il tutor | `ways` non la offre e `won` = 4. Con le ore libere `won` torna a 0 |
| `test_no_reg_keeps_old_score` | Un'impresa equivalente, senza `reg` | Il percorso M1–M4 dà ancora 2 (4 diviso 2) |

Note sui test:

- **Pareggio.** Il test deve costruire un pareggio esplicito, cioè stesso livello e stesso valore dopo l'arrotondamento, e verificarlo come condizione iniziale. Così non dipende per caso da due prezzi quasi uguali.
- **Capacità esaurita.** Le ore del tutor vanno occupate col registro degli orari (D-180), non simulate a parte.
- **Il test vecchio.** `test_saturation_halves` viene rimosso solo quando i nuovi test sono stati aggiunti e passano. Il suo caso ricade in `test_no_reg_keeps_old_score` e `test_a_tie_follows_choose`.
- **Test 16 della variante A.** Va aggiornato per leggere `won` invece di `clients`. Lo scenario resta lo stesso.

### Mutazioni negative

Dopo la correzione, ciascuna di queste modifiche deve far fallire almeno un test:

1. il divisore rimesso nel percorso con `reg`;
2. `won` sostituito da `clients` in `learn_scores`;
3. `>` sostituito da `>=` nel confronto di A;
4. il filtro di A rimosso;
5. il divisore tolto anche dal percorso senza `reg`.

## 3. Verifica obbligatoria

Le copie restano separate e immutate:

- `m2` / `m2j`: M1–M4;
- `m3` / `m3j`: M1–M4+A attuale;
- una nuova copia `m4` / `m4j`: M1–M4+A corretta.

Niente viene sovrascritto, e `p2on` resta il riferimento.

1. Suite completa. Deve essere uguale a quella di A, salvo i test di saturazione sostituiti, i nuovi test e il test 16.
2. Impronte con i servizi spenti, 104 giorni: devono restare identiche alla baseline (`9a0d8e12c541`, `3c2223d6444e`, `60cdc969b4a5`, `83181ce6a52c`).
3. Simulazioni con i servizi accesi, 4 paesi, stessi seed, 260 giorni, nelle cartelle nuove `p4on` e `p4j`. Le impronte di `p4on` e `p4j` devono coincidere.
4. Confronto a tre colonne: M1–M4, A attuale, A corretta.
   - Imprese fondate.
   - Imprese senza incassi.
   - Imprese scelte ma senza incasso.
   - Clienti previsti alla fondazione (`clients` e `won`) e persone che poi scelgono l'impresa, divise fra già in attesa e arrivate dopo.
   - Scarto medio fra previsti e scelte.
   - Cicli avviati e completati, e sessioni pagate.
   - Interruzioni per causa: `no_money`, `tutor_time`, `no_time`, `gone`.
   - Distribuzione dei clienti per impresa: mediana, 90° percentile, massimo e quota del 10% delle imprese con più clienti.
   - Fondazioni in cui `won` supera le persone che il fondatore può servire.

### Criterio di accettazione

La correzione è accettabile solo se valgono tutte queste condizioni.

- Le imprese senza incassi restano vicine al valore di A (2 su 81). Una risalita verso i 63 di M1–M4 la respinge.
- Lo scarto fra domanda contendibile e persone già in attesa che scelgono l'impresa non peggiora rispetto ad A. La domanda arrivata dopo si valuta a parte.
- Le imprese in più che si fondano trovano clienti. Più imprese o più cicli, da soli, non contano come miglioramento.
- Le impronte con i servizi spenti restano identiche e i test restano verdi.

Se la correzione ricrea imprese senza clienti, si torna alla diagnosi. Il primo sospettato è la capacità del fondatore, non il divisore.

## Precisazioni approvate

Queste tre precisazioni prevalgono sul testo sopra dove i due non concordano.

### P1. Il valore 2 è un riferimento, non un obiettivo

Le 2 imprese senza incassi di A attuale sono un valore osservato. La correzione cambia quali fondatori partono, quindi quel numero può spostarsi di qualche unità senza che sia un difetto. La correzione è accettabile se:

- migliora la corrispondenza fra previsione e scelte effettive;
- non ricrea in modo sistematico imprese prive di clienti;
- non peggiora sensibilmente le imprese senza incassi rispetto ad A attuale;
- non riduce artificialmente cicli e sessioni pagate.

Questi punti sostituiscono il primo criterio di accettazione della sezione 3.

### P2. Definizione esatta di `won`

`won` conta solo le persone della domanda potenziale per cui valgono tutte queste condizioni:

- **Scelta.** La nuova impresa vale strettamente più di ogni alternativa restituita da `ways`, con la stessa logica di `choose`. A parità vince l'impresa che esiste già, perché la nuova verrebbe aggiunta in coda al registro.
- **Momento.** Prezzo e disponibilità sono valutati al momento della fondazione: prezzo con `quote_at` e le ore di un fondatore, budget della famiglia, settimana di `Hours.next_open`.
- **Ore del fondatore.** Il fondatore dispone delle ore secondo i limiti già esistenti: `can_meet` con `founder_room`.
- **Concorrenti utilizzabili.** Un'impresa concorrente conta solo se è davvero utilizzabile, cioè se compare in `ways`. Per comparire deve:
  - essere aperta;
  - avere un tutor migliore della persona;
  - avere un prezzo valido con `capacity_peek`;
  - avere un prezzo che la famiglia può permettersi;
  - poter incontrare la persona, con le ore residue del tutor (`hours_left_peek`).

  Un concorrente senza capacità residua non toglie clienti alla nuova impresa. Lo verifica `test_a_full_rival_frees_them`.

Con il registro presente, il punteggio è `won` e basta: nessuna seconda riduzione attraverso `serving`.

### P3. Previsione e capacità produttiva sono separate

Il tetto `minf(share * 3.0, fo["full"])` non viene toccato. Si verifica soltanto, e solo con i dati della simulazione.

Il registro F4C della copia strumentata aggiunge, per ogni impresa al momento della fondazione:

- `won` e `clients`;
- `serving`;
- le ore settimanali disponibili al fondatore (`founder_room / port.weeks()`, cioè le ore che la nuova impresa gli concede in una settimana);
- le ore necessarie, cioè `won` per `hours_week` delle lezioni.

Dai registri delle sessioni il rapporto ricava, per ogni impresa:

- i clienti effettivamente acquisiti, cioè le persone che hanno pagato almeno una sessione;
- i clienti rimasti senza servizio per mancanza di capacità. Sono le persone fra quelle contate in `won` che non sono diventate clienti e risultano fermate per orari (`tutor_time` o `no_time`) o hanno trovato l'impresa senza ore (`firm_time`).

Dal confronto fra ore necessarie e ore disponibili si capisce se il punteggio corretto è anche sostenibile. L'obiettivo resta avere previsioni più accurate, non più imprese.

## Fuori da questo piano

- D-180 e i 2 stop `tutor_time` residui.
- `career.gd`, `skills.gd`, `skills.json`, D-179, D-181a e P1.
- Il calcolo per le idee che non sono lezioni, che usa ancora `asks / (1 + served)`.
- Commit, merge, pubblicazione e il passo 5.
