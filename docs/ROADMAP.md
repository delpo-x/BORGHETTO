# Roadmap

Sviluppo per vertical slice: ogni fase produce una versione giocabile e verificabile. **Non si inizia una fase se la precedente non supera i criteri di accettazione** (GDD §14.1.10).

Legenda: ✅ completato · 🟡 parziale · ⬜ da fare

## Traguardo beta (D-040)

La beta è il gioco per un solo giocatore, senza intelligenza artificiale e senza multiplayer, con una partita vera: un paese che vive da solo, un lavoro e dei soldi, persone che ricordano e parlano tra loro. Per arrivarci servono, in quest'ordine:

1. **Chiudere la Fase 2:** interni dei luoghi di lavoro, PNG che si evitano. Fatto il 2026-12-04: la posizione del giocatore si salva; bisogni e scelte del tempo libero dei PNG (D-041); chiesa e piazza in uso (D-042).
2. **Chiudere la Fase 3:** voci di paese con fonti e credenze, testimoni, reputazione, le operazioni sociali (minacciare e pagare con D-071, informare e promettere con D-072), il telefono (v1 con D-073).
3. **Fase 4, economia:** denaro, inventari, negozi, stipendi, transazioni senza duplicazioni.
4. **Il nucleo della Fase 5:** obiettivi dei PNG, pettegolezzi, coppie che si formano tra PNG, un regista degli eventi con eventi rari. Prima versione del regista fatta, con otto eventi in piazza (D-120). Gli adulti hanno sogni propri (D-121).
5. **Lo scopo del giocatore:** cosa si fa in una partita e come la si "vince" o la si vive. Prima versione fatta: il giocatore sceglie un sogno e ne segue i passi, senza poter perdere (D-119). Il diario raccoglie missioni, resoconto, persone e piani (D-122).

Restano fuori dalla beta, rimandati alla versione 1.0: interprete IA integrato (Fase 6), multiplayer LAN (Fase 7), ottimizzazione su smartphone (Fase 8). La voce delle battute con l'IA (spenta di serie) resta com'è.

**Beta raggiunta il 2026-12-08 (0.9.0-beta)**, con le prove in D-146. Restano per dopo: idee, credi e altri patti della Fase 5, vestiti indossati, case e strade in scala, prova su un telefono vero.

---

## Fase 0 — Fondazioni · ✅ completata (2026-12-02)

| Voce | Stato | Dove |
|---|---|---|
| Progetto Godot 4 | ✅ | `project.godot` (Godot 4.7, D-001) |
| Repository e convenzioni | ✅ | `docs/CONVENTIONS.md`, `.gitignore`, `.gitattributes`, `.editorconfig` |
| Struttura cartelle | ✅ | `docs/TECHNICAL_ARCHITECTURE.md` §2 |
| Sistema di configurazione | ✅ | `scripts/core/config_store.gd`, `config.gd`, `data/defaults/config.json` (D-006) |
| Test automatici | ✅ | `tests/run_tests.gd` — 23 test |
| Scena di avvio | ✅ | `scenes/boot/boot.tscn` |
| Scena di debug | ✅ | `scenes/debug/debug.tscn` |
| Log tecnico | ✅ | `scripts/core/log.gd` → `user://logs/technical.log` |

**Accettazione:** progetto avviabile ✅ (smoke test headless, uscita 0) · struttura documentata ✅ · test base eseguibili ✅ (23/23).

**Verificato anche:** resa della scena di debug in finestra (frame catturato con `--write-movie`).
**Non verificato:** export Android/iOS (nessun preset di export ancora configurato); repository git non ancora inizializzato.

---

## Prerequisiti della Fase 1

- ✅ `docs/MAP_REFERENCE.md`: base OpenStreetMap (ODbL) e inventario dei luoghi pubblici/strutturali.
- 🟡 D-002 accettata dal committente; D-001 (Godot 4.7) ancora provvisoria.
- ✅ Prototipo visivo minimo: tile 16 px, grafica segnaposto procedurale (D-008).
- ✅ Tre edifici: Bar Al Campanile, Alimentari La Dispensa, casa del giocatore (nomi inventati).

