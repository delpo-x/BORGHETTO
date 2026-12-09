# Imprese libere, fase 2: servizi eseguibili

Stato: **proposta, in attesa di approvazione. Niente è implementato.**
Segue [IMPRESE_LIBERE.md](IMPRESE_LIBERE.md) e D-179. D-178 resta fuori.

## 1. Risultato atteso

Un'attività mai prevista si descrive come sequenza di mansioni. Il gioco controlla se è possibile, la esegue con persone, ore, strumenti e materiali veri, la fa pagare e la salva. Nessuna riga di codice conosce il suo nome.

**Requisito di architettura.** Nessun catalogo di professioni o attività è una dipendenza del motore. Vale per l'archivio delle 928 voci, per i tipi in `business.json` e per i mestieri in `skills.json`. Regole:

1. `scripts/enterprise/` legge solo capacità, materiali, competenze e ciò che è salvato nella partita.
2. Un test automatico fallisce se quei file nominano un catalogo o un mestiere.
3. La prova obbligatoria gira anche con i tipi di attività vuoti e senza la cartella `tools/professioni`.
4. I test 2 e 3 restano attivi in tutte le fasi successive.

Le capacità e i materiali non sono un catalogo di attività: dicono cosa il mondo sa fare, non quali imprese esistono.

## 2. Analisi richieste

### 2.1 Officine

**Correzione:** avevo attribuito le chiusure alla mancanza di disoccupati. È sbagliato.

Prova: due paesi (semi 11 e 12), officina del giocatore con uno o due addetti assegnati dal primo giorno. Tutte e quattro chiudono entro 12 giornate.

| Voce, a settimana | Valore |
|---|---|
| Vendite | 550-670 € |
| Merci, IVA e pubblicità | circa il 62% delle vendite |
| Resta per paghe e affitto | 210-260 € |
| Paga di un artigiano, valore di partenza | 340 € |

Cause:

- L'officina non ripara niente: riceve una piccola parte della spesa generica delle famiglie.
- Le riparazioni vere vanno sempre ai mestieri iniziali: in media 19 a settimana, 1.140 € compresi i pezzi, per tutto il paese.
- Gran parte del capitale sparisce nelle prime quattro settimane.

Part-time, collaboratori e titolare che lavora riducono i costi, ma non bastano senza lavoro vero. Servono entrambi: ordini reali (§5) e incarichi a ore (§6). Nelle 16 simulazioni di due anni nessun abitante ha aperto un'officina: il problema tocca soprattutto il giocatore.

### 2.2 Chi lascia il proprio lavoro

Prova: otto paesi per 78 giornate, 25 persone che lasciano un posto per aprire un locale.

| Caso | Prima, a settimana | Dopo |
|---|---|---|
| Tre medici | 1.700-2.070 € | 450-650 € |
| Dentista | 1.540 € | 460 € |
| Agente di polizia | 330 € | 690 € |
| Insegnante delle medie | 410 € | 630 € |

13 su 25 guadagnano meno di prima. Importi non corretti per l'inflazione e mediati su circa dieci settimane: la perdita reale è maggiore.

Oggi contano solo età, ambizione, prudenza, risparmi e caso. **Reddito, competenze e stabilità non entrano nella scelta.**

Proposta: confronto tra restare e aprire, uguale per tutti i mestieri.

| Fattore | Dato già presente |
|---|---|
| Reddito attuale | Media di paga, compensi e utili (`estate.income`) |
| Reddito previsto | Libri delle imprese simili; senza imprese simili, ordini non serviti, con più incertezza |
| Competenze | `skills.level` sulle mansioni della nuova attività |
| Costi | Attrezzatura, locale, ore per imparare, reddito perso durante l'avvio |
| Stabilità | Settimane di paghe coperte dalla cassa del datore |
| Aspirazioni | Sogno di avere un'attività, ambizione, curiosità |

La prudenza pesa su incertezza e costi. L'aspirazione può compensare un reddito minore, entro ciò che la famiglia può sostenere. Nessun divieto: un medico può fare il barista, ma il registro conserva il motivo. Prima di lasciare, chi può comincia nel tempo libero.

### 2.3 Android

| Controllo sull'apk di D-179 | Esito |
|---|---|
| Firma | Valida (v2 e v3) |
| Codice delle imprese incluso | Sì |
| Archivio professioni incluso | No, come voluto |
| Compatibilità dichiarata | Android 7 o successivo, solo arm64 |
| Installazione, avvio, salvataggio, velocità | **Non provati**: nessun telefono collegato, nessun emulatore installato |

