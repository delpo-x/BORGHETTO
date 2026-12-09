# Fase 2, P2: lezioni e svago legati agli abitanti veri

**Specifica congelata il 9 dicembre 2026.** Approvata dal committente con le decisioni della sezione finale. Il codice non è ancora stato toccato. Prima dell'implementazione si fa un audit tecnico delle integrazioni (vedi «Piano tecnico»).

## Da dove partiamo

- **Lezioni.** Un abitante che conosce bene un mestiere può aprire un'impresa «Lezioni», e l'ordine `teach` fa salire il livello di chi impara. Nel gioco vero, però, nessuno chiede lezioni: le richieste esistono solo nel paese di prova, con probabilità fisse (`services_drive.gd`).
- **Voglia di imparare.** Il gioco vero ce l'ha già. Una volta l'anno `Skills.choice` sceglie, per chi è ambizioso o curioso, un'abilità da migliorare: quella del suo mestiere o un hobby adatto a lui. Si impara da soli o da un familiare più bravo. Gli insegnanti del paese non entrano nella scelta.
- **Esibizioni.** D-175 e D-176 hanno già artisti che studiano, comprano strumenti e suonano. Le serate hanno un luogo e un'ora (`estate["gig"]` e `artists.gd`), e le mance si pagano una volta sola, a chi è davvero presente (`_settle`). Le imprese di intrattenimento di D-180, invece, trovano pubblico solo nel paese di prova.
- **Mestieri e prodotti.** Un prodotto nasce dalle abilità di chi lo fa (P1). Nei paesi veri si producono quasi solo giochi, perché sono queste le abilità dei residenti (`FASE_2_P1_VERIFICA.md`).

## Obiettivo

Lezioni e svago diventano attività economiche reali, nate dai bisogni e dalle iniziative degli abitanti, non da probabilità. P2 deve prima dimostrare che i servizi funzionano nel gioco vero; non è la fase della nascita delle imprese.

Alla fine di P2 vogliamo poter seguire un percorso completo: un residente impara un mestiere, diventa competente e, se lo decide da solo con le regole di D-180, fa nascere un'attività nuova.

## Regole che valgono ovunque

| Aspetto | Regola |
|---|---|
| Ore | Ogni lezione e ogni serata occupano ore reali, prese dal tempo libero, sia di chi insegna o si esibisce sia di chi impara o guarda. |
| Scala del tempo | Un giorno giocato vale due settimane di calendario (`Calendar.weeks()`). Ore, lezioni e serate si contano per settimana di calendario e si moltiplicano per questa scala, come nel resto del gioco. |
| Capacità | Chi insegna non accetta più ore di lezione di quelle che ha libere nella settimana. Una lezione oltre il limite è rifiutata o messa in attesa, mai fatta per finta. |
| Apprendimento | Si migliora solo con le ore di lezione fatte davvero; l'iscrizione non conta. Il guadagno dipende dalle ore, dal livello di chi insegna e da quello di chi impara, con la formula di `Skills.learn`. |
| Denaro | Ogni pagamento è un passaggio reale da un conto all'altro: dall'allievo all'insegnante, dal pubblico a chi si esibisce. Non si crea e non si distrugge denaro. |
| Pubblico | Conta solo chi è nel luogo all'ora della serata. |
| Minori | Possono prendere lezioni per hobby o per la scuola. Non insegnano e non si esibiscono a pagamento. |

## A. Lezioni

### Scelta della strada

Quando `Skills.choice` sceglie un'abilità, l'abitante confronta le strade possibili e prende quella che per lui vale di più:
- da solo: gratis, ma più lento;
- un familiare più bravo: gratis, se ce n'è uno con tempo libero;
- un insegnante del paese: a pagamento, se ne conosce uno.

Per ogni insegnante l'abitante guarda cinque cose, tenute separate:
1. **Competenza:** il livello dell'insegnante in quell'abilità.
2. **Fiducia:** il rapporto che ha con lui.
3. **Prezzo:** quanto costa rispetto alla riserva e alla quota di spesa libera della famiglia, con le regole di P1.
4. **Tempo:** le ore libere di tutti e due.
5. **Risultati:** quanto sono migliorati gli allievi precedenti che conosce.

