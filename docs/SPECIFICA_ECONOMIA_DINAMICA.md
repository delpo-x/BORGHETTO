# BORGHETTO

SPECIFICA ARCHITETTURALE DEFINITIVA

Dynamic Economy, Enterprise & Profession Generation System

Versione: 1.0
Stato: Specifica progettuale approvata
Ambito: Economia, imprenditoria, servizi, professioni, organizzazioni e autonomia degli NPC.

---

1. VISIONE E OBIETTIVO

Borghetto deve diventare un simulatore sociale ed economico capace di generare autonomamente nuove attività, servizi, professioni e organizzazioni che non erano previste durante lo sviluppo iniziale.

Non vogliamo ampliare progressivamente un catalogo predefinito.

Vogliamo un mondo in cui gli abitanti possano:

* Individuare bisogni e opportunità.
* Immaginare attività completamente nuove.
* Inventare servizi e prodotti.
* Creare professioni e specializzazioni.
* Fondare imprese individualmente o in gruppo.
* Costituire associazioni, cooperative e altre organizzazioni.
* Collaborare con altri abitanti.
* Assumere, formare e qualificare personale.
* Trasformare completamente le proprie imprese.
* Creare nuovi mercati e relazioni commerciali.
* Fallire, ripartire, vendere o ereditare attività.

Queste possibilità devono essere disponibili sia agli NPC sia al personaggio controllato dal giocatore (PG).

Il sistema deve essere autonomo, persistente, espandibile e compatibile con la simulazione offline.

Principio fondamentale

La creatività non deve essere limitata da un catalogo di attività, professioni o servizi predefiniti.

Le possibilità devono derivare dalle combinazioni tra bisogni, risorse, competenze, conoscenze, tecnologie, strumenti, persone e opportunità presenti nel mondo simulato.

I limiti devono essere quelli della realtà simulata e delle capacità effettivamente implementate nel motore.

---

2. LE CINQUE DECISIONI PROGETTUALI VINCOLANTI

Queste decisioni definiscono il comportamento atteso dell’intero sistema.

2.1 Libertà creativa

Gli NPC possono concepire qualsiasi attività, nei limiti del mondo simulato.

Non devono essere vincolati:

* Ai nove tipi attualmente presenti in business.json.
* Ai 58 lavori attualmente definiti.
* A un elenco fisso di servizi.
* A modelli commerciali predefiniti.
* A combinazioni di professioni previste dagli sviluppatori.

Sono ammesse attività ibride, nuove forme di produzione, servizi specializzati, attività mobili, organizzazioni collettive e modelli economici inediti.

2.2 Iniziativa individuale e collettiva

Qualsiasi NPC può manifestare un’iniziativa imprenditoriale.

La fondazione può coinvolgere:

* Un singolo abitante.
* Due o più soci.
* Gruppi spontanei.
* Famiglie.
* Associazioni.
* Cooperative.
* Collaborazioni temporanee.
* Organizzazioni permanenti.

Le possibilità concrete dipendono da competenze, risorse, capitale, relazioni, fiducia e capacità organizzative.

Non tutti devono essere imprenditori: personalità, aspirazioni, prudenza, esperienza e situazione economica influenzano le decisioni.

2.3 Professioni completamente nuove

Il sistema deve poter generare professioni non presenti nel progetto iniziale.

Ogni professione può avere:

* Mansioni.
* Competenze richieste.
* Conoscenze teoriche.
* Capacità pratiche.
* Responsabilità.
* Requisiti di accesso.
* Percorsi di apprendimento.
* Qualificazioni e certificazioni.
* Retribuzione.
* Esperienza.
* Possibilità di specializzazione.

Le professioni devono evolvere insieme alle esigenze del mondo.

2.4 Evoluzione libera delle imprese

Un’impresa può reinventarsi durante la propria esistenza.

Può cambiare:

