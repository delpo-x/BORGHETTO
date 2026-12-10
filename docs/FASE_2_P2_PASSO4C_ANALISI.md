# Fase 2, P2 passo 4C: affidabilità della domanda e sostenibilità dei cicli (analisi)

9 dicembre 2026. Documento di analisi, non di implementazione. Nessuna modifica al codice è autorizzata finché le due verifiche non sono concluse.

**Esito (10 dicembre 2026):** le correzioni che ne sono seguite sono nel repository. Le ore delle lezioni (M1–M4) sono in `e2ca250`, la domanda contendibile (variante A corretta) in `91b4431`. Vedi `FASE_2_P2_PASSO4C_INTEGRAZIONE_PIANO.md`.

## Punto di partenza

- La baseline è il commit `2b28007` (passo 4b). Non si tocca: niente merge, niente pubblicazione.
- Il passo 5 resta fermo fino alla fine di questa verifica.
- Fuori discussione: D-179, D-181a, `career.gd`, `skills.gd`, `skills.json`, P1.
- I dati vengono da `FASE_2_P2_OSSERVAZIONE_LEZIONI.md`: 4 paesi, 5 anni. 66 cicli su 379 interrotti per soldi (17%); 97 imprese di lezioni su 169 senza alcun incasso (57%).
- Obiettivo: le imprese devono nascere quando hanno una ragionevole possibilità di trovare clienti, e i clienti devono iniziare percorsi coerenti con quello che possono spendere. Non si vuole far sopravvivere le imprese, e una vita breve resta un esito accettabile in un borgo.
- Nessun coefficiente correttivo o probabilità artificiale finché non si sa quale parte della decisione produce la sovrastima.

## Revisione tecnica (solo lettura)

### A. Perché un cliente previsto non sceglie l'impresa

Il fondatore conta i clienti con `Lessons.demand_for`. Una persona conta se:

- è nella lista d'attesa (`wish`);
- non è in famiglia con l'aspirante docente;
- ha un livello più basso del suo;
- può pagare una sessione al prezzo previsto (`affordable`).

Quando l'impresa apre, la stessa persona sceglie con `Lessons.choose`. Questa funzione prende la strada con il valore più alto:

`valore = guadagno − prezzo / budget + 0,3 × fiducia/100 + 0,2 × risultati/10`

Le strade sono tre:

- **Da solo:** guadagno = 0,5 × (1 − livello / 60), prezzo 0.
- **Impresa:** guadagno = 1,0 × (1 − livello / livello del docente), meno prezzo / budget.
- **Famiglia:** gratis, se c'è un parente adatto.

Due conseguenze:

1. **Fiducia e risultati non spiegano il calo.** Valgono zero anche per lo studio da solo, quindi un'impresa nuova parte alla pari. Correggo quanto avevo scritto nell'osservazione.
2. **Ciò che manca a `demand_for` è il confronto con lo studio da solo.** Basta che il docente sia sopra l'allievo, anche di poco. Un esempio con un allievo a 25:
   - da solo: 0,5 × (1 − 25/60) = 0,292;
   - docente a 40: l'impresa vale 0,375 prima del prezzo, cioè 0,175-0,298 con un budget di 5-13 sessioni. Vince solo se il budget copre più di 12 sessioni;
   - docente a 60: l'impresa vale 0,583 prima del prezzo, cioè 0,383-0,506 con 5-13 sessioni. Vince già quando il budget copre poco più di 3 sessioni.

   L'ipotesi da verificare è quindi questa: molte imprese nascono con un docente troppo vicino al livello dei clienti, oppure per clienti con poco budget, per cui il loro valore resta sotto quello dello studio da solo.

Ci sono altre cause possibili, da misurare e non da presumere:

- il prezzo reale di `quote` diverso da quello previsto da `quote_at`, per la coda o le ore effettive;
- un concorrente o un parente apparso nel frattempo;
- la persona già uscita dalla lista per pausa, rinuncia, cambio di abilità o scadenza.

### B. Perché il budget finisce dentro il ciclo

- `affordable` controlla `prezzo × weeks()`, e con le impostazioni normali `weeks()` vale 1: all'inizio si verifica una sola sessione su otto.
- Il budget (`Products.budget`) è condiviso con gli acquisti di P1 ed è il minimo fra tre limiti:
  - **riserva:** il saldo sopra la riserva;
  - **quota settimanale:** il 30% della spesa libera;
  - **tetto annuale:** il 10% dei risparmi sopra la riserva, meno quanto speso negli ultimi 364 giorni.