### Fiducia

La fiducia pesa sulla scelta, ma non è una soglia:
- **alta:** a parità di prezzo, questo insegnante vince;
- **media:** il confronto con le altre strade è alla pari;
- **bassa:** di solito l'abitante sceglie un'altra strada, ma un insegnante molto più bravo o più economico può vincere comunque.

Chi non conosce l'insegnante parte da una fiducia neutra, non da zero, così un insegnante bravo ma nuovo trova comunque qualche allievo. Gli insegnanti si scoprono come i prodotti di P1: da amici, vicini e colleghi, o dalla vetrina dell'impresa.

### Imparare senza iscriversi

I cicli non sono un passaggio obbligato. Un residente può continuare a imparare da solo, in famiglia o con lezioni occasionali, senza iscriversi a nessun ciclo. Una lezione occasionale segue le stesse regole: ore reali, pagamento di quello che si fa, progresso secondo le ore.

### Lezioni individuali e collettive

Una lezione individuale ha un solo allievo. Una collettiva ne ha al massimo quattro, senza contare l'insegnante. Il limite effettivo può essere più basso se il luogo o il tipo di lezione non permettono quattro persone: la sede dell'impresa, o casa propria per i gruppi piccoli. L'insegnante deve avere libere le ore dell'intera lezione, una volta sola e non per ogni allievo. Ogni allievo usa le sue ore, paga la sua parte e ha il suo progresso. Le lezioni collettive entrano in P2 solo se l'impresa può offrirle con le regole già scritte in D-180; altrimenti le lezioni restano individuali.

### Ciclo di lezioni

Il ciclo che il sistema propone è di otto settimane di calendario, due ore a settimana: sedici ore in tutto. Non è un vincolo. L'allievo può smettere prima e può rinnovare il ciclo se vuole continuare. Alla fine del ciclo non arriva nessuna qualifica automatica. Ogni settimana:
- si fanno le ore che entrambi hanno libere;
- si paga solo quello che è stato fatto;
- l'allievo migliora per quelle ore.

Il ciclo finisce quando è completo, oppure quando uno dei due smette: non ha più tempo, non ha più soldi, o l'allievo ha raggiunto il livello dell'insegnante e non può più migliorare. La fiducia cresce se l'allievo migliora e cala se il ciclo si interrompe per colpa dell'insegnante.

### Da allievo a lavoratore o imprenditore

Niente automatismi:
- un allievo che arriva al livello richiesto può cercare un posto da apprendista in una bottega che ne cerca uno (`crew.gd`), con le stesse regole di chiunque altro;
- può anche volere un'attività sua, ma deve rispettare tutte le regole di D-180 (idea, capitale, rischio, carattere);
- niente bonus, finanziamenti automatici o qualifiche regalate.

### Percorso formativo

Ogni residente ha un registro della sua formazione, salvato con lui. Ogni riga riporta:
- l'abilità;
- la strada (da solo, familiare, insegnante);
- l'insegnante;
- le ore;
- il livello all'inizio e alla fine;
- la spesa.

Incrociato con le imprese aperte e i posti di lavoro di D-180, il registro permette di ricostruire quanti lavoratori qualificati e quante attività nuove sono nati dalle lezioni.

## B. Svago

Lo svago riusa le serate di D-175 e D-176: non nasce un secondo sistema di spettacoli.

1. Un artista, o un'impresa di intrattenimento di D-180, propone una serata: luogo (bar, piazza), giorno, ora ed eventuale biglietto. Nessuna serata senza qualcuno che sappia esibirsi. Chi si esibisce può essere il titolare, un socio, un dipendente o un collaboratore esterno; deve avere abilità adatte allo spettacolo ed essere libero a quell'ora. Gli artisti e le serate sono quelli di D-175 e D-176: non nasce un secondo registro.
2. La notizia della serata gira come le altre: tra amici e vicini, tra chi frequenta quel luogo, e con un avviso nel luogo stesso.
3. Chi ne è venuto a sapere decide da solo se andare. Conta se:
   - ha tempo libero a quell'ora;
   - gli interessa, secondo gusti, carattere, età e stanchezza;
   - può pagarla: il biglietto confrontato con la riserva;
   - il luogo non è troppo lontano.
