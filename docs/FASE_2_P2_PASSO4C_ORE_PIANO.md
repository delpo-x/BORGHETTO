# Fase 2, P2 passo 4C: coerenza delle ore delle lezioni (piano tecnico)

10 dicembre 2026. Specifica, non implementazione. Nessun codice è autorizzato. La diagnosi è in `FASE_2_P2_PASSO4C_ANALISI.md`.

**Esito:** M1–M4 sono stati integrati nel commit `e2ca250`, con i test 9–15. La variante A, valutata qui come passaggio 3, è stata corretta e integrata a parte in `91b4431` (`FASE_2_P2_PASSO4C_VARIANTE_A_PIANO.md`).

## Decisioni già prese

- Per l'arte vale l'opzione A. L'arte non riduce la capacità settimanale D-180, ma occupa comunque i suoi slot serali.
- Il docente deve avere 2 ore concrete per la sessione. Il controllo è obbligatorio.
- Lo stesso controllo vale, obbligatorio, per l'allievo.
- Il fondatore prevede la domanda contando solo gli allievi che possono davvero partecipare.
- Alla prenotazione si ricontrolla tutto in modo atomico.
- Le varianti B e C restano sospese. Il passo 5 resta fermo.
- La baseline è `2b28007`. D-179, D-180 e D-181a non si toccano, e non si fanno merge né pubblicazioni.

## Risultati congelati

I risultati diagnostici restano quelli dell'analisi. Le impronte neutre sono `cfdf2b761916`, `9e95458cdaf5`, `98f05ee1166b` e `fcaaf662efce`. Gli stop `tutor_time` sono 29 (19 per l'arte, 5 per ore sopravvenute, 5 per ore occupate), gli stop `no_time` 31, tutti dovuti all'allievo.

## Il punto tecnico

Oggi esistono due misure della stessa settimana:

| Misura | Dove | Conta l'arte | Usata da |
|---|---|---|---|
| `Hours.firm_room` (D-180) | `hours.gd:92` | no | capacità dell'impresa, `Crew.hours_left`, preventivi |
| `Hours.total_room` | `hours.gd:116` | **sì, come ore** | `Hours.find`, `Hours.book`, parenti in `ways`, `_no_time` |

L'arte compare due volte in `total_room`. Pesa come ore (`l["art"]`) e occupa slot (`_place_fixed(... "fixed_art" ...)`). L'opzione A chiede che resti solo come slot.

## Modifiche proposte (riviste il 10 dicembre)

### Causa precisa nel codice

In `Lessons._session` il docente d'impresa entra in `Hours.find` con un bisogno di 0 ore, perché le sue ore sono già quelle date all'impresa e la capacità D-180 è controllata prima con `Crew.hours_left`. `Hours.find`, però, scarta chiunque abbia `total_room < bisogno`: con l'arte il docente è a −5,7, quindi `−5,7 < 0` e la ricerca fallisce. `Hours.book` invece salta il controllo aggregato per lui (`slot_only`). **Le due funzioni dello stesso motore applicano regole diverse allo stesso docente.** È questa la radice dei 19 casi.

### M1 (rivista). Nessuna modifica globale a `total_room`

`total_room` resta il carico complessivo, arte compresa. Le ore di arte restano escluse dalla capacità D-180 (`firm_room`) e restano negli slot occupati (`fixed_art`).

Il cambiamento è locale: in `Hours.find` il controllo aggregato `total_room` non si applica a chi è `slot_only`, cioè al docente d'impresa, esattamente come già fa `Hours.book`. Per lui valgono:

- la capacità D-180 residua (`Crew.hours_left`), controllata prima;
- gli slot liberi (`Hours.can`).

Per tutti gli altri (allievi, parenti docenti, commissioni) `find` e `book` restano identici.

Per farlo, `find` deve ricevere la lista `slot_only`, oggi passata solo a `book`. È un parametro facoltativo: chi non lo passa ha il comportamento attuale.

### M2. Lettura senza scrittura in `hours.gd`

`Hours.person()` oggi legge e scrive: crea il carico della persona e piazza gli slot fissi (P1, arte). Si separano le due cose:

- `peek(s, wk, who, port)` calcola carico e slot fissi in un dizionario temporaneo, senza toccare `wk`;
- `person()` resta la versione che scrive, chiamata solo dove si prenota o si scrive davvero (`book`, `firm_room` del manager, `close`).

`total_room`, `can` e `find` ricevono una variante di sola lettura che usa `peek` quando il carico non è ancora nel registro. La copia profonda resta solo nei test, per dimostrare la neutralità.

**Condizione:** chiamare `can_meet`, `ways` o `demand_for` non modifica stato, prenotazioni, impronte o risultati. L'unico momento in cui si scrive nel registro resta la prenotazione.

### M3. Settimana della prima sessione

Il controllo guarda la settimana del registro in cui cadrebbe la prima sessione, di norma quella dopo la decisione, in quattro passi:

