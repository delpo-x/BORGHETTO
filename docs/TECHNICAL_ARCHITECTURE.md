# Architettura tecnica

Stato: **Fase 1**. Le sezioni marcate *(previsto)* descrivono la direzione dal GDD, non codice esistente.

## 1. Principi

- Simulazione deterministica e autorevole sul server/host; l'AI generativa è opzionale e solo interpretativa (GDD §8).
- Logica pura (testabile senza albero di scena) separata dagli adattatori Godot: es. `config_store.gd` (puro) ↔ `config.gd` (autoload che legge i file).
- Dati runtime solo in `user://`; `res://` solo per risorse di progetto (GDD §14.1.8).
- Nessuna dipendenza esterna (D-003).

## 2. Struttura cartelle

```text
res://
  project.godot
  data/
    defaults/config.json        configurazione predefinita (schema_version 1)
    definitions/
      tiles.json                catalogo tile: colore, pattern, solidità (D-008)
      buildings/buildings.json  edifici: nome, tipo, accesso, proprietario, interno (D-010)
      items/ jobs/ actions/     (previsto)
    zones/<id>.json             una zona per file: esterno e interni (D-009)
  docs/                         GDD, architettura, roadmap, decisioni, convenzioni, MAP_REFERENCE
  scenes/
    boot/boot.tscn              scena principale
    debug/debug.tscn            scena di debug
    world/world.tscn            mondo giocabile (Fase 1)
    zones/ interiors/ ui/       (previsto)
  scripts/
    core/                       config_store.gd, config.gd, log.gd, boot.gd, input_setup.gd
    world/                      dati puri: tile_catalog, zone_data, building_registry, world_data
                                nodi: tileset_builder, zone_view, player, world, world_autotest
    ui/                         debug_screen.gd, hud.gd, virtual_joystick.gd
    simulation/ npc/ economy/ social/ networking/ ai/ persistence/   (previsto)
  tools/mapgen/                 generatore della mappa esterna (Python, solo libreria standard)
  tests/
    run_tests.gd                runner headless
    framework/test_case.gd      classe base
    unit/test_*.gd              test

user://   (Windows: %APPDATA%\Borghetto — D-007)
  config.json                   override utente facoltativo
  logs/technical.log            log tecnico (rotazione a 1 MB → .log.1)
  saves/world_001/...           (previsto, Fase 2 — vedi GDD §10)
```

## 3. Autoload (ordine significativo)

| Nome | Script | Ruolo |
|---|---|---|
| `Config` | `scripts/core/config.gd` | Carica default → `user://config.json` → CLI. Nessuna dipendenza. |
| `Log` | `scripts/core/log.gd` | Log tecnico su console e file. Legge `log.level` e `log.file_enabled` da `Config` in `_ready`. |

## 4. Flusso di avvio

1. Godot istanzia gli autoload: `Config` carica e valida la configurazione (in `_init`), poi `Log` apre il file di log.
2. Scena principale `boot.tscn` (`boot.gd`): registra versioni e cartella utente, segnala problemi di configurazione, passa alla scena `game.start_scene` (default `world.tscn`; se inesistente, fallback a `debug.tscn`).
3. `world.tscn` carica e valida i dati di mondo; con dati non validi mostra gli errori e blocca il giocatore invece di partire.
4. `debug.tscn` (raggiungibile con `--set=game.start_scene=res://scenes/debug/debug.tscn`): versione, FPS, memoria, cartella utente, configurazione con l'origine di ogni valore ed eventuali errori.

## 4b. Mondo (Fase 1)

- **Dati puri** (`RefCounted`, testati senza scena): `tile_catalog.gd` legge `tiles.json`; `zone_data.gd` legge e valida una zona (dimensioni, legenda, spawn, porte, interagibili, raggiungibilità); `building_registry.gd` legge gli edifici e decide l'accesso; `world_data.gd` carica tutto e controlla i riferimenti incrociati (porta → zona e spawn esistenti, edificio ↔ interno).
- **Nodi**: `tileset_builder.gd` crea un TileSet con texture e collisioni dal catalogo; `zone_view.gd` costruisce il `TileMapLayer` della sola zona corrente e i muri di bordo; `player.gd` è un `CharacterBody2D` (raggio 5 px, 72 px/s); `world.gd` coordina zone, porte, interazioni e camera; `hud.gd` è costruito in codice.
- **Porte**: entrando nella cella di una porta si attiva il cambio di zona, dopo `BuildingRegistry.can_enter`. Lo spawn di arrivo è accanto alla porta di ritorno, e la porta si riarma solo dopo che il giocatore ne è uscito, così non si rimbalza tra zone.
- **Interazioni**: il bersaglio è cercato nella cella guardata, poi nella propria, poi nelle 4 adiacenti e nelle diagonali. Pulsante a schermo e tasti E/Spazio/Invio chiamano la stessa `try_interact()`.
- **Rete (Fase 7)**: `use_door()` e `try_interact()` sono i punti in cui il client diventerà una richiesta all'host; la logica di accesso è già una funzione pura.