## Fase 1 — Prototipo del borgo · ✅ completata (2026-12-02)

| Voce | Stato | Dove |
|---|---|---|
| Mappa esterna piccola (64×48 tile, Borghetto con struttura derivata da Torbiato) | ✅ | `data/zones/ext_borghetto.json`, generata da `tools/mapgen/borghetto_exterior.py` (D-009, D-013) |
| Piazza e tre edifici con interni | ✅ | `data/zones/int_*.json`, `data/definitions/buildings/buildings.json` |
| Movimento del giocatore | ✅ | `scripts/world/player.gd` — tastiera (WASD/frecce) e joystick virtuale |
| Collisioni | ✅ | tile solide nel TileSet + bordi invisibili (`zone_view.gd`) |
| Entrata/uscita dagli interni | ✅ | `world.gd` — porte, controllo di accesso (D-010), dissolvenza |
| Interazioni contestuali di base | ✅ | pulsante grande + tasto E/Spazio/Invio; 39 oggetti interagibili |

**Accettazione:** il giocatore esplora la mappa ed entra/esce dai tre edifici senza errori ✅ — verificato da `-- --autotest` (17 controlli: movimento via input, blocco contro un muro, andata e ritorno da ogni porta con posizione corretta, interazione vicino e lontano), 45 test unitari, controllo di raggiungibilità a piedi di ogni porta e oggetto, frame catturati con `--write-movie`.

**Non verificato:** controlli touch su un dispositivo reale (il joystick è provato solo con il mouse emulato e con input simulato); export Android/iOS; resa con altre risoluzioni oltre 1280×720. Repository git non inizializzato.

**Limiti noti:** grafica segnaposto; nessun PNG; porte delle case private solo testuali; la chiesa e la cantina non hanno interni.

## Fase 1b — Prova di fattibilità dell'interprete AI · 🟨 parziale

Inserita dopo la Fase 1 (D-012, D-014) per misurare il rischio principale del progetto prima di costruirci sopra. Non tocca il mondo di gioco: lavora su uno stato finto e piccolo.

- Interfaccia `AIProvider` con le implementazioni di GDD §8.2: Claude tramite abbonamento (`claude -p` con schema JSON, senza strumenti), Claude via API (facoltativo), Ollama con ricette, mock. Avviso se è definita `ANTHROPIC_API_KEY`.
- Ricette v0 (GDD §8.7): creazione da piani validati di Claude, riconoscimento e riempimento dei parametri con Ollama, soglia di confidenza.
- Gestore del consumo v0: conteggio delle chiamate, rilevamento del limite raggiunto, code a priorità; catena di ripiego con tempo massimo per chiamata.
- Schema del piano v0 (operazioni del catalogo iniziale, bersagli, mezzi, entità nuove, domande di chiarimento) e validatore.
- Suite di almeno 30 intenzioni di prova (GDD §18.8) con piani attesi o accettabili, eseguibile da riga di comando.
- Console di debug: scrivi un'intenzione, vedi il piano, l'esito della validazione, i tempi e il costo.

**Accettazione:** con Claude tramite abbonamento almeno il 90% dei piani è valido e almeno l'80% corretto sulla suite; misurati e documentati il tempo di risposta e quante interpretazioni regge una finestra di 5 ore; con Ollama e ricette misurata la correttezza sulle intenzioni coperte da una ricetta (obiettivo indicativo 80%) e sulle altre; con provider assente o risposta non valida la console passa al successivo senza bloccarsi; nessuna chiave compare in file versionati, log o salvataggi (verifica con grep automatico). Tempi e costo medio per intenzione documentati.

