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
| Ore | Ogni lezione e ogni serata occupano ore reali nel registro settimanale delle ore, sia di chi insegna o si esibisce sia di chi impara o guarda. Nell'agenda compaiono solo nel giorno giocato. |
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
   - si trova a casa a quell'ora, secondo la routine (la distanza non si misura: vedi l'audit).
4. Chi decide di andare ci va davvero: nel giorno giocato entra nell'agenda (`npc_where`), come per le serate di oggi; nelle settimane simulate in blocco vale la routine.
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

**Aggiunte con l'audit**
16. In una settimana con 2 ore di lezione, l'abilità cresce come con 2 ore di lezione più 1 ora da soli, mai di più. Una lezione annullata dà la crescita di 3 ore da soli.
17. Due prenotazioni incompatibili per la stessa persona: la seconda non nasce. In una lezione di gruppo con un allievo senza ore non si prenota niente per nessuno.
18. Una serata di un'impresa: biglietti, mance e compenso finiscono ciascuno nel conto giusto, e la somma dei saldi non cambia.
19. Un artista con una serata per un'impresa nello stesso giorno della sua serata personale: ne resta una sola.
20. Con i servizi spenti, le impronte dei quattro paesi sono identiche a quelle della baseline (`tools/enterprise_eval/baseline/p2_step0`).

## Decisioni dell'approvazione

| Punto | Decisione |
|---|---|
| Allievi in una lezione collettiva | Al massimo 4, senza contare l'insegnante; meno se il luogo o la lezione non lo permettono |
| Ciclo di lezioni | 8 settimane di calendario, 2 ore a settimana; si può interrompere o rinnovare, si paga solo quello che si fa |
| Serate senza chi si esibisce | Non consentite |
| Cicli | Non sono obbligatori: si impara anche da soli, in famiglia o con lezioni occasionali |

Restano fermi: niente modifiche a D-179 e D-181a; `enterprise.services` spento nella versione stabile; prove A, B e C obbligatorie.

## Piano tecnico (da confermare con l'audit)

*Superato dall'audit e dal piano d'implementazione definitivo, più sotto. Resta come traccia della prima ipotesi. Dove dice cose diverse dall'audit, vale l'audit: per esempio, `teach` non chiama più `port.learn`.*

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
| 1 | Porta: ore libere, simpatia tra abitanti, fonte in `learn`; l'ordine `teach` passa `mentor` | `port.gd`, `fake_town.gd`, `services_port.gd`, `orders.gd` (una riga) | 0 | Tutti i test; impronta con i servizi spenti invariata |
| 2 | Registro delle ore, con prenotazione tutta o niente; `Crew.hours_left` lo legge | `lessons.gd` (nuovo), `crew.gd` | 1 | Test dei servizi D-180 invariati; test nuovi sulle prenotazioni |
| 3 | Lezioni: strade, fiducia, cicli, sessioni, gruppi, registro della formazione; `teach` segna le ore invece di insegnare | `lessons.gd`, `orders.gd`, `capabilities.json` | 2 | Prove 1-8 della specifica; prova A confrontata voce per voce |
| 4 | Gioco vero: `_skills_week` con il tetto di 3 ore e una sola chiamata a `Skills.learn`; la lezione in `npc_where` | `world.gd`, `enterprise_desk.gd` | 3 | Impronta con i servizi spenti invariata; due anni con i servizi accesi |
| 5 | Serate: proposta dell'impresa, biglietto, compensi, filtri di `drop_in`, una serata al giorno per persona | `artists.gd`, `art_desk.gd`, `lessons.gd` o `evenings.gd` | 2 | Prove 9-11; i test di D-175 e D-176 invariati con i servizi spenti |
| 6 | Paese di prova senza probabilità fisse per lezioni e svago | `services_drive.gd`, `fake_town.gd` | 3, 5 | Prove A, B e C, compresa quella a cataloghi vuoti |
| 7 | Salvataggio: registro alla versione 4, caricamento dei vecchi salvataggi | `registry.gd`, `world_save.gd` | 3, 5 | Prova 14; un salvataggio di D-181a si carica |
| 8 | Misure: quattro paesi per due anni, servizi spenti e accesi; documenti (D-182, CHANGELOG, rapporto) | `tools/`, `docs/` | tutti | Prova 15; impronta con i servizi spenti identica al passo 0 |

### Criteri di accettazione per passo

Un passo è accettato solo se tutti i suoi criteri sono veri. Il confronto si fa sempre con la baseline del passo 0 (commit 06e3c3d).

