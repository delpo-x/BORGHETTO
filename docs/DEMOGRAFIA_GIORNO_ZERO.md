# Specifica: demografia del giorno zero

> Riscritta il 23 dicembre 2026 perché l'originale non è stato ritrovato. Può differire dall'originale: le regole non presenti nella conversazione sono indicate come proposte.
> Codice di riferimento: commit `1790c50`, generatore versione 7. Stato: da esaminare, niente di implementato. Revisione 7.2 del 24 dicembre 2026: aggiunti i risultati della misura della versione 7; regole e decisioni invariate rispetto alla 7.1. Tutte le decisioni S1-S9 sono chiuse; lo sviluppo non è autorizzato.
>
> Ogni risultato appartiene a una di tre categorie: **gioco attuale** (versione 7), **prototipo** (fuori dal gioco, solo giorno zero), **da provare** sul generatore definitivo (versione 8). Un risultato del prototipo non vale come prova della versione 8.

## Da dove riprendere

1. La misura della versione 7 è conclusa: sei paesi, 30 anni di gioco, nessun errore (Allegato A).
2. **Decisione aperta:** le soglie di D7 e D8 devono contenere solo il confronto con la versione 7 o anche minimi assoluti? La versione 7 passa da 150 a circa 109 abitanti in 30 anni, quindi un confronto solo relativo accetterebbe un calo simile.
3. Poi si fissano per iscritto le soglie (parte 11.1, passo 2) e si decidono le proposte tecniche della parte 12.
4. Lo sviluppo della versione 8 richiede un'autorizzazione separata.

## 1. Obiettivo

Rendere più credibile la popolazione con cui nasce un paese nuovo:

- più giovani adulti;
- giovani che vivono anche con i genitori, non soltanto da soli;
- adulti soli oltre i 40 anni con una storia di coppia alle spalle;
- abbastanza appartamenti liberi perché il paese possa muoversi.

Vale solo per i paesi nuovi. Le partite esistenti restano come sono (parte 8).

## 2. Situazione attuale

Il generatore crea, nell'ordine: famiglie con figli finché i minorenni bastano, anziani, poi adulti senza figli fino a 150 abitanti. Ogni nucleo occupa un appartamento. Gli appartamenti sono 64 in 17 case.

Il parametro **r** (`min_minors_per_mandatory_place`) è il numero minimo di minorenni per ogni posto di lavoro obbligatorio. I posti sono 59 e r vale 1,0: servono almeno 59 minorenni.

Ne derivano tre limiti:

- i giovani adulti non hanno una quota propria: arrivano da ciò che resta;
- un giovane vive con i genitori solo in pochi casi (mediana 1 per paese);
- un adulto solo è solo e basta: nessun dato dice se è vedovo o divorziato.

## 3. Requisiti

| | Requisito | Stato |
|---|---|---|
| R1 | Da 145 a 155 abitanti; valore a cui puntare: 150 | In vigore (D-027) |
| R2 | Tutti i mestieri obbligatori coperti | In vigore |
| R3 | Almeno 23 giovani fra 18 e 30 anni | **Condizione obbligatoria** |
| R4 | Almeno 5 appartamenti liberi | **Condizione obbligatoria** |
| R5 | Situazione sentimentale secondo l'età, vedi sotto | Regola stabilita |
| R6 | Nessuna modifica alle case, nessun appartamento condiviso | Scelta accolta |
| R7 | Stesso seme, stesso paese | In vigore |
| R8 | Ogni partita conserva la versione del generatore che l'ha creata | **Obbligatorio** |
| R9 | Almeno 51 minorenni | Scelta accolta; sostituisce il minimo di 59 di D-027 quando sarà implementata |
| R10 | Ogni coppia è registrata come fidanzata o sposata | Requisito accolto |

**R5, situazione sentimentale al giorno zero**

| Età | Situazioni ammesse |
|---|---|
| Meno di 30 anni | Single, salvo i genitori |
| Da 30 a 40 anni inclusi | Single, fidanzati o sposati |
| Oltre 40 anni | Sposati, vedovi o divorziati |

R1-R6, R9 e R10 valgono per **ogni singolo paese generato**, non per la media. Un paese che ne manca uno non è valido. Il generatore punta a 150 abitanti; qualunque numero da 145 a 155 è ammesso, senza preferenza per il limite superiore.

L'età non stabilisce da sola se una persona è vedova o divorziata: il metodo è nella parte 7.3.

## 4. Misura

La prima tabella riguarda il generatore attuale; le altre il prototipo, salvo dove indicato.

Ripetuta il 23 dicembre: 200 semi per ogni variante, generatore eseguito fuori dalla partita, cartella dati fittizia, r cambiato solo in memoria. I semi non sono necessariamente quelli della misura precedente, quindi i numeri possono scostarsi di poco.

I valori sono minimo / mediana / massimo. L'ultima colonna conta i paesi che rispettano insieme R3 e R4.

**Generatore attuale, cambiando solo r**

| r | Minorenni | Giovani | Appartamenti liberi | R3 e R4 |
|---|---|---|---|---|
| 1,0 | 59/59/62 | 3/11/23 | 5/14/21 | 1 su 200 |
| 0,9 | 54/54/57 | 3/13/25 | 2/9/18 | 3 su 200 |
| 0,8 | 48/48,5/51 | 6/15/29 | 0/5/12 | 2 su 200 |
| 0,7 | 42/43/45 | 4/17/31 | 0/1,5/6 | 2 su 200 |

Abbassare r non basta: i posti liberati vanno soprattutto ad altri adulti e le case finiscono.

**Prototipo con i giovani e la regola R5 sulle età**

Nessuna coppia sotto i 30 anni, salvo i genitori; nessun appartamento condiviso; circa 60% dei giovani mancanti in famiglia. R3 e R4 sono condizioni di validità: un paese che non le rispetta viene scartato e rigenerato, fino ai 10 tentativi attuali.

| Minorenni minimi | r | Abitanti | Paesi riusciti | Tentativi medi | Giovani | Appartamenti liberi |
|---|---|---|---|---|---|---|
| 59 (D-027) | 1,0 | 150 | 64 su 200 | 4,9 | 23/23/26 | 7/13/19 |
| 59 (D-027) | 1,0 | 155 | 166 su 200 | 4,3 | 23/24/28 | 6/12/17 |
| 54 | 0,9 | 150 | 199 su 200 | 2,3 | 23/24/29 | 6/12/20 |
| 54 | 0,9 | 155 | 200 su 200 | 1,3 | 23/25/29 | 5/9/16 |
| **51** | **0,85** | **150** | **200 su 200** | **1,3** | **23/25/29** | **5/10/16** |
| 48 | 0,8 | 150 | 200 su 200 | 1,1 | 23/25/29 | 5/9/15 |

I tentativi medi riguardano i soli paesi riusciti. La prova a 155 puntava al limite superiore di R1.

**Capienza ed età, con 51 minorenni**

- Nessun nucleo supera 6 persone; quelli pieni sono 3 di mediana, al massimo 8.
- I giovani sono presenti a ogni età da 18 a 30 anni: nella prova senza scarti, in media da 1,5 a 2,3 per ciascuna età.
- I giovani che vivono con i genitori sono 10 di mediana, da 4 a 16.

Il prototipo ha verificato soltanto che non ci siano coppie sotto i 30 anni, salvo i genitori. Non registra ancora sposati, fidanzati, vedovi o divorziati: R5 completa e R10 restano da provare.

**Famiglie e scuole al giorno zero** (minimo / mediana / massimo su 200 paesi)

| | Gioco attuale, 59 minorenni | Prototipo, 51 minorenni |
|---|---|---|
| Famiglie con minorenni | 28/33/42 | 24/28/34 |
| Da 0 a 5 anni | 9/23/35 | 7/19,5/30 |
| Da 6 a 10 anni | 6/18/31 | 9/16/25 |
| Da 11 a 13 anni | 3/9,5/17 | 3/8/16 |
| Da 14 a 17 anni | 1/9/22 | 1/8/16 |
| Donne da 18 a 45 anni | 19/26/37 | 19/30/39 |

Le famiglie con minorenni calano di circa cinque per paese e nessuna fascia di età resta vuota. Il minimo di un solo ragazzo fra 14 e 17 anni esiste già oggi.

La verifica di capienza ed età richiesta per i giovani in famiglia è quindi positiva nel prototipo. Andrà ripetuta sul codice definitivo.

**Persone oltre i 40 anni senza partner, con 51 minorenni:** 4 di mediana fra 41 e 65 anni, 9 dai 66 in su.

**Appartamenti condivisi:** in una prova precedente, con r 0,8 e senza scarti, facevano salire i paesi riusciti da 187 a 195 su 200. Il guadagno era piccolo e non giustifica la complessità.

## 5. Minorenni: da 59 a 51

D-027 richiede almeno tanti minorenni quanti sono i posti obbligatori, cioè 59. **Scelta: il minimo diventa 51** (r 0,85, arrotondato per eccesso), con 150 abitanti.

- 51 è una soglia minima, non un numero fisso: il generatore può produrne di più. Nel prototipo sono stati da 51 a 54, perché si smette di creare famiglie quando il minimo è raggiunto.
- Con 51 sono riusciti 200 paesi su 200, ciascuno con almeno 23 giovani e 5 appartamenti liberi. Con 59 ne riescono 64. Altri 1.800 semi, tutti diversi, sono riusciti (parte 6.1).
- Puntare a 155 abitanti è scartato: aggiunge persone senza una necessità progettuale. Un paese che arriva a 155 resta valido.