4. Chi decide di andare ci va davvero, nell'agenda del giorno, come per le serate di oggi.
5. Biglietto e mance si pagano una volta sola, e solo da chi è presente.
6. Chi organizza registra incassi, spese e risultato. Per un'impresa di intrattenimento la serata entra nel libro settimanale. Una serata senza pubblico vale come una settimana senza clienti, con le regole di chiusura dei servizi.

Il pubblico non viene mai creato per far guadagnare chi organizza.

## C. Misure, solo da osservare

- **Lezioni:** quante, di quali abilità, individuali o collettive, ore, prezzi, insegnanti e allievi, cicli finiti e interrotti.
- **Percorsi:** quante persone superano una soglia di mestiere grazie alle lezioni, e quante poi diventano apprendisti, trovano lavoro o aprono un'attività.
- **Varietà:** i prodotti nei quattro paesi veri dopo due e cinque anni, con la classificazione di P1.
- **Svago:** serate proposte, pubblico presente, incassi, risultato di chi organizza.
- **Tempo:** nessuno insegna, impara o si esibisce più ore di quelle che ha.

## Cosa non fa P2

- Non crea imprese per favorire gli allievi.
- Non dà premi in denaro e non inventa clienti o pubblico.
- Non aggiunge categorie di prodotti.
- Non tocca debiti e insolvenza (P3) né la simulazione completa di cinque anni (P4).
- Non cambia le parti già consolidate di D-179 e D-181a.

## Prove

**Lezioni**
1. Un abitante vuole imparare il legno e un falegname del paese insegna: l'abitante prende le lezioni, paga e migliora più in fretta che da solo.
2. Lo stesso abitante, sotto la riserva, impara da solo e non paga.
3. Un insegnante senza tempo libero non fa lezione.
4. In una popolazione di prova, un insegnante bravo ma sconosciuto trova comunque qualche allievo.
5. Un insegnante molto richiesto non accetta più ore di quelle che ha.
6. Dopo un ciclo l'allievo ha davvero un livello più alto, proporzionato alle ore fatte e non all'iscrizione.
7. Un allievo che arriva al livello richiesto diventa apprendista solo se c'è un posto libero, senza qualifiche automatiche.
8. Un allievo competente apre per conto suo solo con le regole di D-180, senza spinte.

**Svago**
9. Un artista propone una serata e non viene nessuno: zero pubblico, zero incasso, e la serata viene registrata.
10. Un abitante sa della serata ma non ci va, per mancanza di tempo o di soldi.
11. Pagano e contano come pubblico solo i presenti.

**Sistema**
12. Le prove A, B e C passano ancora, compresa quella a cataloghi vuoti.
13. Non nascono soldi, ore di lavoro o presenze inesistenti.
14. Salvataggio e caricamento danno lo stesso stato, registro della formazione compreso.
15. Quattro paesi veri per due anni: le misure della sezione C, senza errori.

## Decisioni dell'approvazione

| Punto | Decisione |
|---|---|
| Allievi in una lezione collettiva | Al massimo 4, senza contare l'insegnante; meno se il luogo o la lezione non lo permettono |
| Ciclo di lezioni | 8 settimane di calendario, 2 ore a settimana; si può interrompere o rinnovare, si paga solo quello che si fa |
| Serate senza chi si esibisce | Non consentite |
| Cicli | Non sono obbligatori: si impara anche da soli, in famiglia o con lezioni occasionali |

Restano fermi: niente modifiche a D-179 e D-181a; `enterprise.services` spento nella versione stabile; prove A, B e C obbligatorie.

## Piano tecnico (da confermare con l'audit)

Il principio è usare quello che c'è già. Ogni punto qui sotto va verificato nell'audit prima di scrivere codice; dove l'audit trova una struttura esistente, si usa quella.