* Settore.
* Servizi.
* Prodotti.
* Modello commerciale.
* Organizzazione.
* Personale.
* Proprietari.
* Sedi.
* Clientela.
* Processi produttivi.

La trasformazione non deve richiedere necessariamente la chiusura dell’impresa e la creazione di una nuova entità.

Devono essere conservate storia, identità, patrimonio, reputazione e relazioni, quando pertinenti.

2.5 Intelligenza artificiale locale

L’AI locale deve poter:

* Interpretare opportunità complesse.
* Analizzare bisogni e situazioni.
* Proporre nuove attività.
* Inventare servizi e prodotti.
* Generare professioni e mansioni.
* Proporre modelli organizzativi.
* Suggerire collaborazioni.
* Ideare trasformazioni aziendali.
* Formulare proposte articolate a partire dal contesto.

L’AI non deve essere una dipendenza obbligatoria.

Borghetto deve continuare a funzionare anche senza un modello AI disponibile, utilizzando generazione procedurale, regole e sistemi deterministici.

Nessuna API a pagamento o connessione Internet obbligatoria per il funzionamento del gioco.

---

3. ARCHITETTURA GENERALE

Il sistema deve essere organizzato in componenti indipendenti, comunicanti attraverso interfacce definite.

3.1 Componenti principali

A. Need Detection Engine

Rileva bisogni, necessità, carenze e richieste della popolazione.

B. Opportunity Engine

Valuta opportunità economiche e sociali, considerando domanda, risorse, concorrenza e sostenibilità.

C. Creative Generation Engine

Genera idee, servizi, prodotti, professioni, organizzazioni e modelli commerciali nuovi.

D. Semantic Compiler & Validator

Traduce le idee in definizioni strutturate, verificabili ed eseguibili.

E. Dynamic Enterprise Engine

Gestisce imprese, proprietà, soci, sedi, servizi, reparti e organizzazioni.

F. Workforce & Profession Engine

Gestisce professioni, mansioni, competenze, qualificazioni, apprendimento e rapporti di lavoro.

G. Economic Simulation Engine

Gestisce produzione, forniture, vendite, prezzi, salari, contabilità, imposte e investimenti.

H. Enterprise Evolution Engine

Gestisce trasformazioni, espansioni, acquisizioni, crisi, successioni e chiusure.

I. World Integration Engine

Collega le nuove entità alla popolazione, agli edifici, al territorio, alle relazioni e agli altri sistemi.

J. Dynamic Registry & Persistence

Registra e conserva tutte le entità dinamiche, le relative definizioni e la loro evoluzione nel tempo.

Nessun componente deve dipendere direttamente da un catalogo rigido di professioni o imprese.

---

4. NEED DETECTION ENGINE

Il sistema deve rilevare i bisogni attraverso comportamenti reali degli abitanti.

4.1 Fonti dei bisogni

* Richieste non soddisfatte.
* Domanda superiore all’offerta.
* Tempi di attesa eccessivi.
* Mancanza di servizi.
* Necessità di spostarsi in altri comuni.
* Acquisti effettuati fuori paese.
* Nuove esigenze demografiche.
* Cambiamenti nelle abitudini.
* Eventi e situazioni straordinarie.
* Nuove tecnologie e strumenti.
* Nuove competenze presenti nella popolazione.

4.2 Caratteristiche di un bisogno

Ogni bisogno deve poter essere descritto mediante:

* Identificativo.
* Categoria semantica.
* Descrizione.
* Popolazione interessata.
* Intensità.
* Frequenza.
* Distribuzione geografica.
* Urgenza.
* Disponibilità economica dei potenziali clienti.
* Servizi alternativi.
* Domanda già soddisfatta.
* Domanda insoddisfatta.
* Evoluzione temporale.

Il sistema deve distinguere tra necessità sociale, domanda commerciale e opportunità imprenditoriale.

Un bisogno non deve necessariamente generare un’impresa.

---

5. OPPORTUNITY ENGINE

