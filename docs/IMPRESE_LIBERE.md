# Imprese libere: piano tecnico di migrazione

Stato: **fasi 0 e 1 approvate e realizzate (D-179).** Le fasi successive richiedono ognuna un piano approvato dal committente. [Piano della fase 2](FASE_2_SERVIZI.md): in attesa di approvazione.
Obiettivo: [SPECIFICA_ECONOMIA_DINAMICA.md](SPECIFICA_ECONOMIA_DINAMICA.md). Nel seguito «spec.» rimanda ai suoi paragrafi.

## 1. Fattibilità

La specifica è realizzabile in Godot 4 senza riscrivere il gioco, con un confine preciso:

- **Illimitato:** idee, nomi, combinazioni, professioni, forme di organizzazione.
- **Finito, ma estendibile:** gli effetti sul mondo. Un servizio può agire solo su cose che il gioco simula: soldi, oggetti, usura, salute, bisogni, competenze, relazioni, luoghi, tempo.
- **Ogni effetto di tipo nuovo richiede codice e un test.** Le combinazioni di effetti esistenti non richiedono codice. La frase della specifica «senza che ogni nuova possibilità debba essere aggiunta manualmente» è quindi vera per le combinazioni, non per le capacità di base.

Un limite resta aperto: il programma può controllare cosa fa un servizio, non se un nome inventato dall'IA lo descrive bene. Rimedio al §4.3; riduce il rischio, non lo azzera.

## 2. Codice attuale rispetto alla specifica

### Riutilizzabile

| Parte | Uso |
|---|---|
| `economy/purse.gd`, conti in `economy["accounts"]` | Denaro sempre spostato fra due conti |
| `economy/market.gd`, `labour.gd` | Prezzi e paghe di equilibrio |
| `economy/chains.gd`: `pull`, `rate`, `fame` | Scelta del cliente per bravura, buon nome e distanza |
| `simulation/skills.gd`: `learn`, `level`, `predisposition` | Già indipendenti dal mestiere; valgono per abitanti e giocatore |
| `simulation/work_calendar.gd` (D-178, non pubblicato) | Orari e turni |
| `plans/checker.gd`, `planner.gd`, `runner.gd` | Piani a passi; provati solo su un mondo finto |
| `ai/`: schema JSON, catena dei fornitori, Ollama, `content_guard` | Proposte strutturate e filtrate |
| `world/art_desk.gd` | Esempio di funzione grande tenuta fuori da `world.gd` |

### Incompatibile

| Dove | Problema | Rimedio | Fase |
|---|---|---|---|
| `business.gd`: record | L'id è il locale; un solo proprietario | Impresa con id proprio, sede e quote separate | 1 |
| `hiring.gd`: `reserve_weeks` 8; `business.json`: `capital_weeks` 4 | Con il solo capitale iniziale non si assume | Regola di avvio dedicata | 1 |
| `hiring.gd`: `let_go` | Licenzia il titolare dalla propria impresa | Il titolare non è un dipendente: senza cassa non ritira | 1 |
| `world.gd`: `_open_business` | Non ricontrolla il locale occupato | Controllo nel registro | 1 |
| `world.gd`: `_type_wage`, `_business_rents` | Errore se il tipo non esiste più | Definizione salvata con l'impresa | 1 |
| `villager_money.gd`: `vat`; `_draw_profits` | Riconoscono le imprese dai prefissi `loc_`, `bld_` | Domanda al registro | 1 |
| `chains.gd`: `sellers` | Ogni impresa nuova vende «lusso» generico | Vendite per bisogno coperto | 2 |
| `_settle_shops` | Le forniture sono solo soldi: nessun magazzino d'impresa | Ricette con materiali e quantità | 2 |
| `skills.gd`: `trade` | Ogni `_staff` vale come responsabile di supermercato | Competenze prese dalla professione | 3 |
| `work_calendar.json` | Il personale nuovo ha orari d'ufficio | Orari presi dal servizio | 3 |
| Campo `job` della persona | Un lavoro a testa | Incarichi a ore, con `job` come principale | 3 |
| `checker.gd`: `holds` | Nessun fatto o obiettivo d'impresa | Fatti nuovi, ognuno con un test | 5 |
| `world_save.gd`: `load_for` | Rifiuta ogni altra `schema_version`; non esistono migrazioni | Sezione con versione propria (§6) | 1 |