**Condizioni perché la scelta sia definitiva:**

1. Il requisito è rispettato da ogni paese generato (D1 e D2).
2. La riduzione non compromette famiglie con figli, scuole e ricambio generazionale durante la simulazione (D8). Il giorno zero dà un'indicazione favorevole; l'andamento nel tempo è stato misurato solo per la versione 7 (Allegato A), non ancora con il minimo di 51.

Finché lo sviluppo non è autorizzato, nel gioco resta in vigore il minimo di 59.

## 6. Regole di generazione

**G1. Famiglie con figli minorenni.** Come oggi, fino ad almeno 51 minorenni.

**G2. Anziani.** Numero come oggi: circa 23.

**G3. Giovani adulti.** Si contano quelli già presenti, compresi i genitori giovani, e si porta il totale fra 23 e 27.

1. La soluzione preferita è la vita con i genitori, per circa il 60% dei mancanti: prima nelle famiglie che hanno posto, poi con coppie fra 46 e 64 anni.
2. La percentuale è un obiettivo, non un obbligo: capienza ed età vengono prima.
3. Gli altri vivono da soli.
4. Un figlio adulto ha almeno 18 anni meno di ciascun genitore e non più di 45 di differenza.
5. Un appartamento non supera mai 6 persone.

**G4. Altri adulti.** Coppie e persone sole da 30 a 64 anni, fino al numero di abitanti. Resta la quota attuale di coppie dello stesso genere, che il prototipo non riproduceva.

**G5. Situazione sentimentale.** Dopo la creazione dei nuclei si applica R5 a tutti gli adulti, compresi genitori soli e nonni che vivono in famiglia.

**G5 bis. Vedovi e divorziati.** Ultimo passo, su età, sesso e coppie già definitivi: si applica la parte 7.3.

**G6. Condizioni di validità.** A quelle attuali si aggiungono R3, R4, R5 e R10. Il minimo di minorenni passa a 51.

**G7. Versione.** `VERSION` passa da 7 a 8.

### 6.1 Se la generazione non riesce

**Oggi.** Il generatore prova 10 volte, ogni volta con un sotto-seme ricavato dal seme del paese e dal numero del tentativo. Se nessuno riesce, il gioco mostra l'errore e si ferma. Il paese non valido non viene salvato. In «Nuova partita» la partita precedente è già stata messa da parte e resta su disco.

**Misura sul prototipo:** 1.800 semi nuovi, nessun fallimento. L'81% riesce al primo tentativo; il caso peggiore al quinto. Se i tentativi fossero indipendenti, dieci fallimenti di fila capiterebbero circa una volta ogni 15 milioni di paesi. È una stima, non una garanzia.

**Regole:**

- le soglie non si abbassano mai da sole;
- un paese non valido non si gioca e non si salva;
- il fallimento è sempre visibile, mai silenzioso;
- lo stesso seme dà sempre lo stesso esito.

**Decisione approvata (S9):**

- I tentativi restano 10.
- Se falliscono tutti, un messaggio chiaro offre due scelte:
  - **«Prova un altro paese»**: genera un nuovo paese con un nuovo seme, mostrato esplicitamente al giocatore. Anche questo paese ha 10 tentativi e le stesse soglie.
  - **«Esci»**: termina senza avviare una nuova generazione.
- Il gioco non cambia seme da solo: serve sempre la scelta del giocatore.
- Il seme precedente e tutti i salvataggi esistenti restano intatti.

## 7. Situazione sentimentale: come si registra

**Vedovi e divorziati.** Oggi `late_partner` indica una persona presente nel salvataggio. Usarlo per un coniuge mai esistito mostrerebbe «Vedova di ?». I due casi restano distinti:

| Caso | Come si registra |
|---|---|
| Vedovo o divorziato dal giorno zero | Stato e **nome** dell'ex coniuge. Nessun collegamento e nessun abitante inventato. |
| Coniuge perso giocando | Collegamento reale `late_partner`, come oggi |

La distinzione è accolta. La forma esatta del dato nuovo, facoltativo, è una proposta tecnica. Se manca, il gioco si comporta come oggi. Serve a scheda e dialogo; non cambia eredità, lutto, soldi o parentele.

**Sposati e fidanzati.** Oggi il generatore assegna soltanto il partner, e quindi non si può verificare se una coppia è sposata. Si usa il sistema matrimoniale esistente:

| Situazione | Come si registra |
|---|---|
| Sposati | Ciascuno ha l'altro come partner, e `wed` indica l'altro per entrambi |
| Fidanzati | Ciascuno ha l'altro come partner, senza `wed` |

Il controllo di validità rifiuta un paese se un legame non è reciproco, oppure se `wed` è presente su uno solo dei due o indica un'altra persona.

La regola vale solo per i paesi di versione 8. In una partita 7 l'assenza di `wed` resta com'è e non viene interpretata né corretta.

### 7.1 Stato civile delle coppie (approvata)

**Le coppie con figli nascono sposate, a qualsiasi età.**

| Età della coppia | Senza figli | Con figli |
|---|---|---|
| Almeno uno sotto i 30 anni | Non ammessa | Sposati |
| Entrambi da 30 a 40 anni | Fidanzati | Sposati |
| Almeno uno oltre i 40, nessuno sotto i 30 | Sposati | Sposati |

- **L'età si valuta su entrambi.** Una coppia senza figli con una persona sotto i 30 non è ammessa, qualunque età abbia l'altra: 28 e 35 anni senza figli, per esempio. Con un figlio, la stessa coppia è ammessa ed è sposata. Se nessuno ha meno di 30 anni e uno ne ha più di 40, i due sono sposati.
- **I genitori sotto i 30 sono l'unica eccezione.** Un genitore solo sotto i 30 resta possibile: non ha un partner e non è una coppia.
- **«Con figli»** significa che nel paese c'è almeno un figlio della coppia, minorenne o adulto.
- **Nessuna data di matrimonio.** Si registra soltanto lo stato civile. Nel codice attuale `wed` contiene solo il coniuge e nessuna regola cerca la data delle nozze.

**Quante coppie riguarda** (prototipo con 51 minorenni, 200 paesi, minimo / mediana / massimo)

| Coppia | Numero per paese | Stato |
|---|---|---|
| Con figli, almeno uno sotto i 30 | 0/4/10 | Sposati |
| Con figli, entrambi da 30 a 40 | 2/7/13 | Sposati |
| Con figli, almeno uno oltre i 40, nessuno sotto i 30 | 7/13/20 | Sposati |
| Senza figli, almeno uno sotto i 30 | 0/0/0 | Non ammessa |
| Senza figli, entrambi da 30 a 40 | 0/0/6 | Fidanzati |
| Senza figli, almeno uno oltre i 40, nessuno sotto i 30 | 5/8/14 | Sposati |

Le coppie senza figli fra 30 e 40 anni mancano del tutto in 141 paesi su 200.

Nessuna percentuale di coppie già sposate: lo stato dipende soltanto da età e figli. In molti paesi non ci saranno fidanzati al giorno zero; le coppie nuove si formeranno giocando.

### 7.2 Persone senza partner

Tre categorie distinte, da non confondere:

| Categoria | Chi | Come si registra |
|---|---|---|
| Single senza storia sentimentale | Fino a 40 anni | Nessun partner, nessun dato in più |
| Vedovi | Oltre i 40 anni | Nessun partner, stato «vedovo» e nome del coniuge |
| Divorziati | Oltre i 40 anni | Nessun partner, stato «divorziato» e nome dell'ex coniuge |

Riguarda da 6 a 22 persone per paese, 14 di mediana. Un paese con una persona oltre i 40 anni senza partner e senza stato non è valido.

**Chi sono** (prototipo con 51 minorenni, 200 paesi)

| | Minimo / mediana / massimo per paese | Quota sul totale |
|---|---|---|
| 41-50 anni | 0/2/7 | 16% |
| 51-65 anni | 0/2/6 | 16% |
| 66-75 anni | 0/4/10 | 28% |
| 76 anni e oltre | 1/5/12 | 40% |
| Donne | 2/7/14 | 53% |
| Uomini | 0/6/13 | 47% |
| Con figli minorenni | 0/2/6 | 16% |
| Con soli figli adulti | 0/2/6 | 15% |
| Senza figli nel paese | 3/9/16 | 69% |

**Conseguenze della ripartizione**

- Con il dato proposto, stato e nome senza collegamento a un abitante, vedovo e divorziato cambiano soltanto i testi di scheda e dialogo. Dalla lettura del codice, eredità, lutto e parentele dipendono da `partner` e `late_partner`, che restano vuoti in entrambi i casi.
- Simulare proporzioni diverse darebbe quindi lo stesso andamento, finché nessuna regola legge il dato nuovo. Le conseguenze sono di credibilità, non di economia o demografia.
- Se in futuro una regola distinguesse i due stati, per esempio con pensioni o assegni, la ripartizione andrebbe riesaminata e misurata.

### 7.3 Scelta tra vedovo e divorziato (approvata)

**Regola di Borghetto, non dato statistico.** Che ogni persona sola oltre i 40 anni abbia una storia matrimoniale è un vincolo del gioco. I dati ISTAT non lo dimostrano: molte persone reali di quell'età non si sono mai sposate. Le tavole servono **esclusivamente** a scegliere tra vedovanza e divorzio.

**Fonte.** ISTAT, Popolazione residente per sesso, età e stato civile al 1° gennaio 2024, provincia di Brescia: <https://demo.istat.it/app/?a=2024&i=POS&l=it>. Confronti e limiti sono nell'Allegato B.