Il motore valuta le opportunità senza imporre che ogni NPC scelga quella economicamente più redditizia.

5.1 Valutazione

Considerare:

* Domanda potenziale.
* Clienti disponibili.
* Frequenza degli acquisti.
* Capacità di spesa.
* Concorrenza.
* Saturazione del mercato.
* Costi iniziali.
* Costi ricorrenti.
* Disponibilità di risorse.
* Competenze disponibili.
* Locali e attrezzature.
* Distanza dai clienti.
* Rischio economico.
* Possibilità di crescita.
* Stagionalità.
* Relazioni e collaborazioni possibili.

5.2 Decisioni individuali

La stessa opportunità può produrre decisioni differenti.

Un NPC può:

* Avviare immediatamente l’attività.
* Aspettare.
* Risparmiare.
* Cercare un socio.
* Cercare finanziamenti.
* Formarsi prima di iniziare.
* Proporre una collaborazione.
* Abbandonare il progetto.
* Preferire un lavoro dipendente.

La personalità deve influenzare il comportamento imprenditoriale.

Non tutti gli NPC devono avere la stessa propensione al rischio o lo stesso interesse per il guadagno.

---

6. CREATIVE GENERATION ENGINE

Questo è il principale elemento innovativo del sistema.

Deve permettere la generazione di concetti che non esistono nei dati iniziali del gioco.

6.1 Elementi generabili

* Attività economiche.
* Servizi.
* Prodotti.
* Professioni.
* Mansioni.
* Specializzazioni.
* Organizzazioni.
* Reparti.
* Modelli commerciali.
* Processi produttivi.
* Collaborazioni.
* Forme di distribuzione.
* Nuove combinazioni di elementi esistenti.

6.2 Combinazioni creative

Il sistema deve poter combinare elementi differenti.

Esempio:

Un’attività può offrire contemporaneamente:

* Riparazioni a domicilio.
* Vendita di ricambi.
* Noleggio di attrezzature.
* Consulenza tecnica.
* Formazione.
* Assistenza periodica.

La combinazione può essere inventata anche se non esiste una definizione preesistente.

6.3 Generazione non vincolata ai cataloghi

I cataloghi iniziali devono essere considerati come esempi e modelli di partenza, non come limiti.

Non introdurre nuovi elenchi rigidi che riproducano il problema attuale su scala maggiore.

Il sistema deve utilizzare definizioni dinamiche, capacità operative e componenti riutilizzabili.

6.4 Creatività e realizzabilità

Un’idea generata può trovarsi in tre condizioni:

1. Realizzabile con le capacità già disponibili.
2. Realizzabile dopo aver acquisito risorse, competenze o strumenti.
3. Non realizzabile con le capacità attuali del motore.

Nel terzo caso il sistema deve conservare l’idea come proposta, progetto o esigenza non ancora soddisfatta.

Non deve simulare operazioni inesistenti.

---

7. SEMANTIC COMPILER & VALIDATOR

Le proposte creative devono essere tradotte in definizioni strutturate.

7.1 Funzioni

* Interpretazione semantica.
* Identificazione delle mansioni.
* Identificazione delle risorse.
* Identificazione dei processi.
* Identificazione delle competenze.
* Individuazione degli strumenti.
* Definizione degli input e degli output.
* Definizione dei costi.
* Definizione dei requisiti.
* Verifica delle capacità operative.
* Verifica della compatibilità con i sistemi esistenti.

7.2 Modello operativo

Ogni servizio deve essere descritto mediante:

* Identità.
* Obiettivo.
* Condizioni di attivazione.
* Attori coinvolti.
* Competenze richieste.
* Strumenti.
* Risorse consumate.
* Risultati prodotti.
* Durata.
* Costi.
* Prezzo.
* Modalità di erogazione.
* Requisiti legali, se applicabili.

Il motore deve poter interpretare definizioni mai incontrate prima.

7.3 Operazioni elementari

