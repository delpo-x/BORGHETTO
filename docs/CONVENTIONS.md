# Convenzioni

## Codice GDScript

- Stile ufficiale Godot: tab per l'indentazione, `snake_case` per file, funzioni e variabili, `PascalCase` per classi e nodi, `UPPER_SNAKE_CASE` per costanti.
- Tipizzazione statica dove possibile (`var x: int`, `-> void`).
- Membri privati con prefisso `_`.
- Commenti e identificatori in inglese; testi rivolti al giocatore e messaggi di log/errore in italiano (in futuro tramite file di traduzione).
- Logica di simulazione in script puri (`RefCounted`) testabili senza scena; i nodi Godot fanno da adattatori.
- Niente `class_name` per gli script interni finché non serve: si usa `preload` (dipendenze esplicite, nessuna cache globale richiesta dai test).
- Nessuna API a pagamento, chiave o credenziale nel codice o nei file di progetto.

## Dati

- JSON con `schema_version` e ID stabili; definizioni statiche in `res://data/`, stato runtime in `user://`.
- ID: `snake_case` ASCII, prefisso per tipo (`npc_`, `bld_`, `itm_`, `act_`).

## Test

- Ogni sistema di regole (configurazione, economia, relazioni, conoscenza) ha test unitari in `tests/unit/`.
- La suite deve passare prima di ogni commit: `godot --headless --path . -s res://tests/run_tests.gd`.

## Git

- Branch principale `main`; lavoro su branch `fase-N/descrizione` o `fix/descrizione`.
- Messaggi di commit in formato Conventional Commits (`feat:`, `fix:`, `docs:`, `test:`, `refactor:`, `chore:`), descrizione in italiano.
- Fine riga LF (`.gitattributes`); `.godot/` e file di export esclusi (`.gitignore`); i file `*.uid` generati da Godot vanno **versionati**.

## Documentazione

- `docs/DECISIONS.md`: ogni scelta non banale, con alternative e stato.
- `docs/ROADMAP.md`: aggiornata alla chiusura di ogni voce di fase.
- `CHANGELOG.md`: voci per versione, formato Keep a Changelog.