Valori originali, sommati per fascia; chi esce da un'unione civile è contato con i divorziati o con i vedovi:

| Età | Donne divorziate | Donne vedove | Uomini divorziati | Uomini vedovi |
|---|---|---|---|---|
| 41-45 | 2.825 | 432 | 1.688 | 107 |
| 46-50 | 4.706 | 826 | 3.194 | 214 |
| 51-55 | 5.402 | 1.479 | 4.501 | 333 |
| 56-60 | 5.450 | 2.598 | 4.630 | 623 |
| 61-65 | 3.799 | 4.163 | 3.425 | 959 |
| 66-70 | 2.609 | 5.802 | 2.208 | 1.351 |
| 71-75 | 1.617 | 9.079 | 1.406 | 2.071 |
| 76-80 | 1.025 | 11.802 | 734 | 2.587 |
| 81-85 | 546 | 15.040 | 308 | 3.218 |
| 86 e oltre | 268 | 19.984 | 98 | 3.713 |

Il file dati conserva fonte, anno, territorio e i conteggi originali per singolo anno di età, non percentuali arrotondate. Le fasce si ottengono sommando.

**Estrazione**

1. La probabilità di essere vedovo è: vedovi / (vedovi + divorziati), nella fascia di età e per il sesso della persona.
2. Il numero estratto dipende soltanto dal seme del paese (`world_seed`, non il sotto-seme del tentativo), dall'identificativo della persona e da un'etichetta fissa, come `hash([seme, id, "stato_civile"])`. Il gioco usa già questa forma, per esempio per le nozze.
3. Non si usa il generatore casuale comune: l'esito non dipende dall'ordine delle persone né dalle altre estrazioni, e non le modifica.
4. Il nome dell'ex coniuge si sceglie nello stesso modo, con un'etichetta diversa.
5. L'identificativo deve essere definitivo prima dell'estrazione. Oggi è un numero progressivo, `npc_001` e seguenti, assegnato quando la persona viene creata: visitare le persone in un altro ordine non cambia nulla, ma **cambiare l'ordine in cui vengono create** sì. Una modifica di quell'ordine è quindi un cambio di generatore e richiede una versione nuova.
6. L'estrazione avviene una sola volta, alla nascita del paese. Il risultato si salva e non si ricalcola al caricamento o quando la persona invecchia.

**Nessuna quota per paese.** Il numero di vedovi e divorziati non è un obiettivo né una condizione di validità.

**Prova sul prototipo** (200 paesi, 2.753 persone)

| | Esito |
|---|---|
| Persone in ordine inverso, con altre estrazioni in mezzo | Nessuno stato cambiato |
| 40 paesi generati una seconda volta | Stati identici |
| Vedovi sul totale | 60,3%, contro 59,9% atteso |
| Vedovi per paese, minimo / mediana / massimo | 3/8/16 |
| Divorziati per paese, minimo / mediana / massimo | 0/5/12 |

Le mediane sono risultati della simulazione, non obiettivi da imporre. Due paesi su 200 non hanno divorziati e sono validi.

## 8. Compatibilità dei salvataggi

Questa parte è un requisito obbligatorio (R8), non una scelta rinviabile. Senza le regole C1-C6 il nuovo generatore non si pubblica.

### 8.1 Obiettivo

Il nuovo generatore (versione 8) crea soltanto paesi nuovi. Una partita generata con la versione 7 si carica, si gioca e si salva di nuovo restando una partita di versione 7. La sua popolazione non viene rigenerata né corretta secondo le nuove regole demografiche.

`generator_version` indica quindi quale generatore ha creato il paese, non quale versione del gioco ha scritto il file.

### 8.2 Comportamento attuale

- `world_save.gd`, `load_for`: il salvataggio è accettato solo se la sua versione è uguale a quella richiesta. `world.gd` richiede sempre `PopulationGenerator.VERSION`.
- Se il salvataggio è rifiutato, viene rinominato e non cancellato. Il gioco crea poi un paese nuovo, con lo stesso seme quando questo è letto dal file.
- Se è accettato, persone e nuclei vengono dal file: `generate()` non viene chiamata.
- `world.gd`, `save_world`: scrive sempre `PopulationGenerator.VERSION`. Senza correzione, una partita 7 diventerebbe 8 al primo salvataggio.
- Tutti i salvataggi, orario, all'uscita e dopo le azioni, passano da `save_world`. Il file `.bak` è il salvataggio precedente rinominato, non una scrittura separata.
- Al caricamento la versione letta non viene conservata: il mondo caricato non la contiene.

Provato su copie della partita lunga (giornate 47 e 52) e del salvataggio reale (giornata 3): richiedendo la versione 7 si aprono, richiedendo la 8 sono rifiutate. Non è stata provata la prosecuzione della simulazione.

### 8.3 Regole

**C1. Versioni accettate.** Il gioco accetta le versioni di un elenco esplicito, inizialmente 7 e 8. Le altre restano rifiutate e il file viene messo da parte, come oggi.

**C2. Versione d'origine conservata.** La versione letta dal file resta associata al mondo per tutta la sessione ed è quella riscritta a ogni salvataggio. Vale per il salvataggio orario, per quello all'uscita e per il file `.bak`. Solo un paese appena generato riceve `PopulationGenerator.VERSION`. È **una sola proprietà del mondo**, impostata alla generazione o al caricamento e letta da `save_world`. Non si ricostruisce mai dalla versione corrente del gioco. Se manca, il gioco non salva e segnala l'errore, invece di supporre un valore.

**C3. Nessuna conversione.** Il caricamento non cambia età, coppie, nuclei, case, vedovi o divorziati per adeguarli alla versione 8. Gli aggiornamenti già esistenti, come quello delle successioni, restano invariati.

**C4. Campi nuovi facoltativi.** Se la versione 8 aggiunge un dato alle persone o ai nuclei, la sua assenza è valida e produce il comportamento di oggi. In una partita 7 il dato non viene aggiunto né dedotto.

**C5. Copia di riserva.** Prima che il gioco con il generatore 8 salvi per la prima volta una partita 7, conserva una copia **identica byte per byte al file di partenza**.

- **Non è il `.bak`.** Quello viene sostituito a ogni salvataggio. La copia ha un nome proprio, come quelle già fatte dal gioco, per esempio `world.json.pre-demografia-<seme>`.
- **`keep_copy` da sola non basta.** Se un file con quel nome esiste già, risponde che va bene senza confrontarlo. Potrebbe appartenere a un'altra partita con lo stesso seme, a un momento precedente o a una copia interrotta.
- **Controllo.** Dopo la copia si confrontano i due file. Se il nome è già occupato da un file diverso, si usa un nome nuovo e non si sostituisce nulla.
- **Se la copia o il confronto non riescono,** la partita non si avvia, il file originale non viene toccato e il giocatore riceve un messaggio. È più severo di oggi, dove le copie analoghe producono solo un avviso.
- **Una volta sola.** Serve sapere se la copia è già stata fatta. Proposta tecnica: un segno facoltativo nel salvataggio, scritto dal gioco nuovo. Non sostituisce `generator_version`, che resta 7. Se il segno manca, si fa la copia.

**C6. `load_for` resta severa.** L'elenco si controlla in chi la chiama, che le passa poi la versione letta dal file. Così `test_save_of_other_world_is_ignored` resta valido senza modifiche.

### 8.4 Parti condivise con le partite 7

Queste parti servono anche dopo il caricamento. Cambiarle cambierebbe il futuro delle partite esistenti.

| Parte | Vincolo |
|---|---|
| Case in `population.json` (`homes`) | Non togliere, rinominare o ridurre. Anche aggiungerne altera gli appartamenti liberi. |
| `adult_age` | Resta 18. |
| `newborn` e `newcomer` | Stessi sorteggi, nello stesso ordine. |
| Cataloghi di lavori, nomi, tratti, aspetto e abilità | Non modificarli nell'intervento demografico. |

Il parametro r e le quote dei nuclei iniziali sono usati solo in `generate()` e possono cambiare. Se il nuovo generatore richiede più case, serve una decisione a parte.

### 8.5 Verifiche richieste

L'impronta invariata subito dopo il caricamento è necessaria ma non sufficiente: va provata anche la simulazione dopo il salvataggio e il ricaricamento.

Ogni prova usa copie e una cartella dati fittizia. Le impronte dei file originali si controllano prima e dopo.

Partite: copia della partita lunga alla giornata 47, copia alla giornata 52, copia del salvataggio reale.

**Le prove devono isolare la compatibilità.** Il gioco attuale e quello nuovo partono dallo stesso commit e differiscono solo per questo intervento: nessun'altra modifica a codice, dati o impostazioni. Stessa versione di Godot, stesse impostazioni, stesso file di partenza. L'elenco dei file diversi si allega al risultato. Se serve un'altra modifica, la prova si ripete.

Tre percorsi, con la stessa durata totale N + M:

- **A, riferimento:** gioco attuale; N giornate, salvataggio, chiusura, ricaricamento, M giornate.
- **B, prova:** gioco con il generatore 8; stessi passi.
- **C, continuo:** gioco con il generatore 8; N + M giornate senza ricaricare.