Le definizioni dinamiche devono poter richiamare capacità operative del motore.

Esempi:

* Acquistare.
* Vendere.
* Trasportare.
* Riparare.
* Assemblare.
* Produrre.
* Trasformare.
* Consegnare.
* Assistere.
* Insegnare.
* Consulenziare.
* Prenotare.
* Noleggiare.
* Gestire appuntamenti.

L’elenco è estensibile e non costituisce un limite alla creatività.

Quando serve una nuova capacità operativa non ancora implementata, il sistema deve segnalarla come estensione necessaria del motore.

Non permettere l’esecuzione di codice arbitrario generato dall’AI.

---

8. DYNAMIC ENTERPRISE ENGINE

8.1 Separazione delle entità

L’architettura deve distinguere chiaramente:

Impresa

* Identità.
* Nome.
* Data di fondazione.
* Stato.
* Patrimonio.
* Contabilità.
* Proprietà.
* Soci.
* Reputazione.
* Storia.

Sede

* Identità.
* Edificio o posizione.
* Proprietà immobiliare.
* Affitto o proprietà.
* Capacità.
* Disponibilità.
* Attrezzature.

Servizio

* Identità.
* Descrizione.
* Requisiti.
* Processo.
* Prezzo.
* Risorse.
* Personale.
* Clientela.

Prodotto

* Identità.
* Caratteristiche.
* Materiali.
* Processo produttivo.
* Prezzo.
* Disponibilità.

Organizzazione

* Struttura.
* Membri.
* Responsabilità.
* Regole decisionali.
* Risorse comuni.

8.2 Proprietà e soci

Supportare:

* Proprietario unico.
* Più soci.
* Quote variabili.
* Responsabilità differenti.
* Amministratori.
* Collaboratori.
* Associazioni e cooperative.

La contabilità deve distinguere patrimonio dell’impresa e patrimonio personale dei soci.

8.3 Attività senza sede fisica

Devono essere possibili:

* Servizi a domicilio.
* Professionisti indipendenti.
* Attività itineranti.
* Servizi digitali compatibili con il mondo.
* Attività temporanee.
* Attività organizzate presso la sede del cliente.

Non tutte le imprese devono occupare uno dei quattro locali attualmente previsti.

---

9. WORKFORCE & PROFESSION ENGINE

9.1 Professioni dinamiche

Le professioni non devono essere limitate ai 58 lavori iniziali.

Una nuova professione deve poter nascere dalle mansioni necessarie a un’attività.

Ogni professione deve possedere:

* Identificativo univoco.
* Nome.
* Descrizione.
* Mansioni.
* Competenze.
* Conoscenze.
* Responsabilità.
* Requisiti.
* Percorso formativo.
* Eventuali qualificazioni.
* Retribuzione di riferimento.
* Esperienza richiesta.
* Possibilità di specializzazione.

9.2 Mansioni e professioni

Separare il concetto di mansione da quello di professione.

Una mansione è un compito concreto.

Una professione è un insieme coerente di mansioni, competenze e responsabilità.

Una professione può essere svolta in imprese differenti.

Una stessa impresa può avere professioni differenti.

9.3 Formazione e qualificazione

Gli NPC devono poter acquisire nuove professioni.

Le modalità includono:

* Studio.
* Libri.
* Formazione.
* Apprendistato.
* Tutoraggio.
* Pratica.
* Esperienza lavorativa.
* Specializzazione.

Le professioni regolamentate devono rispettare qualificazioni e requisiti previsti dal mondo simulato.

Non tutte le professioni devono essere accessibili immediatamente.

9.4 PG e NPC

Il sistema deve essere identico per PG e NPC.

Il giocatore deve poter:

* Imparare una professione nuova.
* Inventare un’attività.
* Fondare un’impresa.
* Diventare socio.
* Creare servizi.
* Assumere.
* Formare personale.
* Cambiare settore.
* Trasformare la propria attività.