1. se esiste nel registro (`Hours.advance` crea le settimane in anticipo fino a `upto`), la si legge con `peek`;
2. altrimenti si costruisce una settimana temporanea con la stessa forma (`start`, `load`, `slots`, `books`), mai inserita nel registro;
3. gli impegni fissi (lavoro, scuola, P1, arte) vengono caricati da `peek` come farebbe `person()`;
4. si applicano capacità D-180 e `Hours.find` con lo stesso algoritmo, poi la settimana temporanea si scarta.

Non si usa una settimana tipo della routine.

### M4. `can_meet`, un solo controllo

`Lessons.can_meet(s, caps, port, tutor, who, firm, tutor_hours) -> bool`, di sola lettura, sulla settimana di M3:

| Punto | Controllo |
|---|---|
| `ways`, impresa | `Crew.hours_left` del docente ≥ 2, poi `find` con il docente `slot_only` e l'allievo con bisogno di 2 |
| `ways`, parente | `find` con docente e allievo, bisogno di 2 ciascuno (come `_session` per la famiglia) |
| `demand_for` | come l'impresa, ma la capacità del fondatore è `fo.spare` (impresa non ancora nata) e la si confronta con il suo `firm_room` |

È la stessa sequenza di `_session`, senza `book`. Per l'allievo si verifica la prima sessione, non tutte e otto: ogni sessione successiva si ricontrolla alla prenotazione.

`_session` e `Hours.book` restano la verifica finale atomica sul registro reale. Se la disponibilità è cambiata, il ciclo si ferma con le regole attuali (`no_time` o `tutor_time`). I 5 casi di ore sopravvenute e i 5 di ore occupate restano interruzioni legittime.

## Precisazioni (10 dicembre, seconda revisione)

### P1. `slot_only` passato davvero da `_session` a `find`

Non basta aggiungere il parametro a `Hours.find`. In `Lessons._session`, la lista `slot_only` va costruita **prima** della chiamata a `find`, e alla stessa `find` va passata **la stessa lista** poi messa in `b["slot_only"]` per `book`. Una sola variabile, due usi: le due funzioni non possono divergere.

Test 9 (percorso completo):

- docente d'impresa con arte, quindi `total_room` negativo;
- `Crew.hours_left` ≥ 2;
- slot serale occupato da `fixed_art`;
- un altro slot di 2 ore libero.

`_session` deve prenotare lo slot libero, non quello dell'arte. Con la versione attuale lo stesso caso deve fallire, per dimostrare che il test copre il difetto.

### P2. Lettura pura della capacità D-180

Anche `Crew.hours_left` scrive: passa per `Crew._room` e `Hours.firm_room`, che chiama `Hours.person()`. Servono quindi due letture parallele:

- `Hours.firm_room_peek(s, wk, who, fid, cap, port)`: stessa formula di `firm_room` (`cap − busy − altre imprese`), ma con il carico ottenuto da `peek`. Non sincronizza né scrive `wk["load"]`.
- `Crew.hours_left_peek(s, fid, port, cap, wk)`: stessa formula di `hours_left`, con `firm_room_peek` al posto di `_room`.

La semantica di D-180 non cambia: le funzioni ordinarie restano dove sono e chi le usa oggi continua a usarle.

Test 10: per ogni membro di ogni impresa, in più settimane della simulazione, `hours_left_peek` è uguale a `hours_left`, e l'hash dello stato non cambia dopo `hours_left_peek`.

### P3. La settimana della prima sessione: la regola esatta

Dal codice risulta questo ordine in ogni turno di `world.gd`:

1. `_firms.services_week()` (riga 6114), cioè `Services.week`:
   - `Lessons.settle`;
   - `Hours.advance`;
   - prodotti P1;
   - settimana di ogni impresa, che consuma ore della squadra;
   - infine `Lessons.book`, che prenota ogni ciclo aperto in **ogni settimana aperta del registro** (`Hours.weeks`) non ancora prenotata per quel ciclo.
2. Più avanti nello stesso turno, `_skills_week()` (riga 6154): qui `Lessons.decide` apre il ciclo.
3. Dopo, `_art.week` e `_artists.week` (righe 6156-6157), che possono cambiare le ore di arte.

Quindi un ciclo deciso al turno T si prenota la prima volta al turno T+1. La sua prima settimana è **la prima settimana di `Hours.weeks(s)` dopo l'`Hours.advance` del turno T+1**.

La previsione non calcola una settimana presumibile. Si introduce una funzione condivisa, `Hours.next_open(s, port)`, che applica a una copia leggera dell'elenco delle settimane la stessa regola di `advance`: tiene quelle con `start + 7 > data` e aggiunge `roundi(weeks())` settimane (almeno una) che partono dalla data stessa: `data + 7·i`, con i da 0, solo oltre l'ultima già creata (`upto`). Restituisce la prima settimana risultante, presa dal registro se esiste già, altrimenti temporanea con la stessa forma.

La data usata è quella del turno T+1: la data di oggi più lo span (`Calendar.span`). `next_open` ripete la regola di `advance` senza scrivere nel registro. Le due funzioni sono distinte, quindi possono divergere se una delle due cambia: il test 11 lo controlla, verificando che la settimana prevista sia quella in cui `book` mette davvero la prima sessione.