| Verifica | Esito richiesto |
|---|---|
| V1. Dopo il caricamento | Persone, nuclei, soldi e data uguali al file |
| V2. Dopo ogni tipo di salvataggio | `generator_version` ancora 7 dopo il salvataggio orario, dopo un'azione e all'uscita, nel file e poi nel `.bak`; 7 anche riaprendo dal solo `.bak` |
| V3. Dopo il secondo caricamento | La partita si apre, versione 7, nessun file messo da parte, nessun paese nuovo |
| V4. A e B dopo N giornate | Stessa impronta |
| V5. A e B dopo N + M giornate | Stessa impronta |
| V6. B e C | Nessuna differenza che il gioco attuale non abbia già |
| V7. Durante le M giornate | Nessun errore di script e nessun problema segnalato dalla prova lunga |
| V8. Salvataggio finale | Si ricarica ancora, sempre come versione 7 |
| V9. Copia di riserva | Esiste, è identica byte per byte al file di partenza e non cambia dopo altri salvataggi |
| V9 bis. Copia, casi difficili | Nome già occupato da un file diverso: nuova copia, il vecchio file resta. Copia impossibile: partita non avviata, originale invariato |
| V10. Paese nuovo | Nasce con versione 8 e la conserva dopo salvataggio e ricaricamento |
| V11. Versioni fuori elenco (6 e 9) | Rifiutate, file messo da parte e non cancellato |

Per V6 si misura prima il gioco attuale con e senza ricaricamento. Se i due risultati differiscono già oggi, la differenza va descritta e non attribuita al generatore.

M deve comprendere almeno un cambio di mese, una nascita e un nuovo arrivo. Se non capitano, si allunga la prova o si dichiara che quei casi non sono coperti.

T1 e T4 partono da un paese nuovo: con la versione 8 cambieranno e servirà un nuovo riferimento. Non dimostrano la compatibilità delle partite 7.

### 8.6 Limite: tornare al gioco vecchio

Una partita 7 salvata dal gioco nuovo resta marcata 7, quindi anche il gioco vecchio potrebbe aprirla. Se nel frattempo sono stati aggiunti dati che non conosce, potrebbe perderli al salvataggio. L'eseguibile vecchio va usato solo con la copia di riserva e con una cartella dati separata.

## 9. Effetti da conoscere

- **D-027.** Il minimo di 51 richiede una nuova decisione in `DECISIONS.md`, da scrivere solo con autorizzazione.
- **Un test esistente va aggiornato.** `test_invariants_hold_on_200_seeds` pretende almeno 57 minorenni e fallirebbe con 51. La modifica segue la regola nuova e va autorizzata a parte.
- **Meno coppie giovani.** Sotto i 30 anni solo i genitori hanno un partner. Le nascite dei primi anni potrebbero cambiare: lo verifica D8.
- **Meno matrimoni nei primi anni.** Oggi le coppie iniziali fino a 40 anni non risultano sposate e metà di loro può celebrare le nozze in partita (`unwed_age` 40, `unwed_pct` 50). Con la parte 7.1 quasi tutte nascono sposate: restano solo i fidanzati, da 0 a 6 coppie per paese, e per la stessa regola solo circa metà potrà sposarsi. Le altre nozze verranno dalle coppie formate giocando. La regola attuale non cambia; D8 registra anche i matrimoni.
- **Risparmi iniziali.** Dipendono dal tipo di nucleo: 8.000 € per una famiglia, 5.000 € per adulti senza figli. Le coppie con un figlio adulto partirebbero come famiglie.
- **Paesi nuovi diversi.** Lo stesso seme darà un paese diverso da quello della versione 7. Anche i riferimenti T1 e T4 andranno rifatti.

## 10. File coinvolti, se lo sviluppo sarà autorizzato

| File | Modifica |
|---|---|
| `population_generator.gd` | Regole G1-G7, compresa G5 bis |
| `population.json` | r e parametri dei giovani; `homes` invariato |
| `world.gd` | Versioni accettate, versione d'origine, copia di riserva, scelta dopo una generazione fallita (S9) |
| `world_save.gd` | Copia di riserva con confronto; `keep_copy` e `load_for` restano come sono |
| `npc_card.gd`, `dialogue.gd` | Frasi per vedovi e divorziati iniziali |
| Regole dei matrimoni | Solo verifica: coppie già sposate al giorno zero |
| Nuovo file dati ISTAT | Conteggi di Brescia 2024 per età e sesso, con fonte e anno |
| Test | Casi nuovi; aggiornamento del minimo di minorenni da 57 a 51 |
| `DECISIONS.md` | Nuova decisione |

## 11. Verifiche del generatore

| Verifica | Esito richiesto |
|---|---|
| D1. 200 semi della misura | Tutti validi, con R1-R6, R9 e R10 rispettati in ciascuno |
| D2. Almeno 1.800 semi diversi | Stesso esito; si registrano i tentativi usati |
| D3. Stesso seme due volte | Stessa impronta |
| D4. Età, parentele e capienza | Nessuna differenza d'età fuori regola, nessun nucleo oltre 6 persone |
| D5. Scheda e dialogo | Frasi corrette per vedovi, divorziati e persone senza il dato |
| D6. 104 e 260 giornate da un paese nuovo | Nessun errore né problema di simulazione |
| D7. Andamento generale nel tempo | Vedi 11.1 |
| D8. Ricambio generazionale | Vedi 11.1 |
| D9. Coppie | Legame reciproco e tabella 7.1 rispettata da ogni coppia, comprese quelle con età miste; per esempio 28 e 35 anni: rifiutata senza figli, sposata con figli |
| D10. Persone senza partner | Le tre categorie della parte 7.2 distinte in dati, scheda e dialogo |
| D11. Estrazione dello stato civile | Stessi stati con persone in ordine diverso e con altre estrazioni in mezzo; invariati dopo salvataggio, ricaricamento e compleanno |
| D12. Dati ISTAT | Conteggi del file uguali alle tavole originali; quota complessiva vicina a quella attesa, senza soglie per paese |
| D13. Generazione fallita | Provocata di proposito: errore visibile dopo 10 tentativi, paese non valido non salvato, soglie invariate. «Prova un altro paese» usa un seme nuovo e lo mostra; «Esci» non avvia generazioni. In entrambi i casi seme precedente e salvataggi esistenti intatti, confrontati con le impronte prima e dopo |

A queste si aggiungono V1-V11 della parte 8.

### 11.1 Prove nel tempo

Una giornata di gioco vale una settimana.

**D7, confronto generale.** Giovani, appartamenti liberi, abitanti totali, famiglie in difficoltà economica, coppie e matrimoni.

**D8, ricambio generazionale.** Famiglie con minorenni, nascite, matrimoni, alunni per ciascuna scuola, ragazzi che diventano adulti, età media, quota di anziani. A 30 anni si osservano anche i figli nati in partita diventati adulti.

| Durata | Anni di gioco | Paesi per versione (proposta) |
|---|---|---|
| 260 giornate | 5 | Almeno 5 |
| 1.040 giornate | 20 | Almeno 5 |
| 1.560 giornate | 30 | Almeno 3 |

**Ordine obbligatorio:**

1. **Fatto il 24 dicembre 2026.** Si misura la versione 7, cioè il gioco attuale, su copie e cartelle dati fittizie. Non richiede modifiche al gioco.
2. Si fissano per iscritto le soglie di D7 e D8, ricavate da quei risultati e dalla loro variazione tra un paese e l'altro.
3. Solo dopo si misura la versione 8, con gli stessi semi. Le soglie non si cambiano più.

**Criteri già fissati, senza numeri:** nessuna scuola resta senza alunni in modo stabile se non accade anche con la versione 7; nascite e famiglie con figli non mostrano un calo continuo che la versione 7 non ha; il paese non invecchia più della versione 7 oltre la soglia. Il calo iniziale dei matrimoni è previsto: si misura, ma da solo non è un esito negativo e non si corregge la regola in anticipo.

### 11.2 Che cosa è già stato provato

| Aspetto | Gioco attuale (v7) | Prototipo | Generatore definitivo (v8) |
|---|---|---|---|
| Giovani, case libere, minorenni | Misurato, 200 semi | Positivo, 200 semi | Da provare: D1, D2 |
| Riuscita della generazione | - | Positiva, 2.000 semi | Da provare: D2, D13 |
| Capienza ed età | - | Positivo | Da provare: D4 |
| Stato civile delle coppie | Non registrato alla generazione | Contate le coppie, stato non registrato | Da provare: D9 |
| Vedovi e divorziati | Dato assente | Estrazione positiva | Da provare: D10-D12 |
| Famiglie e scuole al giorno zero | Misurato | Misurato | Da provare |
| Andamento nel tempo e ricambio | Misurato, 6 paesi per 30 anni (Allegato A) | Non misurabile | Da provare: D7, D8 |
| Partite 7: apertura | Provata su copie | - | Da provare: V1-V11 |
| Partite 7: gioco, salvataggio, ricaricamento | Riferimento da misurare | - | Da provare: V1-V11 |
| Scheda e dialogo a schermo | - | - | Da provare: D5 |

### 11.3 Quando la generazione si considera riuscita

- **Un paese** è riuscito se rispetta tutte le condizioni di validità, senza eccezioni.
- **Il generatore** è accettato se passano D1-D13, comprese le soglie di D7 e D8 fissate in anticipo.
- **L'intervento** si può pubblicare solo se passano anche V1-V11, compresa V9 bis. Un esito negativo sulle partite 7 blocca tutto, anche se la generazione è buona.

## 12. Stato delle decisioni