Dei 58 mestieri iniziali, 21 sono nominati nel codice (polizia, medico, avvocato...). **Restano dove sono.** Si sostituiscono solo quando una fase tocca quella funzione, chiedendo una capacità («chi può curare?») invece di un nome.

## 3. Struttura proposta

Logica pura in `scripts/enterprise/`, senza scena di gioco. Un solo ponte verso il mondo: `world/enterprise_desk.gd`. `world.gd` riceve chiamate, non regole nuove.

| File | Compito | Spec. |
|---|---|---|
| `registry.gd` | Id, definizioni, versioni, ricerca | 14 |
| `migrate.gd` | Conversione dei salvataggi | 14.4 |
| `enterprise.gd` | Imprese, sedi, soci, quote, organizzazioni | 8, 12 |
| `books.gd` | Contabilità per voce | 10 |
| `capabilities.gd` | Elenco delle capacità eseguibili | 7.3 |
| `compiler.gd` | Da proposta a definizione, oppure no con una causa | 7 |
| `delivery.gd` | Esegue i servizi: ore, materiali, effetti, pagamento | 7.2 |
| `professions.gd` | Mansioni, professioni, titoli, specializzazioni | 9 |
| `need_board.gd` | Raccoglie la domanda non servita | 4 |
| `opportunity.gd` | Stima interna e scelta personale | 5 |
| `inventor.gd` | Idee procedurali, senza IA | 6 |
| `evolution.gd` | Ampliamenti, cambi, vendite, eredità, fallimenti | 11 |

Dipendenze in una sola direzione: `world.gd`, `enterprise_desk.gd`, moduli, `registry.gd`. L'IA sta in `scripts/ai/enterprise_advisor.gd` e consegna solo proposte al `compiler`.

### Dati

```json
{"id": "ent_12", "name": "...", "founded": 340, "state": "open", "account": "ent_12",
 "owners": [{"who": "npc_031", "share": 6000}, {"who": "npc_077", "share": 4000}],
 "sites": ["site_4"], "services": ["srv_9"], "roles": [{"prof": "prof_3", "hours": 20}],
 "fame": 60, "debts": [], "history": [{"day": 340, "what": "founded"}]}
```

Quote in decimillesimi: la somma è sempre 10000. `sites` può essere vuoto. Soldi d'impresa e soldi di famiglia sono conti diversi.

## 4. I tre rischi indicati dal committente

### 4.1 Eseguire i servizi, non solo descriverli

Un servizio è una sequenza di **capacità**. Ogni capacità ha dati in ingresso tipizzati, controlli, effetti e un test.

```json
{"id": "srv_9", "v": 1, "need": "broken_things", "where": "client_home",
 "steps": [{"do": "travel", "to": "client"}, {"do": "repair", "on": "client_item", "hours": 2, "skill": "mechanics"},
           {"do": "teach", "skill": "mechanics", "hours": 1}],
 "uses": [{"item": "spare_part", "n": 1}], "tools": ["toolbox"], "origin": "procedural"}
```

Nell'esempio, riparazione a domicilio con lezione: il servizio non esiste in nessun elenco, ma è eseguibile. L'oggetto torna sano, il cliente impara, le ore si consumano, i soldi cambiano conto.