| Passo | Criteri di accettazione | Che cosa può cambiare rispetto alla baseline |
|---|---|---|
| 1 | 572 test e più passano; impronte a servizi spenti identiche; `port.learn` con la fonte esplicita; le lezioni delle imprese registrano la fonte `mentor` nel paese di prova | Cambia la fonte delle lezioni (da `work` a `mentor`), non gli esiti: il paese di prova fa crescere le abilità allo stesso modo con ogni fonte. Le lezioni stanno nella prova B (la A non ha imprese che insegnano). *Criterio corretto il 9 dicembre 2026 con l'autorizzazione del committente.* |
| 2 | Prove 3, 5 e 17; nessuno ha più ore impegnate di quelle che ha; impronte a servizi spenti identiche | Prove A, B e C: solo le voci `no_hours` e quelle che ne dipendono, spiegate una per una |
| 3 | Prove 1-8, 13 e 16 (nel paese di prova); il guadagno viene dalle ore fatte | Prove A, B e C: lezioni e voci collegate |
| 4 | Prova 16 nel gioco vero; a servizi spenti `_skills_week` dà livelli identici alla baseline (`saves_off.json`) | Livelli di abilità solo a servizi accesi |
| 5 | Prove 9-11, 18 e 19; a servizi spenti mance, giri al bar e impronte identici | Incassi delle serate solo a servizi accesi |
| 6 | Prova 12, cataloghi vuoti compresi: zero lezioni e zero serate senza chi le offre | Esiti `learn` e `leisure` delle prove A, B e C, che ora nascono da regole e non da probabilità |
| 7 | Prova 14; un salvataggio della baseline (versione 3) si carica e prosegue senza errori; nessuno stato nuovo a servizi spenti | Nessuna |
| 8 | Prove 15 e 20; denaro conservato in ogni risveglio; tempi confrontati con le due serie rifatte sulla macchina scarica | Misure della sezione C, riportate e non giudicate a priori |

**Regole per tutti i passi:**
- con i servizi spenti, ogni passo lascia identica l'impronta dei salvataggi;
- nessuna modifica a D-179 e D-181a;
- il denaro si conserva in ogni prova;
- niente merge e niente pubblicazione.

## Precisazioni tecniche prima dell'implementazione (9 dicembre 2026)

Il committente ha letto per intero la versione rivista e ha chiesto otto precisazioni prima del commit. Questa sezione le risolve. Dove contraddice una parte precedente del documento, vale questa sezione.

### 1. Registro delle ore: unica fonte, con le fasce orarie

- **Responsabilità.** Il registro è l'unica fonte delle prenotazioni. Non legge le ore da `Crew`. Sono `Crew` e le imprese di D-180 a prenotare e a consultare il registro. `Crew.hours_left` diventa una lettura del registro (le ore che una persona ha ancora libere e può dare a quell'impresa) e non fa più conti per conto suo. Così la dipendenza circolare non c'è.
- **Disponibilità di base.** Non viene da `busy()`, ma dalla routine (`Routine.where`), che dipende solo da lavoro, scuola, giorno feriale o festivo e ora. Una persona è disponibile per un intervallo se, secondo la routine, è a casa per tutto l'intervallo, controllato ogni mezz'ora dall'inizio alla fine, e non solo all'inizio. Le attività nel tempo libero di fase 1 (`w.businesses`) e le ore d'arte non sono legate a un orario: entrano nel registro come prenotazioni fisse di inizio settimana, nelle fasce serali, prima di qualunque lezione. `busy()` resta solo per chi lo usa oggi fuori da P2.
- **Fasce.** Ogni settimana di calendario ha sette giorni e, per ogni giorno, quattro fasce: mattina 8-13, primo pomeriggio 13-15, pomeriggio 15-19, sera 19-23. Una prenotazione dice persona, settimana, giorno, fascia e un intervallo orario preciso dentro la fascia (per esempio 15:00-17:00). Una fascia può avere un solo impegno per persona. Due lezioni da due ore non possono quindi cadere nella stessa fascia, anche se il totale della settimana starebbe nel tetto.
- **Tutto o niente.** Per prenotare si cerca, fascia per fascia e partendo dall'inizio di ognuna con passi di mezz'ora, il primo intervallo in cui tutte le persone coinvolte sono disponibili per l'intera durata; se non c'è, la prenotazione non nasce. Una lezione di gruppo occupa per tutti la stessa fascia.

### 2. Scala del tempo