| | Decisione | Stato |
|---|---|---|
| S1 | Almeno 23 giovani e 5 appartamenti liberi | Accolta: **condizioni obbligatorie** per ogni paese |
| S2 | Minimo di minorenni da 59 a 51 | Accolta, con le due condizioni della parte 5 |
| S3 | Giovani soprattutto con i genitori | Accolta come preferenza, dopo la verifica di capienza |
| S4 | Nessun appartamento condiviso | Accolta |
| S5 | Vedovi e divorziati | Accolta: metodo della parte 7.3, senza quote per paese |
| S6 | Compatibilità rinviabile | **Respinta**: la conservazione della versione è obbligatoria (R8) |
| S7 | Distinzione esplicita tra fidanzati e sposati | Accolta; regola della parte 7.1 **approvata** |
| S8 | Data di matrimonio | Non prevista per ora |
| S9 | Tentativi e scelta dopo una generazione fallita | Accolta: 10 tentativi, poi «Prova un altro paese» o «Esci» (parte 6.1) |

**Proposte tecniche, da non confondere con decisioni prese:** forma del dato per vedovi e divorziati (parte 7); blocco del salvataggio se manca la versione d'origine (C2); segno della copia già fatta e nome della copia (C5); numero di paesi per le prove nel tempo (parte 11.1).

**Verifiche ancora da eseguire:** la misura della versione 7 (D7 e D8) è conclusa; tutto il resto richiede il generatore definitivo. Senza esito positivo le scelte vanno riesaminate.

## 13. Esclusioni

Nessuna modifica a codice o JSON, nessuna migrazione, nessuna prova che scriva sui salvataggi originali, nessun commit o push di codice. Questo documento è nel repository solo per consultazione. Lo sviluppo richiede un'autorizzazione separata.

## Allegato A. Misura della versione 7, 24 dicembre 2026

Solo dati: nessuna soglia fissata, nessuna modifica al gioco.

### A1. Esito

Sei paesi su sei hanno completato 1.560 giornate (30 anni di gioco, una giornata vale una settimana).
Errori: 0. Avvisi: 0. Problemi segnalati: 0. Interruzioni: 0.
Durata: circa 3 ore e mezza, sei paesi in parallelo.

### A2. Come è stata fatta

- Copia isolata del commit 1790c50, cartella dati finta per ogni paese.
- Paesi nuovi, semi 3, 7922, 15841, 23760, 31679, 39598. Tutti generati al primo tentativo, versione 7, servizi spenti.
- Un solo percorso per paese, letto a 260, 1.040 e 1.560 giornate. I tre orizzonti quindi NON sono prove indipendenti.
- Ogni 13 giornate: salvataggio, chiusura, riapertura e confronto (120 volte per paese). Nessuna differenza.
- Controllo del denaro totale a ogni giornata: nessuna differenza.
- Bilancio degli abitanti (nascite, morti, arrivi, partenze): esatto in tutte le giornate.
- Matrimoni misurati uguali a quelli nel registro del gioco, in tutti i paesi.
- Prova preliminare sul seme 3, 26 giornate: con e senza misura il risultato finale è identico.
- Dopo la misura: salvataggio reale e file della partita lunga con impronte invariate; repository fermo a 1790c50, con i soli tre file .png.import già modificati in precedenza.

### A3. Che cosa mostrano i dati (mediana dei sei paesi)

- **a)** La versione 7 perde abitanti: 150 all'inizio, 149 a 5 anni, 120 a 20, 109 a 30. Cala in tutti e sei; a 30 anni si va da 91 a 122.
- **b)** Il calo viene dalle partenze, non dalle morti. In 30 anni: nascite meno morti +6,5; arrivi meno partenze -44,5. Il saldo migratorio è negativo in tutti e sei i paesi, a 20 e a 30 anni.
- **c)** I minorenni scendono da 60 a 54, 20 e 19,5. Le famiglie con minorenni da 35 a 29, 12 e 12. La discesa avviene quasi tutta nei primi 20 anni.
- **d)** I giovani 18-30 salgono e poi scendono: 15,5 all'inizio, 18 a 5 anni, picco di 38 a 15 anni, 28 a 20, 13 a 30. È il gruppo numeroso dei bambini iniziali che cresce.
- **e)** L'età media sale da 32 a 43 anni. Gli anziani (oltre 65) vanno dal 14% al 9%, poi al 12% e al 19%.
- **f)** Le scuole si svuotano a tratti. Nei primi 5 anni nessuna resta senza alunni. In 30 anni capita all'asilo in quattro paesi, alle medie in tre, alle superiori in uno, mai alle elementari. Il periodo più lungo è di 89 giornate (medie, paese 15841). Tutti i periodi si sono chiusi prima della fine.
- **g)** L'economia familiare regge: nessun conto in rosso e quasi nessuna settimana dura. Restano sotto 500 euro 4-6 famiglie su 40-50.
- **h)** Il giorno zero segna 0 coppie sposate, perché la versione 7 non registra i matrimoni iniziali. I confronti sui matrimoni con la versione 8 vanno letti sapendolo.

### A4. Anomalie da valutare (non corrette)

Nessun errore tecnico. Tre comportamenti meritano attenzione:
- **Anomalia 1.** Calo continuo degli abitanti per partenze (punti a e b). La misura conta le partenze ma non ne registra il motivo: la causa non è accertata.
- **Anomalia 2.** Molto ricambio di coppia: in 30 anni 100 coppie nuove e 111 finite, 69,5 matrimoni e 59 finiti, in un paese di 110-150 abitanti. "Finito" comprende morte, partenza e separazione: la misura non le distingue.
- **Anomalia 3.** Scuole senza alunni per periodi fino a 89 giornate, circa un anno e otto mesi di gioco.

### A5. Conseguenza per le soglie

Diversi criteri della specifica sono relativi: la versione 8 non deve andare peggio della 7. Ma la 7 cala e invecchia. Una versione 8 che perdesse un quarto degli abitanti in 30 anni potrebbe quindi superare un confronto solo relativo.
Va deciso se il confronto con la 7 basta o se serve anche un minimo assoluto.
Lo stesso vale per le scuole: poiché anche nella 7 restano vuote a tratti, va definito che cosa significa "in modo stabile".

### A6. Limiti

- Il giocatore è inattivo e le giornate avanzano di notte in notte.
- Sei paesi danno un'idea della variazione, non una stima precisa. Differenze piccole possono dipendere dal caso.
- A 30 anni la distanza tra paesi è ampia: abitanti da 91 a 122, famiglie con minorenni da 6 a 14.

### A7. Tabelle

Una colonna per paese (P + seme). "Scarto" è la deviazione standard tra i sei paesi.
I livelli sono la media delle ultime 52 giornate prima del traguardo; a 0 giornate, il valore iniziale.

#### 0 giornate (0 anni)

**D7, livelli**

| Voce | P3 | P7922 | P15841 | P23760 | P31679 | P39598 | min | mediana | max | scarto |
|---|---|---|---|---|---|---|---|---|---|---|
| Abitanti | 150,0 | 150,0 | 150,0 | 150,0 | 150,0 | 150,0 | 150,0 | 150,0 | 150,0 | 0,0 |
| Giovani 18-30 | 17,0 | 18,0 | 14,0 | 18,0 | 7,0 | 10,0 | 7,0 | 15,5 | 18,0 | 4,6 |
| di cui con i genitori | 7,0 | 1,0 | 3,0 | 4,0 | 2,0 | 2,0 | 1,0 | 2,5 | 7,0 | 2,1 |
| Appartamenti liberi | 17,0 | 14,0 | 14,0 | 20,0 | 15,0 | 12,0 | 12,0 | 14,5 | 20,0 | 2,8 |
| Famiglie | 47,0 | 50,0 | 50,0 | 44,0 | 49,0 | 52,0 | 44,0 | 49,5 | 52,0 | 2,8 |
| Famiglie sotto 500 euro | 0,0 | 0,0 | 0,0 | 0,0 | 0,0 | 0,0 | 0,0 | 0,0 | 0,0 | 0,0 |
| Famiglie con arretrati | 0,0 | 0,0 | 0,0 | 0,0 | 0,0 | 0,0 | 0,0 | 0,0 | 0,0 | 0,0 |
| Famiglie in settimane dure | 0,0 | 0,0 | 0,0 | 0,0 | 0,0 | 0,0 | 0,0 | 0,0 | 0,0 | 0,0 |
| Famiglie in rosso | 0,0 | 0,0 | 0,0 | 0,0 | 0,0 | 0,0 | 0,0 | 0,0 | 0,0 | 0,0 |
| Coppie | 34,0 | 38,0 | 36,0 | 40,0 | 36,0 | 35,0 | 34,0 | 36,0 | 40,0 | 2,2 |
| Coppie sposate | 0,0 | 0,0 | 0,0 | 0,0 | 0,0 | 0,0 | 0,0 | 0,0 | 0,0 | 0,0 |

**D8, livelli**