| Capacità iniziale | Base nel gioco |
|---|---|
| Comprare, vendere, pagare | Conti, mercato |
| Riparare, mantenere | Usura (`wear`) |
| Insegnare | `skills.learn` |
| Assistere | `care` |
| Spostarsi, trasportare persone e merci | Taxi e corrieri, da generalizzare |
| Allenare | Abilità fisiche |
| Svago, incontro | Bisogni e relazioni |
| Produrre, trasformare, assemblare | **Da costruire**: magazzino e ricette |
| Noleggiare | **Da costruire**: oggetto prestato con scadenza |
| Appuntamenti, prenotazioni | **Da costruire** per i servizi; i piani hanno già le prenotazioni |
| Scoprire informazioni | **Da costruire**: fatti, indizi e segreti già simulati; serve a un investigatore |
| Mediare | **Da costruire**: rapporti fra due persone; serve a un consulente matrimoniale |
| Consulenza | **Da costruire**: serve un effetto misurabile, per esempio un costo o un rischio ridotto |

Il dettaglio di ciò che si può riusare va confermato capacità per capacità all'inizio della fase 2.

**Regola contro la finzione:** un servizio senza almeno un effetto misurabile sul cliente non apre.

### 4.2 Professioni senza casi speciali

- **Mansione** = un passo di servizio con la sua competenza.
- **Professione** = gruppo di mansioni con id `prof_N`. Nasce dai servizi dell'impresa; se ne esiste già una simile, si riusa.
- Assunzioni, formazione, paga e calendario leggono la definizione, mai il nome.
- Un campo di competenza nuovo è una miscela pesata di quelli esistenti: si impara subito con le regole attuali.
- **Specializzazione:** nasce quando una persona accumula esperienza su una parte delle mansioni.
- **Professioni regolamentate:** un passo che cura, difende in giudizio o fa atti notarili richiede il titolo esistente, qualunque nome abbia il servizio.

### 4.3 Prestazioni e IA

Misura esistente: interprete locale, mediana 16 s e massimo 30 s su GTX 1050 Ti. Quindi:

- Bisogni raccolti per quartiere e per tipo durante il conto settimanale, non persona per persona con l'IA.
- Idee procedurali per pochi candidati a settimana, a rotazione.
- IA: una richiesta alla volta, al massimo 2 per giornata giocata, solo per casi promettenti. Il gioco non aspetta mai.
- La risposta entra in gioco solo al cambio di giornata e resta nel salvataggio. Le prove con seme ripetibile girano con l'IA spenta.
- Sul telefono non c'è modello locale: generazione procedurale.
- Ogni risultato promesso dall'IA deve indicare il passo che lo produce. Promessa senza passo: idea non realizzabile. Senza IA, il nome nasce dai passi.

### Idee non realizzabili

| Stato | Significato |
|---|---|
| `ready` | Tutte le capacità e risorse ci sono |
| `missing_means` | Mancano soldi, attrezzi, titolo o persone: può diventare un piano |
| `missing_engine` | Manca una capacità del motore: resta progetto o aspirazione |

Le mancanze del motore finiscono in un registro con conteggio. È l'elenco, ordinato per richiesta, delle capacità da programmare dopo.

## 5. Vincoli del gioco che restano validi

- Prezzi e paghe dall'equilibrio di mercato: nessun prezzo fisso nelle definizioni.
- Il giocatore vede i costi, non i guadagni futuri (D-163). La stima serve solo agli abitanti.
- Ricchezza e successo non danno bonus alle relazioni (D-172). Il buon nome dell'impresa vale solo per i clienti.
- Il motore deterministico decide, non l'IA.
- Limiti di contenuto, applicati dal `compiler` a ogni fonte: nessun contenuto sessuale o romantico con minori di 18 anni, nessuna violenza sessuale.
- Tempo: una giornata giocata è configurabile, da un giorno a due mesi. Due settimane sono un caso, quindi tutto si calcola in giorni di paese.

**Manodopera.** Un paese parte con circa 150 abitanti e 3 disoccupati: è il limite più stretto alla nascita di imprese. Proposta: attività a ore, iniziate nel tempo libero, e preavviso prima di lasciare un posto. Così un'idea può nascere senza svuotare i servizi.

