# Borghetto

Simulazione sociale persistente in 2D top-down, ambientata a Borghetto, comune immaginario la cui geografia deriva da Torbiato (Adro, BS). Il fulcro è la libertà d'azione: tentare qualsiasi piano e vederne le conseguenze sul borgo (GDD §18). Godot 4.7.

**Stato:** 0.9.0-beta, per un solo giocatore. Vedi [`docs/ROADMAP.md`](docs/ROADMAP.md).

## Documenti

- [`docs/GDD.md`](docs/GDD.md) — visione e regole di gioco (specifica master)
- [`docs/TECHNICAL_ARCHITECTURE.md`](docs/TECHNICAL_ARCHITECTURE.md) — componenti, flussi, configurazione, test
- [`docs/ROADMAP.md`](docs/ROADMAP.md) — fasi e criteri di accettazione
- [`docs/MAP_REFERENCE.md`](docs/MAP_REFERENCE.md) — fonte cartografica (OpenStreetMap, ODbL) e cosa è reale o inventato
- [`docs/DECISIONS.md`](docs/DECISIONS.md) — decisioni e motivazioni
- [`docs/CONVENTIONS.md`](docs/CONVENTIONS.md) — convenzioni di codice, dati e git
- [`CHANGELOG.md`](CHANGELOG.md)

## Avvio

Requisito: Godot **4.7-stable** (https://godotengine.org/download). Su Windows usare l'eseguibile `_console.exe` per vedere l'output da terminale.

```powershell
godot --headless --path . --import
```

```powershell
godot --path .
```

Comandi: WASD o frecce per muoversi, E / Spazio / Invio per interagire; su schermo touch joystick e pulsante d'azione.

Override di configurazione da riga di comando (dopo `--`):

```powershell
godot --path . -- --set=log.level=debug
```

## Build

```powershell
godot --headless --path . --export-release Windows build/Borghetto.exe
```

```powershell
godot --headless --path . --export-debug Android build/Borghetto.apk
```

## Test

```powershell
godot --headless --path . -s res://tests/run_tests.gd
```

```powershell
godot --headless --path . --quit-after 600 -- --smoke
```

```powershell
godot --headless --path . --quit-after 6000 -- --autotest
```

Esito di smoke test e autotest: righe `SMOKE OK` / `AUTOTEST OK` nel log.

## Crediti

Struttura stradale di Borghetto derivata da quella di Torbiato in OpenStreetMap, © contributori di OpenStreetMap, licenza ODbL 1.0.