- Lo stop avviene in due punti, `_cannot()` e il pagamento alla chiusura della settimana. Nessuno dei due registra quale limite ha fermato il ciclo, né se nella stessa settimana ha pesato una spesa di prodotti.

Il modello economico va scelto prima di toccare il codice. Le due possibilità:

1. **Percorso interrompibile.** Si paga sessione per sessione e si smette quando i soldi finiscono. È il comportamento di oggi. Basta che lo stop sia leggibile e non troppo frequente.
2. **Impegno sostenibile.** All'inizio si chiede che il budget copra il ciclo o una sua parte. Lo stop diventa raro, ma le famiglie con poca disponibilità rischiano di essere escluse.

Questa è una decisione di progetto, non tecnica. **Decisione (9 dicembre):** per ora resta il percorso interrompibile. Il 17% di interruzioni non è accettato come definitivo: prima si misura quanto dipende da ciascun limite.

## Verifiche proposte (senza modificare il codice)

Le misure si fanno su una copia di `2b28007` tenuta fuori dal repository. Nella copia ci sono solo righe di stampa: alla fondazione, a ogni scelta (`choose`), a ogni tentativo di pagamento e a ogni spesa registrata. Le righe di stampa leggono lo stato senza scriverlo. Si usano gli stessi 4 paesi e gli stessi semi, con i servizi accesi, per 260 giorni. La neutralità si verifica confrontando le impronte finali con un'esecuzione del repository senza modifiche.

### Verifica 1: scelta effettiva dell'allievo

Per ogni impresa di lezioni appena nata, si registrano:

- i clienti previsti dal fondatore (`demand_for.people`), con prezzo, budget e livello;
- per ognuno, nelle 8 settimane successive, la strada scelta davvero (impresa, da solo, concorrente, parente) o l'uscita dalla lista con il suo motivo;
- quando non sceglie l'impresa, il motivo:
  - **gap:** perde il guadagno contro lo studio da solo;
  - **prezzo:** il termine di prezzo ribalta un confronto che il guadagno avrebbe vinto;
  - **prezzo reale diverso:** `quote` e `quote_at` danno prezzi diversi;
  - **altra offerta:** un concorrente o un parente;
  - **uscita:** ha lasciato la lista;
- il gap fra il livello del docente e quello dell'allievo, insieme al rapporto budget/prezzo;
- al momento effettivo di ogni scelta: il valore di ogni strada (da solo, impresa, famiglia, concorrenti), con il prezzo e il budget di quel momento e non quelli della fondazione;
- due controfattuali: l'impresa vincerebbe senza il termine di prezzo? Vincerebbe se mancasse la strada dello studio da solo?

Si tengono separati tre gruppi:

- la coorte iniziale prevista dal fondatore;
- i nuovi potenziali clienti comparsi nelle 8 settimane;
- le persone uscite dalla lista, con il motivo.

Così la previsione iniziale non risponde di situazioni nate dopo.

Questa verifica risponde a una domanda precisa: quanta parte del 57% di imprese senza incassi si spiega con il confronto contro lo studio da solo, e quanta con altre cause?

### Verifica 2: budget del ciclo

Per ogni ciclo d'impresa, si registrano:

- all'apertura: i tre limiti, il budget e il numero di sessioni coperte;
- a ogni sessione: i tre limiti prima del pagamento e la spesa per prodotti della stessa settimana;
- allo stop per soldi: il limite che ha fermato il ciclo, misurato e non ricostruito dal giorno prima, se era un rinnovo e se c'è stata una spesa concorrente.

Ogni tentativo di pagamento si registra nell'istante esatto in cui avviene, con valori separati:

- disponibilità sopra la riserva;
- quota settimanale;
- tetto annuale residuo;
- spesa P1 già fatta;
- prezzo della sessione.

Se più limiti sono insufficienti insieme, si registrano tutti come vincoli attivi. Fra questi si distingue quello che ha prodotto il rifiuto, cioè il minimo che definisce il budget.

Questa verifica risponde a una seconda domanda: quanti stop dipendono dal tetto annuale e quanti dalla spesa per prodotti?

### Simulazione comparativa

Solo dopo le due verifiche, e sempre fuori dal repository, si possono provare le varianti in una copia dell'osservatore, per esempio:

- `demand_for` che conta solo chi sceglierebbe l'impresa rispetto allo studio da solo;
- un controllo del budget su più sessioni;
- entrambe insieme.

