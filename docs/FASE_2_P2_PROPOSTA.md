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