1. **Scelta di come imparare.** `Skills.choice` (`scripts/simulation/skills.gd`) oggi restituisce `{id, way, by}` con `way` uguale a mentor, read o practice. Va aggiunta una strada «insegnante»: il confronto tra le strade sta in un modulo puro nuovo, `scripts/enterprise/lessons.gd`, che vede gli insegnanti attraverso `port.gd`. `world.gd` (`_skills_week`) chiama il modulo solo quando `enterprise.services` è acceso. Da spento il comportamento resta identico.
2. **Ore e capacità.** Le ore libere vengono da `port.busy()` e dal motore dei piani liberi già esistente; la scala da `Calendar.weeks()`. L'audit deve stabilire quale dei due è la fonte del tempo libero e usare solo quella.
3. **Lezione e pagamento.** Si riusa l'ordine `teach` di `orders.gd` (ore, pagamento con `port.pay`, progresso con `port.learn`, che chiama `Skills.learn`). Il ciclo e la lezione collettiva diventano campi dell'ordine, non un sistema nuovo.
4. **Fiducia e scoperta.** Si usano le relazioni del mondo (`relations`, `links`) attraverso `port.acquainted` e `port.trait_of`, come per la scoperta dei prodotti in P1. Fiducia neutra per chi non si conosce.
5. **Percorso formativo.** Un registro per persona nello stato delle imprese (`enterprise["work"]`), salvato con il resto. Va riordinato a ogni salvataggio, come in P1.
6. **Apprendisti e nuove attività.** Solo `crew.gd` e `founder.gd`, già esistenti, senza nessuna regola nuova. Il registro permette di contare quanti ci arrivano.
7. **Serate.** `artists.gd` ha già la serata (`estate["gig"]`), il luogo, l'agenda (`where`) e il pagamento dei presenti (`_settle`). Un'impresa di intrattenimento propone una serata con chi si esibisce per lei; la serata passa da `artists.gd`, e l'incasso finisce nel libro dell'impresa. Il pubblico si decide nella stessa funzione che oggi sceglie chi va alla serata.
8. **Paese di prova.** `fake_town.gd` e `services_drive.gd` smettono di usare probabilità fisse per lezioni e svago, e usano le stesse regole attraverso la porta. Le prove A, B e C devono passare prima e dopo.
9. **Prove.** Le quindici prove della specifica in `tests/unit/test_lessons.gd` e in `tests/unit/test_evenings.gd`, poi i quattro paesi veri per due anni.

**Audit prima del codice.** Bisogna verificare:
- come `Skills.choice` e `_skills_week` sono usati oggi, anche dal giocatore;
- dove sta il tempo libero degli abitanti, tra `busy`, agenda e piani liberi;
- come `artists.gd` sceglie chi va alla serata e come paga;
- se `teach` regge cicli e gruppi senza cambiare quello che fanno i servizi di D-180;
- che nessun sistema esistente faccia già una parte di queste cose.

L'esito dell'audit si scrive in questo documento prima di cominciare.

## Audit tecnico (9 dicembre 2026)

Audit fatto sul branch `fase2/servizi` dopo il congelamento (commit 17929fc), senza toccare il codice. Ogni punto rimanda al codice letto. Dove il piano preliminare non regge, lo diciamo e proponiamo una correzione da approvare.

### 1. `Skills.choice` e `_skills_week`

- **Come funziona oggi:** `_skills_week` (`world.gd`) gira a ogni tratto di vita del paese, per ogni abitante. Chiama `Skills.choice`, che usa come seme l'anno: l'abilità e la strada restano quindi le stesse per tutto l'anno. Poi applica `Skills.learn` per `improve.hours` (3 ore) a settimana, moltiplicate per le settimane passate. Non è una scelta una tantum: è uno studio continuo di 3 ore a settimana.
- **Le strade di oggi:** un familiare più bravo di almeno 15 punti (fonte `mentor`, gratis, senza contare le sue ore), oppure lettura o pratica da soli. La fonte `course` esiste in `skills.json` e il giocatore la usa (2,5 € a lezione con un abitante, 40 € per un corso fuori, `_mentor` in `world.gd`), ma gli abitanti no.
- **Il giocatore** ha un suo percorso nel menu delle abilità e non passa da `Skills.choice`. P2 non lo tocca.
- **Rischio di imparare due volte:** se una lezione si aggiungesse alle 3 ore di `_skills_week`, la stessa abilità crescerebbe due volte nella stessa settimana.
- **Correzione:** le ore di lezione fatte nella settimana prendono il posto delle 3 ore di studio di quell'abilità, non si sommano. Se le ore di lezione sono meno di 3, il resto si studia da soli. La scelta della strada si fa una volta per ciclo, non ogni settimana. Con i servizi spenti `_skills_week` resta identico.