D-179 non è quindi validato su Android. Prova da fare su un telefono vero: installare sopra la versione precedente, caricare la partita, dormire due volte, dare il preavviso, chiudere dalle app recenti, riaprire. Si misurano avvio, risveglio e memoria.

## 3. Motore delle mansioni

Una **capacità** è un'azione elementare con ingressi tipizzati, condizioni, consumo, effetto e test. Una **mansione** è una capacità con i suoi parametri.

| Capacità | Condizioni | Effetto misurabile |
|---|---|---|
| `travel` | Persona libera, luogo raggiungibile | Ore usate, persona nel luogo |
| `collect` | Consenso del proprietario, posto libero | L'oggetto passa in custodia; la proprietà non cambia |
| `acquire` | Accordo sul prezzo, anche zero | La proprietà passa all'impresa |
| `inspect` | Competenza | Danno, ore e materiali stimati, con errore possibile |
| `clean` | Materiali | Pulizia migliore |
| `repair` | Competenza, attrezzi, pezzi | Usura ridotta; se fallisce, pezzi e ore persi |
| `restore` | Competenza, finitura | Qualità e valore maggiori |
| `make` | Materiali, attrezzi | Materiali consumati, oggetto nuovo |
| `teach` | Allievo presente, insegnante più capace | Competenza dell'allievo |
| `entertain` | Pubblico presente | Bisogno di svago soddisfatto |
| `deliver` | Oggetto in custodia o venduto | Oggetto consegnato |
| `sell` | Oggetto di proprietà, compratore | Oggetto e denaro si scambiano |

Dodici capacità, scelte per poter combinare settori diversi. Cura, difesa legale, indagine, mediazione, noleggio e coltivazione restano fuori: un'idea che le richiede riceve `missing_engine`.

```json
{"id": "srv_9", "v": 2, "need": "broken_thing", "where": "client",
 "steps": [
  {"do": "travel", "to": "client"},
  {"do": "inspect", "on": "thing", "skill": "observation"},
  {"do": "collect", "on": "thing"},
  {"do": "repair", "on": "thing", "skill": "wood"},
  {"do": "restore", "on": "thing", "skill": "painting"},
  {"do": "deliver", "on": "thing", "to": "client"}]}
```

Ore, materiali e attrezzi non si scrivono nel servizio: derivano dall'oggetto, dal danno e dalla bravura. Nessun prezzo fisso.

## 4. Verifica automatica

`compiler.gd` controlla nell'ordine:

1. Capacità e parametri esistono.
2. Ogni passo riceve ciò che serve dai precedenti: non si consegna un oggetto mai ritirato.
3. Alla fine il cliente ha un effetto misurabile.
4. Nessun oggetto di altri resta all'impresa, nessun materiale nasce dal nulla.
5. Competenze, attrezzi, spazio e persone sono disponibili o acquistabili.
6. Limiti di contenuto e titoli obbligatori.

Esiti: `ready`, `missing_means`, `missing_engine`, `invalid`, sempre con la causa. Il controllo si ripete prima di ogni ordine, perché persone e mezzi cambiano.

## 5. Oggetti, ordini e clienti

### Oggetti e materiali

- **Oggetti:** esistono come singoli pezzi solo quando entrano in un ordine o vengono scartati; gli altri restano valori di usura. Ogni pezzo ha proprietario, custode, usura, qualità e luogo.
- **Recupero:** una famiglia che non può o non vuole riparare un oggetto può cederlo e comprarne un altro. Il pezzo scartato è la materia prima del recupero.
- **Materiali:** legno, metallo, tessuto, ricambi elettrici, idraulici, finiture e detergenti, in quantità. Arrivano dalla ferramenta, che li compra da fuori. Prezzi dal mercato.
- **Attrezzi:** cassetta, banco, mezzo di trasporto. Si comprano, si usurano, si rivendono.

### Ordine

`richiesto`, `accettato`, `ritirato`, `in lavoro`, `pronto`, `consegnato`, `pagato`. Uscite alternative: `rifiutato`, `annullato`, `fallito`. Ogni passaggio avviene una volta sola, anche dopo un caricamento.

### Scelta del cliente

- Artigiani attuali e imprese nuove competono per lo stesso oggetto, che viene riparato una volta sola.
- Contano prezzo, bravura, buon nome, distanza e attesa. Il cliente può rinunciare o scegliere fuori paese.
- Prezzo: ore e materiali, corretti da domanda e offerta. Il limite è il costo della riparazione fuori o dell'oggetto nuovo.
- Un'impresa a ordini non riceve anche la spesa generica delle famiglie.