*Correzione del 10 dicembre 2026:* la prima versione di questo punto diceva che le settimane partono da `data + 7`. È sbagliato: partono dalla data del turno, come in `advance`. L'errore era anche nel codice della copia esterna ed è stato trovato dal test 11 prima dell'integrazione.

Due limiti noti della previsione, che restano a carico del ricontrollo in `book`:

- le ore che le imprese consumeranno al turno T+1, prima di `Lessons.book`;
- le ore di arte ricalcolate dopo la decisione.

Il secondo è proprio uno dei casi di "capacità sopravvenuta", e resta un'interruzione legittima.

Test 11: con uno span di più settimane (`weeks()` > 1) e con una decisione presa quando la settimana successiva è già nel registro, `next_open` deve restituire esattamente la settimana in cui `Lessons.book` mette la prima sessione. Il confronto si fa eseguendo davvero il turno T+1 su una copia.

### P4. La formula del fondatore in `demand_for`

Il fondatore non ha ancora un'impresa, quindi niente id da passare a `hours_left`. La capacità che avrà dopo l'apertura replica esattamente `founder.gd`:

- `room = max(48 − busy(fondatore), 0)`, come alla riga 149;
- `ore = min(fo.spare, room)`, le ore che `Manager.found` gli assegnerà, come alla riga 162 per chi non lascia il lavoro;
- `spazio = firm_room_peek(s, wk, fondatore, "", cap, port)`: con un id vuoto contano come "altre imprese" tutte quelle esistenti, e l'impresa nuova non è ancora nel registro, quindi non viene contata due volte;
- `capacità = max(min(ore, spazio) × weeks() − 0, 0)`: è la formula di `hours_left` con `used = 0`, perché l'impresa è nuova.

Il controllo chiede `capacità ≥ hours_week`, poi `find` con il fondatore `slot_only` e l'allievo con bisogno di 2, sulla settimana di P3.

Test 12: dopo una fondazione reale, la capacità prevista per il fondatore è uguale a `Crew.hours_left(nuova impresa)[fondatore]` letta subito dopo `Manager.found`, nella stessa settimana.

### Sequenza approvata per la simulazione

| Passaggio | Modifica | Obiettivo |
|---|---|---|
| 1 | M1 + M2 (+ P1, P2) | correggere `find` e rendere neutrali le letture |
| 2 | M3 + M4 (+ P3, P4), senza la variante A | verificare la disponibilità reale di docente e allievo |
| 3 | variante A | confrontare la domanda effettiva con quella attuale |

Per ogni passaggio: 4 paesi, 4 semi, 260 giorni, impronte off identiche alla baseline, nessuna modifica al repository.

## Test richiesti

Oltre ai test 9-12 della sezione precedente:


1. `can_meet`, `ways` e `demand_for` non modificano lo stato: si confronta l'hash di `s` (registro delle ore compreso) prima e dopo la chiamata.
2. L'arte è esclusa dalla capacità D-180 (`firm_room` invariato con o senza arte) e inclusa negli slot (`Hours.can` falso su uno slot `fixed_art`).
3. `total_room` non sostituisce `firm_room` per il docente d'impresa: con arte e `total_room` negativo, `find` trova la finestra se `hours_left` ≥ 2 e c'è uno slot libero.
4. La previsione usa la settimana effettiva della prima sessione, sia quando esiste nel registro sia quando va costruita in modo temporaneo (che non resta nel registro).
5. Docente e allievo devono avere entrambi una finestra comune: allievo senza 2 ore, docente senza slot, nessuna finestra comune, ognuno escluso.
6. `book` ricontrolla in modo atomico: se fra `can_meet` e `book` la disponibilità cambia, `book` rifiuta e non scrive niente.
7. Regressioni: cicli familiari, commissioni e attività P1 con risultati identici a `2b28007` dove il docente non è `slot_only`.
8. Impronte: con servizi spenti identiche alla baseline; con servizi accesi le differenze vanno spiegate solo dai cicli d'impresa e dalle imprese fondate.

## Simulazione su copia esterna

Si fa una modifica alla volta, su una copia di `2b28007`:

1. M1 + M2: quanti `tutor_time` restano? Impronte off identiche?
2. M1 + M2 + M3 + M4, senza la variante A.
3. Lo stesso con la variante A.

Per ognuna si misurano, sui 4 paesi per 260 giorni:

- imprese nate e imprese senza incassi;
- cicli avviati, completi e fermati per motivo;
- sessioni pagate;
- persone mai entrate in un ciclo;
- impronte off, che devono restare identiche;
- prezzo previsto e prezzo reale.


## Cosa resta possibile, e va bene

Le ore cresciute dopo l'avvio (5 casi) e le ore già occupate dall'impresa (5 casi) restano possibili. La prenotazione li scopre e il ciclo si ferma con il suo motivo. L'obiettivo è impedire le partenze impossibili, non garantire la fine del ciclo.

## Decisioni

Prese il 10 dicembre: M1 globale respinta, sostituita da un controllo specifico; separazione di lettura e scrittura in `hours.gd`; il controllo usa la settimana reale della prima sessione. Il codice non è ancora autorizzato: la simulazione si fa su una copia esterna.