Le varianti si provano una alla volta. Si misura l'effetto su imprese nate, imprese senza incassi, cicli fermati e famiglie escluse. Nessuna variante entra nel codice senza autorizzazione.

## Decisioni aperte

1. ~~Il modello del ciclo~~: deciso, percorso interrompibile per ora.
2. Dopo la verifica 1: se la domanda deve contare solo chi sceglierebbe davvero l'impresa, usando la stessa formula di `choose` e senza nuovi coefficienti.
3. Quali varianti portare nella simulazione comparativa.

## Risultati delle verifiche (9 dicembre)

La copia strumentata è stata eseguita su `2b28007` con 4 paesi, 260 giorni e i servizi accesi. Le impronte finali sono identiche a quelle del repository senza modifiche in tutti e quattro i paesi (`cfdf2b761916`, `9e95458cdaf5`, `98f05ee1166b`, `fcaaf662efce`). Non ci sono stati errori né problemi.

**Nota sull'osservazione dei 5 anni.** L'osservatore usato allora (`observe.gd`) non era del tutto neutro: nei paesi 2 e 3 l'impronta finale è diversa da quella senza osservatore. I totali di imprese nate (169) e di cicli fermati per soldi (66) coincidono con questa esecuzione neutra, ma i dettagli per paese di quel documento vanno letti con cautela. I numeri che seguono vengono dall'esecuzione neutra.

### Verifica 1: scelta effettiva

| Coorte iniziale (169 imprese) | Persone |
|---|---|
| Previste dal fondatore | 241 |
| Con un prezzo pagabile alla fondazione | 232 |
| Scelgono l'impresa entro 8 settimane | 116 (50%) |
| Restano a studiare da sole | 113 (49%) |
| Scelgono un concorrente | 1 |
| Impresa non più pagabile al momento della scelta | 2 |

- **Il calo viene solo dallo studio da solo.** In tutti i 113 casi l'impresa vincerebbe se lo studio da solo non ci fosse. Concorrenti e parenti non contano.
- **Il prezzo è decisivo in 106 casi su 113:** senza il termine di prezzo l'impresa vincerebbe. Solo in 7 casi conta il gap di livello, cioè l'impresa perde anche gratis.
- Al momento della scelta, la mediana del budget è 19 volte il prezzo e il docente supera l'allievo di 22 punti. Il termine di prezzo è piccolo (circa 0,05) ma basta a ribaltare un confronto che era già quasi alla pari.
- Clienti nuovi, fuori dalla coorte iniziale: 17 in tutto. Pesano poco.
- Imprese con almeno un allievo che le sceglie entro 8 settimane: 96 su 169. Le imprese senza alcun incasso restano 97 su 169, quindi più di quelle senza allievi (73). Circa 24 imprese vengono scelte ma non incassano: il ciclo non parte o non arriva al primo pagamento, per esempio per mancanza di tempo del docente. Questo è un punto aperto, da misurare a parte.

La sovrastima non nasce da clienti inventati. Nasce da `demand_for`, che non confronta l'impresa con lo studio da solo. Per metà dei clienti previsti il confronto è stretto, e il prezzo lo fa pendere verso lo studio da solo.

### Verifica 2: budget del ciclo

- Tentativi di pagamento: 2.361, riusciti 2.328.
- Stop per soldi: 66, la metà al controllo prima della sessione e la metà al pagamento.

| Limite decisivo | Stop |
|---|---|
| Tetto annuale | 58 (88%) |
| Riserva (sempre insieme al tetto annuale) | 7 |
| Quota settimanale (insieme al tetto annuale) | 1 |

- Spese P1 nella stessa settimana dello stop: 1 caso su 66. La concorrenza dei prodotti è trascurabile: il tetto annuale lo consumano le lezioni stesse.
- Sulla spesa dell'ultimo anno delle famiglie fermate, la quota dei prodotti P1 ha una mediana per paese di 0%, 32%, 0% e 5%. In un paese su quattro P1 erode il tetto in modo visibile, ma non nella settimana dello stop.
- Rinnovi fra gli stop: 42 su 66.
- In 5 stop la famiglia non è stata collegata ai suoi pagamenti, quindi per questi casi la spesa P1 non è verificata.

Il ciclo si ferma quasi sempre perché le lezioni dell'anno superano il 10% dei risparmi sopra la riserva, soprattutto al secondo ciclo.

### Conseguenze per le varianti comparative