- Il registro lavora per **settimana di calendario**. Un avanzamento del gioco copre `Calendar.weeks()` settimane (oggi due). Le settimane si trattano una alla volta, in ordine: prenotazione, verifica delle presenze, ore fatte, pagamento, rilascio delle ore non usate.
- **Il giorno giocato** è un giorno preciso di una di quelle settimane. Le prenotazioni che cadono in quel giorno e in quella fascia compaiono in `npc_where` e si verificano con la presenza vera, come le serate di oggi. Tutte le altre sessioni delle stesse settimane sono «non viste»: si verificano con la routine e con le prenotazioni, a fine avanzamento.
- **Esempio.** Un ciclo da 2 ore a settimana, in un avanzamento di due settimane, ha due sessioni. Se una cade nel giorno giocato, si vede e conta solo se tutti e due sono davvero lì. L'altra si chiude in blocco.

### 3. Abilità, strada, ciclo

- **L'abilità** da migliorare resta quella che `Skills.choice` sceglie una volta l'anno. P2 non la cambia.
- **La strada** (da solo, familiare, insegnante) si sceglie all'inizio di un ciclo. Rinnovare il ciclo non fa scegliere di nuovo l'abilità.
- **Le lezioni occasionali** rispettano lo stesso tetto di 3 ore a settimana.
- **Un solo insegnante per abilità e per settimana.** Un ciclo è con un insegnante; una lezione occasionale di quell'abilità si può prendere solo nelle settimane senza un ciclo attivo. Così `Skills.learn` riceve una sola chiamata per fonte e per settimana, con il livello di quell'unico insegnante come tetto (`by`), e non serve combinare i livelli di più insegnanti.

### 4. Pubblico delle serate

Nessun modello nuovo di interesse. La scelta del pubblico resta quella di `drop_in` (fama, simpatia, tiro, esclusione di chi è malato, in lutto o fuori casa secondo la routine), con i due soli filtri approvati:
- aver saputo della serata;
- potersi permettere il biglietto, con lo stesso bilancio familiare delle lezioni e di P1 (vedi il punto 7).

Gusti, età e stanchezza non entrano come fattori nuovi. Il punto 3 della sezione B va letto così.

### 5. Versione e salvataggi

- Si versiona solo lo stato delle imprese (`enterprise["work"]` e il registro delle imprese), che passa dalla versione 3 alla 4. Il salvataggio globale non cambia formato.
- Con i servizi spenti lo stato delle imprese di fase 2 non viene creato e nessun campo nuovo viene scritto: le impronte restano quelle della baseline. Lo stesso vale per `estate["gig"]`: i campi facoltativi (organizzatore, biglietto) si scrivono solo quando c'è un organizzatore di fase 2.
- La compatibilità si prova a parte, con un salvataggio della baseline a servizi accesi (versione 3): si carica senza cicli né registro delle ore e prosegue.

### 6. Apprendisti e imprese

P2 non introduce meccanismi propri per assumere, finanziare o aprire imprese. Le prove 7 e 8 verificano solo che le decisioni già previste da D-180 si possano raggiungere attraverso il percorso formativo, senza automatismi né incentivi. Nelle simulazioni dei paesi veri non si chiede un numero minimo di apprendisti o di imprese nate.

### 7. Prezzo delle lezioni collettive e bilancio familiare

- **Prezzo.** La lezione individuale costa quanto la quota di `quote` per le ore dell'insegnante. In una lezione collettiva (da due allievi in su) ogni allievo paga una quota fissa di quel prezzo, `group_share` in `data`: 0,5, deciso dal committente. Con due allievi l'insegnante incassa quanto una lezione individuale, con tre 1,5 volte, con quattro il doppio. È un valore iniziale da osservare nelle simulazioni, non un bilanciamento definitivo. In cambio impara con la fonte `course`, che rende meno di `mentor` sulla pratica e sull'esperienza. È una scelta voluta, e il parametro è uno solo.
- **Conti.** Ogni allievo paga la sua quota all'impresa, con una riga sua nel libro. L'incasso della sessione è la somma delle quote.
- **Bilancio unico.** Lezioni, biglietti e prodotti di P1 usano lo stesso bilancio della famiglia (`Products.budget` e il suo registro `spent`): stessa riserva, stessa quota settimanale, stesso tetto annuale. Non esiste una seconda quota di spesa.

### 8. Misure a cinque anni

La varietà a cinque anni è una misura facoltativa, presa con gli strumenti che esistono già (`five_years.gd` e `collect.gd`) e solo nel paese di prova. La misura obbligatoria del passo 8 resta quella dei quattro paesi veri dopo due anni. La simulazione completa di cinque anni resta a P4.