**Stato al 2026-12-02.**
- Completo: catalogo v0 di 32 operazioni, schema del piano e validatore; mondo di prova e 30 intenzioni con parafrasi; provider Claude Code (abbonamento, rifiuto se `ANTHROPIC_API_KEY` è definita), Ollama (HTTP locale, schema JSON) e mock; ricette v0; gestore del consumo v0; catena ricette → Claude → menu; runner `tools/ai_eval/run_eval.gd`; 15 test unitari.
- Misurato finora (una sola intenzione, i02): Claude piano valido e corretto in 9 s; Ollama `qwen2.5:7b` piano non valido (telefonata a un numero non conosciuto, bloccata dal validatore) in 247 s, con caricamento a freddo di circa 150 s.
- Mancante: suite completa con Claude (consuma la quota dell'abbonamento, serve il consenso), capacità della finestra di 5 ore, suite con Ollama e ricette, console di debug in scena, provider Claude via API.

## Fase 2 — Primo ecosistema · ⬜

Generatore dell'intera popolazione (150 abitanti, GDD §3.1, D-027) con i mestieri obbligatori, i ruoli e gli hobby di GDD §17.10 (D-016); cinque PNG simulati in dettaglio, gli altri presenti come dati; schede individuali; routine e bisogni; movimento autonomo; lavoro e riposo; stato persistente (scrittura atomica, backup, migrazioni); orologio di gioco autorevole.

Proceduralità introdotta in questa fase: `world_seed` e stream casuali derivati (§17.2); primi cataloghi in `data/definitions/procgen/` (nomi di fantasia, tratti, professioni, modelli di routine); generatore di popolazione v1 (nuclei e abitazioni, identità, personalità, professione sui posti di lavoro reali del borgo, routine); validatore degli invarianti; seed e versione del generatore salvati con il mondo e mostrati nella scena di debug.

**Già pronto (2026-12-03):** abilità fisiche (GDD §3.6): catalogo in `data/definitions/physical/`, genetica (`scripts/simulation/genetics.gd`), curve per età e allenamento (`scripts/simulation/training.gd`), con 16 test. Generatore di popolazione v1 (`scripts/simulation/population_generator.gd`, cataloghi in `data/definitions/procgen/`): 150 abitanti in nuclei familiari, casa e appartamento, nomi inventati, personalità, genoma ereditato dai genitori, i 55 posti obbligatori, abilità fisiche e sociali di partenza. Stesso seed, stessa impronta; invarianti verificati su 200 seed (6 test). Il mondo lo usa all'avvio con `simulation.rng_seed`: i 150 abitanti stanno fermi vicino alla porta di casa e il tasto di interazione ("Parla") apre la loro scheda (età, occupazione, famiglia, casa; con `game.debug_mode` anche i valori interni). Popolazione e orologio si salvano in `user://saves/world.json` (ogni ora di gioco e alla chiusura) e si ricaricano se seed e versione del generatore coincidono. L'orologio parte dal giorno 1 alle 8:00 e compare sotto il nome del luogo. Routine v1 a orari fissi: lavoratori al posto di lavoro dalle 8 alle 13 e dalle 15 alle 19, alunni a scuola dalle 8 alle 13, pendolari fuori paese, tutti in casa dalle 22 alle 7; ogni quarto d'ora di gioco i PNG che devono cambiare posto escono dalla porta, camminano per le strade (percorsi su griglia, `scripts/npc/pathing.gd`) ed entrano nella porta di arrivo. Bisogni e scelta del tempo libero v1 (D-041, `scripts/npc/needs.gd`); chiesa e piazza in uso (D-042). Manca ancora: PNG che si evitano tra loro, collisioni, interni dei luoghi di lavoro, competenze di mestiere, hobby, valori, segreti, storia pregressa e relazioni fuori dalla famiglia.

**Accettazione:** i PNG seguono routine credibili e il mondo conserva lo stato dopo riavvio. Inoltre: lo stesso seed genera due volte lo stesso mondo (stessa impronta); su almeno 200 seed tutti gli invarianti sono rispettati, compresa la copertura dei 55 posti obbligatori; seed diversi producono popolazioni misurabilmente diverse.

## Fase 3 — Interazioni e relazioni · 🟡

**Già pronto (2026-12-03):** dialogo v1 deterministico, senza IA (`scripts/social/dialogue.gd`, `scripts/ui/dialogue_panel.gd`, battute in `data/definitions/dialogue/lines.json`). Si sceglie un argomento o si scrive una frase; il PNG risponde con ciò che sa, in un tono scelto dalla personalità. Le risposte riempiono la scheda del PNG, che prima mostra solo l'aspetto; ciò che il giocatore ha saputo si salva col mondo. Operazioni sociali v1 da menu (`scripts/social/social_ops.gd`): chiedere cosa sa di qualcuno e chiedere una buona parola, con leve verificate, bugia come leva falsa che può essere scoperta, esito riproducibile. Rapporto direzionale PNG → giocatore v1 (`scripts/social/player_relations.gd`): confidenza e simpatia, salvate, che cambiano il tono delle risposte. Ricordi dei PNG sul giocatore v1 (`scripts/social/npc_memory.gd`): fissati se importanti, dimenticati dopo 3 giorni altrimenti, richiamati al saluto e nella scheda. Voce dei dialoghi con l'IA v1 (`scripts/ai/line_voice.gd`), spenta di serie: un servizio come Groq riscrive solo la forma delle battute, con controllo di nomi e numeri e ritorno al modello di frase. Minacce e mazzette (D-071): leve sempre vere nel compositore; la minaccia costa simpatia e reputazione, la mazzetta da 20 € passa solo se accettata e offende le persone oneste. Informare e promettere (D-072): il giocatore racconta a un PNG una voce sentita da altri; può promettere 20 € entro 3 giorni, pagati da soli alla scadenza o promessa mancata. Telefono v1 (D-073): numeri come conoscenze, rubrica, chiamate che aprono il dialogo a distanza, registro. Manca: prova di qualità del parlato e fasce di modello per personalità, credenze e fonti, ricordi tra PNG, rapporti tra PNG che cambiano nel tempo, testimoni, catalogo delle operazioni, canale intenzione, messaggi sul telefono, voci, reputazione.

Dialoghi deterministici; relazioni direzionali; eventi sociali; conoscenze e fonti; prime voci e reputazione. Prime operazioni del catalogo (GDD §18.4: osservare, parlare, chiedere, informare, mentire, persuadere, entrare) componibili da menu (§18.5), con risoluzione deterministica e testimoni. Tre canali distinti dell'interfaccia (GDD §18.9, D-017): dialogo, intenzione, telefonata o messaggio (telefono come oggetto con registro, numeri come conoscenze).

Proceduralità: generatore delle relazioni iniziali, strutturali e sociali (§17.5); storia pregressa come eventi datati (§17.4, passo 8); dialoghi da modelli di frase scelti per personalità, relazione e conoscenze (§17.7).

**Accettazione:** un evento noto a un PNG può influenzare il suo comportamento, mentre un PNG non informato non ne conosce i dettagli. Le relazioni cambiano solo per eventi registrati, mai per deriva casuale senza causa.

## Fase 4 — Economia · 🟡

**Già pronto (2026-12-06):** soldi in centesimi con registro e nessuna creazione di denaro (D-055); lavoro del giocatore e stipendi (D-056, D-058); conti di famiglie e attività con la settimana del paese (D-057); eredità (D-061); bottega dell'alimentari con scorte, consegna settimanale pagata ai grossisti, inventario del giocatore, mangiare e regalare (D-074); prezzi di mercato con la forbice di Marshall, nessun prezzo fisso (D-075); stipendi dal mercato del lavoro (D-076); posti vacanti, assunzioni e licenziamenti (D-077); nuove attività del giocatore (D-078); candidature ai posti vacanti (D-079); pensioni, assegni, tasse e bollette legati ai prezzi (D-080); PNG che aprono attività (D-081); affitti delle case e prestiti in banca (D-082); prestiti alle famiglie e sfratti (D-083); banca come conto del paese, compravendita di appartamenti e ritorno in affitto degli sfrattati (D-084). PNG che comprano dagli scaffali (D-085); utili, spesa dai risparmi e domanda legata alla spesa (D-086..D-088); export e turisti (D-089); emigrazione e immigrazione (D-090); turisti visibili, con legami e ritorni (D-091). Fase 5 iniziata: coppie tra PNG (D-092). Manca: altri negozi, produzione, PNG che comprano case, stipendi del personale della banca pagati dalla banca.

Inventari; denaro; negozio; transazioni atomiche; produzione e consumo; event log economico.

Proceduralità: parametri economici iniziali generati entro intervalli bilanciati (denaro, scorte, prezzi base, stipendi); domanda derivata da bisogni e abitudini; posti vacanti dal fabbisogno di personale (§17.7).

**Accettazione:** nessuna transazione può generare duplicazioni o saldi negativi non consentiti.

## Fase 5 — Autonomia sociale · ⬜

**Da fare, nota del proprietario (2026-12-06):** i turisti diventeranno visibili in paese. Il giocatore potrà stringere rapporti anche con loro, restare in contatto dopo la partenza (telefono, ritorni negli anni successivi) e fare con loro le cose che fa con gli abitanti. Lo stesso vale per chi emigra (D-090): resta nel salvataggio e potrà essere ricontattato.

**Già pronto (2026-12-07), in parte:** sogni degli abitanti (D-121) e progetti del giocatore che diventano eventi in piazza (D-127). Gli abitanti organizzano eventi propri (D-130). Sindaco, elezioni e sfiducia (D-131). Combattimento con arresto (D-133). Circoli, clan e racket (D-135). Mancano le idee, i credi e gli altri patti.

Obiettivi individuali; Utility AI; conflitti; collaborazioni; pettegolezzi; eventi emergenti. Mattoni sociali (GDD §18.2): gruppi, idee, istituzioni e ruoli, patti, progetti, usati sia dal giocatore (da menu) sia dai PNG.

Proceduralità: regista degli eventi con catalogo di modelli, precondizioni, tempi di ricarica e budget di intensità (§17.6); obiettivi, valori e segreti generati (§17.4, passo 7); abitudini che cambiano per cause registrate.

**Accettazione:** i PNG prendono iniziative e modificano i propri piani in risposta a bisogni ed eventi. Due partite con seed diversi, osservate per la stessa settimana di gioco, producono cronache di eventi diverse e plausibili.

## Fase 6 — Interprete AI integrato · ⬜

Collegamento al gioco dell'`AIProvider` della Fase 1b: intenzioni in linguaggio naturale tradotte in piani sulle operazioni e sui mattoni esistenti; dialoghi contestuali dei PNG; racconto degli esiti e riepilogo giornaliero; interpretazioni e ricette salvate con il mondo; log delle intenzioni non coperte; testo libero nei tre canali di GDD §18.9; lavori periodici dell'abbonamento ogni ora reale (regista sociale, cronaca, ricordi, revisione dei piani locali; GDD §8.7).

**Accettazione:** gli scenari end-to-end di GDD §18.8 (sfiducia al sindaco, racket, credo, attività insolita, intrusione) si giocano dall'intenzione alle conseguenze; il gioco resta pienamente funzionante se il provider AI è assente, lento o restituisce dati non validi.

## Fase 7 — Multiplayer LAN · ⬜

Host autorevole; connessione client; movimento sincronizzato; interazioni server-side; zone e stanze; riconnessione; test con dispositivi differenti.

**Accettazione:** due o più giocatori condividono lo stesso stato senza duplicazioni di transazioni o divergenze persistenti.

## Fase 8 — Espansione e ottimizzazione · ⬜

Tutta la popolazione simulata con due livelli di dettaglio (GDD §3.1); luoghi di lavoro dei mestieri obbligatori (GDD §17.10); nuovi edifici; ottimizzazione tick e replicazione; test di carico; UX smartphone; backup e migrazioni; bilanciamento.

**Accettazione:** prestazioni misurate e documentate sull'hardware target, con limiti configurabili.