1. **Domanda effettiva:** contare in `demand_for` solo chi sceglierebbe l'impresa con la stessa formula di `choose`, confrontandola con lo studio da solo al prezzo previsto. Dai dati ci si aspetta circa metà della domanda attuale.
2. **Sostenibilità del ciclo:** il controllo da provare non è un blocco del costo intero, ma il confronto fra il prezzo delle sessioni rimaste e il tetto annuale residuo, che è il limite decisivo nell'88% dei casi.
3. Entrambe insieme.

Le varianti non sono ancora state eseguite.

## Diagnostica delle imprese scelte senza incassi, e variante A (9 dicembre)

Alla copia strumentata ho aggiunto due righe di stampa: l'avvio e la fine di ogni ciclo. Le impronte sono di nuovo identiche al repository in tutti e quattro i paesi.

### Imprese scelte ma senza incassi

Le imprese sono 25: ognuna è stata scelta da almeno un allievo, ma non ha mai incassato una sessione.

- **Il passaggio dalla scelta all'avvio funziona.** In tutte le 25 imprese il ciclo parte: non ci sono scelte rimaste senza ciclo.
- **Tutti i 32 cicli di queste imprese si fermano nella prima settimana, prima del primo pagamento:**

| Motivo dello stop | Cicli |
|---|---|
| `tutor_time`: il docente non ha ore libere | 19 |
| `no_time`: le ore ci sono ma non in un tratto libero comune | 9 |
| `no_money` | 3 |
| `firm_gone` | 1 |

- **Causa probabile:** `Lessons.ways` controlla le ore libere di un parente docente (`Hours.total_room`), ma non quelle del docente di un'impresa. L'allievo può quindi scegliere un'impresa il cui docente, nella settimana, non ha le 2 ore necessarie. È un difetto della transizione fra scelta e avvio, separato dalla domanda.
- Resta da capire perché il fondatore, appena entrato con le sue ore part-time, non abbia ore libere: lavoro principale, ore già usate da altri servizi dell'impresa o limite di `hours_cap`. È un'altra diagnostica da fare, sempre solo osservazione.

### Variante A: domanda effettiva

La variante A è una copia separata. L'unica modifica è a `demand_for`: conta un cliente solo se il valore dell'impresa nuova, calcolato con la stessa `_worth` di `choose` (prezzo previsto, fiducia e risultati verso il fondatore), supera strettamente ogni strada che quella persona ha già, studio da solo compreso. Non ci sono coefficienti nuovi. Il budget non è toccato.

Confronto sui 4 paesi per 260 giorni. Al primo lancio il paese 2 non ha prodotto il log; l'ho rilanciato da solo e ha concluso senza errori.

| | Baseline | Variante A |
|---|---|---|
| Imprese di lezioni nate | 169 | 85 |
| Senza alcuna sessione pagata | 98 (58%) | 17 (20%) |
| Cicli avviati | 386 | 399 |
| Sessioni pagate | 2.328 | 2.462 (+6%) |
| Cicli completi | 251 | 271 |
| Stop `no_money` | 66 | 65 |
| Stop `tutor_time` | 29 | 32 |
| Stop `no_time` | 31 | 22 |
| Persone che cercano lezioni | 263 | 263 |
| Persone mai entrate in un ciclo | 121 | 131 |
| Imprese scelte senza incassi | 25 | 16 (23 cicli fermati nella prima settimana, 19 per `tutor_time`) |

Lettura:

- Nascono la metà delle imprese, e quelle senza incassi scendono dal 58% al 20%. Le sessioni pagate non calano, anzi crescono del 6%: le imprese tolte erano quasi tutte vuote.
- I cicli fermati per soldi restano gli stessi (65 contro 66). La variante A non tocca il budget, come previsto.
- Le persone che non entrano mai in un ciclo salgono da 121 a 131. È il costo della variante, da tenere d'occhio: ci sono meno offerte, quindi in alcuni casi meno scelta.
- Il problema delle ore del docente resta (16 imprese, quasi tutte `tutor_time`). È indipendente dalla domanda e va trattato a parte.

Nessuna variante B o C è stata eseguita. Il repository e la baseline `2b28007` sono invariati.

## Diagnostica della disponibilità dei docenti (10 dicembre)

Solo osservazione, su una copia di `2b28007` fuori dal repository. Nessuna correzione e nessuna variante B o C.

### Neutralità