## 6. Salvataggi

1. Sezione nuova `enterprise` con versione propria. `schema_version` resta 1, perché oggi un numero diverso fa rifiutare il salvataggio.
2. Prima della conversione, copia permanente del file. Il `.bak` attuale non basta: viene sovrascritto al salvataggio successivo.
3. Ogni vecchia attività diventa impresa, sede e servizio. **Il conto `loc_...` e il lavoro `loc_..._staff` conservano il nome**: nessun soldo si sposta e nessun dipendente perde il posto.
4. Tipo sconosciuto: impresa `suspended`, dati originali conservati, avviso nel registro. Mai cancellazione silenziosa.
5. Ogni definizione è copiata nel salvataggio: cambiare i cataloghi non la tocca.
6. Convertire due volte dà lo stesso risultato.

| Rischio | Prova |
|---|---|
| Soldi persi o doppi | Totale dei conti identico prima e dopo |
| Dipendenti orfani | Ogni lavoro assegnato esiste nel registro |
| Ritorno a una versione vecchia del gioco | Non supportato dopo la conversione: si usa la copia |
| File troppo grande | Storia limitata, imprese chiuse riassunte; misura dopo due anni |
| Numeri diventati decimali nel JSON | Lettura tipizzata e prova salva-ricarica |

## 7. Tappe

Differenze dalla roadmap della specifica: una **prova verticale** alla fine della fase 2, per sapere presto se il modello regge; i piani liberi (tappe C e D di [PIANI_LIBERI.md](PIANI_LIBERI.md)) sono un requisito della fase 5. Si passa avanti solo se la colonna finale è vera.

| Fase | Lavoro | File principali | Peso | Si passa quando |
|---|---|---|---|---|
| 0. Base | Semi fissi, 4 paesi per 2 anni; salvataggi campione; tempi e dimensioni | `tools/` | Piccolo | Misure archiviate e ripetibili |
| 1. Fondamenta | Registro, imprese, sedi, quote, migrazione, 5 difetti dell'audit | `enterprise/`, `business.gd`, `hiring.gd`, `villager_money.gd`, `world.gd` | Grande | Salvataggi campione convertiti; un locale nuovo può assumere |
| 2. Servizi | Capacità, compilatore, esecuzione, domanda, magazzino | `enterprise/`, `chains.gd`, `villager_money.gd` | Molto grande | **Prova verticale:** un servizio ibrido generato viene eseguito, pagato, salvato e ricaricato |
| 3. Professioni | Mansioni, incarichi a ore, formazione, calendario | `professions.gd`, `skills.gd`, `hiring.gd`, `work_calendar.gd` | Grande | Una persona impara e svolge una professione generata, senza nomi nel codice |
| 4. Creatività | Bisogni, opportunità, inventore, stati delle idee | `need_board.gd`, `opportunity.gd`, `inventor.gd` | Grande | Servizi mai definiti nascono da bisogni misurati, con IA spenta |
| 5. Imprenditori | Tappe C e D dei piani; obiettivo impresa; soci; giocatore | `plans/`, `enterprise_desk.gd`, interfaccia | Molto grande | Fondazione da soli e in gruppo, con passi che possono fallire; `avviare_attivita` eseguita davvero |
| 6. Evoluzione | Cambio di settore, vendita, eredità, debiti, fallimento | `evolution.gd`, `credit.gd` | Grande | Storia e obblighi restano dopo ogni cambio |
| 7. IA locale | Consulente, memoria delle proposte, limiti | `ai/enterprise_advisor.gd` | Medio | 90% di proposte valide; partita identica nelle regole a IA spenta |
| 8. Bilanciamento | Almeno 8 paesi per 2 anni, confronto con la fase 0 | `tools/` | Grande | Soglie del §8 |

In ogni fase il gioco resta giocabile. Il sistema vecchio si spegne solo quando il nuovo supera la stessa prova; i due non girano mai insieme sulla stessa impresa.

## 8. Prove