### 2. Tempo libero: qual è la fonte

Oggi ce ne sono tre, e nessuna basta da sola:

| Fonte | Che cosa sa | Che cosa non sa |
|---|---|---|
| `port.busy()` (`services_port.gd`) | Una stima settimanale: 40 ore per chi lavora, 30 per chi studia, più le ore nelle attività nel tempo libero | Le ore d'arte (`artists.hours`), le ore nelle imprese di fase 2, le lezioni, il tempo di chi impara |
| `Crew.hours_left` (`crew.gd`) | Le ore che un membro può ancora dare a un'impresa questa settimana: tetto meno `busy`, meno le altre imprese, meno le ore già usate, per `port.weeks()` | Niente fuori dalle imprese di fase 2 |
| `npc_where` (`world.gd`) | Dove si trova una persona minuto per minuto nel giorno giocato: custodia, funerale, festa, serata, visite, routine, bisogni, gruppi | Le settimane simulate in blocco (un giorno giocato vale due settimane) |

Il motore dei piani liberi (D-160) **non è collegato al gioco vero**: gira solo nel paese finto di `tools/plans_eval`. Non può essere la fonte del tempo.

- **Correzione:** la fonte autorevole diventa un registro settimanale delle ore impegnate per persona, nello stato delle imprese. Lo leggono tutti: ore di lavoro (da `busy`), ore nelle imprese (da `Crew`), ore d'arte, lezioni date e lezioni prese. Una lezione si prenota solo se tutti e due hanno le ore nel registro.
- **Il giorno giocato:** la lezione di quel giorno, se c'è, entra in `npc_where` come le serate, e ha la precedenza sulla routine ma non su funerali, custodia o feste. Se in quel momento uno dei due è altrove, la lezione non si fa, non si paga e non insegna niente.
- **Le altre settimane:** valgono le ore del registro, controllate con la stessa routine (`routine_where` a casa a quell'ora) che `drop_in` usa per il pubblico.

### 3. Ordine `teach`

Che cosa fa oggi (`orders.gd`, `capabilities.json`):
- un ordine è una lezione: un passo `teach` da 2 ore, prezzo calcolato da `quote`;
- `port.learn` dà a chi impara `lesson_gain` = 3 ore con la fonte `work` (`services_port.learn`), cioè una lezione vale come lavorare;
- il pagamento è uno solo per ordine (`_pay`);
- le ore di chi impara non si contano;
- non esistono gruppi, cicli, interruzioni o rinnovi;
- la capacità dell'insegnante è controllata bene da `Crew.hours_left` e `quote` (con `no_hours` quando è pieno);
- gli ordini si salvano con lo stato delle imprese e reggono salvataggio e caricamento.

Che cosa non regge:

| Richiesta | Stato | Correzione |
|---|---|---|
| Lezione individuale | Esiste | Ore guadagnate pari alle ore fatte; fonte `mentor` (non più `work`); il tetto è il livello di chi insegna. |
| Lezione collettiva | No | Un ordine per allievo, legati a una stessa sessione. L'insegnante consuma le ore della sessione una volta sola; ogni allievo paga la sua parte. Fonte `course`. |
| Ciclo, interruzione, rinnovo | No | Un registro del ciclo in `lessons.gd`: ogni settimana genera un ordine di una sessione. Interrompere vuol dire non generare la successiva; rinnovare vuol dire aprire un ciclo nuovo. |
| Pagamento parziale | Sì, se una sessione è un ordine | Si paga ogni sessione fatta, con `_pay` così com'è. |
| Ore di chi impara | No | Registro delle ore del punto 2. |

`port.learn` deve ricevere la fonte. Questo cambia anche le lezioni di D-180, che oggi esistono solo nel paese di prova: i risultati della prova A sulle lezioni cambieranno, e va detto quando si confrontano.

### 4. Serate D-175 e D-176

Che cosa fa oggi (`artists.gd`, `art_desk.gd`):
- ogni settimana alcuni artisti suonano;
- la serata del giorno giocato (`estate["gig"]`) è una sola per tutto il paese: ha luogo e ora, e il pubblico viene scelto da `drop_in`;
- la presenza si verifica con `npc_where`, e `_settle` paga una volta sola (`done`), solo i presenti;
- le altre serate della settimana sono «non viste»: `perform` le chiude subito con il pubblico di `drop_in`, cioè chi secondo la routine è a casa a quell'ora;
- i soldi sono le mance dei presenti, verso il conto della famiglia dell'artista, più il giro al bar e la quota del bar; non c'è biglietto;
- `drop_in` sceglie per fama, simpatia e un tiro fisso, e scarta chi è malato, in lutto o fuori casa; non guarda soldi né riserva;
- l'ordine `entertain` di D-180 è un altro modello: un cliente compra uno spettacolo per sé (`amused`), senza luogo e senza pubblico.

Rischi:
1. **Due modelli di spettacolo.** Se restano tutti e due, nascono serate doppie.
2. **Serata doppia per lo stesso artista.** Un artista che suona per conto suo e per un'impresa nello stesso giorno.
3. **Soldi nel conto sbagliato.** Le mance vanno alla famiglia, mentre l'incasso di un'impresa deve finire nel suo conto.
4. **Due pubblici diversi.** Quello della serata vista (presenza vera) e quello delle serate non viste (routine): servono regole uguali.

Correzioni:
- Per le serate, l'ordine `entertain` «per un cliente» non si usa. Un'impresa di intrattenimento propone una serata di D-176 con uno dei suoi che sa esibirsi. È la stessa serata e la stessa `perform`, ma biglietto e mance vanno al conto dell'impresa, che li registra nel suo libro.
- Ogni persona fa al massimo una serata al giorno. Quella dell'impresa prende il posto di quella personale.
- Il biglietto, se c'è, si paga dentro il ciclo di `perform`, accanto alle mance: una sola volta per presente, come oggi.
- `drop_in` aggiunge solo due filtri: aver saputo della serata e potersi permettere il biglietto. Le serate non viste continuano a usare la routine, come oggi. Sulla serata vista vale `npc_where`.
- La distanza non si può misurare: gli abitanti saltano da un posto all'altro e non c'è cammino (`routine.gd`). Proposta: niente distanza, si usa la routine (essere a casa a quell'ora) come fa già `drop_in`.

### 5. Servizi spenti

- Il paese di fase 2 si accende in un solo punto, `services_on()` (`enterprise_desk.gd`). Il nuovo codice deve girare solo da lì: `_skills_week`, `artists.gd` e `npc_where` lo controllano prima di chiamare `lessons.gd` o di usare un'impresa.
- Con i servizi spenti: niente registro delle ore, niente cicli, niente stato nuovo nel salvataggio, e `_skills_week` e `artists.gd` fanno esattamente quello che fanno oggi.
- **Prova:** quattro paesi con i servizi spenti danno la stessa impronta di salvataggio (`runA.sh`) prima e dopo P2.

### Riepilogo

**Riusati così come sono:**
- `services_on()`;
- `Crew.hours_left` e `quote` per la capacità di chi insegna;
- `Orders.ask`, `score` e `_pay`;
- `Skills.learn` con le fonti `mentor` e `course`;
- `perform`, `_settle`, la serata in `npc_where`, `drop_in`;
- la scoperta di P1 (`known`, `acquainted`);
- la simpatia tra abitanti (`links`, come `art_desk.warmth`);
- `Registry.tidy` per il salvataggio.

**Da estendere:**
- `_skills_week`, perché la lezione sostituisca lo studio;
- `port.learn`, perché riceva la fonte;
- `port.busy`, perché conti arte e fase 2;
- `perform`, per biglietto e conto dell'impresa;
- `drop_in`, per conoscenza e biglietto;
- `npc_where`, per la lezione del giorno;
- le sessioni di gruppo dell'ordine `teach`.

**Nuovi:**
- `scripts/enterprise/lessons.gd`, modulo puro: strade, fiducia, cicli, registro della formazione;
- il registro settimanale delle ore;
- la serata proposta da un'impresa;
- metodi di porta per simpatia e ore libere (`port.gd`, `fake_town.gd`, `services_port.gd`).

**File da toccare:**
- `scripts/enterprise/lessons.gd` (nuovo), `orders.gd`, `port.gd`, `capabilities.json`;
- `scripts/world/services_port.gd`, `enterprise_desk.gd`, `artists.gd`, `art_desk.gd`, `world.gd` (`_skills_week`, `npc_where`);
- `tests/support/fake_town.gd`, `services_drive.gd`;
- i test nuovi `test_lessons.gd` e `test_evenings.gd`.

**Rischi per i salvataggi:**
- il registro passa alla versione 4, con lo stato nuovo solo nelle imprese;
- i vecchi salvataggi si caricano senza cicli né registro;
- `estate["gig"]` riceve campi facoltativi (organizzatore, biglietto), assenti nei salvataggi vecchi.

**Piano per le prove A, B e C:**
- si fanno girare prima di cominciare, per avere il riferimento;
- si rifanno dopo ogni passo;
- la A cambierà nelle lezioni, per la fonte corretta e il conteggio delle ore: si confronta voce per voce;
- B e C devono restare uguali, salvo le voci di lezioni e svago;
- la prova a cataloghi vuoti deve dare zero lezioni e zero serate.

### Punti della specifica da correggere

1. **«Ogni lezione occupa ore nell'agenda»:** vale solo per il giorno giocato. Le altre settimane passano in blocco, e lì le ore stanno nel registro settimanale. Proposta: scrivere «ore reali nel registro settimanale; nell'agenda il giorno giocato».
2. **«Distanza» per le serate:** non esiste una misura della distanza. Proposta: toglierla e usare la routine, come fa `drop_in`.
3. **Motore dei piani liberi:** non è collegato al gioco vero e non va usato in P2.
4. **Ordine `entertain` per un cliente:** non si usa per le serate. Resta com'è per il paese di prova finché non si decide altro.

Il codice non si tocca finché il committente non approva questo piano e i quattro punti.

### Precisazioni dell'approvazione (9 dicembre 2026)

Il committente ha approvato il piano tecnico e le quattro correzioni, con tre precisazioni obbligatorie.

**1. Apprendimento: al massimo 3 ore a settimana per abilità.**
- Le ore di apprendimento di un'abilità in una settimana sono al massimo quelle di `improve.hours` (oggi 3), per il numero di settimane del tratto.
- Le ore di lezione fatte davvero si tolgono dallo studio da soli. Con 2 ore di lezione restano 1 ora di studio da soli: 3 in tutto, mai 5.
- Una lezione annullata o non fatta non insegna niente, e le sue ore tornano allo studio da soli.
- C'è una sola chiamata a `Skills.learn` per ogni fonte e ogni settimana, decisa in un unico punto (`_skills_week`). L'ordine `teach` non chiama più `port.learn` per conto suo: segna le ore fatte, e `_skills_week` le applica.

**2. Registro delle ore: prenotazione tutta o niente.**
- Il registro tiene, per persona e per settimana: ore di lavoro e di studio (da `busy`), ore nelle imprese (da `Crew`), ore d'arte, lezioni date e lezioni prese.
- Una prenotazione controlla prima tutte le persone coinvolte e poi scrive tutto insieme. Se anche una sola non ha le ore, non si scrive niente e l'ordine non nasce.
- Per una lezione di gruppo con quattro allievi, l'insegnante prenota 2 ore una volta sola e ogni allievo prenota le sue 2 ore.
- Una cancellazione o una sessione non fatta libera le ore prenotate. Una sessione fatta le segna come usate.
- Non si possono avere due impegni nelle stesse ore. Le imprese di D-180 chiedono le ore al registro invece di calcolarle per conto loro: `Crew.hours_left` legge il registro.

**3. Serate: i conti separati.**

| Voce | Chi paga | Chi riceve | Dove si registra |
|---|---|---|---|
| Biglietto | Ogni presente, una volta | Il conto di chi organizza: impresa o famiglia dell'artista | Libro dell'impresa, voce «biglietti» |
| Mance | Ogni presente che vuole | Lo stesso conto | Voce «mance» |
| Giro al bar e quota del bar | Come oggi | Bar, poi la quota a chi organizza | Come oggi |
| Compenso di chi si esibisce | L'impresa | Titolare o socio: con le regole di D-180 sulle ore dei titolari; dipendente: paga oraria; collaboratore esterno: cifra fissata alla prenotazione | Voci «paghe» e «ai titolari», o «collaboratori» |

- Il compenso è un passaggio dal conto dell'impresa a quello di chi si esibisce, fatto dopo la serata. Non nasce denaro e la stessa somma non si paga due volte.
- Se a organizzare è l'artista per conto suo, come oggi, non c'è compenso: incassa direttamente.
- Un'impresa prenota un collaboratore esterno solo se in cassa ha già il suo compenso. Se la serata incassa poco, il compenso si paga comunque, e la perdita resta all'impresa.

## Piano d'implementazione definitivo

Ogni passo si chiude con tutti i test che passano e le prove A, B e C confrontate con il riferimento. Nessun passo dipende da uno successivo.

| Passo | Cosa | File | Dipende da | Prove di regressione |
|---|---|---|---|---|
| 0 | Riferimento: prove A, B e C, impronte dei 4 paesi con i servizi spenti e accesi | — | — | — |
| 1 | Porta: ore libere, simpatia tra abitanti, fonte in `learn` | `port.gd`, `fake_town.gd`, `services_port.gd` | 0 | Tutti i test; impronta con i servizi spenti invariata |
| 2 | Registro delle ore, con prenotazione tutta o niente; `Crew.hours_left` lo legge | `lessons.gd` (nuovo), `crew.gd` | 1 | Test dei servizi D-180 invariati; test nuovi sulle prenotazioni |
| 3 | Lezioni: strade, fiducia, cicli, sessioni, gruppi, registro della formazione; `teach` segna le ore invece di insegnare | `lessons.gd`, `orders.gd`, `capabilities.json` | 2 | Prove 1-8 della specifica; prova A confrontata voce per voce |
| 4 | Gioco vero: `_skills_week` con il tetto di 3 ore e una sola chiamata a `Skills.learn`; la lezione in `npc_where` | `world.gd`, `enterprise_desk.gd` | 3 | Impronta con i servizi spenti invariata; due anni con i servizi accesi |
| 5 | Serate: proposta dell'impresa, biglietto, compensi, filtri di `drop_in`, una serata al giorno per persona | `artists.gd`, `art_desk.gd`, `lessons.gd` o `evenings.gd` | 2 | Prove 9-11; i test di D-175 e D-176 invariati con i servizi spenti |
| 6 | Paese di prova senza probabilità fisse per lezioni e svago | `services_drive.gd`, `fake_town.gd` | 3, 5 | Prove A, B e C, compresa quella a cataloghi vuoti |
| 7 | Salvataggio: registro alla versione 4, caricamento dei vecchi salvataggi | `registry.gd`, `world_save.gd` | 3, 5 | Prova 14; un salvataggio di D-181a si carica |
| 8 | Misure: quattro paesi per due anni, servizi spenti e accesi; documenti (D-182, CHANGELOG, rapporto) | `tools/`, `docs/` | tutti | Prova 15; impronta con i servizi spenti identica al passo 0 |

**Regole per tutti i passi:**
- con i servizi spenti, ogni passo lascia identica l'impronta dei salvataggi;
- nessuna modifica a D-179 e D-181a;
- il denaro si conserva in ogni prova;
- niente merge e niente pubblicazione.