Al primo tentativo la strumentazione non era neutra: le funzioni di lettura delle ore (`Hours.total_room`, `Crew._room`, `Crew.hours_left`) scrivono nel registro della settimana il carico della persona la prima volta che la leggono. Due esecuzioni sono state scartate per questo motivo. Nella versione finale le stampe leggono una copia profonda dello stato. Le impronte sono identiche alla baseline in tutti e quattro i paesi: `cfdf2b761916`, `9e95458cdaf5`, `98f05ee1166b`, `fcaaf662efce`. Non ci sono stati errori né problemi.

### I fondatori

- 167 fondatori su 169 hanno un lavoro principale (40 ore) e danno 8 ore all'impresa. I 2 restanti sono senza lavoro e ne danno 40.
- Il controllo alla fondazione (`48 − busy`) e la capacità dell'impresa (`Hours.firm_room`, D-180) contano lavoro, scuola, P1 e altre imprese. Non contano le ore di arte.
- Il registro delle ore (`Hours.total_room`), che decide se una sessione si può prenotare, conta anche l'arte.

### Motivi degli stop per mancanza di tempo nei cicli d'impresa

| Motivo | Classe | Stop | Di cui prima sessione |
|---|---|---|---|
| Ore di arte (5,5-6 h) contate dal registro ma non dalla capacità dell'impresa: room = 8, total_room ≈ −5,7 | capacità insufficiente non vista alla fondazione | 19 | 19 |
| Ore P1 aggiunte dopo la fondazione (busy da 40 a 50) | capacità insufficiente sopravvenuta | 5 | 0 |
| Ore dell'impresa già usate (6-8 h) da altri cicli o servizi | capacità occupata | 5 | 2 |
| `tutor_time` totale | | 29 | 21 |
| Allievo senza 2 ore libere | `no_time`, lato allievo | 31 | 22 |
| Nessuna finestra comune con ore disponibili da entrambe le parti | problema di pianificazione | 0 | 0 |

### Causa tecnica dimostrata

Le 19 imprese che non partono mai dipendono da un **disaccordo fra due misure delle stesse ore**:

- `firm_room` (D-180) dice che il fondatore ha 8 ore per l'impresa;
- `total_room`, nello stesso istante, gli dà −5,7 ore, perché aggiunge l'arte;
- `Lessons.ways` non controlla le ore del docente di un'impresa, quindi l'allievo la sceglie;
- alla prima prenotazione `_no_time` vede il deficit e chiude il ciclo con `tutor_time`.

Questa non è mancanza reale di tempo del fondatore, ma un'incoerenza del modello. L'impresa nasce senza che il sistema verifichi le ore con la stessa misura che poi applica. I 5 casi di ore cresciute e i 5 di capacità occupata sono invece esiti plausibili: il fondatore non ha più tempo, o lo ha già speso nella propria impresa.

Il "problema di pianificazione" in senso stretto non c'è. Ogni `no_time` nasce perché l'allievo ha meno di 2 ore libere nel registro, non perché manchi una finestra comune. Anche questo merita una nota: `Lessons.ways` non controlla le ore dell'allievo prima di scegliere. Il fenomeno però è fuori dalla domanda e dalla fondazione.

### Domande aperte

1. Quale misura è giusta per l'arte: deve occupare ore che l'impresa considera, come fa il registro, o no, come fanno la fondazione e D-180? Toccare D-180 è fuori dai vincoli; la scelta spetta al progetto.
2. `Lessons.ways` deve escludere un'impresa il cui docente non ha le ore della sessione, come già fa per un parente? Lo stesso vale per le ore dell'allievo.

### Verifica delle parità della variante A

- `Lessons.choose` sceglie la strada con valore strettamente più alto. A parità vince la prima trovata: lo studio da solo, poi i parenti, poi le imprese nell'ordine del registro.
- Un'impresa appena fondata viene aggiunta in fondo al registro (`st["firms"].append`), quindi a parità perde contro qualunque strada esistente.
- La variante A conta un cliente solo se il valore dell'impresa nuova è strettamente maggiore di ogni strada esistente. **La regola di parità coincide con `choose`.**
- Fiducia e risultati sono calcolati verso il fondatore, che sarà il docente (`Lessons.tutor` sceglie il membro migliore e alla nascita c'è solo lui). Coincide.
- **Differenza residua, non di parità:** il prezzo previsto da `quote_at` (coda 0, 12 ore) non è quello reale di `quote`. Il prezzo reale è più alto in 165 imprese su 169, più basso in 4. Lo scarto va da −2% a +7%, con una mediana di +1%. La variante A è quindi leggermente ottimista nei casi al limite. È una conseguenza della previsione prima della nascita, non un difetto di parità.