Nessun sistema imprenditoriale deve essere riservato esclusivamente agli NPC o esclusivamente al PG.

---

10. ECONOMIC SIMULATION ENGINE

Tutte le imprese devono utilizzare la stessa economia.

10.1 Contabilità

Registrare separatamente:

* Ricavi.
* Acquisti.
* Materie prime.
* Stipendi.
* Affitti.
* Utenze.
* Imposte.
* Manutenzione.
* Investimenti.
* Debiti.
* Crediti.
* Riserve.
* Utili.
* Distribuzioni ai soci.

10.2 Conservazione economica

Ogni transazione deve avere una controparte verificabile.

Non devono essere creati denaro, prodotti o risorse dal nulla.

10.3 Domanda e concorrenza

I prezzi e le vendite devono dipendere da:

* Domanda.
* Disponibilità.
* Qualità.
* Reputazione.
* Distanza.
* Prezzi concorrenti.
* Preferenze.
* Capacità produttiva.
* Orari.
* Disponibilità economica dei clienti.

Le nuove imprese devono poter modificare l’equilibrio economico del paese.

10.4 Orari lavorativi

Ogni impresa deve poter definire i propri orari.

Ogni lavoratore deve poter avere turnazioni e riposi individuali.

Il calendario deve supportare:

* Feriali.
* Festivi.
* Fine settimana.
* Turni.
* Reperibilità.
* Stagionalità.
* Orari speciali.

Considerare la particolare scala temporale di Borghetto: una giornata simulata rappresenta due settimane di calendario.

---

11. ENTERPRISE EVOLUTION ENGINE

Le imprese devono essere entità persistenti e trasformabili.

11.1 Evoluzioni possibili

* Nuovi servizi.
* Nuovi prodotti.
* Nuove professioni.
* Nuovi reparti.
* Nuovi soci.
* Nuovi dipendenti.
* Nuove sedi.
* Nuovi mercati.
* Nuovi modelli commerciali.
* Trasformazione completa dell’attività.

11.2 Eventi aziendali

* Fondazione.
* Espansione.
* Ridimensionamento.
* Ristrutturazione.
* Fusione.
* Acquisizione.
* Cambio di proprietà.
* Eredità.
* Trasferimento.
* Insolvenza.
* Fallimento.
* Chiusura.
* Riapertura.

11.3 Storia aziendale

Conservare la storia dell’impresa.

Una falegnameria che diventa un’azienda di arredamento deve poter mantenere:

* Data di fondazione.
* Fondatori.
* Proprietari precedenti.
* Evoluzione.
* Reputazione.
* Relazioni.
* Esperienza.
* Eventuali debiti e obbligazioni ancora valide.

---

12. COLLABORAZIONI E ORGANIZZAZIONI COLLETTIVE

Il sistema deve consentire la nascita di organizzazioni non limitate alle imprese tradizionali.

Esempi:

* Cooperative.
* Associazioni.
* Gruppi di acquisto.
* Consorzi.
* Collettivi professionali.
* Organizzazioni culturali.
* Gruppi di produzione.
* Collaborazioni temporanee.
* Imprese familiari.

Gli NPC possono proporre iniziative ad altri abitanti.

Le adesioni devono dipendere da:

* Interessi.
* Competenze.
* Fiducia.
* Relazioni.
* Disponibilità economica.
* Obiettivi personali.
* Rischio percepito.

Le organizzazioni devono avere responsabilità, risorse e regole interne.

---

13. INTELLIGENZA ARTIFICIALE LOCALE

13.1 Ruolo dell’AI

L’AI deve essere utilizzata per interpretazione e creatività, non per sostituire la simulazione economica.

Può:

* Analizzare situazioni complesse.
* Interpretare bisogni.
* Generare opportunità.
* Ideare attività.
* Progettare servizi.
* Inventare professioni.
* Proporre collaborazioni.
* Suggerire trasformazioni.
* Produrre descrizioni e nomi coerenti.
* Elaborare piani articolati.