## 6. Imprese, persone e autonomia

- **Competenze:** nascono dalle mansioni svolte, non dal nome del lavoro. Sparisce per le imprese nuove la regola che equipara ogni addetto al responsabile del supermercato.
- **Professione:** gruppo di mansioni salvato con l'impresa. Il nome è solo un'etichetta.
- **Incarichi a ore:** una persona può tenere il suo lavoro e fare ore per un'impresa, entro 48 a settimana in tutto. Valgono per titolare, socio operativo, collaboratore e apprendista. L'apprendista lavora con qualcuno più bravo, rende meno e impara.
- **Paga:** ore al valore di mercato. Il titolare prende ciò che resta, anche zero.
- **Assunzione:** quando gli ordini in coda superano le ore disponibili, l'impresa cerca chi sa fare le mansioni scoperte. Prima ore, poi posto fisso se il lavoro dura.
- **Gestione autonoma:** ogni settimana il titolare accetta o rifiuta ordini, compra materiali, assegna le ore, incassa, paga, decide se cercare aiuto o chiudere. Regole deterministiche, senza IA.
- **Senza locale:** sede vuota, oggetti nel mezzo o in casa, con spazio limitato.

Il giocatore può essere cliente di queste imprese e, negli orari giusti, vedere il titolare arrivare. Creare liberamente la propria impresa resta alla fase 5.

**Anticipi.** La tua prova richiede autonomia e collaboratori, previsti in origine nelle fasi 3 e 5. Qui entra solo il minimo indicato sopra. Formazione completa e specializzazioni restano alla fase 3, le idee nate dagli abitanti alla 4, la fondazione con piani a passi alla 5.

## 7. Prova obbligatoria

### A. Laboratorio itinerante di recupero e restauro

La definizione entra solo nel test, come se l'avesse proposta un abitante. Non sta nei dati o nel codice del gioco.

| Richiesta | Si verifica che |
|---|---|
| Senza locale | Nessuna sede, nessun affitto |
| Recupera oggetti | Ritiro dal residente; proprietà e custodia corrette |
| Ripara | L'usura dell'oggetto vero cambia |
| Strumenti e materiali | Senza, il lavoro non parte; le quantità tornano |
| Competenze diverse | Almeno tre; passi assegnati a persone diverse se serve |
| Incassa | Pagamento dal conto del cliente, una volta sola |
| Assume | Un collaboratore a ore entra per troppo lavoro, non per comando |
| Gestita da un abitante | 26 settimane senza interventi del test |

Restare in attivo non è garantito: se la domanda non basta, chiudere è un esito corretto. Il collaboratore si verifica in uno scenario con molti oggetti rotti; l'equilibrio si misura a parte, nei paesi normali.

### B. Prova cieca

1. Si blocca il codice e si registra il commit.
2. Si scrivono dopo 10 attività ibride nuove. Il committente può proporne quante vuole.
3. Si eseguono senza modificare il codice.
4. Si passa se quelle possibili funzionano e quelle impossibili ricevono la causa giusta. Nessuna deve fingere un risultato.

Se serve una correzione, la prova riparte con 10 attività diverse.

### C. Cataloghi vuoti

A e B si ripetono senza tipi di attività e senza archivio delle professioni.

## 8. Salvataggi

- `enterprise.v` passa da 1 a 2. Si aggiungono ordini, oggetti, scorte e incarichi. `schema_version` resta 1.
- Copia permanente prima della conversione, come in D-179.
- Le attività esistenti continuano con le regole attuali: nessuna viene convertita d'ufficio. Le due regole non valgono mai insieme per la stessa impresa.
- Chiusura, morte o pignoramento: gli oggetti dei clienti tornano ai proprietari; scorte e attrezzi si vendono o si dividono tra i soci.
- Test: salvataggi precedenti a D-179, di D-179 e della partita vera; salva e ricarica in ogni stato di un ordine; conversione ripetuta.

## 9. Tappe

Lavoro su un ramo separato, dietro un interruttore spento. Ogni tappa si chiude solo se la condizione è vera.