| Voce | P3 | P7922 | P15841 | P23760 | P31679 | P39598 | min | mediana | max | scarto |
|---|---|---|---|---|---|---|---|---|---|---|
| Famiglie con minorenni | 36,0 | 35,0 | 35,0 | 36,0 | 35,0 | 32,0 | 32,0 | 35,0 | 36,0 | 1,5 |
| Quota di famiglie con minorenni % | 76,6 | 70,0 | 70,0 | 81,8 | 71,4 | 61,5 | 61,5 | 70,7 | 81,8 | 6,9 |
| Minorenni | 59,0 | 59,0 | 60,0 | 60,0 | 60,0 | 60,0 | 59,0 | 60,0 | 60,0 | 0,5 |
| Alunni asilo | 13,0 | 14,0 | 14,0 | 14,0 | 13,0 | 11,0 | 11,0 | 13,5 | 14,0 | 1,2 |
| Alunni elementari | 12,0 | 19,0 | 16,0 | 15,0 | 20,0 | 20,0 | 12,0 | 17,5 | 20,0 | 3,2 |
| Alunni medie | 10,0 | 4,0 | 13,0 | 10,0 | 13,0 | 8,0 | 4,0 | 10,0 | 13,0 | 3,4 |
| Alunni superiori | 13,0 | 8,0 | 7,0 | 10,0 | 6,0 | 12,0 | 6,0 | 9,0 | 13,0 | 2,8 |
| Età media | 30,9 | 32,3 | 32,3 | 30,9 | 33,7 | 33,5 | 30,9 | 32,3 | 33,7 | 1,2 |
| Quota di anziani (oltre 65) % | 8,7 | 15,3 | 14,0 | 10,7 | 14,0 | 16,0 | 8,7 | 14,0 | 16,0 | 2,8 |
| Nati in partita presenti | 0,0 | 0,0 | 0,0 | 0,0 | 0,0 | 0,0 | 0,0 | 0,0 | 0,0 | 0,0 |
| Nati in partita già adulti | 0,0 | 0,0 | 0,0 | 0,0 | 0,0 | 0,0 | 0,0 | 0,0 | 0,0 | 0,0 |

#### 260 giornate (5 anni)

**D7, livelli**

| Voce | P3 | P7922 | P15841 | P23760 | P31679 | P39598 | min | mediana | max | scarto |
|---|---|---|---|---|---|---|---|---|---|---|
| Abitanti | 149,6 | 156,4 | 146,2 | 149,1 | 150,6 | 145,8 | 145,8 | 149,3 | 156,4 | 3,8 |
| Giovani 18-30 | 19,2 | 13,5 | 17,1 | 18,9 | 10,9 | 20,4 | 10,9 | 18,0 | 20,4 | 3,7 |
| di cui con i genitori | 14,4 | 7,0 | 11,2 | 12,1 | 9,8 | 16,8 | 7,0 | 11,6 | 16,8 | 3,4 |
| Appartamenti liberi | 14,3 | 9,9 | 11,9 | 20,6 | 9,6 | 12,1 | 9,6 | 12,0 | 20,6 | 4,1 |
| Famiglie | 48,7 | 52,1 | 49,5 | 41,9 | 51,8 | 50,0 | 41,9 | 49,8 | 52,1 | 3,7 |
| Famiglie sotto 500 euro | 4,6 | 6,5 | 1,4 | 4,3 | 5,5 | 3,5 | 1,4 | 4,4 | 6,5 | 1,8 |
| Famiglie con arretrati | 0,5 | 0,6 | 0,0 | 0,8 | 0,6 | 0,3 | 0,0 | 0,5 | 0,8 | 0,3 |
| Famiglie in settimane dure | 0,1 | 0,0 | 0,0 | 0,1 | 0,0 | 0,0 | 0,0 | 0,0 | 0,1 | 0,0 |
| Famiglie in rosso | 0,0 | 0,0 | 0,0 | 0,0 | 0,0 | 0,0 | 0,0 | 0,0 | 0,0 | 0,0 |
| Coppie | 28,9 | 36,6 | 31,6 | 36,7 | 31,7 | 31,7 | 28,9 | 31,7 | 36,7 | 3,1 |
| Coppie sposate | 9,4 | 11,9 | 10,0 | 4,7 | 4,3 | 4,2 | 4,2 | 7,0 | 11,9 | 3,4 |

**D8, livelli**

| Voce | P3 | P7922 | P15841 | P23760 | P31679 | P39598 | min | mediana | max | scarto |
|---|---|---|---|---|---|---|---|---|---|---|
| Famiglie con minorenni | 27,8 | 30,7 | 27,8 | 31,0 | 31,7 | 26,8 | 26,8 | 29,3 | 31,7 | 2,0 |
| Quota di famiglie con minorenni % | 57,1 | 59,0 | 56,2 | 73,9 | 61,2 | 53,7 | 53,7 | 58,0 | 73,9 | 7,2 |
| Minorenni | 53,7 | 60,7 | 53,8 | 55,1 | 54,5 | 48,4 | 48,4 | 54,1 | 60,7 | 3,9 |
| Alunni asilo | 9,7 | 9,6 | 8,5 | 9,1 | 2,8 | 5,2 | 2,8 | 8,8 | 9,7 | 2,8 |
| Alunni elementari | 19,6 | 23,4 | 18,1 | 17,6 | 19,4 | 17,1 | 17,1 | 18,8 | 23,4 | 2,3 |
| Alunni medie | 6,0 | 14,4 | 11,8 | 9,2 | 12,3 | 9,5 | 6,0 | 10,6 | 14,4 | 2,9 |
| Alunni superiori | 18,4 | 9,6 | 18,6 | 18,2 | 19,8 | 19,8 | 9,6 | 18,5 | 19,8 | 3,9 |
| Età media | 31,5 | 32,5 | 32,6 | 32,4 | 36,2 | 35,2 | 31,5 | 32,5 | 36,2 | 1,9 |
| Quota di anziani (oltre 65) % | 6,1 | 10,2 | 7,7 | 6,0 | 12,3 | 11,7 | 6,0 | 9,0 | 12,3 | 2,8 |
| Nati in partita presenti | 7,5 | 6,7 | 5,0 | 5,0 | 2,3 | 3,8 | 2,3 | 5,0 | 7,5 | 1,9 |
| Nati in partita già adulti | 0,0 | 0,0 | 0,0 | 0,0 | 0,0 | 0,0 | 0,0 | 0,0 | 0,0 | 0,0 |

**Totali accumulati dall'inizio**

| Voce | P3 | P7922 | P15841 | P23760 | P31679 | P39598 | min | mediana | max | scarto |
|---|---|---|---|---|---|---|---|---|---|---|
| Nascite | 8,0 | 10,0 | 5,0 | 6,0 | 3,0 | 4,0 | 3,0 | 5,5 | 10,0 | 2,6 |
| Morti | 5,0 | 8,0 | 11,0 | 9,0 | 6,0 | 7,0 | 5,0 | 7,5 | 11,0 | 2,2 |
| Arrivi | 29,0 | 19,0 | 15,0 | 23,0 | 16,0 | 15,0 | 15,0 | 17,5 | 29,0 | 5,6 |
| Partenze | 32,0 | 13,0 | 13,0 | 22,0 | 13,0 | 16,0 | 13,0 | 14,5 | 32,0 | 7,6 |
| Matrimoni | 16,0 | 15,0 | 15,0 | 7,0 | 6,0 | 9,0 | 6,0 | 12,0 | 16,0 | 4,5 |
| Matrimoni finiti | 7,0 | 3,0 | 4,0 | 2,0 | 2,0 | 3,0 | 2,0 | 3,0 | 7,0 | 1,9 |
| Coppie nuove | 15,0 | 13,0 | 19,0 | 12,0 | 11,0 | 10,0 | 10,0 | 12,5 | 19,0 | 3,3 |
| Coppie finite | 21,0 | 15,0 | 24,0 | 17,0 | 16,0 | 12,0 | 12,0 | 16,5 | 24,0 | 4,3 |
| Ragazzi diventati adulti | 15,0 | 8,0 | 15,0 | 13,0 | 10,0 | 17,0 | 8,0 | 14,0 | 17,0 | 3,4 |
| Saldo nascite meno morti | 3,0 | 2,0 | -6,0 | -3,0 | -3,0 | -3,0 | -6,0 | -3,0 | 3,0 | 3,4 |
| Saldo arrivi meno partenze | -3,0 | 6,0 | 2,0 | 1,0 | 3,0 | -1,0 | -3,0 | 1,5 | 6,0 | 3,1 |

#### 1040 giornate (20 anni)

**D7, livelli**

| Voce | P3 | P7922 | P15841 | P23760 | P31679 | P39598 | min | mediana | max | scarto |
|---|---|---|---|---|---|---|---|---|---|---|
| Abitanti | 110,8 | 136,8 | 107,1 | 121,0 | 119,8 | 121,8 | 107,1 | 120,4 | 136,8 | 10,4 |
| Giovani 18-30 | 30,3 | 41,8 | 24,8 | 26,2 | 28,7 | 28,1 | 24,8 | 28,4 | 41,8 | 6,1 |
| di cui con i genitori | 28,4 | 28,9 | 21,2 | 19,7 | 22,4 | 26,1 | 19,7 | 24,3 | 28,9 | 3,9 |
| Appartamenti liberi | 21,4 | 15,5 | 21,0 | 16,4 | 16,7 | 20,9 | 15,5 | 18,8 | 21,4 | 2,7 |
| Famiglie | 36,3 | 42,7 | 35,0 | 42,6 | 41,2 | 40,1 | 35,0 | 40,6 | 42,7 | 3,3 |
| Famiglie sotto 500 euro | 8,1 | 9,8 | 3,7 | 5,1 | 7,5 | 4,7 | 3,7 | 6,3 | 9,8 | 2,3 |
| Famiglie con arretrati | 0,6 | 1,7 | 0,3 | 0,5 | 1,0 | 0,3 | 0,3 | 0,6 | 1,7 | 0,5 |
| Famiglie in settimane dure | 0,0 | 0,1 | 0,0 | 0,0 | 0,2 | 0,0 | 0,0 | 0,0 | 0,2 | 0,1 |
| Famiglie in rosso | 0,0 | 0,0 | 0,0 | 0,0 | 0,0 | 0,0 | 0,0 | 0,0 | 0,0 | 0,0 |
| Coppie | 25,8 | 35,1 | 29,5 | 33,8 | 26,7 | 26,9 | 25,8 | 28,2 | 35,1 | 3,9 |
| Coppie sposate | 15,5 | 19,8 | 17,0 | 15,9 | 17,9 | 12,9 | 12,9 | 16,5 | 19,8 | 2,4 |