13.2 Ruolo del motore deterministico

Il motore deve:

* Verificare i requisiti.
* Controllare le risorse.
* Calcolare i costi.
* Gestire il capitale.
* Validare le professioni.
* Gestire i contratti.
* Simulare le transazioni.
* Determinare i risultati.
* Applicare le conseguenze al mondo.

L’AI non può modificare direttamente denaro, proprietà, inventari o stato delle imprese senza passare attraverso le operazioni autorizzate.

13.3 Funzionamento offline

Prevedere:

* AI locale opzionale.
* Generazione procedurale alternativa.
* Cache delle proposte.
* Gestione degli errori.
* Limiti di frequenza.
* Elaborazione differita.
* Modelli sostituibili.

Nessuna funzionalità essenziale deve richiedere API esterne o servizi a pagamento.

---

14. DYNAMIC REGISTRY & PERSISTENCE

14.1 Identità persistenti

Ogni entità deve avere un identificativo univoco indipendente dal locale, dal nome o dalla categoria.

14.2 Definizioni persistenti

Salvare le definizioni delle entità generate.

Un aggiornamento dei cataloghi iniziali non deve rompere le imprese già esistenti.

14.3 Versionamento

Ogni definizione deve avere:

* Versione.
* Data di creazione.
* Origine.
* Stato.
* Eventuali revisioni.
* Compatibilità.

14.4 Salvataggi esistenti

Prevedere migrazioni per:

* Vecchie imprese.
* Vecchi proprietari.
* Vecchi dipendenti.
* Vecchie professioni.
* Vecchie sedi.
* Vecchi servizi.

Non eliminare silenziosamente informazioni quando una definizione non è più disponibile.

Le entità non riconosciute devono essere gestite in sicurezza.

---

15. COLLEGAMENTO CON IL MOTORE DEI PIANI LIBERI

Il sistema deve essere collegato al motore dei piani liberi già presente nel progetto.

L’apertura di un’impresa deve diventare un vero obiettivo composto da azioni.

Esempio di piano:

1. Individuare un’opportunità.
2. Definire il progetto.
3. Valutare i costi.
4. Cercare un locale o una sede.
5. Trovare soci, se necessari.
6. Accumulare capitale.
7. Acquistare attrezzature.
8. Ottenere qualificazioni e autorizzazioni.
9. Organizzare il personale.
10. Avviare l’attività.

Ogni passaggio deve avere condizioni, risorse e possibili fallimenti.

L’NPC deve poter interrompere, sospendere, modificare o abbandonare il piano.

L’operazione avviare_attivita presente in operations.json deve essere verificata e collegata a un’esecuzione reale.

Il motore dei piani deve supportare anche l’ampliamento e la trasformazione di attività esistenti.

---

16. INTEGRAZIONE CON GLI ALTRI SISTEMI

Il nuovo sistema deve essere compatibile con:

* Economia e contabilità.
* Immobili.
* Competenze.
* Apprendimento.
* Professioni.
* Assunzioni.
* Orari lavorativi.
* Calendario.
* Forniture.
* Produzione.
* Vendite.
* Tassazione.
* Autorizzazioni.
* Reputazione.
* Relazioni.
* Fiducia.
* Piani liberi.
* Eventi.
* Inventari.
* Salvataggi.

Non devono essere introdotte nuove entità isolate che non partecipano alla simulazione.

Ogni attività generata deve produrre conseguenze verificabili.

---

17. REQUISITI DI ARCHITETTURA E MANUTENIBILITÀ

L’attuale concentrazione di logica in world.gd (9.652 righe rilevate durante l’audit) deve essere affrontata progressivamente.

La nuova architettura deve:

* Separare le responsabilità.
* Evitare dipendenze circolari.
* Utilizzare interfacce definite.
* Evitare riferimenti rigidi a nomi di professioni.
* Evitare identificativi di attività basati sui locali.
* Evitare logiche duplicate.
* Supportare definizioni dinamiche.
* Permettere test indipendenti.
* Conservare la compatibilità con i sistemi esistenti.

