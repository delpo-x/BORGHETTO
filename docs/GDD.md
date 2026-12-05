# BORGHETTO

## Game Design Document

**Versione:** 1.5 — Specifica progettuale di riferimento (Claude tramite abbonamento come interprete, ricette, mestieri obbligatori)
**Stato:** Documento base per lo sviluppo
**Motore:** Godot 4.7 (vedi `DECISIONS.md`, D-001)
**Genere:** Simulazione sociale, life simulation, open sandbox multiplayer
**Ambientazione:** Borghetto, comune immaginario contemporaneo; la geografia deriva da Torbiato (Adro, Brescia)
**Architettura:** Client-server autorevole, inizialmente LAN
**Destinatario operativo:** Claude Code

> Componenti e flussi tecnici: `TECHNICAL_ARCHITECTURE.md`. Fasi e stato: `ROADMAP.md`.
> Decisioni: `DECISIONS.md`. Modifiche: `../CHANGELOG.md`.

---

# 1. Visione del progetto

## 1.1 High concept

Borghetto è una simulazione sociale persistente ambientata in un piccolo borgo italiano contemporaneo. Il giocatore entra in una comunità composta da persone con caratteri, bisogni, ambizioni, relazioni, risorse economiche e storie personali.

Non esiste un percorso narrativo obbligatorio. Il giocatore può scegliere liberamente come vivere nel borgo: lavorare, commerciare, costruire relazioni, aiutare gli abitanti, competere, mentire, rubare, avviare un'attività, accumulare proprietà, influenzare la comunità o semplicemente osservare il mondo. Può anche tentare ciò che nessun designer ha previsto: fondare un'organizzazione, conquistare il comune, diffondere un nuovo credo. Il gioco non elenca le possibilità: interpreta l'intenzione e ne simula le conseguenze (§18).

Gli abitanti non sono comparse che attendono il giocatore. Conducono una vita autonoma, perseguono obiettivi, prendono decisioni, ricordano gli avvenimenti e reagiscono alle conseguenze delle proprie azioni e di quelle altrui.

Il borgo deve essere percepito come una piccola società credibile, non come una collezione di missioni.

## 1.2 Pilastri di design

1. **Libertà d'azione (fulcro):** qualsiasi scelta venga in mente al giocatore può essere tentata, non sempre con successo, e produce risvolti sulla società. Nessuna classe, professione o trama obbligatoria; le possibilità nascono dalla combinazione di pochi mattoni sociali generici (§18).
2. **Autonomia degli abitanti:** ogni PNG possiede bisogni, obiettivi, preferenze, risorse e una propria agenda.
3. **Conseguenze persistenti:** le azioni modificano stati concreti del mondo e possono produrre effetti anche a distanza di giorni.
4. **Relazioni credibili:** fiducia, affetto, rispetto, paura, risentimento e reputazione non sono intercambiabili.
5. **Informazione imperfetta:** i PNG non conoscono automaticamente la verità. Possono assistere a eventi, ricevere voci, formulare ipotesi o essere ingannati.
6. **Mondo condiviso:** più giocatori possono partecipare alla stessa simulazione. Il server mantiene un'unica versione autorevole del mondo.
7. **AI interprete, simulazione autorevole:** l'AI generativa è centrale: traduce le intenzioni libere in piani strutturati, dà voce ai PNG e racconta gli esiti. Non è l'autorità: economia, fisica, inventari, regole ed esiti li decide la simulazione deterministica (§8).
8. **Modularità:** i provider AI sono intercambiabili: Claude tramite l'abbonamento dell'host come principale, sfruttato al massimo e riusato tramite ricette; chiave API Claude facoltativa; modello locale via Ollama con ricette come riserva; menu deterministico come ultima rete (§8.2, §8.7). Senza Claude il gioco resta avviabile e giocabile.
9. **Proceduralità controllata:** il paese è il palcoscenico, la vita che vi si svolge cambia a ogni partita. La geografia di Borghetto è fissa; abitanti, relazioni, eventi, abitudini e dinamiche economiche sono generati proceduralmente, in modo deterministico dove serve coerenza e con casualità controllata dove serve varietà. Dettagli in §17.

## 1.3 Esperienza desiderata

Il gioco combina tre esperienze:

- **Sandbox pura:** libertà di decidere cosa fare, senza obiettivi imposti.
- **Progressione personale:** obiettivi, competenze, proprietà, reputazione e possibilità di crescita.
- **Simulazione emergente:** il borgo evolve autonomamente e il giocatore ne influenza il destino.

Non si deve forzare il giocatore a seguire una trama. Eventi e opportunità possono suggerire direzioni, ma non devono trasformarsi in una sequenza obbligatoria di missioni.

## 1.4 Ambientazione

"Borghetto" è il titolo del gioco. Il luogo è **Borghetto**, un comune immaginario della provincia lombarda (`DECISIONS.md`, D-013). La sua struttura spaziale (strade, piazza, chiesa, aree verdi, rapporti tra i luoghi) deriva da quella reale di Torbiato (Adro, Brescia), semplificata per esigenze di gioco; nomi di strade, chiesa e luoghi sono inventati.