| Tappa | Contenuto | File | Si passa quando |
|---|---|---|---|
| 2.0 Base | Salvataggi campione di D-179; prova su telefono; scelta tra restare e aprire | `business.gd`, `enterprise_desk.gd` | Ogni cambio di lavoro ha un motivo registrato; confronto con D-179 |
| 2.1 Mansioni | Capacità e verifica | `capabilities.gd`, `compiler.gd` | Un test per capacità e per causa di rifiuto |
| 2.2 Oggetti | Pezzi, custodia, materiali, attrezzi | `stock.gd` | Quantità e proprietà sempre coerenti |
| 2.3 Ordini | Clienti, esecuzione, prezzo, pagamento | `orders.gd`, `delivery.gd` | Salva e ricarica in ogni stato; concorrenza con gli artigiani |
| 2.4 Persone | Incarichi a ore, competenze, gestione autonoma | `crew.gd`, `manager.gd` | 26 settimane senza interventi |
| 2.5 Prove | A, B e C | `tests/`, `tools/` | Tutte superate |
| 2.6 Paese | Otto paesi per due anni, vecchi salvataggi, telefono | `tools/enterprise_eval` | Soglie del §10 |

L'officina passa al sistema a ordini solo dopo la 2.5, per le nuove aperture. `world.gd` riceve solo chiamate: al massimo 80 righe in più.

Dopo la 2.3 presento un primo risultato. Dopo la 2.6 decidi tu la pubblicazione.

## 10. Soglie

| Misura | Soglia |
|---|---|
| Denaro, oggetti o materiali creati o persi | 0 |
| Ordini pagati due volte o senza effetto | 0 |
| Oggetti di clienti persi | 0 |
| Nomi di attività o mestieri in `scripts/enterprise/` | 0 |
| Persone oltre 48 ore a settimana | 0 |
| Errori di script in due anni | 0 |
| Risveglio più lento | Al massimo 0,5 s in più sul PC; telefono da misurare nella 2.0 |
| Salvataggio più grande | Al massimo 15% in più dopo due anni |
| Soldi medi delle famiglie | Entro il 10% da D-179, altrimenti differenza spiegata |
| Servizi essenziali scoperti | Non più di D-179 |

Poche chiusure non sono un obiettivo. Si misurano durata, utili e cause: il calo da 19 a 5 di D-179 può voler dire che fallire è diventato troppo difficile. Una prova di cinque anni serve nella 2.6 per l'equilibrio lungo.

## 11. Rischi

| Rischio | Risposta |
|---|---|
| Poche riparazioni per un'impresa in più | Recupero e rivendita, lavoro a ore; nessun cliente inventato |
| Gli artigiani attuali perdono lavoro | Misura del loro reddito prima e dopo |
| Sequenze valide ma assurde | Il cliente paga solo per un effetto che gli serve |
| Nome diverso da ciò che il servizio fa | In questa fase il nome deriva dalle mansioni |
| Troppi oggetti nel salvataggio | Pezzi singoli solo quando servono; storia limitata |

## 12. Da approvare

1. Le dodici capacità del §3.
2. La scelta tra restare e aprire del §2.2.
3. Gli anticipi dalle fasi 3 e 5 descritti al §6.
4. La prova cieca del §7.
5. Le tappe e le soglie dei §9 e §10.

### Approvazione (9 dicembre 2026)

Il piano è approvato, con queste condizioni:

- Il lavoro resta separato da D-179 già pubblicata. Nella versione stabile non si attiva da solo: l'interruttore `enterprise.services` in `config.json` è spento.
- Le prove A, B e C sono obbligatorie.
- Il motore non dipende dai cataloghi di mestieri o di imprese, e un test lo controlla sempre.
- Nessuna eccezione nel codice scritta per far funzionare le dieci attività della prova B.
- Ogni rifiuto ha una causa precisa e controllabile: mancano attrezzi, capacità, materiali o domanda, oppure l'effetto non si può simulare.
- Serve una verifica economica e una simulazione di cinque anni che osservi imprese aperte e chiuse, durata media, utili e cassa, insolvenze e debiti, sopravvivenza degli artigiani, concorrenza, distribuzione dei clienti, mestieri lasciati e nuovi.
- Non c'è un numero di fallimenti da raggiungere.
- Il rapporto finale riporta risultati, problemi aperti e confronto con D-179.
- Niente si pubblica senza approvazione.
- Android si prova a parte e non blocca la fase. D-178 resta fuori.
- Le officine lavorano su ordini veri: ricevono richieste, accettano o rifiutano, comprano materiali, fanno le mansioni, consegnano, incassano e si fanno concorrenza.
- Cambiare lavoro è una scelta motivata su sei fattori (reddito atteso, reddito attuale, competenze, costi di formazione e passaggio, stabilità, aspirazioni). Non ci sono divieti e il motivo resta salvato in forma leggibile.
- Le attività ibride non ricevono aiuti artificiali.
- Lo scopo è un'economia che produce attività che nessuno ha previsto, non soltanto un modo migliore di aprire negozi.