### I 20 test della specifica

| Fase | Test |
|---|---|
| 1 | 15 salva e ricarica, 16 aggiornamento |
| 2 | 10 senza sede, 11 concorrenza |
| 3 | 5 professione nuova, 6 apprendimento, 7 specializzazione, 12 assunzione |
| 4 | 1 servizio inventato, 2 attività ibrida, 17 senza IA, 18 idea non realizzabile |
| 5 | 3 fondazione in gruppo, 4 associazione, 19 giocatore |
| 6 | 8 servizio aggiunto, 9 cambio di settore, 13 fallimento, 14 acquisizione o eredità |
| 8 | 20 effetti sul paese |

I test 15, 16 e 17 si ripetono in ogni fase successiva.

### Soglie

| Misura | Soglia iniziale |
|---|---|
| Denaro o oggetti creati o persi | 0 |
| Servizi venduti senza effetto | 0 |
| Riferimenti a entità inesistenti | 0 |
| Quote diverse da 10000 | 0 |
| Errori di script in due anni | 0 |
| Tempo in più al cambio di giornata | 1 s sul PC di sviluppo |
| Attesa causata dall'IA | 0 |

Nessun numero minimo di imprese nuove. Si registrano tutti gli indicatori di spec. 19 e 21.

## 9. Rischi principali

| Rischio | Risposta |
|---|---|
| Poche capacità: servizi nuovi solo nel nome | Prova verticale presto; registro delle mancanze |
| Paese troppo piccolo per molte imprese | Attività a ore, clienti da fuori; il fallimento è un esito normale |
| Servizi essenziali scoperti | Preavviso; misura dei posti vuoti in ogni prova lunga |
| Economia instabile | Confronto con la fase 0 a ogni fase |
| Idee invisibili al giocatore | Dialoghi, giornale e inviti raccontano progetti ed esiti |
| `world.gd` cresce ancora | Solo chiamate al ponte; righe contate a ogni fase |

## 10. Risultati delle fasi 0 e 1

Strumento: `tools/enterprise_eval` (`run.sh`, `soak.gd`). Otto paesi, semi da 1 a 8, 104 giornate giocate da una settimana, giocatore fermo.

| Misura | Prima (4e13a4f) | Fase 1 |
|---|---|---|
| Errori di script, denaro perso | 0 | 0 |
| Differenze dopo il caricamento | 7-8 per paese (posti vacanti persi) | 0 |
| Risveglio più lento | 2,3-2,6 s | 2,4-2,6 s |
| Salvataggio | 1,7-1,9 MB | 1,7-1,9 MB |
| Attività aperte e chiuse, totale | 58 e 19 | 70 e 5 |
| Disoccupati alla fine, per paese | 0-4 | 0-4 |
| Soldi delle famiglie, media | 735.000 € | 727.000 € |

**Regressione sui salvataggi.** 22 salvataggi creati dalla versione precedente e una copia della partita vera: stessi conti, stessi lavori, stesse attività, copia permanente identica all'originale. Tre di questi, compresa la partita vera, continuati per 26 o 52 giornate senza problemi.

**Attività del giocatore.** Prima nessuno dei tre bar e delle tre officine trovava personale, e tutti chiudevano entro 26 giornate. Ora due bar su tre assumono e guadagnano; le officine chiudono ancora, perché hanno pochi clienti ([analisi](FASE_2_SERVIZI.md)).

**Resta così.** Anche chi ha un titolo, come medico o dentista, può lasciare il posto per aprire un bar: succedeva già, ora con preavviso.

### Strategia per ogni fase futura

1. Conservare i salvataggi campione di ogni versione pubblicata.
2. Caricarli tutti con la versione nuova e confrontare conti, lavori e imprese con il file.
3. Continuarne alcuni per almeno 26 giornate.
4. Ripetere gli otto paesi e confrontare con questa tabella.
5. Non pubblicare se una partita avviata perde soldi, persone, lavori o imprese.