Regola di tutela (D-002, D-013): **abitanti, attività commerciali, nomi, insegne, istituzioni e storie sono di fantasia** e gli abitanti sono generati a ogni partita (§17). Nessun PNG riproduce una persona reale; nessuna attività riproduce un esercizio reale; nessuna istituzione reale (comune, parrocchia, forze dell'ordine) è rappresentata come tale. Il gioco può trattare crimine, potere e credenze (§18.7) proprio perché il luogo e le persone sono immaginari.

Elementi di ambientazione:

- Piazza centrale con bar, sede civica e attività commerciali.
- Case private, condomini o corti.
- Alimentari, forno, officina, farmacia e altri servizi.
- Aree verdi, strade, parcheggi e fermate del trasporto pubblico.
- Luoghi di ritrovo e spazi associativi.
- Campagna, vigneti e aree periferiche, espandibili in seguito.

Il tono è realistico ma accessibile: situazioni quotidiane, ironia, conflitti, amicizie, rivalità e piccoli drammi. Non è un simulatore cupo né una caricatura del paese italiano.

---

# 2. Esperienza di gioco

## 2.1 Ruolo del giocatore

Il giocatore è un abitante del borgo, non un'entità onnisciente. Deve conoscere le persone attraverso incontri, conversazioni, osservazione e informazioni ricevute.

Può:

- Parlare e costruire relazioni.
- Cercare lavoro o svolgere attività autonome.
- Acquistare, vendere e scambiare beni.
- Possedere o affittare immobili, quando il sistema sarà implementato.
- Aiutare o danneggiare gli abitanti.
- Partecipare alla vita pubblica.
- Diffondere o verificare informazioni.
- Commettere infrazioni e affrontarne le conseguenze.
- Collaborare o competere con altri giocatori.

Le azioni disponibili dipendono da luogo, orario, oggetti, competenze, accessi e condizioni del mondo.

## 2.2 Progressione senza binari

La progressione non è basata esclusivamente su livelli numerici. Emerge da:

- Denaro e patrimonio.
- Competenze pratiche e sociali.
- Reputazione presso persone e gruppi.
- Fiducia e relazioni.
- Accesso a luoghi, opportunità e responsabilità.
- Proprietà e attività economiche.
- Obiettivi personali completati o abbandonati.

Il giocatore non è costretto a massimizzare ogni parametro. Una vita semplice e una vita ambiziosa sono entrambe percorsi validi.

## 2.3 Ciclo di gioco

Un ciclo tipico:

1. Osservare la situazione del borgo.
2. Individuare un bisogno, un'opportunità o un problema.
3. Decidere come agire.
4. Interagire con persone, oggetti e luoghi.
5. Produrre conseguenze immediate e differite.
6. Scoprire come gli altri hanno interpretato l'azione.
7. Adattare i propri obiettivi.

Il ciclo non è una checklist obbligatoria: descrive il ritmo emergente.

---

# 3. Abitanti e simulazione sociale

## 3.1 Popolazione

- A inizio partita Borghetto ha 150 abitanti (tolleranza ±5, D-027): 55 lavoratori sui mestieri obbligatori (§17.10), almeno 55 minorenni e circa 40 persone tra pensionati, casalinghi, studenti maggiorenni, disoccupati e pendolari. Il generatore costruisce i nuclei familiari attorno a questi vincoli. Con il tempo la popolazione cambia per nascite, morti e trasferimenti.
- **Due livelli di dettaglio:** i PNG in primo piano (vicini a un giocatore, coinvolti in eventi, progetti o relazioni attive) sono simulati con la Utility AI completa; gli altri vivono in forma astratta (orari, luogo, bisogni aggregati, esiti riassunti) e passano in primo piano quando diventano rilevanti. Il passaggio non cambia lo stato: cambia solo il dettaglio del calcolo.
- Crescita per fasi: la Fase 2 genera l'intera popolazione come dati ma simula in dettaglio solo un piccolo gruppo (5 PNG); il numero simulato in dettaglio cresce con i test prestazionali.

Gli abitanti non sono scritti a mano uno per uno: sono generati all'inizio di ogni partita dal generatore di popolazione (§17.4), dentro vincoli che li rendono coerenti con il borgo. La qualità delle relazioni e delle decisioni è più importante del numero di abitanti. Non aumentare il numero di PNG simulati in dettaglio prima che il comportamento di un piccolo gruppo sia credibile.

## 3.2 Scheda individuale del PNG

Ogni campo della scheda è prodotto dal generatore (§17) e poi fatto evolvere dalla simulazione. La scheda è dato di gioco salvato, non un testo da reinterpretare a ogni avvio.

### Identità

- ID univoco.
- Nome e cognome (di fantasia, vedi §1.4).
- Età adulta o fascia d'età, se rilevante per le regole.
- Biografia sintetica.
- Lavoro (al massimo uno) oppure stato (studente, pensionato, disoccupato, casalingo); eventuali ruoli istituzionali; hobby (§17.10).
- Abitazione e luogo di lavoro.

### Personalità

Valori numerici o categorie controllate, non descrizioni libere usate come unica logica. Esempi: estroversione, generosità, ambizione, impulsività, prudenza, empatia, competitività, onestà, curiosità, assertività. I valori influenzano le decisioni senza determinarle rigidamente. La personalità dice cosa il PNG tende a fare; quanto gli riesce lo dicono le abilità (§3.6).

### Abilità fisiche e sociali

Valori da 0 a 100, descritti in §3.6.

### Valori, motivazioni e vulnerabilità

- Valori prioritari: famiglia, sicurezza, denaro, prestigio, libertà, appartenenza.
- Ambizioni a breve e lungo termine.
- Paure e preoccupazioni.
- Preferenze e antipatie.
- Vizi, abitudini e interessi.
- Segreti, con accesso limitato al PNG e a chi li scopre (mai mostrati automaticamente al giocatore).

### Bisogni

Fame; energia; igiene (se introdotta); socialità; benessere o umore; sicurezza; bisogni economici. Gestiti da simulazione deterministica, mai dall'AI generativa.

### Competenze

Abilità di mestiere, imparate con lo studio e il lavoro: commercio, cucina, artigianato, riparazioni, osservazione, gestione, conoscenza del territorio. Influenzano possibilità, qualità, tempi e probabilità delle azioni. La persuasione è passata alle abilità sociali (§3.6).

## 3.3 Obiettivi autonomi

Ogni PNG ha obiettivi permanenti, a medio termine, giornalieri e reattivi. Esempi: risparmiare per un'auto; migliorare il rapporto con un familiare; trovare un lavoro migliore; recuperare un debito; ottenere riconoscimento; evitare una persona; proteggere un segreto; aprire un'attività.

Gli obiettivi hanno priorità, condizioni di completamento, scadenze eventuali e motivazioni. Possono essere sospesi, sostituiti o fallire.

## 3.4 Decision making: Utility AI

Ogni possibile azione riceve un punteggio da: intensità dei bisogni; obiettivi attivi; personalità; risorse disponibili; orario e luogo; relazioni con le persone coinvolte; rischio e conseguenze previste; vincoli pratici.

Il motore seleziona un'azione valida con una piccola variazione controllata (RNG con seed) per evitare comportamenti perfettamente ripetitivi senza compromettere la riproducibilità dei test.

Azioni di esempio: andare al lavoro, mangiare, riposare, fare acquisti, parlare con un conoscente, cercare informazioni, evitare una persona, affrontare un conflitto, perseguire un obiettivo personale. Ogni azione ha precondizioni, effetti e durata definiti dal gioco.

## 3.5 Routine e flessibilità

Le routine sono preferenze, non binari. Un PNG che lavora dalle 8 alle 17 può arrivare in ritardo, saltare il lavoro, fermarsi a parlare, fare una commissione, reagire a un'emergenza o cambiare programma per un bisogno urgente. Una routine non annulla sistematicamente bisogni, eventi o obiettivi più importanti.

## 3.6 Attributi e sviluppo dei personaggi

Decisioni del 2026-12-02 e 2026-12-03 (D-022–D-026). I numeri vanno calibrati con il prototipo.

Stato del codice: abilità fisiche, genetica, curve e allenamento sono implementati come moduli puri con test (`scripts/simulation/`, dati in `data/definitions/physical/`), e il generatore di popolazione v1 li usa per dare a ogni PNG potenziale, valori attuali e abilità sociali di partenza. Nel gioco i PNG compaiono vicino a casa e hanno una scheda consultabile; i valori interni si vedono solo in modalità debug. La crescita delle abilità sociali con l'uso non è in codice.

### Tre livelli distinti

Le caratteristiche di un personaggio stanno su tre livelli che non si sovrappongono:

| Livello | Domanda a cui risponde | Esempi | Chi lo ha |
|---|---|---|---|
| Personalità (§3.2) | Cosa tende a fare? | estroversione, empatia, onestà, impulsività | PNG |
| Abilità sociali | Quanto è bravo con le persone? | persuasione, ascolto, inganno | PNG |
| Abilità fisiche | Cosa sa fare il suo corpo? | forza, velocità, destrezza | PNG e giocatore |

Le competenze di mestiere (§3.2: commercio, cucina, riparazioni...) restano un quarto elenco a parte: si imparano con lo studio e il lavoro, non vengono dal corpo né dal carattere.

Regola per non confondere i livelli: un tratto della personalità dice quanto spesso il PNG sceglie un'azione, un'abilità dice quanto gli riesce. Un PNG poco onesto mente spesso, ma mente bene solo se ha un'abilità di inganno alta. Un PNG estroverso cerca compagnia, ma non per questo sa persuadere.

Tutte le abilità usano una scala da 0 a 100.

### Abilità fisiche (giocatore e PNG)

| Abilità | Cosa misura |
|---|---|
| Forza | Potenza muscolare, sollevare e spostare carichi |
| Resistenza | Sostenere uno sforzo a lungo |
| Velocità | Rapidità negli spostamenti |
| Agilità | Mobilità e cambi di direzione |
| Coordinazione | Controllo e combinazione dei movimenti |
| Destrezza | Precisione delle mani e dei gesti fini |

Elenco confermato dal committente il 2026-12-03 (D-026).

### Abilità sociali (solo PNG)

Elenco adottato (D-023), rivedibile con il prototipo:

| Abilità | Cosa misura | Da non confondere con |
|---|---|---|
| Persuasione | Convincere con gli argomenti | estroversione |
| Negoziazione | Trovare accordi e prezzi | ambizione |
| Ascolto | Capire cosa l'altro dice davvero | empatia |
| Intuito sociale | Accorgersi di bugie e stati d'animo | curiosità |
| Eloquenza | Parlare in modo chiaro e coinvolgente | socievolezza |
| Leadership | Guidare e coordinare un gruppo | assertività |
| Mediazione | Calmare un conflitto tra altri | generosità |
| Inganno | Mentire in modo credibile | onestà |
| Intimidazione | Imporsi con la pressione | impulsività |
| Insegnamento | Trasmettere quello che sa | pazienza |

La persuasione esce dalle competenze di §3.2 ed entra qui. L'empatia resta un tratto della personalità; l'ascolto è l'abilità corrispondente.

### Come funzionano le abilità sociali

Proposta adottata (D-023), da tarare con il prototipo.

**Dove servono.** Ogni operazione sociale del catalogo (§18.4) mette a confronto l'abilità di chi agisce con quella di chi riceve:

| Operazione | Chi agisce usa | Chi riceve si difende con |
|---|---|---|
| Persuadere, chiedere un favore | Persuasione | Intuito sociale, più la sua prudenza |
| Mentire, nascondere | Inganno | Intuito sociale |
| Minacciare | Intimidazione | Il proprio coraggio: assertività e rispetto verso chi minaccia |
| Pagare, prestare, trattare un prezzo | Negoziazione | Negoziazione |
| Predicare o diffondere, organizzare un evento, candidarsi | Eloquenza | Nessuno: decide quante persone raggiunge e quanto ricordano |
| Reclutare, fondare un gruppo, guidare un progetto | Leadership | Fiducia del bersaglio verso chi guida |
| Intervenire in un litigio tra altri | Mediazione | Risentimento tra le parti |
| Insegnare (genitori, maestri, colleghi esperti) | Insegnamento | Nessuno: decide quanto in fretta l'altro impara una competenza |
| Parlare, chiedere | Ascolto | Nessuno: decide quanto l'altro si confida e quanto ne esce rafforzata la relazione (§4.3) |

**Formula di base.** Probabilità di riuscita = 50 + (abilità di chi agisce − difesa) / 2, più i modificatori di relazione (fiducia, affetto, paura, §4.1), di personalità e di contesto (testimoni, luogo, orario), limitata tra 5 e 95. L'esito si estrae dallo stream casuale del sistema (§17.2), quindi è riproducibile. I pesi dei modificatori si fissano nei dati, non nel codice.

**Il giocatore non ha abilità sociali.** Al loro posto usa le **leve**: fatti veri sul bersaglio che il suo argomento tocca. Persuadere un PNG avido offrendo denaro, ricordargli un debito morale, citare una cosa che sa del suo passato. L'interprete (§18.3) segnala nel piano quali leve l'argomento usa; il server controlla che ogni leva esista davvero (il PNG tiene davvero al denaro, il giocatore conosce davvero quel fatto) e scarta le altre. Forza del giocatore = 50 + 10 per ogni leva verificata, fino a 90. L'AI non giudica la bravura con cui il giocatore scrive: riconosce solo a cosa si appella, e il resto lo calcola il gioco. Senza AI le leve si scelgono dal menu (§18.5). Così conta sapere chi si ha davanti, cioè giocare.

**Generazione (§17.4).** Valore iniziale = base per età (bassa nell'infanzia, cresce fino ai 30 anni, stabile poi) + bonus della professione (il venditore di auto in negoziazione, la maestra in insegnamento, il conduttore del TG in eloquenza, il sindaco in leadership) + una piccola spinta dalla personalità (l'estroversione aiuta l'eloquenza, l'empatia l'ascolto, mai più di un terzo del valore) + variazione individuale. Le abilità sociali non si ereditano geneticamente.

**Crescita.** Si migliora usandole: ogni prova dà un piccolo guadagno, un po' maggiore se riesce contro un avversario più forte, con rendimenti sempre minori verso 100. Un minore cresce più in fretta se vive con chi ha insegnamento alto. Non c'è declino con l'età, ma un'abilità lasciata inutilizzata per anni scende lentamente fino al suo valore di partenza, non oltre.


### Creazione del personaggio giocante

- Punti distribuiti liberamente tra le sei abilità fisiche.
- Valore medio iniziale 60: con sei abilità il budget è 360 punti.
- Ogni abilità parte tra 20 e 85 (confermato, D-026), così nessun personaggio nasce inutilizzabile o già al limite.

Esempio: forza 70, resistenza 65, velocità 55, agilità 60, coordinazione 55, destrezza 55 (totale 360).

### Generazione dei PNG

Le abilità fisiche e sociali dei PNG sono generate (§17.4), non estratte a caso una per una. Il valore iniziale tiene conto di patrimonio genetico, età, costituzione, storia personale, professione, attività e abitudini. Un fabbro di quarant'anni ha più forza di un impiegato coetaneo; un'anziana sarta ha poca velocità ma molta destrezza.

### Genetica ed ereditarietà

Modello avanzato ma semplificato:

- Ogni individuo ha un patrimonio genetico; ogni abilità fisica dipende da più varianti.
- I figli ereditano una combinazione dei patrimoni di entrambi i genitori. La ricombinazione crea differenze: fratelli della stessa coppia possono essere molto diversi.
- La genetica fissa predisposizione e potenziale, non il valore attuale. Ambiente, alimentazione, salute e allenamento decidono quanto di quel potenziale si sviluppa.
- **Principio:** un figlio eredita le predisposizioni dei genitori, non il loro allenamento.
- La genetica pesa molto, ma i figli non sono copie né risultati prevedibili.

Determinismo (§17.2): la ricombinazione usa un flusso casuale proprio, derivato dal seed del mondo e dall'identità del nuovo nato. Alla generazione iniziale si creano prima i patrimoni dei genitori e poi quelli dei figli, così le famiglie di partenza sono già coerenti tra loro.

Le abilità sociali non sono ereditarie: dipendono da personalità, educazione ed esperienza.

#### Modello (D-024)

Additivo a più geni, il più semplice che dia figli simili ai genitori ma non uguali.

- **Geni.** Ogni abilità fisica dipende da 8 geni. Ogni gene ha due copie, una per genitore, e ogni copia vale 0 o 1. Il punteggio genetico G di un'abilità è la somma delle 16 copie (da 0 a 16).
- **Geni condivisi.** Due degli 8 geni sono in comune tra abilità affini: forza e resistenza, velocità e agilità, coordinazione e destrezza. Così un figlio forte tende a essere anche resistente, senza che sia obbligatorio.
- **Potenziale** = 20 + 80 × G / 16, più uno scarto individuale non ereditario tra −5 e +5 (la fortuna dello sviluppo). Risultato tra 15 e 100.
- **Eredità.** Per ogni gene il figlio prende a caso una delle due copie della madre e una delle due del padre (estrazione dallo stream `hash(world_seed, "genetics", id_figlio)`). Fratelli della stessa coppia ricevono combinazioni diverse.
- **Mutazione.** Ogni copia ha una probabilità dello 0,5% di invertirsi. Serve a non far sparire la varietà in un borgo di circa 200 persone nel corso delle generazioni.
- **Nuovi arrivi.** Chi si trasferisce nel borgo riceve geni estratti dalle frequenze del catalogo, come i fondatori: porta varietà nuova.
- **Nessuna differenza per sesso** nel potenziale (scelta adottata, rivedibile).

**Fondatori.** Alla generazione (§17.4) i geni degli adulti si estraggono con frequenza 0,5 per copia (configurabile per abilità nel catalogo); poi i figli dei nuclei familiari si ottengono con le regole di eredità. L'assegnazione dei mestieri obbligatori preferisce, a parità di altri vincoli, chi ha il potenziale adatto (il fabbro tra i più forti), invece di truccare i geni a posteriori.

**Dal potenziale al valore attuale.** Valore attuale = potenziale × curva dell'età (§15.23) × sviluppo. Lo sviluppo va da 0,6 a 1,0 e riassume quanto la vita ha permesso di esprimere il potenziale: allenamento, alimentazione, salute, infortuni. Per i fondatori si stima da professione e abitudini; per i nuovi nati parte da 0,8 e poi lo cambia la simulazione.

**Numeri attesi** (simulazione di prova su 3.000 coppie): i figli seguono in media la media dei genitori; la deviazione tipica del potenziale è circa 10 punti; due fratelli differiscono in media di circa 7–8 punti per abilità.

**Dati salvati.** Per persona: 6 abilità × 8 geni × 2 copie, cioè meno di 100 bit, più lo scarto individuale e lo sviluppo. Il valore attuale si ricalcola, non si salva come verità separata.

**Test richiesti.** Con un seed fisso: stessi genitori e stesso id danno lo stesso figlio; i fratelli differiscono; la pendenza tra media dei genitori e figli resta vicina a 1; dopo 10 generazioni simulate la varietà non crolla.

### Crescita e invecchiamento

- Le fasi dello sviluppo sono legate a età fisse.
- Ogni abilità fisica ha la propria curva di crescita, maturità e declino.

Curve adottate (D-025), da tarare con il prototipo. Il fattore dell'età va da 0 a 1 e moltiplica il potenziale:

- **Crescita:** dalla nascita all'inizio del picco il fattore sale dolcemente (curva a S) da un valore iniziale a 1.
- **Picco:** fattore 1.
- **Declino:** dopo il picco scende di una quota fissa all'anno; dai 65 anni scende più in fretta; non va mai sotto un minimo.

| Abilità | Valore alla nascita | Picco | Declino annuo fino a 65 anni | Declino annuo dopo i 65 | Minimo |
|---|---|---|---|---|---|
| Forza | 0,10 | 25–35 anni | 0,8% | 1,5% | 0,35 |
| Resistenza | 0,15 | 20–30 anni | 0,7% | 1,3% | 0,35 |
| Velocità | 0,15 | 18–25 anni | 1,0% | 1,8% | 0,25 |
| Agilità | 0,20 | 18–25 anni | 0,9% | 1,6% | 0,30 |
| Coordinazione | 0,10 | 25–40 anni | 0,4% | 1,0% | 0,45 |
| Destrezza | 0,10 | 30–45 anni | 0,3% | 0,9% | 0,50 |

Esempi di fattore a 10, 50 e 80 anni: forza 0,42 / 0,88 / 0,54; velocità 0,65 / 0,75 / 0,33; destrezza 0,33 / 0,98 / 0,80. A ottant'anni si è lenti ma ancora abili con le mani, come voluto.

### Allenamento

Progressione equilibrata, uguale per giocatore e PNG (D-025). L'allenamento non cambia il potenziale genetico: cambia lo **sviluppo** di ogni abilità (da 0,6 a 1,0, vedi "Modello"), cioè quanto di quel potenziale si esprime.

**Attività.** Un catalogo di attività (`res://data/definitions/`) indica quanto ciascuna allena ogni abilità, da 0 a 1. Esempi:

| Attività | Abilità allenate |
|---|---|
| Pesi in palestra | forza 1,0; resistenza 0,3 |
| Corsa | resistenza 1,0; velocità 0,5 |
| Calcetto | agilità 0,8; velocità 0,7; coordinazione 0,6; resistenza 0,5 |
| Nuoto | resistenza 0,9; coordinazione 0,5; forza 0,4 |
| Ballo | coordinazione 1,0; agilità 0,6 |
| Lavoro al banco (falegname, sarto, orologiaio) | destrezza 0,8; coordinazione 0,4 |
| Lavoro pesante (fabbro, muratore, magazziniere) | forza 0,7; resistenza 0,6 |

Anche il lavoro conta come allenamento: il fabbro rinforza le braccia lavorando.

**Guadagno per sessione** = 0,01 × peso dell'attività × intensità × qualità × fattore dell'età × salute × (1 − sviluppo) / 0,4.

- Intensità: leggera 0,5, media 1, intensa 1,5.
- Qualità: da 0,5 (da soli, senza metodo) a 1,2 (con un buon istruttore o allenatore).
- Fattore dell'età: 1 fino a 30 anni, 0,7 a 50, 0,4 a 70.
- Il termine (1 − sviluppo) dà rendimenti sempre minori man mano che ci si avvicina al potenziale.

Verifica con questi numeri: un trentenne con potenziale 70 e sviluppo 0,8, tre sessioni medie a settimana, guadagna circa 4 punti in un mese e circa 12 in sei mesi.

**Perdita di forma.** Se per 14 giorni un'abilità non viene allenata, lo sviluppo scende di 0,002 al giorno verso 0,7, il livello di chi fa una vita sedentaria.

**Fatica e recupero.** Ogni persona ha una fatica da 0 a 100. Una sessione aggiunge 10 × peso × intensità; una notte di sonno buono ne toglie 25 (collegata al bisogno di energia, §3.2). Sopra 60 il guadagno si dimezza.

**Infortuni.** Probabilità per sessione = 0,2% × (1 + fatica / 25) × intensità, × 1,5 sopra i 50 anni. Un infortunio lieve toglie 0,05 di sviluppo all'abilità e la blocca per 1–3 settimane; uno grave (un caso su dieci) la blocca per 4–12 settimane e può lasciare un calo permanente del potenziale fino a 5 punti. Estrazioni dallo stream con seed.


---

# 4. Relazioni, conoscenza e reputazione

## 4.1 Relazioni multidimensionali

Dimensioni: affetto, fiducia, rispetto, paura, risentimento, attrazione (se pertinente e consensuale), debito morale. Intervallo −100…+100 con significato documentato; non tutte attive in ogni relazione. Tag controllati: collega, parente, amico, rivale, ex socio, conoscente.

## 4.2 Relazioni direzionali

A→B è indipendente da B→A e salvata separatamente.

## 4.3 Sistema della conoscenza

1. **Fatto del mondo:** ciò che è realmente accaduto.
2. **Osservazione:** ciò che un PNG ha percepito direttamente.
3. **Informazione ricevuta:** ciò che qualcuno gli ha raccontato.
4. **Credenza:** ciò che il PNG ritiene vero.
5. **Sospetto:** un'ipotesi non verificata.

Ogni informazione ha: fonte; momento di acquisizione; attendibilità stimata; trasformazioni o contraddizioni; persone a cui è stata comunicata. Un PNG non conosce un fatto solo perché è nel registro globale.

## 4.4 Pettegolezzi

Le voci si trasformano passando di persona in persona (interpretazione, dimenticanza, distorsione, scelta di diffondere, verifica o contestazione). Verità e diffusione sono distinte: la popolarità di una voce non la rende vera.

## 4.5 Reputazione

Globale, presso singoli PNG, presso gruppi, per comportamenti specifici (affidabile, generoso, inaffidabile, opportunista, competente, pericoloso). Deriva da eventi conosciuti e interpretati, mai da valutazione onnisciente.

---

# 5. Economia e attività

## 5.1 Principi

Economia deterministica. L'AI non crea né cancella denaro e beni. Ogni transazione è un evento verificabile.

## 5.2 Elementi economici

Denaro personale; tesoreria comunale (se prevista); inventari; magazzini delle attività; scorte e materie prime; produzione e consumo; prezzi; stipendi; debiti e crediti; costi di gestione; proprietà e affitti (fasi successive).

## 5.3 Transazioni

1. Verificare fondi sufficienti.
2. Verificare disponibilità e quantità.
3. Controllare prezzo e regole.
4. Applicare gli aggiornamenti in modo atomico.
5. Registrare mittente, destinatario, oggetto, quantità, prezzo, timestamp simulato.
6. Produrre un evento per la simulazione sociale.

Mai affidare all'AI l'esecuzione di una transazione.

## 5.4 Produzione

Ricette o processi; materie prime; capacità; tempi; costi; scorte; orari e personale. La produzione prosegue a livello astratto anche con l'interno non caricato.

## 5.5 Prezzi

Variano con domanda, disponibilità, costi, concorrenza. Prima versione: formule semplici, leggibili, testabili. Nessun modello generativo decide i prezzi.

---

# 6. Mondo, edifici e interazioni

## 6.1 Mappa

Visuale 2D top-down con tilemap, leggibile anche su schermi piccoli. Grafica ispirata ai giochi di ruolo classici, ambientazione contemporanea italiana.

La mappa iniziale rappresenta esclusivamente Borghetto, compatta e funzionale, senza allargarsi ai paesi vicini. Prima della tilemap si costruisce una base cartografica di riferimento e un inventario dei luoghi verificati (`MAP_REFERENCE.md`). La mappa può semplificare distanze e dettagli ma conserva la struttura spaziale riconoscibile.

La geografia è **fissa**: non viene generata né alterata proceduralmente ed è identica in ogni partita (§17.1).

## 6.2 Zone

Mappa esterna; interni; aree periferiche. Interni caricati graficamente solo quando servono; stato logico sempre persistente.

## 6.3 Edifici

Proprietario; categoria; orari; regole di accesso; porte e transizioni; stanze; oggetti interattivi; inventario; attività associate; stato di manutenzione. Accessi verificati dal server.

## 6.4 Interazioni

Azioni del gioco, non testo libero: parlare, comprare, vendere, usare, raccogliere, consegnare, aprire/chiudere, lavorare, riparare, accedere. Ogni azione indica requisiti, durata, effetti, fallimenti possibili, evento prodotto.

---

# 7. Tempo, calendario e simulazione

## 7.1 Durata

- 1 giorno di gioco = 1 ora reale.
- 1 minuto reale = 24 minuti di gioco (0,4 minuti di gioco per secondo reale).
- Il server è l'unica autorità sul tempo; i client ricevono lo stato temporale dal server.

Rapporto configurabile (`time.game_minutes_per_real_second`) per test e modalità alternative.

## 7.2 Tick

- Aggiornamenti frequenti: input, movimento, animazioni, sincronizzazione.
- Tick simulativi: bisogni, routine, decisioni.
- Eventi periodici: produzione, consumi, manutenzione.
- Consolidamento giornaliero: riepilogo, memoria, controlli di fine giornata.

Frequenze documentate in `TECHNICAL_ARCHITECTURE.md`.

## 7.3 Mezzanotte

1. Chiudere il periodo giornaliero e identificare gli eventi da consolidare.
2. Finalizzare transazioni e aggiornamenti deterministici.
3. Aggiornare bisogni, routine e obiettivi.
4. Generare un pacchetto sintetico di eventi.
5. Richiedere, se disponibile, un riepilogo AI.
6. Validare ogni proposta.
7. Applicare solo modifiche ammesse.
8. Salvare stato e riepilogo.
9. Avviare il nuovo giorno.

Se l'AI non risponde, si prosegue con riepilogo deterministico o senza. Nessuna funzione essenziale bloccata.

---

# 8. Architettura AI

## 8.1 Principio fondamentale

L'AI generativa è **centrale ma non autorevole**. Ha tre ruoli:

1. **Interprete:** traduce le intenzioni libere del giocatore in piani strutturati di operazioni sui mattoni sociali (§18.3).
2. **Voce dei PNG:** dialoghi contestuali coerenti con personalità, relazioni e conoscenze.
3. **Narratore:** descrive esiti, riepiloghi giornalieri e cronaca del borgo.

Propone e racconta; non decide. Ogni piano passa dalla validazione e dalla risoluzione deterministica del server.

**Deterministico:** generazione procedurale del mondo e degli eventi (§17); movimento e collisioni; bisogni; orari e routine; Utility AI; inventari; denaro e transazioni; produzione; accessi; relazioni numeriche; validazione e persistenza; regole multiplayer.

**AI:** interpretazione delle intenzioni in piani strutturati; dialoghi contestuali; formulazione naturale; sintesi eventi; proposte di ricordi; varianti espressive coerenti con il PNG.

## 8.2 AI provider indipendente

Interfaccia `AIProvider` con catena di ripiego, nell'ordine (D-012, D-015, D-018, D-019):

1. **Gemini** (primo, D-018): API di Google, modello `ai.gemini_model` (`gemini-4-hydrogen`, ragionamento medio). Chiave solo nella variabile d'ambiente `GEMINI_API_KEY` dell'host.
2. **Servizi gratuiti compatibili OpenAI** (D-019): Groq, OpenRouter, Mistral, NVIDIA NIM e simili, configurati in `ai.compat_services` (indirizzo, modello, nome della variabile con la chiave). Un servizio entra nella catena solo dopo aver superato la suite di prova (§18.8) con almeno il 90% di piani validi; l'ordine segue la qualità misurata.
3. **Claude tramite abbonamento** (riserva affidabile). L'host invoca Claude Code, installato e collegato all'account Claude di chi ospita la partita, in modalità non interattiva: `claude -p` con `--output-format json` e `--json-schema` (schema del piano), senza strumenti abilitati. Il piano arriva nel campo `structured_output` e passa comunque dal validatore. Nessuna chiave API: il consumo rientra nei limiti dell'abbonamento (limite per sessione di 5 ore e limite settimanale, condivisi con la chat e con lo sviluppo). Se nell'ambiente esiste `ANTHROPIC_API_KEY`, Claude Code usa quella chiave con addebito a consumo: l'host lo rileva e rifiuta la chiamata.
4. **Claude via API** (facoltativo): stesso contratto, per chi possiede una chiave della Claude Console; modello configurabile.
5. **Ricette e modello locale via Ollama**: il modello locale non inventa piani; sceglie una ricetta esistente e ne riempie i parametri (§8.7).
6. **Menu deterministico** (§18.5): nessuna AI.
7. **Mock** per i test automatici.

**Riserva parallela (D-019).** I provider remoti formano un'unica riserva: più richieste partono insieme da thread diversi e ognuna va al primo provider della catena libero e con quota; un provider occupato viene saltato. Il gestore del consumo mette in pausa solo il provider che ha raggiunto il proprio limite. Nessun provider è legato a una categoria di persone: lo stile per età, carattere e lessico viene dalla scheda del PNG nel prompt. Per i dialoghi ogni PNG riceve un **modello dei dialoghi** stabile alla prima conversazione con un giocatore (§8.3); se non è disponibile subentra un altro della stessa fascia con la stessa scheda. Intenzioni e piani usano l'intera riserva, perché il validatore ne garantisce la correttezza.

Ogni chiave (Gemini, servizi gratuiti, Claude via API) sta solo sull'host, in una variabile d'ambiente, mai nel client, nei salvataggi, nei log o in `res://`. I client non parlano mai con il provider: inviano l'intenzione all'host. Il gioco si avvia e si gioca senza Internet e senza API a pagamento, in modalità locale o a menu.

## 8.3 Dialoghi

Si genera testo solo quando un giocatore dialoga con un PNG, gli telefona o gli scrive (§18.9). Le conversazioni tra PNG sono interazioni di una categoria del catalogo (saluto, chiacchiera, notizia passata, richiesta, lite…), risolte dalla simulazione senza IA (D-030): cambiano relazioni e conoscenze e non producono battute generate. Se un giocatore le sente (D-029) vede battute dei modelli di frase della categoria; al più la cronaca le riassume.

**Modello dei dialoghi (D-019).** Assegnato alla prima conversazione con un giocatore e poi stabile (molti PNG non lo ricevono mai). Regole:
1. La simulazione decide il contenuto (cosa il PNG sa, vuole, nasconde, il tono); il modello lo mette in parole. Il contenuto non dipende dal modello.
2. I modelli usati per i dialoghi superano una prova sulla qualità del parlato, oltre alla suite dei piani.
3. Fasce di modelli legate alla personalità: i PNG con istruzione e arguzia basse (tratti della scheda, decisi dal generatore) parlano con modelli più semplici, quelli brillanti con i più capaci. Anche la fascia bassa deve restare coerente con i fatti: un modello che contraddice la scheda è escluso, perché "meno furbo" non significa "incoerente".
4. Se il modello assegnato non è disponibile subentra un altro della stessa fascia o superiore, con la stessa scheda e gli ultimi scambi.

**Stato (2026-12-03).** Esiste una voce v1 con un solo servizio per tutti i PNG, scelto in `ai.dialogue_voice` (spenta di serie): riceve la battuta già decisa e la scheda (età, mestiere, carattere, eloquenza, rapporto col giocatore, ultimi scambi) e ne riscrive la forma. Il gioco controlla che restino tutti i nomi e i numeri, che sia una riga sola e non troppo lunga; altrimenti, o in caso di errore o attesa oltre il limite, mostra la battuta del modello di frase. La prova sul parlato (regola 2) esiste come strumento, `tools/ai_eval/run_voice_eval.gd`: Groq `openai/gpt-oss-120b` ha superato il controllo dei fatti su 20 battute su 20 e ne ha cambiate 7; una soglia di accettazione non è ancora stata decisa. Le regole 3–4 (fasce, subentro) non sono ancora applicate.

Contesto al modello: identità e personalità del PNG; relazione col giocatore; conoscenze pertinenti; stato emotivo e obiettivi; luogo; cronologia recente. Mai l'intero mondo né segreti ignoti al PNG. Il testo generato non modifica lo stato: le azioni passano da richieste strutturate validate dal server.

## 8.4 Output strutturato

JSON con schema versionato: tipo; soggetto; motivazione; evidenza; valore o delta; confidenza. Il server verifica campi obbligatori, tipi e intervalli, ID esistenti, coerenza con gli eventi, permessi, campi protetti. Output non validi rifiutati senza danni allo stato.

## 8.5 Memoria

`pinned_facts`, `recent_events`, `beliefs`, `knowledge_sources`. Limiti, date, consolidamento, correzione. Un fatto importante non si elimina perché vecchio; un sospetto non diventa certezza nella compressione.

**Stato (2026-12-03).** Esiste la v1 dei ricordi dei PNG sul giocatore: fatti fissati (incontro, bugia scoperta) ed eventi recenti con data, dimenticati dopo 3 giorni e al massimo 10, salvati con il mondo. Credenze, fonti, correzione e ricordi tra PNG non ci sono ancora.

## 8.6 Costi, latenza, riproducibilità

- Ogni chiamata ha un tempo massimo (`ai.timeout_seconds`); oltre, si passa al provider successivo della catena.
- Contesto minimo e stabile (istruzioni e cataloghi in testa, cache dei prompt), per contenere costi e attese.
- Contatore delle chiamate per provider, visibile all'host; per l'API anche token, costo stimato e limite di spesa configurabile. Il consumo dell'abbonamento è governato dal gestore di §8.7.
- Ogni interpretazione eseguita è salvata con l'intenzione (§18.8): ricaricare una partita non richiama l'AI per ricostruire il passato.

## 8.7 Uso massimo dell'abbonamento: ricette e gestore del consumo

> Aggiunto nella v1.5 (D-015). Il modello locale è molto meno affidabile: Claude deve lavorare dove la qualità conta di più, e ogni sua risposta deve essere riusata.

**Ricette.** Ogni piano prodotto da Claude e validato diventa una ricetta: forma tipica dell'intenzione, parametri (bersaglio, mezzo, luogo, entità nuove), piano a parametri ed esempi. Quando arriva un'intenzione, il modello locale prova prima a riconoscerla come una ricetta nota e a riempirne i parametri: è un compito di scelta, molto più facile che inventare un piano. Sotto una soglia di confidenza l'intenzione va in coda per Claude, oppure al menu se Claude non è disponibile. Più si gioca, più ricette esistono e meno chiamate a Claude servono.

- Ricette imparate in partita: in `user://`, salvate con il mondo.
- Libreria comune: in `res://data/definitions/recipes/`, scritta e rivista durante lo sviluppo. Una ricetta imparata entra nella libreria comune solo dopo revisione e con i suoi test.

**Code a priorità.**

| Priorità | Lavoro | Quando |
|---|---|---|
| 1 | Intenzioni, dialoghi e telefonate del giocatore non coperti da una ricetta | subito |
| 2 | Risposte dei PNG ai messaggi (§18.9) | entro un tempo plausibile per il PNG |
| 3 | Regista sociale: Claude legge il riassunto del borgo e propone obiettivi e progetti per i PNG; la simulazione li valida | ogni ora reale |
| 4 | Cronaca del borgo, consolidamento dei ricordi dei PNG, voci di paese | ogni ora reale |
| 5 | Revisione dei piani del modello locale e proposta di nuove ricette | quando avanza quota |

**Gestore del consumo.** Conta le chiamate nella finestra di 5 ore e nella settimana, registra i rifiuti per limite raggiunto e stima la capacità residua: Anthropic non pubblica numeri precisi, quindi la stima è empirica. Vicino al limite riserva la quota alla priorità 1 e rimanda i lavori periodici alla finestra successiva. A quota esaurita la catena passa alle ricette con il modello locale, poi al menu. Il gioco non si blocca mai in attesa di Claude.

**Regole.**

- I lavori periodici producono solo testi o proposte validate: non modificano mai lo stato direttamente (§8.1).
- Solo l'host usa il proprio abbonamento; i client non chiamano mai Claude. L'uso con più giocatori dipende dalla verifica delle condizioni d'uso (§15).
- Lo sviluppo con Claude Code (cataloghi, frasi modello, ricette iniziali, revisioni) consuma la stessa quota: le sessioni di sviluppo e di gioco vanno pianificate di conseguenza.

---

# 9. Multiplayer e rete

## 9.1 Modello

Host PC autorevole (mondo, regole, PNG, persistenza); client PC e smartphone inviano input e mostrano stato autorizzato. Il client non decide denaro, inventari, posizioni definitive o esiti. Prima implementazione LAN, senza precludere l'online.

## 9.2 Numero di giocatori

Nessun limite di design arbitrario: parametro di configurazione determinato da benchmark. Valore iniziale prudente, aumentato solo dopo test di carico documentati.

## 9.3 Sincronizzazione

Solo ciò che serve: zona corrente, entità visibili, oggetti e interazioni pertinenti, stato del giocatore, ora, eventi autorizzati. Replicazione per zona o stanza. Nessuna informazione privata senza motivo di gameplay.

## 9.4 Disconnessioni

Timeout; riconnessione; ripristino stato; comportamento del personaggio disconnesso; chiusura host; salvataggio periodico e recupero. Nessuna duplicazione di giocatori né perdita di transazioni.

## 9.5 Smartphone

Pulsanti grandi; joystick virtuale o tap-to-move; interazioni contestuali; testi leggibili; menu adattivi; nessuna dipendenza da hover o tastiera. Client = app Godot esportata, non browser.

---

# 10. Persistenza e dati

- `user://` per dati runtime; `res://` solo per risorse di progetto.
- JSON nella prima versione; definizioni statiche separate dallo stato runtime.
- Ogni documento persistente: `schema_version`, ID stabile, timestamp/giorno quando utile, dati validati.
- Scrittura temporanea + sostituzione atomica; backup rotanti; validazione in lettura; migrazioni; registro eventi economici; recupero da file mancanti o corrotti.
- Nessun JSON unico enorme: dati per entità e responsabilità.
- Ogni mondo salva il proprio `world_seed`, la versione del generatore che lo ha creato e lo stato degli stream casuali (§17.2). Un aggiornamento del generatore non modifica i mondi già creati.
- Event log strutturato: ID, giorno e minuto simulato, tipo, attori, luogo, dati, visibilità, riferimenti. Base per cronologia, memoria, pettegolezzi, riepiloghi e debug.

Struttura delle cartelle: `TECHNICAL_ARCHITECTURE.md`.

---

# 11. Interfaccia e direzione visiva

## 11.1 Stile

Top-down 2D; tilemap; personaggi riconoscibili con animazioni essenziali; ambientazione contemporanea italiana; UI pulita; desktop e smartphone. Stile definitivo, risoluzione e tile si fissano con un prototipo visivo; valori provvisori in `DECISIONS.md` (D-004).

## 11.2 Interfacce essenziali

**Prima versione:** HUD con ora, giorno e stato; movimento e interazione contestuale; dialogo; inventario; denaro; mappa o indicatore di posizione; impostazioni; stato rete.

**Successive:** diario; registro informazioni e voci; scheda relazioni; attività e proprietà; pannello amministrazione host; cronologia del borgo.

---

# 12. Roadmap

Fasi, criteri di accettazione e stato in `ROADMAP.md`. Sviluppo per vertical slice; nessuna fase inizia se la precedente non supera i criteri.

---

# 13. Requisiti non funzionali

- **Affidabilità:** partita avviabile e giocabile anche senza servizi AI (modalità a menu, §18.5); errori di rete e AI non corrompono i dati; economia atomica; recupero di un salvataggio valido.
- **Prestazioni:** niente elaborazioni inutili per PNG lontani; frequenza grafica separata da quella simulativa; interni non visitati simulati in astratto; misurare CPU, memoria, traffico, tempi di salvataggio.
- **Privacy e sicurezza:** dati minimi ai provider cloud; nessun segreto nei client; validazione server di ogni input di rete; limiti di frequenza e dimensione; testi AI non attendibili; il modello non esegue codice o comandi.
- **Manutenibilità:** sistemi separati; schemi versionati; test per regole economiche e sociali; log tecnici separati da quelli narrativi; documentazione aggiornata col codice.

---

# 14. Regole di implementazione per Claude Code

Claude Code si comporta come un team tecnico che sviluppa un prodotto incrementale, non come un generatore che riscrive tutto a ogni richiesta.

## 14.1 Regole inderogabili

1. Leggere questo documento prima di modificare il progetto.
2. Non cambiare i pilastri di design senza motivazione e approvazione.
3. Non implementare tutte le fasi contemporaneamente.
4. Non creare sistemi fittizi presentandoli come completi.
5. Non introdurre API a pagamento come dipendenza obbligatoria.
6. Non inserire chiavi o credenziali nel client.
7. Non affidare all'AI generativa regole economiche o stato autorevole.
8. Non salvare dati runtime in `res://`.
9. Non introdurre dipendenze esterne senza verificarne licenza, manutenzione e compatibilità.
10. Non procedere oltre una fase se i criteri di accettazione non sono soddisfatti.

## 14.2 Metodo di lavoro

1. Ispezionare lo stato effettivo del repository.
2. Riassumere obiettivo e file coinvolti.
3. Proporre una soluzione coerente con l'architettura.
4. Implementare una porzione verticale completa.
5. Eseguire il progetto e i test.
6. Correggere gli errori.
7. Aggiornare documentazione e checklist.
8. Dichiarare cosa è completato, parziale o mancante.

## 14.3 Decisioni mancanti

Non inventare requisiti importanti. Se una decisione blocca: decisione necessaria; alternative; pro e contro; raccomandazione. Dettagli minori: soluzione più semplice, documentata in `DECISIONS.md`, modificabile.

## 14.4 Documenti di progetto

- `docs/GDD.md` — visione e regole di gioco.
- `docs/TECHNICAL_ARCHITECTURE.md` — componenti e flussi tecnici.
- `docs/ROADMAP.md` — fasi, stato e criteri di accettazione.
- `docs/DECISIONS.md` — decisioni e motivazioni.
- `docs/ACCESSIBILITY.md` — accessibilità dell'interfaccia (WCAG 2.2 AA).
- `CHANGELOG.md` — modifiche rilevanti.

---

# 15. Decisioni ancora aperte

1. Risoluzione, dimensione tile e stile artistico definitivo (provvisorio: D-004).
2. Personaggio giocante: avatar libero o predefinito.
3. Creazione del personaggio: aspetto e storia; per le abilità fisiche è decisa la distribuzione a punti (§3.6).
4. Ciclo di vita, età e successione degli abitanti.
5. Profondità di famiglie, coppie e relazioni sentimentali.
6. Sistema legale: infrazioni, prove, forze dell'ordine, conseguenze.
7. Proprietà immobiliari, affitti e costruzione.
8. Persistenza del mondo con host spento.
9. Modalità online oltre la LAN.
10. Numero di giocatori supportato (da benchmark).
11. Modello AI locale e requisiti hardware.
12. Distribuzione, aggiornamenti e gestione dei salvataggi.
13. ~~Proporzione tra abitanti generati e cast scritto a mano~~ — risolta: tutti gli abitanti sono generati a ogni partita (D-013).
14. ~~Attività nei locali~~ — risolta (D-020): ogni edificio ha luoghi ben definiti e fissi; si può costruire nei lotti vuoti e aprire nuove attività (§17.9).
15. ~~Seed in multigiocatore~~ — risolta (D-020): tutti i giocatori di una partita condividono lo stesso seed e lo stesso borgo (§17.2).
16. ~~Spazio per i luoghi di lavoro~~ — risolta (D-021): soluzione mista, attività riunite in 12 edifici più un ampliamento a sud-ovest (§17.10, "Edifici delle attività").
17. Condizioni d'uso di Anthropic per l'uso di Claude Code con abbonamento come interprete del gioco (§8.2), in particolare quando partecipano altri giocatori.
18. ~~Abilità fisiche~~ — risolta (D-026): confermate le sei di §3.6.
19. ~~Abilità sociali: elenco e funzionamento~~ — risolta (D-023): dieci abilità, confronto con la difesa del bersaglio, crescita con l'uso (§3.6). Pesi da tarare.
20. ~~Azioni sociali del giocatore~~ — risolta (D-023): leve verificate dal server al posto delle abilità (§3.6).
21. ~~Limiti dei punti del giocatore~~ — risolta (D-026): da 20 a 85 per abilità, 360 punti in tutto.
22. ~~Modello genetico~~ — risolta (D-024): 8 geni additivi per abilità, eredità mendeliana con seed, mutazione allo 0,5% (§3.6).
23. ~~Curve per età e allenamento~~ — risolta (D-025): parametri per abilità, guadagno per sessione, fatica, infortuni (§3.6). Numeri da tarare.

Non bloccare le prime fasi con decisioni non ancora necessarie.

---

# 16. Definizione del successo

Borghetto è sulla strada giusta quando si può avviare una partita e osservare un piccolo gruppo di abitanti che: lavora e gestisce i propri bisogni; persegue obiettivi personali; ricorda eventi significativi; sviluppa relazioni non necessariamente reciproche; conosce solo ciò che ha appreso; diffonde informazioni vere o distorte; reagisce alle azioni dei giocatori; modifica i piani quando cambiano le circostanze; continua a vivere senza la presenza costante del giocatore.

Il giocatore deve poter tentare un piano che nessuno ha previsto (fondare un gruppo, rovesciare il sindaco, diffondere un credo) e vedere il borgo reagire in modo credibile, anche con un fallimento.

Due partite avviate con seed diversi devono raccontare storie diverse nello stesso paese: altri abitanti, altre amicizie e rivalità, altri problemi, altre occasioni. Due partite con lo stesso seed devono partire identiche.

Il giocatore deve poter tornare in un luogo e scoprire che qualcosa è cambiato: un rapporto si è deteriorato, un'attività ha problemi, due abitanti hanno fatto pace, una voce si è diffusa o un'opportunità è scomparsa.

La qualità non si misura dal numero di dialoghi generati dall'AI, ma dalla credibilità delle conseguenze e dalla capacità dei sistemi di produrre storie interessanti senza essere programmate una per una.

---

# 17. Generazione procedurale

> Capitolo aggiunto nella v1.3 (`DECISIONS.md`, D-011). È in coda per non cambiare la numerazione dei capitoli precedenti, già citata da codice e documenti.

## 17.1 Principio: palcoscenico fisso, vita procedurale

| Fisso (uguale in ogni partita) | Procedurale (diverso a ogni partita) |
|---|---|
| Geografia di Borghetto (derivata da Torbiato): strade, piazza, chiesa, aree verdi, posizione degli edifici (§6.1, `MAP_REFERENCE.md`) | Abitanti: identità, personalità, professioni, abitudini, obiettivi, segreti, storie pregresse |
| Edifici e locali come contenitori: forma, porte, interni, capienza | Relazioni iniziali e loro evoluzione: parentele, coppie, amicizie, rivalità, conoscenze |
| Regole del gioco: azioni, economia, accessi, tempo | Eventi: feste, imprevisti, problemi quotidiani, occasioni di lavoro, avvenimenti comunitari |
| Calendario delle ricorrenze pubbliche generiche (festa patronale, mercato, festività) | Come ogni ricorrenza si svolge e chi vi partecipa |
| Cataloghi di contenuti (tratti, professioni, modelli di evento e di dialogo, nomi di fantasia) | Combinazioni scelte dai cataloghi, parametri economici iniziali, routine |

Proceduralità non significa caso puro: è **generazione a vincoli** da cataloghi curati, che produce mondi diversi ma sempre plausibili per un piccolo borgo bresciano contemporaneo.

## 17.2 Seed e determinismo

- Ogni nuova partita riceve un `world_seed` (scelto a caso o indicato dal giocatore). Stesso seed e stessa versione del generatore producono lo stesso mondo iniziale.
- Dal `world_seed` si derivano **stream casuali separati** per sistema ed entità (per esempio `hash(world_seed, "population")` o `hash(world_seed, "events", giorno)`). Aggiungere un sistema o un abitante non sposta i numeri estratti dagli altri.
- Due momenti distinti:
  - **Generazione iniziale**, alla creazione del mondo: interamente deterministica dal seed. Il risultato viene salvato e da quel momento è stato di gioco: non si rigenera.
  - **Evoluzione**, durante la partita: eventi, decisioni e variazioni usano gli stream salvati con il mondo. Con lo stesso stato e gli stessi input la simulazione produce lo stesso esito, condizione necessaria per test, debug e riproduzione di un bug.
- **Multigiocatore (D-020):** tutti i giocatori di una partita giocano nello stesso borgo, generato da un unico seed scelto dall'host.
- Solo l'host genera ed estrae numeri casuali; i client ricevono i risultati (§9.1).
- Ogni scelta casuale è **pesata e limitata**: distribuzioni con minimi e massimi, mai valori estremi non previsti dal catalogo.

## 17.3 Dati e generatori

- Cataloghi in `res://data/definitions/procgen/` (versionati, validati all'avvio come le zone): tratti e loro intervalli, archetipi, professioni e requisiti, abitudini, modelli di evento, modelli di frase, liste di nomi e cognomi di fantasia.
- Generatori come logica pura, senza scene, testabili headless. Ogni generatore riceve seed, cataloghi e stato già generato; restituisce dati e un **rapporto di generazione** (scelte fatte, vincoli applicati, tentativi scartati) consultabile in debug.
- Dopo la generazione un **validatore** controlla gli invarianti (§17.8). Un mondo non valido viene rigenerato con un sotto-seed successivo e l'evento finisce nel log: non si avvia mai una partita con dati incoerenti.
- L'AI generativa **non** genera il mondo né i suoi parametri: può solo riformulare testi già decisi dai generatori (§8.1).

## 17.4 Abitanti

Ordine di generazione, ogni passo vincolato dai precedenti:

1. **Nuclei e abitazioni:** quante persone vivono in ogni casa, nel rispetto della capienza; famiglie, coppie, coinquilini, persone sole.
2. **Identità:** nome e cognome di fantasia (stesso cognome nei nuclei familiari), età coerente con il ruolo nel nucleo.
3. **Personalità:** tratti di §3.2 estratti da distribuzioni del catalogo, con poche correlazioni controllate (per esempio impulsività e prudenza non entrambe massime).
3b. **Genetica e abilità fisiche (§3.6):** prima i geni degli adulti, poi quelli dei figli per eredità; il valore attuale nasce dal potenziale, corretto per età e sviluppo. Al passo 4 i mestieri obbligatori tengono conto del potenziale.
3c. **Abilità sociali (§3.6):** da personalità, età, professione e storia personale.
4. **Lavori, ruoli e hobby:** prima i mestieri obbligatori di §17.10, poi i posti facoltativi del catalogo, poi pensionati, studenti, disoccupati e pendolari entro proporzioni configurabili; quindi i ruoli istituzionali iniziali e gli hobby.
5. **Competenze:** derivate da professione, età e interessi.
6. **Abitudini e routine:** dai modelli di routine della professione, modulati dalla personalità (mattiniero, abitudinario, socievole) e dai luoghi preferiti.
7. **Valori, obiettivi, paure, segreti:** scelti da cataloghi compatibili con età, professione e situazione economica.
8. **Storia pregressa:** pochi fatti passati generati come eventi del mondo datati (un vecchio litigio, un favore ricevuto, un trasferimento). Alimentano relazioni, memorie e conoscenze, così la storia non resta solo testo descrittivo.

## 17.5 Relazioni

- **Strutturali**, da vincoli: parentele e coppie dai nuclei, colleghi dai posti di lavoro, vicini dalla mappa.
- **Sociali**, con probabilità guidate da compatibilità di personalità, età, interessi, luoghi frequentati e storia pregressa: amicizie, simpatie, antipatie, rivalità, conoscenze superficiali.
- Valori iniziali nelle dimensioni di §4.1, direzionali (§4.2): A può stimare B senza reciprocità.
- **Evoluzione autonoma:** le relazioni cambiano solo per eventi della simulazione (incontri, favori, torti, voci), mai per deriva casuale senza causa. La casualità decide *se* due persone si incontrano o *come* reagiscono entro la loro personalità, non il risultato senza motivo.
- Limiti di tutela: nessuna relazione sentimentale che coinvolga minori; tra parenti stretti adulti è ammessa (D-032); contenuti delicati entro il tono di §1.4 e le decisioni aperte di §15.
- **Tipi, corteggiamento, attrazione, tradimenti, figli (D-032):** ogni relazione ha un tipo ricavato da soglie ed eventi (sentimentale, amicizia, ostilità, lavoro, famiglia). Il corteggiamento procede a tappe (complimento, invito, appuntamento, dichiarazione, convivenza, matrimonio, rottura) con il consenso dell'altro. Ogni PNG ha un orientamento e preferenze per tratti visibili (capelli, occhi, statura, peso, barba). Sono ammessi i tradimenti, scopribili da testimoni e voci. Le coppie possono avere figli per caso o per scelta.
- **Aspetto (D-033):** carnagione, capelli, occhi, statura, peso, tono muscolare, barba, seno e glutei, generati ed ereditati dai genitori. Si descrivono a parole nella scheda; dei minori solo i colori. Stato: generazione, scheda e sprite completi: colori (D-064), corporatura e statura (D-065), corpi femminili (D-066); mancano i corpi da bambino.
- **Attrazione (D-034):** orientamento e preferenze per capelli, occhi, statura, corporatura e barba danno un punteggio da 0 a 100, a senso unico, sempre 0 con i minori. Stato: generazione e calcolo completi; usato dal corteggiamento del giocatore.
- **Corteggiamento del giocatore e mini creazione (D-035):** a inizio partita il giocatore sceglie sesso, età adulta e aspetto. Dal menu Azioni corteggia un PNG adulto a tappe (frequentazione, fidanzamento, convivenza, matrimonio, rottura); il PNG accetta se simpatia, confidenza e attrazione superano soglie fisse. Stato: completo per il giocatore; corteggiamento tra PNG, effetti su casa e famiglia, memoria e voci mancanti.
- **Norma con rare eccezioni (D-036):** principio di tutto il gioco. Ogni sistema segue la norma, con una piccola probabilità di eccezioni scritta nei dati, legata al seme e mai contro le tutele. Oggi: colpo di fulmine e ripensamento nel corteggiamento; 1 o 2 abitanti fuori dal comune per paese (talento, bellezza, carattere imprevedibile). Mancano gli eventi rari tra PNG.
- **Giornate fuori norma (D-037):** malattia, lavoro saltato per il bar, giornata no, ottimo umore; al massimo una al giorno per PNG, più frequenti per chi è imprevedibile o impulsivo. Stato: posizioni e tono completi; spiegazioni a parole e voci mancanti.
- **Incontri tra abitanti (D-038):** saluto, chiacchiere, risata, aiuto, discussione, corteggiamento tra adulti, più rari litigi seri e confidenze; simpatia per direzione e confidenza in comune, salvate. Stato: simulazione e salvataggio completi; visibilità al giocatore, voci, coppie tra PNG e routine sociali mancanti.
- **Incontri visibili (D-039):** fumetti con parole entro 5 m, solo un segno più lontano, una coppia alla volta nella folla. Stato: completo per la vista; battute generiche, senza IA e senza ricordi.

## 17.6 Eventi

Un **regista degli eventi** deterministico valuta ogni giorno, e a intervalli durante il giorno, un catalogo di modelli di evento.

- Ogni modello ha: precondizioni sullo stato del mondo, peso, partecipanti richiesti, luogo, durata, effetti, tempo di ricarica, visibilità (chi lo vede o ne viene a sapere).
- Famiglie di eventi: **ricorrenze** (calendario fisso, svolgimento generato); **imprevisti** (guasto, malattia, furto, maltempo); **problemi quotidiani** (scorte finite, lite tra vicini, ritardo); **occasioni di lavoro** (posto vacante, commessa, apertura o chiusura di un'attività); **avvenimenti comunitari** (raccolta fondi, riunione, lavori pubblici).
- **Ritmo controllato:** un budget di intensità per giorno e per settimana evita giornate vuote e catene di drammi; gli eventi gravi sono rari e hanno tempi di ricarica lunghi.
- Gli eventi **nascono dallo stato**, non da un'estrazione cieca: un'occasione di lavoro esiste perché un'attività è a corto di personale; una lite esiste perché il risentimento ha superato una soglia.
- Ogni evento produce voci nell'event log (§10) e quindi conoscenze, pettegolezzi e reputazione (§4).

## 17.7 Dialoghi, economia, vita quotidiana

**Dialoghi.** Livello base deterministico, sempre disponibile: modelli di frase scelti in base a personalità, relazione con l'interlocutore, umore, luogo e conoscenze del PNG, con varianti contro le ripetizioni. Il contenuto (cosa il PNG dice) deriva solo da ciò che il PNG sa (§4.3); la forma può essere riformulata dall'AI se presente (§8.3). Senza AI il gioco resta completo.

**Attività economiche.** La domanda nasce dai bisogni e dalle abitudini degli abitanti; l'offerta da produzione, scorte e orari; i posti di lavoro dal fabbisogno di personale. Il generatore fissa solo il punto di partenza (denaro, scorte, prezzi base, stipendi) entro intervalli bilanciati; da lì le dinamiche sono simulazione deterministica (§5). Nessuna generazione può creare denaro o beni fuori dalle transazioni.

**Vita quotidiana.** Le routine generate sono preferenze (§3.5). Le abitudini cambiano per cause registrate: un nuovo lavoro, una relazione, un evento, un bisogno ripetuto. Le piccole variazioni quotidiane (orari, percorsi, soste) usano lo stream casuale dell'abitante, così restano riproducibili.

## 17.8 Verifica

- **Riproducibilità:** test che generano due volte lo stesso seed e confrontano l'impronta (hash) dell'intero mondo.
- **Invarianti su molti seed** (per esempio 200 nei test): nessuna casa oltre la capienza; ogni mestiere obbligatorio di §17.10 coperto; ogni attività con il personale minimo; nessun abitante con due lavori; età coerenti nei nuclei; nessun riferimento a entità inesistenti; nessuna relazione vietata; economia iniziale entro gli intervalli.
- **Varietà misurata:** metriche confrontate tra seed (distribuzione dei tratti e delle professioni, numero di amicizie e rivalità, eventi della prima settimana). Due seed non devono produrre mondi quasi identici.
- **Debug:** seed e versione del generatore visibili nella scena di debug; rapporto di generazione esportabile; avvio di un mondo con un seed preciso da riga di comando.

## 17.9 Limiti e tutele

- La proceduralità non tocca la geografia, le regole economiche o gli accessi.
- Nomi solo da liste di fantasia curate; nessuna combinazione di nome, attività e indirizzo che ricalchi persone o esercizi reali di Torbiato o dintorni (D-002, D-013); nessuna insegna reale.
- **Luoghi fissi (D-020):** ogni edificio ha luoghi ben definiti e uguali in ogni partita: lo stesso locale ospita sempre la stessa attività; cambiano solo le persone, i nomi di fantasia e i parametri iniziali. Durante la partita gli abitanti e il giocatore possono costruire nei **lotti vuoti** segnati sulla mappa e aprirvi nuove attività (§18.4, "avviare un'attività"); regole di permessi, costi e tempi da definire con proprietà e costruzione (§15.7).
- Tutti gli abitanti sono generati a ogni partita; non esiste un cast fisso (D-013).
- Gli invarianti di §17.8 valgono anche per i contenuti aggiunti in seguito: un nuovo catalogo entra solo con i suoi test.

## 17.10 Mestieri, ruoli e hobby

> Aggiunto nella v1.5 su richiesta del committente (`DECISIONS.md`, D-016).

Tre livelli distinti, da non confondere:

- **Lavoro:** fonte di reddito, con orari, luogo e competenze. Ogni abitante ne ha al massimo uno; chi non lavora ha uno stato (studente, pensionato, disoccupato, casalingo).
- **Ruolo istituzionale:** sindaco, consiglieri comunali, presidente di un'associazione. Si somma al lavoro, si ottiene e si perde nel gioco (elezioni, nomine, sfiducia; §18.2).
- **Hobby:** da 0 a 3 per abitante, scelti da un catalogo. Danno competenze, abitudini nel tempo libero e occasioni di incontro, ma nessun reddito formale. Esempi: allenatore della squadra di calcio, coro, banda, orto, cucina, pesca, bocce, carte, lettura, musica, ciclismo, fotografia, volontariato, cartomanzia, collezionismo. Un hobby diventa un'attività informale solo con un'azione esplicita (§18.4, "avviare un'attività").

### Mestieri obbligatori

All'inizio di ogni partita il generatore assegna almeno questi posti a residenti di Borghetto. Il **genere è sempre casuale**, indipendente dal mestiere, con una sola eccezione: i due posti di attore sono un uomo e una donna. L'età è adulta e scelta in un intervallo plausibile per il mestiere, definito nel catalogo (per esempio un preside non ha 25 anni).

| Area | Mestiere | Posti | Luogo di lavoro |
|---|---|---|---|
| Comunità | Prete | 1 | chiesa e canonica |
| Comunità | Sagrestano | 1 | chiesa |
| Comunità | Agente di polizia locale (uno è il comandante) | 2 | comando della polizia locale |
| Comunità | Impiegato comunale | 1 | municipio |
| Comunità | Postino | 1 | ufficio postale e giro di consegna |
| Comunità | Bibliotecario | 1 | biblioteca |
| Istruzione | Preside | 1 | scuola |
| Istruzione | Insegnante | 1 | scuola |
| Istruzione | Maestro d'asilo | 1 | asilo |
| Salute | Medico | 1 | ambulatorio |
| Salute | Dentista | 1 | ambulatorio |
| Salute | Oculista | 1 | ambulatorio |
| Salute | Psicologo | 1 | ambulatorio |
| Salute | Infermiere | 1 | ambulatorio |
| Salute | Farmacista | 1 | farmacia |
| Salute | Chimico | 1 | laboratorio di analisi nel poliambulatorio |
| Salute | Veterinario | 1 | ambulatorio veterinario |
| Salute | Badante | 1 | case degli assistiti |
| Professioni | Direttore della filiale bancaria | 1 | banca |
| Professioni | Avvocato | 1 | studio |
| Professioni | Notaio | 1 | studio |
| Professioni | Agente immobiliare | 1 | agenzia |
| Media | Capo redattore (dirige la redazione locale) | 1 | redazione |
| Media | Giornalista | 1 | redazione e paese |
| Media | Speaker radiofonico | 1 | studio della radio locale |
| Media | Conduttore del TG locale | 1 | studio della TV locale |
| Spettacolo | Attore e attrice | 2 (un uomo e una donna) | teatro e set, spesso fuori paese |
| Sport | Atleta professionista | 1 | campo sportivo e gare fuori paese |
| Tecnologia | Game developer | 1 | casa o piccolo studio |
| Commercio | Titolare dell'autosalone (auto usate) | 1 | autosalone |
| Commercio | Responsabile del negozio di animali e del rifugio (canile e gattile) | 1 | negozio di animali e rifugio |
| Commercio | Venditore di PC e ricambi | 1 | negozio di informatica |
| Artigianato | Falegname | 1 | falegnameria |
| Artigianato | Fabbro | 1 | officina del fabbro e a domicilio |
| Artigianato | Idraulico | 1 | a domicilio |
| Artigianato | Elettricista | 1 | a domicilio |
| Artigianato | Muratore | 1 | cantieri |
| Artigianato | Meccanico | 1 | officina |
| Artigianato | Sarto | 1 | sartoria |
| Artigianato | Parrucchiere o barbiere | 1 | salone |
| Commercio | Gestore del supermercato | 1 | supermercato (oggi Alimentari La Dispensa) |
| Commercio | Titolare della ferramenta | 1 | ferramenta |
| Commercio | Ristoratore | 1 | ristorante |
| Commercio | Barista | 1 | Bar Al Campanile |
| Commercio | Pasticcere | 1 | pasticceria |
| Commercio | Panettiere | 1 | panetteria |
| Commercio | Macellaio | 1 | macelleria |
| Commercio | Edicolante-tabaccaio | 1 | edicola-tabacchi |
| Commercio | Fioraio | 1 | fioreria |
| Territorio | Viticoltore e cantiniere | 1 | cantina e vigneti |
| Trasporti | Camionista | 1 | fuori paese, rientra la sera |
| Trasporti | Tassista | 1 | piazza e chiamate |
| Trasporti | Corriere | 1 | consegne in paese e nei dintorni |
| Sport | Personal trainer | 1 | allenamenti in palestra (D-031) |
| Sport | Allenatore di tennis | 1 | lezioni sul campo da tennis (D-031) |

Totale: 55 mestieri, 57 posti (corriere e chimico aggiunti il 2026-12-03, D-028; personal trainer e allenatore di tennis lo stesso giorno, D-031). I nomi dei mestieri sono forme generiche e valgono per qualsiasi genere.

### Edifici delle attività

Assegnazione fissa, uguale in ogni partita (D-020, D-021). Più attività possono stare nello stesso edificio, su piani o locali diversi.

| Edificio | Posizione | Attività |
|---|---|---|
| A. Municipio | vicino alla piazza | uffici comunali, polizia locale con un piccolo carcere (due celle per brevi soste, D-043), ufficio postale, biblioteca (piano superiore) |
| B. Palazzo degli uffici | piazza | banca (piano terra); studi di avvocato e notaio, agenzia immobiliare (sopra) |
| C. Portici nord | piazza | panetteria, pasticceria, macelleria, edicola-tabaccheria |
| D. Portici sud | piazza | fioreria, parrucchiere o barbiere, sartoria, ristorante |
| E. Poliambulatorio | centro | farmacia (piano terra); medico, dentista, oculista, psicologo, infermiere (sopra) |
| F. Casa dei media | centro | redazione del giornale, studio della radio, studio della TV locale |
| G. Negozi di Via Roma | Via Roma | ferramenta, negozio di PC e ricambi, negozio di animali |
| H. Chiesa e canonica | esistente | prete, sagrestano |
| I. Scuola | vicino al campo sportivo | scuola e asilo; il campo serve anche all'atleta |
| J. Zona artigianale | ampliamento a sud-ovest | falegnameria, officina del meccanico e del fabbro (cortile comune), autosalone |
| K. Rifugio e veterinario | ampliamento a sud-ovest, isolato | rifugio per cani e gatti, ambulatorio veterinario |
| L. Lotti vuoti | ampliamento a sud-ovest | edificabili durante la partita (D-020) |

Restano dove sono il Bar Al Campanile, l'Alimentari La Dispensa (supermercato) e la cantina con i vigneti. Lavorano a domicilio o fuori paese idraulico, elettricista, muratore, badante, camionista, tassista, attore e attrice; il game developer lavora da casa. Quali case della mappa diventano gli edifici A–I si decide al momento della rigenerazione della mappa (`MAP_REFERENCE.md`).

### Regole

- **Invariante sui minorenni:** a inizio partita i minorenni (non ancora nel mondo del lavoro) sono almeno quanti i posti dei mestieri obbligatori, oggi 53. Garantisce il ricambio generazionale: chi cresce può prendere i posti che si liberano. Vale solo per la generazione iniziale; poi la popolazione evolve con nascite, morti e trasferimenti.
- **Invariante di generazione:** ogni mestiere della tabella è coperto dal numero di posti indicato. Il catalogo può aggiungere posti facoltativi (un secondo insegnante, commessi, apprendisti) che il generatore riempie in base alla popolazione.
- **Durante la partita i posti possono restare vacanti** (licenziamento, trasferimento, morte, il giocatore che prende il posto). Il gioco non li riempie da solo: la vacanza è un evento, e la sostituzione passa da assunzioni o nuovi arrivi (§17.7).
- **Atleta:** vive di sport. La disciplina è estratta a caso dal catalogo a ogni nuova partita, con il seme del mondo (per esempio ciclismo, atletica, nuoto, calcio, tennis, sci, pugilato, pallavolo); squadre e federazioni sono inventate (D-013). Si allena ogni giorno in paese e gareggia fuori, quindi è spesso assente nei fine settimana; forma fisica, infortuni e risultati cambiano reddito e notorietà. È diverso dall'allenatore della squadra di calcio, che resta un hobby.
- **Negozio di animali e rifugio:** una sola persona gestisce il negozio (cibo, accessori, piccoli animali) e il rifugio per cani e gatti, da cui gli abitanti e il giocatore possono adottare; collabora con il veterinario.
- **Autosalone:** vende auto usate di più marche (inventate, D-013) a prezzi trattabili e compra o ritira in permuta le auto degli abitanti, giocatore compreso. Il prezzo dipende da stato, chilometri e difetti dell'auto e dalla reputazione delle due parti; i difetti nascosti si possono tacere o scoprire (per esempio facendo controllare l'auto dal meccanico), con le conseguenze del caso.
- **Redazione locale:** giornalista, speaker radiofonico e conduttore del TG dipendono dal capo redattore, che assegna i servizi, approva cosa va in onda o in stampa e può sanzionarli o licenziarli. Testata, radio e TV sono generiche e inventate, non emittenti reali (D-013).
- Il prete è un ruolo dell'istituzione religiosa generica del gioco (§18.7); la polizia locale è un'istituzione generica, non un corpo reale (D-013).
- Tutti i titolari dei mestieri obbligatori sono residenti a Borghetto; i pendolari sono altri abitanti che lavorano fuori.
- Tutti i 13 luoghi di lavoro della mappa hanno un interno (D-045). Restano senza interno le case dei PNG e la cantina, che si visita su appuntamento.

---

# 18. Libertà d'azione: intenzioni, mattoni sociali, conseguenze

> Capitolo aggiunto nella v1.4 (`DECISIONS.md`, D-014). È il fulcro del gioco: **qualsiasi scelta venga in mente al giocatore deve poter essere tentata**, non sempre con successo, e produrre risvolti credibili sulla società di Borghetto.

## 18.1 Principio: il gioco permette, poi presenta il conto

- Il gioco non elenca in anticipo le cose possibili. Il giocatore esprime un'**intenzione**; il gioco la traduce in azioni sui mattoni sociali (§18.2) e ne calcola l'esito.
- Un'azione si blocca solo per tre ragioni, sempre dichiarate al giocatore: è fisicamente impossibile nel mondo (§18.6); il sistema necessario non esiste ancora (lo si dice apertamente, senza fingere); viola i limiti di contenuto (§18.7).
- Ciò che è vietato dalle norme sociali o dalla legge **si può tentare**: entrare in casa d'altri, mentire, ricattare, corrompere, fondare un culto. Le conseguenze nascono da testimoni, conoscenze, reputazione e reazioni dei PNG (§4).
- L'esito non è binario: successo pieno, parziale, fallimento, fallimento con conseguenze, successo con effetti collaterali.

## 18.2 Mattoni sociali

Un numero piccolo di entità generiche, combinabili, su cui operano sia i giocatori sia i PNG:

| Mattone | Contenuto |
|---|---|
| **Persona** | scheda di §3.2: bisogni, personalità, competenze, conoscenze, obiettivi |
| **Gruppo** | nome, membri, ruoli e gerarchia, scopi, norme interne, risorse comuni, segretezza, reputazione, rapporti con altri gruppi |
| **Idea** | credenza, valore, dottrina o norma; testo descrittivo più attributi giocabili (cosa promette, cosa chiede, cosa vieta); seguaci, oppositori, grado di adesione di ciascuno; si diffonde come le voci (§4.4) |
| **Istituzione e ruolo** | sindaco, consiglio comunale, parroco, presidente di associazione, titolare di attività; poteri del ruolo, regole d'accesso al ruolo, legittimità (consenso), mandato |
| **Patto** | promessa, debito, ricatto, protezione, alleanza, contratto di lavoro; condizioni, scadenza, garanzie, conseguenze se tradito |
| **Risorsa e luogo** | denaro, beni, edifici, spazi pubblici, informazioni riservate |
| **Progetto** | obiettivo a lungo termine scomposto in passi; ha un responsabile, partecipanti, avanzamento, ostacoli |
| **Evento** | il fatto accaduto, con testimoni e visibilità (§10, §17.6) |

Esempi di composizione:

- **Clan:** gruppo segreto + norma "omertà" + patti di protezione con pagamento ricorrente verso le attività + paura come dimensione di relazione. Reazioni emergenti: chi paga, chi denuncia, chi si unisce, chi lo racconta in piazza.
- **Ribaltare il comune:** l'istituzione "consiglio comunale" ha ruoli e una legittimità basata sul consenso. Strade possibili: campagna ed elezioni, scandalo, mozione di sfiducia, corruzione, alleanze tra gruppi. Ogni strada è una serie di azioni sui mattoni.
- **Nuovo credo:** idea con promesse e divieti, seguaci, riti come eventi ricorrenti, un gruppo che la organizza; conflitto possibile con l'istituzione "parrocchia" e con l'idea "tradizione".
- **Attività insolita** (cartomante, lezioni di chitarra, servizio di consegne): persona o gruppo + servizio offerto + luogo + prezzo + domanda generata dai bisogni e dai tratti degli abitanti (§5, §17.7).

I PNG usano gli **stessi mattoni** con la Utility AI (§3.4): un PNG ambizioso può fondare un gruppo, uno devoto può diffondere un'idea, uno risentito può cercare alleati. Il borgo produce storie anche senza il giocatore.

## 18.3 Ciclo di un'azione libera

1. **Intenzione.** Il giocatore scrive (o detta) cosa vuole fare, oppure sceglie un'intenzione da menu (§18.5).
2. **Interpretazione.** L'interprete (Claude, oppure una ricetta scelta dal modello locale, §8.7) riceve l'intenzione e un contesto limitato (luogo, persone presenti, ciò che il personaggio sa, mattoni pertinenti) e restituisce un **piano strutturato**: una o più operazioni del catalogo (§18.4), con bersagli, mezzi, abilità coinvolte, eventuali entità nuove da creare (un gruppo, un'idea, un patto) e le domande da porre al giocatore se l'intenzione è ambigua.
3. **Validazione.** Il server controlla il piano: schema, entità esistenti, precondizioni fisiche (§18.6), risorse, permessi, limiti di contenuto. Un piano non valido viene rifiutato con una spiegazione, mai eseguito a metà.
4. **Risoluzione deterministica.** Il motore calcola l'esito: abilità, personalità e stato dei bersagli, relazioni, conoscenze, risorse, testimoni, più la variazione controllata dello stream casuale (§17.2). Il tempo di gioco avanza secondo la durata dell'operazione.
5. **Conseguenze.** Si applicano le modifiche di stato e si scrivono gli eventi, con visibilità e testimoni.
6. **Racconto.** L'AI descrive l'esito e fa parlare i PNG coinvolti in modo coerente con ciò che sanno; senza AI, testi da modelli (§17.7).

Le azioni lunghe diventano **progetti**: il giocatore dichiara l'obiettivo, il gioco ne tiene traccia, ogni passo è un'azione del ciclo. Altri personaggi possono accorgersene, aiutare o ostacolare.

## 18.4 Catalogo delle operazioni

L'interprete può usare solo operazioni del catalogo, ognuna con precondizioni, durata, formula di risoluzione ed effetti definiti dal gioco. Catalogo iniziale: osservare, parlare, chiedere, informare, mentire, persuadere, minacciare, sedurre (entro §18.7), promettere, pagare, prestare, rubare, nascondere, entrare, forzare, sabotare, aiutare, reclutare, espellere, fondare un gruppo, formulare un'idea, predicare o diffondere, organizzare un evento, candidarsi, votare, proporre una norma, avviare un'attività, assumere, licenziare, denunciare, indagare.

Il catalogo è il vero limite della libertà: va allargato nel tempo, ogni nuova operazione con i suoi test. Un'intenzione che non si traduce in operazioni esistenti viene detta apertamente al giocatore ("non è ancora possibile") e registrata nel log delle intenzioni non coperte, che guida i lavori successivi.

## 18.5 Modalità senza AI

Se nessun provider risponde (§8.2), la libertà resta con meno comodità: un menu contestuale permette di comporre le stesse operazioni scegliendo verbo, bersaglio e mezzi. Il gioco resta completo; perde la traduzione dal linguaggio naturale e la ricchezza dei testi.

## 18.6 Fisica del mondo

Le azioni rispettano lo stato concreto: chiavi, porte, distanze, orari, oggetti posseduti, presenza delle persone. L'interprete non può dichiarare oggetti, soldi o fatti che non esistono. Le azioni fisiche complesse (costruire, combattere, riparare) si risolvono in modo astratto con prove di abilità e durata, non simulate passo per passo.

## 18.7 Limiti di contenuto

- Temi ammessi: crimine organizzato, lotta per il potere, corruzione, culti e credenze, inganni, conflitti violenti risolti in forma astratta.
- Esclusi: violenza sessuale, contenuti sessuali espliciti, qualsiasi contenuto sessuale o romantico che coinvolga minori, istruzioni reali per commettere reati (il gioco astrae i mezzi), contenuti d'odio verso gruppi reali.
- Riferimenti alla realtà: Borghetto è un comune immaginario; persone, istituzioni e organizzazioni reali non sono rappresentate (D-013). Le religioni nel gioco sono generiche o inventate dai giocatori; la parrocchia è un'istituzione generica.
- Questi limiti valgono per l'interprete, per i testi generati e per i cataloghi.

## 18.8 Verifica

- Una suite di intenzioni di prova (almeno 30 nella prima versione, poi crescente) con il piano atteso o l'insieme di piani accettabili; misura la percentuale di piani validi e corretti per ogni provider.
- Ogni piano eseguito è salvato insieme all'intenzione: il mondo resta ricostruibile anche se l'AI non è deterministica.
- Scenari di prova end-to-end per categoria: potere (sfiducia al sindaco), crimine (racket), credo (fondazione e diffusione), impresa (attività insolita), intrusione (casa altrui con testimoni).

## 18.9 Interfaccia scritta: dialogo, intenzione, telefono o messaggio

> Aggiunto nella v1.5 su richiesta del committente (D-017).

Il giocatore sceglie sempre in modo esplicito il canale: tre modalità distinte nell'interfaccia, riconoscibili a colpo d'occhio. Il gioco non indovina il canale.

| Canale | Cosa scrive il giocatore | Condizioni | Chi può sapere |
|---|---|---|---|
| **Dialogo** | Le parole che il personaggio dice a voce a un PNG presente | Stesso luogo e a portata di voce | Il PNG e chi è abbastanza vicino da sentire |
| **Intenzione** | Ciò che il personaggio vuole fare ("entro di notte nella casa del farmacista") | Ciclo di §18.3 | Testimoni dell'azione e delle sue conseguenze |
| **Telefonata o messaggio** | Le parole rivolte a distanza a un PNG | Un telefono e il numero del PNG, ottenuto come conoscenza (§4.3) | Telefonata: chi sta vicino a uno dei due. Messaggio: chiunque legga il telefono |

**Dialogo.** Le battute sono testo libero; il PNG risponde secondo personalità, relazione e conoscenze (§8.3). Gli atti sociali contenuti nelle battute (mentire, promettere, minacciare, chiedere) vengono estratti come operazioni del catalogo, validati e risolti come le intenzioni. Se una battuta descrive un'azione fisica ("gli tiro un pugno"), il gioco propone di trasformarla in un'intenzione e chiede conferma.

**Stato (2026-12-03).** Il canale dialogo esiste in versione deterministica: argomenti fissi o frase libera ricondotta a un argomento per parole chiave, risposte da modelli di frase scelti per tono e conoscenze del PNG (§17.7). Ciò che il giocatore ha saputo si salva con il mondo, insieme a un rapporto direzionale del PNG verso il giocatore (confidenza e simpatia) che rende il tono più caldo o più freddo. Dal pulsante "Azioni" si compongono due operazioni (chiedere cosa sa di qualcuno, chiedere una buona parola) con leve verificate e la bugia come leva falsa, secondo la formula di §3.6. Gli atti sociali dentro il testo libero non vengono ancora estratti e i testimoni non sono gestiti. Intenzione e telefono non esistono ancora.

**Chi sente (D-029).** Una battuta detta a voce la sente chiunque sia entro 5 metri da chi parla, giocatori e PNG, nella stessa zona; sussurrata (interruttore "Sussurra" o "sussurra:" a inizio frase) solo chi è entro 1 metro. Il pannello mostra chi può sentire. Oggi i PNG che sentono ricordano solo di averti sentito parlare con qualcuno; contenuto capito, voci e attenuazione di muri e porte mancano, e gli altri giocatori arriveranno con il multigiocatore.

**Intenzione.** Segue il ciclo di §18.3: interpretazione, validazione, risoluzione, conseguenze, racconto.

**Telefonata.** È un dialogo sincrono a distanza. Il PNG può non rispondere (orari, sonno, lavoro, relazione con chi chiama); la chiamata resta nel registro del suo telefono.

**Messaggio.** È asincrono. Il PNG lo legge e risponde quando la sua routine e la sua voglia lo permettono, non subito. I messaggi restano salvati: sono prove, possono essere letti da altri se il telefono viene sottratto o mostrato, e alimentano ricatti, scandali e indagini.

**Quota di Claude (§8.7).** Dialoghi e telefonate sono sincroni e hanno la stessa priorità delle intenzioni. Le risposte ai messaggi, essendo asincrone per natura, possono attendere Claude nella coda a priorità più bassa senza che il giocatore percepisca un ritardo innaturale.

---

## Direttiva iniziale di progetto

**Costruire prima una simulazione sociale piccola ma realmente funzionante.**

Un borgo con cinque abitanti credibili, tre edifici, routine, bisogni, memoria, relazioni e conseguenze persistenti vale più di un paese enorme popolato da personaggi decorativi. AI generativa, multiplayer esteso e contenuti aggiuntivi poggiano su questa base.
