# P5: matrice A5 delle misure di B5 (ricostruita)

Il documento originale `P5_TRIAGE_AMBIGUITA.md` non è reperibile: non è nel repository, nella cronologia Git di alcun branch, né nelle cartelle di lavoro. Questa matrice è ricostruita **solo** da fonti documentate: `P5_PIANO_TECNICO.md` §5 (B0 e B5), righe 21 e 47; `P5_MATRICE_TRACCIABILITA.md` (R77, A5). Approvata come baseline operativa il 12 dicembre 2026.

## 1. Esecuzioni

| Gruppo | Durata | Servizi | Semi | Osservazioni per seme | Totale | B5-a | B5-b |
|---|---|---|---|---|---|---|---|
| T1 | 104 | spenti | 1-4 | 5 | 20 | 4 | 16 |
| T2 | 104 | accesi | 1-4 | 5 | 20 | 4 | 16 |
| T3 | 260 | accesi | 1-4 | 3 | 12 | 4 | 8 |
| T4 | 260 | spenti | 1-4 | 3 | 12 | 1 (seme 1) | 11 (seme 1: 2; semi 2-4: 3) |
| M4 | 104 spenti, poi 7 accesi | spenti, accesi | 1 | – | 2, fuori dai tempi | 2 | 0 |
| **Totale** | | | | | **66** | **15** | **51** |

Note sulla provenienza:
- I totali di gruppo, la ripartizione 15/51 e le quote B5-a per gruppo sono del piano (§5 B5).
- I valori 5 per T1/T2 e 3 per T3/T4 nella colonna «Osservazioni per seme» sono derivati aritmeticamente dai totali di gruppo divisi per i quattro semi. Non sono quantità citate esplicitamente nel piano.
- Per T4, il dettaglio per seme della ripartizione B5-a/B5-b (seme 1: 1 + 2; semi 2-4: 3) è una derivazione della distribuzione approvata, non una citazione letterale.

## 2. Regole

- **B5-a:** identica a B0 per seme, durata, configurazione e ordine (gruppi 1-5 di B0), con `tools/enterprise_eval/soak.gd` originale, senza modifiche.
- **B5-b (decisione del 12 dicembre 2026):** ordine T1, T2, T3, T4, semi in ordine crescente; M4 separato e fuori dai tempi.
- **Ricaricamenti nei tempi (decisione):** inclusi, come nello strumento originale e nei tempi di B0.
- **Un processo alla volta (decisione):** obbligatorio per tutte le misure di B5.
- **Dati grezzi (decisione):** fuori dal repository, in una cartella `B5_RESULTS`: un CSV per gruppo e un riepilogo; per ogni esecuzione configurazione, seme, durata e tempi.
- **Tempi (fonte: `P5_PIANO_TECNICO.md`, §5 B5):** valori grezzi; mediana, minimo e massimo; p90 con il numero di osservazioni; p90 su tre osservazioni solo descrittivo; nessuna media tra durate di 104 e 260 giorni; nessun criterio automatico basato sui tempi.
- **M6:** misure della specifica §3.6 (biglietti acquistati e rifiutati per bilancio, cicli interrotti per soldi, quota attribuibile ai biglietti, per terzile di ricchezza), con uno strumento esterno da definire prima di B5.
- Prova B con le serate.
- Il rapporto dichiara che nel gioco vero sono attese zero serate d'impresa.