Non riscrivere indiscriminatamente il progetto.

Preferire migrazioni progressive, mantenendo le funzionalità esistenti durante la transizione.

---

18. SICUREZZA E LIMITI OPERATIVI

La generazione creativa non deve permettere:

* Esecuzione di codice arbitrario.
* Creazione incontrollata di denaro.
* Creazione incontrollata di risorse.
* Elusione delle regole economiche.
* Modifiche non validate ai salvataggi.
* Duplicazione delle identità.
* Professioni prive di requisiti coerenti.
* Operazioni impossibili per il mondo simulato.

L’AI produce proposte strutturate, il validatore le controlla e il motore deterministico le esegue.

Le idee non realizzabili possono rimanere progetti, aspirazioni o opportunità future.

---

19. TEST E CRITERI DI ACCETTAZIONE

Il sistema non sarà considerato completo soltanto perché riesce a generare nomi e descrizioni.

Deve dimostrare di saper creare entità nuove e renderle operative.

Test funzionali obbligatori

1. Un NPC inventa un servizio mai esistito.
2. Un NPC inventa un’attività ibrida.
3. Un gruppo di NPC fonda un’impresa.
4. Un’associazione crea un servizio.
5. Nasce una professione nuova.
6. Un NPC acquisisce una nuova professione.
7. Una professione sviluppa una specializzazione.
8. Un’impresa introduce un servizio nuovo.
9. Un’impresa cambia completamente settore.
10. Un’impresa opera senza sede fisica.
11. Due imprese competono nello stesso mercato.
12. Un’impresa assume personale con competenze dinamiche.
13. Un’attività fallisce e produce conseguenze economiche.
14. Un’impresa viene acquisita o ereditata.
15. Le entità dinamiche sopravvivono a salvataggio e caricamento.
16. Un aggiornamento non rompe le definizioni già salvate.
17. Il gioco funziona senza AI locale.
18. Un’idea non realizzabile viene gestita senza errori.
19. Il PG può utilizzare le stesse funzionalità degli NPC.
20. Le attività generate influenzano concretamente la vita del paese.

Test di simulazione

Eseguire simulazioni ripetibili su più paesi e per almeno due anni.

Registrare:

* Nuove imprese.
* Nuovi servizi.
* Nuove professioni.
* Nuove organizzazioni.
* Collaborazioni.
* Attività sopravvissute.
* Attività fallite.
* Trasformazioni.
* Nuove assunzioni.
* Evoluzione dei redditi.
* Domanda soddisfatta.
* Domanda insoddisfatta.
* Distribuzione della ricchezza.
* Errori e anomalie.

Utilizzare seed ripetibili per confrontare le versioni.

Non bilanciare il sistema sulla base di una singola simulazione.

---

20. ROADMAP DI IMPLEMENTAZIONE

Fase 0 – Preparazione e baseline

* Verificare lo stato attuale del progetto.
* Conservare una baseline.
* Rilevare le dipendenze esistenti.
* Documentare i salvataggi.
* Identificare i sistemi da preservare.

Fase 1 – Fondamenta strutturali

* Separare impresa, sede, servizio e professione.
* Introdurre identità persistenti.
* Supportare soci e quote.
* Correggere il problema delle assunzioni.
* Correggere la gestione dei fondatori.
* Correggere i duplicati.
* Gestire definizioni mancanti.
* Introdurre migrazioni dei salvataggi.

Fase 2 – Servizi e capacità operative universali

* Definire il modello dei servizi.
* Definire input e output.
* Definire risorse e strumenti.
* Definire mansioni e competenze.
* Definire processi eseguibili.
* Collegare servizi a vendite, costi e contabilità.

Fase 3 – Professioni dinamiche

