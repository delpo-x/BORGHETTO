# Decisioni di progetto

Formato: ID, data, stato (**provvisoria** = da confermare con il committente; **accettata**), contesto, decisione, alternative, conseguenze. Le decisioni non si cancellano: si sostituiscono con una nuova voce che cita la precedente.

---

## D-001 — Versione del motore: Godot 4.7 stable

- **Data:** 2026-12-02 · **Stato:** provvisoria
- **Contesto:** il GDD indica "Godot 4.x". Test ed export richiedono una versione precisa.
- **Decisione:** Godot **4.7-stable** (build ufficiale firmata, già presente sulla macchina di sviluppo).
- **Alternative:** 4.5/4.6 (più collaudate, meno funzioni); restare su "4.x" generico (test non riproducibili).
- **Conseguenze:** `project.godot` dichiara la feature `4.7`. Un aggiornamento di minor version va registrato qui e verificato con l'intera suite di test.

## D-002 — Torbiato reale come struttura, contenuti di fantasia

- **Data:** 2026-12-02 · **Stato:** accettata dal committente il 2026-12-02 (risolve la contraddizione tra §1.4 e §6.1 della v1.1); aggiornata da D-013 (nome Borghetto, nomi dei luoghi inventati)
- **Contesto:** la v1.1 diceva sia "ricostruzione di Torbiato" sia "paese di fantasia, non copia di un luogo reale".
- **Decisione:** "Borghetto" è il **titolo**. La mappa riproduce la **struttura spaziale** di Torbiato (strade, piazza, chiesa, aree verdi, rapporti tra i luoghi), semplificata. **Abitanti, attività commerciali, nomi, insegne e storie sono inventati**; nessun PNG ricalca una persona reale, nessun negozio riproduce un esercizio reale per nome o insegna.
- **Alternative:** (a) borgo interamente di fantasia ispirato a Torbiato — nessun rischio, minore riconoscibilità; (b) ricostruzione fedele con attività reali — massima riconoscibilità, rischi di immagine, privacy e marchi.
- **Conseguenze:** l'inventario luoghi (`MAP_REFERENCE.md`, prima della Fase 1) registra solo elementi pubblici/strutturali e fonti cartografiche aperte con licenza compatibile (es. OpenStreetMap, ODbL — attribuzione richiesta).

## D-003 — Framework di test interno, senza dipendenze

- **Data:** 2026-12-02 · **Stato:** accettata
- **Contesto:** §14.1.9 vieta dipendenze esterne non verificate; servono test automatici dalla Fase 0.
- **Decisione:** runner minimale in `tests/run_tests.gd` + classe base `tests/framework/test_case.gd`. Esecuzione headless da riga di comando, codice di uscita 0/1.
- **Alternative:** GUT o gdUnit4 (più funzioni: mock, report, integrazione editor; dipendenza da valutare per licenza e compatibilità con 4.7).
- **Conseguenze:** nessuna cattura degli errori di runtime GDScript dentro un test (limite noto, documentato nel runner). Rivalutare GUT/gdUnit4 se i test di simulazione lo richiederanno.

## D-004 — Valori visivi provvisori

- **Data:** 2026-12-02 · **Stato:** provvisoria (il GDD §11.1 rimanda la scelta a un prototipo visivo)
- **Decisione:** viewport di riferimento 1280×720, stretch `canvas_items` + aspect `expand`, filtro texture `nearest` (adatto a pixel art). Dimensione tile **non** fissata: si decide nel prototipo visivo della Fase 1 (candidata 16 px).
- **Conseguenze:** valori in `project.godot`, modificabili senza impatto sul codice.

## D-005 — Renderer Compatibility

- **Data:** 2026-12-02 · **Stato:** accettata
- **Contesto:** gioco 2D, target desktop e smartphone (§9.5).
- **Decisione:** renderer `gl_compatibility` su tutte le piattaforme.
- **Alternative:** Forward+/Mobile (funzioni 3D avanzate inutili qui, minore compatibilità con dispositivi economici).

## D-006 — Configurazione a livelli con validazione

- **Data:** 2026-12-02 · **Stato:** accettata
- **Decisione:** `res://data/defaults/config.json` (versionato, `schema_version`) → `user://config.json` (facoltativo) → argomenti CLI `--set=chiave=valore`. Sono accettate solo chiavi presenti nei default e con lo stesso tipo; gli errori sono segnalati senza bloccare l'avvio. Logica pura in `config_store.gd`, testata.
- **Conseguenze:** ogni nuovo parametro va aggiunto ai default; un file utente con `schema_version` più recente viene ignorato (le migrazioni arriveranno con la persistenza, Fase 2).

## D-007 — Cartella dati utente dedicata

- **Data:** 2026-12-02 · **Stato:** accettata
- **Decisione:** `config/use_custom_user_dir` con nome `Borghetto` (su Windows `%APPDATA%\Borghetto`), invece di `Godot/app_userdata/<nome>`.
- **Conseguenze:** salvataggi e log in un percorso stabile, indipendente dall'editor.

## D-008 — Grafica segnaposto procedurale, tile 16 px

- **Data:** 2026-12-02 · **Stato:** provvisoria (aggiorna D-004 sulla dimensione tile)
- **Contesto:** la Fase 1 richiede una mappa giocabile; la direzione artistica (GDD §11) non è ancora decisa e non ci sono asset.
- **Decisione:** tile di **16 px** (≈ 5 m); tile e personaggio disegnati in codice da `data/definitions/tiles.json` (colore, pattern, solidità) tramite `tileset_builder.gd`. Nessun asset esterno.
- **Alternative:** asset gratuiti di terze parti (licenze da verificare, stile incoerente); generazione con servizi a pagamento (vietata da §14.1.6).
- **Conseguenze:** la grafica finale sostituirà solo la texture dell'atlante: dati delle zone e collisioni restano invariati. Zoom camera configurabile (`ui.camera_zoom`, default 3).

## D-009 — Mappe come dati JSON, esterno generato da script

- **Data:** 2026-12-02 · **Stato:** accettata
- **Decisione:** ogni zona è un file `data/zones/<id>.json` (legenda carattere → tile, righe, spawn, porte, interagibili). L'esterno è generato da `tools/mapgen/torbiato_exterior.py`, rinominato `borghetto_exterior.py` con D-013 (solo libreria standard); gli interni sono scritti a mano. Il gioco valida tutti i dati all'avvio (`world_data.gd`) e mostra gli errori invece di partire con dati rotti.
- **Alternative:** TileMap disegnate nell'editor (difficili da validare e da diffondere in rete); formato Tiled (dipendenza esterna).
- **Conseguenze:** le mappe sono testabili senza scena; in Fase 7 l'host potrà inviare l'id di zona invece della mappa.

## D-010 — Regola di accesso agli edifici

- **Data:** 2026-12-02 · **Stato:** accettata
- **Decisione:** ogni edificio in `data/definitions/buildings/buildings.json` ha `access`: `public` (aperto a tutti), `private` (solo `owner`), `locked` (nessuno). Il controllo è in `building_registry.gd` (`can_enter`), funzione pura, così in Fase 7 l'host potrà applicare la stessa regola.
- **Conseguenze:** orari di apertura e chiavi sono rimandati alla Fase 2 (orologio di gioco) e Fase 4 (inventari).

## D-011 — Proceduralità controllata come pilastro

- **Data:** 2026-12-02 · **Stato:** accettata dal committente il 2026-12-02 (richiesta esplicita; modifica i pilastri come previsto da GDD §14.1.2)
- **Contesto:** il GDD v1.2 prevedeva simulazione autonoma e dialoghi AI, ma non una generazione procedurale strutturata dei contenuti. Ogni partita sarebbe partita dagli stessi abitanti scritti a mano.
- **Decisione:** nono pilastro (GDD §1.2) e nuovo capitolo §17. Geografia di Torbiato, edifici, regole e cataloghi sono fissi; abitanti, relazioni, eventi, abitudini e parametri economici iniziali sono generati a ogni nuova partita. Generazione iniziale deterministica da `world_seed` con stream separati per sistema; evoluzione con casualità pesata e limitata, riproducibile dallo stato salvato. Generatori come logica pura con validatore di invarianti; l'AI non genera stato.
- **Alternative:** (a) popolazione interamente scritta a mano: massimo controllo, nessuna rigiocabilità; (b) generazione libera anche della mappa: varietà, ma perde la riconoscibilità di Torbiato (D-002); (c) contenuti generati dall'AI: vietato da §8.1 e non riproducibile.
- **Conseguenze:** la Fase 2 introduce il generatore di popolazione al posto di cinque PNG fissi; ogni fase successiva aggiunge il proprio generatore con test di riproducibilità e invarianti su molti seed. Il capitolo è in coda (§17) per non rinumerare i riferimenti esistenti. `simulation.rng_seed` resta il seed predefinito per test e sviluppo; la scelta del seed per una nuova partita arriva con il salvataggio (Fase 2). Restano aperte le decisioni §15.13–15.

## D-012 — AI centrale con catena di provider: Claude API, Ollama, menu

- **Data:** 2026-12-02 · **Stato:** accettata dal committente il 2026-12-02 ("ai centrale, api key + modello Claude + modello ollama locale di emergenza"); ordine della catena modificato da D-015
- **Contesto:** la libertà d'azione aperta (D-014) richiede di tradurre intenzioni in linguaggio naturale. Il GDD v1.3 trattava l'AI come opzionale e accessoria.
- **Decisione:** l'AI diventa centrale come interprete, voce dei PNG e narratore, ma resta non autorevole (GDD §8.1). Interfaccia `AIProvider` con catena di ripiego: (1) Claude via API Anthropic, modello configurabile, predefinito `claude-opus-5-5`, output JSON con schema; (2) modello locale via Ollama; (3) menu deterministico; (4) mock per i test. Chiamate solo dall'host; chiave API in variabile d'ambiente o file in `user://`, mai nel client, nei salvataggi, nei log o in `res://`.
- **Nota sui costi:** l'abbonamento Claude Pro non include l'accesso API. Serve una chiave della Claude Console con fatturazione a consumo. Prezzi indicativi per milione di token (input/output): Opus 5.5 $4/$20, Sonnet 5.5 $2/$10, Haiku 5.5 $0,10/$0,50. Il modello si sceglie in configurazione dopo le misure della prova di fattibilità.
- **Alternative:** (a) solo modello locale: gratis, qualità dell'interpretazione da verificare; (b) solo cloud: qualità alta, nessun gioco senza rete e chiave; (c) AI solo per i dialoghi: libertà limitata a un menu.
- **Conseguenze:** GDD pilastri 7 e 8, §8.1, §8.2, nuovo §8.6 (costi, tempi massimi, limite di spesa). Il gioco resta avviabile senza Internet né API a pagamento (§14.1.6) grazie a Ollama e al menu. Nuova fase di prova di fattibilità dell'interprete prima della Fase 2 (`ROADMAP.md`).

## D-013 — Borghetto, comune immaginario; abitanti tutti generati

- **Data:** 2026-12-02 · **Stato:** accettata dal committente il 2026-12-02 ("personaggi random generati all'inizio di ogni partita, il comune si chiamerà Borghetto"). Aggiorna D-002.
- **Contesto:** temi come crimine organizzato, lotta per il potere e nuovi credi (D-014) non devono poter essere associati a un luogo, a istituzioni o a persone reali.
- **Decisione:** il luogo del gioco è **Borghetto**, comune immaginario. La geografia resta derivata da Torbiato tramite OpenStreetMap (ODbL), ma strade, chiesa e luoghi hanno nomi inventati (`tools/mapgen/borghetto_exterior.py`, zona `ext_borghetto`). Nessuna istituzione reale è rappresentata. Tutti gli abitanti sono generati a ogni nuova partita: nessun cast fisso (chiude GDD §15.13).
- **Alternative:** (a) mantenere il nome Torbiato: più riconoscibile, rischi di immagine con temi criminali o religiosi; (b) mappa interamente inventata: perde la base geografica già costruita.
- **Conseguenze:** rinominati generatore, file di zona e riferimenti nel codice e nei test; corrispondenza tra nomi del gioco e nomi OSM in `MAP_REFERENCE.md`. D-002 resta valida per la regola di tutela.

## D-014 — Libertà d'azione aperta: intenzioni, mattoni sociali, interprete

- **Data:** 2026-12-02 · **Stato:** accettata dal committente il 2026-12-02 (modifica i pilastri 1, 7 e 8 come previsto da GDD §14.1.2)
- **Contesto:** il committente indica come fulcro del gioco la possibilità di tentare qualsiasi scelta (fondare un clan, rovesciare il potere comunale, istituire un credo) e vederne i risvolti sociali, accettando compromessi su tutto il resto.
- **Decisione:** GDD §18. Il giocatore esprime un'intenzione; l'interprete AI la traduce in un piano di operazioni da un catalogo chiuso, applicate a pochi mattoni sociali generici (persona, gruppo, idea, istituzione e ruolo, patto, risorsa e luogo, progetto, evento); il server valida e risolve in modo deterministico; l'AI racconta l'esito. I PNG usano gli stessi mattoni. Senza AI, le stesse operazioni si compongono da menu. Limiti di contenuto in §18.7.
- **Alternative:** (a) azioni predefinite per ogni attività: controllabile, ma la libertà si esaurisce in fretta; (b) AI che decide anche gli esiti: libertà apparente totale, ma stato incoerente, non riproducibile e manipolabile.
- **Conseguenze:** il catalogo delle operazioni è il vero limite e cresce per fasi, con test; le intenzioni non coperte vengono dichiarate al giocatore e registrate. La fattibilità dell'interprete va misurata prima di costruirci sopra (prova di fattibilità in `ROADMAP.md`).

## D-015 — Claude tramite abbonamento come interprete principale, con ricette

- **Data:** 2026-12-02 · **Stato:** accettata dal committente il 2026-12-02 ("Dobbiamo fare in modo che l'abbonamento di Claude sia utilizzato al massimo delle nostre possibilità, perché il modello locale è molto meno affidabile"). Modifica D-012.
- **Contesto:** il committente ha un abbonamento Claude, non una chiave API. L'abbonamento non dà accesso all'API, ma include Claude Code, che ha una modalità non interattiva (`claude -p`) con output JSON vincolato a uno schema (`--output-format json --json-schema`).
- **Decisione:** catena `AIProvider`: (1) Claude tramite abbonamento, invocato dall'host via Claude Code senza strumenti abilitati; (2) Claude via API, facoltativo; (3) ricette con modello locale via Ollama; (4) menu; (5) mock. Ogni piano di Claude validato diventa una ricetta riusabile, che il modello locale si limita a riconoscere e riempire. Un gestore del consumo con code a priorità protegge la quota (GDD §8.7).
- **Verificato** (documentazione di Claude Code e articolo di supporto sui piani Pro/Max, letti il 2026-12-02): esistono un limite per sessione di 5 ore e un limite settimanale, condivisi tra chat e Claude Code, senza numeri pubblicati; esistono i flag `--output-format json` e `--json-schema` con il risultato in `structured_output`; se è definita `ANTHROPIC_API_KEY`, Claude Code usa la chiave con addebito a consumo.
- **Non verificato:** le condizioni d'uso di Anthropic per questo impiego, in particolare con più giocatori (GDD §15.17); che `claude -p` usi l'abbonamento (la documentazione lo lascia intendere senza dirlo).
- **Alternative:** (a) chiave API come principale: affidabile e misurabile, ma costo a consumo; (b) Ollama come principale: gratis, ma molto meno affidabile secondo il committente.
- **Conseguenze:** Claude Code deve essere installato e collegato sull'host; il gioco resta giocabile senza (ricette, Ollama, menu). Lo sviluppo con Claude Code consuma la stessa quota. La Fase 1b misura quante interpretazioni regge una finestra di 5 ore.

## D-016 — Mestieri obbligatori; lavoro, ruolo e hobby distinti