### Conseguenze sul piano e sulle prove

- **Passo 2:** registro a fasce come unica fonte; `Crew` prenota e legge dal registro.
- **Prova 17:** in più, due prenotazioni nella stessa fascia per la stessa persona sono rifiutate anche se il totale della settimana starebbe nel tetto.
- **Prove nuove:**
  - **21.** Un avanzamento di due settimane tratta ogni settimana una volta sola: due sessioni, due pagamenti, due chiamate a `Skills.learn`, nessuna in più.
  - **22.** Una lezione occasionale di un'abilità non si prenota nelle settimane in cui per quell'abilità c'è un ciclo attivo.
  - **23.** Una lezione collettiva con quattro allievi: ogni allievo paga `group_share` del prezzo individuale, l'insegnante incassa la somma, e il denaro si conserva.
  - **24.** Una famiglia che ha speso la sua quota in prodotti non può pagare lezioni o biglietti oltre quella quota.
  - **25.** Un salvataggio della baseline a servizi accesi (versione 3) si carica e prosegue senza errori.
  - **26.** Un abitante a casa all'inizio di una fascia ma al lavoro prima che finiscano le due ore non riceve una lezione in quell'intervallo.
- **Criteri di accettazione:** il passo 2 aggiunge le prove 21 e 26 e la 17 estesa; il passo 3 aggiunge le prove 22, 23 e 24; il passo 7 aggiunge la prova 25.

### Decisioni finali e congelamento

- `group_share` = 0,5, valore iniziale da osservare.
- Un solo insegnante per abilità e settimana, approvato. Vale anche per le lezioni occasionali: con un ciclo attivo non se ne prenotano; senza ciclo sono possibili, sempre dentro il tetto di 3 ore.
- La disponibilità si controlla per tutto l'intervallo della prenotazione (prova 26).

Con queste decisioni la specifica è congelata. Le modifiche successive passano da una decisione esplicita del committente. L'implementazione procede un passo alla volta: ogni passo si verifica prima che si autorizzi il successivo.

## Calendario e verifica delle lezioni (9 dicembre 2026, prima del passo 3)

Decisioni del committente prese dopo il passo 2, dall'analisi sulle festività. Dove contraddicono una parte precedente del documento, vale questa sezione.

### Festività: settimana di calendario, non giorno giocato

Con un passo di almeno 7 giorni il gioco alterna i giorni giocati: dispari lavorativo, pari festivo (`Calendar.is_holiday`). Ogni giorno giocato rappresenta un'intera settimana, che è tutta lavorativa o tutta festiva. Il registro delle ore conta invece le settimane di calendario, dal lunedì alla domenica, con la domenica festiva. Le due cose non coincidono e non devono coincidere.

1. **Registro.** Resta legato alla settimana di calendario e non cerca di imitare il giorno giocato. Il registro rappresenta la disponibilità settimanale simulata, non una ricostruzione esatta del calendario di lavoro del giorno giocato. È un limite, e il rapporto P2 lo dichiara come tale.
2. **Lezioni.** Si chiudono alla fine della loro settimana di calendario. L'esito è «fatta» oppure «saltata»; pagamento e apprendimento ci sono solo se è fatta.
3. **`npc_where`.** Non si modifica. Una lezione non sposta nessuno e non mostra un abitante in un posto diverso da quello della sua routine. Questo sostituisce, al passo 4, il punto «la lezione in `npc_where`».
4. **Visualizzazione futura.** Se un giorno le lezioni si vedranno, dovranno rispettare il tipo del giorno giocato (lavorativo o festivo) senza reinterpretare le prenotazioni della settimana.
5. **Paese di prova.** È festiva solo la domenica, come nel gioco vero.
6. **Prova.** Con un passo di un giorno, `free_for` del paese vero e `routine_where` danno la stessa risposta, data per data.
7. **Paga dei festivi.** Con un passo di almeno 7 giorni `_payday` resta legato al giorno giocato. P2 non lo tocca.

### Una lezione prenotata non è una lezione fatta

Alla fine della settimana una lezione si considera fatta solo se:
- insegnante e allievi erano disponibili, secondo la routine, per tutto l'intervallo prenotato;
- nessun'altra prenotazione occupa quella fascia per una di quelle persone;
- l'allievo può ancora pagare la sua quota con il bilancio della famiglia.

Se una di queste condizioni manca, la lezione è saltata: niente pagamento, niente apprendimento, e le ore tornano libere con le regole del registro (`missed`).