## 5. Configurazione

- Chiavi piatte con punto: `time.game_minutes_per_real_second`.
- Override accettato solo se la chiave esiste nei default e il tipo coincide (numero, bool, stringa, array). JSON non distingue interi: si leggono con `get_int()`.
- CLI (dopo `--`): `--set=chiave=valore` oppure `--set chiave=valore`. Valori `true`/`false` → bool, numerici → numero, altro → stringa.
- Errori raccolti in `Config.errors()` e mostrati come warning; mai bloccanti.

| Chiave | Default | Significato |
|---|---|---|
| `game.debug_mode` | `true` | Funzioni di debug abilitate |
| `game.start_scene` | `res://scenes/world/world.tscn` | Scena dopo il boot |
| `ui.touch_controls` | `auto` | Joystick virtuale: `auto` (se c'è uno schermo touch) / `on` / `off` |
| `ui.camera_zoom` | `3` | Ingrandimento della camera sul mondo |
| `time.game_minutes_per_real_second` | `0.4` | 1 giorno di gioco = 1 ora reale (GDD §7.1) |
| `time.sim_tick_interval_game_minutes` | `5` | Intervallo del tick simulativo *(previsto, Fase 2)* |
| `simulation.rng_seed` | `20261202` | Seed della variazione controllata *(previsto)* |
| `simulation.npc_count` | `5` | PNG del prototipo *(previsto)* |
| `network.mode` | `offline` | `offline` / `host` / `client` *(previsto, Fase 7)* |
| `network.port` | `24680` | Porta LAN *(previsto)* |
| `network.max_players` | `2` | Limite prudente finché non ci sono benchmark (GDD §9.2) |
| `ai.provider` | `none` | Nessun provider: gioco completo senza AI. Catena prevista dalla Fase 1b: `claude_code` (abbonamento) → `claude_api` (facoltativo) → `ollama` con ricette → menu (GDD §8.2, D-012, D-015). Chiavi previste, non ancora presenti: percorso dell'eseguibile `claude`, modello Claude per l'API, URL e modello Ollama, soglia di confidenza delle ricette, limite di spesa per l'API. La chiave API non sarà mai una chiave di configurazione: solo variabile d'ambiente o file in `user://` sull'host |
| `ai.timeout_seconds` | `10` | *(previsto, Fase 1b)* tempo massimo per chiamata, poi provider successivo |
| `log.level` | `info` | `debug` / `info` / `warn` / `error` |
| `log.file_enabled` | `true` | Scrittura su `user://logs/technical.log` |

## 6. Frequenze di aggiornamento *(previsto, da Fase 2)*

| Sottosistema | Frequenza |
|---|---|
| Input, movimento, animazioni | ogni frame (`_process` / `_physics_process`) |
| Tick simulativo (bisogni, routine, decisioni) | ogni `time.sim_tick_interval_game_minutes` minuti di gioco |
| Eventi periodici (produzione, consumi) | orari (minuti di gioco), per attività |
| Consolidamento giornaliero | mezzanotte di gioco (GDD §7.3) |

## 7. Test

```powershell
godot --headless --path . -s res://tests/run_tests.gd          # tutti
godot --headless --path . -s res://tests/run_tests.gd -- config  # filtro sul nome file
godot --headless --path . --quit-after 600 -- --smoke           # smoke test di avvio
godot --headless --path . --quit-after 6000 -- --autotest       # autotest della Fase 1 nel gioco
```

Smoke test e autotest: l'esito è la riga `SMOKE OK` / `AUTOTEST OK` nel log. Il codice di uscita da solo non basta: se uno script non compila, `--quit-after` chiude comunque con 0.

Al primo checkout eseguire una volta `godot --headless --path . --import` per generare la cache `.godot/`.

I test della logica pura caricano gli script con `preload` e non dipendono dagli autoload. Uno script di test è un file `tests/unit/test_*.gd` che estende `res://tests/framework/test_case.gd`; ogni metodo `test_*` gira su un'istanza nuova dopo `before_each()`.
