# Riferimento P2, passo 0 (9 dicembre 2026)

Riferimento prima di P2, da confrontare con ogni passo successivo. Codice al commit `b6585b1` (branch `fase2/servizi`). Godot 4.7 stable, Windows, headless.

## Come è stato prodotto

| Che cosa | Comando |
|---|---|
| Test | `godot --headless --path . -s res://tests/run_tests.gd` (output in `tests.txt`) |
| Quattro paesi, servizi spenti | `WAKELOG=1 bash runA.sh <out> 104 "--set=enterprise.services=false" 1 2 3 4` |
| Quattro paesi, servizi accesi | `WAKELOG=1 bash runA.sh <out> 104 "--set=enterprise.services=true" 1 2 3 4` |
| Riepilogo dei salvataggi | `node sum.js <out>` (in `saves_off.json`, `saves_on.json`) |
| Cinque anni, paese di prova, semi 1-3 | `OUT=<file> SEED=n godot --headless --path . -s collect.gd`, analisi con `node v.js` |

`runA.sh` fa girare `tools/enterprise_eval/soak.gd` con una cartella dei dati finta, mai i salvataggi veri. Semi dei paesi: `simulation.rng_seed` = 1, 2, 3, 4; 104 risvegli; il denaro si controlla a ogni risveglio.

## Risultati

**Test:** 572 su 572. Le prove A, B e C, voce per voce, sono in `tests.txt`.
- **A:** ordini pagati 119, nessuna chiusura; esiti `craft` 108, `firm` 122, `learn:none` 111, `leisure:none` 133, `worn:none` 59, `replaced` 14, `worn:craft` 6, `none` 19, `busy` 2.
- **B e C** (uguali tra loro): esiti `craft` 177, `replaced` 17, `leisure:firm` 120, `worn:firm` 56, `learn:firm` 85, `firm` 38, `used` 67. Le dieci imprese con pagati e clienti persi sono in `tests.txt`.

**Impronte dei salvataggi** (le stampa `soak.gd`). In tutti gli otto casi: 0 problemi, 0 errori, denaro conservato.

L'impronta è quella stampata da `soak.gd`, calcolata sullo stato del gioco. L'hash del file `world.json`, invece, non è stabile: anche ripetendo lo stesso codice cambiano i decimali di `clock_minutes`, perché dipendono dal tempo reale dei fotogrammi che `soak.gd` aspetta dopo l'ultimo risveglio. Per confrontare due file si usa `p2_step1/json_diff.js`: l'unica differenza ammessa è `clock_minutes`, e solo nei decimali. Gli hash `sha256` in `saves_off.json` e `saves_on.json` valgono solo per identificare quei file, non per confrontare due esecuzioni.

| Paese | Servizi spenti | Servizi accesi |
|---|---|---|
| 1 | 9a0d8e12c541 | 83b36df400dd |
| 2 | 3c2223d6444e | 8dcd74613a9d |
| 3 | 60cdc969b4a5 | 91aee7561da5 |
| 4 | 83181ce6a52c | 49c2f6cccdef |

Il paese 1 a servizi spenti è stato rifatto una seconda volta e ha dato la stessa impronta. Anche le impronte a servizi accesi coincidono con quelle della prova di D-181a, fatta prima: i risultati sono ripetibili.

**Economia e apprendimento:** `saves_off.json` e `saves_on.json` contengono, per ogni paese:
- saldi per classe di conto;
- denaro totale;
- livello medio delle abilità;
- media della migliore abilità di ciascuno;
- persone con livello 50 o più in ogni abilità;
- artisti, imprese di fase 2 aperte, prodotti.

Per esempio, a servizi spenti il livello medio va da 27,4 a 28,0 e la migliore abilità media da 53,9 a 56,9. I conti dei produttori nei cinque anni sono in `five_years_seed1-3.json`; le misure sono quelle di `FASE_2_P1_VERIFICA.md`.

**Tempi dei risvegli:** in `wake_ms.json`, per paese: media, mediana, 90° percentile e massimo.
- Servizi spenti: mediana 1,8-2,0 s.
- Servizi accesi: mediana 1,5 s.

La serie a servizi spenti ha girato mentre giravano anche i test, quindi i suoi tempi sono più alti per il carico della macchina. Per confrontare i tempi, rifare le due serie una dopo l'altra, sulla macchina scarica.