**D8, livelli**

| Voce | P3 | P7922 | P15841 | P23760 | P31679 | P39598 | min | mediana | max | scarto |
|---|---|---|---|---|---|---|---|---|---|---|
| Famiglie con minorenni | 10,0 | 14,0 | 11,9 | 13,0 | 12,0 | 10,2 | 10,0 | 12,0 | 14,0 | 1,6 |
| Quota di famiglie con minorenni % | 27,6 | 32,8 | 34,1 | 30,5 | 29,2 | 25,4 | 25,4 | 29,8 | 34,1 | 3,3 |
| Minorenni | 16,1 | 26,6 | 17,4 | 21,6 | 20,4 | 19,2 | 16,1 | 19,8 | 26,6 | 3,7 |
| Alunni asilo | 2,3 | 5,3 | 3,8 | 1,8 | 4,0 | 5,1 | 1,8 | 3,9 | 5,3 | 1,4 |
| Alunni elementari | 4,3 | 2,3 | 2,7 | 7,9 | 5,7 | 4,1 | 2,3 | 4,2 | 7,9 | 2,0 |
| Alunni medie | 0,6 | 4,4 | 2,5 | 3,8 | 2,1 | 3,8 | 0,6 | 3,1 | 4,4 | 1,4 |
| Alunni superiori | 5,6 | 11,8 | 7,1 | 5,1 | 5,0 | 3,1 | 3,1 | 5,3 | 11,8 | 3,0 |
| Età media | 38,1 | 37,0 | 39,7 | 39,1 | 39,7 | 41,1 | 37,0 | 39,4 | 41,1 | 1,4 |
| Quota di anziani (oltre 65) % | 7,6 | 9,5 | 11,4 | 14,2 | 11,9 | 18,5 | 7,6 | 11,6 | 18,5 | 3,8 |
| Nati in partita presenti | 15,8 | 23,5 | 19,0 | 16,8 | 14,4 | 15,0 | 14,4 | 16,3 | 23,5 | 3,4 |
| Nati in partita già adulti | 3,0 | 2,0 | 3,8 | 2,9 | 0,0 | 0,8 | 0,0 | 2,4 | 3,8 | 1,4 |

**Totali accumulati dall'inizio**

| Voce | P3 | P7922 | P15841 | P23760 | P31679 | P39598 | min | mediana | max | scarto |
|---|---|---|---|---|---|---|---|---|---|---|
| Nascite | 24,0 | 30,0 | 27,0 | 27,0 | 24,0 | 25,0 | 24,0 | 26,0 | 30,0 | 2,3 |
| Morti | 16,0 | 24,0 | 26,0 | 20,0 | 29,0 | 23,0 | 16,0 | 23,5 | 29,0 | 4,6 |
| Arrivi | 57,0 | 43,0 | 41,0 | 61,0 | 46,0 | 44,0 | 41,0 | 45,0 | 61,0 | 8,3 |
| Partenze | 105,0 | 63,0 | 92,0 | 98,0 | 73,0 | 77,0 | 63,0 | 84,5 | 105,0 | 16,2 |
| Matrimoni | 53,0 | 52,0 | 55,0 | 43,0 | 55,0 | 51,0 | 43,0 | 52,5 | 55,0 | 4,5 |
| Matrimoni finiti | 37,0 | 32,0 | 39,0 | 27,0 | 37,0 | 40,0 | 27,0 | 37,0 | 40,0 | 4,9 |
| Coppie nuove | 71,0 | 63,0 | 90,0 | 63,0 | 89,0 | 68,0 | 63,0 | 69,5 | 90,0 | 12,4 |
| Coppie finite | 81,0 | 66,0 | 98,0 | 69,0 | 99,0 | 78,0 | 66,0 | 79,5 | 99,0 | 14,0 |
| Ragazzi diventati adulti | 59,0 | 64,0 | 63,0 | 62,0 | 58,0 | 60,0 | 58,0 | 61,0 | 64,0 | 2,4 |
| Saldo nascite meno morti | 8,0 | 6,0 | 1,0 | 7,0 | -5,0 | 2,0 | -5,0 | 4,0 | 8,0 | 4,9 |
| Saldo arrivi meno partenze | -48,0 | -20,0 | -51,0 | -37,0 | -27,0 | -33,0 | -51,0 | -35,0 | -20,0 | 12,0 |

#### 1560 giornate (30 anni)

**D7, livelli**

| Voce | P3 | P7922 | P15841 | P23760 | P31679 | P39598 | min | mediana | max | scarto |
|---|---|---|---|---|---|---|---|---|---|---|
| Abitanti | 95,7 | 110,1 | 91,4 | 121,5 | 122,1 | 108,0 | 91,4 | 109,0 | 122,1 | 12,7 |
| Giovani 18-30 | 13,1 | 19,8 | 9,5 | 18,5 | 12,2 | 8,5 | 8,5 | 12,6 | 19,8 | 4,6 |
| di cui con i genitori | 9,4 | 15,8 | 8,5 | 12,0 | 7,4 | 7,0 | 7,0 | 9,0 | 15,8 | 3,3 |
| Appartamenti liberi | 20,1 | 17,9 | 8,1 | 16,5 | 14,9 | 22,5 | 8,1 | 17,2 | 22,5 | 5,0 |
| Famiglie | 40,1 | 39,3 | 43,8 | 41,6 | 41,1 | 38,5 | 38,5 | 40,6 | 43,8 | 1,9 |
| Famiglie sotto 500 euro | 7,3 | 6,0 | 5,5 | 4,6 | 2,7 | 4,8 | 2,7 | 5,1 | 7,3 | 1,6 |
| Famiglie con arretrati | 0,3 | 1,1 | 0,4 | 0,4 | 0,3 | 0,6 | 0,3 | 0,4 | 1,1 | 0,3 |
| Famiglie in settimane dure | 0,0 | 0,0 | 0,0 | 0,0 | 0,0 | 0,0 | 0,0 | 0,0 | 0,0 | 0,0 |
| Famiglie in rosso | 0,0 | 0,0 | 0,0 | 0,0 | 0,0 | 0,0 | 0,0 | 0,0 | 0,0 | 0,0 |
| Coppie | 19,2 | 28,0 | 22,6 | 35,0 | 28,7 | 26,4 | 19,2 | 27,2 | 35,0 | 5,4 |
| Coppie sposate | 9,8 | 19,0 | 15,8 | 18,9 | 19,7 | 11,7 | 9,8 | 17,3 | 19,7 | 4,2 |

**D8, livelli**

| Voce | P3 | P7922 | P15841 | P23760 | P31679 | P39598 | min | mediana | max | scarto |
|---|---|---|---|---|---|---|---|---|---|---|
| Famiglie con minorenni | 6,1 | 10,8 | 5,9 | 14,0 | 13,3 | 12,9 | 5,9 | 11,8 | 14,0 | 3,7 |
| Quota di famiglie con minorenni % | 15,3 | 27,5 | 13,4 | 33,7 | 32,5 | 33,5 | 13,4 | 30,0 | 33,7 | 9,3 |
| Minorenni | 15,2 | 18,8 | 11,3 | 21,0 | 28,1 | 20,2 | 11,3 | 19,5 | 28,1 | 5,7 |
| Alunni asilo | 5,0 | 2,2 | 1,1 | 3,1 | 2,6 | 0,8 | 0,8 | 2,4 | 5,0 | 1,5 |
| Alunni elementari | 4,2 | 6,3 | 6,7 | 4,9 | 8,6 | 3,5 | 3,5 | 5,6 | 8,6 | 1,9 |
| Alunni medie | 3,0 | 4,2 | 1,9 | 4,1 | 6,2 | 9,6 | 1,9 | 4,1 | 9,6 | 2,7 |
| Alunni superiori | 1,6 | 4,3 | 1,4 | 5,7 | 8,4 | 5,6 | 1,4 | 5,0 | 8,4 | 2,7 |
| Età media | 42,7 | 41,7 | 46,1 | 43,9 | 39,5 | 44,9 | 39,5 | 43,3 | 46,1 | 2,3 |
| Quota di anziani (oltre 65) % | 16,3 | 18,5 | 22,6 | 20,5 | 16,9 | 20,2 | 16,3 | 19,3 | 22,6 | 2,4 |
| Nati in partita presenti | 15,2 | 19,8 | 12,8 | 22,0 | 23,7 | 12,4 | 12,4 | 17,5 | 23,7 | 4,8 |
| Nati in partita già adulti | 3,0 | 9,0 | 6,0 | 8,0 | 3,8 | 3,0 | 3,0 | 4,9 | 9,0 | 2,6 |

**Totali accumulati dall'inizio**