- **Data:** 2026-12-02 · **Stato:** accettata dal committente il 2026-12-02 (lista del committente più i mestieri suggeriti, tranne l'allenatore di calcio, che resta un hobby)
- **Contesto:** il generatore doveva solo occupare i posti delle attività esistenti. Il committente vuole un borgo completo, con mestieri sempre presenti e distinti dagli hobby.
- **Decisione:** GDD §17.10. 41 mestieri e 42 posti obbligatori (due agenti di polizia locale, uno comandante), coperti a ogni nuova partita da residenti, con genere sempre casuale ed età plausibile per il mestiere. Lavoro (al massimo uno), ruolo istituzionale (si somma al lavoro) e hobby (da 0 a 3, senza reddito formale) sono tre livelli separati. Durante la partita i posti possono restare vacanti. Popolazione di circa 100–130 abitanti, con due livelli di dettaglio della simulazione (GDD §3.1).
- **Alternative:** (a) solo i 22 posti iniziali del committente; (b) mestieri tutti probabilistici: più varietà, ma il borgo potrebbe restare senza medico o senza prete.
- **Conseguenze:** la Fase 2 genera l'intera popolazione come dati e ne simula in dettaglio 5; servono molti più luoghi di lavoro sulla mappa (decisione aperta GDD §15.16); l'invariante dei mestieri entra nei test su 200 seed.

## D-017 — Tre canali dell'interfaccia scritta

- **Data:** 2026-12-02 · **Stato:** accettata dal committente il 2026-12-02 ("farei tre distinzioni per quanto riguarda l'interfaccia scritta dialogo, intenzione e chiamata telefonica o messaggio")
- **Decisione:** GDD §18.9. Dialogo (a voce, con PNG presenti), intenzione (azione del personaggio, ciclo §18.3), telefonata o messaggio (a distanza, con telefono e numero conosciuto). Il canale lo sceglie sempre il giocatore. I messaggi sono asincroni, restano come prove e le loro risposte possono attendere Claude nella coda a priorità più bassa.
- **Alternative:** un'unica casella di testo con canale dedotto dall'AI: più fluida, ma ambigua e più costosa in quota.
- **Conseguenze:** testimoni e conoscenze diversi per canale; il telefono diventa un oggetto con registro di chiamate e messaggi; i numeri di telefono sono conoscenze (GDD §4.3).

## D-018 — Gemini primo provider, poi Claude, poi Ollama

- **Data:** 2026-12-02 · **Stato:** accettata dal committente il 2026-12-02 ("la prima linea è gemini, seconda claude e terza ollama"). Modifica l'ordine di D-015.
- **Decisione:** catena dell'interprete: Gemini (API di Google, chiave letta solo dalla variabile d'ambiente `GEMINI_API_KEY` dell'host) → Claude tramite abbonamento → ricette con Ollama → menu. Ogni provider remoto passa dal gestore del consumo, che mette in pausa solo il provider che ha raggiunto il limite. I piani validi di Gemini e di Claude diventano ricette.
- **Alternative:** Claude primo (D-015): più affidabile sui piani provati, ma consuma la quota dell'abbonamento condivisa con la chat.
- **Conseguenze:** la chiave non va mai in config, salvataggi, log o `res://`; senza variabile Gemini viene saltato. Da verificare: modello predefinito (`ai.gemini_model` = `gemini-4-hydrogen`, `ai.gemini_thinking_level` = `medium`, scelti dal committente), limiti del piano gratuito, condizioni d'uso (con il piano gratuito Google può usare i dati inviati). GDD §8.2 da riallineare.

## D-019 — Riserva parallela di provider gratuiti, voce stabile per PNG

- **Data:** 2026-12-02 · **Stato:** accettata dal committente il 2026-12-02 ("Sì, scrivi D-019 e prepara il provider"), dopo la proposta di usare altre chiavi gratuite insieme a Gemini e un modello per categoria di persone.
- **Decisione:** GDD §8.2. Servizi gratuiti con API compatibile OpenAI (Groq, OpenRouter, Mistral, NVIDIA NIM) tramite un unico provider generico configurato in `ai.compat_services`; chiave solo in una variabile d'ambiente dell'host. Ordine: Gemini → servizi gratuiti (per qualità misurata) → Claude → ricette con Ollama → menu. Un servizio si abilita solo dopo almeno il 90% di piani validi sulla suite. Le richieste concorrenti si distribuiscono sui provider liberi; pause per limite separate per provider. Per i dialoghi ogni PNG riceve alla prima conversazione un modello dei dialoghi stabile, della fascia legata ai suoi tratti di istruzione e arguzia (proposta del committente: modelli più deboli per personalità meno furbe); la simulazione decide il contenuto, il modello solo la forma (GDD §8.3).
- **Alternative:** un modello per fascia d'età (per esempio Groq per i minori di 14 anni, un altro per gli over 65): scartata perché il carico sarebbe squilibrato, la qualità dei piani dipenderebbe dall'età del personaggio e un guasto zittirebbe un'intera fascia.
- **Stato dei dettagli:** da confermare dal committente dopo le misure (fasce, soglie, prova sul parlato).
- **Conseguenze:** lo stile per età viene dalla scheda del PNG nel prompt. Da verificare per ogni servizio: modello, supporto allo schema JSON, limiti gratuiti, condizioni d'uso dei dati (decisione aperta, come §15.17). Cloudflare Workers AI richiede l'id dell'account nell'indirizzo: non incluso per ora. Se tutti i provider remoti sono occupati, la richiesta scende alle ricette o al menu: una coda d'attesa è lavoro futuro.

## D-020 — Luoghi fissi, lotti edificabili, un seed per partita

- **Data:** 2026-12-02 · **Stato:** accettata dal committente il 2026-12-02 ("LUOGHI BEN DEFINITI IN OGNI EDIFICIO+POSSIBILITà DI COSTRUIRIE IN LOTTI VUOTI ED APRIRE ATTIVITà"; "STESSO SEED"). Chiude GDD §15.14 e §15.15.
- **Decisione:** ogni edificio ha luoghi ben definiti e fissi: lo stesso locale ospita sempre la stessa attività in ogni partita. Sulla mappa ci sono lotti vuoti in cui abitanti e giocatore possono costruire e aprire nuove attività. In multigiocatore tutti i giocatori di una partita condividono lo stesso seed e quindi lo stesso borgo.
- **Alternative:** tipo di attività generato a ogni partita (più varietà, ma interni, oggetti e test da rifare per ogni combinazione); seed diversi per giocatore per sfide e confronti (non ha senso in un mondo condiviso dall'host).
- **Conseguenze:** l'assegnazione delle attività agli edifici diventa parte della mappa fissa (GDD §15.16, da scegliere con il committente). Il generatore della mappa deve segnare i lotti vuoti. Permessi, costi e tempi di costruzione restano aperti con §15.7.

## D-021 — Attività riunite in 12 edifici, ampliamento a sud-ovest

- **Data:** 2026-12-02 · **Stato:** accettata dal committente il 2026-12-02 ("Sì, approvo"). Chiude GDD §15.16.
- **Decisione:** soluzione mista. Negozi e uffici al piano terra o ai piani delle case del centro, riuniti in edifici A–I; zona artigianale, rifugio con veterinario e lotti vuoti in un ampliamento della mappa a sud-ovest (J–L). Tabella in GDD §17.10, "Edifici delle attività".
- **Alternative:** solo ampliare la mappa (borgo più grande e dispersivo); solo riunire (niente spazio per officine rumorose, rifugio e lotti).
- **Conseguenze:** da rigenerare la mappa esterna con lo script (`tools/mapgen/borghetto_exterior.py`), sempre derivata da OpenStreetMap, scegliendo quali case diventano A–I; ogni attività richiede il suo interno, aggiunto per fasi.


## D-022 — Attributi dei personaggi: abilità fisiche e sociali, genetica, crescita

- **Data:** 2026-12-03 · **Stato:** accettata dal committente (riepilogo delle decisioni del 2026-12-02; per i conflitti col GDD "Fai tutto come credi").
- **Decisione:** GDD §3.6. Abilità fisiche (forza, resistenza, velocità, agilità, coordinazione, destrezza) per giocatore e PNG; abilità sociali solo per i PNG; scala 0–100. Il giocatore distribuisce 360 punti (media 60). I PNG sono generati da genetica, età, costituzione, storia, professione e abitudini. Genetica a più varianti per abilità, ereditata da entrambi i genitori con ricombinazione; si eredita il potenziale, non l'allenamento. Curve di crescita e declino diverse per abilità; allenamento con progressione equilibrata, fatica, recupero e infortuni.
- **Scelte prese per risolvere i conflitti col GDD:** personalità, abilità sociali e competenze di mestiere sono tre elenchi separati (la personalità dice cosa il PNG tende a fare, l'abilità quanto gli riesce); la persuasione passa dalle competenze alle abilità sociali; l'empatia resta tratto della personalità, l'ascolto è l'abilità; le azioni sociali del giocatore si risolvono con testo, relazione e abilità del PNG che ascolta; la ricombinazione usa un flusso casuale derivato dal seed; le famiglie iniziali nascono geneticamente coerenti. Proposte da confermare: elenco delle abilità sociali, limiti 20–85 per il giocatore.
- **Alternative:** abilità sociali anche per il giocatore (scartata dal committente: il giocatore si esprime con le proprie parole); valori estratti a caso per ogni PNG (scartata: popolazione scollegata dalla storia).
- **Conseguenze:** aperti in GDD §15.18–23 gli elenchi definitivi, la formula delle azioni sociali, il modello genetico, le curve e l'allenamento. Nessun codice finché non sono chiusi.

## D-023 — Abilità sociali: dieci abilità, prove contrapposte, leve per il giocatore

- **Data:** 2026-12-03 · **Stato:** accettata dal committente ("Fai tutto come credi", poi "Procedi"). Chiude GDD §15.19 e §15.20.
- **Decisione:** GDD §3.6. Dieci abilità sociali per i PNG (persuasione, negoziazione, ascolto, intuito sociale, eloquenza, leadership, mediazione, inganno, intimidazione, insegnamento). Ogni operazione sociale confronta l'abilità di chi agisce con la difesa di chi riceve: probabilità 50 + differenza/2, più relazione, personalità e contesto, tra 5 e 95, estratta dallo stream con seed. Il giocatore usa le leve: fatti veri sul bersaglio a cui il suo argomento si appella, verificati dal server (50 + 10 per leva, fino a 90). Valori iniziali da età, professione, piccola spinta della personalità e variazione; nessuna eredità genetica. Crescita con l'uso, rendimenti decrescenti, lento ritorno al valore di partenza se inutilizzate.
- **Alternative:** l'AI dà un voto alla qualità del testo del giocatore (scartata: risultati non riproducibili, premia chi scrive bene invece di chi conosce il borgo, e l'AI non deve decidere gli esiti, GDD §8.1); abilità sociali anche al giocatore (scartata in D-022).
- **Conseguenze:** lo schema del piano dell'interprete aggiunge il campo delle leve; il menu senza AI deve proporle. Pesi dei modificatori nei dati (`res://data/definitions/`), con test sulla distribuzione degli esiti. Nessun codice finché non si implementa §3.6.

## D-024 — Modello genetico: geni additivi, eredità con seed, mutazione

- **Data:** 2026-12-03 · **Stato:** accettata dal committente ("Procedi"). Chiude GDD §15.22.
- **Decisione:** GDD §3.6, "Modello". Per abilità fisica 8 geni da due copie (0 o 1), due condivisi tra abilità affini; potenziale = 20 + 80 × somma/16 ± 5 non ereditario. Il figlio prende a caso una copia per gene da ciascun genitore, con stream derivato dal seed e dall'id del figlio; mutazione 0,5% per copia; i nuovi arrivati portano geni dalle frequenze del catalogo. Nessuna differenza di potenziale per sesso. Valore attuale = potenziale × curva dell'età × sviluppo (0,6–1,0).
- **Alternative:** media dei genitori più rumore (più semplice, ma niente fratelli molto diversi e niente tratti che saltano una generazione); geni con dominanza ed epistasi (più realistico, difficile da tarare e da spiegare); differenze per sesso nel potenziale (rimandata: scelta di design delicata, da decidere col committente se serve).
- **Conseguenze:** i fondatori si generano prima dei figli; l'assegnazione dei mestieri usa il potenziale. Valori verificati con una simulazione di prova (deviazione circa 10, differenza media tra fratelli circa 7–8). Da implementare con i test elencati nel GDD.

## D-025 — Curve per età e allenamento

- **Data:** 2026-12-03 · **Stato:** accettata dal committente ("Sì, curve"). Chiude GDD §15.23.
- **Decisione:** GDD §3.6. Fattore dell'età per abilità: crescita a S fino al picco, plateau, declino annuo fisso fino a 65 anni e più rapido dopo, con un minimo (tabella nel GDD). L'allenamento cambia lo sviluppo (0,6–1,0), non il potenziale: guadagno per sessione 0,01 × peso dell'attività × intensità × qualità × fattore dell'età × salute × (1 − sviluppo)/0,4. Il lavoro fisico conta come allenamento. Perdita di forma dopo 14 giorni senza allenamento; fatica 0–100 con recupero notturno; infortuni lievi e gravi con probabilità che cresce con fatica, intensità ed età.
- **Alternative:** valori che salgono a punti fissi per sessione (semplice, ma senza rendimenti decrescenti e senza legame col potenziale); curva unica per tutte le abilità (scartata dal committente: le curve devono essere diverse).
- **Conseguenze:** verifica di prova: circa 4 punti al mese e 12 in sei mesi con tre sessioni a settimana. Catalogo delle attività in `res://data/definitions/`. Da implementare con test su curve, guadagni, perdita di forma e frequenza degli infortuni.

## D-026 — Abilità fisiche e limiti del giocatore confermati

- **Data:** 2026-12-03 · **Stato:** accettata dal committente ("Sì, confermo"). Chiude GDD §15.18 e §15.21.
- **Decisione:** le abilità fisiche sono sei: forza, resistenza, velocità, agilità, coordinazione, destrezza. Alla creazione il giocatore distribuisce 360 punti, con ogni abilità tra 20 e 85.
- **Conseguenze:** la parte sugli attributi di GDD §3.6 non ha più punti aperti, salvo la taratura dei numeri con il prototipo.

## D-027 — 150 abitanti a inizio partita

- **Data:** 2026-12-03 · **Stato:** accettata dal committente ("150").
- **Decisione:** il generatore crea 150 abitanti (±5): 53 lavoratori sui mestieri obbligatori, almeno 53 minorenni, circa 44 tra pensionati, casalinghi, studenti maggiorenni, disoccupati e pendolari. Restano valide entrambe le regole: tutti i mestieri obbligatori coperti e minorenni almeno quanti i posti.
- **Alternative:** 120 abitanti (proposta del committente, per un gioco più compatto): con le due regole restavano solo 14 adulti non lavoratori e il 44% di minorenni; si poteva scendere a 120 solo riducendo i minorenni o i mestieri, scelte scartate. Stima precedente di 170–220: borgo meno compatto del voluto.
- **Conseguenze:** il generatore deve verificare tra gli invarianti il totale 145–155. Rapporto delle età ancora sbilanciato (circa un terzo di minorenni): da rivedere con il generatore se il borgo risulta poco credibile.

## D-028 — Corriere e chimico tra i mestieri obbligatori

- **Data:** 2026-12-03 · **Stato:** richiesta del committente ("manca il corriere come lavoro e il chimico").
- **Decisione:** due mestieri in più, un posto ciascuno: corriere (consegne in paese e nei dintorni, senza sede fissa) e chimico (laboratorio di analisi nel poliambulatorio). I mestieri obbligatori diventano 53 e i posti 55; anche i minorenni minimi salgono a 55, per la regola di D-027.
- **Conseguenze:** restando a 150 abitanti, gli adulti non lavoratori scendono a circa 40. Il generatore passa alla versione 3: i mondi salvati con la versione 2 vengono ignorati e rigenerati. La sede del chimico è una scelta provvisoria, da rivedere se il committente vuole un laboratorio o una fabbrica a sé.

## D-029 — Chi sente le conversazioni

- **Data:** 2026-12-03 · **Stato:** accettata dal committente il 2026-12-03 ("i giocatori sentono le conversazioni entro X metri, escluso il caso in cui sia specificato il 'sussurra'"; poi scelti 5 metri, sussurro entro 1 metro, PNG compresi, interruttore nel dialogo).
- **Decisione:** una battuta detta a voce la sente chiunque sia entro 5 metri da chi parla, giocatori e PNG, nella stessa zona. Sussurrando la sente solo chi è entro 1 metro. Si sussurra con l'interruttore "Sussurra" del dialogo o scrivendo "sussurra:" all'inizio della frase. Valori in `data/definitions/social/hearing.json`.
- **Alternative:** sussurro udibile solo dall'interlocutore (scartata dal committente: chi è attaccato sente comunque); solo i giocatori sentono (scartata: i PNG che sentono servono a testimoni e voci).
- **Conseguenze:** la scala della mappa è fissata a 1 casella = 1 metro, un'ipotesi da confermare. I PNG che sentono ricordano di averti sentito parlare con qualcuno; cosa abbiano capito del contenuto, e se lo raccontino, verrà con conoscenze tra PNG e voci. Con il multigiocatore lo stesso controllo decide quali giocatori ricevono la battuta. Muri e porte chiuse non attenuano ancora il suono.

## D-030 — Dialoghi tra PNG come categorie di interazione, senza IA

- **Data:** 2026-12-03 · **Stato:** accettata dal committente il 2026-12-03 ("tra NPG i dialoghi appartengono a categorie di interazioni, non interviene inutilmente l'AI").
- **Decisione:** una conversazione tra due PNG è un'interazione di una categoria del catalogo (per esempio saluto, chiacchiera, notizia passata, richiesta, lite), risolta dalla simulazione in modo deterministico come le operazioni sociali: chi, con chi, quale categoria, esito, effetti su relazioni e conoscenze. Nessuna chiamata all'IA, né per decidere né per scrivere. Se un giocatore è abbastanza vicino da sentirla (D-029), vede battute prese dai modelli di frase della categoria, sempre senza IA.
- **Alternative:** battute generate dall'IA anche tra PNG (scartata: costo e limiti dei servizi gratuiti per testo che quasi nessuno legge, e contenuto non verificabile).
- **Conseguenze:** l'IA resta solo dove c'è un giocatore che parla con un PNG, telefona o scrive (§8.3). Il catalogo delle categorie, la loro frequenza e i loro effetti sono da definire con le voci tra PNG.

## D-031 — Personal trainer e allenatore di tennis

- **Data:** 2026-12-03 · **Stato:** richiesta del committente ("manca anche la palestra ed il personal trainer, mettiamo anche il tennis con l'allenatore che fa parte dei lavori").
- **Decisione:** due mestieri obbligatori in più, un posto ciascuno: personal trainer (palestra) e allenatore di tennis (campo da tennis). I posti salgono a 57 e i minorenni minimi a 57 (D-027). Il generatore passa alla versione 4: i mondi salvati prima vengono rigenerati.
- **Conseguenze:** palestra e campo da tennis non sono ancora sulla mappa. Finché non hanno un posto (un lotto vuoto o un edificio esistente, D-020), i due lavorano fuori vista come il corriere. Gli allenamenti in palestra e il tennis come attività per allenare le abilità fisiche (D-025) sono da aggiungere.

## D-032 — Tipi di relazione, corteggiamento, attrazione, tradimenti e figli

- **Data:** 2026-12-03 · **Stato:** accettata dal committente il 2026-12-03 ("corteggiamento fondamentale, creare relazioni e di quale tipo"; poi: "Nessuna relazione sentimentale con minori, tra parenti stretti si può. Orientamento sì, c'è anche un'attrazione per alcuni tratti visibili dai giocatori (colore capelli, colore occhi, statura, peso, barba). Tradimenti: sì. Figli: possono capitare o si cerca di farli con scelta").
- **Decisione:**
  - Ogni relazione è direzionale, con le dimensioni di GDD §4.1, e ha un **tipo** che il gioco ricava da soglie ed eventi. Famiglie di tipi: sentimentale (interesse, frequentazione, fidanzati, conviventi, sposati, ex), amicizia (conoscente, amico, amico intimo), ostilità (antipatia, rivale, nemico), lavoro (collega, cliente abituale, socio, mentore e allievo), famiglia (per nascita, adozione o matrimonio). Le famiglie si combinano.
  - Il **corteggiamento** è un percorso a tappe fatto di interazioni deterministiche, senza IA (D-030): complimento, invito a uscire, appuntamento, dichiarazione, proposta di convivenza o di matrimonio, rottura. Il "sì" a una dichiarazione o a una proposta dipende dal consenso dell'altro (il suo affetto e la sua attrazione), non da un tiro.
  - **Limiti:** nessuna relazione sentimentale che coinvolga un minore. Tra parenti stretti adulti è ammessa.
  - **Orientamento:** ogni PNG ne ha uno, generato; decide verso chi può nascere attrazione.
  - **Attrazione per l'aspetto:** ogni PNG ha preferenze per tratti visibili anche ai giocatori: colore dei capelli, colore degli occhi, statura, peso, barba. L'attrazione nasce da queste preferenze e dalla compatibilità di carattere.
  - **Tradimenti:** chi è in coppia può corteggiare un'altra persona, più facilmente se poco onesto e impulsivo; i testimoni (D-029) e le voci possono scoprirlo, con rottura o risentimento.
  - **Figli:** una coppia può averne per caso o per scelta (tentativo deliberato); le nascite entrano nella popolazione.
- **Conseguenze:** i PNG non hanno ancora aspetto fisico generato (capelli, occhi, statura, peso, barba): va aggiunto al generatore, ereditario come i geni (D-024), e mostrato nella scheda e negli sprite. Servono gravidanza, nascita e crescita nella simulazione. La relazione tra parenti stretti può pesare sulla classificazione per età del gioco nei negozi. Il catalogo delle interazioni tra PNG (saluto, chiacchiera, notizia, lite, poi le altre) resta da implementare.

## D-033 — Aspetto visibile dei PNG

- **Data:** 2026-12-03 · **Stato:** accettata dal committente il 2026-12-03 ("Aspetto dei PNG"; poi: "mettiamo anche tono muscolare, dimensione seno e dimensione glutei oltre alla carnagione").
- **Decisione:**
  - Ogni PNG ha un aspetto generato una volta sola: carnagione, colore dei capelli, colore degli occhi, statura da adulto, indice di massa corporea, barba (uomini), seno (donne), glutei. Il catalogo è `data/definitions/procgen/appearance.json`.
  - Colori e statura si ereditano dai genitori: per ogni colore il figlio prende quello di un genitore con una probabilità fissata (carnagione 90%, capelli 85%, occhi 80%), altrimenti un valore nuovo per peso. La statura parte dalla media del sesso, spostata del 60% dello scarto medio dei genitori, più una variazione casuale.
  - Quello che cambia con l'età si ricava dall'età attuale e non si salva: crescita fino a 18 anni, calo di statura dopo i 70, capelli brizzolati, grigi e poi bianchi, qualche chilo in più ogni decennio dopo i 25.
  - Il tono muscolare non si salva: si calcola da forza e resistenza attuali, così segue l'allenamento.
  - **Tutela:** seno, glutei, muscoli, statura e corporatura si descrivono solo per gli adulti (18 anni o più). Dei minori la scheda dice soltanto carnagione, capelli e occhi. Coerente con D-032: nessuna attrazione verso minori.
  - La scheda mostra l'aspetto a parole a chiunque, perché è quello che si vede; i numeri (cm, kg, tono) solo in modalità debug.
- **Conseguenze:** generatore alla versione 5, i salvataggi della versione 4 si rigenerano. Gli sprite segnaposto mostrano carnagione, capelli e barba; seno, glutei e corporatura non si vedono ancora negli sprite. Le preferenze di attrazione di D-032 possono ora leggere questi tratti.

## D-034 — Orientamento e preferenze di attrazione

- **Data:** 2026-12-03 · **Stato:** accettata dal committente il 2026-12-03 ("Preferenze attrazione"). I pesi sono valori iniziali da tarare.
- **Decisione:**
  - Ogni PNG ha un orientamento generato: eterosessuale 88%, bisessuale 7%, omosessuale 5%.
  - Per ogni tratto visibile (capelli, occhi, statura, corporatura, barba) il PNG ha un valore preferito oppure nessuna preferenza. La statura è relativa a sé: più alto, simile (entro 5 cm), più basso. La corporatura si legge dall'indice di massa corporea: magro sotto 21, medio fino a 27, robusto oltre. I capelli brizzolati, grigi o bianchi contano come "grigi". La preferenza per la barba vale solo verso gli uomini.
  - L'attrazione di A verso B va da 0 a 100 ed è a senso unico: si parte da 50, ogni tratto preferito che B ha aggiunge 12, ogni preferenza non soddisfatta toglie 5.
  - **Tutela:** l'attrazione è 0 se uno dei due ha meno di 18 anni, e 0 se il sesso di B è fuori dall'orientamento di A.
  - Conta solo l'aspetto. La compatibilità di carattere arriverà con il corteggiamento.
  - Orientamento e preferenze si vedono solo nella scheda in modalità debug, e solo per gli adulti.
- **Conseguenze:** generatore alla versione 6. Su seed 42 risultano 135 eterosessuali, 9 bisessuali e 6 omosessuali, con 4451 coppie possibili e un punteggio mediano di 52 (da 25 a 98). Nessuna interazione usa ancora il punteggio: lo leggeranno corteggiamento e tradimenti (D-032).

## D-035 — Corteggiamento del giocatore e mini creazione del personaggio

- **Data:** 2026-12-03 · **Stato:** accettata dal committente il 2026-12-03 ("Corteggiamento"; alle domande: "Mini creazione", "Soglie fisse"). Soglie e valori sono iniziali, da tarare.
- **Decisione:**
  - **Mini creazione:** a inizio partita nuova il giocatore sceglie sesso, età (da 18 a 80 anni), carnagione, capelli, occhi, statura, corporatura, barba (uomo), seno (donna) e glutei. Il personaggio è sempre adulto. Le scelte si salvano con il mondo; se mancano, la schermata si riapre. La distribuzione a punti delle abilità fisiche non c'è ancora.
  - **Tappe:** nessuna, vi frequentate, fidanzati, conviventi, sposati, ex. La tappa è salvata nel rapporto del PNG con il giocatore.
  - **Azioni** dal menu Azioni del dialogo: complimento, invito a uscire, appuntamento, dichiarazione, proposta di convivenza, proposta di matrimonio, lasciare. Ognuna appare solo dalle tappe in cui ha senso.
  - **Consenso a soglie fisse, senza tiri:** il PNG accetta se simpatia e confidenza verso il giocatore e la sua attrazione per l'aspetto del giocatore (D-034) raggiungono tutte le soglie del passo. Invito: simpatia 15, confidenza 20, attrazione 55. Dichiarazione: 40, 40, 60. Convivenza: 60, 60, 55. Matrimonio: 70, 70, 55. Un rifiuto toglie 3 di simpatia. Ogni passo si prova una volta al giorno.
  - **Tutela:** con un minore non compare nessuna azione, e il calcolo rifiuta comunque.
  - **Chi ha già un partner:** ogni soglia sale di 15; chi ha onestà 70 o più rifiuta sempre ("Ho già qualcuno").
- **Conseguenze:** i PNG non si corteggiano ancora tra loro, le relazioni sentimentali del giocatore non entrano nella memoria del PNG né nelle voci, convivenza e matrimonio non cambiano casa né famiglia, e la compatibilità di carattere non conta ancora. Lo sprite del giocatore non mostra l'aspetto scelto.

## D-036 — La norma con rare eccezioni

- **Data:** 2026-12-03 · **Stato:** accettata dal committente il 2026-12-03 ("L'obiettivo deve essere sempre quello di avere un mondo semi realistico che comunque rispecchi la norma, ma con qualche eccezione che rende le partite epiche"; poi: "Sì, implementa").
- **Principio:** ogni sistema segue la norma; sopra la norma c'è una piccola probabilità di eccezioni. Le frequenze stanno nei file di dati. Ogni eccezione dipende dal seme (la stessa partita si riproduce uguale), in debug è segnata e non scavalca mai le tutele: niente di sentimentale con i minori.
- **Corteggiamento:** sui passi che cambiano tappa (invito, dichiarazione, convivenza, matrimonio) un tiro fisso per mondo, PNG, passo e giorno decide due sorprese. Colpo di fulmine, 5%: sì anche sotto soglia, solo se l'attrazione è sopra zero, quindi mai fuori dall'orientamento. Ripensamento, 2%: no anche con tutte le soglie raggiunte. Non toccano il rifiuto di chi è fedele al proprio partner.
- **PNG fuori dal comune:** ogni paese ha da 1 a 2 abitanti con un tratto eccezionale. Talento (40%): la sua abilità fisica migliore sale di 15 di potenziale, fino al tetto genetico. Bellezza (30%, solo adulti): l'attrazione di tutti verso di lui o di lei sale di 20. Carattere imprevedibile (30%): impulsività 95, prudenza 8.
- **Conseguenze:** generatore alla versione 7. Gli eventi rari tra PNG (amori inattesi, tradimenti clamorosi, coppie storiche che si lasciano) non ci sono ancora: servono prima le interazioni autonome tra PNG.

## D-037 — Giornate fuori norma nei comportamenti dei PNG

- **Data:** 2026-12-03 · **Stato:** accettata dal committente il 2026-12-03 ("eccezioni in generale nei comportamenti dei npg"). Applica il principio di D-036. Frequenze iniziali, da tarare.
- **Decisione:**
  - Ogni giorno ogni PNG segue la routine, salvo al massimo una giornata fuori norma, decisa da un tiro fisso per mondo, PNG e giorno. Non serve salvarla: si ricalcola sempre uguale.
  - Malattia (2% al giorno): resta a casa tutto il giorno; un adulto passa dal poliambulatorio tra le 9 e le 10.
  - Salta il lavoro (1%, solo chi lavora): nelle ore di lavoro va al bar del campanile.
  - Giornata no (4%): risponde con un tono più freddo. Ottimo umore (4%): con un tono più caldo. Anche il malato risponde più freddo.
  - Il carattere conta: un "carattere imprevedibile" (D-036) ha giornate strane tre volte più spesso, chi è molto impulsivo una volta e mezza; chi è molto prudente salta il lavoro un terzo delle volte.
  - La notte non cambia mai.
  - In modalità debug la scheda dice "Oggi: giornata fuori norma" e quale.
- **Conseguenze:** in un paese di 150 abitanti ogni giorno circa 16 persone escono dalla norma, di solito per l'umore. I PNG non dicono ancora a parole perché sono a casa o al bar ("oggi non sto bene"), e le giornate strane non entrano nelle voci di paese.

## D-038 — Incontri tra abitanti

- **Data:** 2026-12-03 · **Stato:** accettata dal committente il 2026-12-03 ("Interazioni tra PNG"). Applica il principio di D-036. Valori iniziali, da tarare.
- **Decisione:**
  - Ogni quarto d'ora di gioco gli abitanti che si trovano nello stesso posto vengono messi a coppie. Ogni coppia ha il 35% di probabilità di incontrarsi davvero. Chi è fuori vista non incontra nessuno.
  - Un incontro può essere un saluto, due chiacchiere, una risata (solo tra chi si conosce un po'), un aiuto, una discussione o un corteggiamento. Il carattere pesa: gli estroversi chiacchierano e scherzano di più, gli empatici aiutano, i competitivi discutono. Chi ha già un'antipatia discute il doppio, chi è affezionato la metà.
  - Il corteggiamento avviene solo tra adulti, mai tra genitori, figli, fratelli, nonni e nipoti, e solo quando l'attrazione (D-034) arriva almeno a 60. Chi riceve le attenzioni si scalda se a sua volta è attratto, altrimenti si raffredda. Chi ha già un partner ci prova meno, e chi è onesto non ci prova affatto.
  - Eventi rari (D-036): un litigio serio (0,4% degli incontri, -25 di simpatia a testa) e una confidenza che avvicina (0,6%, +15 di simpatia e +10 di confidenza). Con un "carattere imprevedibile" di mezzo sono tre volte più frequenti.
  - Ogni coppia ha una confidenza in comune e una simpatia per ciascuno dei due: A può stimare B anche se B non ricambia. Partner, famiglia, coinquilini e colleghi partono da valori più alti; gli sconosciuti partono da zero.
  - I tiri sono fissi per mondo, quarto d'ora e posto. Le relazioni e gli ultimi sei incontri di ogni coppia vengono salvati con il mondo. Se il tempo salta, si recuperano al massimo quattro quarti d'ora persi.
  - In modalità debug la scheda mostra "Rapporti in paese" (i tre più vicini e chi è in urto). Il registro annota gli eventi rari.
- **Conseguenze e mancanze:** di norma il paese diventa più amichevole, con qualche attrito. Il giocatore non vede ancora gli incontri (nessun fumetto o animazione) e i PNG non ne parlano. Gli incontri non producono voci né ricordi, non portano a coppie formate tra PNG (niente fidanzamenti, matrimoni o tradimenti tra di loro) e non cambiano le routine (niente uscite tra amici). Mancano anche gli incontri dei minori pensati per la loro età: per loro valgono saluti, chiacchiere, risate, aiuti e discussioni.

## D-039 — Incontri visibili

- **Data:** 2026-12-03 · **Stato:** accettata dal committente il 2026-12-03 ("Incontri visibili"). Rende visibili gli incontri di D-038.
- **Decisione:**
  - Quando due abitanti della zona in cui si trova il giocatore si incontrano, sopra le loro teste compare un fumetto: prima chi prende l'iniziativa, poi, poco più di un secondo dopo, la risposta dell'altro. Ogni fumetto resta per 4 secondi.
  - Se il giocatore è entro la distanza a cui si sente una voce normale (5 m, D-029) legge le parole, prese da un breve elenco per ogni tipo di incontro ("Come va?" / "Si tira avanti."). Da più lontano vede solo un segno: "Ciao!", "...", "Ah ah!", "!" per una discussione, "!!" per un litigio serio.
  - Nella folla parla una coppia alla volta: un incontro a meno di 4 caselle da un fumetto già visibile (o in arrivo) resta muto, così i fumetti non si coprono.
  - Accessibilità: il testo ha la stessa grandezza a schermo del resto dell'interfaccia e segue la scala del testo fino al 200%. Il fondo è quello quasi opaco dei pannelli, con un bordo chiaro. Con il movimento ridotto il fumetto compare senza dissolvenza. Le frasi lunghe vanno a capo.
- **Conseguenze e mancanze:** le battute non dipendono dal carattere né da come si conoscono i due, e le stesse frasi tornano spesso. L'intelligenza artificiale non le riscrive. Il giocatore non può unirsi a una conversazione tra due PNG, e quello che sente non entra nei suoi ricordi né in quelli dei PNG.

## D-040 — Traguardo beta

- **Data:** 2026-12-04 · **Stato:** proposta; il committente ha detto "procedi" senza scegliere tra le due definizioni offerte, quindi vale quella consigliata finché non la cambia.
- **Decisione:** la beta è per un solo giocatore, senza interprete IA e senza multiplayer. Servono la Fase 2 chiusa, la Fase 3 chiusa, l'economia (Fase 4) e il nucleo dell'autonomia sociale (Fase 5), più uno scopo di gioco da decidere insieme. Interprete IA, multiplayer e ottimizzazione vanno alla versione 1.0. L'ordine è scritto nella ROADMAP.
- **Conseguenze:** le richieste di contorno (nuovi dettagli dei PNG, nuove eccezioni) si fanno solo dopo i punti della beta o se il committente le chiede esplicitamente. Sistemati lo stesso giorno: la posizione del giocatore si salva e si ritrova al riavvio (se la casella non è più percorribile si riparte dall'ingresso del paese). Il rapporto con il giocatore usava il tratto "agreeableness", che non esiste: ora usa l'empatia.

## D-041 — Bisogni dei PNG e tempo libero

- **Data:** 2026-12-04 · **Stato:** accettata dal committente il 2026-12-04 ("Bisogni dei PNG"). Primo passo della beta (D-040). Valori iniziali, da tarare.
- **Decisione:**
  - Ogni abitante ha cinque bisogni da 0 (soddisfatto) a 100 (urgente): fame, stanchezza, voglia di compagnia, voglia di svago, commissioni da fare (le commissioni solo dai 18 anni). Crescono con il tempo, più in fretta al lavoro. Di notte la stanchezza scende. La voglia di compagnia cresce di più negli estroversi, quella di svago nei curiosi.
  - Lavoro, scuola e sonno restano fissati dalla routine. Nel tempo libero di giorno, quando la routine lo manderebbe a casa, ogni quarto d'ora l'abitante sceglie l'attività più utile: restare a casa (si mangia, si riposa, si sta in famiglia), andare al bar, fare la spesa, girare per i negozi, passeggiare sotto i portici. L'utilità somma i bisogni che l'attività soddisfa. Chi sta già facendo qualcosa tende a continuare, e un piccolo scarto fisso per mondo, abitante e quarto d'ora evita che tutti si muovano insieme.
  - Ogni luogo ha orari di apertura (l'alimentari chiude a pranzo, il bar è aperto dalle 7 alle 22) e un'età minima: sotto i 12 anni si resta a casa, al bar si va dai 14 anni.
  - I bisogni si salvano con il mondo. Se il tempo salta, si recuperano al massimo quattro quarti d'ora. In modalità debug la scheda mostra "Bisogni" e cosa sta facendo l'abitante.
  - Ordine di calcolo del posto: routine, poi bisogni, poi giornata fuori norma (D-037). Il malato resta comunque a casa.
- **Conseguenze:** in una giornata di prova (seed 42, dalle 7 alle 22) il tempo libero passa per circa l'88% a casa, il resto tra bar, spesa, passeggiate e negozi. Gli incontri (D-038) ora avvengono anche dove la gente va per scelta. Corretto lo stesso giorno: il barista e il commesso dell'alimentari avevano un luogo di lavoro scritto senza il prefisso `bld_` e non comparivano mai al lavoro.
- **Mancano:** pasti fuori casa e cucina vera (la fame si soddisfa a casa senza scorte), soldi spesi (arriveranno con l'economia), la salute legata ai bisogni, la chiesa e i luoghi all'aperto (parco, piazza) che non sono sulla mappa, uscite insieme agli amici, bisogni dei bambini diversi da quelli degli adulti. Il giocatore vede i bisogni solo in modalità debug.

## D-042 — Chiesa e piazza in uso

- **Data:** 2026-12-04 · **Stato:** accettata dal committente il 2026-12-04 ("Chiesa e piazza"). Secondo passo della beta (D-040).
- **Contesto:** chiesa e piazza erano già disegnate sulla mappa, ma nessuno le usava. La porta della chiesa aveva l'identificativo `church_door`, mentre il parroco e il sacrestano lavorano in `bld_chiesa`: non comparivano mai al lavoro. La piazza non aveva un punto di ritrovo.
- **Decisione:**
  - La porta della chiesa diventa `bld_chiesa_door`: parroco e sacrestano ora stanno davanti alla chiesa nelle ore di lavoro.
  - Un oggetto della mappa può indicare un luogo all'aperto con il campo `place`. La fontanella indica la "piazza": chi va in piazza si ferma lì intorno, e la mappa scrive "Piazza".
  - Due nuove attività del tempo libero (D-041). "Sta in piazza", dai 12 anni, dalle 8 alle 21: soddisfa compagnia e svago. "È in chiesa", dai 12 anni, dalle 8 alle 12 e dalle 16 alle 19: soddisfa la compagnia e fa riposare.
  - Un test controlla che ogni attività e ogni luogo di lavoro abbiano un punto sulla mappa, così nessuno viene mandato in un posto che non esiste.
- **Conseguenze:** nella giornata di prova (seed 42) la piazza diventa il secondo posto più frequentato dopo casa, prima del bar. I portici si svuotano quasi del tutto. In chiesa va poca gente. Al 200% del testo la mappa toglie l'etichetta "Portici sud" per mancanza di spazio, come previsto dalla priorità delle etichette.
- **Mancano:** messa e orari religiosi (non esistono ancora i giorni della settimana), interno della chiesa, eventi in piazza (mercato, feste), fede o religiosità dei PNG, panchine usate dai PNG. Parco e campo sportivo non hanno ancora un punto di ritrovo.

## D-043 — Un piccolo carcere nel comando di polizia

- **Data:** 2026-12-04 · **Stato:** accettata dal committente il 2026-12-04 ("la centrale di polizia ospita un piccolo carcere"). Richiesta esplicita fuori dall'ordine della beta (D-040).
- **Decisione:**
  - Il comando della polizia locale, nel Municipio, ha due celle di sicurezza per soste brevi: al massimo 3 giorni, poi la persona viene rilasciata. In un paese di 150 abitanti è credibile una camera di sicurezza, non un penitenziario: le pene lunghe si scontano fuori paese.
  - Nelle celle vanno solo adulti, mai minori, e mai più persone dei posti disponibili.
  - Chi è trattenuto resta dentro il Municipio, fuori vista, qualunque cosa dicano routine, bisogni o giornata fuori norma.
  - Le permanenze si salvano con il mondo; quelle finite spariscono al salvataggio. In modalità debug la scheda mostra "Celle", fino a quando e perché.
  - Il cartello del Municipio sulla mappa e la tabella degli edifici nel GDD citano le celle.
- **Stato e mancanze:** il contenitore esiste ed è provato dai test, ma per ora nessuno ci finisce dentro. Mancano reati, testimoni, denunce, arresti da parte degli agenti, processo, trasferimento in un carcere vero fuori paese, visite, effetti su reputazione e lavoro, e l'interno del Municipio. Il giocatore non può ancora essere trattenuto. Il punto d'ingresso per tutto questo è `hold()` in `scripts/social/custody.gd`.


## D-044 — I PNG si scansano per strada

- **Data:** 2026-12-04 · **Stato:** accettata dal committente il 2026-12-04 ("PNG si evitano"). Chiude una parte della Fase 2 nell'ordine della beta (D-040). Aggiornata il 2026-12-16 con posti, selezione e scansamento del giocatore, approvati dal committente.
- **Decisione:** chi cammina guarda 24 px avanti nella propria corsia. Se c'è qualcuno che arriva contro o sta fermo, sposta il corpo di 6 px alla propria destra, come si fa in Italia, e torna in linea dopo averlo superato. Se raggiunge qualcuno che va nello stesso verso a meno di 12 px, aspetta un attimo. Il percorso sulla griglia non cambia: si sposta solo il disegno, quindi nessuno blocca porte o giocatore (D-008). Valori in `data/definitions/simulation/crowd.json`.
- **Posti:** chi è fermo mantiene il proprio posto finché resta in quel luogo. Chi arriva ne riceve uno libero, mai quello di un'altra persona ferma né la casella del giocatore. Due persone ferme sulla stessa casella sono un difetto, non un comportamento voluto.
- **Selezione:** il tasto sceglie prima la persona davanti al giocatore, poi l'oggetto davanti, infine la persona sulla sua stessa casella. A parità vince la più vicina. Così la folla non impedisce di usare un bancone. Persona e oggetto possono trovarsi insieme davanti solo dove la casella dell'oggetto è calpestabile: in quel caso vale la persona.
- **Scansamento del giocatore:** chi cammina si sposta anche per il giocatore, dal lato più libero, e non si mette mai in attesa dietro di lui. Nessuna collisione rigida: giocatore e PNG possono ancora attraversarsi e nessuno resta bloccato.
- **Vincoli:** le regole non dipendono dai menu. Posti e selezione sono predisposti per più giocatori: i posti ricevono un elenco di caselle occupate, la selezione solo posizione e direzione di chi guarda. Lo scansamento riceve un elenco di giocatori, ma è verificato e accettabile solo con uno, come nel gioco attuale. Quando il giocatore è lontano, selezione e scansamento non cambiano il movimento dei PNG. I percorsi e i salvataggi restano quelli di prima.
- **Codice:** `scripts/npc/crowd.gd` (logica pura), `npc_view.gd` (spostamento laterale e attesa), `npc_placement.gd` `place()` e `addressed()`, `world.gd` `_spawn_npcs()`, `_npc_focus()` e `_crowd_tick()` ogni frame. Test in `test_crowd.gd`, `test_npc_places.gd`, `test_npc_focus.gd` e `test_crowd_player.gd`.
- **Completo:** scansarsi su strada tra PNG e con il giocatore, nella zona del giocatore.
- **Parziale:** nei vicoli larghi una tile due persone si sfiorano ancora un poco; qualche contatto visivo con il giocatore resta. Se il giocatore si ferma sul posto verso cui un PNG sta già camminando, il posto si ricalcola solo al quarto d'ora successivo.
- **Da risolvere prima del multiplayer LAN:** con due giocatori vicini allo stesso PNG, nello scansamento può prevalere l'ultimo giocatore elaborato e il PNG può passare sopra l'altro. Il lato andrà scelto una volta sola, considerando tutti i presenti. Con un solo giocatore non accade.
- **Mancante:** code davanti alle porte e ricerca di percorsi alternativi.

## D-045 — Interni dei luoghi di lavoro

- **Data:** 2026-12-04 · **Stato:** accettata dal committente il 2026-12-04 ("Interni dei luoghi di lavoro"). Chiude la Fase 2 nell'ordine della beta (D-040), salvo le case.
- **Decisione:** 13 edifici di lavoro ora hanno un interno in cui si entra: chiesa, Municipio, scuola, poliambulatorio, palazzo degli uffici, casa dei media, portici nord e sud, negozi di Via Roma, falegnameria, officina, autosalone e rifugio. Le porte chiuse sulla mappa sono diventate porte vere, e tutti gli edifici sono pubblici. In ogni interno un oggetto con `place` (bancone, cattedra, altare...) è il posto di chi ci lavora; anche bar e alimentari hanno ora il loro. Chi lavora lì e chi ci va nel tempo libero compare dentro, entra ed esce dalla porta dell'interno. Il Municipio ha due celle con le sbarre: chi è trattenuto (D-043) si vede lì dentro e da fuori no. Due nuove tile: `bars` e `car`.
- **Codice:** interni in `data/zones/int_*.json`, edifici in `buildings.json`, `world.gd` `_way_in_out()` e argomento di sviluppo `--show-zone=<id>`, `Custody.CELLS`. Test in `test_world_content.gd`.
- **Completo:** ingresso, uscita e presenza di lavoratori e clienti in tutti i 13 interni.
- **Parziale:** negli edifici con più botteghe (portici, Via Roma, uffici) tutti i lavoratori stanno vicino alla prima bottega. Nessun orario di chiusura: si entra anche di notte. Chi sta in cella è un detenuto "away" per il dialogo.
- **Mancante:** interni delle case e della cantina (resta su appuntamento), arredi interattivi oltre la descrizione.

## D-046 — Un posto per ogni bottega

- **Data:** 2026-12-04 · **Stato:** accettata dal committente il 2026-12-04 ("Un posto per bottega"). Risolve il limite di D-045.
- **Decisione:** negli interni ogni banco, scrivania o studio può avere un campo `jobs` con i mestieri che lavorano lì. Dentro un edificio, chi è al lavoro va alla sua postazione: il macellaio alla macelleria, l'edicolante all'edicola. I clienti restano al posto generale dell'edificio. Ogni mestiere con un luogo di lavoro dotato di interno ha la sua postazione; ne ho aggiunte tre: comando di polizia nel Municipio, studi medici nel poliambulatorio e agenzia immobiliare negli uffici.
- **Codice:** `zone_data.gd` legge `jobs`; `npc_placement.gd` `job_spots()` e `at_workstations()`; `world.gd` li usa solo negli interni. Test in `test_world_content.gd`.
- **Parziale:** i lavoratori stanno dal lato dei clienti del bancone, perché i banconi sono appoggiati al muro. Chi ha più colleghi (due agenti, maestri) si sistema intorno alla stessa postazione.

## D-047 — Orari di chiusura

- **Data:** 2026-12-04 · **Stato:** accettata dal committente il 2026-12-04 ("Orari di chiusura").
- **Decisione:** ogni edificio pubblico ha i suoi orari in `buildings.json`, con la pausa pranzo per negozi, uffici e botteghe artigiane. Il bar apre dalle 7 alle 22, i portici sud fino alle 23 per il ristorante. Fuori orario la porta dice "È chiuso" e mostra gli orari. Se l'orario finisce mentre il giocatore è dentro, compare un solo avviso e nessuno lo spinge fuori. Chi ci lavora entra ed esce comunque, e il proprietario entra sempre. Le passeggiate sotto i portici (D-041) ora avvengono in strada davanti all'edificio (il punto `_out`), non dentro le botteghe. Un test verifica che gli orari delle attività del tempo libero (bar, spesa, negozi, chiesa) stiano dentro gli orari degli edifici.
- **Codice:** `BuildingRegistry.is_open()`, `hours_label()`, `can_enter(..., minute)`; `world.gd` `_closing_tick()`; `npc_placement.gd` usa i punti `_out` come luoghi.
- **Mancante:** giorni della settimana e domenica, ferie, orari diversi per ogni bottega dello stesso edificio.

## D-048 — Reati e arresti tra i PNG

- **Data:** 2026-12-04 · **Stato:** accettata dal committente il 2026-12-04 ("Reati e arresti"). Usa le celle di D-043.
- **Decisione:** il paese rispetta la legge e un reato è un'eccezione rara e fissata dal seme (D-036). I reati li commettono solo gli adulti, mai i minori. Per ora ci sono due reati. Il primo è la rissa: segue a volte un litigio serio (l'incontro raro "feud", D-038), più spesso tra persone impulsive. Il secondo è il furto in negozio: capita a volte mentre qualcuno fa la spesa o gira per i negozi, più spesso se è disonesto e impulsivo. Chi lo commette viene preso con probabilità del 30%, più 25% per ogni agente in servizio in Municipio, fino al 90%. Chi viene preso finisce in cella: 1 giorno per una rissa, 2 per un furto. Se le celle sono piene viene denunciato e rimandato a casa. Il paese tiene un registro degli ultimi 100 reati, salvato con il mondo e visibile nella scheda del PNG in debug. Con tutto il paese a fare la spesa due ore al giorno, in 30 giorni si contano 8 furti; nella vita normale sono meno.
- **Codice:** `data/definitions/social/crimes.json`, `scripts/social/crimes.gd`; `world.gd` `_theft_tick()`, `_crime()`, salvataggio `crimes`. Test in `test_crimes.gd`.
- **Parziale:** non ci sono testimoni né pettegolezzi, quindi nessuno in paese parla dei reati (Fase 3). Un arresto non si vede: chi viene preso compare in cella dal quarto d'ora successivo.
- **Mancante:** reati del giocatore, processo, multe, conseguenze su reputazione e rapporti.

## D-049 — Testimoni e pettegolezzi

- **Data:** 2026-12-04 · **Stato:** accettata dal committente il 2026-12-04 ("Testimoni e pettegolezzi"). Primo pezzo della Fase 3 (D-040).
- **Decisione:** chi si trova nel luogo di un reato (D-048) quando succede lo vede, tranne i colpevoli. Ogni testimone aggiunge il 10% alla probabilità che la polizia prenda il colpevole. La notizia gira quando due abitanti chiacchierano, scherzano o si aiutano. Chi parla racconta all'altro la storia più recente che l'altro non conosce, con probabilità del 60% moltiplicata per la sua estroversione. La storia non si racconta mai al colpevole. Chi ha visto il reato perde 15 punti di simpatia verso il colpevole, chi l'ha solo sentito raccontare ne perde 6. Dopo 14 giorni la storia si dimentica. Nel dialogo c'è un nuovo argomento, "Chiedi le novità": il PNG racconta l'ultima storia che conosce, e dice se l'ha vista con i suoi occhi. Le voci si salvano con il mondo; la scheda di debug dice quante persone parlano di quel PNG.
- **Codice:** `data/definitions/social/gossip.json`, `scripts/social/gossip.gd`, `world.gd` `_spread()`, `_think_less()`, `story_text()`; argomento `news` in `lines.json` e `dialogue.gd`. Test in `test_gossip.gd`.
- **Parziale:** le voci riguardano solo i reati; i fatti di cronaca rosa e gli altri eventi del paese non girano ancora. Le storie non si deformano passando di bocca in bocca. Il giocatore non entra nei pettegolezzi.
- **Mancante:** reputazione del giocatore, voci false, telefono.

## D-050 — Scorrere del tempo, sonno e settimane

- **Data:** 2026-12-04 · **Stato:** accettata dal committente il 2026-12-04 (giornata da 32 minuti, risveglio alle 7 per tutti, notte saltata quando tutti dormono, salvataggio al cambio di giornata; "procedi" sulla proposta di una giornata che vale una settimana).
- **Contesto:** il gioco si usa in sessioni sporadiche di circa 2 ore. Con giorni veri, un anno di paese chiederebbe circa 95 sessioni.
- **Decisione:**
  - Le 16 ore da sveglio (7–23) durano 32 minuti reali: 30 minuti di gioco per ogni minuto reale (`time.game_minutes_per_real_second` = 0,5).
  - Ogni giornata giocata vale una settimana del paese, e si alternano una giornata feriale (giorni dispari) e una festiva (giorni pari). L'orologio mostra "Settimana N, feriale/festivo" e l'ora su due righe.
  - Nei festivi non c'è scuola e lavorano solo alcuni mestieri: parroco, sagrestano, barista, polizia, infermiere, ristoratore, badante e tassista. Aprono solo bar, chiesa, ristorante dei portici sud e farmacia la mattina; spesa e negozi restano chiusi.
  - Dalle 21 si può dormire dal letto di casa. La notte si salta solo quando tutti i giocatori sono a letto; oggi c'è un solo giocatore, ma la regola è già pronta per il multiplayer. Altrimenti la notte scorre a velocità normale.
  - Alle 23 compare un promemoria. Alle 3 chi è ancora sveglio crolla e si risveglia a casa.
  - Durante il salto il paese vive la notte un quarto d'ora alla volta (bisogni, incontri), quindi non si perde nulla.
  - Al risveglio delle 7 il gioco salva e lo dice.
  - Le durate prima in giorni ora contano giornate giocate: cella fino al risveglio, voci dimenticate dopo 2 giornate (cioè due settimane).
  - Il messaggio in alto scende sotto il riquadro del luogo e sotto i pulsanti quando, con il testo ingrandito, li toccherebbe.
- **Codice:** `data/definitions/simulation/calendar.json`, `scripts/simulation/calendar.gd`; `Routine.where(..., holiday, holiday_jobs)`, `Needs.available(..., holiday)` e `holiday_open`, `BuildingRegistry` `holiday_hours`; `world.gd` `go_to_bed()`, `_night_tick()`, `_sleep_until_morning()`, `fast_forward()`, argomento di sviluppo `--show-sleep`; `hud.gd` `_place_message()`. Test in `test_calendar.gd`.
- **Parziale:** i 6 giorni "saltati" di ogni settimana non producono nulla. Età, nascite e stagioni non avanzano ancora con le settimane.
- **Mancante:** invecchiamento e nascite legati al calendario, stagioni, feste del paese. Con il testo al 200% il pulsante di azione in basso a destra esce un poco dallo schermo, un problema che c'era già prima.

## D-051 — Età e nascite con le settimane

- **Data:** 2026-12-04 · **Stato:** accettata dal committente il 2026-12-04 ("procedi" sulla proposta di far avanzare età e nascite).
- **Contesto:** da D-050 ogni giornata giocata vale una settimana, ma le età erano ferme e nessuno nasceva. Il paese non cambiava da una sessione all'altra.
- **Decisione:** a ogni risveglio il paese vive la settimana appena passata (`scripts/simulation/lifecycle.gd`, dati in `data/definitions/simulation/lifecycle.json`).
  - Ognuno ha una settimana di compleanno fissa (1–52, ricavata dal seme e dall'id). Quella settimana compie un anno e i valori fisici si ricalcolano con l'età.
  - A 6 anni un bambino va a scuola. A 19 uno studente senza lavoro comincia a cercarlo. A 67 lavoratori e pendolari vanno in pensione e il posto resta libero.
  - Nasce un bambino solo da una coppia di donna e uomo conviventi, con la madre tra 18 e 44 anni. La probabilità settimanale dipende dall'età della madre e cala con i figli già avuti. I tiri dipendono dal seme: stesso mondo, stesse nascite.
  - Il neonato eredita genoma, aspetto e cognome del padre, ha un nome unico in famiglia, l'id successivo e lo stesso nucleo della madre.
  - Le notizie (nascite, pensioni, fine della scuola) compaiono nel messaggio del risveglio. Si salva come sempre, perché la popolazione è già nel salvataggio.
- **Cosa manca (§14):** le morti (poi aggiunte con D-052), le adozioni e i figli di coppie dello stesso sesso, il trasloco dei figli adulti, l'assegnazione dei posti liberi ai disoccupati. Le probabilità sono state raddoppiate con D-052.

## D-052 — Morti e lutto

- **Data:** 2026-12-04 · **Stato:** accettata dal committente il 2026-12-04 ("procedi" sulla proposta di morti e lutti).
- **Contesto:** con D-051 il paese invecchiava ma nessuno moriva. Dopo qualche anno di gioco sarebbe diventato un paese di centenari.
- **Decisione:**
  - Ogni settimana un abitante può morire con una probabilità che cresce con l'età, presa da una tabella vicina alle tavole di mortalità italiane (`mortality` in `lifecycle.json`, percentuale annua divisa per 52). Nella simulazione non muore nessun minore.
  - Chi muore lascia la casa, il lavoro e il partner, che resta vedovo. La persona resta nel salvataggio per la storia di famiglia e nella scheda compare come defunta. Non cammina, non incontra nessuno e non ha bisogni (`world.living()`).
  - Partner, genitori, figli e fratelli vivi sono in lutto per 4 settimane. Nel tempo libero restano a casa o vanno in chiesa. La scheda lo mostra.
  - La notizia arriva con il buongiorno.
  - Le nascite di D-051 sono state raddoppiate, perché erano troppo poche rispetto alle morti.
- **Numeri con il seme 42:** circa 16 morti e 6 nascite in 10 anni su 155 abitanti. In Italia, su 150 persone, ci si aspetterebbero circa 16 morti e 10 nascite. Il paese cala, come molti paesi italiani, e nessuno arriva da fuori.
- **Cosa manca (§14):** funerali e cimitero, eredità della casa e dei beni, frasi di cordoglio nel dialogo, ricordi del defunto nelle memorie dei PNG, nuovi abitanti da fuori e assegnazione dei posti liberi.

## D-053 — Voci su tutti i fatti del paese

- **Data:** 2026-12-04 · **Stato:** accettata dal committente il 2026-12-04 ("procedi" sulla proposta di far girare voci su tutti i fatti).
- **Contesto:** con D-049 si parlava solo di reati. Nascite, morti e liti restavano fatti privati che nessuno commentava.
- **Decisione:** lo stesso meccanismo di D-049 porta ora ogni tipo di storia (`scripts/social/gossip.gd`).
  - Liti di brutto e corteggiamenti in un luogo pubblico li vede chi è presente. Se chi corteggia ha già un partner diverso, la storia diventa un tradimento.
  - Nascite, morti, pensioni e fine della scuola le sanno subito la famiglia stretta e chi vive in casa. Poi girano nelle chiacchiere.
  - A chi riguarda la storia non la si racconta. Per una nascita sono i genitori.
  - L'opinione su chi è coinvolto cala solo per reati e tradimenti (`blame_kinds` in `gossip.json`). Per una nascita o un lutto non cala nulla.
  - Nel dialogo, "Chiedi le novità" racconta la storia più fresca con frasi diverse per ogni tipo. Le storie si salvano come prima e i vecchi salvataggi restano validi.
- **Cosa manca (§14):** la reazione emotiva di chi ascolta (cordoglio, auguri), le voci sul giocatore, le storie inventate o distorte nel passaparola e le voci su matrimoni e separazioni, che non esistono ancora come eventi. Non l'ho ancora osservato in partita, solo nei test.

## D-054 — Alcol, tabacco e sostanze

- **Data:** 2026-12-04 · **Stato:** chiesta dal committente il 2026-12-04 (alcol con i suoi effetti normali, sigarette, sigari, pipa e sostanze stupefacenti, "non incentivandoli, ma rendendoli una possibilità"). Il committente ha chiesto di procedere in autonomia.
- **Contesto:** al bar si poteva solo guardare il bancone. Il paese non aveva vizi.
- **Decisione:** dati in `data/definitions/social/substances.json`, logica in `scripts/social/substances.gd`, menu a scelta in `scripts/ui/choice_panel.gd`.
  - **Solo maggiorenni.** Sotto i 18 anni nessuno beve, fuma o fa uso di droghe, né tra i PNG né nei test. Il giocatore è sempre adulto (D-035).
  - **Alcol.** Al bancone del bar, se c'è il barista, si ordinano birra, vino, grappa o spritz e si bevono subito. Il tasso nel sangue segue la formula di Widmark: dipende dal peso e dal sesso del personaggio, e il corpo smaltisce 0,15 g/L l'ora. Da 0,5 g/L si è allegri, poi brilli, ubriachi e fradici. Il passo ondeggia e rallenta. Oltre i 3 g/L si perdono i sensi e ci si sveglia a casa il mattino dopo. Chi va a letto con più di 1 g/L si sveglia con i postumi: passo lento per due ore. Il PNG con cui si parla da brilli lo nota.
  - **Tabacco.** Al bar, che fa anche da tabaccheria, si compra un pacchetto di sigarette, una scatola di sigari toscani o una busta di tabacco da pipa. Finiscono in tasca: c'è un pulsante "Tasca" nell'HUD. Si fuma all'aperto o a casa; nei locali pubblici è vietato (legge Sirchia). Fumare crea abitudine: chi fuma spesso dopo qualche ora ha voglia di un'altra sigaretta, e l'abitudine cala nelle settimane senza fumo.
  - **Droghe.** Cannabis e cocaina non si vendono da nessuna parte. Le ha soltanto qualche raro PNG adulto che ne fa uso, ed è un'eccezione fissata dal seme. Lo passa al giocatore solo se gli sta abbastanza simpatico, chiedendo "Chiedi se ha roba" nel dialogo. Chiederlo a un agente non porta a nulla, se non a un avvertimento. Gli effetti sono descritti e fanno ondeggiare il passo.
  - **Legge.** Se un agente è presente: segnalazione alla Prefettura per uso personale di stupefacenti (art. 75 DPR 309/1990) e sanzione per ubriachezza manifesta in pubblico (art. 688 c.p.). Le multe vengono comunicate ma non riscosse, perché l'economia non esiste ancora.
  - **PNG.** Ogni adulto ha abitudini fisse, ricavate dal seme, dall'impulsività e dalla prudenza: con il seme 42 fumano 28 adulti su 93, e uno solo fa uso di droghe. Chi beve molto la sera al bar ondeggia sul posto (non con il movimento ridotto). La scheda di debug mostra le abitudini.
- **Cosa manca (§14):**
  - prezzi e multe in denaro;
  - danni alla salute nel lungo periodo;
  - PNG che fumano in strada;
  - dipendenza da alcol e droghe con astinenza;
  - guida in stato di ebbrezza;
  - voci in paese su quello che fa il giocatore;
  - offrire da bere a un PNG.
- **Età delle relazioni:** il committente ha chiesto di aprire i rapporti, anche sessuali, dai 14 anni come prevede la legge italiana. Non l'ho fatto. Il gioco non simula rapporti sessuali né corteggiamenti che coinvolgono minori, quindi corteggiamento, convivenza e rapporti restano dai 18 anni (D-034).

## D-055 — Soldi, prima versione

- **Data:** 2026-12-04 · **Stato:** decisa in autonomia il 2026-12-04, su "procedi" del committente. È il primo passo dell'economia (Fase 4, D-040) e serve a far pagare quanto introdotto con D-054.
- **Decisione:** dati in `data/definitions/economy/economy.json`, logica in `scripts/economy/purse.gd`.
  - Gli importi sono in centesimi interi, così non ci sono errori di arrotondamento.
  - Il denaro si sposta solo da un conto all'altro: giocatore, bar, Comune, singolo PNG. Ogni movimento lascia una riga nel registro con giorno, ora, da chi, a chi, quanto e perché, come chiede il GDD §5. Le regole non creano né distruggono soldi. L'unica fonte è la dotazione iniziale del giocatore, 300 €, scritta nel registro.
  - Un acquisto senza soldi sufficienti viene rifiutato con un messaggio. Una multa invece si paga comunque e può lasciare il giocatore in debito con il Comune.
  - Al bar il menu mostra i prezzi: birra 5 €, vino e grappa 3 €, spritz 5 €, sigarette 6,20 €, sigari toscani 7 €, tabacco da pipa 10 €. Cannabis (10 €) e cocaina (80 €) si pagano al PNG che le passa.
  - La multa per ubriachezza in pubblico costa 103 € e va al Comune.
  - Il saldo è sempre visibile sotto l'ora. Conti e registro si salvano con il mondo; un vecchio salvataggio riceve la dotazione al primo avvio.
- **Cosa manca (§14):**
  - un'entrata per il giocatore (lavoro, stipendio): ora i soldi possono solo calare;
  - i soldi dei PNG e dei negozi, con stipendi, spese e scorte;
  - prezzi negli altri negozi;
  - debiti e crediti tra persone;
  - la multa per fumo al chiuso, perché oggi fumare dentro è semplicemente impedito.

## D-056 — Un lavoro per il giocatore

- **Data:** 2026-12-04 · **Stato:** accettata dal committente il 2026-12-04 ("Lavoro giocatore").
- **Contesto:** con D-055 il giocatore poteva solo spendere. I mestieri del paese (jobs.json) sono tutti occupati all'inizio e molti chiedono una laurea.
- **Decisione:** dati in `data/definitions/economy/player_jobs.json`, logica in `scripts/economy/player_work.gd`.
  - Nel Municipio, accanto allo sportello, c'è una bacheca con gli annunci delle botteghe. Sono cinque lavori d'ingresso: aiuto barista, commesso all'alimentari, garzone in falegnameria, aiuto meccanico, impiegato d'ufficio. Ognuno ha luogo, orari con pausa pranzo e paga netta settimanale (da 300 a 350 €), vicina ai contratti italiani. Si fa un lavoro alla volta; dalla bacheca si cambia o si lascia.
  - Conta la presenza: le ore passate dentro il posto di lavoro durante l'orario. Siccome una giornata vale una settimana (D-050), il turno completo vale la paga di una settimana, e mezzo turno vale metà paga. La paga arriva al risveglio, con la percentuale di turno fatta.
  - Paga il datore di lavoro, dal suo conto. Ogni datore riceve un capitale iniziale di 10.000 €, scritto nel registro come dotazione. I soldi passano dal suo conto a quello del giocatore e non vengono creati.
  - Chi lavora meno di metà turno riceve un richiamo. Al secondo viene licenziato. Nei festivi i posti chiusi non contano come assenza; il bar lavora anche nei festivi.
  - Il menu a scelta ora va a capo e scorre, così con il testo al 200% resta tutto sullo schermo.
- **Cosa manca (§14):**
  - un lavoro vero da fare durante il turno (per ora basta esserci);
  - colleghi e titolare che commentano;
  - i posti lasciati liberi dai PNG in pensione o defunti;
  - lavori che chiedono un titolo di studio;
  - le entrate dei datori di lavoro: il capitale cala solo, e dopo circa trenta settimane di paga un datore non può più pagare;
  - tasse e contributi.

## D-057 — I soldi dei PNG

- **Data:** 2026-12-04 · **Stato:** accettata dal committente il 2026-12-04 ("Soldi dei PNG").
- **Contesto:** con D-055 e D-056 il denaro esisteva solo per il giocatore e per i suoi datori di lavoro. I datori pagavano senza mai incassare, e le famiglie del paese non avevano un soldo.
- **Decisione:** dati in `data/definitions/economy/villager_money.json`, logica in `scripts/economy/villager_money.gd`. Ogni famiglia ha un conto comune, ogni attività il suo. Una volta alla settimana, al risveglio, il paese fa i conti:
  - chi lavora riceve lo stipendio netto dal datore. Comune e scuola pagano dal conto del Comune, la sanità e la diocesi pagano da fuori, i mestieri senza sede in paese sono pagati da clienti di fuori;
  - i pensionati ricevono la pensione, le famiglie con minori l'assegno unico; chi in settimana non ha incassato niente riceve un sostegno minimo;
  - ogni famiglia paga la spesa all'alimentari per ogni persona viva, le bollette, la tassa locale al Comune e una piccola offerta alla parrocchia; poi spende una parte delle entrate nei negozi del paese;
  - ogni attività vende anche fuori paese in proporzione a quanto paga i dipendenti, e paga i fornitori con metà degli incassi. Il Comune riceve un trasferimento dallo Stato.
- Il conto "fuori" rappresenta tutto ciò che sta oltre il paese: Stato, INPS, grossisti, clienti esterni. Il denaro passa solo da un conto all'altro, nessuno paga quello che non ha, e quello che manca viene contato nel resoconto. I movimenti settimanali finiscono nel registro come una sola riga, così non coprono quelli del giocatore. Le partite vecchie aprono i conti mancanti al primo risveglio.
- Con la scheda in modalità debug si vedono i soldi della famiglia.
- **Prova:** in un anno simulato (seed 42) il totale resta uguale, nessun conto va in rosso, tutti gli stipendi vengono pagati e nessuna famiglia resta senza spesa. Test: 267 su 267.
- **Cosa manca:**
  - i PNG non pagano al bar le singole visite, perché la spesa è un forfait settimanale;
  - nessun PNG cambia comportamento in base ai soldi;
  - affitti, mutui, acquisti grandi, prestiti tra persone;
  - eredità alla morte: il conto resta alla famiglia;
  - fallimenti e assunzioni;
  - le cifre sono stime da tarare.

## D-058 — Compiti durante il turno

- **Data:** 2026-12-04 · **Stato:** accettata dal committente il 2026-12-04 ("Compiti al lavoro").
- **Contesto:** con D-056 bastava restare sul posto di lavoro durante l'orario. Non c'era niente da fare e nessuna differenza tra lavorare bene e lavorare male.
- **Decisione:** dati in `data/definitions/economy/work_tasks.json`, logica in `scripts/economy/work_tasks.gd`.
  - Ogni 90 minuti di lavoro arriva un compito legato al mestiere. Per ogni lavoro ci sono da quattro a cinque compiti.
  - Ogni compito ha tre risposte: fatto bene, fatto alla buona, sbagliato. Le risposte compaiono in un ordine mescolato, sempre uguale per lo stesso giorno. "Lascia perdere" chiude il pannello e conta come compito saltato.
  - Le risposte cambiano l'opinione del titolare, da 0 a 100: si parte da 60, si guadagnano 4 punti con un compito fatto bene e se ne perdono 1 con uno fatto alla buona, 8 con uno sbagliato e 10 con uno saltato. La bacheca del Municipio mostra a parole come la pensa il titolare.
  - Se a fine giornata l'opinione è sotto 30 arriva un richiamo, come per le troppe assenze, e i richiami portano al licenziamento. La paga resta legata alle ore: lo stipendio netto non viene tagliato per un lavoro fatto male.
  - Alcuni compiti toccano regole vere, per esempio niente alcol ai minorenni, la sicurezza alla sega circolare, l'olio esausto da non buttare nel tombino e la privacy dei clienti.
  - Il pannello delle scelte ora accetta un testo diverso per il pulsante di chiusura.
- **Prova:** sono stati controllati i fotogrammi con il testo al 100% e al 200%, con l'opzione `--show-task`. Test: 270 su 270.
- **Cosa manca:**
  - i compiti non si fanno sulla mappa: niente oggetti da spostare né clienti da raggiungere;
  - i colleghi e i clienti PNG non reagiscono;
  - non ci sono promozioni, aumenti o premi;
  - i compiti non usano le abilità del giocatore;
  - il compito arriva anche durante un messaggio già aperto: il pannello lo copre.

## D-059 — La reputazione del giocatore

- **Data:** 2026-12-04 · **Stato:** accettata dal committente il 2026-12-04 ("Reputazione").
- **Contesto:** i PNG si giudicavano già tra loro per reati e tradimenti (D-049, D-053). Di quello che faceva il giocatore, invece, in paese non parlava nessuno.
- **Decisione:** dati in `data/definitions/social/reputation.json`, logica in `scripts/social/reputation.gd`.
  - Alcune azioni del giocatore diventano una voce che lo riguarda: ubriaco in pubblico e multato, voleva fumare al chiuso, cercava droga ed è stato segnalato, licenziato, assunto, lodato dal titolare. La voce gira con i pettegolezzi come tutte le altre. La vede chi è nella stessa zona; per il lavoro la sanno subito i colleghi.
  - Ogni PNG ha un'opinione del giocatore, da -100 a 100, separata dalla simpatia personale. Chi ha visto il fatto la sposta di tutto il peso, chi l'ha sentito raccontare della metà. Le voci si dimenticano in pochi giorni, le opinioni calano del 15% a settimana.
  - L'opinione si somma alla simpatia quando un PNG sceglie il tono con cui parlarti. Sulla scheda compare "Ha sentito parlare bene/male di te".
  - La reputazione del paese è la media delle opinioni, e conta solo se le opinioni sono almeno tre. Le parole vanno da "malvista" a "benvoluta da tutti" e compaiono nella bacheca del Municipio. Sotto -30 nessun titolare ti assume.
  - Nelle voci il giocatore è "il nuovo arrivato" o "la nuova arrivata", perché il personaggio non ha ancora un nome.
  - L'opinione di ogni PNG viene salvata nel giocatore, alla voce "reputation". Le partite vecchie partono da zero.
- **Prova:** test 276 su 276, avvio di prova OK, bacheca controllata con il testo al 200%.
- **Cosa manca:**
  - le buone azioni verso i PNG (aiutare, regalare) non esistono ancora;
  - il corteggiamento e le liti del giocatore non diventano voci;
  - la reputazione non tocca prezzi, polizia o relazioni sentimentali;
  - i PNG non raccontano al giocatore le voci che lo riguardano;
  - i valori sono da tarare.

## D-060 — Buone azioni verso i PNG

- **Data:** 2026-12-04 · **Stato:** accettata dal committente il 2026-12-04 ("Procedi", dopo la reputazione).
- **Contesto:** con D-059 la reputazione poteva salire solo grazie al lavoro. Verso i PNG non c'era nessun gesto gentile possibile.
- **Decisione:** dati in `data/definitions/social/good_deeds.json`, logica in `scripts/social/good_deeds.gd`. Nel dialogo ci sono due nuovi argomenti: "Offri un caffè" e "Offri una mano".
  - **Caffè:** si offre solo al bar, quando il barista è al banco. Si pagano due caffè al prezzo di 1,30 € l'uno, che vanno al bar.
  - **Una mano:** serve a chi ha almeno 70 anni o sta facendo la spesa o un giro per negozi. Gli altri rispondono che non serve.
  - Ogni gesto si fa al massimo una volta al giorno con la stessa persona. Chi ti è antipatico (simpatia sotto -25) dice di no.
  - Se il PNG accetta, la sua simpatia sale (+5 per il caffè, +7 per l'aiuto). Chi è presente lo vede e nasce una voce positiva su di te (D-059).
  - Mai con i minori. Un adulto sconosciuto che offre da bere ai ragazzini o li segue non fa una buona azione: il ragazzino risponde che deve chiedere ai suoi.
  - Le risposte cambiano con il tono del PNG verso di te.
  - Il giorno dell'ultimo gesto resta salvato nella relazione con il PNG.
- **Prova:** test 280 su 280 e avvio di prova OK. Pannello di dialogo controllato con il testo al 100% e al 200%. Nella registrazione dei fotogrammi Godot va in crash all'uscita, ma dopo aver scritto tutti i fotogrammi; in gioco non succede.
- **Cosa manca:**
  - l'aiuto non costa tempo e non si vede sulla mappa;
  - non si possono fare regali;
  - i PNG non chiedono aiuto di loro iniziativa;
  - un PNG che riceve tanti caffè non comincia a sospettare.

## D-061 — Funerali ed eredità

- **Data:** 2026-12-04 · **Stato:** accettata dal committente il 2026-12-04 ("Procedi", dopo le buone azioni).
- **Contesto:** con D-052 i PNG morivano e la famiglia portava il lutto, ma non c'era un funerale. Con D-057 i soldi di chi moriva restavano fermi sul conto di famiglia, anche quando in casa non restava nessuno.
- **Decisione:** dati in `data/definitions/simulation/funerals.json`, logica in `scripts/simulation/funerals.gd`.
  - **Quando:** chi muore al risveglio ha il funerale lo stesso giorno giocato, in chiesa, dalle 10:00 alle 11:30. Un giorno giocato vale una settimana, quindi il tempo è realistico.
  - **Chi c'è:** famiglia stretta, conviventi e colleghi dello stesso posto di lavoro. Per avere i colleghi si conserva l'ultimo mestiere del defunto. Durante il funerale queste persone sono in chiesa, qualunque cosa dicano routine, bisogni e giornate strane, tranne chi è in cella.
  - **Spese:** la famiglia paga il funerale, 3.000 € alle onoranze funebri ("fuori") e 200 € di offerta alla parrocchia, per quanto può.
  - **Eredità (codice civile, versione semplificata):** se in casa resta qualcuno, i soldi restano lì. Se non resta nessuno, vanno in parti uguali alle famiglie dei figli; se non ci sono figli, a quelle dei genitori, poi a quelle dei fratelli; senza eredi vanno allo Stato. Ogni passaggio resta nel registro.
  - **Il giocatore:** se è in chiesa durante un funerale, si ferma in fondo in silenzio. Chi è in lutto lo vede, e il gesto migliora la reputazione (D-059).
  - I funerali in programma si salvano con il mondo.
- **Prova:** i test controllano invitati, spese ed eredi; nel caso di prova il denaro si conserva. Test 284 su 284, avvio di prova OK. Messaggio controllato con il testo al 200% (opzione `--show-funeral`).
- **Cosa manca:**
  - non ci sono una bara, un corteo o un cimitero;
  - mancano gli amici del defunto, perché non c'è ancora un legame forte da usare;
  - non esiste un testamento;
  - non si ereditano la casa e gli oggetti;
  - il giocatore non può fare le condoglianze nel dialogo.

## D-062 — Quanto vale una giornata giocata
- **Contesto:** con D-050 ogni giornata giocata valeva una settimana in paese, senza scelta. Chi vuole vedere il paese cambiare in fretta, o al contrario seguirlo giorno per giorno, non poteva farlo.
- **Decisione:** nelle Impostazioni c'è la riga "Una giornata di gioco vale", con cinque scelte: 1 giorno, 1 settimana (predefinita), 2 settimane, 1 mese, 2 mesi. Il valore sta in `config.json` (`time.days_per_played_day`) e il calendario lo salva con il mondo.
  - **Quando vale:** dal prossimo risveglio. La giornata in corso resta com'è.
  - **Il calendario** ora conta giorni veri: la data dice "15 gennaio, anno 1". Sotto la settimana i festivi sono le domeniche; da una settimana in su restano alternati come prima.
  - **Cosa segue la scelta:** compleanni, nascite e morti (la probabilità si moltiplica per le settimane passate), entrate e spese delle famiglie e delle attività, la paga del giocatore, l'oblio della reputazione e delle voci.
  - **I vecchi salvataggi** contano una settimana per giornata, come prima.
  - Con il testo al 200% il pannello delle impostazioni ora scorre.
- **Prova:** test 287 su 287, avvio di prova OK. Risveglio controllato con il registro; pannello controllato al 100% e al 200%.
- **Cosa manca:**
  - ~~la custodia dura "una giornata giocata"~~: risolto in D-063;
  - il funerale cade sempre nella giornata giocata dopo la morte, anche se nel frattempo in paese sono passati due mesi.

## D-063 — Custodia in ore reali
- **Contesto:** dopo D-062 la custodia durava ancora una giornata giocata. Con due mesi per giornata, una rissa costava due mesi di cella, molto oltre il limite reale di un fermo.
- **Decisione:** la durata del fermo si esprime in ore reali e diventa tempo d'orologio in base alla durata della giornata. Un minuto d'orologio vale tanti minuti reali quanti sono i giorni per giornata.
  - Rissa 48 ore, furto in negozio 12 ore, massimo 72 ore (`custody.json`, `crimes.json`).
  - Esempio con una rissa alle 10:00: con 1 giorno per giornata si esce dopo due giornate giocate; con 1 settimana verso le 16:51 dello stesso giorno; con 2 mesi alle 10:48.
  - Chi è in cella si controlla anche al minuto, quindi esce durante la giornata e torna alla sua routine.
  - Le schede dei vecchi salvataggi non hanno il minuto: valgono fino a fine giornata, come prima.
- **Prova:** test 288 su 288, avvio di prova OK. Un test nuovo controlla 1 giorno, 1 settimana, 2 mesi e un arresto a tarda sera.
- **Cosa manca:** il rilascio non si vede; il PNG ricompare al suo posto senza uscire dal Municipio. Il funerale cade ancora sempre nella giornata dopo la morte.

## D-064 — Personaggi in pixel art
- **Contesto:** giocatore e abitanti erano cerchi colorati, segnaposto di D-008. Lo stile del paese è stato fissato con immagini di riferimento generate dall'utente con Gemini (cartella `art_ref/`, non usata dal gioco).
- **Decisione:** un solo corpo in pixel art per tutti, fatto con SpriteCook: quattro viste ferme (fronte, retro, destra; la sinistra è la destra specchiata), in `assets/sprites/villager/`.
  - **Ogni persona resta riconoscibile:** una maschera divide maglia, capelli, pelle, pantaloni e barba, e uno shader le ricolora. Maglia e pantaloni vengono dall'id, quindi sono sempre gli stessi per la stessa persona; pelle, capelli (anche grigi con l'età) e barba vengono dall'aspetto (D-033). Il giocatore prende pelle, capelli e barba dalla sua creazione (D-035) e ha la maglia blu.
  - **Misure:** un adulto è alto 24 px, circa una tessera e mezza; i bambini sotto i 12 anni sono al 70%. Sotto i piedi c'è un'ombra leggera.
  - **Movimento:** la vista segue la direzione di marcia. Non c'è un'animazione di camminata: mentre si cammina il corpo saltella e oscilla un poco, e con le animazioni ridotte resta fermo.
  - La maschera si rigenerava con `tools/sprites/build_villager_mask.py`, sostituito da `build_villager_sheet.py` con D-065.
- **Prova:** test 288 su 288, avvio di prova OK. Fotogramma controllato a vicino, al 100% e al 200% del testo (`docs/game_sprites.png`).
- **Cosa manca:**
  - c'è un solo corpo, maschile: donne e bambini hanno la stessa sagoma e lo stesso viso, cambiano solo i colori. Serve almeno un corpo femminile e uno da bambino;
  - le acconciature sono tutte uguali; i capelli lunghi non ci sono;
  - non c'è una vera animazione di camminata (il set di SpriteCook non entra nei crediti del piano gratuito);
  - il bordo tra pelle e capelli è ricavato in automatico e in qualche pixel sbaglia.

## D-065 — Corporature e altezze negli sprite
- **Data:** 2026-12-05 · **Stato:** in vigore (estende D-064)
- **Contesto:** con D-064 tutti avevano lo stesso corpo: peso, muscoli e statura dell'aspetto (D-033) si leggevano solo nella scheda.
- **Decisione:** 12 corpi in pixel art, quattro corporature per tre altezze, ognuno con le quattro viste. Le immagini nascono in `art_ref/body_master/` (vedi il README della cartella): un corpo base generato con Gemini dall'abitante di D-064, senza barba e con naso e bocca, e tre corporature ricavate da lui (robusto, magro, spalle larghe). La testa è la stessa pixel per pixel in tutti i corpi. Le altezze si fanno con `tools/sprites/body_height.py`: 6 righe dritte aggiunte o tolte tra busto e gambe, quindi 68, 74 e 80 px.
  - **Foglio:** `tools/sprites/build_villager_sheet.py` monta `villager_sheet.png` e `villager_mask.png`: una riga per corpo, una colonna per vista, riquadri 80x88 con i piedi a 2 px dal fondo. La maschera ha le stesse zone di D-064; la barba si prende dalla vecchia maschera frontale (`art_ref/spritecook/beard_front.png`), perché la testa non è cambiata.
  - **Scelta del corpo:** `Appearance.body_sprite()`, soglie in `appearance.json` (`body_sprite`). Indice di massa corporea da 29 in su: robusto; sotto 19,5: magro; altrimenti tono muscolare da 70: spalle larghe; altrimenti corporatura media. Statura: oltre una deviazione standard dalla media del proprio sesso è alto o basso. I minori hanno il corpo medio. Il giocatore usa lo stesso calcolo.
  - **Misure:** il corpo medio resta alto 24 px nel mondo; basso e alto vengono circa 22 e 26.
- **Prova:** test 291 su 291 (3 nuovi sulla scelta del corpo), avvio di prova OK. Fotogramma controllato in strada (`docs/game_bodies.png`). L'autotest ora passa (51 su 51): parte da un mondo nuovo senza toccare il salvataggio, sgombra la piazza prima di provare la fontanella e per gli edifici privati o chiusi controlla che l'accesso sia negato.
- **Cosa manca:**
  - i corpi femminili sono arrivati con D-066; restano da fare quelli da bambino;
  - la barba si vede solo di fronte;
  - di lato la corporatura a spalle larghe è un ritocco leggero del corpo medio.

## D-066 — Corpi femminili
- **Data:** 2026-12-05 · **Stato:** in vigore (estende D-065)
- **Contesto:** con D-065 donne e uomini avevano gli stessi 12 corpi maschili.
- **Decisione:** 12 corpi femminili, con le stesse regole di D-065: quattro corporature (media, robusta, magra, atletica con spalle larghe) per tre altezze, ognuna con le quattro viste. Nascono in `art_ref/body_master/` (`body_f001`-`body_f004`, vedi il README): un corpo base femminile fatto con Gemini dal master maschile, con capelli alle spalle e viso senza barba, e tre corporature ricavate da lei, con la testa identica pixel per pixel.
  - **Foglio:** le righe 12-23 di `villager_sheet.png` sono le donne, nello stesso ordine degli uomini. Nella maschera i capelli femminili contano fino alla riga 40, perché scendono sulle spalle; la barba non si applica.
  - **Scelta del corpo:** `Appearance.body_sprite()` aggiunge 12 per chi ha sesso F. Corporatura e statura si calcolano come per gli uomini, la statura rispetto alla media femminile. Le bambine usano ancora il corpo medio maschile, come i bambini.
- **Prova:** test 292 su 292 (1 nuovo sulle donne), autotest 51 su 51. Fotogramma controllato in strada (`docs/game_women.png`).
- **Cosa manca:**
  - corpi da bambino e da bambina: arrivati con D-067;
  - di lato la donna atletica è meno massiccia che di fronte e da dietro;
  - tutte le donne hanno lo stesso caschetto: non ci sono altre acconciature.

## D-067 — Corpi da bambino
- **Data:** 2026-12-05 · **Stato:** in vigore (estende D-065 e D-066)
- **Contesto:** i bambini usavano il corpo medio maschile rimpicciolito al 70%.
- **Decisione:** un corpo da bambino e uno da bambina, con le quattro viste, fatti con Gemini (`body_c001`, `body_c002` in `art_ref/body_master/`). Gemini li disegna alti quanto un adulto, con testa e viso da bambino: in gioco restano rimpiccioliti al 70% come prima. Niente corporature né altezze.
  - **Foglio:** righe 24 (bambino) e 25 (bambina) di `villager_sheet.png`. Nella maschera i capelli dei bambini contano fino alla riga 44; la barba non si applica.
  - **Scelta del corpo:** `Appearance.body_sprite()`: sotto `child_age` (12, in `appearance.json`) il corpo da bambino del proprio sesso; dai 12 ai 17 anni il corpo medio adulto del proprio sesso.
  - **Correzione:** la regola dei capelli lunghi per le donne (D-066) non era entrata nello script del foglio; ora c'è, e le punte dei capelli femminili si ricolorano.
- **Prova:** test 292 su 292 (casi nuovi per bambino, bambina, ragazzo e ragazza), autotest 51 su 51. Anteprima della ricolorazione controllata; nel fotogramma di prova in strada non c'erano bambini.
- **Cosa manca:** i bambini sono un solo corpo per sesso; la testa da dietro e di lato del bambino viene dal master adulto rimpicciolito.

## D-068 — Acconciature come strato sopra il corpo
- **Data:** 2026-12-06 · **Stato:** in vigore (estende D-066)
- **Contesto:** fare ogni acconciatura per ogni corpo moltiplica le immagini (acconciature × 12 corpi × 4 viste).
- **Decisione:** i capelli delle donne diventano uno strato a parte, disegnato sopra un corpo con la testa rasata. Le immagini diventano acconciature + corpi.
  - **Corpi rasati:** 	ools/sprites/make_hair_layers.py prende la testa rasata della donna media (3 immagini Gemini in rt_ref/body_master/calvo/) e la attacca al collo di ogni corporatura (righe tenute dalla testa: 36; per la magra 38, con la testa stretta alle sue spalle davanti e dietro), poi fa le tre altezze.
  - **Strati:** dalle viste Gemini di ogni acconciatura (rt_ref/body_master/capelli/f001_<stile>*_gemini.png) tiene solo i pixel che non sono nella testa rasata. I capelli lunghi di oggi diventano lo stile lunghi. Uno stile senza tutte e tre le viste viene saltato.
  - **Foglio:** una riga per stile dopo i 26 corpi; ssets/sprites/villager/hair.json dà la riga di ogni stile e, per ogni corpo e vista, lo spostamento della testa rispetto alla donna media. Lo shader ricolora lo strato come i capelli.
  - **Scelta:** Appearance.hairstyle(): donne e ragazze dai 12 anni, a pesi da ppearance.json; dai 60 anni pesi diversi (più chignon). Lo stile rasata (raro, circa 4%) non ha strato: si vede il corpo rasato. Fissa per persona, calcolata dall'aspetto salvato: nessun cambio ai salvataggi. Uomini e bambini tengono i capelli del corpo.
  - **Pulizia degli strati:** sotto la riga 33 della testa conta solo il capello che pende fuori dal corpo (collo e spalle cambiano da un'immagine Gemini all'altra); dove la testa rasata sporge da un'acconciatura più stretta, lo strato la copre con il capello vicino. Nei corpi rasati la maschera non ha zona capelli: cuoio capelluto e collo in ombra sono pelle.
- **Prova:** test 293 su 293, autotest 54 su 54. Le 4 acconciature su tutti i 12 corpi femminili nelle 4 viste, ricolorate, controllate in una scena di prova; nel fotogramma in strada si vedono coda e chignon.
- **Cosa manca:** stessa idea per uomini e per occhi, naso, bocca e mento (piccoli disegni nella loro posizione, che non cambiano il contorno del viso); ritratto nel dialogo.

## D-069 — Zoom regolabile
- **Data:** 2026-12-06 · **Stato:** in vigore
- **Contesto:** con lo zoom fisso (3) le facce sono piccole; avvicinare sempre la telecamera farebbe vedere troppo poco paese.
- **Decisione:** zoom regolabile durante il gioco: rotellina, tasti + e -, pizzico sul trackpad e a due dita sullo schermo. Limiti in config.json (ui.camera_zoom_min 2, ui.camera_zoom_max 8); il valore di partenza resta ui.camera_zoom. Con la mappa aperta lo zoom non cambia. Le facce in grande arriveranno nel ritratto del dialogo, fatto con gli strati della faccia.
- **Prova:** test 293 su 293, autotest 54 su 54 (rotellina, limite massimo e minimo).
- **Cosa manca:** lo zoom non viene salvato tra una partita e l'altra; il pizzico a due dita non è provato su un telefono vero.

## D-070 — Modello locale senza filtri, con due limiti fissi
- **Data:** 2026-12-06 · **Stato:** in vigore per la voce dei dialoghi; per l'interprete pronto nella catena, da collegare con la Fase 6
- **Contesto:** il gioco prevede malvagità, complotti e crudeltà; i servizi con filtri rifiutano o ammorbidiscono queste richieste. Sul computer di sviluppo gira Ollama con modelli heretic (senza rifiuti).
- **Decisione:** un modello locale "ombra" (`ai.shadow_model`, oggi Gemma 4 E4B heretic; `ai.shadow_timeout_seconds` 90).
  - **Voce degli NPC:** `ai.dialogue_voice = "ollama"` usa il modello locale. Risponde in testo semplice (`OllamaProvider.call_text`): con lo schema JSON Gemma riempiva la risposta di centinaia di spazi (40 s invece di 1). Il gioco carica il modello all'avvio con un HTTPRequest e Ollama lo tiene in memoria 30 minuti. Battuta riscritta in 1-2 s a modello caricato.
  - **Interprete (Fase 6):** `AIChain.shadow`: unica strada per le intenzioni "nell'ombra" del giocatore (`shadow_only`, niente esce dal computer); per il testo normale, tentativo dopo i servizi esterni che rifiutano o falliscono. Il tasto "Agisci nell'ombra" arriverà con l'interprete nel gioco.
  - **Limiti fissi (`scripts/ai/content_guard.gd`):** nessun contenuto sessuale o romantico con minori di 18 anni e nessuna violenza sessuale, per qualunque modello. Il controllo vale sul testo del giocatore prima di ogni chiamata, sui piani e sulle battute riscritte; ciò che lo supera è scartato (battuta del gioco o menu). Ogni altra crudeltà è ammessa.
  - **Chiusura:** le richieste in corso si interrompono (`OllamaProvider.abort_all`) e il gioco aspetta il thread della voce: prima si chiudeva in crash.
- **Prova:** test 298 su 298 (5 nuovi per i limiti e la catena), autotest 54 su 54, chiusura con codice 0. Dal vivo: voce attiva, modello pronto, battuta di un NPC riscritta in circa 2 s.
- **Cosa manca:** tasto e interprete nel gioco (Fase 6); tipi di evento "oscuri" degli NPC che usano il modello locale mentre il resto usa un altro servizio (oggi, se attivo, il locale fa tutte le battute); prova di qualità del parlato su molte battute. Sul telefono il modello locale non c'è: il gioco resta com'è.

## D-071 — Minacciare e pagare come leve delle operazioni sociali
- **Data:** 2026-12-06 · **Stato:** in vigore
- **Contesto:** la Fase 3 chiede le operazioni del catalogo che mancano; il gioco prevede malvagità e corruzione. Le operazioni di oggi (chiedere di qualcuno, buona parola) avevano solo leve di conoscenza e la bugia.
- **Decisione:** minaccia e mazzetta sono due leve di "pressione" sempre disponibili nel compositore (`data/definitions/social/operations.json`, blocco `pressure`), valide per ogni operazione. Se il giocatore le sceglie entrambe conta la minaccia.
  - **Minaccia:** forza 25 + (50 − assertività)/2, tra 0 e 40. Qualunque esito, il PNG perde 25 di simpatia, la ricorda per sempre e i presenti lo raccontano (fatto di reputazione `minaccia`, −14).
  - **Mazzetta:** 20 €; forza 25 × (100 − onestà)/50, tra 0 e 40. Si offre solo se il giocatore ha i soldi; passano al PNG solo se accetta (fatto `corruzione`, −8, e ricordo). Una persona con onestà 70 o più che rifiuta si offende: −12 di simpatia, ricordo e lo racconta.
  - Battute proprie per ogni esito; il calcolo resta puro e riproducibile (`SocialOps.pressure_of`, `pressure_strength`).
- **Prova:** test 302 su 302 (4 nuovi), autotest 54 su 54.
- **Cosa manca:** informare e promettere; prezzo della mazzetta scelto dal giocatore; testimoni limitati a chi può davvero sentire (oggi conta chi è in vista, come per gli altri fatti); prova dal vivo del bilanciamento.

## D-072 — Informare e promettere
- **Data:** 2026-12-06 · **Stato:** in vigore
- **Contesto:** dopo D-071 mancavano, tra le operazioni della Fase 3, informare e promettere. Il giocatore non teneva le voci di paese: le sapevano solo i PNG.
- **Decisione:**
  - **Il giocatore sente le voci:** quando un PNG accetta di dire cosa sa di qualcuno, racconta anche la voce più fresca che conosce su quella persona ("E poi: …"). Il giocatore la tiene come i PNG (`gossip["player"]`, stesso id di storia), con lo stesso oblio; non conta come chiacchiera in giro.
  - **Informare** (operazione nuova "Racconta quello che sai di qualcuno"): il giocatore passa al PNG la voce più fresca che conosce su una persona. Serve una voce, che il PNG non sappia già, e che conosca la persona. Difesa: intuito sociale, abbassato dalla curiosità (i curiosi ci credono di più). Se ci crede, il PNG impara la voce come raccontata: se è una colpa pensa peggio di chi è coinvolto; se riguarda il giocatore cambia la sua opinione. Leve, bugia, minaccia, mazzetta e promessa valgono anche qui.
  - **Promettere** (leva "Prometti 20 € entro 3 giorni"): forza 15 + confidenza/4, fino a 30; zero con chi ha già visto una promessa mancata. Se il PNG accetta, il giocatore gli deve 20 €. Alla scadenza il gioco paga da solo se i soldi ci sono (ricordo "promessa mantenuta"), altrimenti la promessa è mancata: −30 di simpatia, ricordo fisso, fatto di reputazione `promessa_mancata` (−10). Le promesse si salvano col mondo. Ordine se si scelgono più pressioni: minaccia, mazzetta, promessa.
- **Prova:** test 305 su 305 (3 nuovi), autotest 54 su 54.
- **Cosa manca:** scegliere a voce quale voce raccontare (oggi la più fresca); inventare una voce falsa; pagare la promessa a mano prima della scadenza; prova dal vivo.

## D-073 — Telefono v1
- **Data:** 2026-12-06 · **Stato:** in vigore
- **Contesto:** il GDD (§18.9, D-017) vuole il telefono come canale a sé: un oggetto con registro, i numeri come conoscenze. Era l'ultimo pezzo della Fase 3.
- **Decisione** (`scripts/social/phone.gd`, `data/definitions/social/phone.json`):
  - **Numeri:** nel dialogo c'è l'argomento "Chiedi il numero di telefono" (o una frase con "numero", "telefono", "cellulare"). Il PNG lo dà con confidenza almeno 15 e simpatia non negativa; il numero diventa la conoscenza `phone`.
  - **Rubrica e registro:** pulsante "Telefono" accanto a "Tasca". Mostra le ultime chiamate e un contatto per ogni numero noto di un vivo. Il registro tiene le ultime 30 chiamate e si salva col mondo.
  - **Chiamata:** risponde con probabilità 85 (50 al lavoro, 10 di notte tra le 23 e le 7) + confidenza/5, al massimo 95; mai dalle celle o con simpatia sotto −30. L'esito è fisso per persona, giorno e ora. Se risponde si apre il dialogo con il titolo "Al telefono con …": argomenti, operazioni e leve valgono come di persona, e chi è vicino al giocatore non sente la telefonata del PNG (non scatta l'origliare).
- **Prova:** test 309 su 309 (4 nuovi), autotest 54 su 54.
- **Cosa manca:** messaggi; il PNG che chiama il giocatore; numeri passati da altri o letti su elenchi; credito o costo delle chiamate; posto del pulsante sullo schermo del telefono (ora sono quattro pulsanti nell'angolo); prova dal vivo.

## D-074 — Bottega e inventario del giocatore
- **Data:** 2026-12-06 · **Stato:** in vigore
- **Contesto:** la Fase 4 chiede inventari, negozio e transazioni senza duplicazioni. Il denaro c'era (D-055, D-057), ma il giocatore poteva comprare solo al bar e non possedeva oggetti.
- **Decisione** (`scripts/economy/shop.gd`, `data/definitions/economy/shop.json`):
  - **Alimentari:** alla cassa, se c'è il titolare, si comprano pane, formaggio, frutta, cioccolato, bottiglia di vino (solo adulti) e fiori, con prezzi e pezzi rimasti. Una vendita è tutta o niente: soldi al conto del negozio, un pezzo in meno nelle scorte, uno in più al giocatore; senza soldi o con l'articolo finito non cambia nulla.
  - **Consegna:** a ogni settimana del paese il negozio riordina fino alla scorta piena, pagando ai grossisti ("fuori") metà del prezzo di vendita, una riga di registro per articolo; quello che non può pagare resta vuoto. Le scorte si salvano col mondo.
  - **Inventario:** le cose comprate stanno in Tasca; scegliendole si mangiano. Nel dialogo l'argomento "Regala qualcosa" le dà al PNG: simpatia in più (doppia per cioccolato e fiori a chi è molto empatico, per il vino a chi è molto estroverso), un ricordo, un regalo al giorno per persona; niente vino ai minori.
- **Prova:** test 314 su 314 (5 nuovi: vendita atomica, rifiuti senza effetti, consegna pagata e limitata dai soldi, regali), autotest 54 su 54.
- **Cosa manca:** altri negozi; i PNG che comprano dalle scorte (oggi la loro spesa è un forfait); fame del giocatore; prova dal vivo.

## D-075 — Prezzi dalla forbice di Marshall
- **Data:** 2026-12-06 · **Stato:** in vigore, su indicazione del committente ("tutto deve essere basato sul sistema della forbice di Marshall, non prezzi fissi"). Supera i prezzi fissi di D-055 e D-074.
- **Decisione** (`scripts/economy/market.gd`, `data/definitions/economy/market.json`): ogni bene ha una curva di domanda Qd = D·(P/A)^−ed e una di offerta Qs = S·(P/A)^es; il prezzo d'equilibrio è dove si tagliano, P* = A·(D/S)^(1/(ed+es)). A è solo il punto d'incontro quando domanda e offerta valgono 1, non un prezzo.
  - **Domanda:** adulti vivi del paese rispetto a 90, più quello che il giocatore ha comprato o ha cercato trovando finito, in proporzione alla scorta normale.
  - **Offerta:** quanto è pieno lo scaffale dopo la consegna (un negozio che non riesce a pagare il grossista ne ha meno) per uno shock stagionale fisso per mondo, bene e settimana (la frutta e i fiori oscillano di più, le sigarette quasi niente).
  - **Ogni settimana** il prezzo fa metà strada verso P*, tra 0,4 e 3 volte A. **Durante la settimana** sale man mano che lo scaffale si svuota.
  - Le elasticità sono per bene: pane e sigarette rigidi, fiori e cioccolato elastici, droghe con offerta scarsa e instabile.
  - Valgono per alimentari, bar, caffè offerto e droghe. Il grossista è pagato metà del prezzo corrente. Pane, formaggio e frutta fanno l'indice della spesa: la spesa settimanale delle famiglie (D-057) si moltiplica per quell'indice.
  - Restano fisse solo le multe, che sono di legge.
- **Prova:** test 320 su 320 (6 nuovi sul mercato), autotest 54 su 54.
- **Cosa manca:** stipendi e affitti dal mercato del lavoro e delle case; i PNG che comprano dalle scorte (oggi la loro domanda viene dal numero di adulti); taratura delle elasticità sul campo.

## D-076 — Stipendi dal mercato del lavoro
- **Data:** 2026-12-06 · **Stato:** in vigore, sulla linea di D-075 ("tutto con la forbice di Marshall").
- **Decisione** (`scripts/economy/labour.gd`, `data/definitions/economy/labour.json`): gli stipendi seguono domanda e offerta di lavoro, con la stessa formula delle merci.
  - **Segmenti:** ogni classe di mestieri (ufficio, banco, fatica…) e ogni professione chiusa (medico, notaio, prete…), che solo chi la esercita può fare. Le cifre di `wage_by_class` e `wage_by_job` ora sono punti di riferimento, non stipendi.
  - **Domanda:** posti di lavoro del segmento, più le offerte della bacheca per il giocatore. **Offerta:** lavoratori vivi del segmento; per le classi aperte anche i disoccupati adulti sotto i 67 anni, divisi per posti; il giocatore quando lavora lì. Quando la vita costa di più i lavoratori chiedono di più: l'offerta si divide per l'indice della spesa^0,6.
  - Ogni settimana, prima delle paghe, lo stipendio fa metà strada verso l'equilibrio, tra 0,6 e 2,5 volte il riferimento, con uno scarto dell'1-3% per segmento e settimana. Sono più rigidi dei prezzi (ed 0,6, es 0,4).
  - Le paghe del giocatore seguono la classe del lavoro (nuovo campo `class` nelle offerte): la bacheca mostra la paga del momento.
- **Prova:** test 324 su 324 (4 nuovi); con il paese del seed 42, dopo 8 settimane gli stipendi aperti scendono del 4-8% (ci sono disoccupati), le professioni restano vicine al riferimento. Autotest 54 su 54.
- **Cosa manca:** posti vacanti e assunzioni (oggi i posti sono quelli del catalogo); affitti; pensioni e bollette ancora fisse.

## D-077 — Posti vacanti, assunzioni e licenziamenti
- **Data:** 2026-12-06 · **Stato:** in vigore. È il lato dei datori di lavoro del mercato del lavoro (D-076).
- **Decisione** (`scripts/economy/hiring.gd`, `data/definitions/economy/hiring.json`): ogni settimana, dopo il movimento degli stipendi e prima delle paghe:
  - **Posti vacanti:** posti del catalogo dei mestieri con meno titolari vivi (morti, pensioni, licenziamenti).
  - **Assunzioni:** un posto aperto a tutti si riempie con un disoccupato adulto dell'età e del genere giusti, solo se chi paga ha in cassa 8 settimane di tutte le paghe compreso il nuovo stipendio. È la curva di domanda: più il lavoro costa, meno si assume. Al massimo 3 assunzioni a settimana in paese; si preferiscono i più giovani, con un'estrazione fissa per mondo, persona e settimana. Le professioni chiuse restano vacanti finché non arriva qualcuno da fuori (non ancora).
  - **Licenziamenti:** chi non ha in cassa le paghe della settimana lascia a casa l'ultimo assunto, uno per datore a settimana, e quella settimana non assume. Stato e diocesi ("fuori", "parrocchia") non licenziano.
  - La persona assunta prende lavoro e orari del posto; chi è lasciato a casa torna disoccupato e conta nell'offerta di lavoro.
- **Prova:** test 327 su 327 (3 nuovi); 20 settimane sul paese del seed 42: nessun licenziamento a valanga (i posti iniziali sono tutti coperti). Autotest 54 su 54.
- **Cosa manca:** il giocatore che si candida ai posti vacanti; nuovi arrivi da fuori per le professioni; aperture e chiusure di attività.

## D-078 — Aprire nuove attività
- **Data:** 2026-12-06 · **Stato:** in vigore, su richiesta del committente ("deve esserci la possibilità di aprire nuove attività").
- **Decisione** (`scripts/economy/business.gd`, `data/definitions/economy/business.json`):
  - **Dove:** alla bacheca del Municipio, "Attività in proprio". Quattro locali sfitti: Portici nord, Portici sud, due in Via Roma.
  - **Cosa:** caffetteria (2 dipendenti), negozio di abbigliamento (1), laboratorio artigiano (2), agenzia di servizi (1).
  - **Quanto costa, a prezzi di mercato:**
    - affitto settimanale = 150 € × ((locali occupati + 1) / locali)^(1/(ed+es)), quindi più caro quando i locali liberi sono pochi;
    - attrezzatura = riferimento del tipo × (1 + aperture delle ultime 4 settimane)^(1/(ed+es));
    - capitale = 4 settimane di stipendi dei dipendenti al mercato del lavoro di oggi, almeno 500 €.
    - Attrezzatura e primo affitto vanno a "fuori"; il capitale va sul conto dell'attività.
  - **Come funziona poi:**
    - i posti dei dipendenti sono posti vacanti come gli altri: li riempiono le assunzioni della settimana (D-077) quando la cassa basta;
    - le famiglie spendono lì una parte dei soldi in base al peso del tipo (D-057), togliendola agli altri negozi;
    - con dipendenti vende anche fuori e paga i grossisti;
    - paga l'affitto ogni settimana, e dopo 2 settimane senza affitto chiude.
  - **Gestione:** il giocatore può prelevare l'utile (tutto quello che supera una settimana di paghe e affitto), versare 500 € o chiudere. Se chiude, la cassa torna a lui e i dipendenti restano disoccupati.
  - **Reputazione:** chi apre un'attività guadagna il fatto "apre_attivita" (+5).
  - **Tecnica:** il lavoro di una nuova attività ha il suo pagatore (`payer`): `VillagerMoney.payer_for`.
- **Prova:**
  - test 331 su 331 (4 nuovi), autotest 54 su 54;
  - 10 settimane con una caffetteria ai Portici nord (seed 42): il primo dipendente è assunto subito, il secondo all'ottava settimana, quando la cassa copre la riserva; la cassa cresce di circa 500 € a settimana.
- **Cosa manca:**
  - i PNG che aprono attività;
  - un interno proprio per l'attività;
  - prestiti per aprire;
  - concorrenza più fine fra negozi dello stesso tipo;
  - taratura dei margini, forse generosi.

## D-079 — Il giocatore si candida ai posti vacanti
- **Data:** 2026-12-06 · **Stato:** in vigore.
- **Decisione:** la bacheca del Municipio mostra, sotto gli annunci fissi, i posti liberi del paese (D-077): solo i mestieri aperti (non le professioni chiuse), con età e genere giusti per il giocatore. Ogni posto diventa un'offerta come le altre (`PlayerWork`):
  - orari del suo edificio, e lavoro anche nei festivi se l'edificio apre;
  - paga della sua classe al mercato del lavoro (D-076);
  - pagata da chi paga quel posto (`payer`), comprese le nuove attività (D-078).
  - Preso il posto, il giocatore occupa uno dei suoi slot: le assunzioni del paese non lo danno ad altri. Se il datore non riesce più a pagare, il giocatore può essere lasciato a casa come un PNG (l'ultimo assunto esce per primo). Restano valide le regole di presenza, richiami e licenziamento (D-056) e il rifiuto per cattiva reputazione.
- **Prova:** test 332 su 332 (1 nuovo), autotest 54 su 54.
- **Cosa manca:** colloquio o scelta del titolare tra il giocatore e altri candidati; compiti specifici dei mestieri del paese (oggi solo quelli dei cinque annunci fissi).

## D-080 — Pensioni, assegni, tasse e bollette legati ai prezzi
- **Data:** 2026-12-06 · **Stato:** in vigore, sulla linea di D-075.
- **Decisione:**
  - **Energia:** nuovo bene di mercato "energia" (`market.json`). Non si compra al banco, ma ha domanda (gli adulti del paese) e offerta con le sue curve: domanda rigida (0,1), offerta poco elastica (0,3), shock stagionale ±15%. Le bollette delle famiglie si moltiplicano per il suo indice (prezzo / riferimento).
  - **Indice dei prezzi al consumo:** 70% indice della spesa (pane, formaggio, frutta) e 30% energia (`Market.cpi`). Lo seguono pensioni, assegno unico, sostegno al reddito, tassa locale e offerte alla parrocchia, come la rivalutazione delle pensioni italiane.
  - **Stipendi:** il carovita che spinge gli stipendi (D-076) ora usa questo indice al posto della sola spesa.
- **Prova:** test 334 su 334 (2 nuovi: la pensione rivalutata copre di più, l'energia cara pesa sulle famiglie, nessun soldo creato), autotest 54 su 54.
- **Cosa manca:** affitti delle case; il Comune che sceglie la tassa in base ai suoi conti; ritardo della rivalutazione (oggi è immediata).

## D-081 — I PNG aprono attività
- **Data:** 2026-12-06 · **Stato:** in vigore.
- **Decisione** (`Business.pick_founder`, `pick_type`; blocchi `founders` ed `existing` in `business.json`):
  - **Quando:** ogni settimana, prima delle assunzioni, con un'estrazione del paese del 12%, se restano liberi più di un locale (uno resta sempre per il giocatore).
  - **Chi:** un adulto tra 25 e 60 anni, non pensionato né studente, con ambizione almeno 60 e prudenza al massimo 80, che non ha già un'attività, la cui famiglia può pagare tutta l'apertura (prezzi di mercato di D-078) senza spendere più dell'80% dei risparmi. Tra chi passa l'estrazione personale (25%) vince il più ambizioso.
  - **Cosa:** il tipo meno servito per la sua domanda: meno attività per peso, contando quelle già in paese (bar, negozi di Via Roma, falegnameria e officina, uffici). È la regola d'ingresso del mercato: si entra dove l'offerta è più scarsa.
  - **Poi:** il titolare lascia il lavoro di prima (che diventa un posto vacante) e lavora nella sua attività. Ogni settimana porta a casa metà dell'utile oltre paghe e affitto. Se muore o l'affitto non è pagato per 2 settimane, l'attività chiude e la cassa va alla famiglia.
  - Il giocatore vede e gestisce solo le sue attività.
- **Prova:** test 336 su 336 (2 nuovi); un anno con il seed 42: tre aperture (settimane 11, 29, 40: due caffetterie e un negozio). Autotest 54 su 54.
- **Cosa manca:** titolare mostrato come "titolare" nella scheda; chiusure per perdite prima dell'affitto mancato; il giocatore che compra o rileva un'attività di un PNG.

## D-082 — Affitti delle case e prestiti in banca
- **Data:** 2026-12-06 · **Stato:** in vigore.
- **Affitti** (`scripts/economy/housing.gd`, `housing.json`):
  - Ogni famiglia è in affitto o proprietaria, in modo fisso per mondo: 30% in affitto, 12% tra gli anziani (in Italia circa il 70-80% possiede casa).
  - Il canone settimanale nasce dalla forbice: domanda = famiglie in paese, offerta = abitazioni (64). Ogni settimana fa metà strada verso l'equilibrio, tra 0,5 e 2,5 volte il riferimento di 120 €, con un piccolo scarto stagionale.
  - Gli inquilini pagano a "fuori" (proprietari e agenzia). Chi non riesce resta in arretrato, contato ma senza sfratto. Il giocatore è proprietario della sua casa.
- **Prestiti** (`scripts/economy/credit.gd`, `credit.json`): allo sportello della banca nel palazzo degli uffici, se c'è il direttore.
  - **Tasso annuo dal mercato del credito:** domanda = 1 + soldi prestati in paese / 10.000 €; offerta = risparmi delle famiglie / 400.000 €; tasso = 6% × (D/S)^(1/(ed+es)), tra 2% e 20%.
  - **Importi e rate:** si chiedono 1.000, 3.000 o 8.000 €, restituiti in 52 rate settimanali costanti (ammortamento alla francese), prese al risveglio. I soldi vengono da "fuori": nessun denaro creato.
  - **Chi può chiedere:** la rata deve stare entro il 40% dello stipendio di mercato del giocatore; senza lavoro si può chiedere solo la cifra più piccola. Niente prestiti con cattiva reputazione o con un prestito ancora aperto.
  - **Rate non pagate:** restano dovute (il prestito dura una settimana in più) e sono un fatto di reputazione "rata_non_pagata" (−6).
  - **Estinzione anticipata:** si paga il capitale residuo, senza gli interessi futuri.
- **Prova:** test 340 su 340 (4 nuovi). Un anno con il seed 42: 55 famiglie per 64 abitazioni, 15 in affitto, canone sceso a circa 99 € (molte case vuote), nessun ritardo. Autotest 54 su 54.
- **Cosa manca:** prestiti ai PNG (per aprire attività o comprare casa); sfratti e traslochi; compravendita di case; banca come conto del paese invece che "fuori".

## D-083 — Prestiti alle famiglie e sfratti
- **Data:** 2026-12-06 · **Stato:** in vigore
- **Contesto:** dopo D-082 solo il giocatore poteva chiedere un prestito, e chi non pagava l'affitto accumulava arretrati senza conseguenze.
- **Decisione:**
  - **Prestiti alle famiglie:** ogni settimana una famiglia con meno di 2 settimane di spese (bollette di riferimento più l'affitto, se ne paga uno) chiede in banca la cifra più alta la cui rata resta entro il 40% degli stipendi dei suoi membri. Il tasso è quello di mercato di D-082, e i debiti delle famiglie contano come denaro prestato, quindi alzano il tasso. Senza stipendi non c'è prestito.
  - **Pignoramento:** dopo 3 rate saltate di fila la banca prende tutto quello che la famiglia ha, chiude il prestito e non le presta più.
  - **Sfratto:** dopo 4 settimane di affitto non pagato la famiglia perde la casa. La accoglie un parente stretto che ha ancora una casa sua, altrimenti la parrocchia (`bld_chiesa`). Da ospite non paga affitto e gli arretrati vengono cancellati.
  - Restano salvati: `npc_loans`, `bad_credit`, `guest_of` della famiglia.
- **Prova:**
  - Test 342 su 342 (2 nuovi), autotest OK.
  - Simulazione di 52 settimane con il seme dell'autotest: il paese com'è non chiede prestiti. Con 8 famiglie in affitto senza soldi, di cui 4 senza lavoro: 5 prestiti e uno sfratto in parrocchia entro 8 settimane, nessuna insolvenza.
- **Cosa manca:** la famiglia sfrattata non torna mai in una casa propria; mancano la compravendita di case e la banca come conto del paese.

## D-084 — La banca come conto del paese e la compravendita di appartamenti
- **Data:** 2026-12-06 · **Stato:** in vigore
- **Contesto:** i prestiti uscivano dal conto "fuori" senza limite, e una famiglia sfrattata non tornava mai in una casa sua.
- **Decisione:**
  - **Banca:** ha un conto suo, "banca", con 60.000 € di capitale iniziale (dati in `credit.json`).
    - I prestiti escono da questo conto; rate, estinzioni e pignoramenti ci rientrano, quindi gli interessi sono il guadagno della banca.
    - Presta solo se dopo il prestito le restano almeno 10.000 € in cassa.
    - La sua cassa si somma ai soldi delle famiglie nell'offerta di credito che fa il tasso.
  - **Prezzo di un appartamento:** l'affitto di un anno diviso per (tasso dei prestiti + 3%), tra 8 e 40 anni di affitto. Il prezzo segue quindi gli affitti e i tassi.
  - **Compravendita:** allo sportello il giocatore compra un appartamento libero dai proprietari di fuori paese e lo rivende al 90% del prezzo. Chi va in affitto in un appartamento del giocatore paga l'affitto al giocatore.
  - **Ritorno degli sfrattati:** una famiglia ospite torna in affitto in un appartamento libero, se possibile uno del giocatore, quando gli stipendi arrivano a 3 volte l'affitto e ha da parte 4 settimane di affitto.
- **Prova:**
  - Test 343 su 343, autotest OK.
  - Simulazione di un anno con la crisi di D-083: la cassa della banca scende da 60.000 a circa 44.000 € con 5 prestiti aperti. Il tasso sale all'8,4% e un appartamento vale circa 46.000 €. La famiglia sfrattata, senza stipendi, resta in parrocchia.
- **Cosa manca:** case comprate dai PNG; personale della banca pagato dalla banca; un appartamento comprato resta vuoto finché nessuno torna in affitto.

## D-085 — Gli abitanti comprano dagli scaffali
- **Data:** 2026-12-06 · **Stato:** in vigore
- **Contesto:** le famiglie pagavano la spesa all'alimentari, ma gli scaffali li svuotava solo il giocatore.
- **Decisione:**
  - Subito dopo la consegna settimanale, il paese prende da ogni articolo `town_per_100` pezzi ogni 100 abitanti vivi. La quantità varia del ±25% per mondo, articolo e settimana, ma il paese non prende mai più di quello che c'è sullo scaffale.
  - Quello che non trovano conta come domanda insoddisfatta per il mercato, e il prezzo sale.
  - Qui non si muovono soldi: le famiglie pagano già con la spesa settimanale.
  - Il giocatore trova quello che resta, con il rincaro per scarsità di D-075.
- **Prova:**
  - Test 344 su 344, autotest OK.
  - Con le prime quote (pane 6 ogni 100 abitanti) gli scaffali restavano quasi vuoti per tutto l'anno. Le quote di ora lasciano circa metà scaffale.
- **Problema trovato, non risolto qui:** nella simulazione la cassa dell'alimentari cresce di circa 5.000 € a settimana (da 14.700 a 271.000 € in un anno). La spesa delle famiglie entra e non esce abbastanza. Va riequilibrata, per esempio facendo pagare all'ingrosso i pezzi venduti al paese, oppure con il titolare che preleva gli utili.

## D-086 — Gli utili delle botteghe vanno al titolare
- **Data:** 2026-12-06 · **Stato:** in vigore
- **Contesto:** in D-085 la simulazione ha mostrato la cassa dell'alimentari passare da 14.700 a 271.000 € in un anno. La spesa delle famiglie entrava, ne usciva solo la metà verso i grossisti e il resto non andava a nessuno. Lo stesso valeva, più piano, per le altre botteghe del paese.
- **Decisione:**
  - Ogni settimana una bottega del paese (conti `bld_...`) tiene in cassa al massimo il suo capitale iniziale più 8 settimane di stipendi.
  - Il resto va come utile alla famiglia del lavoratore pagato meglio (il titolare). Se in paese non ci lavora nessuno, va "fuori".
  - Le attività aperte nel gioco (D-078, D-081) mantengono le loro regole.
  - Dati in `villager_money.json` → `profit`.
- **Prova:**
  - Test 345 su 345 (1 nuovo: la cassa scende alla riserva, l'utile va al titolare, nessun soldo creato), autotest OK.
  - Simulazione di un anno: alimentari stabile intorno a 12.950 €, bar 13.000 €, negozi di via Roma 18.800 €. Gli scaffali restano a metà circa.
- **Problema ancora aperto:** i risparmi di tutte le famiglie insieme passano da 520.000 a 1.330.000 € in un anno. Le entrate (soprattutto le vendite fuori paese, `outside_sales`) superano le spese. Va tarato a parte.

## D-087 — Le famiglie spendono anche dai risparmi
- **Data:** 2026-12-06 · **Stato:** in vigore
- **Contesto:** dopo D-086 i risparmi di tutte le famiglie insieme crescevano di circa 15.000 € a settimana, fino a 2,3 milioni di € in due anni. Su una settimana, "fuori" perdeva 17.400 € e le famiglie ne guadagnavano 13.200. I soldi che arrivano da fuori (vendite fuori paese, pensioni, assegni) entravano e non uscivano, perché la spesa dipendeva solo dalle entrate della settimana.
- **Decisione:**
  - Ogni settimana una famiglia spende anche il 10% di quello che ha oltre il suo cuscinetto (`wealth_share`). Il cuscinetto sono i risparmi iniziali per tipo di famiglia, rivalutati con l'indice dei prezzi.
  - La spesa va alle botteghe con i pesi di sempre. Da lì metà esce ai grossisti, il resto torna come stipendi e utili.
  - Dati in `villager_money.json` → `wealth`.
- **Prova:**
  - Test 346 su 346 (1 nuovo: la famiglia con 20.000 € in più spende almeno 1.500 € in più, nessun soldo creato), autotest OK.
  - Simulazione di 104 settimane: i risparmi totali salgono da 520.000 a circa 800.000 € nel primo anno e poi si fermano (846.000 € alla settimana 104). Da 0 a 3 famiglie stanno sotto i 1.000 €, con 1-2 prestiti aperti. L'indice dei prezzi resta a 0,98.
- **Cosa resta da guardare:** il pane resta a 2,49 € per due anni, e l'indice dei prezzi non si muove. La domanda del mercato dipende solo dal numero di adulti, non da quanto spendono le famiglie.

## D-088 — La domanda del mercato segue la spesa delle famiglie
- **Data:** 2026-12-06 · **Stato:** in vigore
- **Contesto:** la domanda di ogni bene dipendeva solo dal numero di adulti. I soldi in più delle famiglie (D-087) non toccavano i prezzi.
- **Decisione:**
  - La domanda D di D-075 è moltiplicata per (spesa reale settimanale per adulto / `spend_ref`)^`spend_weight`. La spesa reale è cibo più botteghe della settimana, divisa per l'indice dei prezzi.
  - `spend_ref` vale 200 € (la spesa misurata alla prima settimana) e `spend_weight` vale 0,3.
  - Il prezzo dell'energia resta fuori: segue il mercato esterno.
  - Il circuito si chiude da solo: prezzi più alti fanno salire l'indice, l'indice alza i cuscinetti delle famiglie (D-087) e la spesa dai risparmi cala.
- **Prova:**
  - Test 347 su 347 (1 nuovo), autotest OK.
  - Simulazione di 104 settimane: l'indice dei prezzi sale a 1,15 nel primo anno e a 1,19 nel secondo, rallentando; il pane passa da 2,50 a 3,33 €. I risparmi delle famiglie salgono a 990.000 € e rallentano.
  - Con `spend_weight` a 0,5 l'inflazione era del 27% il primo anno: troppa.
- **Nota:** l'inflazione nasce dai soldi che entrano da fuori (`outside_sales`, pensioni, assegni). Export, turisti e immigrazione sono il prossimo passo.

## D-089 — Export, turisti e lavori in paese
- **Data:** 2026-12-06 · **Stato:** in vigore
- **Contesto:** ogni attività riceveva ogni settimana da "fuori" il doppio dei suoi stipendi (`outside_sales` = 2), qualunque cosa succedesse. Il proprietario ha deciso questa regola: chi abita nel borgo lavora nel borgo, e i ponti verso fuori sono pochi e precisi.
- **Decisione:**
  - **Vendite fisse fuori paese:** `outside_sales` vale 0.
  - **Export (`trade.json`):** lo portano fuori solo camionista e corriere. Ogni settimana cantina, falegnameria, officina e forni dei portici nord ricevono 24.000 € × (trasportatori al lavoro / 2) × indice dei prezzi^-1,5, più una variazione casuale del ±15%. Un paese caro vende meno fuori: è il freno all'inflazione.
  - **Turisti:** 60 a settimana, moltiplicati per la stagione (0,4 a gennaio, 2,2 ad agosto) e per indice dei prezzi^-1,5. Ognuno spende 45 € (rivalutati con l'indice dei prezzi) tra bar, ristorante e sarto dei portici sud, alimentari, forni, cantina e rifugio.
  - **Lavori pagati da fuori:**
    - attore e attrice: lavorano fuori paese e portano soldi; in futuro potranno emigrare;
    - sviluppatore di videogiochi: lavora da casa per clienti di fuori;
    - camionista, corriere, tassista: import ed export; il tassista porta anche persone dentro e fuori il paese.
  - **Lavori pagati in paese:** badante (per gli anziani), idraulico, elettricista, muratore, personal trainer e maestro di tennis li paga il conto "servizi", che le famiglie alimentano con la spesa. Il nuovo campo `job_payers` lega il lavoro a chi lo paga.
  - Il prelievo degli utili (D-086) vale anche per cantina e servizi.
- **Prova:**
  - Test 350 su 350 (3 nuovi). Il test sul denaro di un anno ora aggiunge export e turisti, perché senza i soldi di fuori le attività non pagano più gli stipendi.
  - Autotest OK.
  - Simulazione di 104 settimane con il calendario che avanza:
    - lavoratori da 57 a 49 nel primo trimestre, poi di nuovo 55-56;
    - turisti tra 16 d'inverno e 96 d'estate;
    - indice dei prezzi a 1,28 dopo un anno, poi fermo intorno a 1,25-1,31;
    - risparmi delle famiglie da 523.000 a 1.050.000 € il primo anno, poi fermi intorno a 1.080.000 €;
    - casse delle attività stabili.
- **Cosa manca:**
  - emigrazione di attori e altri, immigrazione;
  - corse del taxi per il giocatore;
  - turisti visibili in paese e che comprano dagli scaffali;
  - turisti legati alla reputazione del paese e agli eventi.

## D-090 — Emigrazione e immigrazione
- **Data:** 2026-12-06 · **Stato:** in vigore
- **Contesto:** la popolazione cambiava solo con nascite e morti. I posti vacanti delle professioni chiuse restavano vuoti per sempre, e le famiglie senza lavoro restavano in paese a vivere di sussidi.
- **Decisione (`migration.json`, `scripts/simulation/migration.gd`):**
  - **Settimana difficile:** una famiglia ha una settimana difficile se nessuno lavora, nessuno è in pensione e le restano meno di 500 €. Conta anche una famiglia sfrattata ospite senza nessuno al lavoro.
  - **Partenze:**
    - dopo 6 settimane difficili di fila la famiglia lascia il paese e porta via i suoi soldi;
    - la famiglia di un attore o di un'attrice parte con probabilità 8 su 1000 a settimana;
    - chi parte resta nel salvataggio con `moved_away`: non vive più in paese e la scheda dice "trasferito/a".
  - **Arrivi:** per ogni posto vacante che il datore può pagare con la riserva di D-077 arriva una famiglia nuova, con probabilità 15% × richiamo. Il richiamo è lo stipendio diviso per 3 affitti settimanali, tra 0 e 2: case care, meno arrivi.
    - Serve un appartamento libero.
    - La famiglia nuova va in affitto e porta 10 settimane di stipendio di risparmi da fuori.
    - Nel 55% dei casi arriva una coppia, con 0-2 figli.
    - Ogni persona nuova ha corpo, carattere, aspetto, genoma e abilità sociali come chi è nato in paese (`PopulationGenerator.newcomer`).
- **Prova:**
  - Test 353 su 353 (3 nuovi), autotest OK.
  - Simulazione di 104 settimane:
    - 4 famiglie partite (14 persone) e 1 arrivata;
    - abitanti da 150 a 136;
    - lavoratori 55, con 7 posti vacanti che i datori non possono pagare;
    - l'affitto scende da 111 a 87 € a settimana man mano che le case si svuotano.
  - Una prima versione portava famiglie nuove per posti che il datore non poteva pagare: venivano licenziate e ripartivano. Ora si controlla prima la cassa del datore.
- **Cosa manca:**
  - famiglie attirate dal paese anche senza un posto vacante;
  - ritorni di chi è partito;
  - contatti con chi è partito e con i turisti (nota del proprietario nella roadmap, Fase 5).

## D-091 — Turisti in paese, con legami che restano
- **Data:** 2026-12-06 · **Stato:** in vigore
- **Contesto:** i turisti di D-089 erano solo soldi. Il proprietario vuole poterci stringere rapporti e restare in contatto.
- **Decisione:**
  - **Chi si vede:** un turista ogni 10 della settimana cammina in paese, al massimo 6. Sono persone complete, create come i nuovi arrivati di D-090 (id `tur_...`, `tourist: true`).
  - **Giornata:** dalle 9 alle 21 girano tra piazza, bar, chiesa, portici e alimentari, cambiando posto ogni ora e mezza. Di notte sono all'alloggio, fuori vista.
  - **Rapporti:** si parla con loro come con gli abitanti: dialoghi, operazioni sociali, numero di telefono.
  - **Partenza:** restano una settimana di gioco.
    - Chi ha confidenza almeno 20 con il giocatore, ne conosce il numero o compare in storie, ricordi, legami, chiamate o promesse resta nel salvataggio come "ripartito/a".
    - Gli altri vengono dimenticati.
  - **Contatti a distanza:** le persone ripartite o trasferite restano in rubrica e si possono chiamare. Vale anche per gli emigrati di D-090.
  - **Ritorni:** un turista ripartito ancora vicino al giocatore torna con probabilità 3% × stagione / 2 a settimana, quindi soprattutto d'estate.
  - **Limiti:** i turisti non invecchiano e non muoiono in paese.
  - **Id:** gli id nuovi partono dal numero più alto esistente (`PopulationGenerator.next_id`), perché dimenticare un turista non deve mai far riusare un id.
- **Prova:**
  - Test 355 su 355 (2 nuovi), autotest OK.
  - Simulazione di 60 settimane: da 2 a 7 turisti in paese; un turista con confidenza 40 riparte, resta ricordato e torna più volte. Con il 20% di ritorno tornava troppo spesso, quindi è sceso al 3%.
- **Cosa manca:**
  - turisti legati alla reputazione del paese e agli eventi;
  - turisti che comprano dagli scaffali;
  - nessuno dorme in paese (non c'è un albergo);
  - corse del taxi.

## D-092 — Coppie tra abitanti (Fase 5)
- **Data:** 2026-12-06 · **Stato:** in vigore, aggiornata il 2026-12-16 (separazioni e figli, approvate dal committente)
- **Contesto:** le coppie esistevano solo dalla generazione del paese: chi restava solo restava solo per sempre, e le nascite si fermavano.
- **Decisione (`couples.json`, `scripts/social/couples.gd`):**
  - **Chi può formare una coppia:** solo adulti (mai sotto i 18 anni, anche se il dato cambiasse), che vivono in paese, non turisti, senza un partner vivo e mai tra parenti stretti.
  - **Quando nasce la coppia:** ogni settimana, per ogni legame tra due persone così, se la confidenza è almeno 45, la simpatia di ciascuno verso l'altro è almeno 35 e l'attrazione di ciascuno verso l'altro (aspetto e orientamento, D-032) è almeno 45, si mettono insieme con probabilità 25%.
  - **Convivenza:** dopo 8 settimane chi vive con meno persone va a casa dell'altro, con i suoi figli minorenni. Se la sua vecchia famiglia resta vuota, i soldi passano alla nuova.
  - **Separazione:** se la simpatia di uno dei due scende sotto -10 si lasciano. Uno dei due prende un appartamento libero in affitto con un terzo dei soldi di famiglia: chi si era trasferito oppure, se nessuno dei due si era trasferito, uno scelto dal seme del mondo e dai due identificativi, sempre lo stesso per quella coppia. Se non ci sono case libere riprova ogni settimana (2026-12-16).
  - **Figli minorenni:** seguono la parentela. I figli comuni restano con chi resta; quelli di uno solo dei due vanno con il loro genitore. Chi cambia casa non lascia mai dei minori senza un adulto (2026-12-16).
  - **Partenza dal paese:** se una famiglia parte e il partner abita altrove, la coppia finisce (2026-12-16).
  - **Notizie:** fidanzamento, convivenza e separazione diventano voci di paese tra parenti e conviventi (D-049).
  - Il contenuto resta solo sentimentale: niente contenuti sessuali.
- **Prova:**
  - Test 358 su 358 (3 nuovi: coppia che si forma, mai con minorenni, turisti o parenti, separazione e trasloco), autotest OK.
  - La simulazione a settimane intere non fa avvenire gli incontri tra abitanti, quindi non vi nascono legami nuovi né coppie. Il funzionamento nel gioco vero non è stato osservato.
- **Cosa manca:** matrimoni, gelosia e tradimenti con conseguenze, coppie con il giocatore che seguono le stesse regole.
- **Aperto (2026-12-16):** la migrazione delle coppie già separate che nei salvataggi esistenti vivono ancora insieme; le regole di residenza dei figli maggiorenni, che oggi non si spostano. L'accoglienza dei minori dopo un lutto è in D-183.

## D-093 — Il medico a domicilio
- **Data:** 2026-12-06 · **Stato:** in vigore per gli abitanti
- **Contesto:** richiesta del proprietario: chi sta male deve poter chiamare il medico a casa, invece di uscire o finire in ambulanza o all'ospedale (che nel gioco non ci sono).
- **Decisione (`day_quirks.json` → `house_calls`):**
  - **Chi chiama:** un abitante malato del giorno (D-037) chiama il medico a casa. Dai 65 anni in su lo fa sempre, gli altri con probabilità 40%. Serve un medico che vive in paese e non sia malato a sua volta. I turisti no.
  - **Il giro:** il medico gira le case dei malati dalle 13:00, nella pausa pranzo, mezz'ora per visita, in ordine di id. È lì che lo si vede in quel momento.
  - **Il malato:** resta a casa tutto il giorno e non va all'ambulatorio.
  - **Costo:** la visita è gratuita (servizio sanitario nazionale), nessun soldo si muove.
- **Prova:** test 359 su 359 (1 nuovo), autotest OK. Non osservato in gioco.
- **Cosa manca:** il giocatore non si ammala ancora, quindi per lui niente chiamata. Quando ci saranno le malattie del giocatore, la chiamata andrà nel telefono, con il numero dell'ambulatorio sempre noto.

## D-094 — Il tempo prima della convivenza varia molto
- **Data:** 2026-12-06 · **Stato:** in vigore
- **Contesto:** il proprietario vuole che le 8 settimane di D-092 siano un valore indicativo, con molta varianza.
- **Decisione:**
  - Ogni coppia estrae le sue settimane di attesa: 8 × e^N(0; 0,9), tra 1 e 156. L'estrazione è fissa per mondo e coppia.
  - La mediana resta 8 settimane: metà delle coppie aspetta tra 4 e 15 settimane, una su dieci meno di 3, una su dieci più di 25.
- **Prova:** test 360 su 360 (1 nuovo, su 400 coppie: mediana, coda corta, coda lunga, valore fisso per coppia).

## D-095 — Figli voluti o capitati, anche senza vivere insieme
- **Data:** 2026-12-06 · **Stato:** in vigore
- **Contesto:** le nascite richiedevano che la coppia vivesse insieme. Il proprietario non vuole questo vincolo: un figlio si può scegliere, oppure può capitare.
- **Decisione (`lifecycle.json`):**
  - Basta una coppia, che viva insieme o no.
  - Ogni anno di età della madre la coppia decide se vuole un figlio: sì con probabilità 70%, fissa per coppia ed età.
  - Se lo vuole vale la probabilità per età di D-051. Se non lo vuole il figlio può arrivare per caso, con il 20% di quella probabilità.
  - Il bambino vive con la madre.
  - Restano senza figli, per ora, le coppie dello stesso sesso e chi è solo (niente adozioni).
- **Prova:** test 361 su 361 (2 nuovi; quello sulle coppie non conviventi ora chiede il contrario).
- **Cosa manca:** la scelta del giocatore di avere un figlio con il partner, quando le sue relazioni seguiranno le stesse regole; figli fuori dalla coppia (tradimenti).

## D-096 — I turisti dormono in affitto breve e pagano i proprietari
- **Data:** 2026-12-06 · **Stato:** in vigore
- **Decisione:** ogni settimana i turisti occupano le abitazioni libere del paese in affitto breve, come su Airbnb: servono ceil(turisti / 2) case. Il prezzo di una casa per la settimana segue le forbici di Marshall: l'ancora è l'affitto lungo × 1,8, la domanda è il numero di case richieste, l'offerta il numero di case libere, con il prezzo tenuto tra 0,6 e 3 volte l'ancora. Ogni casa prenotata paga il suo proprietario con soldi che arrivano da fuori: il giocatore, se la casa è sua (D-084), altrimenti una famiglia proprietaria del paese, scelta in modo stabile per ogni casa. I turisti visibili dormono nell'edificio di una casa prenotata. Il giocatore riceve un messaggio con l'incasso.
- **Config:** `trade.json` "lodging"; logica in `trade.gd` (`lodging`, `owner_of`); `world.gd` `_short_lets`.
- **Prova:** 363 test superati (2 nuovi).
- **Cosa manca:** case tenute apposta per i turisti invece che per gli abitanti; recensioni e reputazione del proprietario.

## D-100 — Intenti malevoli in locale, il resto ai servizi esterni; specialisti con schema stretto
- **Data:** 2026-12-06 · **Stato:** accettata dal committente il 2026-12-06 ("se non ci sono intenti malevoli... usano le api key; se vogliono fare qualcosa di malevolo usano il modello locale"; "spuntare la casella quando vanno fatti degli intrighi articolati"). Completa D-070 per l'interprete.
- **Contesto:** con lo schema del piano libero i modelli locali sbagliavano quasi tutto (qwen2.5:7b 1 piano corretto su 10, Gemma 4 E4B 2 su 10): id inventati, tipi sbagliati, campi in più. Il testo malevolo non deve arrivare ai servizi esterni.
- **Decisione:**
  - **Instradamento (`AIChain.interpret`):** testo con parole sensibili (`data/definitions/ai/sensitive_words.json`, circa 300 inizi di parola, `SensitiveWords`) → solo modelli locali: `careful` (Gemma 4 E4B originale, `ai.careful_model`), poi `shadow`, poi menu; mai i servizi esterni. Testo normale → servizi esterni come prima, poi `careful`, `shadow`, ricette, menu. Casella "Agisci nell'ombra" (`shadow_only`, D-070) → solo il modello heretic, per gli intrighi articolati.
  - **PNG:** le operazioni malevole sono segnate nel catalogo (`"sensitive": true`: mentire, minacciare, sedurre, rubare, nascondere, entrare, forzare, sabotare; `PlanCatalog.is_sensitive`, `plan_is_sensitive`). Un'azione di un PNG fatta di queste va al modello locale. Per i PNG nessun modello heretic.
  - **Specialisti (`SpecialistInterpreter`):** per i modelli locali l'interpretazione si divide in due chiamate. La prima sceglie solo le operazioni, il rifiuto o le domande. La seconda compila i dettagli con uno schema costruito dal catalogo e dal mondo: bersagli, secondari, luoghi e mezzi solo tra gli id del tipo giusto, temp_id assegnati dal codice, il giocatore mai bersaglio. Un contatto a distanza verso chi non è in known_numbers diventa un rifiuto "impossible" deciso dal codice.
  - `ai.ollama_model` passa a Gemma 4 E4B (`gemma4:e4b-it-q4_K_M`).
- **Prova:** suite di valutazione (30 intenzioni + 30 parafrasi, `run_eval.gd --provider=specialisti --variants`): Gemma 4 E4B originale 55 su 60 corretti, 60 su 60 validi, mediana 16 s, massimo 30 s su GTX 1050 Ti. Qwen3 4B heretic 17 su 20, abbinamento Qwen3 + Gemma 17 su 20 e più lento (cambio di modello sulla scheda). Test 373 su 373 (10 nuovi in `test_ai_routing.gd`).
- **Cosa manca:** collegare la catena al gioco (Fase 6) con la casella; usare `plan_is_sensitive` quando la simulazione chiede all'IA di raccontare o scrivere le azioni dei PNG; restano 5 errori di scelta dell'operazione (persuadere letto come sedurre, "lo faccio fuori" rifiutato invece di chiedere, un'attività senza l'assunzione); le parole chiave sono un filtro grezzo: le parafrasi senza parole dell'elenco vanno ai servizi esterni.
- **Elenco a tre livelli:** "words" (radici chiare) e "contextual" (gergo, modi di dire, minacce indirette, anche in prima persona) bastano da sole; "weak" (parole ambigue come roba, consegna, apposta) servono in coppia. Prima del confronto il filtro legge cifre e simboli come lettere (fr3g4re, truff@re), accorcia le lettere ripetute (ammazzzare) e riunisce le parole spezzate da spazi o punti (ammaz zare), per le voci di almeno 6 lettere. Nessun livello blocca: tutto quello che corrisponde va al modello locale.

## D-097 — Relazioni segrete, tradimenti e figli di un altro
- **Data:** 2026-12-06 · **Stato:** in vigore
- **Decisione:** gli adulti consenzienti (18 anni o più, mai parenti stretti, mai violenza: servono simpatia e attrazione da tutte e due le parti) possono avere una relazione segreta se almeno uno dei due ha già un partner. Ogni settimana una relazione inizia con il 3 % × (100 − onestà del traditore) / 50 se i due si conoscono (confidenza 30), si vogliono bene (simpatia 30) e si attraggono (55). Valgono anche i turisti: le avventure estive. Una relazione finisce da sola con il 6 % a settimana. Il partner tradito la scopre con il 5 % a settimana, più curiosità / 10: la sua simpatia scende di 60 verso chi tradisce e di 40 verso l'amante, il che di solito chiude la coppia (D-092), e il paese lo racconta. Una donna fino a 45 anni con un amante ha l'8 per mille a settimana di avere un figlio: il bambino prende il cognome del partner di lei e il vero padre resta un segreto (`secret_father`) finché la relazione non viene scoperta. La scena è raccontata, mai descritta.
- **Config:** `couples.json` "affairs"; logica in `couples.gd`; `world.gd` `_affairs_week`, `lovers` nel salvataggio.
- **Prova:** 375 test superati.
- **Cosa manca:** il giocatore che inizia o scopre una relazione; il segreto del padre usato in dialoghi e ricatti; la gelosia prima della scoperta.

## D-098 — La notte con il giocatore
- **Data:** 2026-12-06 · **Stato:** in vigore
- **Decisione:** nel corteggiamento c'è "Passate la notte insieme", dalla frequentazione in poi (anche con un ex). Servono simpatia 30, confidenza 25 e attrazione 60, più il sovrappiù per chi ha un partner. Chi è fedele rifiuta e i minori sono esclusi (D-032). La notte è raccontata, mai descritta. Se il villico ha un partner, nasce una relazione segreta (D-097): il partner può scoprirla, e allora perde simpatia verso il giocatore e il paese ne parla ("…se la intendeva con te"). Se il villico è una donna fino a 45 anni e il giocatore un uomo, c'è il 4 % che nasca un figlio: porta il cognome del partner di lei e il giocatore resta il padre segreto.
- **Prova:** 376 test superati.
- **Cosa manca:** la gravidanza della giocatrice; i figli del giocatore nella sua famiglia e nell'eredità.

## D-099 — Il segreto gira e il giocatore può svelarlo
- **Data:** 2026-12-06 · **Stato:** in vigore
- **Decisione:** chi inizia una relazione segreta si confida con l'amico più caro: la persona con cui ha più simpatia, che non sia il partner né l'amante. L'amico impara una storia di "tradimento" che poi gira come ogni pettegolezzo (D-049), e così il giocatore può sentirla. Se il giocatore la racconta al partner tradito (operazione "Racconta quello che sai") e la relazione c'è davvero, il partner lo scopre subito, con gli stessi effetti di D-097, e appare un messaggio. Finché la relazione dura, il partner perde 2 di simpatia a settimana verso chi tradisce: qualcosa si nota.
- **Prova:** 376 test superati. Prova dal vivo: dopo il racconto la relazione si chiude e la simpatia del partner scende a −60. A inizio partita nessuno raccoglie la confidenza, perché i legami tra villici sono ancora vuoti.
- **Cosa manca:** il ricatto con il segreto; il giocatore come amico a cui ci si confida.

## D-100 — Il ricatto con il segreto
- **Data:** 2026-12-06 · **Stato:** in vigore
- **Decisione:** se il giocatore ha sentito la storia di un tradimento ancora in corso, parlando con chi tradisce compare "Ricatta: so della tua relazione". La richiesta vale il 5 % dei soldi della sua famiglia, tra 50 e 2000 €. Paga con probabilità 30 + (50 − assertività) / 2 + (simpatia verso il partner) / 4, tra il 5 e il 90 %: chi è timido e tiene alla coppia paga più spesso. Se paga, i soldi passano, la sua simpatia scende di 40, se ne ricorda e la reputazione del giocatore cala ai suoi occhi ("ricatto", −20; lo sa solo la vittima, perché è avvenuto in privato). Se rifiuta, la simpatia scende di 25, e chi è onesto (70 o più) confessa subito al partner: il tradimento viene scoperto (D-097). Si può provare una volta al giorno per villico.
- **Config:** `data/definitions/social/blackmail.json`; logica in `scripts/social/blackmail.gd`; `world.gd` `_affair_known`, `_blackmail_npc`.
- **Prova:** 383 test superati (3 nuovi). Prova dal vivo su 4 villici: 1 ha pagato 400 €, 3 hanno rifiutato.
- **Cosa manca:** la vendetta di chi è stato ricattato (denuncia, contro-ricatto); il ricatto per altri segreti.

## D-101 — Chi paga il ricatto può denunciare
- **Data:** 2026-12-06 · **Stato:** in vigore
- **Decisione:** chi ha pagato un ricatto (D-100) può denunciare il giocatore ai carabinieri entro 4 settimane. Ogni settimana lo fa con probabilità pari ad assertività / 3 %. Con la denuncia il giocatore restituisce i soldi (quanto ne ha) e paga una multa pari alla metà della somma, che esce dal paese. Il ricatto diventa pubblico e tutto il paese lo viene a sapere (azione "ricatto", −20). I ricatti pagati sono nel salvataggio.
- **Prova:** 384 test superati.
- **Cosa manca:** l'arresto del giocatore; il contro-ricatto.

## D-102 — La giocatrice aspetta un figlio
- **Data:** 2026-12-06 · **Stato:** in vigore
- **Decisione:** una giocatrice fino a 45 anni che passa la notte con un uomo (D-098) ha la stessa probabilità del 4 % di restare incinta. Il bambino nasce dopo 38 settimane e vive con la famiglia del padre, di cui porta il cognome; la giocatrice è la madre (`parents`) e ne conosce nome, famiglia e casa. Se il padre è morto o era un turista, il bambino cresce con lei, lontano dal paese. La gravidanza è nel salvataggio. Il giocatore come genitore usa il suo aspetto; il genoma, che il giocatore non ha, è preso dall'altro genitore.
- **Corretto:** il figlio del giocatore con una villica (D-098) faceva crashare il gioco, perché ai dati del padre mancavano aspetto e genoma.
- **Prova:** 384 test superati. Prova dal vivo: nascite con madre giocatrice e con padre giocatore.
- **Cosa manca:** i figli del giocatore nell'eredità e sul telefono; un figlio che cresce con il giocatore.

## D-103 — I figli del giocatore e il padre segreto nella scheda
- **Data:** 2026-12-06 · **Stato:** in vigore
- **Decisione:** il telefono elenca i figli vivi del giocatore, con età e casa; per quelli di cui il giocatore è il padre segreto aggiunge "non sa che sei suo padre". Nella scheda di un villico il padre segreto (D-097) non compare né tra i genitori né tra i figli, così la scheda non svela il segreto. Il giocatore come genitore compare come "tu", con "(in segreto)" se è il padre segreto.
- **Corretto:** la scheda mostrava il vero padre di un figlio nato da una relazione segreta.
- **Prova:** 384 test superati.
- **Cosa manca:** i figli del giocatore nell'eredità.

## D-104 — I turisti prendono merce dagli scaffali
- **Data:** 2026-12-06 · **Stato:** in vigore
- **Decisione:** nella spesa settimanale dagli scaffali (D-085) ogni turista conta come mezzo abitante (`trade.json` shelf_share 0,5), perché resta solo qualche giorno. I loro soldi arrivano già ai negozi con la spesa dei turisti (D-089): qui escono solo le merci, e se mancano i prezzi salgono.
- **Prova:** 384 test superati. Simulazione di 16 settimane: da 18 a 26 articoli presi a settimana, i valori più alti nelle settimane con più turisti; nessun articolo mancato.

## D-105 — Il giocatore si ammala e chiama il medico
- **Data:** 2026-12-06 · **Stato:** in vigore
- **Decisione:** ogni mattina, dopo che è passata una settimana, il giocatore si ammala con il 4 %. Resta malato 3 giorni e cammina al 60 % della velocità. Dal telefono compare "Chiama il medico", se in paese c'è un medico vivo, non malato quel giorno e non in cella. Il medico passa da casa e lo guarisce subito, gratis (servizio sanitario nazionale), e conosce un po' meglio il giocatore (+4 confidenza). La malattia è nel salvataggio.
- **Config:** `day_quirks.json` "player_sick"; `world.gd` `player_sick`, `_town_doctor`, `_doctor_home`.
- **Prova:** 384 test superati. Prova dal vivo: giocatore malato, velocità 0,6, medico trovato, guarigione.
- **Cosa manca:** malattie diverse e la visita al poliambulatorio.

## D-106 — Il taxi per il giocatore
- **Data:** 2026-12-06 · **Stato:** in vigore
- **Decisione:** dal telefono il giocatore può chiamare un taxi se in paese c'è un tassista vivo, non malato quel giorno, non in cella, e sono tra le 6:00 e mezzanotte (il taxi lavora anche nei festivi). Sceglie una delle 15 fermate davanti agli edifici del paese. La corsa costa 5 € × cpi × (1 + caselle / 20), dove le caselle sono la distanza in linea d'aria sulla mappa del paese (da casa, se il giocatore è al chiuso). Il prezzo segue l'indice dei prezzi, quindi non è fisso. Il denaro va alla famiglia del tassista, il viaggio dura 10 minuti e il giocatore scende alla fermata.
- **Config:** `trade.json` "taxi"; `world.gd` `_taxi_driver`, `taxi_fare`, `_taxi_menu`, `_taxi_ride`.
- **Prova:** 384 test superati. Prova dal vivo: tassista libero alle 10 e alle 22, non alle 3; corsa al rifugio 14,76 €, al bar 8,55 €; il giocatore arriva alla fermata.
- **Cosa manca:** il taxi che porta villici e turisti; il tassista visibile alla guida.

## D-107 — Malattie diverse e visita al poliambulatorio
- **Data:** 2026-12-06 · **Stato:** in vigore
- **Decisione:** la malattia del giocatore (D-105) si estrae a peso da un elenco. Influenza: 3 giorni al 60 % della velocità, peso 5. Mal di schiena: 5 giorni all'80 %, peso 2. Gastroenterite: 2 giorni al 50 %, peso 3. Il messaggio del mattino dice quale. Oltre al medico a casa, guarisce anche entrare nel poliambulatorio nell'orario delle visite (9:00-10:00).
- **Prova:** 384 test superati. Prova dal vivo: tre malattie estratte, guarigione entrando nel poliambulatorio alle 9:20.

## D-108 — Il giocatore in cella
- **Data:** 2026-12-06 · **Stato:** in vigore
- **Decisione:** con la denuncia per ricatto (D-101) il giocatore finisce anche in cella al Municipio, per 24 ore reali. Come per i villici, le ore reali diventano tempo di gioco attraverso la durata di un giorno giocato (D-062): con una settimana per giorno sono circa 3 ore e mezza. Il mattino dopo il tempo avanza di quella durata, il giocatore esce davanti al Municipio e il messaggio lo racconta. L'arresto in sospeso è nel salvataggio.
- **Prova:** 384 test superati. Prova dal vivo: risveglio, circa 3 ore e mezza in cella, uscita davanti al Municipio alle 10:26.
- **Cosa manca:** arresto per altri reati del giocatore; vedere la cella da dentro.

## D-109 — Denuncia per minacce
- **Data:** 2026-12-06 · **Stato:** in vigore
- **Decisione:** un villico minacciato dal giocatore (D-071) può denunciarlo, con la stessa probabilità settimanale e la stessa finestra di 4 settimane del ricatto (D-101). La pena è una multa di 200 € × cpi, che esce dal paese, e 12 ore reali in cella (D-108). Con più denunce vale la pena di cella più lunga.
- **Corretto:** il ricatto (D-100, D-101) leggeva l'assertività tra le abilità sociali, dove non c'è, e la trovava sempre a 50. Ora la legge nei tratti del carattere.
- **Prova:** 384 test superati. Prova dal vivo con 17 villici decisi minacciati: 13 denunciano entro 4 settimane, il giocatore paga le multe finché ha soldi (300 €) e va in cella per 12 ore.

## D-110 — Il giocatore erede
- **Data:** 2026-12-06 · **Stato:** in vigore
- **Contesto:** con D-102 e D-103 il giocatore può avere figli e sposarsi con un villico, ma l'eredità (D-061) guardava solo le famiglie dei villici: alla morte del coniuge o di un figlio rimasto solo i soldi andavano ad altri o allo Stato.
- **Decisione:** `Funerals.heirs` accetta il conto del coniuge: se il morto era sposato con il giocatore (relazione "married"), il giocatore divide l'eredità con il primo gruppo di eredi (figli, poi genitori, poi fratelli), o la prende tutta se non ce ne sono. Un genitore che non è tra i villici ed è il giocatore conta come genitore: un figlio del giocatore morto senza casa propria lascia a lui. L'eredità resta a chi vive ancora nella casa, come prima.
- **Prova:** test 385 su 385 (uno nuovo per il giocatore genitore e coniuge).
- **Cosa manca:** il giocatore non muore, quindi nessuno eredita da lui; i figli segreti (D-097) non ereditano dal padre naturale.

## D-111 — Chi paga la banca, i professionisti e i media
- **Data:** 2026-12-07 · **Stato:** in vigore per notaio, agente immobiliare e media; superata da D-112 per direttore di banca e avvocato
- **Contesto:** con D-089 le vendite fisse fuori paese sono andate a zero. Palazzo degli uffici e casa dei media vivevano solo della spesa delle famiglie, che non copre i loro stipendi. Un anno simulato sul mondo 20261202: 10 licenziamenti in paese tra le settimane 4 e 10. A fine anno mancavano direttore di banca, avvocato, notaio, speaker radiofonico e conduttore del TG. Senza direttore lo sportello è chiuso: niente prestiti né appartamenti (D-082, D-084). Lo stipendio delle tre professioni chiuse vacanti era salito al tetto, e il datore non poteva più permettersele.
- **Decisione:**
  - Il direttore di banca è pagato dalla sede centrale, cioè da "fuori" (`job_payers`). Pagarlo dalla cassa della filiale l'avrebbe svuotata di circa 40.000 € l'anno.
  - Avvocato (500 €), notaio (800 €), agente immobiliare e i quattro mestieri dei media (300 € ciascuno) portano ogni settimana soldi di clienti e inserzionisti di fuori al loro datore, ±15%. Se il posto è vuoto i soldi non arrivano. Conta anche il giocatore, se occupa uno di quei posti.
  - Le cifre non seguono i prezzi del paese. Una prima versione indicizzata faceva crescere troppo le casse.
  - Dati in `trade.json` → `clients`; logica in `Trade.client_fees` e `world.gd` `_client_fees`.
- **Prova:** test 387 su 387 (2 nuovi). Simulazione di 104 settimane sullo stesso mondo, dormendo ogni sera:
  - gli otto posti restano coperti per tutti i due anni;
  - licenziamenti in paese da 10 a 3, lavoratori da 57 a 60;
  - indice dei prezzi a 1,32 dopo un anno (1,33 prima della correzione) e 1,32 dopo due;
  - casse stabili nel secondo anno: uffici circa 30.500 €, media circa 26.500 €.
- **Cosa manca:** un solo mondo provato; gli stipendi delle professioni chiuse salgono ancora fino al tetto quando il posto è vacante; le schede dei turisti passati restano nel salvataggio e lo fanno crescere (circa 200 in un anno).

## D-112 — Direttore di banca e avvocato vivono dei soldi del paese
- **Data:** 2026-12-07 · **Stato:** in vigore, su indicazione del committente ("direttore e avvocato pagati da dentro il paese"; l'avvocato guadagna su multe, nuove società, licenziamenti e cause col Comune).
- **Banca** (`credit.json` → `bank`): la banca paga il suo direttore. Ogni settimana riceve un canone per il conto: 4 € da ogni famiglia, 35 € da ogni attività e dal Comune, per l'indice dei prezzi.
- **Avvocato** (`legal.json`, `scripts/economy/legal.gd`): le parcelle vanno al conto che gli paga lo stipendio, il palazzo degli uffici, e solo se in paese c'è un avvocato al lavoro.
  - **Multe:** 20% della multa, oltre alla multa, finché ci sono soldi. Vale per il giocatore e per gli abitanti.
  - **Nuove attività:** 2% del costo di apertura, compreso nella cifra mostrata alla bacheca.
  - **Licenziamenti per mancanza di soldi (D-077):** il 50% dei licenziati fa causa, il giocatore sempre. Se il datore ha i soldi si accorda per 2 settimane di stipendio e l'avvocato ne tiene il 20%. Senza accordo non prende nulla.
  - **Cause col Comune:** ogni settimana, con probabilità del 15%, un adulto fa causa per una tassa, una buca o un permesso. Vince nel 45% dei casi: il Comune paga 400, 900 o 1.500 € per l'indice dei prezzi e l'avvocato ne tiene il 20%. Se perde paga 150 € all'avvocato. L'esito è tra le notizie del risveglio.
  - **Ricorso del giocatore:** quando il Comune lo multa può fare ricorso. Al risveglio dopo lo sa: 35% di vincerlo e riavere la multa meno il 20%, altrimenti 30 € all'avvocato.
  - **Consulenze:** 35 € a settimana, per l'indice dei prezzi, da ogni attività e dal Comune. Le altre entrate da sole non coprono uno stipendio.
- **Multe agli abitanti:** chi è arrestato o denunciato paga anche una multa, 300 € per rissa e 150 € per furto, che esce dal paese. Prima andava solo in cella.
- **Prova:** test 393 su 393. Simulazione di 104 settimane sul mondo 20261202:
  - direttore, avvocato e gli altri sei posti sempre coperti, 60 lavoratori, 3 licenziamenti in tutto;
  - indice dei prezzi 1,31 dopo un anno e 1,32 dopo due;
  - cassa della banca da 60.000 a 77.800 €, Comune da 50.000 a 76.900 €;
  - 173 multe, 11 cause col Comune (5 vinte), 3 cause di lavoro, nessun soldo creato.
  - Parcella su multa, apertura, accordo e ricorsi provati anche con il giocatore, chiamando le funzioni del gioco. Il pannello del ricorso non è stato visto dal vivo.
- **Cosa manca:** nessuna causa se il giocatore è licenziato per assenze o se un'attività chiude; i turisti non pagano multe.

## D-113 — Meno risse
- **Data:** 2026-12-07 · **Stato:** in vigore, su richiesta del committente.
- **Contesto:** le simulazioni di D-111 e D-112 contavano 49 risse l'anno, quasi una per ogni giornata giocata. D-036 vuole i reati come eccezione rara.
- **Decisione:** `brawl_from_feud` in `crimes.json` passa da 30 a 3: un litigio serio diventa rissa dieci volte meno spesso. Litigi e furti restano come prima.
- **Prova:** test 393 su 393. Un anno sul mondo 20261202: 4 risse e 5 furti. Con meno multe l'avvocato resta al lavoro: cassa del palazzo degli uffici mai sotto 9.700 € nei controlli ogni 8 settimane, 30.600 € a fine anno.

## D-114 — La banca come azienda
- **Data:** 2026-12-07 · **Stato:** in vigore, su indicazione del committente (percentuale sui prelievi, mutui e prestiti con tassi propri, multe pagate in banca con commissione, canone del conto).
- **Entrate** (`credit.json`):
  - canone settimanale, per l'indice dei prezzi: 2 € da ogni famiglia e dal giocatore, 20 € da ogni attività e dal Comune (prima 4 e 35 €);
  - 1% di quanto le famiglie spendono nei negozi, come costo dei prelievi, e 1% degli utili che i titolari prelevano dalla loro attività, giocatore compreso;
  - 2% su bollette e tassa locale, 3% sulle multe;
  - interessi dei prestiti e margine sui mutui.
- **Direttore:** alla sua famiglia va il 20% dell'utile della settimana, tolto il suo stipendio.
- **Tassi:** prestiti personali al tasso di mercato più 2 punti, mutui al tasso di mercato meno 1,5 punti, mai sotto il 2%.
- **Mutui:** acconto del 20%, 10 anni, rata entro il 40% dello stipendio. I soldi sono della sede centrale ("fuori"); la filiale tiene 1,5 punti l'anno sul debito. Ogni settimana una famiglia in affitto che ha stipendio e risparmi compra la sua casa con probabilità dell'1%. Dopo 3 rate saltate la banca vende la casa al 90% del valore e rende quanto avanza dal debito; la famiglia resta in affitto. Il giocatore può avere un mutuo alla volta.
- **Multe del giocatore:** ubriachezza, minacce e ricatto non si pagano più subito. Si pagano allo sportello entro due risvegli; dopo vengono prese con il 10% di mora, anche a debito. Senza un direttore in paese non c'è mora. Le multe per minacce e ricatto sono ora intere: prima si fermavano ai soldi che il giocatore aveva. Il ricorso (D-112) sospende la multa: se vinto la annulla, se perso va pagata.
- **Sportello:** tre voci (multe, prestiti, case e mutui) al posto di un solo elenco.
- **Corretti intanto:** il pannello delle scelte si apriva schiacciato la prima volta; un tradimento scoperto salvava un rapporto a metà e bloccava gli incontri di quel quarto d'ora.
- **Prova:** test 397 su 397. Simulazione di 104 settimane sul mondo 20261202, prima della correzione sui tradimenti: banca da 60.000 a 106.200 €, utile tra 220 e 910 € nelle settimane controllate, 4 famiglie con il mutuo, 2 che non hanno ripagato un prestito, 60 lavoratori, indice dei prezzi 1,30. Nessun soldo creato. Pagamento delle multe, mora, ricorsi, mutuo e pignoramento del giocatore provati chiamando le funzioni del gioco; i tre menu visti a schermo.
- **Cosa manca:** il giocatore ha un solo portafoglio, senza contanti e conto separati, quindi sulla sua spesa non paga prelievi; la cassa della banca cresce e l'utile non ha altra destinazione; un solo mondo provato.

## D-115 — Primi arredi disegnati
- **Data:** 2026-12-07 · **Stato:** in vigore, approvato dal committente.
- **Decisione:** letto, armadio e frigorifero della casa del giocatore, generati con Gemini e riportati a pixel reali, sostituiscono i rettangoli colorati. Una zona elenca i suoi arredi in `furniture` (immagine, celle, pavimento sotto); le celle devono essere già solide, quindi urti e interazioni non cambiano. L'armadio e il frigorifero sono accorciati per stare in proporzione con le persone e il muro. Tolto il pezzo d'armadio isolato a destra.
- **Profondità:** persone e arredi si disegnano in ordine di altezza sullo schermo, in tutte le zone: chi sta dietro è coperto.
- **Prova:** test 398 su 398, autotest 54 su 54, casa vista a schermo con il giocatore davanti al letto e dietro il frigorifero.
- **Cosa manca:** tavolo, sedia, tappeto, pianta, cucina, muri e pavimento della casa; tutti gli altri interni, che usano ancora i rettangoli. I pixel degli arredi sono circa il doppio di quelli dei personaggi.

## D-116 — Casa del giocatore tutta disegnata
- **Data:** 2026-12-07 · **Stato:** in vigore, richiesto dal committente.
- **Decisione:** anche tavolo, sedia, pianta, cucina, tappeto, parquet e pareti della casa del giocatore sono disegni fatti con Gemini. Un arredo può avere una larghezza propria (`width`), per stare in proporzione con gli altri. Il tappeto è un arredo piatto (`flat`): sta sotto le persone e solo su celle calpestabili. `surfaces` dà alla zona le immagini di pavimento e muri; il muro mostra la parete dove sotto c'è la stanza, altrove un colore pieno. Urti e interazioni non cambiano.
- **Prova:** test 400 su 400, autotest 54 su 54, casa vista a schermo.
- **Cosa manca:** la porta di casa è ancora un rettangolo; tutti gli altri interni usano ancora i rettangoli. Lavello, sedia, tavolo e pianta non si usano.

## D-117 — Bar Al Campanile disegnato
- **Data:** 2026-12-07 · **Stato:** in vigore, richiesto dal committente.
- **Decisione:** scaffale delle bottiglie, bancone con macchina del caffè e vetrinetta, tavolini e sedie del bar sono disegni fatti con Gemini; piante, parquet e pareti sono quelli della casa. Un arredo si può specchiare (`flip`). `surfaces` può avere anche una porta (`door`): la usano il bar e la casa del giocatore, e se ne vede solo la metà alta. La pianta del locale, gli urti e le interazioni non cambiano.
- **Prova:** test 400 su 400, autotest 54 su 54, bar visto a schermo con il giocatore davanti e dietro il bancone.
- **Cosa manca:** gli altri interni usano ancora i rettangoli. Nessuno si siede sulle sedie. I due tavolini sono uguali. La metà bassa della sala è vuota. I pixel di scaffale e bancone sono più fini di quelli degli altri arredi.

## D-118 — Visite nelle case degli abitanti, con arredi riusati
- **Data:** 2026-12-07 · **Stato:** in vigore. Il committente ha chiesto le case e di lavorare in ottica lean: meno sprite possibile, riusando quelli che ci sono. La regola per entrare è una scelta di Claude.
- **Decisione:** le 14 case private hanno un solo interno, `int_casa_abitanti`, fatto tutto con immagini già esistenti. Chi bussa sceglie il campanello di una famiglia. Apre un adulto che è in casa, tra le 8 e le 22, se conosce il giocatore abbastanza e non lo vede male (stesse soglie del numero di telefono). Dentro c'è solo chi di quella famiglia è in casa. Quando non c'è più nessuno che aprirebbe, o alle 22, la visita finisce davanti alla porta. Il salvataggio durante una visita riporta alla porta. Soglie e testi in `visits.json`.
- **Prova:** test 404 su 404, autotest 54 su 54; provati a schermo campanelli, rifiuto a uno sconosciuto, ingresso, uscita dalla porta e fine visita alle 22.
- **Cosa manca:** entrare di nascosto; gli appartamenti sopra Portici e Via Roma; case diverse tra loro. Chi è in casa si vede ancora in strada davanti alla porta, come prima.

## D-119 — I sogni del giocatore
- **Data:** 2026-12-07 · **Stato:** in vigore. Il committente ha scelto i sogni come scopo della partita; i quattro sogni, i passi e le soglie sono una scelta di Claude.
- **Decisione:** dopo aver creato il personaggio il giocatore può scegliere un sogno: una casa sua, la persona giusta, un'attività che regge, farsi benvolere. Ogni sogno ha tre o quattro passi, letti da soldi, lavoro, case, attività, relazioni e reputazione che il gioco ha già. L'ultimo passo è il sogno: chi eredita una casa senza avere un lavoro l'ha realizzato lo stesso. Dalla tasca si vede a che punto si è e cosa aiuta, e si cambia o si lascia il sogno senza perdere nulla. Il risveglio ricorda il passo attuale. Quando un sogno si realizza la partita continua e se ne può scegliere un altro. Passi, soglie e testi in `dreams.json`.
- **Salvataggi vecchi:** partono senza sogno; si sceglie dalla tasca.
- **Prova:** test 408 su 408, autotest 54 su 54; visti a schermo scelta, passi, tasca, risveglio e sogno realizzato (la casa, aggiunta a mano per la prova).
- **Cosa manca:** i sogni non sono stati giocati dall'inizio alla fine, quindi le soglie sono da tarare. Un sogno realizzato si scopre al risveglio o aprendolo dalla tasca, non sul momento. Gli abitanti non ne parlano e non hanno sogni loro.
- **Epilogo (2026-12-15, scelto dal committente):** ogni sogno realizzato apre una schermata con la data, una riga su com'è la vita adesso e due scelte: un altro sogno, oppure continuare a vivere a Borghetto, che non cambia nulla. Al quarto resta solo la seconda. I passi non si elencano, perché l'ultimo può arrivare senza gli altri. Le settimane dell'attività si dicono solo sotto i 700 giorni: le attività dei salvataggi precedenti a D-179 partono da 700 giorni non veri. Al risveglio l'epilogo viene prima del messaggio del mattino, che si legge dopo. Il sogno si segna come realizzato solo quando l'epilogo sta per apparire: chi chiude il gioco durante la dissolvenza lo ritrova aperto. Nessun dato nuovo nei salvataggi: chi chiude con l'epilogo a schermo non lo rivede. Limite noto: l'orologio non si ferma, quindi se l'epilogo resta aperto fino alle 3 il messaggio del mattino in attesa è sostituito da quello del nuovo risveglio; se si chiude il gioco con l'epilogo aperto, quel messaggio non ricompare. Test 742 su 742, autotest 54 su 54.

## D-120 — Eventi del paese
- **Data:** 2026-12-07 · **Stato:** in vigore. Il committente ha detto di procedere con gli eventi; il catalogo e i numeri sono una scelta di Claude.
- **Decisione:** al risveglio un regista decide se quel giorno succede qualcosa in piazza, al massimo un evento. Quattro feste tornano ogni anno: Carnevale, festa del paese, vendemmia, auguri di Natale. Gli altri nascono dallo stato del paese: una colletta se una famiglia è in difficoltà, un'assemblea dopo almeno due reati in due mesi, le pulizie in un giorno festivo, più di rado un guasto all'acquedotto. Tra un evento e il successivo passano almeno due settimane, feste escluse. Ci va chi è libero a quell'ora; i minori solo con un adulto di casa. Le famiglie con qualche risparmio spendono alla festa o danno alla colletta; il Comune paga la riparazione.
- **Il giocatore:** il messaggio del risveglio dice che cosa c'è e a che ora. Vicino alla fontanella il pulsante diventa "Partecipa", una volta per evento: passa del tempo, conosce alcuni dei presenti e a volte se ne parla in paese. Dati in `town_events.json`. Nessun disegno nuovo.
- **Testimoni:** all'aperto ogni gesto del giocatore era visto da tutte le persone presenti sulla mappa, anche lontane. Ora solo da chi è entro 10 celle (`sight_cells`).
- **Prova:** test 413 su 413, autotest 54 su 54; festa provata a schermo. Simulazione di circa un anno e mezzo: 15 eventi, tutti i tipi visti, totale dei soldi invariato. Il guasto, uscito due volte, è stato poi reso più raro.
- **Cosa manca:** la piazza non cambia aspetto durante le feste; gli abitanti non parlano dell'evento, solo di quello che ci ha fatto il giocatore; niente maltempo; i turisti non partecipano.

## D-121 — I sogni degli abitanti
- **Data:** 2026-12-07 · **Stato:** in vigore. Il committente ha chiesto i sogni degli abitanti; i cinque sogni, gli aiuti e i numeri sono una scelta di Claude.
- **Decisione:** gli adulti del paese possono avere un sogno, uno alla volta, legato alla loro vita: trovare lavoro, comprare casa, trovare l'amore, aprire un'attività, fare pace con qualcuno. Il sogno spinge un po' le regole che c'erano già (assunzioni, acquisto della casa, coppie, nuove attività) e chi vuole fare pace si ammorbidisce ogni settimana. I minori e i turisti non ne hanno.
- **Il giocatore:** nel dialogo può chiedere "Che cosa sogni?". Chi lo conosce abbastanza risponde, e il giocatore può dare una mano una volta al giorno: soldi, una buona parola, una presentazione, fare da paciere. Il sogno confidato resta nella scheda; quando si avvera, il risveglio lo racconta. Dati in `goals.json`.
- **Prova:** test e autotest passati; i cinque aiuti e i rifiuti provati con uno script. Simulazione di 53 settimane senza l'intervento del giocatore: nessun errore, totale dei soldi invariato, 83 sogni avverati (76 paci, 3 attività, 2 amori, 1 casa, 1 lavoro).
- **Cosa manca:** fare pace è troppo comune: a fine anno era il sogno di 45 persone su 86. Il pannello dell'aiuto copre la frase dell'abitante. Gli abitanti non parlano tra loro dei sogni.

## D-122 — Il diario
- **Data:** 2026-12-07 · **Stato:** in vigore. Il committente ha chiesto un diario con le missioni, un resoconto di tutto, una parte in stile Pokédex e un posto dove sviluppare i piani. La forma delle quattro pagine è una scelta di Claude.
- **Missioni:** il sogno del giocatore con i passi, l'evento di oggi, il lavoro, le multe, le promesse e i sogni che gli abitanti gli hanno confidato.
- **Resoconto:** quello che è successo, giorno per giorno, dal più recente: notizie del risveglio, soldi e persone conosciute, lavoro, banca, eventi, aiuti, amori. Si tengono le ultime 400 righe.
- **Persone:** un riquadro numerato per ogni abitante. Chi non è stato incontrato è "???"; gli altri mostrano la figura, il nome se lo si sa e quante notizie si hanno su quattro. Toccandoli si apre la scheda. Nessun disegno nuovo.
- **Piani:** il giocatore scrive un titolo e dei passi e li spunta. Al massimo 12 piani da 12 passi. Il gioco non li legge e non li controlla.
- **Comandi:** pulsante "Diario" o tasto J. Mentre è aperto il tempo di gioco è fermo.
- **Salvataggi vecchi:** partono con il diario vuoto; il resoconto comincia da adesso.
- **Prova:** test 425 su 425, autotest 54 su 54; le quattro pagine viste a schermo con testo normale e al 200%.
- **Cosa manca:** i piani interpretati dall'IA previsti dal GDD. Non c'è una ricerca per nome. I turisti non compaiono tra le persone. Il resoconto non registra acquisti, chiacchiere e regali.

## D-123 — Paese e interni disegnati, passo e seduti
- **Data:** 2026-12-07 · **Stato:** in vigore. Il committente ha chiesto di controllare i disegni nuovi e inserirli.
- **Interni:** i 14 rimasti hanno pavimento, pareti e arredi. Un arredo può ripetersi (`repeat`), stare appoggiato su un altro (`lift`) e fare da posto a sedere (`seat`). Una zona può avere due pavimenti (`floors`).
- **Esterno:** `street_view.gd` disegna terreno, tetti, facciate, porte, alberi, siepi, filari e cartelli partendo dalle caselle della mappa. Mappa, collisioni e porte non cambiano. Le facciate guardano in basso; una porta su un altro lato si vede come un piccolo ingresso sul tetto.
- **Passo:** due pose che si alternano, ferme con il movimento ridotto. Le ricava `build_villager_sheet.py` dai corpi già nel foglio, perché le immagini in `persone/passo/` hanno le donne con i capelli e nel gioco i capelli sono uno strato a parte.
- **Seduti:** chi è in un edificio senza una postazione di lavoro prende il posto libero più vicino. Oggi succede in chiesa e su una sedia del bar.
- **Prova:** test 427 su 427, autotest 54 su 54; 15 interni e 8 punti del paese visti a schermo, 60 fotogrammi al secondo sul PC. La chiesa piena è stata provata mettendo le persone a mano.
- **Cosa manca:** in chiesa si siedono dando le spalle all'altare, perché panca e posa esistono solo di fronte. Il giocatore non può sedersi. Alla panca della piazza, a scuola e in sala d'attesa non si siede nessuno. Il parcheggio è senza auto: le caselle sono calpestabili. Non provato su telefono.

## D-124 — Secondo gruppo di disegni
- **Data:** 2026-12-07 · **Stato:** in vigore. Completa D-123: risolve la chiesa di spalle, la scuola senza posti e il parcheggio vuoto.
- **Seduti:** un posto ha un verso (`front`, `back`, `right`, `left`) e la persona usa la posa corrispondente. In chiesa guardano l'altare e la panca li copre fino alla testa. A scuola ci sono 6 posti, al bar 4.
- **Interni:** altare e crocifisso in chiesa, lavagna a scuola, letti singoli in ambulatorio e rifugio, sbarre di lato nelle celle, vetrina per panificio e macelleria.
- **Strada:** cinque mezzi fermi nel parcheggio (due auto colorate, una bianca, taxi, camion) e 11 lampioni, tutti solidi. Filari con l'uva, porte laterali sulle case, portone ad arco alla cantina.
- **Bancarelle:** due, in piazza, solo durante le feste. Se il giocatore è sul posto, aspettano che si sposti.
- **Mappa:** auto e lampioni sono stati aggiunti a mano in `ext_borghetto.json`. `tools/mapgen/borghetto_exterior.py` è rimasto indietro: se lo si lancia, li cancella.
- **Prova:** test 427 su 427, autotest 54 su 54; interni, strada e bancarelle visti a schermo, 60 fotogrammi al secondo sul PC. Chiesa piena e festa sono state provate forzandole con uno script.
- **Cosa manca:** i lampioni non fanno luce di notte. Taxi e camion non si muovono. Nessuno si sdraia a letto, quindi le pose sdraiate non sono usate. I posti a scuola sono pochi per gli alunni. In chiesa dei bambini piccoli si vede solo la cima della testa. Le porte sul lato alto delle case restano piccoli ingressi sul tetto. Il giocatore non può sedersi. Non provato su telefono.

## D-125 — Animali
- **Data:** 2026-12-07 · **Stato:** in vigore. Il committente ha chiesto di inserire gli animali disegnati.
- **In strada:** tre gatti (piazza, casa del giocatore, vigna) e due cani (un cortile a sud, il rifugio). Camminano attorno al loro posto, evitano la strada e le porte e si siedono. Con il movimento ridotto restano seduti. Posti e colori sono in `animals` nel file della zona.
- **Al chiuso:** due cani e un gatto nei box del rifugio, davanti alle sbarre perché dietro non si distinguevano; un coniglio in gabbia sul bancone del negozio di animali.
- **Prova:** test 428 su 428, autotest passato; animali visti a schermo, tranne il gatto nero della vigna.
- **Cosa manca:** sono solo scena. Non hanno padrone, non si accarezzano, non si adottano né si comprano, e gli abitanti non li notano. Si vedono anche di notte. Le zampe non si muovono: c'è un solo disegno in piedi.

## D-126 — Contrabbando di animali protetti
- **Data:** 2026-12-07 · **Stato:** in vigore, senza i disegni degli animali. Il committente vuole animali leggendari solo in situazioni speciali, come il contrabbando, e li ha scelti "rari ma veri". Specie e regole sono una scelta di Claude.
- **Chi:** solo i personaggi dei giocatori possono attivarlo (regola del committente). Gli abitanti non fanno mai contrabbando.
- **Animali:** lupo, lince, aquila reale, cervo bianco. Non si vedono mai in giro.
- **Quando:** solo se il giocatore lo propone a voce a un abitante, con una frase che dice l'intenzione e l'animale ("Ti va di fare contrabbando di un lupo?"). Il gioco non offre mai niente da solo (regola del committente).
- **Chi risponde:** un adulto poco onesto (fino a 35) che conosce il giocatore (familiarità da 20) passa parola e subito scrive un numero sconosciuto, al massimo una volta ogni 84 giorni del paese. Chi è molto onesto (da 65) e gli agenti si indignano e la voce gira. Gli altri non vogliono saperne. Un minore non capisce e non succede niente.
- **Scelte:** denunciare, rifiutare o accettare. L'offerta scade al risveglio dopo. Chi accetta ha una cassa in casa e due notti per consegnarla al camion del parcheggio, dalle 21 alle 3, per 900-2.000 euro. Può sempre chiamare il rifugio e far salvare l'animale.
- **Rischi:** a ogni risveglio i vicini possono sentire l'animale (15%). Alla consegna può denunciare un adulto entro 10 celle, secondo la sua onestà; un agente lo fa sempre. Chi è in casa non conta. Scoperti: multa di 3.000 euro, 48 ore reali di cella con la regola di D-108, voci in paese, animale al rifugio per un po'. Chi denuncia o salva l'animale guadagna stima.
- **Minori:** non denunciano e non imparano la storia come testimoni.
- **Prova:** test 434 su 434, autotest 54 su 54. Proposta, offerta, cassa, consegna pagata e rifugio provati a schermo con uno script; multa e scoperta dai vicini solo con lo script. Il totale dei soldi non cambia.
- **Disegni:** lupo, lince, aquila e cervo bianco sono arrivati il 2026-12-07 (`assets/sprites/furniture/`) e il gioco li usa al posto della cassa.
- **Limiti:** dopo le 23 le strade sono quasi vuote, quindi il rischio vero è tenere la cassa in casa. Il giocatore non si vede mentre porta la cassa.

## D-127 — I piani del diario che si realizzano

- **Richiesta:** un diario "dove si sviluppano i piani". Finora i piani erano solo appunti (D-122).
- **Come funziona:** se il titolo di un piano parla di festa, torneo, pulizia, colletta o assemblea, il diario offre "Organizza". Il giocatore chiede una mano agli abitanti, con il pulsante nel dialogo o scrivendo, anche al telefono. Quando ci sono abbastanza persone fissa il giorno e paga, se serve: 200 euro per la festa, 60 per il torneo, 30 per la pulizia. L'evento succede al risveglio dopo. La pulizia aspetta un giorno di festa, la colletta una famiglia in difficoltà, e le ricorrenze del paese hanno la precedenza.
- **Chi aiuta:** solo adulti, un tentativo al giorno a testa. Contano confidenza, simpatia, reputazione e un tratto del carattere diverso per ogni progetto. Chi aiuta è tra i primi a venire, se è libero.
- **Conseguenze:** chi organizza e partecipa guadagna stima. Chi organizza e non si presenta la perde. Lo stesso evento non si ripete per 56 giorni del paese; un solo progetto alla volta.
- **Riuso:** nessun disegno nuovo. I progetti usano gli eventi di D-120, con due eventi in più (torneo e festa) che accadono solo se li organizza il giocatore. Nessuna IA: il titolo si riconosce dalle parole.
- **Prova:** test 439 su 439, autotest 54 su 54. La festa è stata provata con uno script su una copia del salvataggio: 13 persone chieste, 6 sì, 28 in piazza, totale dei soldi invariato; provata anche l'assenza. Gli altri quattro progetti sono coperti solo dai test.
- **Limiti:** gli altri piani restano appunti. Cancellare un piano già pagato annulla l'evento e i soldi sono persi. Gli abitanti organizzano progetti propri da D-130.

## D-128 — Chi è al chiuso non sta in strada

- **Richiesta:** il committente ha chiesto di togliere dalla strada chi è in casa. La prova a schermo ha mostrato che la folla accanto alla piazza era invece la clientela del bar, disegnata davanti alla porta. Claude ha esteso la regola a ogni edificio con un interno.
- **Decisione:** nel paese si disegna solo chi è all'aperto o in cammino. Chi va da una porta a un'altra, per esempio da casa al lavoro, si vede lungo il tragitto. Nelle case private si suona il campanello (D-118), negli altri edifici si entra. La cantina non ha un interno, quindi chi ci lavora si vede ancora fuori.
- **Corretto:** quando il tempo salta, per esempio partecipando a un evento, gli abitanti sono subito al posto giusto. Prima restavano fermi fino al quarto d'ora dopo.
- **Effetto:** strade più vuote nelle ore tranquille.
- **Prova:** test 440 su 440, autotest 54 su 54; provato a schermo a ore diverse e durante una festa.
- **Cosa mancava, risolto in D-129:** al risveglio molti hanno fame e vanno al bar insieme, 63 alle 7 in una prova. Chi abita sopra Portici e Via Roma, quando è in casa, si vede ancora dentro il negozio sotto.
## D-129 — Posti limitati e appartamenti sopra i negozi

- **Posti:** nel tempo libero bar, spesa, negozi, piazza e passeggiate accettano un numero massimo di persone (`room` in `needs.json`; 16 al bar). Chi non trova posto sceglie altro. La precedenza gira a ogni quarto d'ora.
- **Appartamenti:** tre campanelli in strada, per Portici nord, Portici sud e Via Roma. Si visita come nelle altre case (D-118). Chi è nel suo appartamento non si vede più nel negozio sotto, a meno che ci lavori.
- **Prova:** al bar, alle 7, 16 persone in un giorno festivo e 5 in uno feriale; prima se ne erano contate 63. I tre campanelli rispondono; una visita completa provata a Portici nord.
- **Limiti:** i campanelli non hanno un disegno, si vede solo il pulsante.

## D-130 — Gli abitanti organizzano eventi

- **Decisione:** nei giorni senza altri eventi c'è il 15% di probabilità che un adulto con il carattere adatto organizzi uno dei progetti di D-127, mai la sfiducia. Paga la sua famiglia, solo se le restano almeno 1.000 euro. Vale la stessa attesa di 56 giorni.
- **Giocatore:** il messaggio del mattino dice chi organizza. Chi partecipa guadagna simpatia con quella persona.
- **Prova:** un anno simulato senza giocatore, con 3 feste e 2 tornei nati dagli abitanti; totale dei soldi invariato.
- **Limiti:** l'abitante non cerca aiutanti e non ha preparativi visibili.

## D-131 — Sindaco, elezioni e sfiducia

- **Origine:** GDD §18.2 e scenario "sfiducia al sindaco" di §18.8. Prima il sindaco non esisteva.
- **Sindaco:** un abitante tra 30 e 75 anni, oltre al suo lavoro, con un'indennità pagata dallo Stato. Il mandato dura 5 anni del paese. Le prime elezioni arrivano dopo 84-167 giorni del paese.
- **Elezioni:** votano tutti gli adulti, ognuno per chi gli piace di più. Il giocatore si candida allo sportello del Municipio nei 28 giorni prima e chiede il voto parlando con la gente.
- **Giocatore sindaco:** una delibera per giorno giocato, pagata dal Comune: festa, aiuto a una famiglia o strade. Perde la carica con una reputazione molto bassa o dopo un arresto, e può dimettersi.
- **Sfiducia:** è un progetto del diario. Servono almeno 12 firme; quelle in più aiutano, come prendere la parola e i reati recenti in paese. Firma più volentieri chi non ama il sindaco. Il sindaco se la prende con il giocatore. Se la sfiducia passa si vota dopo 14 giorni e chi è caduto non si ricandida subito.
- **Prova:** test 444 su 444, autotest 54 su 54. Su una copia del salvataggio: 12 firme e discorso, respinta con 36 voti su 93; 34 firme e discorso, approvata con 80 su 93. Un anno simulato con un'elezione; totale dei soldi invariato. La carica del giocatore è stata assegnata dallo script: vincere le elezioni è coperto dai test.
- **Limiti:** la sfiducia è troppo facile per chi chiede la firma a tutto il paese, anche da sconosciuto. Non ci sono partiti, programmi o consiglieri. "Sistema le strade" dà solo stima, la mappa non cambia. Tutto a regole, senza IA.
## D-132 — Attività in casa propria

- **Richiesta:** il committente ha ricordato che un giocatore o un abitante può aprire un'attività dentro una sua casa.
- **Tipi:** sartoria, parrucchiere, lezioni private, dolci fatti in casa, cartomante. Niente affitto né dipendenti, attrezzatura da 100 a 900 euro più 300 euro in cassa; l'avvocato si paga come per le altre aperture.
- **Giocatore:** si apre dal Municipio, in casa sua o in un appartamento vuoto di sua proprietà. I clienti arrivano solo se ci lavora 3 ore, nei feriali tra le 9 e le 19: al tavolo di casa, o dalla porta dell'appartamento. L'appartamento occupato dall'attività non si affitta. Se viene venduto, l'attività chiude.
- **Abitanti:** comincia chi è disoccupato, possiede la casa in cui vive e ha ambizione almeno 40. Prende 120 euro a settimana più l'utile. Massimo 6 in paese. Il campanello mostra l'attività, e negli orari di lavoro si entra anche senza conoscersi.
- **Prova:** test 446 su 446, autotest 54 su 54. Giocatore e visita da cliente provati su una copia del salvataggio: con 3 ore di lavoro la cassa è salita di circa 144 euro, senza lavoro scende di circa 60 a settimana per le spese del conto. In un anno simulato un abitante apre una sartoria e resta aperto fino alla fine; totale dei soldi invariato.
- **Cosa manca:** comprare il servizio entrando come cliente, clienti visibili in casa, aprire in casa bar, negozi o altri tipi pensati per i locali.

## D-133 — Combattimento

**Richiesta.** Un pulsante a schermo per attaccare. Pugni di base, arma bianca se è in mano, mira automatica con l'arma da fuoco. Con più bersagli, la direzione del movimento sceglie quello voluto. Gli spari si decidono con un dado: X per giocatori e abitanti, 1,25X per la polizia.

**Scelte.**

- X vale 50%, quindi la polizia colpisce al 62,5%. I valori sono in `combat.json`.
- Il pulsante Attacca (tasto F) compare solo se c'è un bersaglio a portata e porta il suo nome. Un cerchio giallo segna il bersaglio quando si ha un'arma in mano o la lotta è cominciata.
- Pugni e coltello colpiscono sempre, da vicino. Solo gli spari tirano il dado. Muri, alberi e auto fermano la mira.
- Ognuno ha 100 punti salute: i pugni ne tolgono 12, il coltello 30, la pistola 40, il fucile 50.
- Nessuno muore. Chi arriva a zero va al poliambulatorio: gli abitanti fino al risveglio successivo, il giocatore per due ore.
- Chi è impulsivo reagisce, gli altri scappano. Un adulto su cento circa ha una pistola e la usa solo per difendersi.
- I poliziotti entro dieci celle intervengono. Sparano solo se il giocatore ha un'arma in mano, altrimenti lo raggiungono e lo arrestano.
- Ogni aggressione porta multa, ore in cella e cattiva fama, anche senza polizia in vista. Con l'arresto sul posto le armi sono sequestrate.
- Il coltello si prende a casa, accanto al frigorifero. Il fucile si compra al Municipio con il porto d'armi, se non ci sono multe o denunce aperte e la fama non è cattiva.
- I minorenni non sono mai bersagli, non combattono e non fanno da testimoni.

**Manca.** Gli abitanti non attaccano per primi e non lottano tra loro con queste regole. Non ci sono munizioni né animazioni dei colpi. Le icone delle armi (`item_*`) non sono ancora usate.

## D-134 — Le auto nuove nel gioco

Il taxi e il camion restano al loro posto nel parcheggio, perché il camion serve al contrabbando. Gli altri tre posti mostrano a rotazione, ogni giorno, le undici auto viste di lato. In autosalone ci sono Fulmine, Executive e R6, in officina la Mini. Sono solo scenario: non si comprano e non si guidano.

## D-135 — Circoli, clan e racket

**Scopo.** Il mattone "gruppo" del GDD (§18.2) e lo scenario del racket (§18.8), da menu.

**Scelte.**

- Il giocatore guida un solo gruppo alla volta e lo fonda dalla Tasca. Invita le persone parlando con loro.
- Circolo: ognuno paga una quota a ogni risveglio, vuole più bene al giocatore e lo aiuta sempre nei progetti. La cassa serve per le cene al bar. Se il circolo si scioglie, i soldi tornano agli iscritti.
- Clan: entra solo chi è poco onesto e conosce bene il giocatore. Chi è molto onesto, e ogni poliziotto, denuncia la proposta.
- Con almeno due complici si può chiedere il pizzo a chi lavora in un negozio. Più complici, o un'arma in mano, fanno più paura. Chi rifiuta può denunciare.
- A ogni risveglio i negozi pagano 80 euro, adeguati ai prezzi, se restano con abbastanza soldi. La somma si divide tra giocatore e complici. Ogni negozio e ogni complice può parlare.
- Se il clan viene scoperto finisce, con multa, 96 ore di condanna e cattiva fama. Scioglierlo dopo una denuncia non salva.
- Gli abitanti possono fondare un circolo, raramente, e il giocatore può iscriversi. Non fondano mai clan: come per il contrabbando, parte solo dal giocatore.
- Solo adulti, in ogni ruolo.

**Verifica.** Un anno simulato: il totale dei soldi resta uguale e un abitante fonda un circolo, che arriva a dodici iscritti.

**Manca.** Ritrovi visibili dei gruppi, ruoli e gerarchia, rapporti tra gruppi. Il nome del gruppo non si sceglie. La somma chiesta ai negozi è fissa.

## D-136 — Comprare i servizi delle attività in casa

- **Come:** si suona, si entra negli orari di lavoro e si parla con chi gestisce l'attività. Il prezzo segue i prezzi del paese e va in cassa all'attività. Il servizio fa passare il tempo.
- **Sartoria:** vestito nuovo in cinque colori. **Parrucchiere:** nuovo colore di capelli. Sono visibili sul personaggio e restano nel salvataggio.
- **Lezioni:** per quel giorno la gente ascolta più volentieri (10 punti di simpatia in più per richieste, inviti e voti).
- **Dolci:** un vassoio da mangiare o regalare. **Cartomante:** rivela il sogno vero di un adulto del paese.
- **Errore corretto:** una persona sconosciuta che entrava come cliente veniva accompagnata alla porta subito dopo.
- **Manca:** clienti visibili nelle case. Gli abitanti spendono già in queste attività con la spesa settimanale (D-132).

## D-137 — Meteo e particelle

- **Contesto:** il gioco non aveva effetti in movimento. Il committente ha scelto di partire da fumo, pioggia e polvere dei passi.
- **Meteo:** sereno, pioggia o neve, a blocchi di quattro ore, estratti dal seme del mondo e dalla data con le probabilità di ogni mese (`weather.json`). Non si salva nulla. Per ora è solo visivo.
- **Camini:** uno o due sulle case con il tetto abbastanza profondo. Da ottobre a marzo, la mattina e la sera, fuma circa il 70% dei camini.
- **Passi e colpi:** polvere sotto i piedi del giocatore, schizzi se piove, neve se nevica. Scintille quando un colpo va a segno.
- **Tecnica:** solo `CPUParticles2D`, senza programmi esterni. Con i movimenti ridotti non si muove niente: pioggia e neve restano come velo di colore.
- **Prova:** 457 test su 457, autotest 54 su 54. Immagini controllate con sereno, pioggia e neve; 144 fotogrammi al secondo sul computer di sviluppo. Per vederli: `--show-weather=rain` o `snow`.
- **Manca:** prova sul telefono, neve a terra, ombrelli, effetti del meteo su abitanti e turisti, polvere sotto gli abitanti.

## D-138 — Arredi e oggetti nuovi nel gioco

- **Negozi e uffici:** forno, giornali, fiori, poltrone e specchio dal parrucchiere, manichino e macchina da cucire, forgia, ponte dell'officina, banchi da falegname, cassaforte, lavandini, microfono della radio. Televisore al bar e in casa del giocatore, divano nelle case visitate, gabinetto nelle celle.
- **All'aperto:** nuova casella solida `prop`, con gli arredi scritti nella mappa come nelle stanze. Bacheca, campanelli, giornali, botti, torchio e cassa in cantina, lapidi accanto alla chiesa, bicicletta, scooter, auto della polizia e ambulanza.
- **Secondo il momento:** bara durante un funerale, urna in campagna elettorale, culla nelle case con un bambino fino a 2 anni, palco e tavola imbandita alle feste.
- **Bacheca:** dice l'evento del giorno e la data delle elezioni.
- **Menu:** icone per merci, regali e armi.
- **Non usati:** vestiti (solo icone), quasi tutti gli attrezzi, festone. Serve prima una funzione di gioco.

## D-139 — Il meteo cambia cosa fa la gente

- **Riparo:** con pioggia o neve chi è fuori senza lavorare (piazza, portici) va al bar se è aperto e se è adulto (40%), resta fuori (20%) o va a casa. I turisti, che qui non hanno casa, spariscono dalla strada. Ognuno decide una volta per blocco di quattro ore.
- **Feste:** si fanno lo stesso, la folla resta in piazza.
- **Ombrelli:** li apre chiunque sia all'aperto, anche il giocatore se non ha un'arma in mano.
- **Turisti:** una settimana più piovosa del solito per la stagione ne porta meno, una più asciutta di più. In media il totale non cambia.
- **Prova:** 459 test su 459, autotest 54 su 54.
- **Manca:** battute sul tempo, raccolto della vigna, malanni da freddo.

## D-140 — Il taxi per abitanti e turisti

- **Chi lo prende:** adulti e turisti che si spostano tra due posti ad almeno 12 caselle. Probabilità per spostamento: 4%, 25% dai 70 anni in su e per i turisti. Doppia con pioggia o neve, più bassa se il paese è caro.
- **Soldi:** stessa tariffa del giocatore (D-106), dalla famiglia del passeggero a quella del tassista. Paga solo chi ha in cassa almeno 20 corse. I turisti pagano con soldi di fuori.
- **In strada:** il passeggero cammina fino all'auto e sale. Il taxi segue le strade, lo lascia vicino alla meta e torna al parcheggio. Una corsa alla volta. Se il giocatore è al chiuso si muovono solo i soldi.
- **Disegni:** `taxi_front` e `taxi_back` ricavati dall'utilitaria, colorata di giallo.
- **Prova:** in cinque giorni simulati 7 corse con il sereno e 27 con la pioggia continua. 461 test su 461, autotest 54 su 54.
- **Manca:** il tassista visibile alla guida; la chiamata del giocatore non aspetta che il taxi sia libero. Contano solo le corse del giorno giocato, non quelle degli altri giorni della settimana.

## D-141 — Veicoli in scala con le persone

- **Richiesta del committente:** proporzioni reali e posizione corretta.
- **Scala:** un adulto di 1,72 m è alto 24 px, quindi 14 px per metro. Prima un'auto era lunga 31 px, cioè circa 2,2 m.
- **Misure:** auto larghe da 1,7 a 2,2 m secondo il modello, taxi 4,4 m, auto della polizia 4,2 m, ambulanza 5,3 m, camion 4,6 m, bicicletta e scooter circa 1,8 m.
- **Parcheggio:** auto di muso o di coda, una per posto tra le righe. Il camion occupa due posti, quindi i mezzi fermi sono quattro e non cinque.
- **Altri posti:** ambulanza accanto al poliambulatorio, polizia a bordo strada davanti al municipio, tre auto in scala nell'autosalone, auto sollevata tra le colonne del ponte in officina.
- **Limite:** case e strade restano piccole rispetto alle persone, come prima.

## D-142 — Il contro-ricatto

- **Decisione:** chi ha pagato un ricatto al giocatore (D-100) e ha onestà sotto 60, invece di denunciarlo, può ricattarlo a sua volta. A ogni risveglio la probabilità è 60 meno l'onestà. Chiede una volta e mezza i soldi pagati, con un messaggio sul telefono. Una richiesta alla volta.
- **Risposte:**
  - pagare: finita lì, ma chi ha onestà sotto 25 può chiedere una seconda volta;
  - non rispondere, o lasciar passare la notte: 70% di denuncia (D-101), altrimenti lascia perdere;
  - "Se parli tu, parlo anch'io", solo se la relazione segreta dura ancora: chi è timido cede più spesso, gli altri denunciano.
- **Corretto:** il messaggio di denuncia per ricatto o minacce veniva coperto da quello del risveglio. Ora è tra le notizie del mattino.
- **Prova:** 463 test su 463, autotest 54 su 54. Risposte provate sul mondo vero: pagamento, rifiuto, silenzio e "parlo anch'io" respinto.
- **Manca:** ricatto per altri segreti; abitanti che si ricattano tra loro.

## D-143 — In cella

- **Decisione:** l'arresto del giocatore non salta più le ore di pena. Il giocatore finisce nella seconda cella del Municipio, con le sbarre chiuse, e il tempo scorre normale. La durata si calcola come prima.
- **In cella:** dalla branda si può aspettare, parlare con chi è nell'altra cella o chiamare la guardia. Il telefono è in custodia, non si combatte e le ore non contano come lavoro.
- **Uscita:** all'ora prevista il giocatore è davanti al Municipio. Se prima arrivano le 3 di notte, si sveglia in cella; se la pena finisce tra le 3 e le 7, si sveglia a casa.
- **Arresto di sera:** si va subito in cella. Prima ci si svegliava a casa e la pena partiva all'alba.
- **Salvataggio:** la fine della pena è salvata (`jail_until`).
- **Corretto:** errore in console quando un abitante spariva prima di rispondere in un fumetto.
- **Prova:** 463 test su 463, autotest 54 su 54. Provati sul mondo vero: arresto di giorno e di sera, sbarre, telefono, attesa, rilascio di notte, arresto all'alba.
- **Manca:** avvocato, cauzione, visite, fuga.

## D-144 — Avvocato e cauzione

- **Avvocato:** dalla cella (D-143) si chiama l'avvocato del paese, dalle 8 alle 20, una volta per arresto. Costa un quinto della sua paga settimanale, quindi segue il mercato del lavoro. Nel 60% dei casi la pena rimasta si dimezza.
- **Cauzione:** 20 euro per ogni ora reale di pena rimasta, per l'indice dei prezzi. Si esce subito. I soldi tornano al risveglio, ma un nuovo arresto prima di allora li fa perdere.
- **Reati gravi** (72 ore o più: armi, pizzo): niente cauzione, se l'avvocato non la ottiene.
- **Nota:** in Italia la cauzione non funziona così: è una scelta di gioco. L'importo lo fissa lo Stato, non il mercato, come le multe.
- **Prova:** 464 test su 464, autotest 54 su 54. Provati sul mondo vero: soldi insufficienti, avvocato che vince e che perde, cauzione restituita e persa, dialogo con la guardia, ricarica di una partita salvata in cella.
- **Manca:** visite, fuga, avvocato per gli abitanti arrestati.

## D-145 — Nuova partita, salvataggi e build

- **Nuova partita:** nelle impostazioni, con doppia conferma. Il salvataggio vecchio non si cancella: resta nella stessa cartella con data e ora nel nome.
- **Paese diverso ogni volta:** una partita nuova usa un seme casuale. Una partita salvata tiene il suo. Autotest e `--set=simulation.rng_seed=` usano ancora il seme fissato.
- **Riserva:** a ogni salvataggio il precedente diventa `world.json.bak`. Se il file principale è rotto si carica la riserva. Un salvataggio che questa versione non sa leggere viene messo da parte, non più sovrascritto.
- **Telefono:** il gioco salva anche quando va in secondo piano o si preme Indietro.
- **Dati di debug:** spenti di serie (`game.debug_mode`), perché la scheda degli abitanti mostrava tutto. Si riaccendono da `user://config.json`.
- **Build:** `export_presets.cfg` con Windows e Android (arm64). I file finiscono in `build/`, fuori dal repository.
- **Prova:** 465 test su 465. L'eseguibile Windows esportato supera l'autotest, 54 su 54, e parte in finestra. L'apk è costruito e firmato con la chiave di debug, ma non è stato provato su un telefono.

## D-146 — Prove della beta

- **Partite a caso:** quattro partite da 70 giornate con scelte casuali, più tre da 12 giornate su ogni oggetto interattivo con il giocatore ricco. Nessun blocco. Il denaro totale non cambia mai; solo il giocatore va in rosso, per le multe. Dopo la ricarica i dati sono gli stessi.
- **Cinque anni di paese, due mondi:** abitanti tra 147 e 163, indice dei prezzi quasi sempre tra 1,3 e 1,55 dopo il primo semestre, tutti i mestieri coperti quasi sempre dal secondo anno. Una notte dura circa un secondo su PC.
- **Da sapere:** i minori calano piano, da 55 a 44 in cinque anni. Su tempi molto lunghi la popolazione invecchia.
- **Corretto:** errore in console quando un menu si chiudeva subito; "troppe assenze" scritto anche a chi era licenziato per lavoro fatto male; la tastiera del telefono si sarebbe aperta a ogni dialogo.
- **Telefono:** solo orizzontale, perché in verticale il testo è troppo piccolo.

## D-147 — Nascite, taxi, sfiducia e pizzo

- **Nascite:** fertilità alzata di circa il 40% in ogni fascia d'età, perché i minori calavano.
- **Taxi:** se sta portando qualcun altro, il giocatore aspetta che finisca la corsa.
- **Sfiducia:** firma solo chi conosce il giocatore (familiarità 15).
- **Pizzo:** non più una cifra fissa. Ogni negozio paga il 6% di quello che ha in cassa sopra i 200 euro.

## D-148 — Meteo e vestiti

- **Chiacchiere:** con chiunque si può parlare del tempo. Le battute seguono cielo e stagione; una volta al giorno ci si conosce un po' di più.
- **Vendemmia:** la pioggia di agosto e settembre, rispetto al solito, cambia per un anno quanto esporta la cantina (da metà a una volta e mezza). La notizia arriva al primo risveglio di ottobre.
- **Raffreddori:** pioggia e freddo alzano la probabilità di ammalarsi. Cappotto, maglione o impermeabile la riportano al valore normale.
- **Sartoria:** nove capi a prezzi di mercato. Si indossano dalla tasca e cambiano il colore di maglia e pantaloni. Camicia e abito elegante fanno una buona impressione. La forma del corpo non cambia.

## D-149 — Altri segreti

- **Reati:** chi sa di un furto, una rissa o un ricatto rimasti senza colpevole può ricattare il responsabile o denunciarlo a un agente. Il denunciato può capire chi ha parlato.
- **Tra abitanti:** un adulto poco onesto che conosce una relazione segreta può chiedere soldi. La vittima paga, confessa o denuncia.

## D-150 — Visite, fuga, avvocato per tutti

- **Visite:** una per arresto, dalle 9 alle 18, dalla persona più affezionata al giocatore.
- **Fuga:** un tentativo per arresto, 12%, o 37% senza agenti nella stanza. Se fallisce, 48 ore reali in più. Se riesce, gli agenti vicini riprendono il giocatore e ogni alba i carabinieri lo trovano nel 60% dei casi.
- **Abitanti:** chi è arrestato e ha abbastanza soldi chiama l'avvocato.

## D-151 — Chi attacca per primo, munizioni

- **Attacchi:** un adulto impulsivo che odia il giocatore può attaccarlo, al massimo uno al giorno. Difendersi a mani nude non è reato. Se il giocatore perde i sensi, chi ha cominciato viene arrestato.
- **Cartucce:** il fucile le consuma. Si comprano in Municipio a prezzo di mercato.
- **Manca:** gli abitanti non lottano tra loro con queste regole.

## D-152 — Gruppi, idee e patti

- **Gruppi:** nome, braccio destro che porta gente nuova, ritrovo al bar dalle 20 alle 22 per chi è libero.
- **Idee:** il giocatore sceglie un'idea per il paese e ne parla. Chi è convinto la passa agli amici. Con metà degli adulti il Comune la paga e diventa vera: più sicurezza, più turisti o una festa.
- **Patti:** con un amico stretto si fa un patto di aiuto. L'alleato aiuta nei progetti, dà il voto e presta soldi; ogni tanto chiede, e chi non aiuta rompe il patto.
- **Prova:** (D-147–D-152) 471 test su 471, autotest 54 su 54. Quattro partite a caso da 70 giornate senza errori né blocchi, con il denaro totale costante. Cinque anni di paese su due mondi: 147-155 abitanti nei controlli letti, minori da 55-56 a 48-49. Il calo è più lento di prima (arrivavano a 44), ma c'è ancora.

## D-153 — Risse tra abitanti

- Una rissa vicina al giocatore si vede, e lui può separare i due: se ci riesce nessuno viene denunciato, altrimenti prende un pugno. Nel 40% delle risse uno dei due finisce al poliambulatorio fino al risveglio.
- **Nascite:** la simulazione rapida di dieci anni fa calare i minori da 56 a circa 35, ma salta gli incontri di giorno, quindi si formano meno coppie che in partita. Nelle partite a caso i minori crescono (da 59 a 62). I valori di D-147 restano.

## D-154 — Relazioni e durata delle giornate

- Prima solo economia, nascite, morti e reputazione seguivano la durata scelta (1 giorno, 1 o 2 settimane, 1 o 2 mesi). Con una settimana non cambia nulla.
- **Abitanti:** ogni incontro vale tanti incontri quante sono le settimane della giornata: amicizie, litigi, liti gravi e furti crescono in proporzione. Con un giorno per giornata, uno su sette lascia il segno.
- **Coppie, tradimenti, ricatti tra abitanti:** un giro per ogni settimana passata. Denunce, patti, idee, complici e reclute hanno probabilità adattate.
- **Giocatore:** al risveglio, quello che è cambiato con ogni persona durante la giornata vale la radice quadrata delle settimane: circa 1,4 volte con due settimane, 2,1 con un mese, 2,9 con due mesi. In proporzione piena basterebbe un saluto per diventare amici stretti. Con un giorno per giornata resta 1.
- **Prova:** 180 giorni di paese simulati con giornate da 7, 14, 30 e 60 giorni: legami forti tra 1040 e 1120 in tutti i casi.

## D-155 — Medico a pagamento

- **Richiesta del committente:** ogni visita si paga; la specialistica costa più della normale, l'operazione più della specialistica; si pagano anche i parti e il supplemento a domicilio.
- **Prezzi:** forbici di Marshall tra pazienti e medici in servizio, per il costo della vita. Partenza: visita 40 €, specialistica 90 €, operazione 900 €, parto 450 €, domicilio +25 €.
- **Chi paga e chi incassa:** il giocatore, o la famiglia dell'abitante, paga la famiglia di chi cura. Le specialistiche vanno a dentista, ottico, psicologo o medico. Se in paese manca chi cura, i soldi vanno all'ospedale di fuori.
- **Senza soldi:** la banca presta in automatico la parte che manca e la unisce al prestito già aperto. Vale anche per le famiglie.

## D-156 — Pignoramento e rivendita

- Dopo tre rate del prestito saltate di fila la banca prende, finché il debito e l'avvocato non sono coperti: contanti, oggetti, auto, attività (chiusa, attrezzatura in vendita), case. La casa di una famiglia si tocca solo per debiti di almeno un quinto del suo valore.
- La banca riconosce l'80% del valore e restituisce l'eventuale resto. L'avvocato prende la sua quota, anche quando la casa è persa per il mutuo.
- **Rivendita:** auto ad autosalone o officina; case all'inquilino, a una famiglia in affitto o al giocatore (in banca, «Case pignorate in vendita»); il resto ai negozi. Dopo quattro giornate compra qualcuno di fuori.

## D-157 — Usura, riparazioni e auto

- **Oggetti:** ogni uso consuma, in proporzione alla durata delle giornate. Sedie, tavoli, armadi e letti vanno al falegname, i rubinetti all'idraulico, frigoriferi e impianti all'elettricista. Il prezzo segue la paga dell'artigiano; se manca, viene uno di fuori a una volta e mezza.
- **Giocatore:** in casa si usurano letto, armadio, frigorifero, tavolo, sedia e lavello (gli ultimi due ora si usano). Un oggetto rotto non funziona finché non lo ripari; nel letto rotto si dorme lo stesso.
- **Paese:** l'usura di case e luoghi di lavoro si calcola a ogni risveglio dal numero di persone, non dai singoli gesti visti a schermo. Circa 20 riparazioni a settimana.
- **Auto:** si consumano per chilometri e tempo. Circa due famiglie su tre ne hanno una; tassista, camionista e corriere la consumano di più. Il giocatore la compra o la vende all'autosalone e la usa dal telefono, con le stesse fermate del taxi.

## D-158 — Turno di lavoro con piccole sfide

- Un turno dura da 15 a 18 minuti reali circa. Ogni 45 minuti di gioco (un minuto e mezzo reale) arriva un'attività: una volta un dialogo, una volta una sfida.
- **Sfide per tipo di lavoro:** momento giusto (banco e servizio), sequenza di direzioni (ufficio, precisione, comunità), sforzo (lavori pesanti e sport), con l'attrezzo che si muove. Tastiera e tocco.
- «Con calma» salta la sfida senza premio né danno, per chi non può giocare a tempo.
- I posti presi dagli abitanti che se ne vanno ora hanno compiti generici: prima non ne avevano.
- **Prova D-155..158:** due anni simulati, paese stabile (147 abitanti, risparmi in crescita, nessun pignoramento spontaneo).

## D-159 — Chi lavora per chi

- **Richiesta del committente:** valutare il carico di lavoro di ogni mestiere alla partenza; ogni bisogno si soddisfa con un servizio o un prodotto di qualcun altro.
- **Catalogo:** `workload.json` elenca per tutti i 56 mestieri chi li cerca, quante volte a settimana e per quante ore, e per i prodotti da chi arrivano i materiali. Le quantità si contano a ogni risveglio: persone per età, famiglie, pazienti, guasti veri, reati, turisti. Le frequenze sono stime da tarare.
- **Frazioni:** 150 abitanti non bastano a riempire la settimana di dentista, ottico, notaio e simili. Si contano 300 persone delle frazioni intorno che vengono in paese per questi servizi.
- **Partenza:** ogni mestiere è occupato tra il 60% e il 95% di una settimana di 38 ore.
- **Quando il lavoro è troppo, o chi lo fa è malato o in cella:** coda fino a una settimana, poi si chiama da fuori e si paga di più. Paga il Comune per scuola, posta, polizia e uffici, le famiglie per il resto. Nei negozi senza personale i clienti spendono fuori paese.
- **Prezzi:** le riparazioni seguono le forbici di Marshall tra ore richieste e ore disponibili.
- **Soldi:** badante, idraulico, elettricista, muratore, personal trainer e allenatore di tennis sono pagati per le ore fatte. Prima avevano una quota fissa della spesa, non copriva gli stipendi e dopo circa cinque settimane perdevano il posto.
- **In gioco:** la bacheca dei lavori ha la voce «Chi ha troppo lavoro».
- **Prova:** due anni simulati, paese stabile (circa 150 abitanti, 60 al lavoro).

## D-160 — Motore dei piani liberi, tappe A e B

- Progetto approvato dal committente (`docs/PIANI_LIBERI.md`), comprese le tre proposte del §12.
- **Codice:** `scripts/plans/` (pianificatore, validatore, esecutore) e `data/definitions/plans/actions.json`: 35 fatti, 24 azioni, 6 obiettivi. Ogni fatto e ogni azione ha una prova.
- **Non ancora collegato al gioco:** per ora gira solo sul paese finto di `tools/plans_eval`.
- **Misure, 150 e 220 persone, 70 giorni di paese:** 20 scenari su 20; zero azioni non valide, zero soldi creati o persi, zero cicli; stesso seguito salvando a ogni passo; completamento 82% e 77%; autonomia 97% e 95%; un piano si costruisce in 0,2 ms, nel caso peggiore 4 ms.
- Il controllo di validità è scritto a parte, senza usare il validatore.

## D-161 — IVA, paghe, parrocchia, notaio e studi

- **Richiesta del committente:** chi produce e vende paga l'IVA, che va al Comune e paga i dipendenti pubblici; il prete vive di testamenti, offerte e donazioni; il notaio incassa anche dagli affitti; guadagni realistici, più alti dove servono più studi.
- **IVA:** 22%, 10% sugli alimentari, dentro il prezzo e al netto di quella sugli acquisti. Vale per vendite a famiglie, giocatore, turisti e fuori paese. Uffici, media e ambulatorio vendono servizi e non la versano. Il contributo dello Stato al Comune non c'è più. Se il Comune supera i 55.000 €, l'eccedenza va ai dipendenti, fino al 35% della paga.
- **Prete:** nessuno stipendio, incassa quello che la parrocchia raccoglie: 5 € a settimana per famiglia, donazioni di chi è generoso, testamenti (quando una casa resta vuota, nel 40% dei casi, 5% dei soldi o metà se non c'è famiglia). Il sagrestano resta pagato dalla diocesi.
- **Notaio:** contratto nuovo quattro settimane di affitto, rinnovo annuale una e mezza, metà inquilino e metà proprietario; 4% degli affitti brevi ai turisti.
- **Utili:** divisi tra chi lavora nell'attività, in proporzione alla paga. Export ridotto da 24.000 a 9.500 € a settimana e con materie prime da pagare. La spesa alimentare va per il 60% al supermercato e per il 40% ai Portici Nord.
- **Artigiani e servizi a domicilio:** incassano le ore fatte, niente paga fissa; i ricambi si comprano in ferramenta.
- **Studi:** 16 mestieri chiedono da 3 a 11 anni dopo la scuola. I diciannovenni ambiziosi e curiosi studiano se la famiglia può pagare; senza soldi lasciano. Chi ha finito può prendere il posto quando si libera. Il giocatore si iscrive (D-162) e contano solo le giornate in cui studia.
- **Prova:** quattro paesi per due anni, nessuno in crisi; partite casuali senza errori.

## D-162 — Scuole in paese, università telematica

- **Richiesta del committente:** asilo, elementari, medie e superiori sono in paese; l'università è telematica.
- **Scelta:** la Scuola ospita asilo (3-5 anni), elementari (6-10), medie (11-13) e superiori (14-18), la mattina dei giorni feriali. I bambini dai 3 anni ora ci vanno. La scheda del paesano dice quale scuola fa. L'interno della Scuola ha quattro aule, una per scuola, con 48 posti a sedere; ognuno va nella sua.
- **Università:** gli abitanti studiano da casa e non lasciano il paese. Il giocatore si iscrive e studia dal telefono («Università telematica»), ovunque si trovi.
- **Limite:** il personale resta un insegnante, un maestro d'asilo e il preside; le ore in più le coprono supplenti da fuori, pagati dal Comune.

## D-163 — La paga non si vede prima

- **Richiesta del committente:** il giocatore non deve vedere quanto guadagnano i lavori futuri, neanche quando sceglie l'università.
- **Scelta:** annunci, posti liberi e università mostrano mestiere, luogo, orari o anni di studio, mai la paga. Il giocatore la scopre al primo risveglio dopo aver lavorato.

## D-164 — La scuola segue gli alunni

- **Richiesta del committente:** due insegnanti in più, ma dentro una scuola credibile che si adatta alla popolazione e al bilancio del Comune.
- **Organico:** educatore d'asilo, maestro elementare, insegnante delle medie, insegnante delle superiori. Un posto ogni 24 alunni per scuola; con meno di 5 alunni la scuola si unisce a una compatibile e il posto non si riapre. Nessuno viene licenziato perché gli alunni calano.
- **Assenze:** la classe si unisce a una compatibile se ci sta; altrimenti arriva un supplente da fuori, se il Comune ha almeno 4 settimane di stipendi in cassa; altrimenti si accorpa comunque, con lezioni peggiori. Il Comune assume solo con 8 settimane in cassa.
- **Qualità:** dipende da talento ed esperienza dell'insegnante, di più nella sua fascia. I voti degli alunni la seguono e contano per l'università (sotto 45 non ci si iscrive).
- **Carriera:** la paga base non cambia. Più 1% per ogni anno di scuola nel gioco, massimo 15%; più 5% quando si segue una seconda classe. Un insegnante può passare a un'altra scuola e il più esperto diventa preside se il posto è libero.
- **Giocatore:** la scrivania del preside mostra come va ogni scuola.
- **Prova:** quattro paesi per due anni. Cassa del Comune mai vista sotto 25.000 € ai controlli trimestrali; il minimo è nel paese con 26 alunni alle elementari, che per oltre un anno ha pagato un supplente per la seconda classe. Negli altri tre sale fino a 70.000 €.

## D-165 — Le filiere

- **Richiesta del committente:** ogni mestiere può arricchirsi solo se ci sono le condizioni: domanda, specializzazione, reputazione, investimenti, eventi. Piano in docs/ECONOMIA.md.
- **Clienti:** le famiglie scelgono tra chi vende. Contano bravura e fama di chi lavora, distanza da casa e prudenza della famiglia (chi risparmia va al supermercato). Pane e carne si comprano dal fornaio, dal macellaio o al supermercato. Se un mestiere è scoperto i clienti vanno da chi resta, o fuori.
- **Indispensabili e opportunistici:** la spesa per i secondi segue il benessere della famiglia e gli eventi.
- **Forniture:** ristorante, bar, supermercato, pasticceria e artigiani comprano da altri mestieri del paese. Il 2% delle vendite va in pubblicità ai media locali. Il 2% degli acquisti fuori va a camionista e corriere, che tengono solo il 40% della vecchia paga fissa.
- **Libri:** ogni mestiere ha vendite e costi propri. Gli utili di un negozio condiviso vanno a chi li ha prodotti. Nella scheda (modalità debug) si leggono paga, compensi, utili, livello e fama.
- **Bravura:** talento più anni di lavoro; apprendista, qualificato, specializzato, esperto. La fama segue la qualità e cala se il lavoro è in ritardo. Insieme spostano tariffe e clienti tra 0,65 e 1,4 volte il normale. Saper gestire (prudenza e trattativa) è a parte e riduce il costo delle merci.
- **Lavori in casa:** le famiglie proprietarie con risparmi rifanno cucina, bagno, impianto, tetto, cancello, mobili. Paga la famiglia; se in paese nessuno è capace o libero si chiama da fuori. Chi compra casa paga notaio e agenzia; chi apre un locale paga gli artigiani.
- **Eventi:** crisi, ripresa, rincari, carne scarsa, cerimonie, case da sistemare, incendio. Uno alla volta.
- **Prova:** quattro paesi per due anni, stabili: 148-160 abitanti, nessun negozio sotto i 3.000 € ai controlli trimestrali, Comune sempre sopra i 40.000 € nei controlli letti.

## D-166 — Sagra e matrimoni

- **Sagra:** il giocatore scrive «sagra» nei piani, trova 6 aiutanti e investe 2.000 €, che vanno a macellaio, fornaio, viticoltore, ristoratore, fioraio, elettricista e stampa; il resto fuori. L'incasso è suo. I visitatori dipendono da mese, pioggia, bravura dei fornitori, fama del giocatore, fortuna e tempo dall'ultima sagra. Si può perdere: d'estate rende, d'inverno no.
- **Matrimoni:** si sposano le coppie nate nel gioco che convivono da 20 settimane e parte delle giovani coppie già conviventi, se possono pagare (1.500, 4.000 o 8.000 €). Incassano parrocchia, ristorante, sarto, fioraio, pasticcere, viticoltore, parrucchiere, giornalista. Gli invitati fanno un regalo in denaro. Il giocatore sposato può fare la sua festa («nozze», 3.000 €, 2 testimoni).
- **Posizione:** chi viene da fuori per una festa spende anche nei negozi aperti, prima in quelli vicini alla piazza.

## D-167 — Il mestiere pesa sulla salute

- **Richiesta del committente:** i lavori fisici espongono di più alle malattie; è un vantaggio per chi ha studiato.
- **Scelta:** la probabilità di ammalarsi si moltiplica secondo il mestiere, da 0,6 (ufficio) a 2,2 (lavori pesanti); idraulico 1,9, elettricista 1,7. Dopo i 50 anni i lavori duri pesano 1,3 volte tanto. Vale per abitanti e giocatore; al giocatore con un lavoro duro si blocca più spesso la schiena. Chi è malato non lavora e paga il medico.

## D-168 — Veicolo della ditta

- **Richiesta del committente:** chi offre servizi, come idraulici ed elettricisti, usa il veicolo aziendale anche nel tempo libero, a spese dell'azienda.
- **Chi:** idraulico, elettricista, muratore, falegname, fabbro, tassista, camionista, corriere. La loro famiglia parte senza auto propria; se ne ha una, quando si rompe la vende.
- **Chi paga:** la bottega; un'azienda di fuori per tassista, camionista e corriere; per idraulico, elettricista e muratore la loro ditta, che mette da parte fino al 15% dei compensi finché ha due riparazioni in cassa.
- **Giocatore:** può essere assunto come idraulico, elettricista o muratore quando il posto è libero, con sede in officina. La ditta incassa i lavori, paga lo stipendio e gli gira quello che supera la riserva. Il furgone si usa dal telefono.

## D-169 — Competenze, apprendimento ed esperienza

- **Richiesta del committente:** stesse regole per abitanti e giocatore, nessun bonus nascosto; modello misto: le competenze generali sono aperte a tutti, le professioni regolate chiedono gli studi.
- **Scelta:** 20 competenze generali e 36 specializzazioni. Ognuna ha conoscenza, pratica ed esperienza da 0 a 100, più una predisposizione personale. Ogni mestiere lascia la sua impronta.
- **Come si impara:** lettura, esercizio, lezione da un amico più bravo, corso, scuola, lavoro, vita di tutti i giorni. Ogni via ha un limite: i libri non danno la mano, l'esercizio non dà la teoria. Più si sa, più è lento. Si dimenticano piano solo le abilità pratiche non usate.
- **Effetti:** clienti, tariffe e fama dei mestieri, assunzioni, paga del giocatore (0,85-1,25), piatti cucinati in casa, riparazioni fai da te, persuasione, qualità dell'insegnamento, libri scritti e venduti, carattere degli altri intuito con l'empatia.
- **Non fatto:** competenze nel motore dei piani liberi, sconti per il giocatore che sa trattare.
- **Prova:** quattro paesi per due anni, 151-154 abitanti nei paesi letti, Comune tra 79.000 e 81.000 €. La prova è di prima che l'apprendimento del giocatore fosse reso più veloce.

## D-170 — Movimenti

- **Richiesta del committente:** tutte le animazioni che una persona può fare.
- **Scelta:** nuove pose per i 26 corpi, ricavate dal foglio che c'era già. Correre, accucciarsi, strisciare, scavalcare, sdraiarsi, sedersi per terra, saltare, ballare, salutare, esultare, applaudire, mani in alto, inginocchiarsi, ginnastica. Maiusc corre, C accuccia, pulsante «Movimenti» per tutto il resto.
- **Effetti:** da accucciati o a terra si è notati a 0,3 volte la distanza e chi insegue rinuncia a metà distanza. Gli abitanti ballano e applaudono alle feste, colpiscono nelle risse, scappano correndo, cadono a terra.

## D-171 — Oggetti della vita di tutti i giorni

- **Richiesta del committente:** un set completo degli oggetti che si trovano nelle vite delle persone, pronto per desideri e azioni.
- **Scelta:** dal telefono, «Compra: ordina qualcosa». Vende il negozio del paese di quel ramo, o un venditore di fuori se non c'è. Consegna immediata.
- **Prezzi:** nessun prezzo fisso: domanda e offerta, con l'offerta che cambia ogni settimana, per l'indice dei prezzi.
- **Uso:** il cibo si mangia; molti oggetti servono a esercitarsi gratis in una competenza (padella, chitarra, microscopio); tutto si può regalare. Gli altri per ora si possiedono soltanto.
- **Dati:** `data/definitions/economy/catalogue.json`.

## D-172 — Simpatia, fiducia e antipatia secondo il carattere

- **Richiesta del committente:** niente invidia, rancore o ammirazione come variabili. Ricchezza, successo e fama professionale non danno bonus nelle relazioni; contano reputazione personale, vestiti, empatia. Ogni rapporto ha simpatia, fiducia e conoscenza.
- **Fiducia:** da 0 a 100, una per direzione; 20 tra sconosciuti. Segue conoscenza e simpatia: al massimo 3 punti in più a settimana, 6 in meno. Tradimento e ricatto tolgono 60 in una volta, promessa mancata e minaccia 40, bugia scoperta 30; un reato visto 15. Serve per mettersi insieme, fare un patto, confidare un sogno, credere a una promessa.
- **Antipatia forte (da -40):** metà degli incontri segue il carattere. Aperto: provoca, e sotto -70 può finire a botte. Subdolo (poco onesto): sorride e parla male alle spalle. Schivo: evita. Freddo: risponde male. L'altra metà resta normale, così si può fare pace. La stessa cosa vale verso il giocatore; lo attacca solo chi è di carattere aperto e impulsivo. Il subdolo si scopre con empatia almeno 40.
- **Empatia:** chi ne ha soffre meno i litigi. Il giocatore vede sulla scheda se qualcuno è in lutto, sta male o ha problemi di soldi, può chiedere «Come stai davvero?» e separa meglio le risse.
- **Scelta nostra:** il committente consigliava il comportamento secondo il carattere; l'abbiamo preso come deciso. Il sabotaggio per ora è solo parlare male.
- **Prova:** quattro partite casuali da 40 giorni, nessun errore; 6 risse in tutto (9 prima), coppie quasi uguali. Tra abitanti l'antipatia forte è rara: da 2 a 11 sentimenti per paese, su circa 12.000.

## D-173 — Correggere un progetto frainteso

- **Richiesta del committente:** un errore di interpretazione del gioco non deve diventare un errore irreversibile del giocatore.
- **Tre stati, scritti sotto ogni piano:** appunto (nessun costo), progetto (evento riconosciuto, non organizzato), progetto organizzato (aiutanti, eventuali soldi spesi). Dopo l'evento è concluso.
- **«Non intendevo questo»:** si sceglie un altro evento o «È solo un appunto». Titolo e passi restano; la scelta del giocatore vale più delle parole del titolo. Ogni appunto si può riprendere con «Organizza un evento da questo appunto».
- **Dopo «Organizza»:** si può ancora correggere finché il giorno non è fissato, con avviso sugli aiutanti persi. Fissato il giorno, si può solo cancellare.
- **«Cambia titolo»:** in ogni momento, senza toccare aiutanti, pagamenti e avanzamento.
- **Cancellare:** la conferma dice quanti aiutanti si perdono e quanti soldi già pagati non tornano; la prima scelta è «Non cancellare».
- **Campo libero:** non esiste ancora; la stessa correzione è ora un requisito in PIANI_LIBERI.md §8.

## D-174 — Voci che pesano una volta, nemici che si raffreddano

- **Problema:** le voci dimenticate tornavano in giro e colpivano di nuovo; la voce di un tradimento colpiva anche chi era corteggiato. Un abitante era odiato da 64 persone insieme. Poche coppie di nemici si scontravano quasi ogni giorno.
- **Voci:** in un tradimento la colpa è solo di chi tradisce. La stessa storia pesa una volta; gli episodi successivi dello stesso tipo pesano un mezzo, un terzo e così via. Le frazioni si sommano: chi continua paga ancora. Ogni quattro settimane un episodio smette di contare come ripetuto. Vale anche per furti e risse.
- **Nemici:** dopo uno scontro, 28 giorni senza litigi: nel 60% degli incontri si evitano, negli altri sono civili. Poi si evitano una volta su due. Un motivo nuovo (tradimento, ricatto, reato visto, voce pesante) toglie il raffreddamento.
- **Non toccata:** la frequenza con cui nascono litigi e antipatie tra chi non è nemico.
- **Prova, otto paesi per 12 mesi, prima e dopo:** nemici contro una persona al massimo 64 e 3; scontri tra nemici 484 e 36; antipatie riconciliate 6% e 29%; ancora attive 60% e 39%; risse 38 e 35. Dati in `tools/relations_eval`.
- **Prossimo ciclo, separato:** le risse nascono tutte da una lite furiosa casuale. Il committente vuole causa identificabile, peso di relazione e carattere, contesto e conseguenze; la rissa resta una possibilità, mai automatica. Le quattro settimane non si accorciano per ora.

## D-175 — Musica e pittura, fase 1

- **Richiesta del committente:** musica generale più un'abilità per strumento; creatività generale distinta; talento come predisposizione; quadri unici con autore; esibizioni; mercato dell'arte. Abitanti e giocatore con le stesse regole: le funzioni di `scripts/social/art.gd` prendono una persona qualunque. Gli abitanti artisti e l'audio sono la fase 2.
- **Suonare:** conta lo strumento (65%), la musica (25%), la creatività (10%). Esercitarsi con la chitarra non insegna il violino; chi sa di musica impara un nuovo strumento un po' prima.
- **Esibizioni:** un'ora, al massimo due al giorno, in casa, al bar (serve il barista e saper suonare) o per strada. Ascolta chi c'è; al bar e vicino alla fontana, se non piove, passa anche chi è libero, di più con notorietà e amici. Ognuno reagisce secondo bravura, gusti, lutto e ora. Le mance escono dai conti delle famiglie e calano con chi ha già ascoltato. Il bar dà il 40% di quanto ha venduto in più.
- **Dipingere:** servono pennello, tela e colori; tela e colori si consumano. Quattro sedute per il meglio, ma si può firmare prima. Qualità da pittura, creatività, osservazione, tempo, colori e un po' di fortuna. Titolo, luce, tono, immagine e qualità variano a ogni opera. I ritratti sono solo di adulti.
- **Quadri:** restano per sempre nel salvataggio con autore e proprietario. Si appendono in casa; quelli regalati o venduti si vedono in casa di chi li ha.
- **Prezzo:** nessun prezzo fisso. Ogni persona ha un massimo che dipende da qualità, notorietà, gusti, soldi e quadri già in casa. Compra chi lo vuole di più, a metà tra il suo massimo e quello del secondo. Chi vende molto in poco tempo abbassa la domanda.
- **Mostre:** in Municipio, almeno tre quadri propri non appesi, sala a pagamento, una ogni 28 giorni. Con la notorietà arrivano visitatori da fuori.
- **Prova in partita:** serata al bar con bravura 85 e poca notorietà, circa 8 euro; quadro riuscito circa 70 euro, molto bello 210, straordinario 310, a prezzi di fine primo anno (1,88 volte l'inizio).
- **Prova lunga:** quattro partite casuali da 40 giorni con strumenti e colori regalati: 93 esibizioni, 55 quadri, 5 vendite, nessun errore, totale dei soldi costante. Nessuna mostra in queste partite; le mostre sono state provate a parte.

## D-176 — Abitanti artisti e suono degli strumenti (musica e pittura, fase 2)

- **Richiesta del committente:** gli abitanti scoprono il talento, comprano strumenti e materiali, si esercitano, organizzano esibizioni, creano e vendono opere, diventano conosciuti, con le stesse regole del giocatore. Audio vero, vario per note, ritmo e bravura, con un limite ai suoni insieme.
- **Stesse regole:** esibizione, vendita e mostra sono le stesse funzioni per tutti (`perform`, `sell`, `hold_show` in `art_desk.gd`).
- **Chi comincia:** dai 14 anni, secondo talento e curiosità; all'inizio almeno quattro persone praticano già da anni. Lo strumento si compra solo se la famiglia ha otto volte il prezzo. Qualcuno smette. Esibizioni e vendite solo dai 18 anni.
- **Musica:** nei giorni in cui un abitante si esibisce, la notizia è al risveglio e nel diario. Dalle 18:30 alle 20 chi suona e chi ascolta ci vanno davvero, e il giocatore può lasciare una mancia. Le altre serate della settimana si calcolano senza vederle.
- **Quadri:** gli ambiziosi li tengono per una mostra. Parlando con chi dipinge si può comprare, al prezzo che darebbe il paese quel giorno.
- **Notorietà:** cresce più in fretta che nella fase 1, anche per il giocatore: bastano 8 ascoltatori per il massimo di una serata, e conta anche ogni vendita.
- **Suono:** sette campioni fatti da `tools/audio/make_notes.py` con sola matematica, nessun suono di altri. Ogni musicista ha la sua melodia; chi è meno bravo sbaglia, ritarda e salta note. Al massimo 2 musicisti e 8 note insieme. Si spegne dalle impostazioni.
- **Prova, quattro paesi per un anno, prima di fissare il minimo di quattro artisti:** a fine anno 0, 3, 13 e 9 artisti; 116 esibizioni, 42 quadri, 27 vendite, 4 mostre, due musicisti noti in paese; nessun errore.

## D-177 — Risse credibili

- **Richiesta del committente:** ogni rissa ha una causa riconoscibile; contano relazione, carattere e contesto; ci sono conseguenze e possibile pace. Mai automatica quando due nemici si incontrano. Restano le quattro settimane di raffreddamento e la frequenza iniziale delle antipatie. Contano le storie, non il numero dei litigi.
- **Causa:** tradimento, ricatto, furto in negozio, gelosia, torto a un familiare, provocazioni ripetute, vecchia lite, conto aperto da una rissa precedente, lite furiosa con qualche bicchiere di troppo. Senza causa non si arriva alle mani, nemmeno odiandosi. Il tempo le toglie peso.
- **Confronto:** chi ha subito un torto può chiederne conto all'altro, una volta, quando si trovano nello stesso posto. I caratteri aperti lo fanno spesso, gli schivi mai.
- **Contesto:** testimoni, bambini, vigili, luoghi tranquilli, parentela e lavoro in comune frenano; l'alcol spinge. L'altro può andarsene. Solo maggiorenni.
- **Conseguenze:** meno simpatia e fiducia, quattro settimane lontani, polizia e voci con la causa. Per la reputazione la colpa è di chi ha cominciato. La famiglia di chi è stato colpito se la prende. Dopo, i due possono fare pace, più facilmente con un amico comune.
- **Giocatore:** la finestra della rissa dice la causa. Se li separa, si lasciano come dopo una rissa evitata.
- **Prova, otto paesi per un anno:** 13 risse (35 prima, tutte da una lite casuale), 12 evitate perché uno se ne va, 5 paci, nessun errore. Antipatie forti a fine anno: 33 (31 prima). Con i primi valori le risse erano 3, perciò la tensione è stata alzata. Dopo la prova il freno dei vigili è stato portato da -70 a -90: la misura non lo comprende. Dati in `tools/relations_eval`.

## D-179 — Imprese libere, fasi 0 e 1: registro, tempo libero, preavviso

- **Richiesta del committente:** economia in cui abitanti e giocatore possano inventare qualunque attività ([specifica](SPECIFICA_ECONOMIA_DINAMICA.md), [piano](IMPRESE_LIBERE.md)). Approvate solo le fasi 0 e 1; le altre dopo revisione del loro piano. Le partite avviate non si devono rovinare. D-178 (orari e turni) resta fuori per ora.
- **Registro:** impresa, sede, servizio e professione sono cose separate, ognuna con un identificativo che non si riusa. Un'impresa può avere più soci, con quote che sommano sempre a 10000, e può non avere un locale. Le definizioni sono salvate con la partita. Il catalogo delle professioni non limita il motore.
- **Vecchi salvataggi:** al primo caricamento si fa una copia permanente (`world.json.pre-imprese-<seme>`), poi le attività entrano nel registro con la stessa cassa e gli stessi posti. Ciò che non si può leggere resta da parte, mai cancellato. Un salvataggio di una versione più nuova viene messo da parte, non sovrascritto. Tornare alla versione precedente richiede la copia.
- **Tempo libero:** chi ha già un lavoro e un po' di ambizione può aprire in casa per 10 ore a settimana. I clienti sono in proporzione alle ore. Se perde il posto, ci lavora a tempo pieno.
- **Preavviso:** 14 giorni di paese, per gli abitanti che aprono un locale e per il giocatore che lascia o cambia lavoro. Il posto nuovo aspetta.
- **Difetti corretti:** un'impresa appena aperta può assumere con il capitale iniziale; il titolare non viene licenziato dalla propria impresa; un locale occupato non si può riprendere; i posti vacanti restano dopo il caricamento; chi lavora per un'attività che chiude viene avvisato.
- **Professioni:** archivio in `tools/professioni`, non collegato al gioco: 813 unità ISTAT e 115 mestieri storici. Le 199 voci contemporanee del committente sono tutte collegate. Schede complete dopo la fase 2.
- **Prova:** risultati nel piano, paragrafo 10.

## D-180 — Imprese a ordini, fase 2: officine, idee degli abitanti, cambio di lavoro motivato

- **Richiesta del committente:** fase 2 del [piano](FASE_2_SERVIZI.md), approvata con le condizioni scritte nel paragrafo 12. Separata da D-179 e spenta nella versione stabile: si accende con `enterprise.services` in `config.json`. D-178 resta fuori.
- **Mansioni:** un servizio è una lista di passi presi da dodici capacità (`data/definitions/enterprise/capabilities.json`). Il controllo (`compiler.gd`) dice sempre perché un servizio non va: capacità che il motore non ha, passi incoerenti, abilità sconosciuta, mezzi che mancano o effetto inutile per il cliente.
- **Ordini veri:** il cliente sceglie tra le imprese e gli artigiani del paese per prezzo, attesa, bravura e fama. L'impresa accetta o rifiuta con una causa, compra materiali e attrezzi, assegna le ore, consegna e incassa una volta sola. L'oggetto del cliente resta suo anche quando è in bottega.
- **Persone a ore:** titolari, soci, aiutanti e apprendisti entro 48 ore a settimana in tutto. Chi ha troppo lavoro cerca aiuto, chi resta senza clienti per otto settimane chiude.
- **Idee degli abitanti:** `founder.gd` trasforma le abilità di una persona in servizi, guardando cosa il paese chiede e quante imprese lo offrono già. Nessun elenco di mestieri.
- **Restare o aprire:** `career.gd` confronta reddito attuale e atteso, incertezza, bravura, costi, stabilità del posto, desiderio e prudenza. Le scelte possibili sono restare, provare nel tempo libero o lasciare il lavoro. Nessun divieto; il motivo resta salvato.
- **Salvataggi:** registro alla versione 2 solo dove l'interruttore è acceso, con una copia `world.json.pre-servizi-<seme>` prima del primo salvataggio.
- **Prova:** risultati in [FASE_2_RAPPORTO.md](FASE_2_RAPPORTO.md).

## D-181 — Fase 2, P1: prodotti inventati e domanda propositiva

- **Richiesta del committente:** P1 del rapporto di fase 2. La specifica, con le cinque integrazioni chieste all'approvazione, è congelata in [FASE_2_P1_PRODOTTI.md](FASE_2_P1_PRODOTTI.md). P2, P3 e P4 non sono iniziati.
- **Prodotti:** non esiste un elenco. `products.json` contiene solo le dimensioni (funzione, materiale, stile, misura, deperibilità). `products.gd` inventa un prodotto dalle abilità di chi lo fa e lo salva con un identificativo e la sua storia. Il prezzo di partenza copre materiali e ore di lavoro, più un margine.
- **Domanda:** prima l'interesse (cosa di casa consumata, gusto, figli, soldi oltre la riserva), poi la scoperta (in casa di amici o in vetrina; la curiosità aiuta a scoprire, non a comprare), poi il prezzo massimo della persona, poi l'acquisto. Quando un acquisto non avviene, il motivo resta registrato.
- **Bilancio:** si spende al massimo il 30% della spesa libera della settimana e il 10% l'anno del denaro sopra la riserva. Quello che si spende così si toglie dalla spesa nei negozi della stessa settimana (`villager_money.gd`, chiave `already`).
- **Impresa:** produce su prenotazione e per il magazzino, con un tetto di spazio. Il prezzo si muove al massimo del 10% a settimana; il passo si dimezza quando la direzione si inverte, e il prezzo non scende sotto il costo dei materiali più il 5%. Un prodotto fermo per otto settimane è ritirato; le scorte passano per la liquidazione e lo smaltimento, ognuno con una riga di perdita.
- **Interruttori:** con `enterprise.services` spento non cambia niente. `enterprise.products` (acceso) vale solo quando i servizi sono accesi. Il registro passa alla versione 3, con la copia `world.json.pre-prodotti-<seme>`.

## D-181a — Correzione di P1: prezzo che copre il lavoro, cibo su domanda, chiusura dei produttori

- **Richiesta del committente:** dopo l'analisi economica ([FASE_2_P1_ANALISI.md](FASE_2_P1_ANALISI.md)), tre interventi mirati su P1. Non si aggiunge domanda e non si vuole far sopravvivere più imprese: devono restare aperte solo quelle che si reggono da sole. D-179 resta com'è; il resto di P3 (debiti, insolvenza, procedure) resta in P3.
- **Prezzo:** ogni prodotto registra le ore di lavoro di un pezzo al loro valore, anche quando lavora il titolare. Il prezzo ordinario non scende mai sotto materiali più lavoro più il margine minimo. Il primo prezzo è il più alto tra il costo con margine e i tre quarti di quanto il prodotto vale per chi compra, secondo la qualità di chi lo fa. Solo la liquidazione può vendere sotto costo, e ogni pezzo venduto così lascia una riga «sotto costo» con la perdita.
- **Cibo:** si fa su prenotazione, oppure tanto quanto si è venduto nelle ultime quattro settimane, entro la settimana prima che scada. Se le vendite si fermano, la produzione scende fino a zero. Il cibo scaduto resta una perdita. Senza ordini anche il prezzo del cibo scende, fino al costo.
- **Chiusura:** un'impresa che produce non chiude per «otto settimane senza clienti». Ha uno stato (vende, magazzino, ferma, senza cassa) e chiude in due casi: non ha soldi per fare un pezzo, né merce da vendere, né prenotazioni (`no_money`); oppure nelle ultime 26 settimane le vendite non hanno pagato nemmeno materiali e attrezzi (`not_sustainable`). I servizi tengono la loro regola.
- **Effetti (tre semi, cinque anni, paese di prova):** le imprese produttrici durano 25 settimane di mediana invece di 7-9, chiudono per `not_sustainable` o `no_money` e mai per mancanza di clienti, e alla fine ne restano aperte 4-5 per seme. Il cibo scaduto scende da 90-170 € a 28-40 € per seme. Le sedie si vendono a 37-44 € contro 12 € di materiali e 18-27 € di lavoro; prima uscivano anche sotto il costo del lavoro. Gli armadi, a 78-222 €, non li compra nessuno: la domanda resta rara.
- **Prove:** sei test nuovi in `test_products.gd`, uno per criterio: un mobile mai sotto il lavoro; perdita di liquidazione registrata; cibo senza ordini che non accumula; produttore con cassa e magazzino aperto dopo dodici settimane senza vendite; produttore senza soldi che chiude; produttore che non si paga i materiali che chiude. Le prove A, B e C passano, compresa quella a cataloghi vuoti.

## D-182 — La casa in cui si abita: indirizzo, trasferimento, sogno

- **Richiesta del committente:** dopo la partita guidata, dove si comprava un appartamento senza sapere dov'era e senza poterci vivere. Proposta tecnica approvata nella versione 2. Nessun altro difetto della partita guidata è compreso.
- **Indirizzo:** un solo nome ovunque («Casa n. 1, interno 3»). La banca lo dice, con la zona del paese, prima del pagamento. Dopo l'acquisto un pannello lo ripete e può aprire la mappa del paese, che segna le case del giocatore. Le porte delle case portano il numero. L'appartamento lo sceglie ancora il gioco.
- **Trasferimento:** si chiede alla porta, con una scelta esplicita. Avviene sempre al primo risveglio utile, mai subito e mai per un caricamento. Si può annullare. Se c'è una famiglia in affitto la richiesta aspetta, senza sfratto. Da quel momento l'appartamento è riservato: quando si libera non va a nessun altro.
- **Prima casa:** resta sempre aperta e non si può perdere. Dormirci non cambia la residenza. Dal suo letto si chiede di tornare ad abitarci.
- **La residenza** non si affitta, è la destinazione «Casa tua» di taxi, auto e furgone, ospita l'attività in casa ed è l'ultima a essere venduta o pignorata. Se la si perde si torna alla prima casa.
- **Stanza:** le due case usano la stessa stanza, con gli stessi mobili e quadri.
- **Sogno «Una casa tutta mia»:** quarto passo, andarci ad abitare. Chi lo ha già realizzato lo conserva. Chi ha già comprato lo conclude trasferendosi.
- **Salvataggi:** un dato in più nella parte del giocatore, `residence`. Se manca o è rovinato vale la prima casa. Nessuna conversione.
- **Fuori:** scelta fra gli appartamenti, arredamento, convivenza del partner, possibile doppio acquisto delle case pignorate.

## D-183 — I minori rimasti soli dopo un lutto

- **Data:** 2026-12-17 · **Stato:** in vigore per gli abitanti (gerarchia e ultima soluzione scelte dal committente)
- **Contesto:** quando moriva l'ultimo adulto di casa i bambini restavano una famiglia a sé, per mesi o per anni.
- **Decisione (`lifecycle.gd`, `world.gd` → `_place_orphans`):**
  - **Quando:** la settimana stessa della morte, dopo il funerale e prima dei conti della settimana.
  - **Chi li accoglie:** l'altro genitore; altrimenti un fratello o una sorella maggiorenne, poi un nonno, poi uno zio. A parità, il più anziano. Deve essere un adulto vivo, che abita in paese in una casa propria, quindi non ospite di altri.
  - **Nessun parente disponibile:** partono per parenti fuori paese.
  - **Fratelli:** restano insieme, anche quelli legati solo da un fratello in comune. Minori senza legami di sangue seguono ognuno i propri parenti.
  - **Soldi:** quelli rimasti in casa dopo il funerale seguono i bambini, una parte a testa. I debiti e la casa no, come già quando una casa resta vuota.
  - **Capienza:** nessun limite nuovo. I 6 posti di `unit_capacity` valgono solo quando si genera il paese; nascite e traslochi già non li guardano.
- **Fuori:** i figli del giocatore, e i loro fratelli, restano come prima; i minori già soli nei vecchi salvataggi non si spostano; amici, parrocchia e assistenti sociali non accolgono nessuno.
- **Prova:** test 800 su 800 (10 nuovi). Quattro mondi per 260 settimane: un solo lutto naturale di questo tipo, tre fratelli partiti insieme. 377 lutti provocati su copie di salvataggi: nessun minore abitante rimasto solo.
- **Aperto (2026-12-17):** un genitore che vive in paese ma è ospite di altri, per esempio dopo uno sfratto, oggi non può accogliere i figli, che quindi partono; la migrazione dei vecchi salvataggi con minori già soli.

## D-184 — Padre biologico, padre riconosciuto, padre effettivo

- **Data:** 2026-12-17 · **Stato:** in vigore per gli abitanti (scelte A1 e B1 del committente); completa D-097, D-103, D-110 e D-183
- **Contesto:** i dati conoscevano un solo padre, quello biologico. Il figlio nato da un tradimento lo nominava nei dialoghi, ne ereditava, lo piangeva e gli veniva affidato. Chi lo aveva riconosciuto non risultava da nessuna parte.
- **Decisione (`kinship.gd`):**
  - **Biologico:** `parents`, che non cambia mai. Decide aspetto, genetica e talenti. `secret_father` dice che il legame non è noto.
  - **Riconosciuto:** `recognized_by`, scritto alla nascita solo per questi bambini: il compagno della madre.
  - **Effettivo:** chi vive con il bambino; nessun dato.
  - **Genitori ufficiali:** la madre e il padre riconosciuto; per tutti gli altri abitanti sono `parents`. Una sola funzione, `official_parents`, per dialoghi, scheda, nomi imparati dal giocatore, lutto, funerale, ospitalità, affidamento, separazioni, eredità, liti in famiglia e conteggio dei figli di una coppia.
  - **Coppie:** il divieto vale per i genitori biologici e per quelli ufficiali, anche se il legame è segreto.
  - **Tradimento scoperto:** la paternità ufficiale non cambia. Il legame di sangue diventa noto e la scheda lo mostra come «padre naturale».
  - **Affidamento:** dopo i genitori ufficiali viene il padre naturale, se il legame è noto; poi gli altri parenti di D-183. Accoglie anche i fratelli e non diventa padre ufficiale.
- **Vecchi salvataggi:** al caricamento il padre riconosciuto è l'unico uomo legato alla madre (compagno, marito morto, padre di un altro figlio di lei) con il cognome del bambino e almeno 18 anni più di lui. Se non ce n'è uno solo resta vuoto: il padre segreto rimane nascosto e nessun legame viene inventato.
- **Fuori:** i figli del giocatore restano come prima. Se il tradimento era già stato scoperto prima di questa versione, il segno non c'è più: il padre biologico resta l'unico registrato.
- **Limiti noti (D-184):**
  - **Conoscenza della paternità:** il gioco non registra che cosa sappia il padre biologico. Il legame diventa noto quando il compagno della madre scopre il tradimento; se lo scopre la compagna di lui, resta segreto.
  - **Partite in corso:** i nomi già imparati dal giocatore e i rapporti già salvati non vengono corretti.
  - **A schermo:** provate le funzioni che producono frasi e schede, non ancora una conversazione giocata.
  - **Cognomi uguali:** se la madre ha lasciato chi riconobbe il bambino senza avere altri figli da lui e ora sta con un altro uomo dello stesso cognome, un vecchio salvataggio indicherebbe il secondo: il dato per distinguerli non esiste. Mai visto in 12.487 prove.
- **Prova:** test 811 su 811 (11 nuovi). Quattro mondi per 260 settimane: tre identici; nel primo un bambino resta con il padre riconosciuto e i fratelli quando la madre se ne va, invece di seguirla.

## D-185 — La casa di chi va a convivere resta sua, con il suo mutuo

- **Data:** 2026-12-17 · **Stato:** in vigore per gli abitanti (scelte A, rate dal conto familiare, e B, nessun segno, del committente); completa D-084, D-092 e D-114
- **Contesto:** quando un proprietario andava a convivere e la sua casa si svuotava, casa e mutuo sparivano. I soldi invece lo seguivano.
- **Decisione:**
  - **Proprietà:** la famiglia svuotata resta nel salvataggio e ricorda il proprietario (`owner`). Vale finché vive in paese, anche se si separa o va a convivere con altri.
  - **Casa vuota:** non è libera. Niente turisti, inquilini o vendita, e nessun incasso.
  - **Mutuo:** resta legato a quella casa. La rata si paga una volta a settimana dal conto della famiglia in cui vive il proprietario: i conti sono familiari, quindi può usare anche i soldi di chi convive con lui. Il debito resta solo suo.
  - **Rate non pagate:** il pignoramento di D-114. Il resto va alla famiglia che pagava.
  - **Nessun segno di cattivo pagatore** (scelta B del committente): la conseguenza è la perdita della casa. Il segno è della famiglia e non scade: avrebbe colpito chi convive senza avere firmato, e il proprietario se ne sarebbe liberato separandosi. Per i prestiti e per il mutuo della casa in cui si vive la regola non cambia.
  - **Il pignoramento non si evita:** le rate saltate sono contate sul mutuo. Separarsi o cambiare convivenza non azzera il conteggio, e alla terza di fila la casa è persa.
  - **Banca:** quando concede un prestito o un mutuo a una famiglia conta anche queste rate.
- **Morte e partenza:** come prima, la casa torna libera e il mutuo si chiude. Le eredità non cambiano.
- **Vecchi salvataggi:** si caricano come sono; le case già perdute non si ricostruiscono.
- **Aperto:** chi si separa va in affitto anche se la sua casa è vuota, e paga affitto e rata; l'eredità della casa; i prestiti personali di chi va a convivere, che spariscono ancora; il pignoramento per un prestito personale, che non tocca la casa vuota; il merito creditizio personale.
- **Prova:** test 821 su 821 (10 nuovi). Quattro mondi per 260 settimane: identici fino alla prima casa conservata, poi 14 case e 127 rate, nessuna saltata.

## D-186 — Chi è morto e chi è partito si nominano come tali

- **Data:** 2026-12-17 · **Stato:** in vigore (scelta 2 del committente); completa D-052 e D-061
- **Contesto:** lo stato del gioco distingueva già i vivi dai morti, ma dialoghi, azioni e scheda non lo guardavano. Un figlio diceva «Mia madre è Michela» di una madre morta, e il giocatore poteva pagare 20 € per una buona parola con un morto.
- **Decisione:**
  - **Tre casi, una sola funzione** (`Dialogue.fate`): qui, morto, partito. Nel salvataggio anche chi è partito è segnato `deceased`: lo distingue `moved_away`.
  - **Famiglia:** i morti si nominano al passato e non sono contati fra i figli. Chi resta vedovo ricorda il coniuge finché non ha un nuovo compagno. Di chi è partito si dice che vive fuori paese.
  - **Domanda su qualcuno:** il legame resta, al passato, e si dice che è morto. I colleghi lo ricordano dal suo ultimo mestiere. Chi è arrivato o è stato assunto dopo non lo ha mai conosciuto.
  - **Azioni:** «chiedi di» e «buona parola» non valgono per morti e partiti. Non compaiono nell'elenco, e la regola le rifiuta prima del tiro di dado: niente soldi, promesse, simpatia o notizie. «Racconta» resta possibile.
  - **Scheda:** dice che la persona è morta, a che età, e dove abitava. Di chi è partito dice che non vive più in paese.
- **Non cambia:** lutto, voci, affetti, parentele, eredità e simulazione.
- **Limiti noti (D-186):**
  - **Chi sa della morte:** il gioco non registra chi lo sa. Ogni conoscente ne parla come di cosa nota, anche il primo giorno.
  - **Colleghi partiti:** non sono ricordati, perché il gioco non ne conserva il mestiere.
  - **Vecchi vicini:** contano la casa di oggi e quella di allora. Chi ha cambiato casa in paese, o è nato dopo, può dire vicino qualcuno che non lo era.
  - **Fuori:** frasi di cordoglio, ricordi duraturi dei morti, regole del giocatore.
- **Prova:** test 832 su 832 (11 nuovi). Quattro mondi per 260 settimane: identici. 889 morti provocate su dieci copie di salvataggi: nessuna frase al presente e nessuna azione riuscita su un morto.