* Generazione di professioni.
* Mansioni dinamiche.
* Requisiti.
* Percorsi formativi.
* Qualificazioni.
* Specializzazioni.
* Compatibilità con il PG e gli NPC.

Fase 4 – Generazione creativa

* Rilevamento dei bisogni.
* Generazione di opportunità.
* Generazione di attività.
* Generazione di servizi.
* Generazione di prodotti.
* Generazione di professioni.
* Validazione semantica.
* Gestione delle idee non realizzabili.

Fase 5 – Imprenditoria autonoma

* Collegamento al motore dei piani liberi.
* Fondazione individuale.
* Fondazione collettiva.
* Soci e associazioni.
* Finanziamenti e capitale.
* Ricerca di sedi e attrezzature.
* Assunzioni.
* Avvio operativo.

Fase 6 – Evoluzione autonoma

* Nuovi servizi.
* Trasformazioni aziendali.
* Cambi di settore.
* Espansioni.
* Acquisizioni.
* Successioni.
* Chiusure e fallimenti.

Fase 7 – AI locale avanzata

* Interpretazione delle opportunità.
* Ideazione complessa.
* Progettazione autonoma.
* Proposte collaborative.
* Pianificazione imprenditoriale.
* Generazione procedurale di riserva.

Fase 8 – Simulazione e bilanciamento

* Test prolungati.
* Test economici.
* Test di persistenza.
* Test di compatibilità.
* Test offline.
* Test prestazionali.
* Bilanciamento su più seed.

Le fasi devono essere completate e verificate progressivamente. Non anticipare funzionalità che dipendono da fondamenta ancora instabili.

---

21. INDICATORI DI SUCCESSO

Il progetto dovrà dimostrare di non dipendere più dai cataloghi iniziali.

Indicatori principali:

* Percentuale di imprese con definizioni generate dinamicamente.
* Numero di servizi mai presenti nelle definizioni iniziali.
* Numero di professioni nuove.
* Numero di attività ibride.
* Numero di organizzazioni collettive.
* Numero di trasformazioni aziendali.
* Percentuale di proposte che diventano operative.
* Percentuale di imprese sostenibili nel tempo.
* Numero di attività che sopravvivono ai salvataggi e agli aggiornamenti.
* Assenza di errori economici e di persistenza.

Non imporre un numero minimo artificiale di nuove attività: la varietà deve emergere dalla simulazione, non da generazioni forzate.

---

22. ISTRUZIONI PER CLAUDE CODE

Questa specifica definisce l’obiettivo architetturale, non autorizza una riscrittura indiscriminata del progetto.

Procedere nel seguente modo:

1. Analizzare il codice attuale rispetto alla specifica.
2. Identificare le componenti già riutilizzabili.
3. Identificare le incompatibilità.
4. Proporre una struttura tecnica concreta per Godot 4.
5. Mappare i file e i sistemi da modificare.
6. Preparare una strategia di migrazione.
7. Individuare i rischi per i salvataggi.
8. Proporre test e criteri di accettazione.
9. Presentare una roadmap tecnica dettagliata.

Non iniziare l’implementazione prima dell’approvazione del piano tecnico.

Non eliminare funzionalità esistenti senza una motivazione verificabile.

Non sostituire sistemi funzionanti con simulazioni semplificate.

Non introdurre dipendenze obbligatorie da API esterne o servizi a pagamento.

Non considerare completata una funzionalità soltanto perché esiste una definizione dati: deve essere realmente utilizzabile nel mondo simulato.

RISULTATO FINALE ATTESO

Borghetto deve essere un mondo economico autonomo nel quale gli abitanti possono inventare, fondare, sviluppare, trasformare e far scomparire attività, servizi, professioni e organizzazioni mai previste dagli sviluppatori, attraverso le proprie capacità, relazioni, esigenze e decisioni.

Il mondo deve poter evolvere senza che ogni nuova possibilità debba essere aggiunta manualmente al codice.