| Voce | P3 | P7922 | P15841 | P23760 | P31679 | P39598 | min | mediana | max | scarto |
|---|---|---|---|---|---|---|---|---|---|---|
| Nascite | 34,0 | 40,0 | 34,0 | 37,0 | 38,0 | 27,0 | 27,0 | 35,5 | 40,0 | 4,6 |
| Morti | 21,0 | 30,0 | 30,0 | 28,0 | 39,0 | 34,0 | 21,0 | 30,0 | 39,0 | 6,0 |
| Arrivi | 75,0 | 75,0 | 68,0 | 78,0 | 83,0 | 83,0 | 68,0 | 76,5 | 83,0 | 5,7 |
| Partenze | 143,0 | 126,0 | 128,0 | 116,0 | 107,0 | 119,0 | 107,0 | 122,5 | 143,0 | 12,3 |
| Matrimoni | 70,0 | 68,0 | 85,0 | 60,0 | 88,0 | 69,0 | 60,0 | 69,5 | 88,0 | 10,8 |
| Matrimoni finiti | 60,0 | 48,0 | 70,0 | 42,0 | 67,0 | 58,0 | 42,0 | 59,0 | 70,0 | 10,8 |
| Coppie nuove | 101,0 | 84,0 | 131,0 | 89,0 | 138,0 | 99,0 | 84,0 | 100,0 | 138,0 | 22,3 |
| Coppie finite | 115,0 | 94,0 | 144,0 | 94,0 | 143,0 | 107,0 | 94,0 | 111,0 | 144,0 | 22,6 |
| Ragazzi diventati adulti | 64,0 | 80,0 | 71,0 | 72,0 | 69,0 | 68,0 | 64,0 | 70,0 | 80,0 | 5,4 |
| Saldo nascite meno morti | 13,0 | 10,0 | 4,0 | 9,0 | -1,0 | -7,0 | -7,0 | 6,5 | 13,0 | 7,6 |
| Saldo arrivi meno partenze | -68,0 | -51,0 | -60,0 | -38,0 | -24,0 | -36,0 | -68,0 | -44,5 | -24,0 | 16,4 |

#### Andamento ogni 5 anni, valore del giorno, mediana dei sei paesi

| Anno | Abitanti | Giovani | Minorenni | Fam. con min. | Nascite nei 5 anni | Età media |
|---|---|---|---|---|---|---|
| 0 | 150,0 | 15,5 | 60,0 | 35,0 | - | 32,3 |
| 5 | 149,0 | 19,0 | 52,5 | 29,0 | 5,5 | 32,8 |
| 10 | 144,5 | 30,0 | 40,0 | 23,0 | 8,0 | 34,1 |
| 15 | 127,5 | 38,0 | 24,0 | 14,5 | 5,0 | 37,3 |
| 20 | 118,5 | 27,0 | 20,0 | 11,5 | 8,0 | 39,6 |
| 25 | 113,5 | 18,5 | 19,5 | 11,0 | 5,5 | 41,4 |
| 30 | 108,0 | 11,0 | 19,0 | 11,5 | 2,5 | 43,7 |

#### Periodi con scuola senza alunni (giornata inizio-fine)

- asilo, paese 7922: 759-825 (67)
- asilo, paese 15841: 1375-1383 (9)
- asilo, paese 23760: 948-951 (4); 1269-1285 (17)
- asilo, paese 39598: 1399-1427 (29); 1487-1521 (35)
- medie, paese 3: 967-1007 (41); 1376-1440 (65)
- medie, paese 7922: 1175-1241 (67)
- medie, paese 15841: 1239-1327 (89)
- superiori, paese 7922: 1440-1455 (16)

## Allegato B. Vedovi e divorziati, dati ISTAT

> 23 dicembre 2026. Metodo **approvato** e inserito nella parte 7.3 della specifica dalla revisione 6. Questo documento resta come fonte, confronti e limiti. Nessuna quota per paese.
> Nato come proposta quando la specifica era alla revisione 5. In caso di differenze vale la specifica.

### B1. Fonte

ISTAT, Popolazione residente per sesso, età e stato civile al 1° gennaio 2024: <https://demo.istat.it/app/?a=2024&i=POS&l=it>. File scaricati: province, regioni e ripartizioni, datati 10 dicembre 2024.

| Territorio | Residenti |
|---|---|
| Provincia di Brescia | 1.260.955 |
| Lombardia | 10.012.054 |
| Italia (somma delle ripartizioni) | 58.971.230 |

Controlli superati: ogni riga corrisponde ai propri totali; la somma delle età corrisponde al totale; l'Italia calcolata dalle regioni è uguale a quella calcolata dalle ripartizioni.

**I dati sono abbastanza dettagliati:** singolo anno di età fino a 99, poi 100 e oltre, separati per sesso. Nel gruppo più piccolo usato qui, uomini di Brescia fra 41 e 45 anni, i vedovi e divorziati sono 1.795.

Le persone uscite da un'unione civile sono contate con i divorziati o con i vedovi. Sono pochissime.

### B2. Due calcoli diversi

**A. Quanti hanno alle spalle un matrimonio finito**, tra chi non è legalmente sposato né unito civilmente.

| Età | Donne Brescia | Donne Lombardia | Donne Italia | Uomini Brescia | Uomini Lombardia | Uomini Italia |
|---|---|---|---|---|---|---|
| 41-45 | 22% | 19% | 17% | 10% | 8% | 8% |
| 46-50 | 35% | 29% | 28% | 17% | 15% | 14% |
| 51-55 | 46% | 41% | 40% | 27% | 24% | 22% |
| 56-60 | 55% | 52% | 51% | 36% | 34% | 33% |
| 61-65 | 65% | 63% | 63% | 44% | 42% | 42% |
| 66-70 | 74% | 73% | 73% | 49% | 50% | 51% |
| 71-75 | 83% | 82% | 82% | 56% | 56% | 60% |
| 76-80 | 88% | 88% | 88% | 65% | 67% | 70% |
| 81-85 | 90% | 91% | 91% | 72% | 76% | 78% |
| 86 e oltre | 91% | 91% | 92% | 84% | 87% | 87% |

**B. Quanti sono vedovi, tra vedovi e divorziati.** Gli altri sono divorziati.

| Età | Donne Brescia | Donne Lombardia | Donne Italia | Uomini Brescia | Uomini Lombardia | Uomini Italia |
|---|---|---|---|---|---|---|
| 41-45 | 13% | 14% | 15% | 6% | 8% | 8% |
| 46-50 | 15% | 16% | 19% | 6% | 7% | 8% |
| 51-55 | 21% | 21% | 25% | 7% | 8% | 10% |
| 56-60 | 32% | 32% | 37% | 12% | 12% | 15% |
| 61-65 | 52% | 50% | 54% | 22% | 22% | 25% |
| 66-70 | 69% | 68% | 71% | 38% | 39% | 41% |
| 71-75 | 85% | 82% | 84% | 60% | 60% | 61% |
| 76-80 | 92% | 91% | 92% | 78% | 78% | 78% |
| 81-85 | 96% | 95% | 96% | 91% | 90% | 90% |
| 86 e oltre | 99% | 98% | 98% | 97% | 96% | 96% |

Nel calcolo B Brescia, Lombardia e Italia differiscono al massimo di 5 punti. Entrambi gli stati compaiono a ogni età. Donne e uomini sono molto diversi: tra 61 e 65 anni è vedova una donna su due, ma poco più di un uomo su cinque.

### B3. Differenza rispetto alla regola del gioco

La regola approvata dice che oltre i 40 anni nessuno è single senza una storia sentimentale. Nei dati reali molti lo sono, almeno come matrimonio: applicando il calcolo A alle persone sole del prototipo, circa il **38%** non sarebbe mai stato sposato.

Per rispettare la regola serve quindi il calcolo **B**: tutti hanno una storia e i dati aiutano solo a scegliere quale. Nel gioco ci saranno più vedovi e divorziati che nella realtà. È una scelta progettuale già presa, non un errore dei dati.

### B4. Metodo approvato

1. Riferimento: calcolo B, provincia di Brescia, per sesso e per le dieci fasce d'età.
2. Ogni persona sola oltre i 40 anni riceve lo stato con una scelta casuale legata al seme del paese, usando la probabilità della sua fascia.
3. Nessuna quota per paese: il totale di vedovi e divorziati varia liberamente. Non diventa una condizione di validità.
4. Stesso seme, stesso risultato.
5. Le probabilità stanno in un file di dati, con fonte e anno, non nel codice.

**Effetto sulle persone sole di 200 paesi del prototipo** (50 estrazioni per paese)

| | Minimo / mediana / massimo |
|---|---|
| Vedovi per paese | 1/8/18 |
| Divorziati per paese | 0/5/14 |

In media il 60% è vedovo e il 40% divorziato. Con i dati della Lombardia i vedovi sarebbero il 59%, con quelli dell'Italia il 61%: la scelta del territorio cambia poco. I paesi senza divorziati sono lo 0,2%, quelli senza vedovi nessuno.

### B5. Limiti

- ISTAT misura lo stato civile legale. Convivenze e fidanzamenti finiti non risultano.
- I separati non ancora divorziati risultano coniugati: i matrimoni finiti sono quindi sottostimati.
- «Non sposato» non vuol dire «senza partner». Un divorziato o un vedovo può avere un nuovo compagno: ISTAT non lo distingue in queste tavole, mentre nel gioco si tratta di persone sole. L'effetto sulla ripartizione non è misurabile da qui.
- La probabilità esatta «vedovo o divorziato, dato che è senza partner» non si può quindi ricavare da queste tavole. Il calcolo B ne è un'approssimazione.
- Un paese ha circa 14 persone in questa situazione: singoli paesi si discosteranno molto dalle medie, ed è voluto.
- Il calcolo usa il prototipo. Andrà ripetuto sul generatore definitivo.

### B6. Esito

Metodo accolto. Le probabilità non sono quote e i valori mediani della parte 4 sono risultati della simulazione, non obiettivi. Lo sviluppo resta non autorizzato.
